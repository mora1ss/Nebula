#!/usr/bin/env python3
"""Audit the Nebula translation catalogs.

Checks:
  * key parity across every catalog listed in assets/i18n/languages.json
  * duplicate keys (JSON silently keeps the last one)
  * keys used in QML that do not exist in the catalogs
  * catalog keys that are never referenced
  * placeholder ({name}) mismatches between languages
  * plural nodes that lack "one"/"other" (or "_one"/"_other")
  * user-facing prose left hardcoded outside I18n.t()

The first language in the manifest is the canonical fallback. Exit status is
non-zero on errors (parity, duplicates, unknown keys, placeholder or structure
mismatches). Hardcoded prose and orphan keys are warnings, unless --strict is
given.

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
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
I18N_DIR = REPO / "assets" / "i18n"
MANIFEST = I18N_DIR / "languages.json"
QML_DIR = REPO / "modules"
EXTRA_SCAN = [REPO / "config" / "sddm"]

USED_KEY = re.compile(r"I18n\.(?:t|tn|tr|trArgs)\s*\(\s*[\"']([^\"']+)[\"']")
PLACEHOLDER = re.compile(r"\{([a-zA-Z_][a-zA-Z0-9_]*)\}")
PLURAL_VARIANTS = {
    "zero", "one", "two", "few", "many", "other",
}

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


def normalize_code(value: object) -> str:
    return str(value or "").strip().lower().replace("_", "-")


def load_languages() -> tuple[str, list[str]]:
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    entries = [item for item in data.get("languages", []) if isinstance(item, dict) and item.get("code")]
    codes = [normalize_code(item["code"]) for item in entries]
    default = normalize_code(data.get("default") or (codes[0] if codes else "en"))
    if default not in codes:
        default = codes[0] if codes else "en"
    return default, codes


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


def flatten(value: dict, prefix: str = "") -> dict[str, object]:
    out: dict[str, object] = {}
    for key, item in value.items():
        path = f"{prefix}.{key}" if prefix else key
        if isinstance(item, dict):
            out[path] = item  # keep intermediate nodes so tn("key") resolves
            out.update(flatten(item, path))
        else:
            out[path] = item
    return out


def leaf_strings(flat: dict[str, object]) -> dict[str, str]:
    return {key: value for key, value in flat.items() if isinstance(value, str)}


def node_shapes(value: dict, prefix: str = "") -> dict[str, tuple[str, ...]]:
    """Map every object node to its child keys.

    A leading underscore is ignored so "one" and "_one" describe the same
    plural shape.
    """
    out: dict[str, tuple[str, ...]] = {}
    for key, item in value.items():
        path = f"{prefix}.{key}" if prefix else key
        if isinstance(item, dict):
            out[path] = tuple(sorted(child.lstrip("_") for child in item.keys()))
            out.update(node_shapes(item, path))
    return out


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

    default_code, codes = load_languages()
    errors: list[str] = []
    warnings: list[str] = []

    catalogs: dict[str, dict] = {}
    for code in codes:
        path = I18N_DIR / f"{code}.json"
        if not path.exists():
            errors.append(f"missing catalog {path.name}")
            continue
        raw, dups = load_catalog(path)
        catalogs[code] = raw
        for dup in sorted(set(dups)):
            errors.append(f"{code}.json: duplicate key {dup!r}")

    if default_code not in catalogs and catalogs:
        warnings.append(f"default language {default_code!r} has no catalog; using {next(iter(catalogs))}")
        default_code = next(iter(catalogs))

    base = catalogs.get(default_code, {})
    base_flat = flatten(base)
    base_leaves = leaf_strings(base_flat)
    base_shapes = node_shapes(base)

    for code in codes:
        raw = catalogs.get(code)
        if raw is None or code == default_code:
            continue
        flat = flatten(raw)
        leaves = leaf_strings(flat)

        for key in sorted(set(base_leaves) - set(leaves)):
            errors.append(f"missing in {code}.json: {key}")
        for key in sorted(set(leaves) - set(base_leaves)):
            errors.append(f"not in {default_code}.json (found in {code}.json): {key}")

        for key in sorted(set(base_leaves) & set(leaves)):
            want, got = placeholders(base_leaves[key]), placeholders(leaves[key])
            if want != got:
                errors.append(
                    f"placeholder mismatch {key} ({default_code} vs {code}): "
                    f"{sorted(want)} != {sorted(got)}"
                )

        shapes = node_shapes(raw)
        for key in sorted(set(base_shapes) - set(shapes)):
            errors.append(f"missing node in {code}.json: {key}")
        for key in sorted(set(shapes) - set(base_shapes)):
            errors.append(f"extra node in {code}.json: {key}")
        for key in sorted(set(base_shapes) & set(shapes)):
            if base_shapes[key] != shapes[key]:
                errors.append(
                    f"structure mismatch {key} ({default_code} vs {code}): "
                    f"{list(base_shapes[key])} != {list(shapes[key])}"
                )

    for code, raw in catalogs.items():
        for key, children in node_shapes(raw).items():
            if not children or not set(children) <= PLURAL_VARIANTS:
                continue
            if "one" not in children or "other" not in children:
                errors.append(
                    f"{code}.json: plural node {key} needs one/other "
                    f"(found {list(children)})"
                )

    files = qml_files()
    used = used_keys(files)
    base_all = set(base_flat)
    unknown = sorted(key for key in used if key not in base_all)
    for key in unknown:
        errors.append(f"used but missing from catalogs: {key} ({used[key]}x)")

    def referenced(key: str) -> bool:
        # A plural node is referenced through its parent key (tn("ns.key")).
        return any(key == parent or key.startswith(parent + ".") for parent in used)

    for key in sorted(key for key in base_leaves if not referenced(key)):
        warnings.append(f"never referenced in QML: {key}")

    prose = hardcoded_prose(files)
    for path, number, text in prose:
        warnings.append(f"hardcoded? {path}:{number}: {text!r}")

    counts = {code: len(leaf_strings(flatten(raw))) for code, raw in catalogs.items()}
    if args.json:
        json.dump(
            {
                "keys": {**counts, "used": len(used)},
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
        listing = " ".join(f"{code}={count}" for code, count in counts.items())
        print(f"catalogs: {listing or 'none'} | used in QML: {len(used)}")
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
