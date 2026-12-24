# shellcheck shell=bash
# Centralised dependency manifest: logical role | Fedora packages | CachyOS/Arch packages | scope | flags
# "role" is what installer code asks for; package names live only here and in the distro adapters.
# A "-" (or empty) package cell means the role isn't needed on that distribution.
# scopes: base = checked/installed by the Packages component; music = installed by the Music component;
#         runtime = looked up by scripts in config/quickshell (never part of the base install list).
# flags: arch-aur = on Arch-family systems without a sync-repo package, prefer an optional AUR fallback
#                    (explicit confirmation only; never required for the core shell; skipped under -y).
# Keep this file as data plus the small lookup helpers at the bottom.

PACKAGE_MANIFEST=(
    # Hyprland and its tools
    "hyprland|hyprland|hyprland|base|"
    "hyprland-uwsm|hyprland-uwsm|-|base|"
    "uwsm|uwsm|uwsm|base|"
    "hyprland-guiutils|hyprland-guiutils|hyprland-guiutils|base|"
    "hypridle|hypridle|hypridle|base|"
    "hyprpicker|hyprpicker|hyprpicker|base|"
    "hyprsunset|hyprsunset|hyprsunset|base|"
    "portal-hyprland|xdg-desktop-portal-hyprland|xdg-desktop-portal-hyprland|base|"
    "portal-gtk|xdg-desktop-portal-gtk|xdg-desktop-portal-gtk|base|"
    "portal-gnome|xdg-desktop-portal-gnome|xdg-desktop-portal-gnome|base|"
    # Quickshell and its Qt runtime modules
    "quickshell|quickshell|quickshell|base|"
    "qt6-svg|qt6-qtsvg|qt6-svg|base|"
    "qt6-positioning|qt6-qtpositioning|qt6-positioning|base|"
    "qt6-wayland|qt6-qtwayland|qt6-wayland|base|"
    "qt6-imageformats|qt6-qtimageformats|qt6-imageformats|base|"
    # Theming: wallpaper colours, GTK/Qt themes
    "matugen|matugen|matugen|base|"
    "adw-gtk-theme|adw-gtk3-theme|adw-gtk-theme|base|"
    "qt6ct|qt6ct|qt6ct|base|"
    "kvantum|kvantum|kvantum|base|"
    # Terminal, launcher, shell, and what the app keybinds open
    "kitty|kitty|kitty|base|"
    "fuzzel|fuzzel|fuzzel|base|"
    "fish|fish|fish|base|"
    "lsd|lsd|lsd|base|"
    "fastfetch|fastfetch|fastfetch|base|"
    "nautilus|nautilus|nautilus|base|"
    "btop|btop|btop|base|"
    "gnome-system-monitor|gnome-system-monitor|gnome-system-monitor|base|"
    # Steam and Vesktop (Discord with Vencord). Vesktop is AUR-only on plain Arch, but in CachyOS's repo.
    "steam|steam|steam|base|"
    "vesktop|vesktop|vesktop-bin|base|arch-aur"
    # Gaming tools the game launcher's per-game "Launch options" can switch on
    "gamemode|gamemode|gamemode|base|"
    "mangohud|mangohud|mangohud|base|"
    "gamescope|gamescope|gamescope|base|"
    # Gameplay clips: recorder, Qt Multimedia and yt-dlp
    "gpu-screen-recorder|gpu-screen-recorder|gpu-screen-recorder|base|"
    "qt6-multimedia|qt6-qtmultimedia|qt6-multimedia qt6-multimedia-ffmpeg|base|"
    "yt-dlp|yt-dlp|yt-dlp|base|"
    # Clipboard, screenshots, input
    "wl-clipboard|wl-clipboard|wl-clipboard|base|"
    "cliphist|cliphist|cliphist|base|"
    "grim|grim|grim|base|"
    "slurp|slurp|slurp|base|"
    # tesseract-data-eng satisfies Arch's tessdata provider in the same transaction (otherwise pacman
    # stops and asks, and the default is Afrikaans). Fedora's tesseract already pulls its English data.
    "tesseract|tesseract|tesseract tesseract-data-eng|base|"
    "wtype|wtype|wtype|base|"
    # Audio, media, hardware
    "wireplumber|wireplumber|wireplumber|base|"
    "pipewire-utils|pipewire-utils|pipewire-audio pipewire-pulse|base|"
    "pavucontrol|pavucontrol|pavucontrol|base|"
    "playerctl|playerctl|playerctl|base|"
    "cava|cava|cava|base|"
    # mpv is its own row so it stays a required repo package. Named in the same pacman transaction as
    # mpvpaper, it satisfies libmpv.so and pacman doesn't stop to choose between mpv and mpv-git.
    "mpv|-|mpv|base|"
    "mpvpaper|mpvpaper|mpvpaper|base|arch-aur"
    "ffmpeg|ffmpeg-free|ffmpeg|base|"
    "brightnessctl|brightnessctl|brightnessctl|base|"
    "easyeffects|easyeffects|easyeffects|base|"
    "lsp-plugins-lv2|lsp-plugins-lv2|lsp-plugins-lv2|base|"
    "networkmanager|NetworkManager|networkmanager|base|"
    "nm-connection-editor|nm-connection-editor|nm-connection-editor|base|"
    "bluez|bluez|bluez bluez-utils|base|"
    "blueman|blueman|blueman|base|"
    "upower|upower|upower|base|"
    "power-profiles-daemon|power-profiles-daemon|power-profiles-daemon|base|"
    # Compressed swap in RAM
    "zram-generator|zram-generator-defaults|zram-generator|base|"
    # Desktop services and helpers used by the shell
    "gnome-keyring|gnome-keyring|gnome-keyring|base|"
    "gnome-keyring-pam|gnome-keyring-pam|-|base|"
    "libsecret|libsecret|libsecret|base|"
    "geoclue|geoclue2|geoclue|base|"
    "libnotify|libnotify|libnotify|base|"
    "qalculate|qalculate|qalculate-qt|base|"
    "imagemagick|ImageMagick|imagemagick|base|"
    "jq|jq|jq|base|"
    "curl|curl|curl|base|"
    "psmisc|psmisc|psmisc|base|"
    "xdg-utils|xdg-utils|xdg-utils|base|"
    "inotify-tools|inotify-tools|inotify-tools|base|"
    "zenity|zenity|zenity|base|"
    "sqlite|sqlite|sqlite|base|"
    "emoji-fonts|google-noto-color-emoji-fonts|noto-fonts-emoji|base|"
    # Login screen (Fedora adds sddm-wayland-plasma in its adapter; CachyOS uses KWin + Plasma keyboard)
    "sddm|sddm|sddm|base|"
    "greeter-kwin|-|kwin|base|"
    "greeter-keyboard|-|plasma-keyboard|base|"
    # Building the Ninomae.Blobs/Particles plugins and the shell's Python helpers
    "git|git-core|git|base|"
    "cmake|cmake|cmake|base|"
    "ninja|ninja-build|ninja|base|"
    "gcc|gcc-c++|gcc|base|"
    "qt6-base-devel|qt6-qtbase-devel|qt6-base|base|"
    "qt6-declarative-devel|qt6-qtdeclarative-devel|qt6-declarative|base|"
    "qt6-shadertools-devel|qt6-qtshadertools-devel|qt6-shadertools|base|"
    "qt6-base-private-devel|qt6-qtbase-private-devel|-|base|"
    "python|python3|python|base|"
    # Settings → Keybinds names keys as your keyboard layout prints them
    "xkbcomp|xkbcomp|xorg-xkbcomp|base|"
    # This installer's interface
    "gum|gum|gum|base|"
    # Runtime helpers (config/quickshell scripts): building the drawer plugin and its Qt rebuild stamp
    "plugin-build-qtbase|qt6-qtbase-devel|qt6-base|runtime|"
    "plugin-build-qtdeclarative|qt6-qtdeclarative-devel|qt6-declarative|runtime|"
    "plugin-build-shadertools|qt6-qtshadertools-devel|qt6-shadertools|runtime|"
    "plugin-build-private|qt6-qtbase-private-devel|-|runtime|"
    "plugin-stamp-qtbase|qt6-qtbase|qt6-base|runtime|"
    "plugin-stamp-qtdeclarative|qt6-qtdeclarative|qt6-declarative|runtime|"
    "plugin-stamp-shadertools|-|qt6-shadertools|runtime|"
    "plugin-stamp-private|qt6-qtbase-private-devel|-|runtime|"
    # Optional Music component (installed on demand, not by the Packages component)
    "pear-desktop|pear-desktop|pear-desktop|music|arch-aur"
)

