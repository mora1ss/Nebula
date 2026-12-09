#!/usr/bin/env bash
# Steps 7-10 — fonts, Python environment, plugins and the nebula command.

fetch_font() {
    local name="$1" dir="$2"
    shift 2
    if fc-list | grep -qi "$name"; then
        ok "$name already installed."
        return
    fi
    local pair
    for pair in "$@"; do
        curl -L --fail -s "https://raw.githubusercontent.com/google/fonts/main/$dir/${pair%%|*}" \
            -o "$FONTS_DIR/${pair##*|}" || {
            warn "$name download failed."
            return
        }
    done
    ok "$name installed."
}

step_fonts() {
    step_banner "Fonts"

    mkdir -p "$FONTS_DIR"

    fetch_font "Rubik" ofl/rubik \
        "Rubik%5Bwght%5D.ttf|Rubik[wght].ttf" \
        "Rubik-Italic%5Bwght%5D.ttf|Rubik-Italic[wght].ttf"
    fetch_font "Titan One" ofl/titanone "TitanOne-Regular.ttf|TitanOne-Regular.ttf"
    fetch_font "Just Another Hand" apache/justanotherhand "JustAnotherHand-Regular.ttf|JustAnotherHand-Regular.ttf"
    fetch_font "Google Sans Flex" ofl/googlesansflex \
        "GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf|GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
    fetch_font "Literata" ofl/literata \
        "Literata%5Bopsz%2Cwght%5D.ttf|Literata[opsz,wght].ttf" \
        "Literata-Italic%5Bopsz%2Cwght%5D.ttf|Literata-Italic[opsz,wght].ttf"

    fc-cache -f "$FONTS_DIR" >/dev/null
    ok "Font cache refreshed."
}

step_venv() {
    step_banner "Python environment"
    export PATH="$HOME/.local/bin:$PATH"

    mkdir -p "$(dirname "$VENV_DIR")"
    uv venv --clear --prompt nebula "$VENV_DIR" -p 3.12
    uv pip install materialyoucolor Pillow fonttools skia-pathops --python "$VENV_DIR/bin/python"
    ok "Python venv ready at $VENV_DIR"

    local clock_src
    clock_src="$FONTS_DIR/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
    if [[ ! -f "$clock_src" ]]; then
        clock_src="$(fc-list -f '%{file}\n' 'Google Sans Flex' | grep -m1 'GoogleSansFlex\[' || true)"
    fi
    if [[ -f "$clock_src" && ! -f "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" ]]; then
        if "$VENV_DIR/bin/python" "$NEBULA_REPO_DIR/scripts/flex_clock_font.py" "$clock_src" "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf"; then
            fc-cache -f "$FONTS_DIR" >/dev/null
            ok "Google Sans Flex Clock generated."
        else
            warn "Google Sans Flex Clock generation failed."
        fi
    fi
}

step_plugins() {
    step_banner "Plugins"

    if [[ -f "$PLUGIN_DIR/build.sh" ]]; then
        bash "$PLUGIN_DIR/build.sh"
        ok "WfRecorder plugin built."
    else
        warn "No build.sh at $PLUGIN_DIR — screen recording may not work."
    fi

    if [[ -f "$NEBULA_PLUGIN_DIR/build.sh" ]]; then
        bash "$NEBULA_PLUGIN_DIR/build.sh"
        ok "Nebula plugin built."
    else
        warn "No build.sh at $NEBULA_PLUGIN_DIR — stats, sparklines and shapes need it."
    fi
}

step_nebula() {
    step_banner "nebula command"

    local bin="/usr/local/bin/nebula"
    if [[ -f "$LAUNCHER_DIR/build.sh" ]]; then
        bash "$LAUNCHER_DIR/build.sh"
        if [[ -x "$LAUNCHER_DIR/build/nebula" ]]; then
            sudo install -Dm755 "$LAUNCHER_DIR/build/nebula" "$bin"
        fi
    fi

    if [[ -x "$bin" ]] && cmp -s "$LAUNCHER_DIR/build/nebula" "$bin"; then
        if [[ -L "$HOME/.local/bin/nebula" ]]; then
            rm -f "$HOME/.local/bin/nebula"
        fi
        ok "nebula installed to $bin (run \`nebula help\`)."
    else
        mkdir -p "$HOME/.local/bin"
        ln -sfn "$INSTALL_DIR/bin/nebula" "$HOME/.local/bin/nebula"
        warn "nebula was not installed to $bin — linked ~/.local/bin/nebula instead."
    fi

    local migrated
    migrated="$("$INSTALL_DIR/bin/nebula" migrate --quiet 2>/dev/null || true)"
    [[ -n "$migrated" ]] && ok "Settings moved to $XDG_CONFIG_HOME/nebula, history to $XDG_STATE_HOME/nebula"
    return 0
}
