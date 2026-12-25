#!/usr/bin/env bash
# Tests the installer by running it for real in a sandbox: an empty home, no network, the system read-only,
# and stand-ins for sudo, dnf, rpm and the rest. Nothing outside the sandbox can be changed.
#   setup/test.sh            (needs bubblewrap and git)
# shellcheck disable=SC2034 # Set for lib.sh and the components, sourced in the tests
set -uo pipefail
if [[ -z ${IN_SANDBOX:-} ]]; then
    repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
    exec bwrap --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --tmpfs /home --dir "$HOME" \
        --ro-bind "$repo" /tmp/src --unshare-all --die-with-parent --new-session --clearenv \
        --setenv HOME "$HOME" --setenv USER "$USER" --setenv PATH /usr/bin:/usr/sbin --setenv IN_SANDBOX 1 \
        --setenv LANG C.UTF-8 --chdir "$HOME" bash /tmp/src/setup/test.sh
fi

# It empties $HOME between tests: only ever the sandbox's own, whatever the environment says
[[ "$(stat -fc %T /home)" == tmpfs && ! -w /usr && -d /tmp/src && ! -w /tmp/src && ! -e /run/user ]] || { echo "Not in the sandbox"; exit 1; }

S=$HOME/Ninomae-Shell BIN=/tmp/bin CALLS=/tmp/calls
mkdir -p $BIN; export PATH=$BIN:$PATH
# os-release fixtures: the default is Fedora; CachyOS/unsupported tests switch NINOMAE_OS_RELEASE
cat >/tmp/os-release-fedora <<'EOS'
NAME="Fedora Linux"
VERSION="44 (Workstation Edition)"
ID=fedora
VERSION_ID=44
PRETTY_NAME="Fedora Linux 44 (Workstation Edition)"
ID_LIKE="fedora"
EOS
cat >/tmp/os-release-cachyos <<'EOS'
NAME="CachyOS Linux"
PRETTY_NAME="CachyOS"
ID=cachyos
ID_LIKE=arch
BUILD_ID=rolling
EOS
cat >/tmp/os-release-arch <<'EOS'
NAME="Arch Linux"
PRETTY_NAME="Arch Linux"
ID=arch
BUILD_ID=rolling
ID_LIKE=arch
EOS
cat >/tmp/os-release-ubuntu <<'EOS'
NAME="Ubuntu"
PRETTY_NAME="Ubuntu 24.04 LTS"
ID=ubuntu
ID_LIKE=debian
EOS
export NINOMAE_OS_RELEASE=/tmp/os-release-fedora
# deterministic hardware probes: no GPU, one backlight (laptop-style: no ddcutil hardware fix)
mkdir -p /tmp/no-gpu /tmp/backlight; : >/tmp/backlight/panel
export NINOMAE_GPU_DIR=/tmp/no-gpu NINOMAE_BACKLIGHT_DIR=/tmp/backlight
git config --global user.email t@t; git config --global maintenance.auto false; git config --global gc.auto 0; git config --global user.name t; git config --global init.defaultBranch main
git config --global safe.directory '*'
stub() { printf '#!/bin/bash\necho "%s $*" >>%s\n%s\n' "$1" "$CALLS" "$2" >"$BIN/$1"; chmod +x "$BIN/$1"; }
for c in hyprctl systemctl fc-cache xdg-mime chsh gsettings matugen setsid; do stub $c 'exit 0'; done
stub pgrep 'exit 1'
stub cmake 'exit 1' # Not a real build
export PIP_RETRIES=0 PIP_TIMEOUT=1 # No network to wait for
stub sudo '[[ $1 == -A ]] && shift; [[ $1 == -v || $1 == -n ]] && exit 0; "$@"'
# dnf: installs by listing names in /tmp/rpms, all or nothing (as the real one), unless --skip-unavailable. /tmp/nopkg can't be had
stub dnf 'case $1 in
repolist) exit 0 ;; copr) [[ $2 == list ]] && cat /tmp/copr 2>/dev/null; [[ $2 == enable ]] && echo "x/lionheartp/Hyprland" >>/tmp/copr; exit 0 ;;
install) shift; skip=0; n=(); for a; do [[ $a == --skip-unavailable ]] && skip=1; [[ $a != -* && $a != terra,* ]] && n+=("$a"); done
  for a in "${n[@]}"; do if grep -qxF "$a" /tmp/nopkg 2>/dev/null; then (( skip )) || exit 1; else ok+=("$a"); fi; done
  printf "%s\n" "${ok[@]}" >>/tmp/rpms ;; esac'
