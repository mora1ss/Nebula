# shellcheck shell=bash
# shellcheck disable=SC1010,SC2034,SC2154 # result done, and names the other setup files use
# CachyOS adapter (Arch family). Uses official Arch/CachyOS repositories first; AUR only as an
# explicitly confirmed optional fallback, and never under -y.

CACHY_SYNC_CACHE=()

distro_banner_info() { printf '%s · %s' "$(distro_display_name)" "$USER"; }
distro_check_prereqs() { command -v pacman >/dev/null || die "pacman not found."; }
distro_install_gum() {
    if (( ${DRY_RUN:-0} )); then dry "install gum"; return 0; fi
    # shellcheck disable=SC2024 # The log is yours: written by this shell, not by sudo
    sudo pacman -S --needed --noconfirm gum >>"$LOG" 2>&1
}
distro_gum_description() { printf 'small, from the CachyOS repositories'; }
distro_package_system_check() { return 0; }
distro_remove_hint() { printf 'sudo pacman -Rns hyprland quickshell'; }
distro_has_pkg() { pacman -T "$1" >/dev/null 2>&1; }
distro_codecs_component_label() {
    printf 'Multimedia codecs — full ffmpeg · VA-API video drivers (needs sudo)'
}

# Whether a package is in the configured sync repositories (official Arch/CachyOS). Cached for the run.
cachyos_sync_available() {
    local pkg=$1 i
    for i in "${!CACHY_SYNC_CACHE[@]}"; do
        [[ ${CACHY_SYNC_CACHE[i]} == "$pkg=1" ]] && return 0
        [[ ${CACHY_SYNC_CACHE[i]} == "$pkg=0" ]] && return 1
    done
    if pacman -Si "$pkg" >/dev/null 2>&1; then
        CACHY_SYNC_CACHE+=("$pkg=1"); return 0
    fi
    CACHY_SYNC_CACHE+=("$pkg=0"); return 1
}

