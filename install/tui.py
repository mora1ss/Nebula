#!/usr/bin/env python3
"""Nebula installer TUI.

A self-contained terminal interface (standard library only) that collects the
install options, asks for sudo once, then runs the installer modules one step at
a time while streaming their output.
"""

import argparse
import collections
import dataclasses
import fcntl
import json
import os
import pty
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import termios
import time
import tty
import unicodedata
import urllib.request

ANSI_RE = re.compile(r"\x1b(?:\][^\x07\x1b]*(?:\x07|\x1b\\)|\[[0-?]*[ -/]*[@-~]|[@-Z\\-_])")
PROGRESS_RE = re.compile(r"\[PROGRESS\]\s*(\d+)\s*/\s*(\d+)")


def _child_setup():
    """Make the PTY the step process's controlling terminal.

    Without this, sudo would talk to the real terminal (which the TUI is
    using in raw mode) instead of the step's PTY.
    """
    try:
        os.setsid()
    except OSError:
        pass
    try:
        fcntl.ioctl(0, termios.TIOCSCTTY, 0)
    except OSError:
        pass

STEP_DEFS = (
    ("prepare", "Prepare system", 5.0),
    ("source", "Nebula source", 2.0),
    ("packages", "Pacman packages", 7.0),
    ("aur", "AUR packages", 3.0),
    ("ski", "Ski file manager", 3.0),
    ("defaults", "File & editor defaults", 1.0),
    ("fonts", "Fonts", 2.0),
    ("venv", "Python environment", 3.0),
    ("plugins", "Plugins", 3.0),
    ("nebula", "nebula command", 1.0),
    ("wallpapers", "Wallpapers", 3.0),
    ("sddm", "SDDM login manager", 2.0),
    ("services", "Systemd services", 1.0),
    ("groups", "User groups", 1.0),
    ("shell_env", "Shell environment", 1.0),
    ("matugen", "Colour templates", 1.0),
    ("hyprland", "Hyprland config", 2.0),
    ("terminal", "Terminal config", 2.0),
    ("icons", "Default icon theme", 1.0),
    ("finalize", "Finalize", 0.5),
)

WORDMARK = (
    "███╗   ██╗███████╗██████╗ ██╗   ██╗██╗      █████╗",
    "████╗  ██║██╔════╝██╔══██╗██║   ██║██║     ██╔══██╗",
    "██╔██╗ ██║█████╗  ██████╔╝██║   ██║██║     ███████║",
    "██║╚██╗██║██╔══╝  ██╔══██╗██║   ██║██║     ██╔══██║",
    "██║ ╚████║███████╗██████╔╝╚██████╔╝███████╗██║  ██║",
    "╚═╝  ╚═══╝╚══════╝╚═════╝  ╚═════╝ ╚══════╝╚═╝  ╚═╝",
)


# ── text width helpers ────────────────────────────────────────────────────────
def strip_ansi(text):
    return ANSI_RE.sub("", text)


def sanitize_log_text(text):
    text = text.replace("\t", "    ")
    return "".join(ch for ch in text if unicodedata.category(ch) != "Cc" or ch == "\n")


def char_width(ch):
    if unicodedata.combining(ch):
        return 0
    if unicodedata.east_asian_width(ch) in ("W", "F"):
        return 2
    return 1


def visible_width(text):
    return sum(char_width(c) for c in strip_ansi(text))


def truncate(text, width):
    if width <= 0:
        return ""
    if visible_width(text) <= width:
        return text
    out = []
    used = 0
    for ch in text:
        cw = char_width(ch)
        if used + cw > max(0, width - 1):
            break
        out.append(ch)
        used += cw
    return "".join(out) + "…"


def fit_styled(text, width):
    if visible_width(text) <= width:
        return text
    out = []
    used = 0
    i = 0
    limit = max(0, width - 1)
    while i < len(text):
        match = ANSI_RE.match(text, i)
        if match:
            out.append(match.group(0))
            i = match.end()
            continue
        ch = text[i]
        cw = char_width(ch)
        if used + cw > limit:
            break
        out.append(ch)
        used += cw
        i += 1
    out.append("…\x1b[0m")
    return "".join(out)


def pad_right(text, width):
    gap = width - visible_width(text)
    return text + (" " * gap if gap > 0 else "")


