#!/usr/bin/env bash
# Step 12 — SDDM theme and login manager (optional).

step_sddm() {
    if [[ "$NEBULA_SDDM" != "1" ]]; then
        info "SDDM disabled — package, theme and service left untouched."
        return 0
    fi

    step_banner "SDDM login manager"

    if ! has sddm; then
        info "Installing SDDM…"
        sudo pacman -S --needed --noconfirm sddm || die "Could not install SDDM."
    fi

    local src="$NEBULA_REPO_DIR/config/sddm/nebula"
    local dst="/usr/share/sddm/themes/nebula"
    local conf_dir="/etc/sddm.conf.d"
    local conf="$conf_dir/nebula.conf"

    if [[ ! -d "$src" ]]; then
        warn "SDDM theme source not found at $src; skipping."
        return 0
    fi

    sudo install -d "$dst"
    sudo cp -a "$src/." "$dst/"
    sudo chmod -R a+rX "$dst"
    ok "Theme installed → $dst"

    sudo install -d "$conf_dir"
    printf '[Theme]\nCurrent=nebula\n' | sudo tee "$conf" >/dev/null
    ok "SDDM config written → $conf"

    # Enable for the next boot only; never stop the current session's DM.
    if sudo systemctl enable sddm.service 2>/dev/null; then
        ok "sddm.service enabled (takes effect on next reboot)."
    else
        warn "Could not enable sddm.service."
    fi

    local dm
    for dm in gdm gdm3 lightdm lxdm lxdm-gtk3 greetd ly emptty; do
        if systemctl is-enabled "$dm.service" >/dev/null 2>&1; then
            if sudo systemctl disable "$dm.service" 2>/dev/null; then
                ok "$dm.service disabled for the next reboot (not stopped now)."
            else
                warn "Could not disable $dm.service; check DM conflicts before rebooting."
            fi
        fi
    done

    info "SDDM is configured but was NOT started. It will be ready after a reboot."
}
