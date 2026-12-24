# shellcheck shell=bash
# shellcheck disable=SC1010,SC2034,SC2154 # result done, and names the other setup files use
# Packages and repositories: shared component, distro-specific work lives in setup/distro/*.sh

PACKAGES=()
DISTRO_MANIFEST_COLUMN="${DISTRO_ADAPTER:-fedora}"
mapfile -t PACKAGES < <(manifest_packages_for_distro "$DISTRO_MANIFEST_COLUMN" base)

ready_packages() {
    [[ -z $(missing_packages) && -z $(old_quickshell) ]] && distro_repos_ready \
        && distro_greeter_ready && ! hardware_fixes_pending \
        && systemctl -q is-enabled NetworkManager bluetooth power-profiles-daemon 2>/dev/null
}
comp_packages() {
    step "Packages and repositories"
    local failed=0
    ensure_repos || failed=1

    swap_quickshell || failed=1
    local missing; mapfile -t missing < <(missing_packages)
    if (( ${#missing[@]} == 0 )); then ok "All ${#PACKAGES[@]} packages already installed"
    else
        info "${#missing[@]} of ${#PACKAGES[@]} packages to install (this is the long part)"
        install_packages "${missing[@]}" || failed=1
    fi

    distro_greeter_deps || failed=1

    hardware_fixes || failed=1

    distro_keyring_check

    distro_remove_kde_portal || failed=1

    local svc
    for svc in NetworkManager bluetooth power-profiles-daemon; do
        run sudo systemctl enable --now "$svc" || { warn "Couldn't enable $svc"; failed=1; }
    done
    ok "Services enabled (network, bluetooth, power profiles)"

    # Optional packages that aren't in the official repositories are offered separately (CachyOS/AUR).
    # They never block the base shell: declined, unavailable or non-interactive ones become a warning.
    distro_offer_optional_packages base || true

    if (( failed )); then result fail "Some steps failed, see the log"
    else result done "$(distro_packages_done_label)"; fi
}

update_packages() {
    step "Missing packages"
    local failed=0 missing
    swap_quickshell || failed=1
    mapfile -t missing < <(missing_packages)
    hardware_fixes || failed=1
    if (( ${#missing[@]} == 0 )); then ok "Nothing new to install"
    else
        info "New: ${missing[*]}"
        ensure_repos || failed=1
        install_packages "${missing[@]}" || failed=1
    fi
    distro_note_optional_missing base || true
    if (( failed )); then result fail "See the log"
    elif (( ${#missing[@]} )); then result done "${#missing[@]} installed"
    else result done "All installed"; fi
}

check_packages() {
    step "Packages"
    local missing; mapfile -t missing < <(missing_packages)
    if (( ${#missing[@]} )); then info "Missing: ${missing[*]}"; result todo "${#missing[@]} missing, run ninomae update"
    else
        distro_note_optional_missing base || true
        result done "All installed"
    fi
}
