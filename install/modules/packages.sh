#!/usr/bin/env bash
# Step 3 — pacman packages and the uv toolchain.

pacman_progress_monitor() {
    local total="$1"; shift
    local -a pkgs=("$@")
    while true; do
        local done_count
        done_count="$( { pacman -Qq -- "${pkgs[@]}" 2>/dev/null || true; } | wc -l | tr -d ' ')"
        printf '[PROGRESS] %s/%s\n' "${done_count:-0}" "$total"
        sleep 1
    done
}

step_packages() {
    step_banner "Pacman packages"

    local -a pkgs=() opt=()
    mapfile -t pkgs < <(list_group base)

    if pacman -Qq quickshell-git >/dev/null 2>&1; then
        info "quickshell-git is installed — skipping quickshell."
    else
        mapfile -t -O "${#pkgs[@]}" pkgs < <(list_group quickshell)
    fi

    if [[ "$NEBULA_SDDM" == "1" ]]; then
        mapfile -t -O "${#pkgs[@]}" pkgs < <(list_group sddm)
    else
        info "SDDM disabled — its package is not included."
    fi

    mapfile -t opt < <(list_group opt)
    mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | awk 'NF && !seen[$0]++')

    local total="${#pkgs[@]}" idx=0 monitor_pid=""
    progress 0 "$total"
    info "Installing ${total} packages…"
    pacman_progress_monitor "$total" "${pkgs[@]}" &
    monitor_pid=$!
    if ! sudo pacman -S --needed --noconfirm "${pkgs[@]}"; then
        kill "$monitor_pid" 2>/dev/null || true
        wait "$monitor_pid" 2>/dev/null || true
        die "pacman failed to install the required packages."
    fi
    kill "$monitor_pid" 2>/dev/null || true
    wait "$monitor_pid" 2>/dev/null || true
    idx=$total
    progress "$idx" "$total"
    ok "Required packages installed."

    if [[ "${#opt[@]}" -gt 0 ]]; then
        info "Installing optional packages (${opt[*]})…"
        if ! sudo pacman -S --needed --noconfirm "${opt[@]}"; then
            warn "Optional packages failed: ${opt[*]}"
        else
            ok "Optional packages installed."
        fi
    fi

    if ! has uv; then
        info "Installing uv (direct binary download)…"
        local arch tmp
        arch="$(uname -m)-unknown-linux-gnu"
        tmp="/tmp/uv-${arch}.tar.gz"
        mkdir -p "$HOME/.local/bin"
        curl -LsSf "https://github.com/astral-sh/uv/releases/latest/download/uv-${arch}.tar.gz" -o "$tmp" \
            || die "Could not download uv."
        tar -xzf "$tmp" -C /tmp/ \
            || die "Could not unpack uv."
        install -m755 "/tmp/uv-${arch}/uv" "$HOME/.local/bin/uv"
        install -m755 "/tmp/uv-${arch}/uvx" "$HOME/.local/bin/uvx"
        rm -rf "$tmp" "/tmp/uv-${arch}"
        export PATH="$HOME/.local/bin:$PATH"
    fi
    ok "uv: $(uv --version 2>/dev/null || echo 'installed')"
}
