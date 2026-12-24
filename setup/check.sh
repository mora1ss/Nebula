#!/usr/bin/env bash
# Every check GitHub runs on a push (.github/workflows/check.yml): scripts, data files, the installer's tests and
# the QML. One that needs a program that isn't here fails and says which.
#   setup/check.sh [lint|data|installer|qml]   (all of them without one)
set -uo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." || exit 1
failed=0
run() { # run "What" command…
    local what=$1 out; shift
    local tool=$1; [[ $tool == each ]] && tool=${2%% *}
    if ! command -v "$tool" >/dev/null; then echo "✗ $what: $tool isn't installed"; failed=1; return; fi
    if out=$("$@" 2>&1); then echo "✓ $what"; else echo "✗ $what"; tail -n 40 <<<"$out" | sed 's/^/    /'; failed=1; fi
}
each() { local cmd=$1 f st=0; shift; for f; do $cmd "$f" >/dev/null || { echo "$f"; st=1; }; done; return $st; }
files() { # files PATTERN...: tracked + untracked (not ignored) files, so new work is checked before staging
    git ls-files -- "$@"
    git ls-files --others --exclude-standard -- "$@"
}
lint() {
    mapfile -t sh < <(files '*.sh' | sort -u)
    run "ShellCheck" shellcheck -S warning -x "${sh[@]}"
    run "Python (ruff)" ruff check --no-cache --select F,E9,B .
    run "fish" each "fish -n" config/fish/config.fish
}
data() {
    mapfile -t json < <(files 'config/*.json' 'themes/*.json' | sort -u)
    run "JSON" each "jq -e ." "${json[@]}"
    mapfile -t lua < <(files '*.lua' | grep -v '^config/matugen/templates' | sort -u) # Templates aren't Lua yet
    run "Lua" each "luac -p" "${lua[@]}"
    # Check whitespace in tracked files (committed) and also in local modified/untracked text files.
    if ! out=$(git diff --check 2>&1); then echo "✗ Whitespace (working tree)"; tail -n 40 <<<"$out" | sed 's/^/    /'; failed=1
    else echo "✓ Whitespace"; fi
}
installer() { run "Installer tests" setup/test.sh; }
qml() { run "QML compiles" setup/check-qml.sh; }
case ${1:-all} in
    all) lint; data; installer; qml ;;
    lint|data|installer|qml) "$1" ;;
    *) echo "Usage: setup/check.sh [lint|data|installer|qml]"; exit 2 ;;
esac
exit $failed