# Packages from the manifest that aren't installed and are available from sync repos.
# Arch-only optional packages (flagged arch-aur) that aren't in CachyOS/Arch repos are left out
# here: they're reported/offered separately so a missing optional package never blocks the install.
missing_packages() {
    local -a want=()
    local p flags
    while IFS='|' read -r p flags; do
        if [[ " $flags " == *" arch-aur "* ]] && ! cachyos_sync_available "$p"; then
            continue
        fi
        want+=("$p")
    done < <(manifest_packages_for_distro cachyos base --with-flags)
    (( ${#want[@]} )) || return 0
    local out; out=$(pacman -T "${want[@]}" 2>/dev/null) || true
    printf '%s\n' "$out" | sed '/^[[:space:]]*$/d'
}

ensure_repos() {
    local failed=0 repos="" req
    if ! command -v pacman >/dev/null; then err "pacman not found"; return 1; fi
    if command -v pacman-conf >/dev/null; then
        repos=$(pacman-conf --repo-list 2>/dev/null || true)
        if [[ -n $repos ]]; then
            for req in core extra; do
                grep -qx "$req" <<<"$repos" || { err "Pacman repository '$req' is not enabled in /etc/pacman.conf"; failed=1; }
            done
            grep -q '^cachyos' <<<"$repos" || info "CachyOS repositories aren't listed in pacman.conf; using the configured repositories"
            # Steam comes from multilib. Don't edit pacman.conf automatically: warn with the manual step.
            if ! has_pkg steam && ! grep -qx multilib <<<"$repos"; then
                warn "The multilib repository is disabled: Steam needs it. Enable [multilib] in /etc/pacman.conf, then run: sudo pacman -Sy"
            fi
        fi
    fi
    if (( failed )); then return 1; fi
    ok "CachyOS repositories (pacman)"
}

install_packages() {
    (( $# )) || return 0
    if spin "Installing $# package(s)" sudo pacman -S --needed --noconfirm "$@"; then return 0; fi
    warn "Trying again without the packages that can't be installed"
    local p
    for p in "$@"; do
        run sudo pacman -S --needed --noconfirm "$p" || true
    done
    local left; mapfile -t left < <(missing_packages)
    (( ${#left[@]} )) || return 0
    err "Not installed: ${left[*]}"
    return 1
}

old_quickshell() {
    local p
    for p in noctalia-qs-legacy noctalia-qs; do
        if pacman -Qq "$p" >/dev/null 2>&1; then printf '%s\n' "$p"; return 0; fi
    done
    return 0
}
swap_quickshell() {
    local old; old=$(old_quickshell)
    [[ -n $old ]] || return 0
    spin "Quickshell: $old → upstream quickshell" sudo pacman -Rns --noconfirm "$old" || return 1
    spin "Quickshell" sudo pacman -S --needed --noconfirm quickshell || return 1
    migrate_noctalia_cache
}

# ── Hardware fixes ──────────────────────────────────────────────────────────
# Fedora's RPM Fusion NVIDIA early-load race doesn't apply to CachyOS packaging.
need_nvidia_early() { return 1; }
need_intel_firmware() { has_gpu 0x8086 && ! has_pkg linux-firmware-intel; }
need_intel_vaapi() { has_gpu 0x8086 && ! has_pkg intel-media-driver; }
hardware_fixes_pending() { need_intel_firmware || need_ddcutil || need_intel_vaapi; }
hardware_fixes() {
    local failed=0
    if need_intel_firmware; then spin "Intel GPU firmware" sudo pacman -S --needed --noconfirm linux-firmware-intel || failed=1; fi
    if need_ddcutil; then spin "Monitor brightness over DDC (ddcutil)" sudo pacman -S --needed --noconfirm ddcutil || failed=1; fi
    if need_intel_vaapi; then spin "Intel video encoding (gameplay clips)" sudo pacman -S --needed --noconfirm intel-media-driver || failed=1; fi
    return $failed
}

distro_greeter_deps() {
    if has_pkg kwin && has_pkg plasma-keyboard; then
        ok "Login screen compositor: KWin + plasma-keyboard (already)"
    else
        spin "Login screen compositor: KWin + plasma-keyboard" \
            sudo pacman -S --needed --noconfirm kwin plasma-keyboard
    fi
}
distro_greeter_ready() { has_pkg kwin && has_pkg plasma-keyboard; }
distro_repos_ready() {
    command -v pacman >/dev/null || return 1
    if command -v pacman-conf >/dev/null; then
        local repos; repos=$(pacman-conf --repo-list 2>/dev/null || true)
        [[ -z $repos ]] || { grep -qx core <<<"$repos" && grep -qx extra <<<"$repos"; return; }
    fi
    return 0
}
distro_keyring_check() {
    # Arch/CachyOS: gnome-keyring doesn't ship SDDM's PAM hook. Don't edit PAM automatically (lockout risk):
    # tell the user the exact lines to add.
    if [[ -e /usr/lib/security/pam_gnome_keyring.so ]] && grep -qE '^-?auth\s+optional\s+pam_gnome_keyring\.so' /etc/pam.d/sddm 2>/dev/null; then
        ok "Login unlocks the keyring"
    elif (( ! DRY_RUN )); then
        warn "SDDM doesn't unlock the keyring at login: add 'auth optional pam_gnome_keyring.so' and 'session optional pam_gnome_keyring.so' to /etc/pam.d/sddm with gnome-keyring installed"
    fi
}
distro_remove_kde_portal() {
    if has_pkg xdg-desktop-portal-kde && confirm "Remove xdg-desktop-portal-kde (KDE's file picker, not used here)?" yes no; then
        spin "Removed the KDE portal" sudo pacman -Rns --noconfirm xdg-desktop-portal-kde
    fi
}

# ── AUR policy helpers ──────────────────────────────────────────────────────
cachyos_aur_helper() {
    local helper
    for helper in paru yay; do
        command -v "$helper" >/dev/null && { printf '%s\n' "$helper"; return 0; }
    done
    return 1
}
cachyos_manual_hint() { # cachyos_manual_hint PKG: a manual AUR install command for a warning
    local pkg=$1 helper
    if helper=$(cachyos_aur_helper); then
        printf '%s -S %s' "$helper" "$pkg"
    else
        printf 'install an AUR helper (paru or yay) yourself, then: paru -S %s' "$pkg"
    fi
}
# Offer an optional AUR-only package. Explicit confirmation only, only with an existing helper,
# never under -y/--dry-run/non-interactive. Returns 0 if installed/available, 2 if left for manual.
cachyos_offer_aur_package() { # cachyos_offer_aur_package PKG DISPLAY_NAME
    local pkg=$1 display=$2 helper
    if has_pkg "$pkg"; then ok "$display (already installed)"; return 0; fi
    if cachyos_sync_available "$pkg"; then
        spin "Installing $display" sudo pacman -S --needed --noconfirm "$pkg" || return 1
        return 0
    fi
    if (( DRY_RUN )); then
        dry "(optional AUR) $pkg — manual: $(cachyos_manual_hint "$pkg")"
        return 2
    fi
    if (( ASSUME_YES || ! INTERACTIVE )); then
        warn "$pkg isn't in the CachyOS repositories (optional, $display). Install it manually: $(cachyos_manual_hint "$pkg")"
        return 2
    fi
    if ! helper=$(cachyos_aur_helper); then
        warn "$pkg isn't in the CachyOS repositories and no AUR helper (paru/yay) is installed (optional, $display). $(cachyos_manual_hint "$pkg")"
        return 2
    fi
    if confirm "$pkg isn't in the official/CachyOS repositories. Install the optional $display from the AUR with $helper?" no; then
        spin "Installing $display from the AUR" "$helper" -S --noconfirm "$pkg" || return 1
        return 0
    fi
    info "Skipped optional AUR package $pkg. Manual: $(cachyos_manual_hint "$pkg")"
    return 2
}
distro_offer_optional_packages() { # distro_offer_optional_packages SCOPE
    local scope=${1:-base} p
    while IFS='|' read -r p _; do
        has_pkg "$p" && continue
        # If it is in sync repos it was handled as a regular package above; only offer AUR fallback.
        cachyos_sync_available "$p" && continue
        cachyos_offer_aur_package "$p" "$p (optional)" || true
    done < <(manifest_arch_aur_packages "$scope")
    return 0
}
distro_note_optional_missing() { # distro_note_optional_missing SCOPE: warn only (no prompts)
    local scope=${1:-base} p
    while IFS='|' read -r p _; do
        has_pkg "$p" && continue
        cachyos_sync_available "$p" && continue
        warn "$p isn't in the CachyOS repositories (optional). Install it manually: $(cachyos_manual_hint "$p")"
    done < <(manifest_arch_aur_packages "$scope")
    return 0
}
distro_packages_done_label() { printf '%s packages · CachyOS repositories' "${#PACKAGES[@]}"; }

# ── Codecs ──────────────────────────────────────────────────────────────────
# Arch/CachyOS already ship full ffmpeg and Mesa VA-API; Intel gets the official full iHD driver.
rpmfusion_free() { return 0; } # no extra codec repository is needed on CachyOS
codec_swaps_pending() {
    has_gpu 0x8086 && ! has_pkg intel-media-driver && return 0
    return 1
}
codec_swaps() {
    local failed=0
    ok "ffmpeg: full codecs (already)"
    if has_gpu 0x8086; then
        if has_pkg intel-media-driver; then ok "Intel video driver: full (already)"
        else spin "Intel video driver (full)" sudo pacman -S --needed --noconfirm intel-media-driver || failed=1; fi
    fi
    return $failed
}
distro_codecs_install() {
    ok "Codecs: full ffmpeg and Mesa VA-API are in the CachyOS packages"
    codec_swaps
}
distro_codecs_done_label() { printf 'Full ffmpeg · VA-API video drivers'; }
distro_codecs_update() {
    if codec_swaps; then result done "Full codecs and video drivers"; else result fail "See the log"; fi
}
distro_codecs_ready() { has_pkg ffmpeg && ! codec_swaps_pending; }

distro_plugin_build_deps() { has_pkg qt6-shadertools; }

distro_install_package_role() { # distro_install_package_role ROLE DISPLAY
    local role=$1 display=$2
    local -a pkgs=()
    local p flags
    flags=$(manifest_role_flags cachyos "$role")
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        pkgs+=("$p")
    done < <(manifest_role_packages cachyos "$role")
    (( ${#pkgs[@]} )) || return 2
    if [[ " $flags " == *"arch-aur"* ]]; then
        local failed=0 skipped=0 rc
        for p in "${pkgs[@]}"; do
            has_pkg "$p" && continue
            if cachyos_sync_available "$p"; then
                spin "Installing $display" sudo pacman -S --needed --noconfirm "$p" || failed=1
            else
                rc=0
                cachyos_offer_aur_package "$p" "$display" || rc=$?
                [[ $rc == 2 ]] && skipped=1
                [[ $rc == 1 ]] && failed=1
            fi
        done
        (( failed )) && return 1
        (( skipped )) && return 2
        return 0
    fi
    spin "Installing $display" sudo pacman -S --needed --noconfirm "${pkgs[@]}"
}
