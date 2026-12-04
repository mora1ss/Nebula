#!/usr/bin/env bash
# Steps 13-14 — systemd services and user groups.

step_services() {
    step_banner "Systemd services"

    local svc
    for svc in pipewire wireplumber; do
        if systemctl --user enable --now "$svc" 2>/dev/null; then
            ok "$svc (user)"
        else
            warn "Could not enable $svc"
        fi
    done

    for svc in NetworkManager bluetooth upower; do
        if sudo systemctl enable --now "$svc" 2>/dev/null; then
            ok "$svc (system)"
        else
            warn "Could not enable $svc"
        fi
    done
}

step_groups() {
    step_banner "User groups"
    sudo usermod -aG video,input "$(whoami)"
    ok "Added $(whoami) to video and input."
}
