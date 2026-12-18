#!/usr/bin/env bash
# Nebula Shell — standalone installer
# Usage: bash -c "$(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install.sh)"
#        bash install.sh [--force] [--skip-sysupdate] [--no-wizard]
#
# Installs the Nebula shell and its Hyprland config (hyprland.lua, lua/, nebula/)
# into ~/.config/hypr, offering a backup of that folder first.

# ── colours ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; MAGENTA='\033[0;35m'
BOLD='\033[1m'; DIM='\033[2m'; RESET='\033[0m'

RULE='──────────────────────────────────────────────────────────────'
WIZARD_RUN=false

STEP_N=0
TOTAL_STEPS=23
WARNINGS=()
START_TS=$SECONDS

ok()     { echo -e "   ${GREEN}✓${RESET} $*"; }
warn()   { echo -e "   ${YELLOW}▲${RESET} $*"; WARNINGS+=("$*"); $WIZARD_RUN && echo "@@warn $*"; return 0; }
info()   { echo -e "   ${DIM}· $*${RESET}"; }
step()   {
  STEP_N=$((STEP_N + 1))
  printf "\n${BOLD}${MAGENTA}%02d${RESET}${DIM}/%02d${RESET}  ${BOLD}%s${RESET}\n" \
    "$STEP_N" "$TOTAL_STEPS" "$*"
  echo -e "${DIM}${RULE}${RESET}"
}
banner() { echo -e "${BOLD}${CYAN}$*${RESET}"; }
die()    { $WIZARD_RUN && echo "@@die $*"; echo -e "\n  ${RED}${BOLD}✗ FATAL${RESET}  ${RED}$*${RESET}\n" >&2; exit 1; }
has()    { command -v "$1" &>/dev/null; }

# ── XDG dirs ───────────────────────────────────────────────────────────────────
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# ── constants ─────────────────────────────────────────────────────────────────
REPO_URL="https://github.com/mora1ss/Nebula.git"
LEGACY_DIR="$XDG_CONFIG_HOME/quickshell"
INSTALL_DIR="${NEBULA_INSTALL_DIR:-$LEGACY_DIR/nebula}"
VENV_DIR="$XDG_STATE_HOME/quickshell/.venv"
PLUGIN_DIR="$INSTALL_DIR/plugins/WfRecorder"
NEBULA_PLUGIN_DIR="$INSTALL_DIR/plugins/Nebula"
VIDEOWALL_DIR="$INSTALL_DIR/plugins/VideoWall"
LAUNCHER_DIR="$INSTALL_DIR/cli/launcher"
NEBULA_CMD="nebula"
SKI_REPO="ilyamiro/Ski"
SKI_PREFIX="/usr/local"
SKI_STAMP="$XDG_STATE_HOME/nebula/ski-version"

# ── option defaults ───────────────────────────────────────────────────────────
ask=true
SKIP_SYSUPDATE=false
NO_WIZARD=false
UPDATE=false
W_STEPS=""
W_HYPR=keep
W_KEYS=0
T_KITTY=true
T_STAR=true
T_GREET=true
SELECTED_COMPONENTS=()

# ── parse flags ───────────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case $1 in
    -f|--force)           ask=false ;;
    -s|--skip-sysupdate)  SKIP_SYSUPDATE=true ;;
    --no-wizard)          NO_WIZARD=true ;;
    --update)             UPDATE=true; ask=false ;;
    --wizard-run)         WIZARD_RUN=true; ask=false ;;
    --steps)              W_STEPS=",$2,"; shift ;;
    --hypr)               W_HYPR="$2"; shift ;;
    --keys)               W_KEYS="$2"; shift ;;
    --kitty)              [[ $2 == 1 ]] && T_KITTY=true || T_KITTY=false; shift ;;
    --starship)           [[ $2 == 1 ]] && T_STAR=true || T_STAR=false; shift ;;
    --greeter)            [[ $2 == 1 ]] && T_GREET=true || T_GREET=false; shift ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS]"
      echo "  -f, --force            Skip all confirmations (no setup window)"
      echo "  -s, --skip-sysupdate   Skip pacman -Syu"
      echo "      --no-wizard        Ask in the terminal instead of opening the setup window"
      echo "      --update           Refresh packages, plugins and Nebula's files after a pull (used by nebula update)"
      echo "  -h, --help             Show this help"
      exit 0 ;;
  esac
  shift
done

MODE=full
if $WIZARD_RUN; then
  MODE=run
elif $UPDATE; then
  MODE=update
  SKIP_SYSUPDATE=true
elif $ask && ! $NO_WIZARD && [[ -n "$WAYLAND_DISPLAY" ]]; then
  MODE=boot
fi
want() {
  case $MODE in
    full) return 0 ;;
    boot) [[ ",base,aur,source,fonts," == *",$1,"* ]] ;;
    update) [[ "${W_STEPS:-,base,aur,packages,ski,fonts,python,plugins,system,hypr,}" == *",$1,"* ]] ;;
    run)  [[ "$W_STEPS" == *",$1,"* ]] ;;
  esac
}
group() { $WIZARD_RUN && echo "@@group $1"; return 0; }

if $WIZARD_RUN; then
  RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; MAGENTA=''; BOLD=''; DIM=''; RESET=''
  want sysupdate || SKIP_SYSUPDATE=true
  exec 3<&0 0</dev/null
  umask 077
  W_TMP="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/nebula-setup.XXXXXX")"
  trap 'rm -rf "$W_TMP"' EXIT
  IFS= read -r -u 3 W_PW || W_PW=""
  if [[ -n "$W_PW" ]]; then
    mkdir -p "$W_TMP/bin"
    printf '%s\n' "$W_PW" > "$W_TMP/pw"
    printf '#!/bin/sh\ncat "%s"\n' "$W_TMP/pw" > "$W_TMP/askpass"
    printf '#!/bin/sh\nexec /usr/bin/sudo -A "$@"\n' > "$W_TMP/bin/sudo"
    chmod 700 "$W_TMP/askpass" "$W_TMP/bin/sudo"
    export SUDO_ASKPASS="$W_TMP/askpass"
    export PATH="$W_TMP/bin:$PATH"
  fi
  unset W_PW
  umask 022
fi

$SKIP_SYSUPDATE && TOTAL_STEPS=$((TOTAL_STEPS - 1))
if $WIZARD_RUN || ! $ask || [[ "$MODE" != "full" ]]; then
  TOTAL_STEPS=$((TOTAL_STEPS - 1))
fi

# ── interactive wrapper (mirrors dots-hyprland's v()) ─────────────────────────
# Shows the command, optionally waits for confirmation, and handles failures.
v() {
  local execute=true
  if $ask; then
    echo -e "   ${DIM}${RULE}${RESET}"
    echo -e "   ${BOLD}run${RESET}  ${GREEN}$*${RESET}"
    while true; do
      echo -e "   ${DIM}[y] run    [s] skip    [e] exit    [!] run all without asking${RESET}"
      read -rp "   ❯ " p
      case $p in
        y|Y|"")  break ;;
        s|S)     execute=false; break ;;
        e|E)     die "Aborted by user." ;;
        "!")     ask=false; break ;;
        *)       echo -e "   ${DIM}enter y / s / e / !${RESET}" ;;
      esac
    done
  else
    echo -e "   ${DIM}❯ $*${RESET}"
  fi
  if $execute; then
    x "$@"
  else
    warn "Skipped: $*"
  fi
}