def center_styled(text, width):
    gap = max(0, (width - visible_width(text)) // 2)
    return (" " * gap) + text


def wrap_plain(text, width):
    words = text.split()
    lines = []
    current = ""
    for word in words:
        candidate = word if not current else current + " " + word
        if visible_width(candidate) <= width:
            current = candidate
        else:
            if current:
                lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines or [""]


# ── theme ─────────────────────────────────────────────────────────────────────
class Theme:
    reset = "\x1b[0m"
    accent = 51
    accent_hi = 87
    accent2 = 213
    purple = 141
    gold = 222
    green = 114
    yellow = 221
    red = 203
    text = 252
    subtext = 246
    muted = 244
    border = 238
    border_hi = 61
    sel_bg = 236
    dark_fg = 232

    @staticmethod
    def style(text, fg=None, bg=None, bold=False, dim=False):
        codes = []
        if bold:
            codes.append("1")
        if dim:
            codes.append("2")
        if fg is not None:
            codes.append(f"38;5;{fg}")
        if bg is not None:
            codes.append(f"48;5;{bg}")
        if not codes:
            return text
        return f"\x1b[{';'.join(codes)}m{text}\x1b[0m"

    @staticmethod
    def link(url, text, fg=None):
        # OSC 8 hyperlink where supported; harmless where it is not.
        return f"\x1b]8;;{url}\x1b\\{Theme.style(text, fg=fg)}\x1b]8;;\x1b\\"


# ── terminal ──────────────────────────────────────────────────────────────────
class Terminal:
    def __init__(self):
        self.in_fd = sys.stdin.fileno()
        if not os.isatty(self.in_fd):
            raise RuntimeError("not a terminal")
        self.out_fd = sys.stdout.fileno()
        self.old_attrs = None
        self.buf = b""

    def enter(self):
        self.old_attrs = termios.tcgetattr(self.in_fd)
        tty.setraw(self.in_fd)
        self.write("\x1b[?1049h\x1b[?25l\x1b[2J\x1b[H")

    def leave(self):
        try:
            self.write("\x1b[0m\x1b[?25h\x1b[?1049l")
        except OSError:
            pass
        if self.old_attrs is not None:
            try:
                termios.tcsetattr(self.in_fd, termios.TCSADRAIN, self.old_attrs)
            except termios.error:
                pass
            self.old_attrs = None

    def write(self, text):
        os.write(self.out_fd, text.encode("utf-8", "replace"))

    def size(self):
        for fd in (self.out_fd, self.in_fd):
            try:
                size = os.get_terminal_size(fd)
            except OSError:
                continue
            if size.columns >= 20 and size.lines >= 10:
                return size.columns, size.lines
        size = shutil.get_terminal_size(fallback=(100, 30))
        if size.columns >= 20 and size.lines >= 10:
            return size.columns, size.lines
        return 100, 30

    def render(self, lines):
        cols, rows = self.size()
        out = ["\x1b[H"]
        for idx in range(rows):
            line = lines[idx] if idx < len(lines) else ""
            line = fit_styled(line, cols)
            out.append(line)
            out.append("\x1b[K")
            if idx < rows - 1:
                out.append("\r\n")
        out.append("\x1b[J")
        self.write("".join(out))

    def read_key(self, timeout=0.0):
        if self.buf:
            return self._parse_key()
        ready, _, _ = select.select([self.in_fd], [], [], timeout)
        if not ready:
            return None
        try:
            data = os.read(self.in_fd, 128)
        except OSError:
            return "EOF"
        if not data:
            return "EOF"
        self.buf += data
        return self._parse_key()

    def _parse_key(self):
        b = self.buf
        if not b:
            return None
        if b.startswith(b"\x1b["):
            mapping = {
                b"\x1b[A": "UP", b"\x1b[B": "DOWN", b"\x1b[C": "RIGHT", b"\x1b[D": "LEFT",
                b"\x1b[H": "HOME", b"\x1b[F": "END",
                b"\x1b[5~": "PGUP", b"\x1b[6~": "PGDN",
                b"\x1b[Z": "SHIFT_TAB",
            }
            for seq, name in mapping.items():
                if b.startswith(seq):
                    self.buf = b[len(seq):]
                    return name
            # Unknown CSI sequence: consume up to its final byte.
            for i in range(2, len(b)):
                if 0x40 <= b[i] <= 0x7E:
                    self.buf = b[i + 1:]
                    return None
            return None
        if b.startswith(b"\x1bO"):
            mapping = {b"\x1bOA": "UP", b"\x1bOB": "DOWN", b"\x1bOC": "RIGHT", b"\x1bOD": "LEFT"}
            for seq, name in mapping.items():
                if b.startswith(seq):
                    self.buf = b[len(seq):]
                    return name
            self.buf = b[2:]
            return None
        if b[0] == 0x1B:
            self.buf = b[1:]
            return "ESC"
        if b[0] in (0x0D, 0x0A):
            self.buf = b[1:]
            return "ENTER"
        if b[0] == 0x09:
            self.buf = b[1:]
            return "TAB"
        if b[0] in (0x7F, 0x08):
            self.buf = b[1:]
            return "BACKSPACE"
        if b[0] == 0x03:
            self.buf = b[1:]
            return "CTRL_C"
        if b[0] == 0x04:
            self.buf = b[1:]
            return "CTRL_D"
        if b[0] == 0x15:
            self.buf = b[1:]
            return "CTRL_U"
        # Decode one UTF-8 character.
        for size in (1, 2, 3, 4):
            try:
                char = b[:size].decode("utf-8")
            except UnicodeDecodeError:
                continue
            self.buf = b[size:]
            return char
        self.buf = b[1:]
        return None


# ── model helpers ─────────────────────────────────────────────────────────────
@dataclasses.dataclass
class Step:
    id: str
    label: str
    weight: float
    status: str = "pending"  # pending | running | done | warn | fail | skipped
    ratio: float = 0.0
    sub: str = ""


def xdg_config_home():
    return os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")


def xdg_state_home():
    return os.environ.get("XDG_STATE_HOME") or os.path.join(os.path.expanduser("~"), ".local", "state")


def xdg_cache_home():
    return os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")


def shell_dir():
    return os.path.join(xdg_config_home(), "quickshell", "nebula")


def legacy_dir():
    return os.path.join(xdg_config_home(), "quickshell")


def prefs_path():
    return os.path.join(xdg_state_home(), "nebula", "installer.json")


def load_prefs():
    try:
        with open(prefs_path(), encoding="utf-8") as handle:
            data = json.load(handle)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save_prefs(sddm, wallpapers, sysupdate):
    path = prefs_path()
    try:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(
                {"sddm": bool(sddm), "wallpapers": wallpapers, "sysupdate": bool(sysupdate)},
                handle,
                indent=2,
            )
            handle.write("\n")
    except OSError:
        pass


def command_output(args, timeout=10):
    try:
        result = subprocess.run(
            args, capture_output=True, text=True, timeout=timeout, check=False
        )
        return result.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def installed_packages():
    out = command_output(["pacman", "-Qq"], timeout=15)
    return set(line.strip() for line in out.splitlines() if line.strip())


def os_pretty_name():
    try:
        with open("/etc/os-release", encoding="utf-8") as handle:
            for line in handle:
                if line.startswith("PRETTY_NAME="):
                    return line.split("=", 1)[1].strip().strip('"')
    except OSError:
        pass
    return "Arch Linux"


def cpu_name():
    try:
        with open("/proc/cpuinfo", encoding="utf-8") as handle:
            for line in handle:
                if line.lower().startswith("model name"):
                    return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return "unknown CPU"


def gpu_name():
    out = command_output(["lspci"], timeout=5)
    for line in out.splitlines():
        if re.search(r"vga|3d|display", line, re.IGNORECASE):
            return re.sub(r"\s*\(rev [0-9a-f]+\)", "", line.split(":", 2)[-1]).strip()
    return "unknown GPU"


def git_info(path):
    if not os.path.isdir(os.path.join(path, ".git")):
        return "", ""
    sha = command_output(["git", "-C", path, "rev-parse", "HEAD"], timeout=5)
    date = command_output(["git", "-C", path, "log", "-1", "--format=%cd", "--date=format:%Y-%m-%d %H:%M"], timeout=5)
    return sha, date


def fetch_remote_commit():
    url = "https://api.github.com/repos/mora1ss/Nebula/commits/master"
    try:
        request = urllib.request.Request(url, headers={"User-Agent": "nebula-installer"})
        with urllib.request.urlopen(request, timeout=4) as response:
            data = json.load(response)
        sha = data.get("sha", "")
        date = data.get("commit", {}).get("committer", {}).get("date", "")
        return sha, date
    except Exception:
        return "", ""


def load_manifest(installer_dir):
    path = os.path.join(installer_dir, "install", "packages.txt")
    groups = collections.OrderedDict()
    try:
        with open(path, encoding="utf-8") as handle:
            for raw in handle:
                line = raw.strip()
                if not line or line.startswith("#") or "|" not in line:
                    continue
                group, pkg = line.split("|", 1)
                group = group.strip()
                pkg = pkg.strip()
                if group and pkg:
                    groups.setdefault(group, []).append(pkg)
    except OSError:
        pass
    return groups


# ── application ───────────────────────────────────────────────────────────────
class App:
    def __init__(self, installer_dir, preview=False):
        self.installer_dir = os.path.abspath(installer_dir)
        self.preview = preview
        self.theme = Theme()
        self.term = Terminal()
        self.cols, self.rows = self.term.size()

        prefs = load_prefs()
        self.sddm = bool(prefs.get("sddm", True))
        self.wallpapers = prefs.get("wallpapers", "full")
        if self.wallpapers not in ("full", "random"):
            self.wallpapers = "full"
        self.sysupdate = bool(prefs.get("sysupdate", True))
        if os.environ.get("NEBULA_SKIP_SYSUPDATE") == "1":
            self.sysupdate = False

        self.groups = load_manifest(self.installer_dir)
        self.installed = installed_packages() if not preview else {"hyprland", "pipewire", "git", "curl", "jq"}
        self.state = self.detect_state()
        self.local_sha, self.local_date = git_info(shell_dir())
        self.remote_sha, self.remote_date = ("preview1234", "") if preview else fetch_remote_commit()
        self.action = self.choose_action()

        self.user = os.environ.get("USER") or os.environ.get("LOGNAME") or "user"
        self.os_name = os_pretty_name() if not preview else "Arch Linux"
        self.cpu = cpu_name() if not preview else "AMD Ryzen 7 7800X3D"
        self.gpu = gpu_name() if not preview else "AMD Radeon RX 7900 XTX"

        self.screen = "main"
        self.focus = "config"
        self.config_idx = 0
        self.action_idx = 0
        self.running = True
        self.toast = ""
        self.toast_kind = "info"
        self.toast_until = 0.0

        self.pkg_tab = 0
        self.pkg_cursor = 0
        self.pkg_scroll = 0
        self.pkg_query = ""
        self.pkg_searching = False

        self.auth_input = ""
        self.auth_error = ""
        self.auth_busy = False
        self.sudo_password = ""
        self.purge = False
        # One PTY is reused by every step. sudo keys its timestamp on the
        # terminal, so a single shared tty keeps the authorization valid across
        # the many short-lived runner processes.
        self.master = None
        self.slave = None

        self.steps = []
        self.current_idx = 0
        self.pipeline_started = 0.0
        self.pipeline_elapsed = 0.0
        self.aborted = False
        self.complete_idx = 0
        self.uninstall_idx = 0

        self.log_lines = collections.deque(maxlen=500)
        self.log_history = []
        self.log_expanded = False
        self.log_scroll = 0
        self.log_path = ""
        self.current_step = None
        self.spinner_idx = 0
        self.last_draw = 0.0
        self.abort_armed_until = 0.0

        self._host_cache = None

    # ── detection ─────────────────────────────────────────────────────────────
    def detect_state(self):
        if self.preview:
            return "current"
        if os.path.isdir(os.path.join(shell_dir(), ".git")):
            return "current"
        if (
            not os.path.exists(shell_dir())
            and os.path.isdir(os.path.join(legacy_dir(), ".git"))
            and os.path.isfile(os.path.join(legacy_dir(), "cli", "nebula", "__main__.py"))
        ):
            return "legacy"
        return "fresh"

    def choose_action(self):
        if self.state == "current":
            if self.remote_sha and self.local_sha and self.remote_sha != self.local_sha:
                return "update"
            return "reinstall"
        if self.state == "legacy":
            return "migrate"
        return "install"

    def action_label(self):
        return {
            "install": "Install",
            "update": "Update",
            "reinstall": "Reinstall",
            "migrate": "Migrate",
            "uninstall": "Uninstall",
        }.get(self.action, "Install")

    # ── package helpers ───────────────────────────────────────────────────────
    def active_packages(self):
        order = ["base", "opt"]
        if self.sddm:
            order.append("sddm")
        if not self.preview and "quickshell-git" in self.installed:
            pass
        else:
            order.append("quickshell")
        order.extend(["aur", "auropt"])

        seen = set()
        out = []
        for group in order:
            for pkg in self.groups.get(group, []):
                if pkg not in seen:
                    seen.add(pkg)
                    out.append(pkg)
        return out

    def missing_packages(self):
        return [pkg for pkg in self.active_packages() if pkg not in self.installed]

    def filtered_packages(self):
        packages = self.active_packages()
        query = self.pkg_query.lower().strip()
        out = []
        for pkg in packages:
            is_installed = pkg in self.installed
            if self.pkg_tab == 1 and is_installed:
                continue
            if self.pkg_tab == 2 and not is_installed:
                continue
            if query and query not in pkg.lower():
                continue
            out.append((pkg, is_installed))
        return out

    # ── framing ───────────────────────────────────────────────────────────────
    def frame(self, body, width, title="", border=None, badge=""):
        th = self.theme
        color = border if border is not None else th.border
        inner = max(2, width - 2)
        if title or badge:
            left = f" {title} " if title else ""
            right = f" {badge} " if badge else ""
            fill = max(0, inner - visible_width(left) - visible_width(right) - 2)
            top = (
                th.style("╭─", fg=color)
                + left
                + th.style("─" * fill, fg=color)
                + right
                + th.style("─╮", fg=color)
            )
        else:
            top = th.style("╭" + ("─" * inner) + "╮", fg=color)
        bottom = th.style("╰" + ("─" * inner) + "╯", fg=color)
        vbar = th.style("│", fg=color)
        out = [top]
        for line in body:
            if line == "__SEP__":
                out.append(th.style("├" + ("─" * inner) + "┤", fg=color))
            else:
                line = pad_right(fit_styled(line, inner), inner)
                out.append(vbar + line + vbar)
        out.append(bottom)
        return out

    def centered(self, lines, width):
        return [center_styled(line, width) for line in lines]

    def block_width(self, max_width=96):
        return min(max_width, max(56, self.cols - 4))

    # ── toast ─────────────────────────────────────────────────────────────────
    def set_toast(self, text, kind="info", duration=3.0):
        self.toast = text
        self.toast_kind = kind
        self.toast_until = time.monotonic() + duration

    def toast_line(self, width):
        if not self.toast or time.monotonic() >= self.toast_until:
            self.toast = ""
            return ""
        color = {
            "error": self.theme.red,
            "warn": self.theme.yellow,
            "success": self.theme.green,
        }.get(self.toast_kind, self.theme.accent_hi)
        prefix = "! " if self.toast_kind in ("error", "warn") else "◆ "
        return center_styled(self.theme.style(prefix + truncate(self.toast, width - 4), fg=color, bold=True), width)

    # ── main screen ───────────────────────────────────────────────────────────
    def render_main(self):
        th = self.theme
        width = self.block_width()
        lines = []

        if width >= 80 and self.rows >= 24:
            lines.extend(self.centered([th.style(line, fg=th.accent, bold=True) for line in WORDMARK], width))
        else:
            lines.append(center_styled(th.style("✦  N E B U L A  ✦", fg=th.accent, bold=True), width))

        lines.append("")
        lines.append(center_styled(th.style("a dreamy desktop shell for Hyprland", fg=th.accent2), width))

        if self.state == "current":
            sha = self.local_sha[:7] if self.local_sha else "unknown"
            state_text = th.style(f"installed  {sha}", fg=th.green, bold=True)
            if self.remote_sha and self.local_sha and self.remote_sha != self.local_sha:
                state_text += th.style("  · update available", fg=th.yellow, bold=True)
        elif self.state == "legacy":
            state_text = th.style("legacy install detected", fg=th.yellow, bold=True)
        else:
            state_text = th.style("fresh install", fg=th.accent_hi, bold=True)
        lines.append(center_styled(state_text, width))
        lines.append("")

        if self.rows >= 30:
            cards_width = width
            gap = 2
            left_w = (cards_width - gap) // 2
            right_w = cards_width - gap - left_w
            inner_left = left_w - 2
            inner_right = right_w - 2

            def kv(label, value, inner):
                return (
                    "  "
                    + th.style(pad_right(label, 7), fg=th.muted)
                    + th.style(truncate(value, max(6, inner - 10)), fg=th.text)
                )

            sys_rows = [
                kv("user", self.user, inner_left),
                kv("os", self.os_name, inner_left),
                kv("cpu", self.cpu, inner_left),
                kv("gpu", self.gpu, inner_left),
            ]
            system_box = self.frame(
                sys_rows, left_w,
                title=th.style("SYSTEM", fg=th.accent, bold=True),
            )

            repo = "github.com/mora1ss/Nebula"
            walls = "github.com/mora1ss/shell-wallpapers"
            link_rows = [
                "  " + th.style(pad_right("repo", 7), fg=th.muted) + th.style(truncate(repo, inner_right - 10), fg=th.accent_hi),
                "  " + th.style(pad_right("walls", 7), fg=th.muted) + th.style(truncate(walls, inner_right - 10), fg=th.accent2),
                "  " + th.style(pad_right("shell", 7), fg=th.muted) + th.style("Quickshell + Hyprland", fg=th.text),
                "  " + th.style(pad_right("target", 7), fg=th.muted)
                + th.style(truncate("~/.config/quickshell/nebula", inner_right - 10), fg=th.text),
            ]
            links_box = self.frame(
                link_rows, right_w,
                title=th.style("LINKS", fg=th.accent2, bold=True),
            )
            height = max(len(system_box), len(links_box))
            for idx in range(height):
                left = system_box[idx] if idx < len(system_box) else " " * left_w
                right = links_box[idx] if idx < len(links_box) else " " * right_w
                lines.append(left + (" " * gap) + right)
        else:
            info = f"{self.user}  ·  {self.os_name}  ·  {self.cpu}"
            lines.append(center_styled(th.style(truncate(info, width - 4), fg=th.subtext), width))

        lines.append("")

        # Configuration panel
        inner = width - 2
        label_w = 26 if inner >= 80 else 22
        action_w = 12
        meta_w = max(12, inner - label_w - action_w - 5)
        missing = len(self.missing_packages())
        total = len(self.active_packages())

        rows_data = [
            (
                "Package Overview",
                th.style(f"{total} packages", fg=th.subtext)
                + th.style(" · ", fg=th.muted)
                + (
                    th.style(f"{missing} missing", fg=th.yellow, bold=True)
                    if missing
                    else th.style("all installed", fg=th.green, bold=True)
                ),
                "Inspect ›",
            ),
            (
                "SDDM login manager",
                th.style("● Enabled", fg=th.green, bold=True)
                if self.sddm
                else th.style("○ Disabled", fg=th.muted),
                "Toggle",
            ),
            (
                "Wallpaper pack",
                th.style("● Full pack", fg=th.green, bold=True)
                if self.wallpapers == "full"
                else th.style("○ 3 random + default", fg=th.gold, bold=True),
                "Toggle",
            ),
            (
                "System update",
                th.style("● Run pacman -Syu", fg=th.green, bold=True)
                if self.sysupdate
                else th.style("○ Skip", fg=th.muted),
                "Toggle",
            ),
        ]

        cfg_lines = []
        for idx, (label, meta, action) in enumerate(rows_data):
            focused = self.focus == "config" and self.config_idx == idx
            marker = th.style("▎", fg=th.accent_hi, bold=True) if focused else " "
            lab = th.style(pad_right(truncate(label, label_w), label_w), fg=th.text, bold=focused)
            met = pad_right(meta, meta_w)
            act = th.style(f"{action:>{action_w}}", fg=th.accent_hi if focused else th.muted)
            cfg_lines.append(marker + " " + lab + " " + met + act)

        cfg_border = th.border_hi if self.focus == "config" else th.border
        lines.extend(
            self.frame(
                cfg_lines, width,
                title=th.style("CONFIGURATION", fg=th.accent, bold=True),
                border=cfg_border,
            )
        )

        toast = self.toast_line(width)
        if toast:
            lines.append(toast)

        lines.append("")

        actions = self.main_actions()
        buttons = []
        for idx, (_, label, kind) in enumerate(actions):
            focused = self.focus == "actions" and self.action_idx == idx
            buttons.append(self.render_button(label, kind, focused))
        lines.append(center_styled("   ".join(buttons), width))
        lines.append("")

        hints = [
            ("↑↓", "navigate"), ("←→", "toggle"), ("Enter", "select"), ("q", "quit"),
        ]
        lines.append(center_styled(self.render_hints(hints), width))

        return self.center_canvas(lines)

    def main_actions(self):
        if self.state == "current":
            return [
                ("update", "Update", "primary"),
                ("reinstall", "Reinstall", "subtle"),
                ("uninstall", "Uninstall", "danger"),
                ("exit", "Exit", "subtle"),
            ]
        if self.state == "legacy":
            return [
                ("migrate", "Migrate", "primary"),
                ("uninstall", "Uninstall", "danger"),
                ("exit", "Exit", "subtle"),
            ]
        return [("install", "Install", "primary"), ("exit", "Exit", "subtle")]

    def render_button(self, label, kind, focused):
        th = self.theme
        colors = {
            "primary": (th.dark_fg, th.green),
            "warn": (th.dark_fg, th.yellow),
            "danger": (255, th.red),
            "subtle": (th.text, th.border),
        }
        fg, bg = colors.get(kind, (th.text, th.accent))
        text = f" {label} "
        if focused:
            return th.style("▸" + text, fg=fg, bg=bg, bold=True)
        return th.style(text, fg=fg if kind == "subtle" else bg, bold=kind != "subtle")

    def render_hints(self, pairs):
        th = self.theme
        parts = []
        for key, desc in pairs:
            parts.append(th.style(key, fg=th.accent_hi, bold=True) + " " + th.style(desc, fg=th.muted))
        return ("   ").join(parts)

    def center_canvas(self, lines):
        while lines and not strip_ansi(lines[0]).strip():
            lines = lines[1:]
        while lines and not strip_ansi(lines[-1]).strip():
            lines = lines[:-1]
        pad = max(0, (self.rows - len(lines) - 1) // 2)
        return ([""] * pad) + lines

    # ── package overview ──────────────────────────────────────────────────────
    def render_packages(self):
        th = self.theme
        width = self.block_width(88)
        inner = width - 2
        all_pkgs = self.active_packages()
        installed_total = sum(1 for pkg in all_pkgs if pkg in self.installed)
        missing_total = len(all_pkgs) - installed_total
        filtered = self.filtered_packages()

        if self.pkg_cursor >= len(filtered):
            self.pkg_cursor = max(0, len(filtered) - 1)

        list_h = max(5, min(16, self.rows - 12))
        if self.pkg_cursor < self.pkg_scroll:
            self.pkg_scroll = self.pkg_cursor
        elif self.pkg_cursor >= self.pkg_scroll + list_h:
            self.pkg_scroll = self.pkg_cursor - list_h + 1

        body = []
        body.append(
            "  "
            + th.style(
                f"{len(all_pkgs)} packages · {installed_total} installed · {missing_total} missing",
                fg=th.subtext,
            )
        )
        tabs = [
            f"All ({len(all_pkgs)})",
            f"Missing ({missing_total})",
            f"Installed ({installed_total})",
        ]
        tab_parts = []
        for idx, label in enumerate(tabs):
            if idx == self.pkg_tab:
                tab_parts.append(th.style(f" {label} ", fg=th.dark_fg, bg=th.accent, bold=True))
            else:
                tab_parts.append(th.style(f" {label} ", fg=th.subtext))
        body.append("  " + "  ".join(tab_parts))
        if self.pkg_searching or self.pkg_query:
            body.append("  " + th.style("/ ", fg=th.accent_hi, bold=True) + th.style(self.pkg_query, fg=th.text))
        else:
            body.append("  " + th.style("/ search packages…", fg=th.muted))
        body.append("__SEP__")

        if not filtered:
            for _ in range(list_h // 2):
                body.append("")
            body.append(center_styled(th.style("No packages match.", fg=th.muted), inner))
            for _ in range(list_h // 2):
                body.append("")
        else:
            for row in range(list_h):
                item = self.pkg_scroll + row
                if item >= len(filtered):
                    body.append("")
                    continue
                pkg, is_installed = filtered[item]
                focused = item == self.pkg_cursor
                icon = "✓" if is_installed else "↓"
                color = th.green if is_installed else th.yellow
                badge = "installed" if is_installed else "missing"
                marker = th.style("▎", fg=th.accent_hi, bold=True) if focused else " "
                name = th.style(pad_right(truncate(pkg, inner - 22), inner - 22), fg=th.text, bold=focused)
                right = th.style(f"{icon} {badge:>9}", fg=color, bold=True)
                body.append(marker + " " + name + right)

        hints = [("↑↓", "move"), ("←→", "tabs"), ("/", "search"), ("Esc", "back")]
        body.append("__SEP__")
        body.append(center_styled(self.render_hints(hints), inner))
        box = self.frame(body, width, title=th.style("PACKAGE OVERVIEW", fg=th.accent, bold=True))
        return self.center_canvas(self.centered(box, self.cols))

    # ── uninstall confirmation ────────────────────────────────────────────────
    def render_uninstall_confirm(self):
        th = self.theme
        width = min(70, self.cols - 4)
        inner = width - 2
        body = [
            "",
            center_styled(th.style("Remove Nebula from your session?", fg=th.text, bold=True), inner),
            "",
            center_styled(th.style("Your settings and history are kept by default.", fg=th.subtext), inner),
            center_styled(th.style("Purging also deletes settings, caches and the code.", fg=th.muted), inner),
            "",
        ]
        options = [
            ("Remove, keep settings", "subtle"),
            ("Remove and purge everything", "danger"),
            ("Cancel", "subtle"),
        ]
        buttons = []
        for idx, (label, kind) in enumerate(options):
            buttons.append(self.render_button(label, kind, idx == self.uninstall_idx))
        body.append(center_styled("   ".join(buttons), inner))
        body.append("")
        body.append(center_styled(self.render_hints([("←→", "choose"), ("Enter", "confirm"), ("Esc", "cancel")]), inner))
        body.append("")
        box = self.frame(body, width, title=th.style("UNINSTALL", fg=th.red, bold=True))
        return self.center_canvas(self.centered(box, self.cols))

    # ── authentication ────────────────────────────────────────────────────────
    def render_auth(self):
        th = self.theme
        width = min(66, self.cols - 4)
        inner = width - 2
        masked = "•" * len(self.auth_input)
        body = [
            "",
            center_styled(th.style("Administrator access", fg=th.text, bold=True), inner),
            "",
            center_styled(th.style("Nebula needs sudo to install packages and services.", fg=th.subtext), inner),
            center_styled(th.style("Your password is used once and kept only in memory.", fg=th.muted), inner),
            "",
            "  " + th.style("password  ", fg=th.muted) + th.style(masked or "_", fg=th.text),
            "",
        ]
        if self.auth_error:
            body.append(center_styled(th.style("! " + self.auth_error, fg=th.red, bold=True), inner))
        else:
            body.append("")
        body.append(center_styled(self.render_hints([("Enter", "continue"), ("Esc", "cancel")]), inner))
        body.append("")
        box = self.frame(body, width, title=th.style("AUTHENTICATION", fg=th.accent, bold=True))
        return self.center_canvas(self.centered(box, self.cols))

    # ── progress ──────────────────────────────────────────────────────────────
    def step_total_weight(self):
        return sum(step.weight for step in self.steps if step.status != "skipped") or 1.0

    def step_done_weight(self):
        total = 0.0
        for step in self.steps:
            if step.status in ("done", "warn"):
                total += step.weight
            elif step.status == "running":
                total += step.weight * max(0.0, min(1.0, step.ratio))
        return total

    def render_progress(self):
        th = self.theme
        width = self.block_width(100)

        if self.log_expanded:
            return self.render_expanded_log()

        pct = int(100 * self.step_done_weight() / self.step_total_weight())
        pct = max(0, min(100, pct))
        bar_w = max(10, min(48, width - 14))
        filled = int(bar_w * pct / 100)
        bar = (
            th.style("█" * filled, fg=th.accent)
            + th.style("░" * (bar_w - filled), fg=th.border)
        )

        title = self.action_label()
        header = (
            "  "
            + th.style("NEBULA", fg=th.accent, bold=True)
            + th.style(f"  {title}", fg=th.text, bold=True)
            + th.style(f"   {pct:3d}%", fg=th.accent_hi, bold=True)
        )
        lines = [header, "", "  " + bar, ""]

        total_steps = len(self.steps)
        max_steps = max(4, min(12, self.rows - 15))
        start = 0
        if total_steps > max_steps:
            start = max(0, min(self.current_idx - max_steps // 2, total_steps - max_steps))
        visible = self.steps[start:start + max_steps]
        for idx, step in enumerate(visible, start=start):
            if step.status == "running":
                spin = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"[self.spinner_idx % 10]
                mark = th.style(spin, fg=th.accent, bold=True)
                color = th.text
            elif step.status == "done":
                mark = th.style("✓", fg=th.green, bold=True)
                color = th.subtext
            elif step.status == "warn":
                mark = th.style("▲", fg=th.yellow, bold=True)
                color = th.yellow
            elif step.status == "fail":
                mark = th.style("✗", fg=th.red, bold=True)
                color = th.red
            elif step.status == "skipped":
                mark = th.style("-", fg=th.muted)
                color = th.muted
            else:
                mark = th.style("·", fg=th.muted)
                color = th.muted
            label = truncate(step.label, width - 14)
            suffix = f"  {step.sub}" if step.sub else ""
            lines.append(
                "  " + mark + " " + th.style(pad_right(label, width - 18), fg=color)
                + th.style(suffix, fg=th.muted)
            )
        if start > 0:
            lines.insert(4, th.style(f"  … {start} previous", fg=th.muted))

        lines.append("")

        # Live output box.
        log_h = max(3, self.rows - len(lines) - 4)
        tail = list(self.log_history)[-log_h:]
        while len(tail) < log_h:
            tail.insert(0, "")
        inner = max(2, width - 2)
        body = []
        for line in tail:
            body.append("  " + th.style(truncate(line, inner - 2), fg=th.subtext if line else th.muted))
        log_border = th.border_hi if self.log_expanded else th.border
        lines.extend(
            self.frame(
                body, width,
                title=th.style("LIVE OUTPUT", fg=th.accent2, bold=True),
                badge=th.style("l expand", fg=th.muted),
                border=log_border,
            )
        )
        toast = self.toast_line(width)
        if toast:
            lines.append(toast)
        lines.append("")
        lines.append(
            center_styled(
                self.render_hints([("l", "log"), ("f", "follow"), ("q", "abort")]),
                width,
            )
        )
        return lines[:max(1, self.rows - 1)]

    def render_expanded_log(self):
        th = self.theme
        width = self.cols - 2
        visible_h = max(5, self.rows - 4)
        end = len(self.log_history) - self.log_scroll
        start = max(0, end - visible_h)
        lines = [
            "  " + th.style("INSTALL LOG", fg=th.accent, bold=True)
            + th.style(f"  {len(self.log_history)} lines", fg=th.muted),
            "",
        ]
        for line in self.log_history[start:end]:
            lines.append("  " + th.style(truncate(line, width - 4), fg=th.subtext))
        while len(lines) < max(1, self.rows - 2):
            lines.append("")
        lines.append(
            center_styled(
                self.render_hints([("↑↓", "scroll"), ("l", "collapse"), ("f", "follow")]),
                width,
            )
        )
        return lines[:max(1, self.rows - 1)]

    # ── completion ────────────────────────────────────────────────────────────
    def render_complete(self):
        th = self.theme
        width = min(76, self.cols - 4)
        inner = width - 2
        if self.action == "uninstall":
            title = "Nebula uninstalled"
            icon = "✓"
        elif self.action == "update":
            title = "Nebula updated"
            icon = "✓"
        elif self.action == "reinstall":
            title = "Nebula reinstalled"
            icon = "✓"
        elif self.action == "migrate":
            title = "Nebula migrated"
            icon = "✓"
        elif self.aborted:
            title = "Installation stopped"
            icon = "!"
        else:
            title = "Nebula installed"
            icon = "✓"

        color = th.green if not self.aborted else th.yellow
        elapsed = int(self.pipeline_elapsed)
        body = [
            "",
            center_styled(th.style(f"{icon}  {title}", fg=color, bold=True), inner),
            "",
            center_styled(
                th.style(f"finished in {elapsed // 60}m {elapsed % 60}s", fg=th.subtext),
                inner,
            ),
            "",
        ]

        if self.action == "uninstall":
            body.extend([
                center_styled(th.style("The nebula command may still be in /usr/local/bin.", fg=th.muted), inner),
                center_styled(th.style("Remove it with: sudo rm /usr/local/bin/nebula", fg=th.muted), inner),
            ])
        elif not self.aborted:
            body.extend([
                "  " + th.style("start     ", fg=th.muted) + th.style("nebula start", fg=th.accent_hi, bold=True),
                "  " + th.style("setup     ", fg=th.muted) + th.style("nebula setup", fg=th.accent_hi, bold=True),
                "  " + th.style("wallpapers", fg=th.muted) + th.style("  ~/Pictures/Wallpapers", fg=th.text),
                "  " + th.style("sddm      ", fg=th.muted)
                + (
                    th.style("enabled for next reboot", fg=th.green)
                    if self.sddm
                    else th.style("disabled", fg=th.muted)
                ),
            ])
        if self.log_path:
            body.extend([
                "",
                center_styled(th.style("log  " + truncate(self.log_path, inner - 8), fg=th.muted), inner),
            ])

        warnings = sum(1 for step in self.steps if step.status == "warn")
        if warnings:
            body.append(center_styled(th.style(f"▲ {warnings} step(s) finished with warnings", fg=th.yellow), inner))

        body.append("")
        buttons = []
        can_reboot = self.action != "uninstall" and self.sddm and not self.aborted
        options = []
        if can_reboot:
            options.append(("Reboot now", "primary"))
        options.append(("Exit", "subtle"))
        for idx, (label, kind) in enumerate(options):
            buttons.append(self.render_button(label, kind, idx == self.complete_idx))
        body.append(center_styled("   ".join(buttons), inner))
        body.append("")
        toast = self.toast_line(inner)
        if toast:
            body.append(toast)
        body.append(center_styled(self.render_hints([("←→", "choose"), ("Enter", "confirm"), ("q", "quit")]), inner))
        body.append("")

        box = self.frame(body, width, title=th.style("DONE", fg=color, bold=True))
        return self.center_canvas(self.centered(box, self.cols))

    # ── drawing ───────────────────────────────────────────────────────────────
    def draw(self):
        self.cols, self.rows = self.term.size()
        if self.cols < 70 or self.rows < 20:
            message = f"Terminal too small ({self.cols}x{self.rows}). Need at least 70x20."
            canvas = [""] * max(0, (self.rows - 1) // 2)
            canvas.append(center_styled(Theme.style(message, fg=Theme.yellow, bold=True), self.cols))
            canvas.append(center_styled(Theme.style("Resize the window or press q to quit.", fg=Theme.muted), self.cols))
            self.term.render(canvas)
            return

        if self.screen == "packages":
            canvas = self.render_packages()
        elif self.screen == "auth":
            canvas = self.render_auth()
        elif self.screen == "progress":
            canvas = self.render_progress()
        elif self.screen == "complete":
            canvas = self.render_complete()
        elif self.screen == "uninstall_confirm":
            canvas = self.render_uninstall_confirm()
        else:
            canvas = self.render_main()
        self.term.render(canvas)
        self.last_draw = time.monotonic()

    def tick_spinner(self):
        now = time.monotonic()
        if now - self.last_draw >= 0.08:
            self.spinner_idx += 1

    # ── main event loop ───────────────────────────────────────────────────────
    def run(self):
        old_handlers = {}

        def stop(signum, frame):
            self.running = False

        for sig in (signal.SIGTERM, signal.SIGHUP):
            try:
                old_handlers[sig] = signal.signal(sig, stop)
            except (OSError, ValueError):
                pass
        self.term.enter()
        try:
            while self.running:
                self.draw()
                key = self.term.read_key(timeout=0.25)
                if key is None:
                    continue
                self.handle_key(key)
        finally:
            self.close_pty()
            self.sudo_password = ""
            self.term.leave()
            for sig, handler in old_handlers.items():
                try:
                    signal.signal(sig, handler)
                except (OSError, ValueError):
                    pass

    def handle_key(self, key):
        if self.screen == "main":
            self.handle_main_key(key)
        elif self.screen == "packages":
            self.handle_packages_key(key)
        elif self.screen == "auth":
            self.handle_auth_key(key)
        elif self.screen == "uninstall_confirm":
            self.handle_uninstall_key(key)
        elif self.screen == "complete":
            self.handle_complete_key(key)

    def handle_main_key(self, key):
        actions = self.main_actions()
        if key in ("CTRL_C", "EOF"):
            self.running = False
            return
        if key in ("q", "Q", "ESC"):
            if self.screen == "main":
                self.running = False
            return

        if key == "1":
            self.open_packages()
            return
        if key == "2":
            self.focus = "config"
            self.config_idx = 1
            self.toggle_config(1)
            return
        if key == "3":
            self.focus = "config"
            self.config_idx = 2
            self.toggle_config(2)
            return
        if key == "4":
            self.focus = "config"
            self.config_idx = 3
            self.toggle_config(3)
            return
        if key in ("i", "I"):
            self.start_action(self.action)
            return

        if self.focus == "config":
            if key in ("UP", "k", "K"):
                self.config_idx = (self.config_idx - 1) % 4
            elif key in ("DOWN", "j", "J"):
                if self.config_idx < 3:
                    self.config_idx += 1
                else:
                    self.focus = "actions"
                    self.action_idx = 0
            elif key in ("LEFT", "h", "H", "RIGHT", "l", "L", "ENTER", " "):
                if key == "ENTER" and self.config_idx == 0:
                    self.open_packages()
                elif key == "ENTER" and self.config_idx in (1, 2, 3):
                    self.toggle_config(self.config_idx)
                elif key in ("LEFT", "RIGHT", "h", "H", "l", "L", " "):
                    if self.config_idx in (1, 2, 3):
                        self.toggle_config(self.config_idx)
            elif key == "TAB":
                self.focus = "actions"
                self.action_idx = 0
        else:
            if key in ("UP", "k", "K"):
                self.focus = "config"
                self.config_idx = 3
            elif key in ("LEFT", "h", "H", "SHIFT_TAB"):
                self.action_idx = (self.action_idx - 1) % len(actions)
            elif key in ("RIGHT", "l", "L", "TAB"):
                self.action_idx = (self.action_idx + 1) % len(actions)
            elif key in ("ENTER", " "):
                action_id = actions[self.action_idx][0]
                if action_id == "exit":
                    self.running = False
                elif action_id == "uninstall":
                    self.uninstall_idx = 0
                    self.screen = "uninstall_confirm"
                else:
                    self.start_action(action_id)

    def toggle_config(self, idx):
        if idx == 1:
            self.sddm = not self.sddm
            self.set_toast(f"SDDM {'enabled' if self.sddm else 'disabled'}", "success")
            if not self.preview:
                save_prefs(self.sddm, self.wallpapers, self.sysupdate)
        elif idx == 2:
            self.wallpapers = "random" if self.wallpapers == "full" else "full"
            label = "3 random + default" if self.wallpapers == "random" else "Full pack"
            self.set_toast(f"Wallpaper pack: {label}", "success")
            if not self.preview:
                save_prefs(self.sddm, self.wallpapers, self.sysupdate)
        elif idx == 3:
            self.sysupdate = not self.sysupdate
            self.set_toast("System update " + ("enabled" if self.sysupdate else "skipped"), "success")
            if not self.preview:
                save_prefs(self.sddm, self.wallpapers, self.sysupdate)

    def open_packages(self):
        self.pkg_tab = 0
        self.pkg_cursor = 0
        self.pkg_scroll = 0
        self.pkg_query = ""
        self.pkg_searching = False
        self.screen = "packages"

    def handle_packages_key(self, key):
        if self.pkg_searching:
            if key in ("ESC",):
                if self.pkg_query:
                    self.pkg_query = ""
                    self.pkg_cursor = 0
                else:
                    self.pkg_searching = False
            elif key in ("ENTER", "TAB"):
                self.pkg_searching = False
            elif key == "BACKSPACE":
                self.pkg_query = self.pkg_query[:-1]
                self.pkg_cursor = 0
            elif key == "CTRL_U":
                self.pkg_query = ""
                self.pkg_cursor = 0
            elif isinstance(key, str) and len(key) == 1 and ord(key) >= 32:
                self.pkg_query += key
                self.pkg_cursor = 0
            return

        if key in ("q", "Q", "ESC"):
            self.screen = "main"
            return
        if key == "/":
            self.pkg_searching = True
            return
        if key in ("LEFT", "h", "H"):
            self.pkg_tab = (self.pkg_tab - 1) % 3
            self.pkg_cursor = 0
            self.pkg_scroll = 0
        elif key in ("RIGHT", "l", "L", "TAB"):
            self.pkg_tab = (self.pkg_tab + 1) % 3
            self.pkg_cursor = 0
            self.pkg_scroll = 0
        elif key in ("UP", "k", "K"):
            self.pkg_cursor = max(0, self.pkg_cursor - 1)
        elif key in ("DOWN", "j", "J"):
            self.pkg_cursor = min(max(0, len(self.filtered_packages()) - 1), self.pkg_cursor + 1)
        elif key == "PGUP":
            self.pkg_cursor = max(0, self.pkg_cursor - 8)
        elif key == "PGDN":
            self.pkg_cursor = min(max(0, len(self.filtered_packages()) - 1), self.pkg_cursor + 8)

    def handle_uninstall_key(self, key):
        if key in ("ESC", "q", "Q"):
            self.screen = "main"
            return
        if key in ("LEFT", "h", "H", "SHIFT_TAB"):
            self.uninstall_idx = (self.uninstall_idx - 1) % 3
        elif key in ("RIGHT", "l", "L", "TAB"):
            self.uninstall_idx = (self.uninstall_idx + 1) % 3
        elif key in ("ENTER", " "):
            if self.uninstall_idx == 2:
                self.screen = "main"
                return
            self.action = "uninstall"
            self.start_action("uninstall", purge=(self.uninstall_idx == 1))

    def handle_auth_key(self, key):
        if key in ("ESC", "q", "Q"):
            self.screen = "main"
            self.auth_input = ""
            self.auth_error = ""
            return
        if key == "ENTER":
            self.verify_password()
            return
        if key == "BACKSPACE":
            self.auth_input = self.auth_input[:-1]
        elif key == "CTRL_U":
            self.auth_input = ""
        elif isinstance(key, str) and len(key) == 1 and ord(key) >= 32:
            self.auth_input += key

    def handle_complete_key(self, key):
        can_reboot = self.action != "uninstall" and self.sddm and not self.aborted
        options = (["reboot", "exit"] if can_reboot else ["exit"])
        if key in ("q", "Q", "ESC", "CTRL_C"):
            self.running = False
            return
        if key in ("LEFT", "h", "H", "SHIFT_TAB"):
            self.complete_idx = (self.complete_idx - 1) % len(options)
        elif key in ("RIGHT", "l", "L", "TAB"):
            self.complete_idx = (self.complete_idx + 1) % len(options)
        elif key in ("ENTER", " "):
            choice = options[self.complete_idx]
            if choice == "reboot":
                self.reboot()
            else:
                self.running = False

    def reboot(self):
        if self.sudo_password:
            rc, _ = self.run_in_pty(
                ["sudo", "-S", "reboot"], self.sudo_password + "\n", timeout=20, eof=True
            )
        else:
            rc, _ = self.run_in_pty(["sudo", "-n", "reboot"], timeout=15)
        if rc != 0:
            self.set_toast("Run: sudo reboot", "warn", 5)
            self.complete_idx = 0
        else:
            self.running = False

    # ── shared PTY ────────────────────────────────────────────────────────────
    def open_pty(self):
        if self.master is not None:
            return
        master, slave = pty.openpty()
        try:
            winsize = struct.pack("HHHH", max(10, self.rows - 2), max(40, self.cols - 2), 0, 0)
            fcntl.ioctl(slave, termios.TIOCSWINSZ, winsize)
        except OSError:
            pass
        flags = fcntl.fcntl(master, fcntl.F_GETFL)
        fcntl.fcntl(master, fcntl.F_SETFL, flags | os.O_NONBLOCK)
        self.master, self.slave = master, slave

    def close_pty(self):
        for name in ("master", "slave"):
            fd = getattr(self, name, None)
            if fd is not None:
                try:
                    os.close(fd)
                except OSError:
                    pass
            setattr(self, name, None)

    def flush_pty_input(self):
        if self.slave is None:
            return
        try:
            termios.tcflush(self.slave, termios.TCIFLUSH)
        except (OSError, termios.error):
            pass

    def drain_pty(self, timeout=0.0):
        if self.master is None:
            return b""
        data = b""
        deadline = time.monotonic() + timeout
        while True:
            wait = max(0.0, deadline - time.monotonic())
            ready, _, _ = select.select([self.master], [], [], wait)
            if not ready:
                break
            try:
                chunk = os.read(self.master, 8192)
            except OSError:
                break
            if not chunk:
                break
            data += chunk
            if timeout <= 0:
                break
        return data

    def run_in_pty(self, argv, input_text="", timeout=60.0, eof=False):
        """Run a short command on the shared PTY and return (rc, output)."""
        self.open_pty()
        self.drain_pty(0)
        self.flush_pty_input()
        try:
            proc = subprocess.Popen(
                argv,
                stdin=self.slave,
                stdout=self.slave,
                stderr=self.slave,
                close_fds=True,
                preexec_fn=_child_setup,
            )
        except OSError:
            return 127, ""
        payload = (input_text + "\x04") if eof else input_text
        sent = not input_text
        started = time.monotonic()
        data = b""
        deadline = started + timeout
        while True:
            if proc.poll() is not None:
                break
            now = time.monotonic()
            if now > deadline:
                try:
                    os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
                except OSError:
                    proc.terminate()
                break
            # Wait for the prompt before typing: password readers often flush
            # pending input when they switch the terminal to no-echo mode.
            if not sent:
                low = data.lower()
                if b"password" in low or b"senha" in low or now - started > 1.0:
                    try:
                        os.write(self.master, payload.encode())
                    except OSError:
                        pass
                    sent = True
            ready, _, _ = select.select([self.master], [], [], 0.05)
            if ready:
                try:
                    chunk = os.read(self.master, 8192)
                except OSError:
                    chunk = b""
                if chunk:
                    data += chunk
        while True:
            try:
                chunk = os.read(self.master, 8192)
            except OSError:
                break
            if not chunk:
                break
            data += chunk
        rc = proc.wait()
        self.flush_pty_input()
        return rc, data.decode("utf-8", "replace")

    def refresh_sudo(self):
        """Keep the PTY's sudo timestamp fresh between steps."""
        if self.preview:
            return
        if self.sudo_password:
            self.run_in_pty(
                ["sudo", "-S", "-v"], self.sudo_password + "\n", timeout=20, eof=True
            )
        else:
            self.run_in_pty(["sudo", "-n", "-v"], timeout=10)

    # ── authentication / pipeline start ───────────────────────────────────────
    def start_action(self, action, purge=False):
        self.action = action
        self.purge = purge
        if self.preview:
            self.auth_input = ""
            self.auth_error = ""
            self.screen = "auth"
            return

        # Check on the same PTY the steps will use, so a positive answer really
        # means the pipeline will not be asked for a password.
        self.open_pty()
        rc, _ = self.run_in_pty(["sudo", "-n", "true"], timeout=15)
        if rc == 0:
            self.start_pipeline()
        else:
            self.auth_input = ""
            self.auth_error = ""
            self.screen = "auth"

    def verify_password(self):
        if not self.auth_input:
            self.auth_error = "Password is empty."
            return
        self.auth_busy = True
        self.draw()
        if self.preview:
            time.sleep(0.3)
            self.auth_busy = False
            self.auth_input = ""
            self.sudo_password = "preview"
            self.start_pipeline()
            return

        password = self.auth_input
        # Authenticate on the shared PTY: sudo then caches the timestamp for
        # that terminal, which is exactly what the step processes use.
        rc, _ = self.run_in_pty(
            ["sudo", "-S", "-v"], password + "\n", timeout=25, eof=True
        )
        self.auth_busy = False
        self.auth_input = ""
        if rc == 0:
            # Kept in memory only as a fallback for a sudo prompt inside a step.
            self.sudo_password = password
            self.start_pipeline()
        else:
            self.auth_error = "Incorrect password. Try again."

    # ── pipeline ──────────────────────────────────────────────────────────────
    def build_steps(self):
        if self.action == "uninstall":
            return [Step("uninstall", "Remove Nebula", 1.0)]
        steps = []
        for step_id, label, weight in STEP_DEFS:
            step = Step(step_id, label, weight)
            if step_id == "sddm" and not self.sddm:
                step.status = "skipped"
            steps.append(step)
        return steps

    def start_pipeline(self):
        if not self.preview:
            save_prefs(self.sddm, self.wallpapers, self.sysupdate)
        self.steps = self.build_steps()
        self.current_idx = 0
        self.aborted = False
        self.log_lines.clear()
        self.log_history = []
        self.log_expanded = False
        self.log_scroll = 0
        self.screen = "progress"
        self.pipeline_started = time.monotonic()
        self.pipeline_elapsed = 0.0

        if self.preview:
            self.log_path = ""
        else:
            cache = os.path.join(xdg_cache_home(), "nebula-installer")
            try:
                os.makedirs(cache, exist_ok=True)
            except OSError:
                pass
            stamp = time.strftime("%Y%m%d-%H%M%S")
            self.log_path = os.path.join(cache, f"install-{stamp}.log")
            try:
                with open(self.log_path, "w", encoding="utf-8") as handle:
                    handle.write(f"Nebula installer — {time.ctime()}\n")
                    handle.write(
                        f"action={self.action} sddm={int(self.sddm)} "
                        f"wallpapers={self.wallpapers} sysupdate={int(self.sysupdate)}\n\n"
                    )
            except OSError:
                self.log_path = ""

        if self.preview:
            self.run_preview_pipeline()
            return

        self.run_pipeline()

    def run_pipeline(self):
        index = 0
        while index < len(self.steps):
            self.current_idx = index
            step = self.steps[index]
            if step.status == "skipped":
                index += 1
                continue
            result = self.run_step(step)
            if result == "retry":
                continue
            if result == "abort":
                self.aborted = True
                break
            if result == "ignore":
                step.status = "warn"
            else:
                step.status = "done"
                step.ratio = 1.0
            index += 1

        self.pipeline_elapsed = time.monotonic() - self.pipeline_started
        self.flush_pty_input()
        # Keep the PTY and its sudo timestamp until the app exits so the
        # "Reboot now" action does not need another password prompt.
        self.screen = "complete"
        self.complete_idx = 0
        self.draw()

    def run_step(self, step):
        step.status = "running"
        step.ratio = 0.0
        step.sub = ""
        self.current_step = step
        self.draw()

        env = os.environ.copy()
        env.update({
            "NEBULA_ACTION": self.action,
            "NEBULA_SDDM": "1" if self.sddm else "0",
            "NEBULA_WALLPAPERS": self.wallpapers,
            "NEBULA_SKIP_SYSUPDATE": "0" if self.sysupdate else "1",
            "NEBULA_PURGE": "1" if getattr(self, "purge", False) else "0",
            "NEBULA_INSTALLER_DIR": self.installer_dir,
            "NEBULA_REPO_DIR": self.installer_dir,
            "NEBULA_NONINTERACTIVE": "1",
            "NEBULA_LOG_FILE": self.log_path,
            "TERM": "xterm-256color",
            "LC_ALL": "C",
            "LANG": "C",
            "PYTHONUNBUFFERED": "1",
            "COLUMNS": str(self.cols),
            "LINES": str(max(10, self.rows - 2)),
        })

        runner = os.path.join(self.installer_dir, "install", "modules", "runner.sh")
        self.open_pty()
        master = self.master
        # Keep the authorization for this terminal alive without prompting.
        self.refresh_sudo()
        self.drain_pty(0)
        self.flush_pty_input()
        try:
            proc = subprocess.Popen(
                ["bash", runner, step.id],
                stdin=self.slave,
                stdout=self.slave,
                stderr=self.slave,
                env=env,
                close_fds=True,
                preexec_fn=_child_setup,
            )
        except OSError:
            step.status = "fail"
            return "abort"

        partial = ""
        aborted = False

        try:
            while True:
                self.tick_spinner()
                if proc.poll() is not None:
                    break
                ready, _, _ = select.select([master], [], [], 0.08)
                if master in ready:
                    try:
                        chunk = os.read(master, 8192)
                    except OSError:
                        chunk = b""
                    if chunk:
                        partial = self.consume_output(chunk, step, partial, master)
                key = self.term.read_key(timeout=0.0)
                if key is not None:
                    if self.handle_progress_key(key, master):
                        aborted = True
                        try:
                            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
                        except OSError:
                            proc.terminate()
                        break
                self.draw()

            # Drain the rest.
            while True:
                try:
                    chunk = os.read(master, 8192)
                except OSError:
                    break
                if not chunk:
                    break
                partial = self.consume_output(chunk, step, partial, master)
            if partial:
                self.append_log(strip_ansi(partial))
                partial = ""
        finally:
            self.flush_pty_input()

        rc = proc.wait()
        if aborted:
            return "abort"
        if rc == 0:
            return "done"
        step.status = "fail"
        return self.handle_failure(step)

    def consume_output(self, chunk, step, partial, master):
        text = chunk.decode("utf-8", errors="replace")
        text = partial + text
        text = text.replace("\r\n", "\n")
        # Keep a trailing partial line for the next read.
        if not text.endswith("\n"):
            cut = text.rfind("\n")
            if cut == -1:
                partial = text
                text = ""
            else:
                partial = text[cut + 1:]
                text = text[:cut + 1]
        else:
            partial = ""
        # Progress bars redraw in place with bare carriage returns; keep only
        # the latest visible state so redraws do not spam the log.
        if "\r" in partial:
            partial = partial.rsplit("\r", 1)[-1]

        for line in text.split("\n"):
            if not line:
                continue
            if "\r" in line:
                line = line.rsplit("\r", 1)[-1]
            match = PROGRESS_RE.search(strip_ansi(line))
            if match:
                done = int(match.group(1))
                total = max(1, int(match.group(2)))
                step.ratio = max(0.0, min(1.0, done / total))
                step.sub = f"{done}/{total}"
                continue
            clean = strip_ansi(line).rstrip()
            if clean:
                self.append_log(clean)

        low = strip_ansi(partial).lower()
        if self.sudo_password and ("password for" in low or low.endswith("password:")):
            try:
                os.write(master, (self.sudo_password + "\n").encode())
                partial = ""
            except OSError:
                pass
        return partial

    def append_log(self, line):
        line = sanitize_log_text(line)
        for segment in line.split("\n"):
            segment = segment.rstrip()
            if not segment:
                continue
            self.log_history.append(segment)
            if len(self.log_history) > 2000:
                self.log_history = self.log_history[-2000:]
            self.log_lines.append(segment)
        if self.log_path:
            try:
                with open(self.log_path, "a", encoding="utf-8") as handle:
                    handle.write(line + "\n")
            except OSError:
                pass

    def handle_progress_key(self, key, master):
        if key in ("q", "Q", "CTRL_C"):
            now = time.monotonic()
            if now <= self.abort_armed_until:
                return True
            self.abort_armed_until = now + 3.0
            self.append_log("! Press q again to abort the installation.")
            return False
        if key in ("l", "L"):
            self.log_expanded = not self.log_expanded
            self.log_scroll = 0
        elif key in ("f", "F"):
            self.log_scroll = 0
        elif self.log_expanded and key in ("UP", "k", "K"):
            self.log_scroll += 1
        elif self.log_expanded and key in ("DOWN", "j", "J"):
            self.log_scroll = max(0, self.log_scroll - 1)
        elif self.log_expanded and key == "PGUP":
            self.log_scroll += 8
        elif self.log_expanded and key == "PGDN":
            self.log_scroll = max(0, self.log_scroll - 8)
        return False

    def handle_failure(self, step):
        self.append_log("")
        self.append_log(f"✗ {step.label} failed.")
        self.append_log("  r  retry this step")
        self.append_log("  i  ignore it and continue")
        self.append_log("  e  stop the installation")
        self.append_log("  l  open the full log")
        while True:
            self.draw()
            key = self.term.read_key(timeout=0.2)
            if key is None:
                continue
            if key in ("r", "R", "ENTER"):
                step.status = "pending"
                return "retry"
            if key in ("i", "I"):
                return "ignore"
            if key in ("e", "E", "q", "Q", "ESC", "CTRL_C"):
                return "abort"
            if key in ("l", "L"):
                self.log_expanded = not self.log_expanded
                self.log_scroll = 0
            elif self.log_expanded and key in ("UP", "k", "K"):
                self.log_scroll += 1
            elif self.log_expanded and key in ("DOWN", "j", "J"):
                self.log_scroll = max(0, self.log_scroll - 1)

    # ── preview ───────────────────────────────────────────────────────────────
    def run_preview_pipeline(self):
        messages = {
            "prepare": ["sudo pacman -Syu", "installing base tools", "yay-bin ready"],
            "source": ["cloning github.com/mora1ss/Nebula", "checking out master"],
            "packages": ["resolving dependencies", "installing 64 packages", "optional packages"],
            "aur": ["grimblast-git", "cliphist", "matugen-bin", "material symbols"],
            "ski": ["downloading Ski 0.9.4", "installing desktop entry"],
            "defaults": ["swayimg", "zed"],
            "fonts": ["Rubik", "Titan One", "Google Sans Flex", "Literata"],
            "venv": ["uv venv", "materialyoucolor", "Pillow", "skia-pathops"],
            "plugins": ["WfRecorder", "Nebula"],
            "nebula": ["building launcher", "installing /usr/local/bin/nebula"],
            "wallpapers": ["fetching shell-wallpapers", "copying images"],
            "sddm": ["installing theme", "enabling sddm.service"],
            "services": ["pipewire", "NetworkManager", "bluetooth"],
            "groups": ["video", "input"],
            "shell_env": ["~/.bashrc", "~/.zshrc", "~/.profile"],
            "matugen": ["templates", "music_config.toml"],
            "hyprland": ["hyprland.lua", "nebula/"],
            "terminal": ["kitty", "Starship", "fastfetch"],
            "icons": ["Papirus-Dark"],
            "finalize": ["done"],
        }
        for idx, step in enumerate(self.steps):
            self.current_idx = idx
            if step.status == "skipped":
                continue
            step.status = "running"
            events = messages.get(step.id, ["working"])
            for event_idx, event in enumerate(events):
                step.ratio = (event_idx + 1) / len(events)
                step.sub = event
                self.append_log(f"[{step.id}] {event}")
                self.draw()
                time.sleep(0.12)
                key = self.term.read_key(timeout=0.0)
                if key in ("q", "Q", "CTRL_C"):
                    self.aborted = True
                    self.pipeline_elapsed = time.monotonic() - self.pipeline_started
                    self.screen = "complete"
                    return
                if key in ("l", "L"):
                    self.log_expanded = not self.log_expanded
            step.status = "done"
            step.ratio = 1.0
        self.pipeline_elapsed = time.monotonic() - self.pipeline_started
        self.screen = "complete"
        self.complete_idx = 0
        self.draw()


def main():
    parser = argparse.ArgumentParser(description="Nebula installer TUI")
    parser.add_argument("--installer-dir", default="", help="root of the Nebula installer checkout")
    parser.add_argument("--preview", action="store_true", help="simulate the install without changing the system")
    args = parser.parse_args()

    installer_dir = args.installer_dir or os.environ.get("NEBULA_INSTALLER_DIR") or os.path.dirname(
        os.path.dirname(os.path.abspath(__file__))
    )
    if not os.path.isfile(os.path.join(installer_dir, "install", "modules", "runner.sh")):
        print("nebula-installer: could not find install/modules/runner.sh", file=sys.stderr)
        return 2
    try:
        app = App(installer_dir, preview=args.preview)
    except RuntimeError:
        print("nebula-installer: this interface needs an interactive terminal.", file=sys.stderr)
        print("Run it from a terminal, or use `install/install.sh --no-tui` for the plain installer.", file=sys.stderr)
        return 2
    try:
        app.run()
    except KeyboardInterrupt:
        pass
    finally:
        app.close_pty()
    return 0


if __name__ == "__main__":
    sys.exit(main())
