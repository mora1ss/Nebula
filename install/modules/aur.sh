#!/usr/bin/env bash
# Step 4 — AUR packages.

aur_progress_monitor() {
    local total="$1"; shift
    local -a pkgs=("$@")
    while true; do
        local done_count
        done_count="$( { pacman -Qq -- "${pkgs[@]}" 2>/dev/null || true; } | wc -l | tr -d ' ')"
        printf '[PROGRESS] %s/%s\n' "${done_count:-0}" "$total"
        sleep 1
    done
}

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
        local total="${#pkgs[@]}" monitor_pid=""
        progress 0 "$total"
        info "Installing AUR packages (${pkgs[*]})…"
        aur_progress_monitor "$total" "${pkgs[@]}" &
        monitor_pid=$!
        if ! "$helper" -S --needed --noconfirm "${pkgs[@]}"; then
            kill "$monitor_pid" 2>/dev/null || true
            wait "$monitor_pid" 2>/dev/null || true
            warn "Batch AUR install failed — retrying one package at a time."
            local pkg done_count=0
            for pkg in "${pkgs[@]}"; do
                "$helper" -S --needed --noconfirm "$pkg" || warn "Failed AUR package: $pkg"
                done_count=$((done_count + 1))
                progress "$done_count" "$total"
            done
        else
            kill "$monitor_pid" 2>/dev/null || true
            wait "$monitor_pid" 2>/dev/null || true
            progress "$total" "$total"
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