stub rpm '[[ $1 == -E ]] && { echo 44; exit; }
st=0; for a; do case $a in -q|--qf|"") ;; %*) ;; *) grep -qxF "$a" /tmp/rpms 2>/dev/null || { echo "package $a is not installed"; st=1; } ;; esac; done; exit $st'
# pacman (CachyOS): installed list /tmp/pacpkgs, /tmp/notsync = AUR-only (not in sync repos), /tmp/nopkg = fails install
cat >$BIN/pacman <<'EOS'
#!/bin/bash
echo "pacman $*" >>/tmp/calls
fn=/tmp/pacpkgs; touch "$fn"
action=""; args=()
for a in "$@"; do case $a in -S|-T|-Si|-Qq|-Rns|-R|-Q) action=$a ;; --needed|--noconfirm|--asdeps) ;; -*) ;; *) args+=("$a") ;; esac; done
case $action in
-T) missing=(); for p in "${args[@]}"; do grep -qxF "$p" "$fn" || missing+=("$p"); done
    (( ${#missing[@]} )) && { printf '%s\n' "${missing[@]}"; exit 1; }; exit 0 ;;
-Si) for p in "${args[@]}"; do grep -qxF "$p" /tmp/notsync 2>/dev/null && exit 1; done; printf 'Name : %s\n' "${args[0]:-pkg}"; exit 0 ;;
-S) for p in "${args[@]}"; do grep -qxF "$p" /tmp/nopkg 2>/dev/null && exit 1; done
    for p in "${args[@]}"; do grep -qxF "$p" "$fn" || echo "$p" >>"$fn"; done; exit 0 ;;
-Qq|-Q) for p in "${args[@]}"; do grep -qxF "$p" "$fn" && echo "$p" || { echo "error: package '$p' was not found" >&2; exit 1; }; done; exit 0 ;;
-Rns|-R) for p in "${args[@]}"; do grep -qxF "$p" "$fn" || exit 1; grep -vxF "$p" "$fn" >"$fn.tmp" && mv "$fn.tmp" "$fn"; done; exit 0 ;;
*) exit 0 ;;
esac
EOS
chmod +x $BIN/pacman
cat >$BIN/pacman-conf <<'EOS'
#!/bin/bash
if [[ $1 == --repo-list ]]; then
    if [[ -f /tmp/repos ]]; then cat /tmp/repos
    else printf '%s\n' cachyos-v3 cachyos-extra-v3 cachyos-core-v3 cachyos core extra multilib; fi
fi
exit 0
EOS
chmod +x $BIN/pacman-conf

