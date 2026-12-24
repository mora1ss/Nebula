# shellcheck shell=bash
# shellcheck disable=SC1010,SC2034,SC2154 # result done, and names the other setup files use
# Multimedia codecs: shared component; repositories and swaps live in the distro adapter
# (Fedora: RPM Fusion full ffmpeg/VA-API drivers; CachyOS: full ffmpeg and official Intel driver).

comp_codecs() {
    step "Multimedia codecs"
    local failed=0
    distro_codecs_install || failed=1
    if (( failed )); then result fail "Some steps failed, see the log"
    else result done "$(distro_codecs_done_label)"; fi
}
update_codecs() { # --update: only touches what is already set up (no new third-party repos here)
    step "Multimedia codecs"
    distro_codecs_update
}
ready_codecs() { distro_codecs_ready; }