# manifest_rows [column]: tab-separated role, packages, scope, flags for the requested column
manifest_rows() {
    local column=$1 row role fedora arch scope flags pkgs
    for row in "${PACKAGE_MANIFEST[@]}"; do
        IFS='|' read -r role fedora arch scope flags <<<"$row"
        case $column in
            fedora) pkgs=$fedora ;;
            arch|cachyos) pkgs=$arch ;;
            *) return 1 ;;
        esac
        printf '%s\t%s\t%s\t%s\n' "$role" "$pkgs" "$scope" "$flags"
    done
}

# manifest_packages_for_distro <fedora|cachyos> <all|base|music> [--with-flags]
# Prints resolved package names, one per line. With --with-flags prints "package|flags" per package.
manifest_packages_for_distro() {
    local distro=$1 scope_want=${2:-base} with_flags=0
    [[ ${3:-} == --with-flags ]] && with_flags=1
    local column=arch
    [[ $distro == fedora ]] && column=fedora
    local role pkgs scope flags p
    local -a names=()
    while IFS=$'\t' read -r role pkgs scope flags; do
        [[ $scope_want == all || $scope == "$scope_want" ]] || continue
        [[ -n $pkgs && $pkgs != - ]] || continue
        read -r -a names <<<"$pkgs"
        for p in "${names[@]}"; do
            if (( with_flags )); then printf '%s|%s\n' "$p" "$flags"
            else printf '%s\n' "$p"; fi
        done
    done < <(manifest_rows "$column")
}

