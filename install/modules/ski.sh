#!/usr/bin/env bash
# Step 5/6 — Ski file manager plus default app associations.

SKI_REPO="ilyamiro/Ski"
SKI_PREFIX="/usr/local"
SKI_STAMP="$XDG_STATE_HOME/nebula/ski-version"

ski_stage_install() {
    local stage="$1" prefix="$2" name

    sudo install -Dm755 "$stage/usr/bin/ski" "$prefix/bin/ski" || return 1
    sudo install -Dm644 "$stage/usr/share/applications/ski.desktop" "$prefix/share/applications/ski.desktop" || return 1
    sudo install -Dm644 "$stage/usr/share/icons/hicolor/scalable/apps/ski.svg" "$prefix/share/icons/hicolor/scalable/apps/ski.svg" || return 1
    sudo install -Dm644 "$stage/usr/share/xdg-desktop-portal/portals/ski.portal" "$prefix/share/xdg-desktop-portal/portals/ski.portal" || return 1
    sudo mkdir -p -m 755 "$prefix/share/dbus-1/services" || return 1
    for name in org.freedesktop.impl.portal.desktop.ski org.freedesktop.FileManager1; do
        sed "s|/usr/bin/ski|$prefix/bin/ski|" "$stage/usr/share/dbus-1/services/$name.service" \
            | sudo tee "$prefix/share/dbus-1/services/$name.service" >/dev/null || return 1
    done
    sudo install -Dm644 "$stage/usr/share/licenses/ski/LICENSE" "$prefix/share/licenses/ski/LICENSE" || return 1
}

ski_configure_defaults() {
    command -v ski >/dev/null 2>&1 || return 0

    if command -v xdg-mime >/dev/null 2>&1; then
        xdg-mime default ski.desktop inode/directory 2>/dev/null || true
        ok "Default file manager set to Ski (inode/directory)"
    fi

    local conf_dir="$XDG_CONFIG_HOME/xdg-desktop-portal"
    local conf="$conf_dir/portals.conf"
    local key="org.freedesktop.impl.portal.FileChooser"
    mkdir -p "$conf_dir"
    if [[ ! -f "$conf" ]]; then
        printf '[preferred]\n%s=ski\n' "$key" >"$conf"
    elif grep -q "^$key=" "$conf"; then
        sed -i "s|^$key=.*|$key=ski|" "$conf"
    elif grep -q '^\[preferred\]' "$conf"; then
        sed -i "/^\[preferred\]/a $key=ski" "$conf"
    else
        printf '\n[preferred]\n%s=ski\n' "$key" >>"$conf"
    fi
    ok "XDG portal FileChooser set to Ski"

    local env_dir="$XDG_CONFIG_HOME/environment.d"
    mkdir -p "$env_dir"
    printf 'GTK_USE_PORTAL=1\n' >"$env_dir/nebula-portal.conf"
    ok "GTK_USE_PORTAL=1 written to $env_dir/nebula-portal.conf"
}

configure_image_viewer_defaults() {
    local desktop="swayimg.desktop"
    local apps_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
    local src="$NEBULA_REPO_DIR/assets/applications/swayimg.desktop"
    local swayimg_cfg_src="$NEBULA_REPO_DIR/config/swayimg/init.lua"
    local swayimg_cfg_dir="$XDG_CONFIG_HOME/swayimg"

    # Install a local override without NoDisplay so "Open With" shows swayimg
    # even when the package ships NoDisplay=true (Ski filters NoDisplay apps).
    if [[ -f "$src" ]]; then
        mkdir -p "$apps_dir"
        install -Dm644 "$src" "$apps_dir/$desktop"
        ok "Swayimg desktop override installed ($apps_dir/$desktop)"
    else
        warn "Swayimg desktop override not found at $src"
    fi

    if [[ -f "$swayimg_cfg_src" ]]; then
        mkdir -p "$swayimg_cfg_dir"
        backup_path "$swayimg_cfg_dir/init.lua"
        install -Dm644 "$swayimg_cfg_src" "$swayimg_cfg_dir/init.lua"
        ok "Swayimg config installed ($swayimg_cfg_dir/init.lua)"
    else
        warn "Swayimg config not found at $swayimg_cfg_src"
    fi

    if command -v xdg-mime >/dev/null 2>&1; then
        local mimes=(
            image/avif image/bmp image/gif image/heif image/jpeg image/jpg image/jxl
            image/pbm image/pjpeg image/png image/svg+xml image/tiff image/webp
            image/x-bmp image/x-exr image/x-png image/x-portable-anymap
            image/x-portable-bitmap image/x-portable-graymap image/x-portable-pixmap
            image/x-targa image/x-tga
        )
        xdg-mime default "$desktop" "${mimes[@]}" 2>/dev/null || true
        ok "Default image viewer set to Swayimg"
    fi

    command -v update-desktop-database >/dev/null 2>&1 \
        && update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
}

