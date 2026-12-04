#!/usr/bin/env bash
# Runs one installer step. tui.py invokes this once per step so the interface
# can show live output and handle failures.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=common.sh
source "$HERE/common.sh"
# shellcheck source=prepare.sh
source "$HERE/prepare.sh"
# shellcheck source=source.sh
source "$HERE/source.sh"
# shellcheck source=packages.sh
source "$HERE/packages.sh"
# shellcheck source=aur.sh
source "$HERE/aur.sh"
# shellcheck source=ski.sh
source "$HERE/ski.sh"
# shellcheck source=assets.sh
source "$HERE/assets.sh"
# shellcheck source=wallpapers.sh
source "$HERE/wallpapers.sh"
# shellcheck source=sddm.sh
source "$HERE/sddm.sh"
# shellcheck source=services.sh
source "$HERE/services.sh"
# shellcheck source=config.sh
source "$HERE/config.sh"
# shellcheck source=uninstall.sh
source "$HERE/uninstall.sh"

ALL_STEPS=(
    prepare source packages aur ski defaults fonts venv plugins nebula
    wallpapers sddm services groups shell_env matugen hyprland terminal icons finalize
)

dispatch() {
    case "$1" in
        prepare)       step_prepare ;;
        source)        step_source ;;
        packages)      step_packages ;;
        aur)           step_aur ;;
        ski)           step_ski ;;
        defaults)      step_defaults ;;
        fonts)         step_fonts ;;
        venv)          step_venv ;;
        plugins)       step_plugins ;;
        nebula)        step_nebula ;;
        wallpapers)    step_wallpapers ;;
        sddm)          step_sddm ;;
        services)      step_services ;;
        groups)        step_groups ;;
        shell_env)     step_shell_env ;;
        matugen)       step_matugen ;;
        hyprland)      step_hyprland ;;
        terminal)      step_terminal ;;
        icons)         step_icons ;;
        finalize)      step_finalize ;;
        uninstall)     step_uninstall ;;
        *)             printf 'Unknown step: %s\n' "$1" >&2; exit 2 ;;
    esac
}

if [[ "${1:-}" == "all" ]]; then
    if [[ "$NEBULA_ACTION" == "uninstall" ]]; then
        dispatch uninstall
        exit 0
    fi
    for step in "${ALL_STEPS[@]}"; do
        if [[ "$step" == "sddm" && "$NEBULA_SDDM" != "1" ]]; then
            info "SDDM disabled — skipping its step."
            continue
        fi
        dispatch "$step"
    done
    exit 0
fi

if [[ -z "${1:-}" ]]; then
    printf 'usage: %s <step|all>\n' "$0" >&2
    exit 2
fi
dispatch "$1"