# ── error-handling executor (mirrors dots-hyprland's x()) ─────────────────────
x() {
  local status=0
  "$@" || status=$?
  while [[ $status -ne 0 ]]; do
    echo -e "   ${RED}✗ failed${RESET}  ${YELLOW}$*${RESET}"
    if $WIZARD_RUN; then
      echo "@@fail $status $*"
      IFS= read -r -u 3 p || p=e
    else
      echo -e "   ${DIM}[r] retry    [i] ignore    [e] exit${RESET}"
      read -rp "   ❯ " p || p=e
    fi
    case $p in
      r|R|"") "$@" && status=0 || status=$? ;;
      i|I)    warn "Ignoring failure: $*"; return 0 ;;
      e|E)    die "Aborted." ;;
    esac
  done
}

legacy_install() {
  [[ ! -e "$INSTALL_DIR" && -d "$LEGACY_DIR/.git" && -f "$LEGACY_DIR/cli/nebula/__main__.py" ]]
}

component_pkg() {
  case "$1" in
    zed)   echo "zed" ;;
    uwsm)  echo "uwsm" ;;
    zen)   echo "zen-browser-bin" ;;
    brave) echo "brave-bin" ;;
  esac
}

# ── Ski file manager (ported from Nebula 1.0) ─────────────────────────────────
ski_stage_install() {
  local stage="$1" prefix="$2" name

  sudo install -Dm755 "$stage/usr/bin/ski" "$prefix/bin/ski" || return 1
  sudo install -Dm644 "$stage/usr/share/applications/ski.desktop" "$prefix/share/applications/ski.desktop" || return 1
  sudo install -Dm644 "$stage/usr/share/icons/hicolor/scalable/apps/ski.svg" "$prefix/share/icons/hicolor/scalable/apps/ski.svg" || return 1
  sudo install -Dm644 "$stage/usr/share/xdg-desktop-portal/portals/ski.portal" "$prefix/share/xdg-desktop-portal/portals/ski.portal" || return 1
  sudo mkdir -p -m 755 "$prefix/share/dbus-1/services" || return 1
  for name in org.freedesktop.impl.portal.desktop.ski org.freedesktop.FileManager1; do
    sed "s|/usr/bin/ski|$prefix/bin/ski|" "$stage/usr/share/dbus-1/services/$name.service" \
      | sudo tee "$prefix/share/dbus-1/services/$name.service" >/dev/null || return 1
  done
  sudo install -Dm644 "$stage/usr/share/licenses/ski/LICENSE" "$prefix/share/licenses/ski/LICENSE" || return 1
}

ski_configure_defaults() {
  command -v ski >/dev/null 2>&1 || return 0

  if command -v xdg-mime >/dev/null 2>&1; then
    xdg-mime default ski.desktop inode/directory 2>/dev/null || true
    ok "Default file manager set to Ski (inode/directory)"
  fi

  local conf_dir="$XDG_CONFIG_HOME/xdg-desktop-portal"
  local conf="$conf_dir/portals.conf"
  local key="org.freedesktop.impl.portal.FileChooser"
  mkdir -p "$conf_dir"
  if [[ ! -f "$conf" ]]; then
    printf '[preferred]\n%s=ski\n' "$key" >"$conf"
  elif grep -q "^$key=" "$conf"; then
    sed -i "s|^$key=.*|$key=ski|" "$conf"
  elif grep -q '^\[preferred\]' "$conf"; then
    sed -i "/^\[preferred\]/a $key=ski" "$conf"
  else
    printf '\n[preferred]\n%s=ski\n' "$key" >>"$conf"
  fi
  ok "XDG portal FileChooser set to Ski"

  local env_dir="$XDG_CONFIG_HOME/environment.d"
  mkdir -p "$env_dir"
  printf 'GTK_USE_PORTAL=1\n' >"$env_dir/nebula-portal.conf"
  ok "GTK_USE_PORTAL=1 written to $env_dir/nebula-portal.conf"
}

# ── Swayimg image viewer (ported from Nebula 1.0) ─────────────────────────────
image_viewer_configure_defaults() {
  local desktop="swayimg.desktop"
  local apps_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
  local src="$INSTALL_DIR/assets/applications/swayimg.desktop"
  local cfg_src="$INSTALL_DIR/config/swayimg/init.lua"
  local cfg_dir="$XDG_CONFIG_HOME/swayimg"

  # A local entry without NoDisplay so Swayimg shows in "Open With" and the launcher.
  if [[ -f "$src" ]]; then
    mkdir -p "$apps_dir"
    install -Dm644 "$src" "$apps_dir/$desktop"
    ok "Swayimg desktop entry installed ($apps_dir/$desktop)"
  else
    warn "Swayimg desktop entry not found at $src"
  fi

  # init.lua hides the info overlay. Keep the user's first file as .bak
  # (then .bak.1, ...) so `nebula uninstall` can put it back.
  if [[ -f "$cfg_src" ]]; then
    mkdir -p "$cfg_dir"
    if [[ -f "$cfg_dir/init.lua" ]] && ! cmp -s "$cfg_dir/init.lua" "$cfg_src"; then
      local bak="$cfg_dir/init.lua.bak" n=1
      while [[ -e "$bak" ]]; do bak="$cfg_dir/init.lua.bak.$n"; n=$((n + 1)); done
      cp -a "$cfg_dir/init.lua" "$bak"
    fi
    install -Dm644 "$cfg_src" "$cfg_dir/init.lua"
    ok "Swayimg config installed ($cfg_dir/init.lua)"
  else
    warn "Swayimg config not found at $cfg_src"
  fi

  if command -v xdg-mime >/dev/null 2>&1; then
    local mimes=(
      image/avif image/bmp image/gif image/heif image/jpeg image/jpg image/jxl
      image/pbm image/pjpeg image/png image/svg+xml image/tiff image/webp
      image/x-bmp image/x-exr image/x-png image/x-portable-anymap
      image/x-portable-bitmap image/x-portable-graymap image/x-portable-pixmap
      image/x-targa image/x-tga
    )
    xdg-mime default "$desktop" "${mimes[@]}" 2>/dev/null || true
    ok "Default image viewer set to Swayimg"
  fi

  command -v update-desktop-database >/dev/null 2>&1 \
    && update-desktop-database -q "$apps_dir" 2>/dev/null || true
}

