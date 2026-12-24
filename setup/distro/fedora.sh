# shellcheck shell=bash
# shellcheck disable=SC1010,SC2034,SC2154 # result done, and names the other setup files use
# Fedora adapter: the original installer behaviour, extracted behind the adapter interface.

distro_banner_info() {
    local fedora_version
    fedora_version="$(rpm -E %fedora 2>/dev/null || echo '?')"
    printf 'Fedora %s · %s' "$fedora_version" "$USER"
}

distro_check_prereqs() {
    command -v dnf >/dev/null || die "dnf not found."
}

distro_install_gum() {
    if (( ${DRY_RUN:-0} )); then dry "install gum"; return 0; fi
    # shellcheck disable=SC2024 # The log is yours: written by this shell, not by sudo
    sudo dnf install -y gum >>"$LOG" 2>&1
}

distro_gum_description() { printf "small, from Fedora's own repos"; }

distro_package_system_check() {
    curl -fsS --max-time 5 -o /dev/null https://repos.fyralabs.com 2>/dev/null \
        || warn "Couldn't reach the package servers, package steps may fail"
}

distro_remove_hint() { printf 'sudo dnf remove hyprland quickshell'; }

distro_has_pkg() { rpm -q "$1" >/dev/null 2>&1; }

distro_codecs_component_label() {
    printf 'Multimedia codecs — RPM Fusion · full ffmpeg · video drivers (needs sudo)'
}

# PACKAGES that aren't installed, one per line (one rpm call for all of them)
missing_packages() {
    rpm -q --qf '' "${PACKAGES[@]}" 2>/dev/null | sed -n 's/^package \(.*\) is not installed$/\1/p' |
        # RPM Fusion's full ffmpeg (the codecs component swaps it in) stands in for Fedora's ffmpeg-free
        { if has_pkg ffmpeg; then grep -vx 'ffmpeg-free'; else cat; fi; } |
        # Workstation ships tuned-ppd, which provides the same Power Profiles API and conflicts with
        # power-profiles-daemon. Asking dnf for both fails the whole transaction.
        { if has_pkg tuned-ppd; then grep -vx 'power-profiles-daemon'; else cat; fi; }
}

# ── Hardware fixes ──────────────────────────────────────────────────────────
# NVIDIA (the laptop's hybrid RTX): load nvidia_drm at sysinit, well before SDDM. RPM Fusion keeps the
# driver out of the initramfs, so udev loads it late, and on some boots it's still initialising when the
# KWin greeter opens the GPU: both stall and the login screen never shows (a black-screen hang roughly
# every other boot). The desktop has no NVIDIA card, so it never raced.
NV_MODULES_CONF=/etc/modules-load.d/nvidia-drm.conf
need_nvidia_early() { has_gpu 0x10de && modinfo nvidia_drm >/dev/null 2>&1 && [[ ! -f $NV_MODULES_CONF ]]; }
# Intel iGPU firmware: without it i915 can't load its DMC firmware and turns off the GPU's runtime power
# management (battery drain on the laptop). Fedora doesn't always pull it in.
need_intel_firmware() { has_gpu 0x8086 && ! has_pkg intel-gpu-firmware; }
# Gameplay clips and the Clips page's trim encode H.264 on the GPU through VA-API. Without RPM Fusion
# (the codecs component, below, puts in the full drivers) Intel still gets Fedora's iHD driver here;
# AMD needs RPM Fusion's (Fedora's Mesa leaves H.264 encoding out).
need_intel_vaapi() { has_gpu 0x8086 && ! has_pkg libva-intel-media-driver && ! has_pkg intel-media-driver; }
hardware_fixes_pending() { need_nvidia_early || need_intel_firmware || need_ddcutil || need_intel_vaapi; }
hardware_fixes() {
    local failed=0
    if need_nvidia_early; then
        if printf 'nvidia_drm\n' | run sudo tee "$NV_MODULES_CONF"; then ok "NVIDIA driver loads before the login screen (from the next boot)"
        else failed=1; fi
    fi
    if need_intel_firmware; then spin "Intel GPU firmware" sudo dnf install -y intel-gpu-firmware || failed=1; fi
    if need_ddcutil; then spin "Monitor brightness over DDC (ddcutil)" sudo dnf install -y ddcutil || failed=1; fi
    if need_intel_vaapi; then spin "Intel video encoding (gameplay clips)" sudo dnf install -y libva-intel-media-driver || failed=1; fi
    return $failed
}

repo_on() { # repo_on ID…: all of them are enabled
    local on id; on=$'\n'$(dnf repolist --enabled 2>/dev/null)
    for id; do [[ $on == *$'\n'"$id "* ]] || return 1; done
}
rpmfusion_free() { repo_on rpmfusion-free; }

