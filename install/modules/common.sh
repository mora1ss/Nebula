#!/usr/bin/env bash
# Shared constants and helpers for the Nebula installer modules.
# This file is sourced by runner.sh, never executed directly.

# ── XDG dirs ──────────────────────────────────────────────────────────────────
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"

# Tools installed by earlier steps (uv, the nebula symlink) live here, so make
# sure every step process resolves them.
export PATH="$HOME/.local/bin:$PATH"

# ── constants ─────────────────────────────────────────────────────────────────
REPO_URL="https://github.com/mora1ss/Nebula.git"
LEGACY_DIR="$XDG_CONFIG_HOME/quickshell"
INSTALL_DIR="$LEGACY_DIR/nebula"
VENV_DIR="$XDG_STATE_HOME/quickshell/.venv"
PLUGIN_DIR="$INSTALL_DIR/plugins/WfRecorder"
NEBULA_PLUGIN_DIR="$INSTALL_DIR/plugins/Nebula"
LAUNCHER_DIR="$INSTALL_DIR/cli/launcher"
HYPR_DIR="$XDG_CONFIG_HOME/hypr"
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
FONTS_DIR="$XDG_DATA_HOME/fonts"

if [[ -z "${NEBULA_INSTALLER_DIR:-}" ]]; then
    _common_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    NEBULA_INSTALLER_DIR="$(cd "$_common_dir/../.." && pwd)"
    unset _common_dir
fi
NEBULA_STATE_DIR="${NEBULA_STATE_DIR:-$XDG_CACHE_HOME/nebula-installer}"
NEBULA_STATE_FILE="$NEBULA_STATE_DIR/state.env"

# ── options (set by tui.py through the environment) ───────────────────────────
NEBULA_ACTION="${NEBULA_ACTION:-install}"
NEBULA_SDDM="${NEBULA_SDDM:-1}"
NEBULA_WALLPAPERS="${NEBULA_WALLPAPERS:-full}"
NEBULA_SKIP_SYSUPDATE="${NEBULA_SKIP_SYSUPDATE:-0}"
NEBULA_PURGE="${NEBULA_PURGE:-0}"
NEBULA_NONINTERACTIVE="${NEBULA_NONINTERACTIVE:-1}"
NEBULA_LOG_FILE="${NEBULA_LOG_FILE:-}"

# ── pick the tree all modules copy from ───────────────────────────────────────
# Before the source step this points at the installer clone (cache or local
# checkout). Once ~/.config/quickshell/nebula exists, that deployed tree is the
# single source of truth for assets and configs.
if [[ -d "$INSTALL_DIR/.git" ]]; then
    NEBULA_REPO_DIR="$INSTALL_DIR"
else
    NEBULA_REPO_DIR="${NEBULA_REPO_DIR:-${NEBULA_INSTALLER_DIR:-$INSTALL_DIR}}"
fi