configure_editor_defaults() {
    local desktop="dev.zed.Zed.desktop"
    local apps_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

    if ! command -v zeditor >/dev/null 2>&1 && [[ ! -f "/usr/share/applications/$desktop" ]] && [[ ! -f "$apps_dir/$desktop" ]]; then
        warn "Zed not found — skipping default editor setup"
        return 0
    fi

    if command -v xdg-mime >/dev/null 2>&1; then
        local mimes=(
            text/plain text/markdown text/x-python text/x-csrc
            application/json application/x-shellscript
        )
        xdg-mime default "$desktop" "${mimes[@]}" 2>/dev/null || true
        ok "Default editor set to Zed ($desktop)"
    fi

    local env_dir="$XDG_CONFIG_HOME/environment.d"
    mkdir -p "$env_dir"
    printf 'EDITOR=zeditor\nVISUAL=zeditor\n' >"$env_dir/nebula-editor.conf"
    ok "EDITOR/VISUAL set to zeditor ($env_dir/nebula-editor.conf)"
}

step_ski() {
    step_banner "Ski file manager"

    if [[ "$(uname -m)" != "x86_64" ]]; then
        warn "Ski prebuilt packages are x86_64 only — skipping."
        return 0
    fi

    local current=""
    [[ -x "$(command -v ski 2>/dev/null)" && -f "$SKI_STAMP" ]] && current="$(cat "$SKI_STAMP" 2>/dev/null || true)"

    local json tag url sums
    json="$(curl -fsSL --connect-timeout 15 --retry 3 "https://api.github.com/repos/$SKI_REPO/releases/latest" 2>/dev/null || true)"
    tag="$(jq -r '.tag_name // empty' <<<"$json" 2>/dev/null || true)"
    url="$(jq -r '[.assets[] | select(.name | test("x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // empty' <<<"$json" 2>/dev/null || true)"
    sums="$(jq -r '[.assets[] | select(.name == "SHA256SUMS")][0].browser_download_url // empty' <<<"$json" 2>/dev/null || true)"

    if [[ -z "$tag" || -z "$url" ]]; then
        warn "Could not resolve the Ski release from GitHub — skipping."
        return 0
    fi
    if [[ -n "$current" && "${tag#v}" == "$current" ]]; then
        ok "Ski ${current} already installed."
        ski_configure_defaults
        return 0
    fi

    info "Installing Ski ${tag#v} from $SKI_REPO…"
    mkdir -p "$XDG_CACHE_HOME"
    local work archive
    work="$(mktemp -d "$XDG_CACHE_HOME/nebula-ski.XXXXXX")"
    archive="$work/${url##*/}"

    if ! curl -fL# --connect-timeout 15 --retry 3 "$url" -o "$archive"; then
        warn "Could not download Ski — skipping."
        rm -rf "$work"
        return 0
    fi

    local verified=true
    if [[ -n "$sums" ]] && curl -fsSL --connect-timeout 15 --retry 3 "$sums" -o "$work/SHA256SUMS"; then
        if ! ( cd "$work" && grep -F " ${archive##*/}" SHA256SUMS | sha256sum -c --quiet - ); then
            warn "Ski checksum verification failed — skipping."
            verified=false
        fi
    fi

    if [[ "$verified" == true ]]; then
        mkdir -p "$work/stage"
        if tar -xzf "$archive" -C "$work/stage" && ski_stage_install "$work/stage" "$SKI_PREFIX"; then
            mkdir -p "$(dirname "$SKI_STAMP")"
            printf '%s\n' "${tag#v}" >"$SKI_STAMP"
            ok "Ski ${tag#v} installed."
            command -v update-desktop-database >/dev/null 2>&1 && sudo update-desktop-database "$SKI_PREFIX/share/applications" >/dev/null 2>&1 || true
            command -v gtk-update-icon-cache >/dev/null 2>&1 && sudo gtk-update-icon-cache -qf "$SKI_PREFIX/share/icons/hicolor" >/dev/null 2>&1 || true
            ski_configure_defaults
        else
            warn "Ski installation failed."
        fi
    fi
    rm -rf "$work"
}

step_defaults() {
    step_banner "File manager and editor defaults"
    ski_configure_defaults
    configure_image_viewer_defaults
    configure_editor_defaults
}
