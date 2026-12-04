#!/usr/bin/env bash
# Step 1 — system checks, optional pacman -Syu, base tools and AUR helper.

step_prepare() {
    step_banner "Preparing system"

    [[ "$(id -u)" -eq 0 ]] && die "Run as your normal user, NOT as root."
    has pacman || die "pacman not found — this installer is for Arch Linux only."

    mkdir -p "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME"

    local ver=""
    if has Hyprland; then
        ver="$(Hyprland --version 2>/dev/null | sed -n 's/^Hyprland \([0-9][0-9.]*\).*/\1/p' | head -n1)"
    fi
    if [[ -n "$ver" && "$(printf '%s\n%s\n' 0.56 "$ver" | sort -V | head -n1)" != "0.56" ]]; then
        if [[ "$NEBULA_SKIP_SYSUPDATE" == "1" ]]; then
            die "Hyprland $ver is older than 0.56 and the system update is disabled. Update Hyprland first."
        fi
        warn "Hyprland $ver is older than 0.56 — the system update below should fix it."
    elif [[ -n "$ver" ]]; then
        ok "Hyprland $ver detected."
    else
        info "Hyprland not found now (common on TTY installs)."
    fi

    if [[ "$NEBULA_SKIP_SYSUPDATE" == "1" ]]; then
        info "System update skipped (requested)."
    else
        info "Updating system packages (pacman -Syu)…"
        sudo pacman -Syu --noconfirm
        ok "System updated."
    fi

    info "Installing base tools…"
    sudo pacman -S --needed --noconfirm git rsync
    ok "git and rsync ready."

    ensure_aur_helper || warn "AUR helper is not available yet; the AUR step will retry."
    save_state
}