fails=0
t() { printf '\n%s\n' "$1"; }
check() { # check "what" command…
    local what=$1; shift
    if "$@" >/dev/null 2>&1; then printf '  ok    %s\n' "$what"
    else printf '  FAIL  %s\n' "$what"; fails=$((fails + 1)); tail -n 12 /tmp/out 2>/dev/null | sed 's/^/        | /'; fi
}
not() { ! "$@"; }
inst() { timeout 90 bash "$S/install.sh" "$@" >/tmp/out 2>&1 </dev/null; STATUS=$?; (( STATUS == 124 )) && echo "timed out" >>/tmp/out; }
out() { sed 's/\x1b\[[0-9;]*m//g' /tmp/out | grep -qE "$1"; }
fresh() { # An empty home and a clone of an origin made from these files
    cd /tmp || exit 1; rm -rf /tmp/origin /tmp/rpms /tmp/copr /tmp/nopkg /tmp/pacpkgs /tmp/notsync /tmp/repos "$CALLS" "$BIN/paru" "$BIN/yay"; find "$HOME" -mindepth 1 -delete; cd "$HOME" || exit 1; [[ ! -e /tmp/origin ]] || { echo "leftovers"; exit 1; }
    export NINOMAE_OS_RELEASE=/tmp/os-release-fedora
    git config --global user.email t@t; git config --global maintenance.auto false; git config --global gc.auto 0; git config --global user.name t; git config --global safe.directory '*'
    mkdir /tmp/origin
    tar -C /tmp/src --exclude=.git --exclude=assets/wallpapers --exclude=assets/fonts -cf - . | tar -C /tmp/origin -xf -
    mkdir -p /tmp/origin/assets/{wallpapers,fonts}; touch /tmp/origin/assets/wallpapers/purpgirl.png /tmp/origin/assets/fonts/f
    rm -f /tmp/origin/config/ninomae-shell/config.json /tmp/origin/config/hypr/hyprland/keyboard.lua
    # The wallpaper script only records how it was called, and makes the colour files
    cat >/tmp/origin/config/quickshell/Ninomae/scripts/colors/switchwall.sh <<'E'
#!/bin/bash
echo "switchwall $*" >>/tmp/calls
g=$HOME/.local/state/quickshell/user/generated; mkdir -p $g/terminal; touch $g/material_colors.scss $g/terminal/{sequences.txt,kitty-colors.conf}
E
    git -C /tmp/origin init -q -b main
    git -C /tmp/origin add -A && git -C /tmp/origin commit -qm one && git clone -q /tmp/origin "$S"
}
fresh_cachyos() { fresh; export NINOMAE_OS_RELEASE=/tmp/os-release-cachyos; }
stub_paru() { # A stand-in AUR helper that only records what it was asked to do
    cat >"$BIN/paru" <<'EOS'
#!/bin/bash
echo "paru $*" >>/tmp/calls
exit 0
EOS
    chmod +x "$BIN/paru"
}
hit() { grep -qE -- "$1" $CALLS; }

t "Configs on a fresh home"
fresh; mkdir -p ~/.config/kitty; echo mine >~/.config/kitty/kitty.conf
inst -y --only configs
check "succeeds" test $STATUS -eq 0
check "links kitty" test -L ~/.config/kitty
check "backs up what was there" grep -q mine ~/.dotfiles-backup-*/.config/kitty/kitty.conf
check "makes config.json" test -f "$S/config/ninomae-shell/config.json"
check "nothing else runs" not out "Packages"
inst -y --only configs
check "a second run skips it" out "already set up"
inst -y --only configs --redo
check "--redo doesn't skip it" not out "already set up"

t "Uninstall"
inst --uninstall -y
check "removes the link" not test -L ~/.config/kitty
check "no step is reported twice" test "$(sed 's/\x1b\[[0-9;]*m//g' /tmp/out | grep -c "^  . Login shell ")" -eq 1
check "puts the backup back" grep -q mine ~/.config/kitty/kitty.conf

t "Your wallpaper"
fresh; inst -y --only configs; : >$CALLS
(. /tmp/src/setup/lib.sh; DOTFILES=$S DRY_RUN=0 ASSUME_YES=1 REDO=1; . "$S/setup/common.sh"; . "$S/setup/components/shell.sh"; make_colours) >/tmp/out 2>&1
check "first run is dark" hit "switchwall --noswitch --mode dark"
touch ~/mine.png; sed -i 's|"wallpaperPath": ".*"|"wallpaperPath": "~/mine.png"|' "$S/config/ninomae-shell/config.json"; : >$CALLS
(. /tmp/src/setup/lib.sh; DOTFILES=$S DRY_RUN=0 ASSUME_YES=1 REDO=1; . "$S/setup/common.sh"; . "$S/setup/components/shell.sh"; make_colours) >/tmp/out 2>&1
check "then yours is kept" out "Colours from mine.png"
check "and so is the mode" not hit "--mode"

t "Interrupted"
fresh; U=~/.local/state/ninomae-install/unfinished; echo cava >/tmp/nopkg
inst -y --only packages,configs
check "remembers what failed, and only that" grep -qx packages $U
rm /tmp/nopkg; inst -y --only packages
check "forgets it once it is done" test ! -e $U

