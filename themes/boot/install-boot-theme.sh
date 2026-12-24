#!/usr/bin/env bash
# Ninomae boot splash: a Plymouth theme in the desktop's colours and shapes: the distro logo in an accent
# squircle badge (the shell's bar and lock screen badge), a progress bar while booting, a spinner and a
# title when shutting down or restarting.
# Colours come from the matugen-generated SDDM theme.conf.
#
# Supported: Fedora (Plymouth via dnf, initramfs rebuilt by plymouth-set-default-theme -R) and CachyOS
# (Plymouth already installed and enabled in mkinitcpio/dracut; detects Limine, GRUB or systemd-boot and
# verifies the rebuild path before changing anything; aborts with manual instructions if that can't be done).
#
#   sudo ./install-boot-theme.sh               install the boot splash
#   sudo ./install-boot-theme.sh --remove-grub undo the old Ninomae GRUB theme (back to the stock menu)
#   sudo ./install-boot-theme.sh --uninstall   remove the splash too (and any GRUB theme leftovers)
#        ./install-boot-theme.sh --build DIR   just render the splash into DIR (no root, for previews)
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
dotfiles="$(cd -- "$script_dir/../.." && pwd)"
colors_file="$dotfiles/themes/sddm/Ninomae/theme.conf"
fonts_dir="$dotfiles/assets/fonts"
plymouth_theme_dir="/usr/share/plymouth/themes/ninomae"
state_dir="/var/lib/ninomae-boot-theme"
# Left by the earlier GRUB theme; only used to clean it up
grub_theme_dir="/boot/grub2/themes/ninomae"
grub_default="/etc/default/grub"
grub_backup="/etc/default/grub.before-ninomae"
grub_fonts_script="/etc/grub.d/05_ninomae_fonts"

say() { printf '\033[1;35m::\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

detect_distro() {
    # shellcheck source=/dev/null
    . "$dotfiles/setup/distro/detect.sh"
    distro_os_release_parse "${NINOMAE_OS_RELEASE:-/etc/os-release}" || die "Could not read the distribution's /etc/os-release"
    case $DISTRO_ID in
        fedora) DETECTED_FAMILY=fedora ;;
        cachyos) DETECTED_FAMILY=arch ;;
        *) die "$(distro_display_name) isn't supported for the boot splash (Fedora and CachyOS only)" ;;
    esac
}

color() { # color <key>: a hex colour from theme.conf
    local v
    v="$(sed -n "s/^$1=\"\?\(#[0-9a-fA-F]\{6\}\)\"\?/\1/p" "$colors_file" | head -1)"
    [[ -n "$v" ]] || die "colour '$1' missing from $colors_file"
    printf '%s' "$v"
}

logo_svg() {
    case ${DETECTED_FAMILY:-fedora} in
        fedora) printf '%s' "$dotfiles/themes/sddm/Ninomae/fedora-symbolic.svg" ;;
        arch)   printf '%s' "$dotfiles/themes/sddm/Ninomae/cachyos-symbolic.svg" ;;
    esac
}

