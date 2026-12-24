# shellcheck shell=bash
# shellcheck disable=SC2034 # DISTRO_UNSUPPORTED_MSG is set for common.sh after a failed distro_load
# ─────────────────────────────────────────────────────────────────────────────
#  Distro adapter interface and small shared helpers.
#
#  The core installer and shared components never call dnf/rpm/pacman directly. They call the
#  wrappers below, which the loaded adapter (setup/distro/<adapter>.sh) provides:
#
#    distro_banner_info                 banner system label (e.g. "Fedora 44 · user")
#    distro_check_prereqs               package-manager binary check (calls die when missing)
#    distro_install_gum                 install gum for the nicer menus
#    distro_gum_description             "small, from …" shown in the gum confirmation
#    distro_package_system_check        optional reachability warning before sudo steps
#    distro_remove_hint                 command shown after uninstall
#    distro_has_pkg NAME                package ownership/installed check (used via has_pkg)
#    distro_codecs_component_label      checklist label for the codecs component
#
#    missing_packages                   manifest packages not installed, one per line
#    ensure_repos                       enable/verify repositories needed by packages
#    install_packages PKG…              install packages
#    swap_quickshell / old_quickshell   legacy noctalia-qs → upstream quickshell migration
#    hardware_fixes_pending / hardware_fixes
#    distro_greeter_deps / distro_greeter_ready
#    distro_repos_ready                 repositories required by ready_packages are configured
#    distro_runtime_services_ready      NetworkManager, bluetooth and a power-profile daemon are enabled
#    distro_enable_runtime_services     enable those services (Fedora keeps tuned-ppd when it is already there)
#    distro_keyring_check               warn when login doesn't unlock gnome-keyring
#    distro_remove_kde_portal           optional removal of xdg-desktop-portal-kde
#    distro_offer_optional_packages S   offer/warn optional repo-limited packages (base|music)
#    distro_note_optional_missing S     warn about unavailable optional packages without prompting
#    distro_packages_done_label         summary message for the Packages step
#
#    rpmfusion_free                     predicate used by --update (true when no extra codec repo is needed)
#    codec_swaps_pending / codec_swaps
#    distro_codecs_install              install codec repositories and drivers (returns status)
#    distro_codecs_done_label           summary message for the Codecs step
#    distro_codecs_update               --update codec step (records its own result)
#    distro_codecs_ready                ready/check predicate
#
#    distro_plugin_build_deps           Qt shader/build deps needed for Ninomae.Blobs
#    distro_install_package_role ROLE NAME
#                                       install an optional app by manifest role
#                                       returns 0 installed, 1 failed, 2 unavailable (warned with manual step)
#
#  Adapters may implement extra internal helpers; shared code only uses the names above.
# ─────────────────────────────────────────────────────────────────────────────


DISTRO_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Identifies the distribution (setup/distro/detect.sh must be sourced) and loads its adapter and manifest.
distro_load() {
    distro_identify || return 1
    local adapter="$DISTRO_LIB_DIR/${DISTRO_ADAPTER}.sh"
    [[ -r $adapter ]] || { DISTRO_UNSUPPORTED_MSG="No adapter found for ${DISTRO_ADAPTER}: $adapter"; return 1; }
    # shellcheck source=/dev/null
    source "$adapter"
    declare -F components_refresh >/dev/null && components_refresh
    return 0
}

# Display controller (PCI class 0x03xxxx) from the given vendor is present.
# NINOMAE_GPU_DIR is a test seam: point it at an empty directory for deterministic tests.
has_gpu() {
    local d base=${NINOMAE_GPU_DIR:-/sys/bus/pci/devices}
    for d in "$base"/*; do
        [[ -e $d/vendor && -e $d/class ]] || continue
        [[ $(<"$d/vendor") == "$1" && $(<"$d/class") == 0x03* ]] && return 0
    done 2>/dev/null
    return 1
}

# Desktop monitors don't have a backlight, so brightness goes over DDC/CI (ddcutil).
# Laptops dim their own panel, so they skip it.
need_ddcutil() { ! compgen -G "${NINOMAE_BACKLIGHT_DIR:-/sys/class/backlight}/*" >/dev/null && ! has_pkg ddcutil; }

# Default runtime services. Fedora overrides these: Workstation already has tuned-ppd, which conflicts
# with power-profiles-daemon and speaks the same Power Profiles API.
distro_runtime_services_ready() {
    systemctl -q is-enabled NetworkManager bluetooth power-profiles-daemon 2>/dev/null
}
distro_enable_runtime_services() {
    local svc failed=0
    for svc in NetworkManager bluetooth power-profiles-daemon; do
        run sudo systemctl enable --now "$svc" || { warn "Couldn't enable $svc"; failed=1; }
    done
    return $failed
}

# Moves the legacy noctalia-qs cache into Quickshell's cache directory (without overwriting).
migrate_noctalia_cache() {
    local from="${XDG_CACHE_HOME:-$HOME/.cache}/noctalia-qs" to="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
    [[ -d $from ]] || return 0
    run mkdir -p "$to"
    local d
    for d in game-launcher media notifications; do
        [[ -d $from/$d ]] && run cp -rn "$from/$d" "$to/"
    done
    ok "Moved the shell's cache over (box art, cover art, notifications)"
}