step_ski() {
  if [[ "$(uname -m)" != "x86_64" ]]; then
    warn "Ski prebuilt packages are x86_64 only — skipping."
    return 0
  fi

  if ! has jq; then
    warn "jq not found — skipping Ski installation."
    return 0
  fi

  local current=""
  [[ -x "$(command -v ski 2>/dev/null)" && -f "$SKI_STAMP" ]] && current="$(cat "$SKI_STAMP" 2>/dev/null || true)"

  local json tag url sums
  json="$(curl -fsSL --connect-timeout 15 --retry 3 "https://api.github.com/repos/$SKI_REPO/releases/latest" 2>/dev/null || true)"
  tag="$(jq -r '.tag_name // empty' <<<"$json" 2>/dev/null || true)"
  url="$(jq -r '[.assets[] | select(.name | test("x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // empty' <<<"$json" 2>/dev/null || true)"
  sums="$(jq -r '[.assets[] | select(.name == "SHA256SUMS")][0].browser_download_url // empty' <<<"$json" 2>/dev/null || true)"

  if [[ -z "$tag" || -z "$url" ]]; then
    warn "Could not resolve the Ski release from GitHub — skipping."
    return 0
  fi
  if [[ -n "$current" && "${tag#v}" == "$current" ]]; then
    ok "Ski ${current} already installed."
    ski_configure_defaults
    return 0
  fi

  info "Installing Ski ${tag#v} from $SKI_REPO…"
  mkdir -p "$XDG_CACHE_HOME"
  local work archive
  work="$(mktemp -d "$XDG_CACHE_HOME/nebula-ski.XXXXXX")"
  archive="$work/${url##*/}"

  if ! curl -fL# --connect-timeout 15 --retry 3 "$url" -o "$archive"; then
    warn "Could not download Ski — skipping."
    rm -rf "$work"
    return 0
  fi

  local verified=true
  if [[ -n "$sums" ]] && curl -fsSL --connect-timeout 15 --retry 3 "$sums" -o "$work/SHA256SUMS"; then
    if ! ( cd "$work" && grep -F " ${archive##*/}" SHA256SUMS | sha256sum -c --quiet - ); then
      warn "Ski checksum verification failed — skipping."
      verified=false
    fi
  fi

  if [[ "$verified" == true ]]; then
    mkdir -p "$work/stage"
    if tar -xzf "$archive" -C "$work/stage" && ski_stage_install "$work/stage" "$SKI_PREFIX"; then
      mkdir -p "$(dirname "$SKI_STAMP")"
      printf '%s\n' "${tag#v}" >"$SKI_STAMP"
      ok "Ski ${tag#v} installed."
      command -v update-desktop-database >/dev/null 2>&1 && sudo update-desktop-database "$SKI_PREFIX/share/applications" >/dev/null 2>&1 || true
      command -v gtk-update-icon-cache >/dev/null 2>&1 && sudo gtk-update-icon-cache -qf "$SKI_PREFIX/share/icons/hicolor" >/dev/null 2>&1 || true
      ski_configure_defaults
    else
      warn "Ski installation failed."
    fi
  fi
  rm -rf "$work"
}

# ── guard: no sudo / root ─────────────────────────────────────────────────────
[[ "$(whoami)" == "root" ]] && die "Run as your normal user, NOT as root or with sudo."

# ── banner ────────────────────────────────────────────────────────────────────
if ! $WIZARD_RUN && ! $UPDATE; then
clear
banner "
  ███╗   ██╗███████╗██████╗ ██╗   ██╗██╗      █████╗
  ████╗  ██║██╔════╝██╔══██╗██║   ██║██║     ██╔══██╗
  ██╔██╗ ██║█████╗  ██████╔╝██║   ██║██║     ███████║
  ██║╚██╗██║██╔══╝  ██╔══██╗██║   ██║██║     ██╔══██║
  ██║ ╚████║███████╗██████╔╝╚██████╔╝███████╗██║  ██║
  ╚═╝  ╚═══╝╚══════╝╚═════╝  ╚═════╝ ╚══════╝╚═╝  ╚═╝
"
echo -e "  ${DIM}a dreamy desktop shell for Hyprland, built with Quickshell${RESET}"
echo ""
echo -e "  ${DIM}repo${RESET}    ${CYAN}${REPO_URL}${RESET}"
echo -e "  ${DIM}target${RESET}  ${CYAN}${INSTALL_DIR}${RESET}"
echo -e "  ${DIM}venv${RESET}    ${CYAN}${VENV_DIR}${RESET}"

REMOTE_JSON="$(curl -fsS --max-time 5 https://api.github.com/repos/mora1ss/Nebula/commits/master 2>/dev/null)"
REMOTE_SHA="$(sed -n 's/^  "sha": "\([0-9a-f]*\)".*/\1/p' <<<"$REMOTE_JSON" | head -n1)"
REMOTE_DATE="$(sed -n 's/^ *"date": "\([^"]*\)".*/\1/p' <<<"$REMOTE_JSON" | head -n1)"
if [[ -n "$REMOTE_SHA" ]]; then
  echo -e "  ${DIM}latest${RESET}  ${CYAN}${REMOTE_SHA:0:7}${RESET}  ${DIM}$(date -d "$REMOTE_DATE" '+%Y-%m-%d %H:%M' 2>/dev/null)${RESET}"
fi
LOCAL_SHA=""
LOCAL_DIR="$INSTALL_DIR"
legacy_install && LOCAL_DIR="$LEGACY_DIR"
if has git && [[ -d "$LOCAL_DIR/.git" ]]; then
  LOCAL_SHA="$(git -C "$LOCAL_DIR" rev-parse HEAD 2>/dev/null)"
  echo -e "  ${DIM}local${RESET}   ${CYAN}${LOCAL_SHA:0:7}${RESET}  ${DIM}$(git -C "$LOCAL_DIR" log -1 --format=%cd --date=format:'%Y-%m-%d %H:%M' 2>/dev/null)${RESET}"
fi
if legacy_install; then
  echo -e "  ${DIM}moves${RESET}   ${CYAN}${LEGACY_DIR}${RESET} ${DIM}→${RESET} ${CYAN}${INSTALL_DIR}${RESET}"
fi
SELF="$(readlink -f "$0" 2>/dev/null)"
if [[ -n "$REMOTE_SHA" && -n "$LOCAL_SHA" && "$LOCAL_SHA" != "$REMOTE_SHA" && "$SELF" == "$LOCAL_DIR/install.sh" ]]; then
  echo ""
  echo -e "  ${YELLOW}▲ This installer is from your local copy, which is behind GitHub.${RESET}"
  echo -e "  ${DIM}  For the latest installer run:${RESET} ${CYAN}bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install.sh)\"${RESET}"
fi
echo ""
echo -e "  ${DIM}If you already have ~/.config/hypr/hyprland.lua it is kept; Nebula only adds ~/.config/hypr/nebula/${RESET}"
echo -e "  ${DIM}and one require line per file. Without one, Nebula's starter config is copied in.${RESET}"
echo ""
fi

# ── sanity: must be Arch ──────────────────────────────────────────────────────
has pacman || die "pacman not found — this installer is for Arch Linux only."

HYPR_DIR="$XDG_CONFIG_HOME/hypr"

echo -e "  ${BOLD}Nebula needs Hyprland 0.56+ with a Lua config${RESET} ${DIM}(~/.config/hypr/hyprland.lua).${RESET}"
HYPR_VER=""
has Hyprland && HYPR_VER="$(Hyprland --version 2>/dev/null | sed -n 's/^Hyprland \([0-9][0-9.]*\).*/\1/p' | head -n1)"
if [[ -n "$HYPR_VER" && "$(printf '%s\n' 0.56 "$HYPR_VER" | sort -V | head -n1)" != "0.56" ]]; then
  $SKIP_SYSUPDATE && die "Hyprland $HYPR_VER is older than 0.56 and --skip-sysupdate is set. Update Hyprland first, then re-run."
  echo -e "  ${YELLOW}▲ Hyprland $HYPR_VER is older than 0.56.${RESET} ${DIM}The system update step upgrades it.${RESET}"
elif [[ -n "$HYPR_VER" ]]; then
  echo -e "  ${DIM}Found Hyprland $HYPR_VER.${RESET}"
fi
if [[ -f "$HYPR_DIR/hyprland.conf" && ! -f "$HYPR_DIR/hyprland.lua" ]]; then
  echo ""
  echo -e "  ${YELLOW}▲ You have hyprland.conf but no hyprland.lua.${RESET}"
  echo -e "  ${DIM}  Nebula only works with the Lua config, so it adds a starter hyprland.lua next to it.${RESET}"
  echo -e "  ${DIM}  Your hypr folder is backed up first. Move your own settings into Lua afterwards to keep them${RESET}"
  echo -e "  ${DIM}  (Hyprland drops hyprland.conf support in 0.57 anyway).${RESET}"
  if $ask; then
    echo -e "  Continue? [y/N]"
    read -rp "   ❯ " cont
    [[ "${cont,,}" == "y" ]] || die "Stopped before changing anything."
  fi
fi
echo ""

# ── offer backup ──────────────────────────────────────────────────────────────
if want backup; then
group backup
step "Backup (optional)"
bk=n
$WIZARD_RUN && bk=y
if $ask; then
  echo -e "  Back up ${CYAN}~/.config${RESET} before we start? [y/N]"
  read -rp "   ❯ " bk
fi
case $bk in
  y|Y)
    BACKUP_DIR="$HOME/nebula-backup-$(date +%Y%m%d-%H%M%S)"
    info "Backing up to $BACKUP_DIR ..."
    has rsync || sudo pacman -S --needed --noconfirm rsync
    rsync -a --info=progress2 "$XDG_CONFIG_HOME/" "$BACKUP_DIR/config/"
    ok "Backup complete"
    ;;
  *) info "Skipping backup" ;;
