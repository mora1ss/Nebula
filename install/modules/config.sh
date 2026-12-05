#!/usr/bin/env bash
# Steps 15-19 — shell environment, matugen templates, Hyprland, terminal and icons.

ENV_BLOCK="
# Nebula shell
export NEBULA_VENV=\"$VENV_DIR\"
export QML_IMPORT_PATH=\"\$HOME/.local/lib/qt6/qml:\${QML_IMPORT_PATH:-}\"
export EDITOR=\"zeditor\"
export VISUAL=\"zeditor\"
"

patch_profile() {
    local file="$1"
    [[ -f "$file" ]] || return 0
    if grep -q "NEBULA_VENV" "$file"; then
        local changed=false
        if ! grep -q '^export EDITOR=' "$file"; then
            if grep -q '^export QML_IMPORT_PATH=' "$file"; then
                sed -i '/^export QML_IMPORT_PATH=/a export EDITOR="zeditor"' "$file"
            else
                printf 'export EDITOR="zeditor"\n' >>"$file"
            fi
            changed=true
        fi
        if ! grep -q '^export VISUAL=' "$file"; then
            if grep -q '^export EDITOR="zeditor"' "$file"; then
                sed -i '/^export EDITOR="zeditor"/a export VISUAL="zeditor"' "$file"
            else
                printf 'export VISUAL="zeditor"\n' >>"$file"
            fi
            changed=true
        fi
        if [[ "$changed" == true ]]; then
            ok "Updated editor env in: $file"
        else
            ok "Already patched: $file"
        fi
    else
        printf '%s\n' "$ENV_BLOCK" >>"$file"
        ok "Patched: $file"
    fi
}

step_shell_env() {
    step_banner "Shell environment"
    patch_profile "$HOME/.bashrc"
    patch_profile "$HOME/.zshrc"
    patch_profile "$HOME/.profile"
}

step_matugen() {
    step_banner "Colour templates"

    local dir="$XDG_CONFIG_HOME/matugen"
    local src="$NEBULA_REPO_DIR/config/matugen"
    mkdir -p "$dir/templates"
    rsync -a --update "$src/templates/" "$dir/templates/"
    if [[ -f "$dir/music_config.toml" ]]; then
        ok "music_config.toml already present."
    elif [[ -f "$src/music_config.toml" ]]; then
        cp "$src/music_config.toml" "$dir/music_config.toml"
        ok "Created $dir/music_config.toml"
    else
        warn "music_config.toml not found in $src"
    fi
    ok "Templates in $dir/templates"
}

step_hyprland() {
    step_banner "Hyprland config"

    local own=false
    [[ -f "$HYPR_DIR/hyprland.lua" ]] && own=true

    if [[ -d "$HYPR_DIR" ]]; then
        backup_path "$HYPR_DIR"
    fi

    if [[ "$own" == true ]]; then
        info "Existing hyprland.lua found — keeping your config and adding only Nebula's files."
    else
        mkdir -p "$HYPR_DIR/lua"
        cp "$NEBULA_REPO_DIR/config/hypr/hyprland.lua" "$HYPR_DIR/"
        local f
        for f in "$NEBULA_REPO_DIR/config/hypr/lua/"*.lua; do
            [[ -e "$f" ]] || continue
            [[ "$(basename "$f")" == "colors.lua" && -f "$HYPR_DIR/lua/colors.lua" ]] && continue
            cp "$f" "$HYPR_DIR/lua/"
        done
    fi

    mkdir -p "$HYPR_DIR/nebula"
    local keys=true
    if [[ "$own" == true ]] && ! "$INSTALL_DIR/bin/nebula" hypr status "$HYPR_DIR/nebula/keybinds.lua" 2>/dev/null | grep -q '"required": true'; then
        keys=false
    fi

    local f
    for f in "$NEBULA_REPO_DIR/config/hypr/nebula/"*.lua; do
        [[ -e "$f" ]] || continue
        [[ "$(basename "$f")" == "keybinds.lua" && "$keys" != true ]] && continue
        cp "$f" "$HYPR_DIR/nebula/"
    done

    local nebula_cmd="nebula"
    [[ -x /usr/local/bin/nebula ]] || nebula_cmd="$HOME/.local/bin/nebula"
    if [[ "$nebula_cmd" != "nebula" ]]; then
        sed -i "s|\"nebula start\"|\"$nebula_cmd start\"|" "$HYPR_DIR/nebula/autostart.lua"
    fi

    local -a files=(environment autostart rules)
    [[ "$keys" == true ]] && files+=(keybinds)
    local name
    for name in "${files[@]}"; do
        "$INSTALL_DIR/bin/nebula" hypr require "$HYPR_DIR/nebula/$name.lua" >/dev/null \
            || warn "Could not add $name.lua to hyprland.lua"
    done
    [[ "$keys" != true ]] && info "Nebula's shortcuts were not added, so they cannot clash with yours. \`nebula setup\` can add them."
    ok "Hyprland files → $HYPR_DIR"
}