build_plymouth() { # build_plymouth <dir>
    local d="$1" bg surface surface_high primary sym i logo
    bg="$(color background_color)"; surface="$(color surface_container)"; surface_high="$(color surface_container_high)"
    primary="$(color primary)"
    sym="$fonts_dir/ttf-material-symbols-variable/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
    logo="$(logo_svg)"
    [[ -f $logo ]] || die "distro logo not found: $logo"
    mkdir -p "$d"
    sed -e "s/@background_hex@/0x${bg#\#}/g" -e "s/@primary_hex@/0x${primary#\#}/g" \
        -e "s/@track_hex@/0x${surface_high#\#}/g" "$script_dir/plymouth/ninomae.plymouth" > "$d/ninomae.plymouth"
    # The logo in an accent squircle badge, like the shell's distro badge (accent at 18% on the background,
    # radius about a third of the size: 28 px / 9 in the bar)
    magick -background none -density 600 "$logo" -resize 60x60 \
        -fill "$primary" -colorize 100 "$d/logo.png"
    magick -size 112x112 xc:none -fill "$primary" -draw "roundrectangle 0,0 111,111 36,36" -channel A -evaluate multiply 0.18 +channel \
        "$d/logo.png" -gravity center -composite "$d/watermark.png"
    rm -f "$d/logo.png"
    # Spinner: a rounded lavender arc on a faint track, 36 frames
    magick -size 56x56 xc:none -fill none -strokewidth 5 \
        -stroke "${surface_high}" -draw "circle 28,28 28,6" \
        -stroke "$primary" -draw "stroke-linecap round arc 6,6 50,50 -90,30" "$d/arc.png"
    for i in $(seq 1 36); do
        magick "$d/arc.png" -background none -virtual-pixel transparent -distort SRT "$(( (i - 1) * 10 ))" "$(printf '%s/throbber-%04d.png' "$d" "$i")"
    done
    rm -f "$d/arc.png"
    # Password dialog (needed even without disk encryption: two-step won't start without them). Squircles,
    # not pills: the card like the shell's popups, the field like the lock screen's password field
    magick -size 440x150 xc:none -fill "$surface" -draw "roundrectangle 0,0 439,149 20,20" "$d/box.png"
    magick -size 340x46 xc:none -fill "$surface_high" -draw "roundrectangle 0,0 339,45 14,14" "$d/entry.png"
    magick -size 12x12 xc:none -fill "$primary" -draw "circle 6,6 6,1" "$d/bullet.png"
    magick -size 32x32 xc:none -font "$sym" -pointsize 28 -fill "$primary" -gravity center -annotate +0+0 $'' "$d/lock.png"
}

install_plymouth_fedora() {
    say "Installing Plymouth"
    dnf install -y plymouth plymouth-scripts plymouth-plugin-two-step plymouth-plugin-label
    install -d -m 0700 "$state_dir"
    [[ -e "$state_dir/plymouth-theme.before" ]] || (plymouth-set-default-theme 2>/dev/null || echo bgrt) > "$state_dir/plymouth-theme.before"
    say "Building the boot splash"
    rm -rf "$plymouth_theme_dir"
    build_plymouth "$plymouth_theme_dir"
    chown -R root:root "$plymouth_theme_dir"; find "$plymouth_theme_dir" -type f -exec chmod 0644 {} +
    say "Setting the splash and rebuilding the initramfs (this takes a minute)"
    plymouth-set-default-theme -R ninomae
}

# ── Arch family (CachyOS): verify every step before touching the system ────
ARCH_INITRD_CMD=()
ARCH_GRUB_CMD=()
ARCH_BOOTLOADER=""
ARCH_PLAN_ERROR=""

_arch_grub_plan() {
    if command -v grub-mkconfig >/dev/null; then
        if [[ -d /boot/grub ]]; then ARCH_GRUB_CMD=(grub-mkconfig -o /boot/grub/grub.cfg); return 0; fi
        if [[ -d /boot/grub2 ]]; then ARCH_GRUB_CMD=(grub-mkconfig -o /boot/grub2/grub.cfg); return 0; fi
    fi
    if command -v grub2-mkconfig >/dev/null; then
        if [[ -d /boot/grub2 ]]; then ARCH_GRUB_CMD=(grub2-mkconfig -o /boot/grub2/grub.cfg); return 0; fi
        if [[ -d /boot/grub ]]; then ARCH_GRUB_CMD=(grub2-mkconfig -o /boot/grub/grub.cfg); return 0; fi
    fi
    return 1
}

