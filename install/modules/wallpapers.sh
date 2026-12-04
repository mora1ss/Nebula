#!/usr/bin/env bash
# Step 11 — wallpaper pack.

step_wallpapers() {
    step_banner "Wallpapers"
    mkdir -p "$WALLPAPER_DIR"
    ok "Wallpaper directory → $WALLPAPER_DIR"

    local work images=()
    work="$(mktemp -d "$XDG_CACHE_HOME/nebula-wallpapers.XXXXXX")"
    info "Fetching mora1ss/shell-wallpapers…"
    if git clone --depth 1 --quiet https://github.com/mora1ss/shell-wallpapers.git "$work/repo"; then
        if [[ -d "$work/repo/images" ]]; then
            mapfile -t images < <(
                find "$work/repo/images" -maxdepth 1 -type f \
                    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
                       -o -iname '*.webp' -o -iname '*.avif' \) | sort
            )
        else
            warn "shell-wallpapers has no images/ directory — skipping."
        fi
    else
        warn "Could not clone shell-wallpapers — skipping."
    fi

    local -a chosen=()
    if [[ "${#images[@]}" -gt 0 ]]; then
        if [[ "$NEBULA_WALLPAPERS" == "random" ]]; then
            mapfile -t chosen < <(printf '%s\n' "${images[@]}" | shuf -n 3)
            info "Selected 3 random wallpapers."
        else
            chosen=("${images[@]}")
            info "Installing the full wallpaper pack (${#chosen[@]} images)…"
        fi
    fi

    local total="${#chosen[@]}" idx=0
    progress 0 "$total"
    local img
    for img in "${chosen[@]}"; do
        cp -n "$img" "$WALLPAPER_DIR/" 2>/dev/null || true
        idx=$((idx + 1))
        progress "$idx" "$total"
    done

    rm -rf "$work"

    local default="$NEBULA_REPO_DIR/assets/wallpapers/nebula-default.jpg"
    if [[ -f "$default" ]]; then
        cp -n "$default" "$WALLPAPER_DIR/" 2>/dev/null || true
        ok "nebula-default.jpg available as default/fallback."
    else
        warn "Could not find nebula-default.jpg fallback."
    fi

    if [[ "$NEBULA_WALLPAPERS" == "random" ]]; then
        ok "Wallpaper pack ready → $WALLPAPER_DIR (3 random + default)."
    else
        ok "Wallpaper pack ready → $WALLPAPER_DIR."
    fi
}
