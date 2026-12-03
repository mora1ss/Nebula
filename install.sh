#!/usr/bin/env bash
# Nebula Shell — standalone installer
# Usage: bash -c "$(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install.sh)"
#        bash install.sh [--force] [--skip-sysupdate]
#
# Installs the Nebula shell and its Hyprland config (hyprland.lua, lua/, nebula/)
# into ~/.config/hypr, offering a backup of that folder first.

# ── colours ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; MAGENTA='\033[0;35m'
BOLD='\033[1m'; DIM='\033[2m'; RESET='\033[0m'

RULE='──────────────────────────────────────────────────────────────'

STEP_N=0
TOTAL_STEPS=22
WARNINGS=()
START_TS=$SECONDS

# ── visual mode (TUI progress, lyne-dots style) ───────────────────────────────
VISUAL=false
VISUAL_ACTIVE=false
LOG_FILE=""
UI_TTY="/dev/tty"
UI_STEP_LABEL=""
UI_STEP_STATUS="pending"
UI_SPIN='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
UI_SPIN_I=0
UI_LAST_MSG=""
declare -a UI_STEPS=()
declare -a UI_STATUS=()   # pending|run|ok|warn|fail|skip

_ui_log() { [[ -n "$LOG_FILE" ]] && printf '%s\n' "$*" >>"$LOG_FILE"; }

ui_setup() {
  local logdir="${XDG_CACHE_HOME:-$HOME/.cache}/nebula"
  mkdir -p "$logdir"
  LOG_FILE="$logdir/install-$(date +%Y%m%d-%H%M%S).log"
  : >"$LOG_FILE"
  VISUAL=true
}

SUDO_KEEPALIVE_PID=""

ui_cleanup() {
  if [[ -n "$SUDO_KEEPALIVE_PID" ]]; then
    kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true
    SUDO_KEEPALIVE_PID=""
  fi
  if $VISUAL_ACTIVE; then
    printf '\033[0m\033[?25h\033[?1049l' >"$UI_TTY" 2>/dev/null || true
    VISUAL_ACTIVE=false
    [[ -n "${UI_STTY:-}" ]] && stty "$UI_STTY" <"$UI_TTY" 2>/dev/null || true
    exec 1>&3 2>&4 2>/dev/null || true
  fi
}

ui_enter() {
  $VISUAL || return 0
  $VISUAL_ACTIVE && return 0
  if ! { [[ -w "$UI_TTY" && -r "$UI_TTY" ]] && (: >"$UI_TTY") && (: <"$UI_TTY"); } 2>/dev/null; then
    VISUAL=false
    return 0
  fi
  UI_STTY="$(stty -g <"$UI_TTY" 2>/dev/null || true)" 2>/dev/null || UI_STTY=""
  # warm up sudo before taking over the screen; keepalive while running
  if has sudo; then
    (sudo -v <"$UI_TTY" >"$UI_TTY" 2>"$UI_TTY") 2>/dev/null || true
    ( while true; do sleep 50; sudo -n -v >/dev/null 2>&1; done ) &
    SUDO_KEEPALIVE_PID=$!
  fi
  exec 3>&1 4>&2
  exec >>"$LOG_FILE" 2>&1
  if ! printf '\033[?1049h\033[?25l\033[H\033[2J' >"$UI_TTY" 2>/dev/null; then
    exec 1>&3 2>&4 2>/dev/null || true
    VISUAL=false
    VISUAL_ACTIVE=false
    return 0
  fi
  VISUAL_ACTIVE=true
  trap 'ui_cleanup' EXIT
  trap 'ui_cleanup; exit 130' INT TERM
}