step_terminal() {
    step_banner "Terminal: kitty, Starship, fastfetch"

    local kitty="$XDG_CONFIG_HOME/kitty"
    local fetch="$XDG_CONFIG_HOME/fastfetch"

    backup_path "$kitty"
    backup_path "$fetch"
    backup_path "$XDG_CONFIG_HOME/starship.toml"

    mkdir -p "$kitty" "$fetch/imgs"
    cp "$NEBULA_REPO_DIR/config/kitty/kitty.conf" "$kitty/"
    [[ -f "$kitty/colors.conf" ]] || cp "$NEBULA_REPO_DIR/config/kitty/colors.conf" "$kitty/"
    cp "$NEBULA_REPO_DIR/config/fastfetch/config.jsonc" "$fetch/config.jsonc"
    cp "$NEBULA_REPO_DIR/config/fastfetch/imgs/"* "$fetch/imgs/"
    cp "$NEBULA_REPO_DIR/config/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
    ok "kitty.conf → $kitty, starship.toml → $XDG_CONFIG_HOME, fastfetch config → $fetch"

    local shell rc extra
    for shell in bash zsh; do
        rc="$HOME/.${shell}rc"
        [[ -f "$rc" ]] || continue
        extra=()
        [[ "$shell" == "zsh" ]] && extra=("$XDG_CONFIG_HOME/zshrc")
        if grep -rqs "starship init" "$rc" "${extra[@]}"; then
            ok "Starship already started in $rc"
        else
            printf '\n# Starship prompt\ncommand -v starship >/dev/null && eval "$(starship init %s)"\n' "$shell" >>"$rc"
            ok "Starship added to $rc"
        fi
    done

    local fish_rc="$HOME/.config/fish/config.fish"
    if [[ -f "$fish_rc" ]]; then
        if grep -Eq '^[[:space:]]*function[[:space:]]+fish_greeting([[:space:]]|$)' "$fish_rc"; then
            ok "fish_greeting already defined in $fish_rc (leaving as-is)"
        else
            printf '\n# Nebula: disable fastfetch greeting on terminal startup (run `fastfetch` manually)\nfunction fish_greeting\nend\n' >>"$fish_rc"
            ok "Disabled fastfetch greeting in $fish_rc"
        fi
    fi
}

step_icons() {
    step_banner "Default icon theme"

    local theme="Papirus-Dark"
    mkdir -p "$XDG_CONFIG_HOME/qt6ct" "$XDG_CONFIG_HOME/qt5ct" \
        "$XDG_CONFIG_HOME/gtk-3.0" "$XDG_CONFIG_HOME/gtk-4.0"

    local f
    for f in "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf" "$XDG_CONFIG_HOME/qt5ct/qt5ct.conf"; do
        if [[ -f "$f" ]]; then
            if grep -q '^icon_theme=' "$f"; then
                sed -i "s/^icon_theme=.*/icon_theme=$theme/" "$f"
            elif grep -q '^\[Appearance\]' "$f"; then
                sed -i "/^\[Appearance\]/a icon_theme=$theme" "$f"
            fi
        else
            printf '[Appearance]\nicon_theme=%s\n' "$theme" >"$f"
        fi
    done

    for f in "$XDG_CONFIG_HOME/gtk-3.0/settings.ini" "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"; do
        if [[ -f "$f" ]]; then
            if grep -q '^gtk-icon-theme-name=' "$f"; then
                sed -i "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$theme/" "$f"
            elif grep -q '^\[Settings\]' "$f"; then
                sed -i "/^\[Settings\]/a gtk-icon-theme-name=$theme" "$f"
            fi
        else
            printf '[Settings]\ngtk-icon-theme-name=%s\n' "$theme" >"$f"
        fi
    done

    if has gsettings; then
        gsettings set org.gnome.desktop.interface icon-theme "$theme" >/dev/null 2>&1 || true
    fi
    ok "Default icon theme set to $theme"
}

step_finalize() {
    step_banner "Finalizing"
    ok "Nebula installation steps complete."
    if [[ -n "$NEBULA_LOG_FILE" ]]; then
        info "Full log: $NEBULA_LOG_FILE"
    fi
    return 0
}