# manifest_role_packages <fedora|cachyos> <role>
manifest_role_packages() {
    local distro=$1 want=$2
    local column=arch
    [[ $distro == fedora ]] && column=fedora
    local role pkgs scope flags p
    local -a names=()
    while IFS=$'\t' read -r role pkgs scope flags; do
        if [[ $role == "$want" ]]; then
            [[ -n $pkgs && $pkgs != - ]] || return 0
            read -r -a names <<<"$pkgs"
            for p in "${names[@]}"; do printf '%s\n' "$p"; done
            return 0
        fi
    done < <(manifest_rows "$column")
}

# manifest_role_flags <fedora|cachyos> <role>
manifest_role_flags() {
    local distro=$1 want=$2
    local column=arch
    [[ $distro == fedora ]] && column=fedora
    local role pkgs scope flags
    while IFS=$'\t' read -r role pkgs scope flags; do
        if [[ $role == "$want" ]]; then
            printf '%s' "$flags"
            return 0
        fi
    done < <(manifest_rows "$column")
}

# manifest_arch_aur_packages <scope>: "package|role" for Arch-family packages with the arch-aur flag
manifest_arch_aur_packages() {
    local scope_want=${1:-base} role pkgs scope flags p
    local -a names=()
    while IFS=$'\t' read -r role pkgs scope flags; do
        [[ $scope == "$scope_want" ]] || continue
        [[ " $flags " == *" arch-aur "* ]] || continue
        [[ -n $pkgs && $pkgs != - ]] || continue
        read -r -a names <<<"$pkgs"
        for p in "${names[@]}"; do printf '%s|%s\n' "$p" "$role"; done
    done < <(manifest_rows arch)
}