_ui_fit() {
  local text="$1" width="$2"
  if (( ${#text} > width )); then
    printf '%s' "${text:0:$((width - 3))}..."
  else
    printf '%s' "$text"
  fi
}

ui_draw() {
  $VISUAL_ACTIVE || return 0
  local cols rows width bar_w filled empty pct i idx mark label color spin
  cols="$(tput cols <"$UI_TTY" 2>/dev/null || echo 80)"
  rows="$(tput lines <"$UI_TTY" 2>/dev/null || echo 24)"
  (( cols < 40 )) && cols=40
  width=$((cols - 4))
  (( width > 96 )) && width=96
  pct=0
  (( TOTAL_STEPS > 0 )) && pct=$(( STEP_N * 100 / TOTAL_STEPS ))
  (( pct > 100 )) && pct=100
  bar_w=$((width - 8))
  (( bar_w < 10 )) && bar_w=10
  filled=$((pct * bar_w / 100))
  empty=$((bar_w - filled))

  spin="${UI_SPIN:UI_SPIN_I%${#UI_SPIN}:1}"
  UI_SPIN_I=$((UI_SPIN_I + 1))

  local out=$'\033[H\033[2J'
  out+=$'\033[1;36m'"  ███╗   ██╗███████╗██████╗ ██╗   ██╗██╗      █████╗"$'\033[0m\n'
  out+=$'\033[1;36m'"  ████╗  ██║██╔════╝██╔══██╗██║   ██║██║     ██╔══██╗"$'\033[0m\n'
  out+=$'\033[1;36m'"  ██╔██╗ ██║█████╗  ██████╔╝██║   ██║██║     ███████║"$'\033[0m\n'
  out+=$'\033[1;36m'"  ██║╚██╗██║██╔══╝  ██╔══██╗██║   ██║██║     ██╔══██║"$'\033[0m\n'
  out+=$'\033[1;36m'"  ██║ ╚████║███████╗██████╔╝╚██████╔╝███████╗██║  ██║"$'\033[0m\n'
  out+=$'\033[1;36m'"  ╚═╝  ╚═══╝╚══════╝╚═════╝  ╚═════╝ ╚══════╝╚═╝  ╚═╝"$'\033[0m\n\n'
  out+=$'\033[2m'"  nebulla installer is running"$'\033[0m\n'
  out+=$'\033[2m'"  log: $LOG_FILE"$'\033[0m\n\n'

  out+="  "
  for ((i=0; i<filled; i++)); do out+=$'\033[35m█\033[0m'; done
  for ((i=0; i<empty; i++)); do out+=$'\033[2m░\033[0m'; done
  out+=" $(printf '%3d%%' "$pct")"$'\n\n'

  local max_show=$((rows - 16))
  (( max_show < 5 )) && max_show=5
  local start=0
  local total=${#UI_STEPS[@]}
  if (( total > max_show )); then start=$((total - max_show)); fi
  if (( start > 0 )); then out+=$'\033[2m'"  ... $start passos anteriores"$'\033[0m\n'; fi
  for ((idx=start; idx<total; idx++)); do
    label="$(_ui_fit "${UI_STEPS[$idx]}" $((width - 8)))"
    case "${UI_STATUS[$idx]:-pending}" in
      run)  mark=$'\033[36m'"$spin"$'\033[0m'; color=$'\033[1m' ;;
      ok)   mark=$'\033[32m✓\033[0m'; color=$'\033[0m' ;;
      warn) mark=$'\033[33m▲\033[0m'; color=$'\033[33m' ;;
      fail) mark=$'\033[31m✗\033[0m'; color=$'\033[31m' ;;
      skip) mark=$'\033[2m-\033[0m'; color=$'\033[2m' ;;
      *)    mark=$'\033[2m·\033[0m'; color=$'\033[2m' ;;
    esac
    out+="  $mark ${color}${label}"$'\033[0m\n'
  done

  if [[ -n "$UI_LAST_MSG" ]]; then
    out+=$'\n\033[2m'"  $(_ui_fit "$UI_LAST_MSG" "$width")"$'\033[0m\n'
  fi

  local tail_lines=5 tail_out line clean
  (( rows < 28 )) && tail_lines=3
  if [[ -n "$LOG_FILE" && -f "$LOG_FILE" ]]; then
    tail_out="$(tail -n "$tail_lines" "$LOG_FILE" 2>/dev/null | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/\x1b][^\x07]*\x07//g; s/\r//g')"
    if [[ -n "$tail_out" ]]; then
      out+=$'\n\033[2m'"  ── log ──"$'\033[0m\n'
      while IFS= read -r line; do
        clean="$(_ui_fit "$line" "$((width - 4))")"
        out+=$'\033[2m'"  │ $clean"$'\033[0m\n'
      done <<< "$tail_out"
    fi
  fi
  printf '%s' "$out" >"$UI_TTY"
}

ui_tick() {
  $VISUAL_ACTIVE || return 0
  ui_draw
}

ui_set_msg() {
  UI_LAST_MSG="$*"
  _ui_log "[msg] $*"
  ui_tick
}

