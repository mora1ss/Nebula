#!/usr/bin/env bash
# Step 4 — AUR packages.

step_aur() {
    step_banner "AUR packages"

    local helper
    if ! helper="$(detect_aur_helper)"; then
        warn "No AUR helper found — trying to install yay-bin."
        ensure_aur_helper || die "Could not install an AUR helper."
        helper="$(detect_aur_helper)" || die "AUR helper still not available."
    fi
    ok "Using $helper."

    local -a pkgs=() opt=()
    mapfile -t pkgs < <(list_group aur)
    mapfile -t opt < <(list_group auropt)

    if [[ "${#pkgs[@]}" -gt 0 ]]; then
        info "Installing AUR packages (${pkgs[*]})…"
        if ! "$helper" -S --needed --noconfirm "${pkgs[@]}"; then
            warn "Batch AUR install failed — retrying one package at a time."
            local pkg
            for pkg in "${pkgs[@]}"; do
                "$helper" -S --needed --noconfirm "$pkg" || warn "Failed AUR package: $pkg"
            done
        fi
        ok "AUR packages finished."
    fi

    if [[ "${#opt[@]}" -gt 0 ]]; then
        info "Installing optional AUR packages (${opt[*]})…"
        if ! "$helper" -S --needed --noconfirm "${opt[@]}"; then
            warn "Optional AUR packages failed: ${opt[*]}"
        fi
    fi

    save_state
}