# Older installs used noctalia's Quickshell fork (archived July 2026, no Qt 6.12 support). It owns
# /usr/bin/qs like upstream Quickshell does, so it's swapped rather than installed alongside
old_quickshell() { rpm -q --qf '%{NAME}\n' noctalia-qs-legacy noctalia-qs 2>/dev/null | grep -v 'not installed' | head -n1; }
swap_quickshell() {
    local old; old=$(old_quickshell)
    [[ -n $old ]] || return 0
    spin "Quickshell: $old → upstream quickshell" sudo dnf swap -y "$old" quickshell || return 1
    migrate_noctalia_cache
}

has_terra() { has_pkg terra-release; }
has_copr() { dnf copr list 2>/dev/null | grep -q '/lionheartp/Hyprland$'; }
ensure_terra() {
    has_terra && { ok "Terra repository (already enabled)"; return 0; }
    spin "Terra repository" sudo dnf install -y --nogpgcheck \
        --repofrompath "terra,https://repos.fyralabs.com/terra\$releasever" terra-release
}
ensure_repos() {
    local failed=0
    if ! has_pkg dnf5-plugins; then run sudo dnf install -y dnf5-plugins || failed=1; fi
    ensure_terra || failed=1
    if has_copr; then ok "COPR lionheartp/Hyprland (already enabled)"
    else spin "COPR lionheartp/Hyprland" sudo dnf copr enable -y lionheartp/Hyprland || failed=1; fi
    return $failed
}
# All in one go. If that fails, again without what can't be had, so one missing package doesn't cost the
# rest, and the ones left out are named
install_packages() {
    spin "Installing $# package(s)" sudo dnf install -y "$@" && return 0
    warn "Trying again without the packages that can't be installed"
    spin "Installing the others" sudo dnf install -y --skip-unavailable --skip-broken "$@"
    local left; mapfile -t left < <(missing_packages)
    (( ${#left[@]} )) || return 0
    err "Not installed: ${left[*]}"
    return 1
}

distro_greeter_deps() {
    # KWin as the greeter compositor; the default Weston one (sddm-wayland-generic) shows no cursor on
    # amdgpu. The two conflict, so swap rather than install alongside.
    if has_pkg sddm-wayland-plasma; then ok "Login screen compositor: KWin (already)"
    elif has_pkg sddm-wayland-generic; then
        spin "Login screen compositor: Weston → KWin" sudo dnf swap -y sddm-wayland-generic sddm-wayland-plasma
    else spin "Login screen compositor: KWin" sudo dnf install -y sddm-wayland-plasma; fi
}
distro_greeter_ready() { has_pkg sddm-wayland-plasma; }
distro_repos_ready() { has_terra && has_copr; }

# Workstation (Fedora 41+) uses tuned-ppd instead of power-profiles-daemon. Same D-Bus API
# (net.hadess.PowerProfiles); the two packages conflict, so the one already installed is kept.
distro_runtime_services_ready() {
    systemctl -q is-enabled NetworkManager bluetooth 2>/dev/null || return 1
    if has_pkg power-profiles-daemon; then
        systemctl -q is-enabled power-profiles-daemon 2>/dev/null
        return
    fi
    has_pkg tuned-ppd || return 1
    systemctl -q is-enabled tuned-ppd 2>/dev/null && return 0
    systemctl show -p UnitFileState --value tuned-ppd.service 2>/dev/null | grep -qx static
}
distro_enable_runtime_services() {
    local failed=0 svc
    for svc in NetworkManager bluetooth; do
        run sudo systemctl enable --now "$svc" || { warn "Couldn't enable $svc"; failed=1; }
    done
    if has_pkg power-profiles-daemon; then
        run sudo systemctl enable --now power-profiles-daemon || { warn "Couldn't enable power-profiles-daemon"; failed=1; }
    elif has_pkg tuned-ppd; then
        if systemctl -q is-enabled tuned-ppd 2>/dev/null \
            || systemctl show -p UnitFileState --value tuned-ppd.service 2>/dev/null | grep -qx static; then
            ok "Power profiles: tuned-ppd (Fedora's, same API as power-profiles-daemon)"
        elif run sudo systemctl enable --now tuned-ppd; then
            ok "Power profiles: tuned-ppd (Fedora's, same API as power-profiles-daemon)"
        else
            warn "Couldn't enable tuned-ppd"
            failed=1
        fi
    else
        run sudo systemctl enable --now power-profiles-daemon || { warn "Couldn't enable power-profiles-daemon"; failed=1; }
    fi
    return $failed
}

distro_keyring_check() {
    # Login unlocks the keyring: without pam_gnome_keyring.so, SDDM's "-auth optional pam_gnome_keyring.so"
    # line is skipped silently, the keyring stays locked, and apps (Vesktop, Zen…) pop up gnome-keyring's
    # "The login keyring did not get unlocked" password dialog after login
    if [[ -e /usr/lib64/security/pam_gnome_keyring.so ]] && grep -qE '^-?auth\s+optional\s+pam_gnome_keyring\.so' /etc/pam.d/sddm 2>/dev/null; then
        ok "Login unlocks the keyring"
    elif (( ! DRY_RUN )); then
        warn "SDDM doesn't unlock the keyring at login: check gnome-keyring-pam is installed and /etc/pam.d/sddm calls pam_gnome_keyring.so"
    fi
}

distro_remove_kde_portal() {
    # The portal config uses xdg-desktop-portal-gnome for the file picker; KDE's portal isn't used
    if has_pkg xdg-desktop-portal-kde && confirm "Remove xdg-desktop-portal-kde (KDE's file picker, not used here)?" yes no; then
        spin "Removed the KDE portal" sudo dnf remove -y xdg-desktop-portal-kde
    fi
}

distro_offer_optional_packages() { :; }
distro_note_optional_missing() { :; }
distro_packages_done_label() { printf '%s packages · Terra · Hyprland COPR' "${#PACKAGES[@]}"; }

# ── Codecs (RPM Fusion) ─────────────────────────────────────────────────────
# Fedora leaves patented codecs out. RPM Fusion's builds put them back:
#  - ffmpeg: H.264/HEVC decoding on the GPU too, so the Clips page's trim runs well over real time
#    (ffmpeg-free decodes H.264 in software only), and full codec support for video in general
#  - AMD: Mesa's VA-API driver with H.264/HEVC encoding, which gameplay clips record with (Fedora's has none)
#  - Intel: the full iHD driver (intel-media-driver; Fedora's libva-intel-media-driver is a cut-down build)
# NVIDIA's driver (RPM Fusion too) has its own encoder; installing it is left to you.
RPMFUSION_URL="https://mirrors.rpmfusion.org"
codec_swaps_pending() {
    has_pkg ffmpeg-free && return 0
    has_gpu 0x1002 && ! has_pkg mesa-va-drivers-freeworld && return 0
    has_gpu 0x8086 && ! has_pkg intel-media-driver && return 0
    return 1
}
codec_swaps() { # The swaps themselves; RPM Fusion must be enabled
    local failed=0
    if has_pkg ffmpeg-free; then
        spin "ffmpeg: Fedora's → RPM Fusion's (full codecs)" sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing || failed=1
    else ok "ffmpeg: full codecs (already)"; fi
    if has_gpu 0x1002; then
        if has_pkg mesa-va-drivers-freeworld; then ok "AMD video encoding (already)"
        elif has_pkg mesa-va-drivers; then
            spin "AMD video encoding: Mesa's → RPM Fusion's (H.264 for clips)" sudo dnf swap -y mesa-va-drivers mesa-va-drivers-freeworld || failed=1
        else spin "AMD video encoding (H.264 for clips)" sudo dnf install -y mesa-va-drivers-freeworld || failed=1; fi
    fi
    if has_gpu 0x8086; then
        if has_pkg intel-media-driver; then ok "Intel video driver: full (already)"
        elif has_pkg libva-intel-media-driver; then
            spin "Intel video driver: Fedora's → RPM Fusion's (full)" sudo dnf swap -y libva-intel-media-driver intel-media-driver --allowerasing || failed=1
        else spin "Intel video driver (full)" sudo dnf install -y intel-media-driver || failed=1; fi
    fi
    return $failed
}
distro_codecs_install() {
    local failed=0 fedora; fedora=$(rpm -E %fedora)
    if repo_on rpmfusion-free rpmfusion-nonfree; then
        ok "RPM Fusion (already enabled)"
    else
        spin "RPM Fusion repositories (free and nonfree)" sudo dnf install -y \
            "$RPMFUSION_URL/free/fedora/rpmfusion-free-release-$fedora.noarch.rpm" \
            "$RPMFUSION_URL/nonfree/fedora/rpmfusion-nonfree-release-$fedora.noarch.rpm" || failed=1
    fi
    if (( ! failed )) || rpmfusion_free; then codec_swaps || failed=1; fi
    return $failed
}
distro_codecs_done_label() { printf 'RPM Fusion · full ffmpeg · video drivers'; }
distro_codecs_update() { # --update: the swaps, where RPM Fusion is on (it isn't turned on here: that's ./install.sh --only codecs)
    if ! rpmfusion_free; then
        has_gpu 0x1002 && warn "Gameplay clips can't record on AMD without RPM Fusion: ./install.sh --only codecs sets it up"
        result done "RPM Fusion not enabled, skipped"
        return 0
    fi
    if codec_swaps; then result done "Full codecs and video drivers"; else result fail "See the log"; fi
}
distro_codecs_ready() { repo_on rpmfusion-free rpmfusion-nonfree && ! codec_swaps_pending; }

distro_plugin_build_deps() { has_pkg qt6-qtshadertools-devel; }

distro_install_package_role() { # distro_install_package_role ROLE DISPLAY_NAME
    local role=$1 display=$2 pkg
    local -a pkgs=()
    while IFS= read -r pkg; do [[ -n $pkg ]] && pkgs+=("$pkg"); done < <(manifest_role_packages fedora "$role")
    (( ${#pkgs[@]} )) || return 2
    ensure_terra || return 1
    for pkg in "${pkgs[@]}"; do
        spin "Installing $display" sudo dnf install -y "$pkg" || return 1
    done
}