# Works out the exact initramfs rebuild command and bootloader step. Read-only: on failure nothing was changed.
arch_plan_rebuild() {
    ARCH_INITRD_CMD=(); ARCH_GRUB_CMD=(); ARCH_BOOTLOADER=""; ARCH_PLAN_ERROR=""
    local limine_any=0 limine_hook=0 grub_any=0 sdboot_any=0
    command -v limine >/dev/null 2>&1 || [[ -f /etc/default/limine || -f /etc/limine-entry-tool.conf ]] && limine_any=1
    command -v limine-mkinitcpio >/dev/null 2>&1 && limine_hook=1
    command -v grub-mkconfig >/dev/null 2>&1 || command -v grub2-mkconfig >/dev/null 2>&1 \
        || [[ -f /boot/grub/grub.cfg || -f /boot/grub2/grub.cfg ]] && grub_any=1
    command -v bootctl >/dev/null 2>&1 && {
        [[ -d /boot/loader/entries || -d /efi/loader/entries || -d /boot/EFI/systemd || -d /efi/EFI/systemd ]] && sdboot_any=1
    }

    if (( limine_hook )); then
        if ! command -v limine-entry-tool >/dev/null 2>&1 || [[ ! -x /usr/share/libalpm/scripts/limine-mkinitcpio-install ]]; then
            ARCH_PLAN_ERROR="Limine's mkinitcpio hook is incomplete (limine-entry-tool or limine-mkinitcpio-install is missing). Reinstall limine-mkinitcpio-hook, then run this script again."
            return 1
        fi
        ARCH_INITRD_CMD=(limine-mkinitcpio); ARCH_BOOTLOADER=limine
        return 0
    fi

    if command -v mkinitcpio >/dev/null 2>&1 && compgen -G '/etc/mkinitcpio.d/*.preset' >/dev/null; then
        local mk=/usr/bin/mkinitcpio
        [[ -x $mk ]] || mk=$(command -v mkinitcpio)
        ARCH_INITRD_CMD=("$mk" --allpresets)
        if (( limine_any )); then
            ARCH_PLAN_ERROR="Limine is installed without limine-mkinitcpio, so plain 'mkinitcpio --allpresets' wouldn't update the Limine boot entries. Install limine-mkinitcpio-hook (or run 'limine-update' after rebuilding) and try again."
            return 1
        fi
        if (( grub_any )); then
            ARCH_BOOTLOADER=grub
            _arch_grub_plan || { ARCH_PLAN_ERROR="GRUB was detected but neither grub-mkconfig/grub2-mkconfig nor a /boot/grub directory could be used safely. Update the GRUB config manually after mkinitcpio."; return 1; }
            return 0
        fi
        if (( sdboot_any )); then ARCH_BOOTLOADER=systemd-boot; return 0; fi
        ARCH_PLAN_ERROR="Couldn't identify the bootloader (Limine, GRUB or systemd-boot). Rebuild the initramfs manually after installing the theme: $mk --allpresets"
        return 1
    fi

    if command -v limine-dracut >/dev/null 2>&1; then
        ARCH_INITRD_CMD=(limine-dracut); ARCH_BOOTLOADER=limine
        return 0
    fi

    if command -v dracut >/dev/null 2>&1 && [[ -d /etc/dracut.conf.d || -f /etc/dracut.conf ]]; then
        ARCH_INITRD_CMD=(dracut --regenerate-all --force)
        if (( limine_any )); then
            ARCH_PLAN_ERROR="Limine is installed but limine-dracut and mkinitcpio are not available; update Limine's entries manually after dracut."
            return 1
        fi
        if (( grub_any )); then
            ARCH_BOOTLOADER=grub
            _arch_grub_plan || { ARCH_PLAN_ERROR="GRUB was detected but its config can't be regenerated safely. Run grub-mkconfig manually after dracut."; return 1; }
            return 0
        fi
        if (( sdboot_any )); then ARCH_BOOTLOADER=systemd-boot; return 0; fi
        ARCH_PLAN_ERROR="Couldn't identify the bootloader (Limine, GRUB or systemd-boot). Rebuild initramfs manually after installing the theme: dracut --regenerate-all --force"
        return 1
    fi

    ARCH_PLAN_ERROR="Couldn't find a supported initramfs generator (mkinitcpio or dracut). Rebuild the initramfs manually after installing the theme."
    return 1
}

