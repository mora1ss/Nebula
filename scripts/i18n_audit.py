#!/usr/bin/env python3
"""Audit the Nebula translation catalogs.

Checks:
  * en.json / pt.json key parity
  * duplicate keys (JSON silently keeps the last one)
  * keys used in QML that do not exist in the catalogs
  * catalog keys that are never referenced
  * placeholder ({name}) mismatches between languages
  * user-facing prose left hardcoded outside I18n.t()

Exit status is non-zero on errors (parity, duplicates, unknown keys,
placeholder mismatches). Hardcoded prose and orphan keys are warnings,
unless --strict is given.

Usage:
    scripts/i18n_audit.py
    scripts/i18n_audit.py --strict
    scripts/i18n_audit.py --json
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
I18N_DIR = REPO / "assets" / "i18n"
QML_DIR = REPO / "modules"
EXTRA_SCAN = [REPO / "config" / "sddm"]

USED_KEY = re.compile(r"I18n\.(?:t|tn|tr|trArgs)\s*\(\s*[\"']([^\"']+)[\"']")
PLACEHOLDER = re.compile(r"\{([a-zA-Z_][a-zA-Z0-9_]*)\}")

# Lines that are not user-facing prose even when they contain quoted text.
SKIP_LINE = re.compile(
    r"^\s*(//|\*|/\*|import\b|pragma\b|console\.(log|warn|error|info)\b)"
)
SKIP_TEXT = re.compile(
    r"[;|&${}<>=\\`]"
    r"|\.qml\b|\.json\b|\.png\b|\.jpg\b|\.svg\b|\.sh\b|\.py\b"
    r"|https?://|^\s*M\s|^\s*[A-Za-z]\s*[-0-9]"
    r"|^[a-z][a-z0-9_]*$"
    r"|^[A-Z][A-Z0-9_]*$"
    r"|^\d"
)
COMMON_WORD = re.compile(
    r"\b(the|and|you|your|with|from|this|that|for|are|will|can|not|when|"
    r"what|of|to|on|in|is|it|be|or|if|all|every|each|just|only|also|more|"
    r"most|some|than|then|these|those|which|while|where|has|have|was|were|"
    r"they|their|there|here|about|again|still|over|under|between|without|"
    r"within|through|into|out|up|down|now|yet|already)\b",
    re.IGNORECASE,
)
QUOTED = re.compile(r"""["']([^"']{5,})["']""")


def load_catalog(path: Path) -> tuple[dict, list[str]]:
    """Load a catalog, reporting duplicate object keys."""
    duplicates: list[str] = []

    def hook(pairs):
        seen = Counter(key for key, _ in pairs)
        for key, count in seen.items():
            if count > 1:
                duplicates.append(key)
        return dict(pairs)

    with path.open(encoding="utf-8") as fh:
        return json.load(fh, object_pairs_hook=hook), duplicates


def flatten(data: dict, prefix: str = "") -> dict[str, object]:
    out: dict[str, object] = {}
    for key, value in data.items():
        path = f"{prefix}.{key}" if prefix else key
        if isinstance(value, dict):
            out[path] = value  # keep intermediate nodes so tn("key") resolves
            out.update(flatten(value, path))
        else:
            out[path] = value
    return out


def leaf_strings(flat: dict[str, object]) -> dict[str, str]:
    return {key: value for key, value in flat.items() if isinstance(value, str)}


def qml_files() -> list[Path]:
    files = list(QML_DIR.rglob("*.qml"))
    for root in EXTRA_SCAN:
        if root.exists():
            files.extend(root.rglob("*.qml"))
    return files


def used_keys(files: list[Path]) -> Counter:
    counter: Counter = Counter()
    for path in files:
        for match in USED_KEY.finditer(path.read_text(encoding="utf-8", errors="replace")):
            counter[match.group(1)] += 1
    return counter


def placeholders(text: str) -> set[str]:
    return set(PLACEHOLDER.findall(text))


def hardcoded_prose(files: list[Path]) -> list[tuple[str, int, str]]:
    hits: list[tuple[str, int, str]] = []
    for path in files:
        for number, line in enumerate(
            path.read_text(encoding="utf-8", errors="replace").splitlines(), 1
        ):
            if SKIP_LINE.search(line) or "I18n." in line:
                continue
            for match in QUOTED.finditer(line):
                text = match.group(1)
                if SKIP_TEXT.search(text):
                    continue
                if len(text.split()) < 2 or not COMMON_WORD.search(text):
                    continue
                hits.append((str(path.relative_to(REPO)), number, text))
    return hits


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strict", action="store_true", help="fail on warnings too")
    parser.add_argument("--json", action="store_true", help="machine-readable output")
    args = parser.parse_args()

    en_raw, en_dups = load_catalog(I18N_DIR / "en.json")
    pt_raw, pt_dups = load_catalog(I18N_DIR / "pt.json")
    en_flat, pt_flat = flatten(en_raw), flatten(pt_raw)
    en, pt = leaf_strings(en_flat), leaf_strings(pt_flat)

    errors: list[str] = []
    warnings: list[str] = []

    for name, dups in (("en", en_dups), ("pt", pt_dups)):
        for dup in sorted(set(dups)):
            errors.append(f"{name}.json: duplicate key {dup!r}")

    only_en = sorted(set(en) - set(pt))
    only_pt = sorted(set(pt) - set(en))
    for key in only_en:
        errors.append(f"missing in pt.json: {key}")
    for key in only_pt:
        errors.append(f"missing in en.json: {key}")

    for key in sorted(set(en) & set(pt)):
        want, got = placeholders(en[key]), placeholders(pt[key])
        if want != got:
            errors.append(
                f"placeholder mismatch {key}: en={sorted(want)} pt={sorted(got)}"
            )

    files = qml_files()
    used = used_keys(files)
    en_all, pt_all = set(en_flat), set(pt_flat)
    unknown = sorted(key for key in used if key not in en_all)
    for key in unknown:
        errors.append(f"used but missing from catalogs: {key} ({used[key]}x)")

    def referenced(key: str) -> bool:
        # A plural node is referenced through its parent key (tn("ns.key")).
        return any(key == parent or key.startswith(parent + ".") for parent in used)

    orphans = sorted(key for key in en if not referenced(key))
    for key in orphans:
        warnings.append(f"never referenced in QML: {key}")

    prose = hardcoded_prose(files)
    for path, number, text in prose:
        warnings.append(f"hardcoded? {path}:{number}: {text!r}")

    if args.json:
        json.dump(
            {
                "keys": {"en": len(en), "pt": len(pt), "used": len(used)},
                "errors": errors,
                "warnings": warnings,
                "hardcoded": len(prose),
            },
            sys.stdout,
            indent=2,
            ensure_ascii=False,
        )
        print()
    else:
        print(f"catalogs: en={len(en)} pt={len(pt)} | used in QML: {len(used)}")
        for label, items in (("ERROR", errors), ("WARN", warnings)):
            for item in items:
                print(f"{label}: {item}")
        print(
            f"\nsummary: {len(errors)} error(s), {len(warnings)} warning(s), "
            f"{len(prose)} hardcoded candidate(s)"
        )

    if errors or (args.strict and warnings):
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