# Load state written by earlier steps (AUR helper, package lists, ...).
if [[ -f "$NEBULA_STATE_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$NEBULA_STATE_FILE" || true
fi

export XDG_CONFIG_HOME XDG_STATE_HOME XDG_CACHE_HOME XDG_DATA_HOME
export REPO_URL LEGACY_DIR INSTALL_DIR VENV_DIR PLUGIN_DIR NEBULA_PLUGIN_DIR
export LAUNCHER_DIR HYPR_DIR WALLPAPER_DIR FONTS_DIR
export NEBULA_INSTALLER_DIR NEBULA_STATE_DIR NEBULA_STATE_FILE NEBULA_REPO_DIR
export NEBULA_ACTION NEBULA_SDDM NEBULA_WALLPAPERS NEBULA_SKIP_SYSUPDATE
export NEBULA_PURGE NEBULA_NONINTERACTIVE NEBULA_LOG_FILE

# ── logging ───────────────────────────────────────────────────────────────────
RESET=$'\033[0m'
BOLD=$'\033[1m'
DIM=$'\033[2m'
C_BLUE=$'\033[34m'
C_CYAN=$'\033[36m'
C_GREEN=$'\033[32m'
C_YELLOW=$'\033[33m'
C_RED=$'\033[31m'
C_MAGENTA=$'\033[35m'

log()  { printf '%s\n' "$*"; }
info() { printf '%s·%s %s\n' "$DIM" "$RESET" "$*"; }
ok()   { printf '%s✓%s %s\n' "$C_GREEN" "$RESET" "$*"; }
warn() { printf '%s▲%s %s\n' "$C_YELLOW" "$RESET" "$*"; }
die()  { printf '\n%s✗ %s%s\n' "$C_RED" "$*" "$RESET" >&2; exit 1; }
step_banner() {
    printf '\n%s==> %s%s\n' "$BOLD$C_CYAN" "$*" "$RESET"
}
progress() {
    # Consumed by tui.py to advance the current step's bar.
    printf '[PROGRESS] %s/%s\n' "$1" "$2"
}

has() { command -v "$1" >/dev/null 2>&1; }

# ── state helpers ─────────────────────────────────────────────────────────────
legacy_install() {
    [[ ! -e "$INSTALL_DIR" && -d "$LEGACY_DIR/.git" && -f "$LEGACY_DIR/cli/nebula/__main__.py" ]]
}

install_state() {
    if [[ -d "$INSTALL_DIR/.git" ]]; then
        printf 'current\n'
    elif legacy_install; then
        printf 'legacy\n'
    else
        printf 'fresh\n'
    fi
}

detect_aur_helper() {
    local h
    for h in yay paru; do
        if has "$h"; then
            printf '%s\n' "$h"
            return 0
        fi
    done
    return 1
}

ensure_aur_helper() {
    local helper
    if helper="$(detect_aur_helper)"; then
        ok "AUR helper: $helper"
        return 0
    fi

    info "No AUR helper found — installing yay-bin"
    if ! sudo -v; then
        warn "sudo authentication failed"
        return 1
    fi
    sudo pacman -S --needed --noconfirm base-devel git || return 1

    mkdir -p "$XDG_CACHE_HOME"
    local tmp
    tmp="$(mktemp -d "${XDG_CACHE_HOME}/nebula-yay.XXXXXX")"
    if ! git clone --quiet https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"; then
        rm -rf "$tmp"
        warn "Could not clone yay-bin from the AUR"
        return 1
    fi
    if ! ( cd "$tmp/yay-bin" && makepkg -si --noconfirm ); then
        rm -rf "$tmp"
        warn "Could not build yay-bin"
        return 1
    fi
    rm -rf "$tmp"
    has yay || return 1
    ok "yay-bin installed"
}

# Save values other steps need without parsing JSON in Bash.
save_state() {
    mkdir -p "$NEBULA_STATE_DIR"
    {
        printf 'NEBULA_AUR_HELPER=%q\n' "$(detect_aur_helper || true)"
        printf 'NEBULA_STATE_WRITTEN=%q\n' "$(date +%s)"
    } >"$NEBULA_STATE_FILE"
}

backup_path() {
    local src="$1"
    [[ -e "$src" ]] || return 0
    local bak="${src}.bak.$(date +%Y%m%d-%H%M%S)-$$"
    cp -a "$src" "$bak" || return 1
    ok "Backed up $src → $bak"
}

# ── package manifest ──────────────────────────────────────────────────────────
packages_file() {
    printf '%s/install/packages.txt\n' "$NEBULA_INSTALLER_DIR"
}

list_group() {
    local want="$1" group pkg
    while IFS='|' read -r group pkg; do
        group="${group%%[[:space:]]*}"
        [[ -z "$group" || "$group" == \#* ]] && continue
        pkg="${pkg%%[[:space:]]*}"
        [[ -z "$pkg" ]] && continue
        [[ "$group" == "$want" ]] && printf '%s\n' "$pkg"
    done <"$(packages_file)"
}