arch_check_plymouth() {
    local confs=() f
    command -v plymouth-set-default-theme >/dev/null 2>&1 || {
        ARCH_PLAN_ERROR="Plymouth isn't installed. Install it with 'sudo pacman -S plymouth', add 'plymouth' to HOOKS in /etc/mkinitcpio.conf (or enable dracut's plymouth module), then run this script again."
        return 1
    }
    [[ -d /usr/share/plymouth/themes ]] || { ARCH_PLAN_ERROR="Plymouth's theme directory (/usr/share/plymouth/themes) is missing."; return 1; }
    if [[ ${ARCH_INITRD_CMD[0]} == *mkinitcpio* || ${ARCH_INITRD_CMD[0]} == limine-dracut ]]; then
        # limine-mkinitcpio and mkinitcpio use mkinitcpio's HOOKS. limine-dracut uses dracut; handled below.
        if [[ ${ARCH_INITRD_CMD[0]} == limine-dracut ]]; then
            compgen -G '/usr/lib/dracut/modules.d/*plymouth*' >/dev/null || { ARCH_PLAN_ERROR="Plymouth's dracut module isn't installed, so the splash wouldn't be in the initramfs. Install the Plymouth dracut package/module and try again."; return 1; }
            return 0
        fi
        confs=(/etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf)
        local found_hook=0
        for f in "${confs[@]}"; do
            [[ -r $f ]] || continue
            grep -hE '^[[:space:]]*HOOKS=' "$f" | grep -qw plymouth && found_hook=1
        done
        (( found_hook )) || { ARCH_PLAN_ERROR="Plymouth isn't in mkinitcpio's HOOKS, so the splash wouldn't be in the initramfs. Add 'plymouth' to HOOKS in /etc/mkinitcpio.conf, then run this script again."; return 1; }
    else
        compgen -G '/usr/lib/dracut/modules.d/*plymouth*' >/dev/null || { ARCH_PLAN_ERROR="Plymouth's dracut module isn't installed, so the splash wouldn't be in the initramfs. Install the Plymouth dracut package/module and try again."; return 1; }
    fi
    return 0
}

print_arch_rebuild_hint() {
    local c
    for c in "${ARCH_INITRD_CMD[@]}" "${ARCH_GRUB_CMD[@]}"; do printf '%q ' "$c"; done
}

