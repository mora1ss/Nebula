#!/usr/bin/env bash
# Nebula Shell — installer bootstrap
#
# Usage:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install/install.sh)"
#   bash install/install.sh [--no-tui] [--skip-sysupdate]
#
# The bootstrap clones the installer into ~/.cache/nebula-installer, makes sure
# an AUR helper exists (yay-bin when none is found), then starts the TUI.

set -uo pipefail

REPO_URL="https://github.com/mora1ss/Nebula.git"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
CACHE="${XDG_CACHE_HOME}/nebula-installer"

RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'
CYAN=$'\033[0;36m'; BOLD=$'\033[1m'; DIM=$'\033[2m'; RESET=$'\033[0m'

NO_TUI=0
SKIP_SYSUPDATE=0

has() { command -v "$1" >/dev/null 2>&1; }
say()  { printf '%s·%s %s\n' "$DIM" "$RESET" "$*"; }
good() { printf '%s✓%s %s\n' "$GREEN" "$RESET" "$*"; }
warn() { printf '%s▲%s %s\n' "$YELLOW" "$RESET" "$*"; }
fail() { printf '\n%s✗ %s%s\n' "$RED" "$*" "$RESET" >&2; exit 1; }

usage() {
    cat <<EOF
Nebula installer

Usage: install/install.sh [options]

  --no-tui, -f          Run the plain, non-interactive installer
  --skip-sysupdate, -s  Do not run pacman -Syu
  -h, --help            Show this help

Without flags the installer opens the TUI where you can review packages,
choose SDDM and the wallpaper pack, and run the installation.
EOF
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --no-tui|-f|--force) NO_TUI=1 ;;
        --skip-sysupdate|-s) SKIP_SYSUPDATE=1 ;;
        -h|--help) usage; exit 0 ;;
        *) warn "Ignoring unknown option: $1" ;;
    esac
    shift
done

[[ "$(id -u)" -eq 0 ]] && fail "Run as your normal user, NOT as root or with sudo."
has pacman || fail "pacman not found — this installer is for Arch Linux only."

# A TUI cannot read through a piped script; use the controlling terminal.
if [[ ! -t 0 && -r /dev/tty ]]; then
    exec </dev/tty
fi

# ── minimal bootstrap dependencies ────────────────────────────────────────────
missing=()
has git || missing+=(git)
has python3 || missing+=(python)
if [[ "${#missing[@]}" -gt 0 ]]; then
    say "Installing bootstrap dependencies: ${missing[*]}"
    sudo pacman -S --needed --noconfirm "${missing[@]}" \
        || fail "Could not install ${missing[*]}."
    good "Bootstrap dependencies ready."
fi

# ── find or clone the installer ───────────────────────────────────────────────
PROJECT_ROOT=""
self="${BASH_SOURCE[0]:-}"
if [[ -n "$self" && -f "$self" ]]; then
    self_dir="$(cd "$(dirname "$(realpath "$self")")" && pwd)"
    if [[ -f "$self_dir/install/tui.py" && -f "$self_dir/install/modules/runner.sh" ]]; then
        PROJECT_ROOT="$self_dir"
    elif [[ -f "$self_dir/tui.py" && -f "$self_dir/modules/runner.sh" ]]; then
        PROJECT_ROOT="$(cd "$self_dir/.." && pwd)"
    fi
fi

if [[ -z "$PROJECT_ROOT" ]]; then
    if [[ -d "$CACHE/.git" ]]; then
        say "Updating installer in $CACHE…"
        if git -C "$CACHE" fetch --quiet origin 2>/dev/null; then
            git -C "$CACHE" reset --hard --quiet origin/master 2>/dev/null \
                || git -C "$CACHE" reset --hard --quiet origin/HEAD 2>/dev/null \
                || true
        fi
        if [[ ! -f "$CACHE/install/tui.py" ]]; then
            rm -rf "$CACHE"
        fi
    fi
    if [[ ! -d "$CACHE/.git" ]]; then
        say "Cloning Nebula installer into $CACHE…"
        mkdir -p "$(dirname "$CACHE")"
        rm -rf "$CACHE"
        git clone --quiet --depth 1 "$REPO_URL" "$CACHE" \
            || fail "Could not clone $REPO_URL."
    fi
    PROJECT_ROOT="$CACHE"
fi

export NEBULA_INSTALLER_DIR="$PROJECT_ROOT"
export NEBULA_REPO_DIR="$PROJECT_ROOT"
export NEBULA_SKIP_SYSUPDATE="$SKIP_SYSUPDATE"

# ── AUR helper before the TUI ─────────────────────────────────────────────────
# Installing yay-bin here keeps the TUI from having to drop back to a sudo
# prompt while it is running. Nothing is installed when a helper already exists.
# shellcheck source=install/modules/common.sh
source "$PROJECT_ROOT/install/modules/common.sh"
export NEBULA_INSTALLER_DIR="$PROJECT_ROOT"
export NEBULA_STATE_DIR="$CACHE"
export NEBULA_STATE_FILE="$CACHE/state.env"
ensure_aur_helper || warn "No AUR helper available yet; the installer will retry during its AUR step."

# ── plain mode ────────────────────────────────────────────────────────────────
if [[ "$NO_TUI" == "1" ]]; then
    export NEBULA_ACTION=install
    export NEBULA_SDDM=1
    export NEBULA_WALLPAPERS=full
    export NEBULA_NONINTERACTIVE=1
    export NEBULA_LOG_FILE="${CACHE}/install-$(date +%Y%m%d-%H%M%S).log"
    mkdir -p "$CACHE"
    exec > >(tee -a "$NEBULA_LOG_FILE") 2>&1
    printf 'Nebula installer — %s\n\n' "$(date)"
    exec bash "$PROJECT_ROOT/install/modules/runner.sh" all
fi

# ── TUI ───────────────────────────────────────────────────────────────────────
has python3 || fail "python3 is required for the TUI. Use --no-tui to skip it."
exec python3 "$PROJECT_ROOT/install/tui.py" --installer-dir "$PROJECT_ROOT"