esac

fi

# ── optional components (interactive terminal only) ───────────────────────────
if ! $WIZARD_RUN && $ask && [[ "$MODE" == "full" ]] && want components; then
group components
step "Components (optional)"
COMPONENT_KEYS=(zed uwsm zen brave)
COMPONENT_LABELS=("Zed" "UWSM" "Zen browser" "Brave browser")
echo -e "  Available optional components:"
for comp_idx in "${!COMPONENT_KEYS[@]}"; do
  printf '    %d) %s\n' "$((comp_idx + 1))" "${COMPONENT_LABELS[$comp_idx]}"
done
echo ""
while true; do
  read -rp "   ❯ Which ones to enable? (numbers/names separated by commas, 'all', or Enter for none): " comp_answer || comp_answer="none"
  comp_answer="${comp_answer:-none}"
  SELECTED_COMPONENTS=()
  comp_valid=1
  IFS=',' read -r -a comp_tokens <<<"$comp_answer"
  for comp_token in "${comp_tokens[@]}"; do
    comp_token="${comp_token//[[:space:]]/}"
    comp_token="${comp_token,,}"
    [[ -z "$comp_token" ]] && continue
    if [[ "$comp_token" == "none" ]]; then
      SELECTED_COMPONENTS=()
      break
    elif [[ "$comp_token" == "all" ]]; then
      SELECTED_COMPONENTS=("${COMPONENT_KEYS[@]}")
      break
    elif [[ "$comp_token" =~ ^[0-9]+$ ]]; then
      comp_idx=$((comp_token - 1))
      if (( comp_idx >= 0 && comp_idx < ${#COMPONENT_KEYS[@]} )); then
        SELECTED_COMPONENTS+=("${COMPONENT_KEYS[$comp_idx]}")
      else
        echo -e "   ${YELLOW}▲${RESET} invalid number: $comp_token"
        comp_valid=0
      fi
    elif [[ " ${COMPONENT_KEYS[*]} " == *" $comp_token "* ]]; then
      SELECTED_COMPONENTS+=("$comp_token")
    else
      echo -e "   ${YELLOW}▲${RESET} unknown component: $comp_token"
      comp_valid=0
    fi
  done
  (( comp_valid )) && break
done
COMPONENT_UNIQUE=()
for comp in "${SELECTED_COMPONENTS[@]}"; do
  [[ " ${COMPONENT_UNIQUE[*]:-} " == *" $comp "* ]] || COMPONENT_UNIQUE+=("$comp")
done
SELECTED_COMPONENTS=("${COMPONENT_UNIQUE[@]}")
if (( ${#SELECTED_COMPONENTS[@]} )); then
  info "optional components: ${SELECTED_COMPONENTS[*]}"
else
  info "optional components: none"
fi
fi

# ── base tools ────────────────────────────────────────────────────────────────
if want base; then
group base
step "Base tools"
has git || v sudo pacman -S --needed --noconfirm git
has rsync || v sudo pacman -S --needed --noconfirm rsync
ok "git, rsync"

if ! has hyprland; then
  warn "Hyprland not found. You should have a running Hyprland session before launching Nebula."
fi

fi

# ── system update ─────────────────────────────────────────────────────────────
if ! $SKIP_SYSUPDATE && want sysupdate; then
  group sysupdate
  step "System update"
  if $WIZARD_RUN; then
    v sudo pacman -Syu --noconfirm
  else
    v sudo pacman -Syu
  fi
fi

# ── AUR helper ────────────────────────────────────────────────────────────────
if want aur; then
group aur
step "AUR helper"
AUR_HELPER=""
for h in yay paru; do has "$h" && { AUR_HELPER="$h"; break; }; done

if [[ -z "$AUR_HELPER" ]]; then
  warn "No AUR helper found — installing yay-bin..."
  v sudo pacman -S --needed --noconfirm base-devel
  tmpdir=$(mktemp -d)
  v git clone https://aur.archlinux.org/yay-bin.git "$tmpdir/yay-bin"
  (cd "$tmpdir/yay-bin" && x makepkg -si --noconfirm)
  rm -rf "$tmpdir"
  AUR_HELPER="yay"
fi
ok "AUR helper: $AUR_HELPER"

fi

# ── clone / update repo ───────────────────────────────────────────────────────
if want source; then
step "Nebula source"
if legacy_install; then
  info "Nebula now lives in $INSTALL_DIR so other Quickshell configs can sit beside it."
  "$LEGACY_DIR/bin/nebula" stop >/dev/null 2>&1 && info "Stopped the running shell so its folder can move"
  MOVE_TMP="$XDG_CONFIG_HOME/.quickshell-nebula-move.$$"
  mv "$LEGACY_DIR" "$MOVE_TMP" && mkdir -p "$LEGACY_DIR" && mv "$MOVE_TMP" "$INSTALL_DIR" \
    || die "Could not move $LEGACY_DIR to $INSTALL_DIR"
  ok "Moved $LEGACY_DIR → $INSTALL_DIR"
  if grep -rqsF "$LEGACY_DIR/greeter.qml" /etc/greetd; then
    warn "Your greetd config still runs $LEGACY_DIR/greeter.qml — change it to $INSTALL_DIR/greeter.qml"
  fi
fi
if [[ -d "$INSTALL_DIR/.git" ]]; then
  warn "$INSTALL_DIR already exists."
  upd=y
  if $ask; then
    echo -e "  Update to latest? [Y/n]"
    read -rp "   ❯ " upd
  fi
  if [[ "${upd,,}" != "n" ]]; then
    v git -C "$INSTALL_DIR" fetch
    if git -C "$INSTALL_DIR" merge --ff-only "@{u}"; then
      ok "Updated to $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
    else
      warn "Local changes in $INSTALL_DIR block the update."
      rst=n
      if $ask; then
        echo -e "  Back up the folder and reset it to the latest version? [y/N]"
        read -rp "   ❯ " rst
      fi
      if [[ "${rst,,}" == "y" ]]; then
        RESET_BAK="${INSTALL_DIR}.bak.$(date +%s)"
        cp -a "$INSTALL_DIR" "$RESET_BAK"
        ok "Backed up to $RESET_BAK"
        v git -C "$INSTALL_DIR" reset --hard "@{u}"
      else
        die "Commit, stash or remove your changes in $INSTALL_DIR and re-run."
      fi
    fi
  else
    ok "Keeping existing install at $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
  fi
else
  if [[ -d "$INSTALL_DIR" ]]; then
    warn "$INSTALL_DIR exists but is not a git repo."
    rep=n
    if $ask; then
      echo -e "  Back it up and replace? [y/N]"
      read -rp "   ❯ " rep
    fi
    [[ "${rep,,}" == "y" ]] || die "Move or delete $INSTALL_DIR and re-run."
    mv "$INSTALL_DIR" "${INSTALL_DIR}.bak.$(date +%s)"
    ok "Backed up"
  fi
  v git clone "$REPO_URL" "$INSTALL_DIR"
fi

fi

if [[ $MODE == boot ]]; then
  step "Setup window"
  BOOT_PKGS=(qt6-base qt6-declarative qt6-wayland qt6-svg qt6-shadertools python)
  pacman -Qq quickshell-git &>/dev/null || BOOT_PKGS+=(quickshell)
  v sudo pacman -S --needed "${BOOT_PKGS[@]}"
  fc-list | grep -qi "Material Symbols" || v "$AUR_HELPER" -S --needed ttf-material-symbols-variable-git
fi

# ── pacman packages ───────────────────────────────────────────────────────────
if want packages; then
group packages
step "Pacman packages"
PACMAN_PKGS=(
  hyprland hypridle hyprpicker
  pipewire pipewire-pulse wireplumber libpipewire libpulse
  networkmanager bluez bluez-utils upower
  python grim slurp wf-recorder swappy wl-clipboard wtype ffmpeg ffmpegthumbnailer
  cava brightnessctl playerctl curl unzip jq xdg-utils xdg-user-dirs libnotify qrencode sound-theme-freedesktop
  imagemagick swayimg kdeconnect sshfs mpv tesseract tesseract-data-eng gperftools
  qt6-base qt6-declarative qt6-wayland qt6-svg qt6-multimedia qt6-shadertools
  qt6ct papirus-icon-theme
  libqalculate
  noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-fira-sans ttf-fira-code ttf-jetbrains-mono ttf-firacode-nerd
  kitty fastfetch librsvg starship
  gcc cmake extra-cmake-modules
  libva wayland-protocols
)
pacman -Qq quickshell-git &>/dev/null || PACMAN_PKGS+=(quickshell)

COMPONENT_PACMAN_PKGS=()
COMPONENT_AUR_PKGS=()
for comp in "${SELECTED_COMPONENTS[@]}"; do
  comp_pkg="$(component_pkg "$comp")"
  [[ -n "$comp_pkg" ]] || continue
  if pacman -Si "$comp_pkg" &>/dev/null; then
    COMPONENT_PACMAN_PKGS+=("$comp_pkg")
  else
    COMPONENT_AUR_PKGS+=("$comp_pkg")
  fi
done
(( ${#COMPONENT_PACMAN_PKGS[@]} )) && PACMAN_PKGS+=("${COMPONENT_PACMAN_PKGS[@]}")

PACMAN_PKGS_OPT=(ddcutil yt-dlp easyeffects adw-gtk-theme)
v sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}"
sudo pacman -S --needed --noconfirm "${PACMAN_PKGS_OPT[@]}" \
  || warn "Optional packages failed (${PACMAN_PKGS_OPT[*]})"
image_viewer_configure_defaults

# ── uv (fast Python package manager) ─────────────────────────────────────────
step "uv (Python toolchain)"
if ! has uv; then
  info "Installing uv (direct binary download — avoids installer script hang)..."
  _UV_ARCH="$(uname -m)-unknown-linux-gnu"
  _UV_TMP="/tmp/uv-${_UV_ARCH}.tar.gz"
  mkdir -p "$HOME/.local/bin"
  curl -LsSf \
    "https://github.com/astral-sh/uv/releases/latest/download/uv-${_UV_ARCH}.tar.gz" \
    -o "$_UV_TMP"
  tar -xzf "$_UV_TMP" -C /tmp/
  install -m755 "/tmp/uv-${_UV_ARCH}/uv"  "$HOME/.local/bin/uv"
  install -m755 "/tmp/uv-${_UV_ARCH}/uvx" "$HOME/.local/bin/uvx"
  rm -rf "$_UV_TMP" "/tmp/uv-${_UV_ARCH}"
  export PATH="$HOME/.local/bin:$PATH"
fi
ok "uv: $(uv --version 2>/dev/null || echo 'installed')"

# ── AUR packages ──────────────────────────────────────────────────────────────
step "AUR packages"
AUR_PKGS=(
  grimblast-git cliphist
  matugen-bin
  ttf-material-symbols-variable-git
)
(( ${#COMPONENT_AUR_PKGS[@]} )) && AUR_PKGS+=("${COMPONENT_AUR_PKGS[@]}")

if $ask; then
  for pkg in "${AUR_PKGS[@]}"; do v "$AUR_HELPER" -S --needed "$pkg"; done
else
  v "$AUR_HELPER" -S --needed --noconfirm "${AUR_PKGS[@]}"
fi

fi

# ── Ski file manager ──────────────────────────────────────────────────────────
if want ski; then
group ski
step "Ski file manager"
step_ski
fi

# Rubik (UI), Titan One and Google Sans Flex (display) and Literata (reading)
if want fonts; then
group fonts
# straight from the Google Fonts repo;
# the ttf-rubik AUR package is broken
step "Fonts"
FONTS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
GF="https://raw.githubusercontent.com/google/fonts/main"
mkdir -p "$FONTS_DIR"

fetch_font() {
  local name="$1" dir="$2"; shift 2
  if fc-list | grep -qi "$name"; then
    ok "$name already installed"
    return
  fi
  local pair
  for pair in "$@"; do
    curl -L --fail -s "$GF/$dir/${pair%%|*}" -o "$FONTS_DIR/${pair##*|}" \
      || { warn "$name download failed"; return; }
  done
  ok "$name installed"
}

fetch_font "Rubik"             ofl/rubik              "Rubik%5Bwght%5D.ttf|Rubik[wght].ttf" "Rubik-Italic%5Bwght%5D.ttf|Rubik-Italic[wght].ttf"
fetch_font "Titan One"         ofl/titanone           "TitanOne-Regular.ttf|TitanOne-Regular.ttf"
fetch_font "Just Another Hand" apache/justanotherhand "JustAnotherHand-Regular.ttf|JustAnotherHand-Regular.ttf"
fetch_font "Google Sans Flex"  ofl/googlesansflex     "GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf|GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
fetch_font "Literata"          ofl/literata           "Literata%5Bopsz%2Cwght%5D.ttf|Literata[opsz,wght].ttf" "Literata-Italic%5Bopsz%2Cwght%5D.ttf|Literata-Italic[opsz,wght].ttf"
fc-cache -f "$FONTS_DIR" >/dev/null

fi

if [[ $MODE == boot ]]; then
  has qs || die "Quickshell did not install. Run again with --no-wizard to install from the terminal."
  echo ""
  info "Opening the setup window. Choose what to install there."
  info "If it doesn't open, run: bash install.sh --no-wizard"
  NEBULA_SETUP_MODE=install NEBULA_INSTALL_DIR="$INSTALL_DIR" qs -n -p "$INSTALL_DIR/setup.qml" >/dev/null 2>&1
  exit $?
fi

# ── Python venv via uv ────────────────────────────────────────────────────────
if want python; then
group python
step "Python environment"
mkdir -p "$(dirname "$VENV_DIR")"
if "$VENV_DIR/bin/python" -c 'import sys; sys.exit(sys.version_info[:2] != (3, 12))' 2>/dev/null; then
  ok "Python venv already there, keeping it"
else
  v uv venv --clear --prompt nebula "$VENV_DIR" -p 3.12
fi
v uv pip install materialyoucolor Pillow fonttools skia-pathops --python "$VENV_DIR/bin/python"
ok "Python venv ready at $VENV_DIR"
CLOCK_FONT_SRC="$FONTS_DIR/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
[[ -f "$CLOCK_FONT_SRC" ]] || CLOCK_FONT_SRC="$(fc-list -f '%{file}\n' 'Google Sans Flex' | grep -m1 'GoogleSansFlex\[')"
if [[ -f "$CLOCK_FONT_SRC" && ! -f "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" ]]; then
  "$VENV_DIR/bin/python" "$INSTALL_DIR/scripts/flex_clock_font.py" "$CLOCK_FONT_SRC" "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" \
    && fc-cache -f "$FONTS_DIR" >/dev/null && ok "Google Sans Flex Clock generated" \
    || warn "Google Sans Flex Clock generation failed"
fi

fi

# ── WfRecorder plugin ─────────────────────────────────────────────────────────
if want plugins; then
group plugins
step "WfRecorder plugin"
if [[ -f "$PLUGIN_DIR/build.sh" ]]; then
  v sudo pacman -S --needed --noconfirm cmake extra-cmake-modules
  v bash "$PLUGIN_DIR/build.sh"
  ok "Plugin built"
else
  warn "No build.sh at $PLUGIN_DIR — skipping (screen recording may not work)"
fi

# ── Nebula plugin (stats, sparklines, material shapes) ────────────────────────
step "Nebula plugin"
if [[ -f "$NEBULA_PLUGIN_DIR/build.sh" ]]; then
  v bash "$NEBULA_PLUGIN_DIR/build.sh"
  ok "Plugin built"
else
  warn "No build.sh at $NEBULA_PLUGIN_DIR — stats, sparklines and shapes need it"
fi

# ── video wallpaper engine ────────────────────────────────────────────────────
step "Video wallpaper engine"
if [[ -f "$VIDEOWALL_DIR/build.sh" ]]; then
  v bash "$VIDEOWALL_DIR/build.sh" && ok "Engine built" || warn "Video wallpaper engine failed to build — videos show as still frames"
else
  warn "No build.sh at $VIDEOWALL_DIR — videos show as still frames"
fi

fi

# ── nebula command ────────────────────────────────────────────────────────────
if want system; then
group system
step "nebula command"
NEBULA_BIN="/usr/local/bin/nebula"
NEBULA_CMD="nebula"
if [[ -f "$LAUNCHER_DIR/build.sh" ]]; then
  v bash "$LAUNCHER_DIR/build.sh"
  [[ -x "$LAUNCHER_DIR/build/nebula" ]] && v sudo install -Dm755 "$LAUNCHER_DIR/build/nebula" "$NEBULA_BIN"
fi
if [[ -x "$NEBULA_BIN" ]] && cmp -s "$LAUNCHER_DIR/build/nebula" "$NEBULA_BIN"; then
  [[ -L "$HOME/.local/bin/nebula" ]] && rm -f "$HOME/.local/bin/nebula"
  ok "nebula installed to $NEBULA_BIN (run \`nebula help\`)"
else
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$INSTALL_DIR/bin/nebula" "$HOME/.local/bin/nebula"
  NEBULA_CMD="$HOME/.local/bin/nebula"
  warn "nebula was not installed to $NEBULA_BIN — linked ~/.local/bin/nebula instead"
fi
NEBULA_EXEC="$NEBULA_BIN"
[[ "$NEBULA_CMD" == "nebula" ]] || NEBULA_EXEC="$NEBULA_CMD"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
mkdir -p "$DATA_DIR/applications" "$DATA_DIR/icons/hicolor/scalable/apps"
sed "s|^Exec=nebula |Exec=\"$NEBULA_EXEC\" |" "$INSTALL_DIR/assets/applications/nebula-settings.desktop" \
  > "$DATA_DIR/applications/nebula-settings.desktop"
cp "$INSTALL_DIR/assets/applications/nebula-settings.svg" "$DATA_DIR/icons/hicolor/scalable/apps/"
command -v update-desktop-database &>/dev/null && update-desktop-database -q "$DATA_DIR/applications" 2>/dev/null
ok "Nebula Settings added to the app list"
MIGRATED="$("$INSTALL_DIR/bin/nebula" migrate --quiet 2>/dev/null)"
[[ -n "$MIGRATED" ]] && ok "Settings moved to $XDG_CONFIG_HOME/nebula, history to $XDG_STATE_HOME/nebula"

# ── wallpaper directory ───────────────────────────────────────────────────────
step "Wallpaper directory"
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
[[ -d "$WALLPAPER_DIR" ]] || { mkdir -p "$WALLPAPER_DIR"; ok "Created $WALLPAPER_DIR"; }
if [[ ! -f "$WALLPAPER_DIR/nebula-default.jpg" ]]; then
  cp "$INSTALL_DIR/assets/wallpapers/nebula-default.jpg" "$WALLPAPER_DIR/" && ok "Added default wallpaper"
fi
WALL_REPO="https://github.com/mora1ss/shell-wallpapers.git"
WALL_TMP="$(mktemp -d)"
if git clone --depth 1 --filter=blob:none --sparse "$WALL_REPO" "$WALL_TMP" >/dev/null 2>&1; then
  git -C "$WALL_TMP" sparse-checkout set images >/dev/null 2>&1
  if [[ -d "$WALL_TMP/images" ]]; then
    cp -rn "$WALL_TMP/images/." "$WALLPAPER_DIR/" 2>/dev/null && ok "Wallpapers downloaded from shell-wallpapers" || ok "Wallpapers already present"
  else
    warn "Could not find images/ in shell-wallpapers repo"
  fi
elif git clone --depth 1 "$WALL_REPO" "$WALL_TMP" >/dev/null 2>&1; then
  if [[ -d "$WALL_TMP/images" ]]; then
    cp -rn "$WALL_TMP/images/." "$WALLPAPER_DIR/" 2>/dev/null && ok "Wallpapers downloaded from shell-wallpapers" || ok "Wallpapers already present"
  else
    warn "Could not find images/ in shell-wallpapers repo"
  fi
else
  warn "Could not clone shell-wallpapers (wallpapers not downloaded)"
fi
rm -rf "$WALL_TMP"
ok "Wallpapers → $WALLPAPER_DIR"

# ── services ──────────────────────────────────────────────────────────────────
step "Systemd services"
for svc in pipewire wireplumber; do
  systemctl --user enable --now "$svc" 2>/dev/null && ok "$svc (user)" || warn "Could not enable $svc"
done
for svc in NetworkManager bluetooth upower; do
  sudo systemctl enable --now "$svc" 2>/dev/null && ok "$svc (system)" || warn "Could not enable $svc"
done

# ── user groups ───────────────────────────────────────────────────────────────
step "User groups"
v sudo usermod -aG video,input "$(whoami)"

# ── NEBULA_VENV env var + QML_IMPORT_PATH ─────────────────────────────────────
step "Shell environment"

ENV_BLOCK="
# Nebula shell
export NEBULA_VENV=\"$VENV_DIR\"
export QML_IMPORT_PATH=\"\$HOME/.local/lib/qt6/qml:\${QML_IMPORT_PATH:-}\"
"

patch_profile() {
  local file="$1"
  [[ -f "$file" ]] || return
  if grep -q "NEBULA_VENV" "$file"; then
    ok "Already patched: $file"
  else
    echo "$ENV_BLOCK" >> "$file"
    ok "Patched: $file"
  fi
}

patch_profile "$HOME/.bashrc"
patch_profile "$HOME/.zshrc"
patch_profile "$HOME/.profile"

FISH_CONF="$XDG_CONFIG_HOME/fish/config.fish"
if [[ -f "$FISH_CONF" ]] && ! grep -q "NEBULA_VENV" "$FISH_CONF"; then
  {
    echo ""
    echo "# Nebula shell"
    echo "set -gx NEBULA_VENV \"$VENV_DIR\""
    echo "set -gx QML_IMPORT_PATH \"\$HOME/.local/lib/qt6/qml\" \$QML_IMPORT_PATH"
  } >> "$FISH_CONF"
  ok "Patched: $FISH_CONF"
fi

# Qt's icon theme must be pinned in qt6ct.conf (Quickshell resolves app icons
# through QIcon) and the platform theme must be set for every session, not only
# Hyprland's environment.lua hooks.
ICON_THEME="Papirus-Dark"
[[ -d "/usr/share/icons/$ICON_THEME" ]] || ICON_THEME="Papirus"
[[ -d "/usr/share/icons/$ICON_THEME" ]] || ICON_THEME="Adwaita"
QT_CONF_DIR="$XDG_CONFIG_HOME/qt6ct"
QT_CONF="$QT_CONF_DIR/qt6ct.conf"
mkdir -p "$QT_CONF_DIR"
if [[ ! -f "$QT_CONF" ]]; then
  printf '[Appearance]\nicon_theme=%s\n' "$ICON_THEME" > "$QT_CONF"
  ok "Qt icon theme → $ICON_THEME"
elif grep -q '^icon_theme=.\+' "$QT_CONF"; then
  ok "Qt icon theme already set in qt6ct.conf"
elif grep -q '^icon_theme=' "$QT_CONF"; then
  sed -i "s|^icon_theme=.*|icon_theme=$ICON_THEME|" "$QT_CONF"
  ok "Qt icon theme → $ICON_THEME"
elif grep -q '^\[Appearance\]' "$QT_CONF"; then
  sed -i "/^\[Appearance\]/a icon_theme=$ICON_THEME" "$QT_CONF"
  ok "Qt icon theme → $ICON_THEME"
else
  printf '\n[Appearance]\nicon_theme=%s\n' "$ICON_THEME" >> "$QT_CONF"
  ok "Qt icon theme → $ICON_THEME"
fi

ENV_DIR="$XDG_CONFIG_HOME/environment.d"
mkdir -p "$ENV_DIR"
if grep -qs '^QT_QPA_PLATFORMTHEME=' "$ENV_DIR"/*.conf; then
  ok "QT_QPA_PLATFORMTHEME already set in environment.d"
elif [[ -f /usr/lib/qt6/plugins/platformthemes/libqt6ct.so ]] || command -v qt6ct >/dev/null 2>&1; then
  printf 'QT_QPA_PLATFORMTHEME=qt6ct\n' > "$ENV_DIR/nebula-qt.conf"
  ok "QT_QPA_PLATFORMTHEME=qt6ct → $ENV_DIR/nebula-qt.conf"
else
  warn "qt6ct not installed — Qt apps and the shell may fall back to hicolor icons"
fi

# ── colour templates ──────────────────────────────────────────────────────────
# Nebula renders app colours itself (`nebula apps`) from these templates;
# matugen is only used for the album-art palette.
step "Colour templates"
MATUGEN_DIR="$XDG_CONFIG_HOME/matugen"
TPL_SRC="$INSTALL_DIR/config/matugen"
mkdir -p "$MATUGEN_DIR/templates"
rsync -a --update "$TPL_SRC/templates/" "$MATUGEN_DIR/templates/"
if [[ -f "$MATUGEN_DIR/music_config.toml" ]]; then
  ok "music_config.toml already present"
else
  cp "$TPL_SRC/music_config.toml" "$MATUGEN_DIR/music_config.toml"
  ok "Created $MATUGEN_DIR/music_config.toml"
fi
ok "Templates in $MATUGEN_DIR/templates"

fi

# ── Hyprland config ───────────────────────────────────────────────────────────
if want hypr; then
group hypr
step "Hyprland config"
HYPR_OWN=false
[[ -f "$HYPR_DIR/hyprland.lua" ]] && HYPR_OWN=true
$WIZARD_RUN && [[ $W_HYPR == starter ]] && HYPR_OWN=false
if $HYPR_OWN; then
  info "Keeping your Hyprland config. Nebula only adds its own files in $HYPR_DIR/nebula/."
else
  hb=y
  if $ask && [[ -d "$HYPR_DIR" ]]; then
    echo -e "  Back up ${CYAN}$HYPR_DIR${RESET} before Nebula's starter config is copied in? [Y/n]"
    read -rp "   ❯ " hb
  fi
  if [[ -d "$HYPR_DIR" && "${hb,,}" != "n" ]]; then
    HYPR_BAK="$HYPR_DIR.bak.$(date +%s)"
    cp -a "$HYPR_DIR" "$HYPR_BAK"
    ok "Backed up to $HYPR_BAK"
  fi
  mkdir -p "$HYPR_DIR/lua"
  cp "$INSTALL_DIR/config/hypr/hyprland.lua" "$HYPR_DIR/"
  for f in "$INSTALL_DIR/config/hypr/lua/"*.lua; do
    [[ "$(basename "$f")" == "colors.lua" && -f "$HYPR_DIR/lua/colors.lua" ]] && continue
    cp "$f" "$HYPR_DIR/lua/"
  done
fi

mkdir -p "$HYPR_DIR/nebula"
NEBULA_KEYS=true
if $HYPR_OWN && ! "$INSTALL_DIR/bin/nebula" hypr status "$HYPR_DIR/nebula/keybinds.lua" 2>/dev/null | grep -q '"required": true'; then
  NEBULA_KEYS=false
fi
$WIZARD_RUN && $HYPR_OWN && [[ $W_KEYS == 1 ]] && NEBULA_KEYS=true
for f in "$INSTALL_DIR/config/hypr/nebula/"*.lua; do
  [[ "$(basename "$f")" == "keybinds.lua" ]] && ! $NEBULA_KEYS && continue
  cp "$f" "$HYPR_DIR/nebula/"
done
[[ "$NEBULA_CMD" != "nebula" ]] && sed -i "s|\"nebula start\"|\"$NEBULA_CMD start\"|" "$HYPR_DIR/nebula/autostart.lua"
HYPR_FILES=(environment autostart rules)
$NEBULA_KEYS && HYPR_FILES+=(keybinds)
for name in "${HYPR_FILES[@]}"; do
  "$INSTALL_DIR/bin/nebula" hypr require "$HYPR_DIR/nebula/$name.lua" >/dev/null || warn "Could not add $name.lua to hyprland.lua"
done
$NEBULA_KEYS || info "Nebula's shortcuts were not added, so they can't clash with yours. Add them yourself from $HYPR_DIR/nebula/keybinds.lua if you want them."
if $HYPR_OWN; then
  ok "nebula/ → $HYPR_DIR (your hyprland.lua now requires it)"
else
  ok "Starter hyprland.lua, lua/ and nebula/ → $HYPR_DIR"
fi

fi

if want keys; then
  group keys
  step "Nebula shortcuts"
  mkdir -p "$HYPR_DIR/nebula"
  [[ -f "$HYPR_DIR/nebula/keybinds.lua" ]] || cp "$INSTALL_DIR/config/hypr/nebula/keybinds.lua" "$HYPR_DIR/nebula/"
  v "$INSTALL_DIR/bin/nebula" hypr require "$HYPR_DIR/nebula/keybinds.lua"
  ok "Shortcuts added to hyprland.lua"
fi

# ── terminal: kitty, starship, fastfetch greeter ─────────────────────────────
if want terminal; then
group terminal
step "Terminal: kitty, Starship, greeter"
KITTY_DIR="$XDG_CONFIG_HOME/kitty"
FETCH_DIR="$XDG_CONFIG_HOME/fastfetch"
kb=y
if $ask; then
  echo -e "  Back up ${CYAN}$KITTY_DIR${RESET}, ${CYAN}$FETCH_DIR${RESET} and ${CYAN}starship.toml${RESET} before Nebula's versions are copied in? [Y/n]"
  read -rp "   ❯ " kb
fi
if [[ "${kb,,}" != "n" ]]; then
  BAK_DIRS=()
  $T_KITTY && BAK_DIRS+=("$KITTY_DIR")
  $T_GREET && BAK_DIRS+=("$FETCH_DIR")
  for d in "${BAK_DIRS[@]}"; do
    [[ -d "$d" ]] || continue
    cp -a "$d" "$d.bak.$(date +%s)"
    ok "Backed up $d"
  done
  if $T_STAR && [[ -f "$XDG_CONFIG_HOME/starship.toml" ]]; then
    cp "$XDG_CONFIG_HOME/starship.toml" "$XDG_CONFIG_HOME/starship.toml.bak.$(date +%s)"
    ok "Backed up $XDG_CONFIG_HOME/starship.toml"
  fi
fi

if $T_KITTY; then
  mkdir -p "$KITTY_DIR"
  cp "$INSTALL_DIR/config/kitty/kitty.conf" "$KITTY_DIR/"
  [[ -f "$KITTY_DIR/colors.conf" ]] || cp "$INSTALL_DIR/config/kitty/colors.conf" "$KITTY_DIR/"
  ok "kitty.conf → $KITTY_DIR"
fi
if $T_GREET; then
  mkdir -p "$FETCH_DIR/imgs"
  cp "$INSTALL_DIR/config/fastfetch/config.jsonc" "$FETCH_DIR/config.jsonc"
  cp -a "$INSTALL_DIR/config/fastfetch/imgs/." "$FETCH_DIR/imgs/"
  ok "fastfetch config → $FETCH_DIR"
fi
if $T_STAR; then
  cp "$INSTALL_DIR/config/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
  ok "starship.toml → $XDG_CONFIG_HOME"
fi

FISH_CONF="$XDG_CONFIG_HOME/fish/config.fish"
if $T_GREET; then
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
  [[ -f "$rc" ]] || continue
  extra=(); [[ "$rc" == *zshrc ]] && extra=("$XDG_CONFIG_HOME/zshrc")
  if grep -rqs "fastfetch" "$rc" "${extra[@]}"; then
    ok "Greeter already in $rc"
  else
    printf '\n# Nebula greeter\n[[ $- == *i* ]] && command -v fastfetch >/dev/null && fastfetch\n' >> "$rc"
    ok "Greeter added to $rc"
  fi
done
if [[ -f "$FISH_CONF" ]]; then
  if grep -Eq '^[[:space:]]*function[[:space:]]+fish_greeting([[:space:]]|$)' "$FISH_CONF"; then
    ok "fish_greeting already defined in $FISH_CONF"
  else
    printf '\n# Nebula: disable fastfetch greeting on terminal startup (run `fastfetch` manually)\nfunction fish_greeting\nend\n' >> "$FISH_CONF"
    ok "Disabled fastfetch greeting in $FISH_CONF"
  fi
fi

fi

if $T_STAR; then
for sh in bash zsh; do
  rc="$HOME/.${sh}rc"
  [[ -f "$rc" ]] || continue
  extra=(); [[ "$sh" == zsh ]] && extra=("$XDG_CONFIG_HOME/zshrc")
  if grep -rqs "starship init" "$rc" "${extra[@]}"; then
    ok "Starship already started in $rc"
  else
    printf '\n# Starship prompt\ncommand -v starship >/dev/null && eval "$(starship init %s)"\n' "$sh" >> "$rc"
    ok "Starship added to $rc"
  fi
done
if [[ -f "$FISH_CONF" ]] && ! grep -q "starship init" "$FISH_CONF"; then
  printf '\n# Starship prompt\nstatus is-interactive; and command -q starship; and starship init fish | source\n' >> "$FISH_CONF"
  ok "Starship added to $FISH_CONF"
fi

fi
fi

# ── login screen: greetd with Nebula's greeter ───────────────────────────────
T_LOGIN=false
if $WIZARD_RUN; then
  want login && T_LOGIN=true
elif [[ $MODE == full ]] && $ask; then
  CUR_DM=""
  [[ -e /etc/systemd/system/display-manager.service ]] && CUR_DM="$(basename "$(readlink -f /etc/systemd/system/display-manager.service)" .service)"
  echo -e "\n  Use Nebula's login screen (greetd)?${CUR_DM:+ It replaces ${CYAN}$CUR_DM${RESET} from the next boot.} [y/N]"
  read -rp "   ❯ " lg
  [[ "${lg,,}" == "y" ]] && T_LOGIN=true
fi
if $T_LOGIN; then
  group login
  step "Login screen"
  v sudo pacman -S --needed --noconfirm greetd sway
  v "$INSTALL_DIR/bin/nebula" greeter enable
  ok "Nebula's login screen is set up for the next boot"
fi

# ── done ──────────────────────────────────────────────────────────────────────
if $WIZARD_RUN; then
  echo "@@done"
  exit 0
fi
if $UPDATE; then
  echo ""
  echo -e "${GREEN}${BOLD}  ✓  Nebula updated${RESET}  ${DIM}to $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M' 2>/dev/null)${RESET}"
  if [[ ${#WARNINGS[@]} -gt 0 ]]; then
    for w in "${WARNINGS[@]}"; do echo -e "   ${YELLOW}▲${RESET} ${DIM}${w}${RESET}"; done
  fi
  echo ""
  exit 0
fi
ELAPSED=$((SECONDS - START_TS))

echo ""
echo -e "${GREEN}${BOLD}  ✓  Nebula installed${RESET}  ${DIM}in $((ELAPSED / 60))m $((ELAPSED % 60))s${RESET}"
echo -e "${DIM}  ${RULE}${RESET}"
echo ""
echo -e "  ${BOLD}launch${RESET}      ${CYAN}nebula start${RESET}"
echo -e "  ${BOLD}wallpapers${RESET}  ${CYAN}~/Pictures/Wallpapers/${RESET}"
echo -e "  ${BOLD}remove${RESET}      ${CYAN}nebula uninstall${RESET}"
echo ""
echo -e "  ${DIM}Reload your shell (or log out and back in) to pick up NEBULA_VENV${RESET}"
echo -e "  ${DIM}and QML_IMPORT_PATH.${RESET}"
echo ""
echo -e "${DIM}  ${RULE}${RESET}"
if $HYPR_OWN; then
  echo -e "  ${BOLD}Hyprland${RESET}    ${CYAN}$HYPR_DIR/nebula/${RESET}  ${DIM}(your hyprland.lua is unchanged apart from the require lines)${RESET}"
else
  echo -e "  ${BOLD}Hyprland${RESET}    ${CYAN}$HYPR_DIR/${RESET}  ${DIM}(starter hyprland.lua, lua/, nebula/)${RESET}"
fi
echo -e "  ${DIM}Hyprland pages in Settings are off until you turn them on in Settings › Features.${RESET}"
echo -e "  ${DIM}Log out and back in to start Nebula with Hyprland.${RESET}"
echo ""
echo -e "  ${YELLOW}Nebula needs Hyprland 0.56+ with a Lua config.${RESET} ${DIM}hyprland.conf is not supported.${RESET}"
echo ""

if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  echo -e "${DIM}  ${RULE}${RESET}"
  echo -e "  ${YELLOW}${BOLD}${#WARNINGS[@]} warning(s) during install${RESET}"
  echo ""
  for w in "${WARNINGS[@]}"; do
    echo -e "   ${YELLOW}▲${RESET} ${DIM}${w}${RESET}"
  done
  echo ""
fi