install_plymouth_arch() {
    say "Checking the boot and initramfs setup"
    arch_plan_rebuild || die "$ARCH_PLAN_ERROR"
    arch_check_plymouth || die "$ARCH_PLAN_ERROR"
    say "Using bootloader $ARCH_BOOTLOADER and initramfs command: $(print_arch_rebuild_hint)"
    install -d -m 0700 "$state_dir"
    if [[ ! -e "$state_dir/plymouth-theme.before" ]]; then
        (plymouth-set-default-theme 2>/dev/null || echo bgrt) > "$state_dir/plymouth-theme.before"
    fi
    local previous; previous=$(<"$state_dir/plymouth-theme.before")
    say "Building the boot splash"
    rm -rf "$plymouth_theme_dir"
    build_plymouth "$plymouth_theme_dir"
    chown -R root:root "$plymouth_theme_dir"; find "$plymouth_theme_dir" -type f -exec chmod 0644 {} +
    say "Setting the Plymouth theme"
    plymouth-set-default-theme ninomae || die "Couldn't set the Plymouth theme"
    say "Regenerating the initramfs (this takes a minute or two)"
    if ! "${ARCH_INITRD_CMD[@]}"; then
        # Put the previous theme back so the next boot isn't left pointing at a half-written setup
        plymouth-set-default-theme "$previous" >/dev/null 2>&1 || true
        die "The initramfs rebuild failed; the previous theme ($previous) was restored. Rebuild it manually with: $(print_arch_rebuild_hint)"
    fi
    if (( ${#ARCH_GRUB_CMD[@]} )); then
        say "Updating the GRUB config"
        "${ARCH_GRUB_CMD[@]}" || die "The initramfs was rebuilt but updating GRUB failed. Run manually: $(print_arch_rebuild_hint)"
    fi
    say "Done. You'll see it on the next boot."
}

uninstall_arch() {
    local previous=""
    [[ -e "$state_dir/plymouth-theme.before" ]] && previous=$(<"$state_dir/plymouth-theme.before")
    if [[ -n $previous ]] && command -v plymouth-set-default-theme >/dev/null 2>&1; then
        arch_plan_rebuild || die "$ARCH_PLAN_ERROR"
        arch_check_plymouth || die "$ARCH_PLAN_ERROR"
        if plymouth-set-default-theme "$previous"; then
            if "${ARCH_INITRD_CMD[@]}"; then
                if (( ${#ARCH_GRUB_CMD[@]} )); then "${ARCH_GRUB_CMD[@]}" || die "The previous theme was restored, but updating GRUB failed. Run manually: $(print_arch_rebuild_hint)"; fi
                say "Restored the previous boot splash"
            else
                die "Couldn't rebuild the initramfs to restore the previous theme. Rebuild it manually with: $(print_arch_rebuild_hint)"
            fi
        fi
    fi
    rm -rf "$plymouth_theme_dir" "$state_dir"
    say "Plymouth itself is still installed; remove it with: sudo pacman -Rns plymouth"
}

remove_grub_theme() {
    local changed=0
    if [[ -e "$grub_backup" ]]; then
        cp -a "$grub_backup" "$grub_default" && rm -f "$grub_backup"
        say "Restored the original $grub_default"; changed=1
    fi
    if [[ -e "$grub_fonts_script" ]]; then rm -f "$grub_fonts_script"; changed=1; fi
    if [[ -e "$grub_theme_dir" ]]; then rm -rf "$grub_theme_dir"; changed=1; fi
    if (( changed )); then
        say "Regenerating the GRUB config"
        if command -v grub2-mkconfig >/dev/null; then grub2-mkconfig -o /boot/grub2/grub.cfg
        elif command -v grub-mkconfig >/dev/null; then grub-mkconfig -o /boot/grub/grub.cfg
        else die "No GRUB config tool found to regenerate the menu"; fi
        say "GRUB is back to the stock menu"
    else
        say "No Ninomae GRUB theme found; nothing to undo"
    fi
}

uninstall() {
    if [[ $DETECTED_FAMILY == fedora ]]; then
        remove_grub_theme
        if [[ -e "$state_dir/plymouth-theme.before" ]] && command -v plymouth-set-default-theme >/dev/null; then
            plymouth-set-default-theme -R "$(<"$state_dir/plymouth-theme.before")" || true
            say "Restored the previous boot splash"
        fi
        rm -rf "$plymouth_theme_dir" "$state_dir"
        say "Plymouth itself is still installed; remove it with: sudo dnf remove plymouth"
    else
        uninstall_arch
    fi
}

need_root() { [[ ${EUID:-$(id -u)} -eq 0 ]] || die "run with sudo: sudo $0 ${1:-}"; }
command -v magick >/dev/null || die "ImageMagick (magick) is needed"

case "${1:-install}" in
    -h|--help)     sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
esac
detect_distro
case "${1:-install}" in
    install)       need_root; if [[ $DETECTED_FAMILY == fedora ]]; then install_plymouth_fedora; else install_plymouth_arch; fi ;;
    --remove-grub) need_root "$1"; remove_grub_theme ;;
    --uninstall)   need_root "$1"; uninstall ;;
    --build)       [[ -n "${2:-}" ]] || die "usage: $0 --build DIR"
                   build_plymouth "$2"; say "Rendered into $2" ;;
    *)             die "unknown option: $1 (see --help)" ;;
esac
