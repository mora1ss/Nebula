#!/usr/bin/env bash
# Themes Zen and YouTube Music once they're ready, so nobody has to run their scripts by hand. They need the
# app to have been opened once first, which a fresh install hasn't done yet.
#   Zen: as soon as it has a profile, the theme is copied in (Zen shows it from its next start)
#   YouTube Music (Pear Desktop): once it has its settings file and is closed, the theme is selected in it
# Started at login (hypr/hyprland/execs.lua). Looks every 2 minutes while something is left to do and exits
# when nothing is.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/ninomae-shell"
ZEN_ROOTS=("$HOME/.var/app/app.zen_browser.zen/.zen" "$HOME/.zen")

mkdir -p "$STATE"
exec 9>"$STATE/apply-when-ready.lock"
flock -n 9 || exit 0 # Already running

zen_installed() { [[ -d $HOME/.var/app/app.zen_browser.zen ]] || command -v zen-browser >/dev/null || command -v zen >/dev/null; }
zen_unthemed() { # A Zen profile without the theme's files
    local root rel
    for root in "${ZEN_ROOTS[@]}"; do
        [[ -f $root/profiles.ini ]] || continue
        while IFS= read -r rel; do
            [[ -d $root/$rel && ! -f $root/$rel/chrome/userChrome.css ]] && return 0
        done < <(sed -n 's/^Path=//p' "$root/profiles.ini")
    done
    return 1
}
zen_opened() { [[ -f ${ZEN_ROOTS[0]}/profiles.ini || -f ${ZEN_ROOTS[1]}/profiles.ini ]]; }

YTM_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/YouTube Music/config.json"
ytm_installed() { command -v pear-desktop >/dev/null; }
ytm_opened() { [[ -f $YTM_CONFIG ]]; }
ytm_unthemed() { ytm_opened && ! grep -q 'youtube-music-theme\.css' "$YTM_CONFIG"; }
ytm_closed() { ! pgrep -f '/pear-desktop/' >/dev/null; } # It rewrites its settings file while open

zen_failed=0 ytm_failed=0
while true; do
    if (( ! zen_failed )) && zen_installed && zen_unthemed; then
        if "$HERE/zen/apply-theme.sh" >/dev/null 2>&1; then
            notify-send -a "Ninomae" -i applications-internet "Zen themed" "It matches your wallpaper from the next time you open it." 2>/dev/null
        else zen_failed=1; fi # Not again this session: themes/zen/apply-theme.sh by hand shows why
    fi
    if (( ! ytm_failed )) && ytm_installed && ytm_unthemed && ytm_closed; then
        if "$HERE/youtube-music/install-theme.sh" >/dev/null 2>&1; then
            notify-send -a "Ninomae" -i youtube-music "YouTube Music themed" "It matches your wallpaper from the next time you open it." 2>/dev/null
        else ytm_failed=1; fi
    fi
    # Anything left that could still happen this session?
    zen_left=0; (( ! zen_failed )) && zen_installed && { ! zen_opened || zen_unthemed; } && zen_left=1
    ytm_left=0; (( ! ytm_failed )) && ytm_installed && { ! ytm_opened || ytm_unthemed; } && ytm_left=1
    (( zen_left || ytm_left )) || exit 0
    sleep 120
done