ok()     {
  _ui_log "[ok] $*"
  if $VISUAL_ACTIVE; then
    UI_LAST_MSG="✓ $*"
    [[ ${#UI_STATUS[@]} -gt 0 ]] && UI_STATUS[$((${#UI_STATUS[@]} - 1))]="ok"
    ui_draw
  else
    echo -e "   ${GREEN}✓${RESET} $*"
  fi
}
warn()   {
  WARNINGS+=("$*")
  _ui_log "[warn] $*"
  if $VISUAL_ACTIVE; then
    UI_LAST_MSG="▲ $*"
    [[ ${#UI_STATUS[@]} -gt 0 && "${UI_STATUS[$((${#UI_STATUS[@]} - 1))]}" == "run" ]] && UI_STATUS[$((${#UI_STATUS[@]} - 1))]="warn"
    ui_draw
  else
    echo -e "   ${YELLOW}▲${RESET} $*"
  fi
}
info()   {
  _ui_log "[info] $*"
  if $VISUAL_ACTIVE; then
    UI_LAST_MSG="· $*"
    ui_draw
  else
    echo -e "   ${DIM}· $*${RESET}"
  fi
}
step()   {
  if $VISUAL && ! $VISUAL_ACTIVE; then ui_enter; fi
  if [[ ${#UI_STATUS[@]} -gt 0 && "${UI_STATUS[$((${#UI_STATUS[@]} - 1))]}" == "run" ]]; then
    UI_STATUS[$((${#UI_STATUS[@]} - 1))]="ok"
  fi
  STEP_N=$((STEP_N + 1))
  UI_STEP_LABEL="$*"
  UI_STEPS+=("$(printf '%02d/%02d  %s' "$STEP_N" "$TOTAL_STEPS" "$*")")
  UI_STATUS+=("run")
  _ui_log ""
  _ui_log "==> [$STEP_N/$TOTAL_STEPS] $*"
  if $VISUAL_ACTIVE; then
    UI_LAST_MSG=""
    ui_draw
  else
    printf "\n${BOLD}${MAGENTA}%02d${RESET}${DIM}/%02d${RESET}  ${BOLD}%s${RESET}\n" \
      "$STEP_N" "$TOTAL_STEPS" "$*"
    echo -e "${DIM}${RULE}${RESET}"
  fi
}
banner() { $VISUAL_ACTIVE || echo -e "${BOLD}${CYAN}$*${RESET}"; }
die()    {
  _ui_log "[fatal] $*"
  if $VISUAL_ACTIVE; then
    ui_cleanup
  fi
  echo -e "\n  ${RED}${BOLD}✗ FATAL${RESET}  ${RED}$*${RESET}\n" >&2
  [[ -n "$LOG_FILE" ]] && echo -e "  ${DIM}log: $LOG_FILE${RESET}" >&2
  exit 1
}
has()    { command -v "$1" &>/dev/null; }

# ── XDG dirs ───────────────────────────────────────────────────────────────────
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# ── constants ─────────────────────────────────────────────────────────────────
REPO_URL="https://github.com/mora1ss/Nebula.git"
LEGACY_DIR="$XDG_CONFIG_HOME/quickshell"
INSTALL_DIR="$LEGACY_DIR/nebula"
VENV_DIR="$XDG_STATE_HOME/quickshell/.venv"
PLUGIN_DIR="$INSTALL_DIR/plugins/WfRecorder"
NEBULA_PLUGIN_DIR="$INSTALL_DIR/plugins/Nebula"
LAUNCHER_DIR="$INSTALL_DIR/cli/launcher"

# ── option defaults ───────────────────────────────────────────────────────────
ask=true
SKIP_SYSUPDATE=false

# ── parse flags ───────────────────────────────────────────────────────────────
for arg in "$@"; do
  case $arg in
    -f|--force)           ask=false ;;
    -s|--skip-sysupdate)  SKIP_SYSUPDATE=true ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS]"
      echo "  -f, --force            Skip all confirmations"
      echo "  -s, --skip-sysupdate   Skip pacman -Syu"
      echo "  -h, --help             Show this help"
      exit 0 ;;
  esac
done

$SKIP_SYSUPDATE && TOTAL_STEPS=$((TOTAL_STEPS - 1))

# --force/-f: enable clean TUI progress view (output goes to log)
if ! $ask; then ui_setup; fi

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
        "!")     ask=false; $VISUAL || ui_setup; ui_enter; break ;;
        *)       echo -e "   ${DIM}enter y / s / e / !${RESET}" ;;
      esac
    done
  else
    _ui_log "[run] $*"
    if ! $VISUAL_ACTIVE; then echo -e "   ${DIM}❯ $*${RESET}"; fi
  fi
  if $execute; then
    if $VISUAL_ACTIVE; then ui_set_msg "❯ $*"; fi
    x "$@"
  else
    warn "Skipped: $*"
  fi
}

# ── error-handling executor (mirrors dots-hyprland's x()) ─────────────────────
_x_exec() {
  local status=0
  if $VISUAL_ACTIVE; then
    "$@" </dev/null &
    local pid=$!
    while kill -0 "$pid" 2>/dev/null; do
      ui_draw
      sleep 0.15
    done
    wait "$pid" || status=$?
  else
    "$@" || status=$?
  fi
  return $status
}

x() {
  local status=0
  _x_exec "$@" || status=$?
  while [[ $status -ne 0 ]]; do
    _ui_log "[fail] $* (exit $status)"
    if $VISUAL_ACTIVE; then
      [[ ${#UI_STATUS[@]} -gt 0 ]] && UI_STATUS[$((${#UI_STATUS[@]} - 1))]="fail"
      UI_LAST_MSG="✗ failed: $*"
      ui_draw
      printf '\n\033[0m\033[31m  ✗ failed\033[0m  \033[33m%s\033[0m\n' "$*" >"$UI_TTY"
      printf '\033[2m  [r] retry    [i] ignore    [e] exit\033[0m\n' >"$UI_TTY"
      printf '  ❯ ' >"$UI_TTY"
      local p=""
      IFS= read -r p <"$UI_TTY" || p="e"
      case $p in
        r|R|"")
          [[ ${#UI_STATUS[@]} -gt 0 ]] && UI_STATUS[$((${#UI_STATUS[@]} - 1))]="run"
          UI_LAST_MSG="retrying: $*"
          ui_draw
          _x_exec "$@" && status=0 || status=$?
          ;;
        i|I) warn "Ignoring failure: $*"; return 0 ;;
        e|E) die "Aborted." ;;
        *) status=$status ;;
      esac
    else
      echo -e "   ${RED}✗ failed${RESET}  ${YELLOW}$*${RESET}"
      echo -e "   ${DIM}[r] retry    [i] ignore    [e] exit${RESET}"
      read -rp "   ❯ " p
      case $p in
        r|R|"") "$@" && status=0 || status=$? ;;
        i|I)    warn "Ignoring failure: $*"; return 0 ;;
        e|E)    die "Aborted." ;;
      esac
    fi
  done
}

legacy_install() {
  [[ ! -e "$INSTALL_DIR" && -d "$LEGACY_DIR/.git" && -f "$LEGACY_DIR/cli/nebula/__main__.py" ]]
}

# ── guard: no sudo / root ─────────────────────────────────────────────────────
[[ "$(whoami)" == "root" ]] && die "Run as your normal user, NOT as root or with sudo."

# ── banner ────────────────────────────────────────────────────────────────────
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
  echo -e "  ${DIM}  For the latest installer run:${RESET} ${CYAN}bash <(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install.sh)${RESET}"
fi
echo ""
echo -e "  ${DIM}If you already have ~/.config/hypr/hyprland.lua it is kept; Nebula only adds ~/.config/hypr/nebula/${RESET}"
echo -e "  ${DIM}and one require line per file. Without one, Nebula's starter config is copied in.${RESET}"
echo ""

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
step "Backup (optional)"
bk=n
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

# ── AUR helper (after backup, before TUI/! flow) ──────────────────────────────
AUR_HELPER=""
for h in yay paru; do has "$h" && { AUR_HELPER="$h"; break; }; done

if [[ -z "$AUR_HELPER" ]]; then
  if $ask; then
    echo -e "  ${YELLOW}▲${RESET} Nenhum AUR helper detectado. Deseja instalar yay-bin? (necessário para continuar) [Y/n]"
    read -rp "   ❯ " aur_choice
    case "${aur_choice,,}" in
      n|no) die "Instalação cancelada." ;;
    esac
  fi
  info "Installing yay-bin..."
  has git || sudo pacman -S --needed --noconfirm git
  sudo pacman -S --needed --noconfirm base-devel
  tmpdir=$(mktemp -d)
  git clone https://aur.archlinux.org/yay-bin.git "$tmpdir/yay-bin"
  (cd "$tmpdir/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmpdir"
  AUR_HELPER="yay"
fi
ok "AUR helper: $AUR_HELPER"

# ── base tools ────────────────────────────────────────────────────────────────
step "Base tools"
has git || v sudo pacman -S --needed --noconfirm git
has rsync || v sudo pacman -S --needed --noconfirm rsync
ok "git, rsync"

if ! has hyprland; then
  info "Hyprland not detected now (common on TTY installs). After rebooting into Hyprland, the shell starts automatically; if it does not, run 'nebula start'."
fi

# ── system update ─────────────────────────────────────────────────────────────
if ! $SKIP_SYSUPDATE; then
  step "System update"
  if $ask; then
    v sudo pacman -Syu
  else
    v sudo pacman -Syu --noconfirm
  fi
fi

# ── clone / update repo ───────────────────────────────────────────────────────
step "Nebula source"
if legacy_install; then
  info "Nebula now lives in $INSTALL_DIR so other Quickshell configs can sit beside it."
  "$LEGACY_DIR/bin/nebula" stop >/dev/null 2>&1 && info "Stopped the running shell so its folder can move"
  MOVE_TMP="$XDG_CONFIG_HOME/.quickshell-nebula-move.$$"
  mv "$LEGACY_DIR" "$MOVE_TMP" && mkdir -p "$LEGACY_DIR" && mv "$MOVE_TMP" "$INSTALL_DIR" \
    || die "Could not move $LEGACY_DIR to $INSTALL_DIR"
  ok "Moved $LEGACY_DIR → $INSTALL_DIR"
  # greetd greeter removed; SDDM theme is configured separately.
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

# ── pacman packages ───────────────────────────────────────────────────────────
step "Pacman packages"
PACMAN_PKGS=(
  hyprland hypridle hyprpicker
  pipewire pipewire-pulse wireplumber libpipewire libpulse
  networkmanager bluez bluez-utils upower
  python grim slurp wf-recorder swappy wl-clipboard wtype ffmpeg ffmpegthumbnailer
  cava brightnessctl playerctl curl unzip jq xdg-utils xdg-user-dirs libnotify qrencode sound-theme-freedesktop
  imagemagick kdeconnect sshfs mpv swayimg zed tesseract tesseract-data-eng gperftools
  qt6-base qt6-declarative qt6-wayland qt6-svg qt6-multimedia qt6-shadertools
  libqalculate
  noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-fira-sans ttf-fira-code ttf-jetbrains-mono ttf-firacode-nerd
  kitty fastfetch librsvg starship
  gcc cmake extra-cmake-modules
  sddm
  hicolor-icon-theme papirus-icon-theme qt6ct
)
pacman -Qq quickshell-git &>/dev/null || PACMAN_PKGS+=(quickshell)
PACMAN_PKGS_OPT=(ddcutil yt-dlp easyeffects adw-gtk-theme)
v sudo pacman -S --needed --noconfirm "${PACMAN_PKGS[@]}"
sudo pacman -S --needed --noconfirm "${PACMAN_PKGS_OPT[@]}" \
  || warn "Optional packages failed (${PACMAN_PKGS_OPT[*]})"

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
AUR_PKGS_OPT=(gowall)

if $ask; then
  for pkg in "${AUR_PKGS[@]}"; do v "$AUR_HELPER" -S --needed "$pkg"; done
else
  v "$AUR_HELPER" -S --needed --noconfirm "${AUR_PKGS[@]}"
fi

info "Installing optional packages (gowall for palette recolouring)..."
if $ask; then
  for pkg in "${AUR_PKGS_OPT[@]}"; do v "$AUR_HELPER" -S --needed "$pkg" || true; done
else
  "$AUR_HELPER" -S --needed --noconfirm "${AUR_PKGS_OPT[@]}" || warn "Optional AUR package failed (gowall)"
fi

# ── Ski file manager ──────────────────────────────────────────────────────────
step "Ski file manager"
SKI_REPO="ilyamiro/Ski"
SKI_PREFIX="/usr/local"
SKI_STAMP="${XDG_STATE_HOME:-$HOME/.local/state}/nebula/ski-version"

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

  local conf_dir="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal"
  local conf="$conf_dir/portals.conf"
  local key="org.freedesktop.impl.portal.FileChooser"
  mkdir -p "$conf_dir"
  if [ ! -f "$conf" ]; then
    printf '[preferred]\n%s=ski\n' "$key" > "$conf"
  elif grep -q "^$key=" "$conf"; then
    sed -i "s|^$key=.*|$key=ski|" "$conf"
  elif grep -q '^\[preferred\]' "$conf"; then
    sed -i "/^\[preferred\]/a $key=ski" "$conf"
  else
    printf '\n[preferred]\n%s=ski\n' "$key" >> "$conf"
  fi
  ok "XDG portal FileChooser set to Ski"

  local env_dir="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
  mkdir -p "$env_dir"
  printf 'GTK_USE_PORTAL=1\n' > "$env_dir/nebula-portal.conf"
  ok "GTK_USE_PORTAL=1 written to $env_dir/nebula-portal.conf"
}

configure_image_viewer_defaults() {
  local desktop="swayimg.desktop"
  local apps_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
  local src="$INSTALL_DIR/assets/applications/swayimg.desktop"
  local swayimg_cfg_src="$INSTALL_DIR/config/swayimg/init.lua"
  local swayimg_cfg_dir="${XDG_CONFIG_HOME:-$HOME/.config}/swayimg"

  # Install a local override without NoDisplay so "Open With" shows swayimg
  # even when the package ships NoDisplay=true (Ski filters NoDisplay apps).
  if [[ -f "$src" ]]; then
    mkdir -p "$apps_dir"
    install -Dm644 "$src" "$apps_dir/$desktop"
    ok "Swayimg desktop override installed ($apps_dir/$desktop)"
  else
    warn "Swayimg desktop override not found at $src"
  fi

  if [[ -f "$swayimg_cfg_src" ]]; then
    mkdir -p "$swayimg_cfg_dir"
    if [[ -f "$swayimg_cfg_dir/init.lua" ]]; then
      cp "$swayimg_cfg_dir/init.lua" "$swayimg_cfg_dir/init.lua.bak.$(date +%s)"
      ok "Backed up $swayimg_cfg_dir/init.lua"
    fi
    install -Dm644 "$swayimg_cfg_src" "$swayimg_cfg_dir/init.lua"
    ok "Swayimg config installed ($swayimg_cfg_dir/init.lua)"
  else
    warn "Swayimg config not found at $swayimg_cfg_src"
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
    && update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
}

configure_editor_defaults() {
  local desktop="dev.zed.Zed.desktop"
  local apps_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

  if ! command -v zeditor >/dev/null 2>&1 && [[ ! -f "/usr/share/applications/$desktop" ]] && [[ ! -f "$apps_dir/$desktop" ]]; then
    warn "Zed not found — skipping default editor setup"
    return 0
  fi

  if command -v xdg-mime >/dev/null 2>&1; then
    local mimes=(
      text/plain text/markdown text/x-python text/x-csrc
      application/json application/x-shellscript
    )
    xdg-mime default "$desktop" "${mimes[@]}" 2>/dev/null || true
    ok "Default editor set to Zed ($desktop)"
  fi

  local env_dir="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
  mkdir -p "$env_dir"
  printf 'EDITOR=zeditor\nVISUAL=zeditor\n' > "$env_dir/nebula-editor.conf"
  ok "EDITOR/VISUAL set to zeditor ($env_dir/nebula-editor.conf)"
}

if [[ "$(uname -m)" != "x86_64" ]]; then
  warn "Ski prebuilt packages are x86_64 only — skipping"
else
  _ski_current=""
  [[ -x "$(command -v ski)" && -f "$SKI_STAMP" ]] && _ski_current="$(cat "$SKI_STAMP" 2>/dev/null || true)"

  _ski_json="$(curl -fsSL --connect-timeout 15 --retry 3 "https://api.github.com/repos/$SKI_REPO/releases/latest" 2>/dev/null || true)"
  _ski_tag="$(jq -r '.tag_name // empty' <<< "$_ski_json" 2>/dev/null || true)"
  _ski_url="$(jq -r '[.assets[] | select(.name | test("x86_64-linux\\.tar\\.gz$"))][0].browser_download_url // empty' <<< "$_ski_json" 2>/dev/null || true)"
  _ski_sums="$(jq -r '[.assets[] | select(.name == "SHA256SUMS")][0].browser_download_url // empty' <<< "$_ski_json" 2>/dev/null || true)"

  if [[ -z "$_ski_tag" || -z "$_ski_url" ]]; then
    warn "Could not resolve Ski release from GitHub — skipping"
  elif [[ -n "$_ski_current" && "${_ski_tag#v}" == "$_ski_current" ]]; then
    ok "Ski ${_ski_current} already installed"
    ski_configure_defaults
  else
    info "Installing Ski ${_ski_tag#v} from $SKI_REPO..."
    _ski_cache="${XDG_CACHE_HOME:-$HOME/.cache}"
    mkdir -p "$_ski_cache"
    _ski_work="$(mktemp -d "$_ski_cache/nebula-ski.XXXXXX")"
    _ski_archive="$_ski_work/${_ski_url##*/}"

    if curl -fL# --connect-timeout 15 --retry 3 "$_ski_url" -o "$_ski_archive"; then
      _ski_ok=true
      if [[ -n "$_ski_sums" ]] && curl -fsSL --connect-timeout 15 --retry 3 "$_ski_sums" -o "$_ski_work/SHA256SUMS"; then
        if ! (cd "$_ski_work" && grep -F " ${_ski_archive##*/}" SHA256SUMS | sha256sum -c --quiet -); then
          warn "Ski checksum verification failed — skipping"
          _ski_ok=false
        fi
      fi

      if $_ski_ok; then
        mkdir -p "$_ski_work/stage"
        if tar -xzf "$_ski_archive" -C "$_ski_work/stage" && ski_stage_install "$_ski_work/stage" "$SKI_PREFIX"; then
          mkdir -p "$(dirname "$SKI_STAMP")"
          printf '%s\n' "${_ski_tag#v}" > "$SKI_STAMP"
          ok "Ski ${_ski_tag#v} installed"
          command -v update-desktop-database >/dev/null 2>&1 && sudo update-desktop-database "$SKI_PREFIX/share/applications" >/dev/null 2>&1 || true
          command -v gtk-update-icon-cache >/dev/null 2>&1 && sudo gtk-update-icon-cache -qf "$SKI_PREFIX/share/icons/hicolor" >/dev/null 2>&1 || true
          ski_configure_defaults
        else
          warn "Ski installation failed"
        fi
      fi
    else
      warn "Could not download Ski — skipping"
    fi
    rm -rf "$_ski_work"
  fi
fi

configure_image_viewer_defaults
configure_editor_defaults

# Rubik (UI), Titan One and Google Sans Flex (display) and Literata (reading)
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

# ── Python venv via uv ────────────────────────────────────────────────────────
step "Python environment"
mkdir -p "$(dirname "$VENV_DIR")"
v uv venv --prompt nebula "$VENV_DIR" -p 3.12
v uv pip install materialyoucolor Pillow fonttools skia-pathops --python "$VENV_DIR/bin/python"
ok "Python venv ready at $VENV_DIR"
CLOCK_FONT_SRC="$FONTS_DIR/GoogleSansFlex[ROND,opsz,slnt,wdth,wght].ttf"
[[ -f "$CLOCK_FONT_SRC" ]] || CLOCK_FONT_SRC="$(fc-list -f '%{file}\n' 'Google Sans Flex' | grep -m1 'GoogleSansFlex\[')"
if [[ -f "$CLOCK_FONT_SRC" && ! -f "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" ]]; then
  "$VENV_DIR/bin/python" "$INSTALL_DIR/scripts/flex_clock_font.py" "$CLOCK_FONT_SRC" "$FONTS_DIR/GoogleSansFlexClock-Regular.ttf" \
    && fc-cache -f "$FONTS_DIR" >/dev/null && ok "Google Sans Flex Clock generated" \
    || warn "Google Sans Flex Clock generation failed"
fi

# ── WfRecorder plugin ─────────────────────────────────────────────────────────
step "WfRecorder plugin"
if [[ -f "$PLUGIN_DIR/build.sh" ]]; then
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

# ── nebula command ────────────────────────────────────────────────────────────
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
MIGRATED="$("$INSTALL_DIR/bin/nebula" migrate --quiet 2>/dev/null)"
[[ -n "$MIGRATED" ]] && ok "Settings moved to $XDG_CONFIG_HOME/nebula, history to $XDG_STATE_HOME/nebula"

# ── wallpaper directory ───────────────────────────────────────────────────────
step "Wallpaper directory"
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
mkdir -p "$WALLPAPER_DIR"
ok "Wallpapers directory → $WALLPAPER_DIR"

info "Cloning wallpapers from mora1ss/shell-wallpapers..."
WP_TMP="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/nebula-wallpapers.XXXXXX")"
if git clone --depth 1 https://github.com/mora1ss/shell-wallpapers.git "$WP_TMP"; then
  if [[ -d "$WP_TMP/images" ]]; then
    cp -n "$WP_TMP/images/"* "$WALLPAPER_DIR"/ 2>/dev/null || true
    ok "Wallpapers copied to $WALLPAPER_DIR"
  else
    warn "shell-wallpapers repo has no images/ directory — skipping clone copy"
  fi
else
  warn "Could not clone shell-wallpapers — skipping wallpaper download"
fi
rm -rf "$WP_TMP"

# nebula-default.jpg is the default wallpaper and fallback
cp -n "$INSTALL_DIR/assets/wallpapers/nebula-default.jpg" "$WALLPAPER_DIR/" \
  && ok "nebula-default.jpg available as default/fallback" \
  || warn "Could not copy nebula-default.jpg fallback"
ok "Wallpapers ready → $WALLPAPER_DIR"

# ── SDDM theme (Nebula) ───────────────────────────────────────────────────────
step "SDDM theme (Nebula)"
SDDM_THEME_SRC="$INSTALL_DIR/config/sddm/nebula"
SDDM_THEME_DST="/usr/share/sddm/themes/nebula"
SDDM_CONF_DIR="/etc/sddm.conf.d"
SDDM_CONF="$SDDM_CONF_DIR/nebula.conf"

if [[ -d "$SDDM_THEME_SRC" ]]; then
  v sudo install -d "$SDDM_THEME_DST"
  v sudo cp -a "$SDDM_THEME_SRC/." "$SDDM_THEME_DST/"
  v sudo chmod -R a+rX "$SDDM_THEME_DST"
  ok "Theme installed → $SDDM_THEME_DST"

  v sudo install -d "$SDDM_CONF_DIR"
  printf '[Theme]\nCurrent=nebula\n' | sudo tee "$SDDM_CONF" >/dev/null
  ok "SDDM config written → $SDDM_CONF"

  # Enable SDDM for next boot, but do NOT start/restart it now.
  if sudo systemctl enable sddm.service 2>/dev/null; then
    ok "sddm.service enabled (takes effect on next reboot)"
  else
    warn "Could not enable sddm.service"
  fi

  # Disable other known display managers for next boot only (no --now).
  for dm in gdm lightdm lxdm greetd ly emptty; do
    if systemctl is-enabled "$dm.service" &>/dev/null; then
      if sudo systemctl disable "$dm.service" 2>/dev/null; then
        ok "$dm.service disabled for next reboot (not stopped now)"
      else
        warn "Could not disable $dm.service; check DM conflicts before reboot"
      fi
    fi
  done

  info "SDDM was configured but NOT started. It will be ready after reboot."
else
  warn "SDDM theme source not found at $SDDM_THEME_SRC; skipping SDDM setup"
fi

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
export EDITOR=\"zeditor\"
export VISUAL=\"zeditor\"
"

patch_profile() {
  local file="$1"
  [[ -f "$file" ]] || return
  if grep -q "NEBULA_VENV" "$file"; then
    local changed=false
    if ! grep -q '^export EDITOR=' "$file"; then
      if grep -q '^export QML_IMPORT_PATH=' "$file"; then
        sed -i '/^export QML_IMPORT_PATH=/a export EDITOR="zeditor"' "$file"
      else
        printf 'export EDITOR="zeditor"\n' >> "$file"
      fi
      changed=true
    fi
    if ! grep -q '^export VISUAL=' "$file"; then
      if grep -q '^export EDITOR="zeditor"' "$file"; then
        sed -i '/^export EDITOR="zeditor"/a export VISUAL="zeditor"' "$file"
      else
        printf 'export VISUAL="zeditor"\n' >> "$file"
      fi
      changed=true
    fi
    if $changed; then
      ok "Updated editor env in: $file"
    else
      ok "Already patched: $file"
    fi
  else
    echo "$ENV_BLOCK" >> "$file"
    ok "Patched: $file"
  fi
}

patch_profile "$HOME/.bashrc"
patch_profile "$HOME/.zshrc"
patch_profile "$HOME/.profile"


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

# ── Hyprland config ───────────────────────────────────────────────────────────
step "Hyprland config"
if [[ -f "$HYPR_DIR/hyprland.lua" ]]; then
  info "Existing hyprland.lua found. Backing up and installing Nebula starter."
fi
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

mkdir -p "$HYPR_DIR/nebula"
NEBULA_KEYS=true
if $HYPR_OWN && ! "$INSTALL_DIR/bin/nebula" hypr status "$HYPR_DIR/nebula/keybinds.lua" 2>/dev/null | grep -q '"required": true'; then
  NEBULA_KEYS=false
fi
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
$NEBULA_KEYS || info "Nebula's shortcuts were not added, so they can't clash with yours. \`nebula setup\` checks them against your keys and can add them."
ok "Starter hyprland.lua, lua/ and nebula/ → $HYPR_DIR"

# ── terminal: kitty, starship, fastfetch ──────────────────────────────────────
step "Terminal: kitty, Starship, fastfetch"
KITTY_DIR="$XDG_CONFIG_HOME/kitty"
FETCH_DIR="$XDG_CONFIG_HOME/fastfetch"
kb=y
if $ask; then
  echo -e "  Back up ${CYAN}$KITTY_DIR${RESET}, ${CYAN}$FETCH_DIR${RESET} and ${CYAN}starship.toml${RESET} before Nebula's versions are copied in? [Y/n]"
  read -rp "   ❯ " kb
fi
if [[ "${kb,,}" != "n" ]]; then
  for d in "$KITTY_DIR" "$FETCH_DIR"; do
    [[ -d "$d" ]] || continue
    cp -a "$d" "$d.bak.$(date +%s)"
    ok "Backed up $d"
  done
  if [[ -f "$XDG_CONFIG_HOME/starship.toml" ]]; then
    cp "$XDG_CONFIG_HOME/starship.toml" "$XDG_CONFIG_HOME/starship.toml.bak.$(date +%s)"
    ok "Backed up $XDG_CONFIG_HOME/starship.toml"
  fi
fi

mkdir -p "$KITTY_DIR" "$FETCH_DIR" "$FETCH_DIR/imgs"
cp "$INSTALL_DIR/config/kitty/kitty.conf" "$KITTY_DIR/"
[[ -f "$KITTY_DIR/colors.conf" ]] || cp "$INSTALL_DIR/config/kitty/colors.conf" "$KITTY_DIR/"
cp "$INSTALL_DIR/config/fastfetch/config.jsonc" "$FETCH_DIR/config.jsonc"
cp "$INSTALL_DIR/config/fastfetch/imgs/"* "$FETCH_DIR/imgs/"
cp "$INSTALL_DIR/config/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
ok "kitty.conf → $KITTY_DIR, starship.toml → $XDG_CONFIG_HOME, fastfetch config → $FETCH_DIR"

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


# ── default icon theme (fresh installs need a sensible default) ───────────────
step "Default icon theme"
ICON_THEME="Papirus-Dark"
mkdir -p "$XDG_CONFIG_HOME/qt6ct" "$XDG_CONFIG_HOME/qt5ct" "$XDG_CONFIG_HOME/gtk-3.0" "$XDG_CONFIG_HOME/gtk-4.0"
for f in "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf" "$XDG_CONFIG_HOME/qt5ct/qt5ct.conf"; do
  if [[ -f "$f" ]]; then
    if grep -q '^icon_theme=' "$f"; then
      sed -i "s/^icon_theme=.*/icon_theme=$ICON_THEME/" "$f"
    elif grep -q '^\[Appearance\]' "$f"; then
      sed -i "/^\[Appearance\]/a icon_theme=$ICON_THEME" "$f"
    fi
  else
    printf '[Appearance]\nicon_theme=%s\n' "$ICON_THEME" > "$f"
  fi
done
for f in "$XDG_CONFIG_HOME/gtk-3.0/settings.ini" "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"; do
  if [[ -f "$f" ]]; then
    if grep -q '^gtk-icon-theme-name=' "$f"; then
      sed -i "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$ICON_THEME/" "$f"
    elif grep -q '^\[Settings\]' "$f"; then
      sed -i "/^\[Settings\]/a gtk-icon-theme-name=$ICON_THEME" "$f"
    fi
  else
    printf '[Settings]\ngtk-icon-theme-name=%s\n' "$ICON_THEME" > "$f"
  fi
done
if has gsettings; then
  gsettings set org.gnome.desktop.interface icon-theme "$ICON_THEME" >/dev/null 2>&1 || true
fi
ok "Default icon theme set to $ICON_THEME"

# ── done ──────────────────────────────────────────────────────────────────────
ELAPSED=$((SECONDS - START_TS))
if [[ ${#UI_STATUS[@]} -gt 0 && "${UI_STATUS[$((${#UI_STATUS[@]} - 1))]}" == "run" ]]; then
  UI_STATUS[$((${#UI_STATUS[@]} - 1))]="ok"
fi
ui_cleanup

echo ""
echo -e "${GREEN}${BOLD}  ✓  Nebula installed${RESET}  ${DIM}in $((ELAPSED / 60))m $((ELAPSED % 60))s${RESET}"
echo -e "${DIM}  ${RULE}${RESET}"
echo ""
echo -e "  ${BOLD}launch${RESET}      ${CYAN}nebula start${RESET}"
echo -e "  ${BOLD}wallpapers${RESET}  ${CYAN}~/Pictures/Wallpapers/${RESET}"
echo -e "  ${BOLD}set up${RESET}      ${CYAN}nebula setup${RESET}  ${DIM}(once the shell is running)${RESET}"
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
echo -e "  ${DIM}SDDM Nebula theme is configured and enabled for next reboot (not started now).${RESET}"
echo ""
echo -e "  ${YELLOW}Nebula needs Hyprland 0.56+ with a Lua config.${RESET} ${DIM}hyprland.conf is not supported.${RESET}"
echo ""

if [[ -n "$LOG_FILE" ]]; then
  echo -e "  ${DIM}full log: ${CYAN}$LOG_FILE${RESET}"
  echo ""
fi

if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  echo -e "${DIM}  ${RULE}${RESET}"
  echo -e "  ${YELLOW}${BOLD}${#WARNINGS[@]} warning(s) during install${RESET}"
  echo ""
  for w in "${WARNINGS[@]}"; do
    echo -e "   ${YELLOW}▲${RESET} ${DIM}${w}${RESET}"
  done
  echo ""
fi
