<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo/nebula-dark.svg">
  <img src="assets/logo/nebula-light.svg" alt="Nebula logo" width="96">
</picture>

# Nebula

A Material You desktop shell for Hyprland, built with [Quickshell](https://quickshell.outfoxxed.me).

[![Stars](https://img.shields.io/github/stars/mora1ss/Nebula?style=flat-square&color=9ed49d&labelColor=1a1c19)](https://github.com/mora1ss/Nebula/stargazers)
[![License](https://img.shields.io/badge/license-GPL%20v3-9ed49d?style=flat-square&labelColor=1a1c19)](LICENSE)

[Install](#installation) · [Command line](#command-line)

<br>

<img src="assets/showcase/desktop.jpg" alt="Nebula on Hyprland: the top bar and desktop widgets for a clock, system load, the moon, the weather and the music player, over a green willow wallpaper" width="100%">

</div>

<details open>
<summary><h2>Showcase</h2></summary>

<table>
  <tr>
    <td width="33%"><a href="assets/showcase/dashboard.png"><img src="assets/showcase/dashboard.png" alt="Nebula dashboard"></a></td>
    <td width="33%"><a href="assets/showcase/power.png"><img src="assets/showcase/power.png" alt="Nebula power menu"></a></td>
    <td width="33%"><a href="assets/showcase/widgets.png"><img src="assets/showcase/widgets.png" alt="Nebula widgets"></a></td>
  </tr>
</table>

</details>
<details>
<summary><h2>Installation</h2></summary>

> **Important**
> Nebula needs **Hyprland 0.56 or newer with a Lua config** (`~/.config/hypr/hyprland.lua`).
> The classic `hyprland.conf` format is not supported: the shell sends Hyprland its
> commands in Lua, which a `.conf` setup rejects. The installer's `hyprland.lua` is
> built from Hyprland's own defaults, so a `.conf` user starts from a working Lua config.

Arch Linux and CachyOS might work on other Arch derivatives, but there’s no guarantee.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install.sh)"
```

The installer clones itself into `~/.cache/nebula-installer`, makes sure an AUR helper
is available (`yay-bin` is installed when none is found), then opens an interactive TUI:

- **Package Overview** — inspect required, optional and AUR packages, with installed/missing tabs and search.
- **SDDM login manager** — `Enabled` installs the Nebula theme and enables SDDM for the next boot; `Disabled` leaves SDDM and your current display manager untouched.
- **Wallpaper pack** — `Full` copies every wallpaper, while `3 random + default` copies three random images plus the fallback.
- **System update** — choose whether to run `pacman -Syu` before installing.

Press **Install** (or **Update**/**Reinstall** when Nebula is already present), enter your
sudo password once, and the installer runs its steps with live output. Existing Hyprland,
kitty, Fastfetch and Starship configs are backed up automatically with a timestamp;
existing `hyprland.lua` files are kept and only get Nebula's `require` lines and
`~/.config/hypr/nebula/` files.

For a plain, non-interactive run use `install.sh --no-tui` (add `--skip-sysupdate` to skip
the system update).

> **Note**
> The Displays, Windows, Keyboard & mouse and Shortcuts pages in Settings are off until you
> turn them on in **Settings › Features**. Each one saves either to a file Nebula owns in
> `~/.config/hypr/nebula/`, or into a marked block at the end of a file of yours that you
> pick. Nebula never rewrites anything outside that block.

After installing, log in again and run:

```bash
nebula setup
```

`nebula setup` walks you through wallpaper, colours, and which apps follow them. Running the installer again replaces the files in `~/.config/hypr/nebula/` that it ships, so keep your own changes in a file of your own.

</details>
<details>
<summary><h2>What's inside</h2></summary>

### Desktop & layout

| Feature | What it does | Where |
|---|---|---|
| **Editable bar and dock** | Place the bar or dock on any screen edge, drag items around, and undo changes in place | Bar / dock |
| **Dashboard and desktop widgets** | Build your own layouts on grids with the widgets you want | Dashboard, desktop |
| **Wallpaper browser** | Browse local wallpapers and search Wallhaven from inside the shell | Wallpaper selector |

### Launcher & search

| Feature | What it does | Where |
|---|---|---|
| **App launcher** | Launch apps, do maths with `=`, run shell commands with `>`, pick emoji with `:`, and switch open windows with `w` | Launcher |

### Lock screen & session

| Feature | What it does | Where |
|---|---|---|
| **Animated lock screen** | Lock your session with seven animated layouts | Lock screen |
| **Session controls** | Power, lock and session actions integrated into the shell | Session / shutdown UI |

### Everyday tools

| Feature | What it does | Where |
|---|---|---|
| **Notifications and clipboard** | Keep track of notifications and clipboard history without leaving the desktop | Notifications, clipboard |
| **Screenshots and recording** | Capture screenshots and screen recordings from the shell | Screenshot tools |
| **Phone integration** | Connect your phone over KDE Connect for files, links, clipboard, battery, notifications and calls | Phone panel / bar items |

### Theming & personalization

| Feature | What it does | Where |
|---|---|---|
| **Material You colours** | Generate a shell palette from your wallpaper | `nebula setup`, `nebula scheme` |
| **App theming** | Optionally write the palette into supported apps with matugen-style templates | `nebula apps`, `nebula setup` |
| **Wallpaper-driven workflow** | Set or randomize wallpapers and recolour the shell from the CLI | `nebula wallpaper`, `nebula scheme` |

</details>
<details>
<summary><h2>Command line</h2></summary>

The shell does its background work through one command, and you can use it too:

```bash
nebula start                          # or stop, restart
nebula setup                          # wallpaper, colours and apps, step by step
nebula wallpaper set ~/Pictures/Wallpapers/forest.png
nebula scheme set --mode light        # or --variant vibrant
nebula apps                           # which apps follow the palette
nebula doctor                         # anything missing?
nebula uninstall                      # take Nebula out again (--purge deletes settings too)
```

`nebula help` lists everything else.

### Theming other apps

The palette is always written to `~/.cache/quickshell/colors.json`. Nebula can also
write it into kitty, tmux, Starship, btop, Hyprland, GTK, Qt, Papirus folders, Firefox and Zen
(through Pywalfox), Obsidian, Waybar and nwg-dock, using matugen-style templates in
`~/.config/matugen/templates/`. Pick the apps in `nebula setup` or with
`nebula apps enable|disable <id>`. If a file is one you wrote yourself, Nebula keeps
it as `<file>.bak` before replacing it the first time.

</details>

## Credits

[end_4](https://github.com/end-4) for inspiration, Quickshell patterns and
[rounded-polygon-qmljs](https://github.com/end-4/rounded-polygon-qmljs) ·
[soramane](https://github.com/soramanew) for design inspiration ·
[outfoxxed](https://outfoxxed.me/) for [Quickshell](https://quickshell.outfoxxed.me)

## License

[GNU GPL v3.0](LICENSE) · © 2026 mora1ss

The material shape geometry in `plugins/Nebula/shapes.cpp` is a C++ port of
rounded-polygon-qmljs by end_4, used under its original
[Apache License 2.0](modules/MatrialShapes/LICENSE).

## Star history

[![Star History Chart](https://api.star-history.com/svg?repos=mora1ss/Nebula&type=Date)](https://star-history.com/#mora1ss/Nebula&Date)