t "Packages"
fresh; echo cava >/tmp/nopkg; inst -y --only packages
check "one that can't be had doesn't cost the rest" grep -qx hyprland /tmp/rpms
check "it's named" out "Not installed: cava"
check "and the run fails" test $STATUS -ne 0
rm /tmp/nopkg; inst -y --only packages
check "the next run puts it in" grep -qx cava /tmp/rpms
echo xdg-desktop-portal-kde >>/tmp/rpms; : >$CALLS; inst -y --only packages --redo
check "-y doesn't remove the KDE portal" not hit "dnf remove"

t "Fedora power profiles"
fresh; echo tuned-ppd >>/tmp/rpms; inst -y --only packages
check "Workstation's tuned-ppd is left in place" not grep -qx power-profiles-daemon /tmp/rpms
check "the packages step succeeds" test $STATUS -eq 0
check "power-profiles-daemon is not enabled" not hit "systemctl enable --now power-profiles-daemon"
check "tuned-ppd is reported as the power profile daemon" grep -q "ok: Power profiles: tuned-ppd" "$HOME"/.cache/ninomae-install/*.log

t "Update"
fresh; inst -y --only configs
echo new >/tmp/origin/config/new; sed -i 's|^LINKS=(|&\n    ".config/new\|config/new"|' /tmp/origin/setup/common.sh
git -C /tmp/origin add -A; git -C /tmp/origin commit -qm two; : >$CALLS; rm -f /tmp/copr
echo '{"mine": 1}' >"$S/config/ninomae-shell/config.json"
inst --update -y
check "a link the pull added is made by the same update" test -L ~/.config/new
check "your settings are kept" grep -q mine "$S/config/ninomae-shell/config.json"
check "missing repositories are enabled" hit "dnf copr enable"
check "one log for the run" test "$(grep -l 'git pull' ~/.cache/ninomae-install/*.log | wc -l)" -eq 1
check "every step is in the summary" out "App themes +[A-Z]"
for m in "Calendar: a week view" "Calendar: undo" "README: pictures" "Bar: a clock"; do git -C /tmp/origin commit -q --allow-empty -m "$m"; done
inst --update -y
check "what's new, without the README's" out "What's new +3 changes since"
check "a line for each part, the newest change on it" out "Calendar +Undo \\+1"
inst --update -y
check "nothing new, nothing said" not out "What's new"
rm -f "$HOME/.local/state/ninomae-install/news"
git -C /tmp/origin commit -q --allow-empty -m "Dock: first time"; inst --update -y
check "works on the first update that has it" out "What's new +1 change since"
git -C /tmp/origin commit -q --allow-empty -m "Calendar: a year view"; git -C /tmp/origin commit -q --allow-empty -m "Calendar: undo"; inst --update -y
inst --news
check "all of it, asked for later" out "^ +A year view"
git -C /tmp/origin commit -q --allow-empty -m "Sidebar: by hand"; git -C "$S" pull -q; inst --update -y
check "pulled by hand counts too" out "Sidebar +By hand"
echo x >>/tmp/origin/README.md; git -C /tmp/origin commit -qam three; echo y >>"$S/README.md"; : >$CALLS
inst --update -y
check "a failed pull stops it" test $STATUS -ne 0
check "before anything is installed" not hit "dnf install"
check "and says what to do" out "Sort out the pull"
check "without going on to the next part" not out "Shell extras"

t "An update from Settings"
fresh; inst -y --only configs
export XDG_RUNTIME_DIR=/tmp/run; mkdir -p $XDG_RUNTIME_DIR; state=$XDG_RUNTIME_DIR/ninomae-update.json
quiet() { timeout 90 python3 -I "$S/setup/background.py" >/tmp/out 2>&1 </dev/null; STATUS=$?; cat $state >>/tmp/out; }
state() { jq -e "$1" $state; }
git -C /tmp/origin commit -q --allow-empty -m "Calendar: from Settings"; quiet
check "gets to the end" state '.state == "done"'
check "every part went somewhere" state '(.parts | length == 7) and all(.parts[]; .status != "wait" and .status != "now")'
check "a part that fails says why" state 'any(.parts[]; .status == "fail" and .msg != "")'
check "it pulled" test "$(git -C "$S" log -1 --format=%s)" = "Calendar: from Settings"
check "one log, and it's there" test -f "$(jq -r .log $state)"
stub sudo '[[ $1 == -n ]] && exit 1; [[ $1 == -A ]] && exit 1; exit 1'
git -C "$S" reset -q --hard HEAD; : >/tmp/rpms; quiet
check "without the password it stops" state '.state == "failed" and (.error | test("password"))'
stub sudo '[[ $1 == -A ]] && shift; [[ $1 == -v || $1 == -n ]] && exit 0; "$@"'
inst --update -y
check "one in a terminal after it clears that" not test -e $state

t "Cancelled during the pull"
fresh; inst -y --only configs
echo old >/tmp/origin/config/gtk-3.0/bookmarks; git -C /tmp/origin add -Af; git -C /tmp/origin commit -qm b; git -C "$S" pull -q
echo mine >"$S/config/gtk-3.0/bookmarks"
stub git '[[ " $* " == *" pull "* ]] && { touch /tmp/pulling; exec sleep 20; }; exec /usr/bin/git "$@"'
bash "$S/install.sh" --update -y >/tmp/out 2>&1 </dev/null & pid=$!
for _ in $(seq 100); do [[ -e /tmp/pulling ]] && break; sleep 0.1; done; sleep 0.3; kill -TERM $pid; wait $pid; rm -f $BIN/git
check "edited files are put back" grep -qx mine "$S/config/gtk-3.0/bookmarks"
check "no temporary files are left" not compgen -G "$HOME/.cache/ninomae-install/cmd.*"

t "What it starts doesn't keep the lock"
fresh
stub fc-cache '(sleep 8 </dev/null >/dev/null 2>&1 &)'; inst -y --only configs
stub fc-cache 'exit 0'; inst -y --only configs --redo
check "a program left running" not out "already running"

t "Distribution detection"
detect_fixture() { # detect_fixture FILE → "status|adapter|family|message"
    ( . /tmp/src/setup/distro/detect.sh; NINOMAE_OS_RELEASE=$1 distro_identify; st=$?
      printf '%s|%s|%s|%s\n' "$st" "$DISTRO_ADAPTER" "$DISTRO_FAMILY" "$DISTRO_UNSUPPORTED_MSG" )
}
detect_fixture /tmp/os-release-fedora >/tmp/out
check "Fedora is detected with the Fedora adapter" grep -q '^0|fedora|fedora|' /tmp/out
detect_fixture /tmp/os-release-cachyos >/tmp/out
check "CachyOS is detected with its own adapter" grep -q '^0|cachyos|arch|' /tmp/out
detect_fixture /tmp/os-release-arch >/tmp/out
check "Arch Linux is detected but explicitly unsupported" grep -q '^1||arch|.*Arch Linux is not supported' /tmp/out
detect_fixture /tmp/os-release-ubuntu >/tmp/out
check "Ubuntu is detected and refused clearly" grep -q '^1||unknown|Ubuntu is not supported' /tmp/out

t "Package manifest"
(. /tmp/src/setup/packages.sh
 mapfile -t fed < <(manifest_packages_for_distro fedora base)
 mapfile -t arch < <(manifest_packages_for_distro cachyos base)
 printf 'fedora=%s\narch=%s\n' "${#fed[@]}" "${#arch[@]}"
 printf '%s\n' "${fed[@]}" | grep -qx hyprland-uwsm && echo fedora-uwsm
 if printf '%s\n' "${arch[@]}" | grep -qx hyprland-uwsm; then echo arch-had-uwsm; fi
 if printf '%s\n' "${arch[@]}" | grep -qx '-'; then echo arch-had-dash; fi
 printf '%s\n' "${arch[@]}" | grep -qx hyprland && printf '%s\n' "${arch[@]}" | grep -qx quickshell && echo arch-base-ok
 printf '%s\n' "$(manifest_role_flags cachyos pear-desktop)" | grep -qx arch-aur && echo pear-aur
) >/tmp/out
check "Fedora keeps its package set" grep -qE '^fedora=[0-9]+$' /tmp/out
check "Fedora keeps hyprland-uwsm" grep -qx fedora-uwsm /tmp/out
check "CachyOS uses hyprland + uwsm, not hyprland-uwsm" not grep -qx arch-had-uwsm /tmp/out
check "The CachyOS base list has no '-' placeholder packages" not grep -qx arch-had-dash /tmp/out
check "CachyOS resolves core packages" grep -qx arch-base-ok /tmp/out
check "Pear Desktop is flagged as an optional AUR fallback" grep -qx pear-aur /tmp/out

t "Boot splash preview"
if command -v magick >/dev/null; then
    fresh_cachyos
    rm -rf "$S/assets/fonts"; ln -s /tmp/src/assets/fonts "$S/assets/fonts"
    cat >"$S/themes/sddm/Ninomae/theme.conf" <<'EOS'
background_color="#101014"
surface_container="#18181f"
surface_container_high="#22222c"
primary="#c8a2ff"
EOS
    "$S/themes/boot/install-boot-theme.sh" --build /tmp/boot-preview >/tmp/out 2>&1; BOOT_STATUS=$?
    check "CachyOS preview renders without root" test $BOOT_STATUS -eq 0
    check "with the Plymouth theme and badge assets" sh -c 'test -f /tmp/boot-preview/ninomae.plymouth && test -f /tmp/boot-preview/watermark.png && test -f /tmp/boot-preview/lock.png'
    export NINOMAE_OS_RELEASE=/tmp/os-release-fedora
    "$S/themes/boot/install-boot-theme.sh" --build /tmp/boot-preview-fedora >/tmp/out 2>&1; BOOT_STATUS=$?
    check "Fedora preview renders too" test $BOOT_STATUS -eq 0
    export NINOMAE_OS_RELEASE=/tmp/os-release-ubuntu
    "$S/themes/boot/install-boot-theme.sh" --build /tmp/boot-preview-ubuntu >/tmp/out 2>&1; BOOT_STATUS=$?
    check "unsupported distro refuses boot preview" test $BOOT_STATUS -ne 0
    check "with a clear message" out "isn't supported for the boot splash"
    export NINOMAE_OS_RELEASE=/tmp/os-release-fedora
else
    echo "  skip  ImageMagick (magick) not available"
fi

t "Unsupported distributions"
fresh; export NINOMAE_OS_RELEASE=/tmp/os-release-arch; : >$CALLS
inst -y --only configs
check "refuses Arch before any package action" test $STATUS -ne 0
check "says which distributions are supported" out "Supported distributions: Fedora and CachyOS"
check "calls no package manager or sudo" not hit "dnf|pacman|sudo"
check "doesn't link configs" not test -L ~/.config/hypr
export NINOMAE_OS_RELEASE=/tmp/os-release-ubuntu; : >$CALLS
inst -y --only configs
check "refuses unsupported derivatives clearly" out "Ubuntu is not supported"
check "and exits safely" not hit "dnf|pacman|sudo"
export NINOMAE_OS_RELEASE=/tmp/os-release-arch; : >$CALLS
inst --news
check "--news still reads on an unsupported distro" test $STATUS -eq 0
check "without package or system changes" not hit "dnf|pacman|sudo"
export NINOMAE_OS_RELEASE=/tmp/os-release-fedora

t "CachyOS packages"
fresh_cachyos; inst -y --only packages --dry-run
check "dry-run succeeds" test $STATUS -eq 0
check "shows the CachyOS repository step" out "CachyOS repositories"
check "installs nothing" not test -s /tmp/pacpkgs
check "and calls no package install" not hit "pacman -S --needed"
fresh_cachyos; inst -y --only packages
check "installs the base packages" test $STATUS -eq 0
check "with the CachyOS summary" out "packages · CachyOS repositories"
check "including Hyprland and Quickshell" sh -c 'grep -qx hyprland /tmp/pacpkgs && grep -qx quickshell /tmp/pacpkgs'
check "with English tessdata and mpv, so pacman isn't asked to pick a provider" sh -c 'grep -qx tesseract-data-eng /tmp/pacpkgs && grep -qx mpv /tmp/pacpkgs'
check "using pacman" hit "pacman -S --needed --noconfirm"
check "with no Fedora package commands" not hit "dnf"
fresh_cachyos; echo cava >/tmp/nopkg; inst -y --only packages
check "one package that can't be installed doesn't cost the rest" grep -qx hyprland /tmp/pacpkgs
check "it's named" out "Not installed: cava"
check "and the run fails" test $STATUS -ne 0

t "CachyOS AUR policy"
fresh_cachyos; echo vesktop-bin >/tmp/notsync; echo mpvpaper >>/tmp/notsync; stub_paru
inst -y --only packages
check "under -y the shell still installs" test $STATUS -eq 0
check "but AUR-only optional packages are skipped" sh -c '! grep -qx vesktop-bin /tmp/pacpkgs && ! grep -qx mpvpaper /tmp/pacpkgs'
check "and no AUR helper is run" not hit "paru "
check "with the manual command shown" grep -qE 'warn: vesktop-bin .*Install it manually: paru -S vesktop-bin' "$HOME"/.cache/ninomae-install/*.log
: >$CALLS
aur_call() { # aur_call yes|no [hide]: call the offer with a controlled answer and environment
    local answer=$1 hide=${2:-}
    ( . /tmp/src/setup/lib.sh
      DOTFILES=$S DRY_RUN=0 ASSUME_YES=0 INTERACTIVE=1
      . "$S/setup/common.sh"
      use_gum() { return 1; }
      list_leave() { :; }
      spin() { local _title=$1; shift; "$@"; }
      # Hide any host-installed AUR helper (the test host may have paru/yay installed)
      if [[ $hide == hide ]]; then
          command() { case "${1:-} ${2:-}" in "-v paru"|"-v yay") return 1 ;; esac; builtin command "$@"; }
      fi
      printf '%s\n' "$answer" | cachyos_offer_aur_package vesktop-bin "Vesktop" ) >/tmp/out 2>&1
    AUR_RC=$?
}
: >$CALLS; aur_call y
check "an explicit yes can install the optional AUR package" hit "paru -S --noconfirm vesktop-bin"
check "and returns success" test "$AUR_RC" -eq 0
: >$CALLS; aur_call n
check "an explicit no leaves the AUR untouched" not hit "paru "
check "and returns the skipped/manual status" test "$AUR_RC" -eq 2
rm -f "$BIN/paru"; : >$CALLS; aur_call y hide
check "without a helper it installs no helper itself" not hit "pacman -S --needed|^paru |^yay "
check "and gives the manual instruction instead" out "install an AUR helper"
check "returning the manual/unavailable status" test "$AUR_RC" -eq 2

t "CachyOS music role"
fresh_cachyos; echo pear-desktop >/tmp/notsync; stub_paru
inst -y --only music
check "under -y an AUR-only Pear Desktop isn't installed" not hit "paru "
check "the manual command is shown" out "paru -S pear-desktop"
check "the optional component doesn't fail the run" test $STATUS -eq 0
rm /tmp/notsync; stub pear-desktop 'exit 0'; : >$CALLS
inst -y --only music
check "from the official repository it installs normally" hit "pacman -S --needed --noconfirm pear-desktop"
check "and the music component finishes" test $STATUS -eq 0

t "The rest"
fresh; inst --check
check "check fails on an empty home" test $STATUS -ne 0
check "and doesn't say all set" not out "All set"
inst -y --only packages; inst -y --only configs
check "a run right after another isn't refused" not out "already running"
inst --only nonsense
check "an unknown component is refused" out "Unknown component"
inst
check "no terminal and no -y is refused" out "Not running in a terminal"
fresh; a=$(cd ~ && find . -path ./.cache -prune -o -print | sort | md5sum)
inst -y --dry-run; b=$(cd ~ && find . -path ./.cache -prune -o -print | sort | md5sum)
check "a dry run changes nothing" test "$a" = "$b"

echo; if (( fails )); then echo "$fails failed"; exit 1; else echo "All passed"; fi
