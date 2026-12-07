<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo/nebula-dark.svg">
    <img src="assets/logo/nebula-light.svg" alt="Nebula logo" width="96">
  </picture>

  <h1>Nebula</h1>

  <p>A Material You desktop shell for Hyprland, built with <a href="https://quickshell.outfoxxed.me">Quickshell</a>.</p>

  <br>

  <img src="assets/showcase/desktop.png" alt="Nebula on Hyprland: top bar and desktop widgets over a white wallpaper" width="850">
</div>

## Previews

| | |
|---|---|
| <a href="assets/showcase/dashboard.png"><img src="assets/showcase/dashboard.png" alt="Nebula dashboard"></a> | <a href="assets/showcase/power.png"><img src="assets/showcase/power.png" alt="Nebula power menu"></a> |
| <a href="assets/showcase/widgets.png"><img src="assets/showcase/widgets.png" alt="Nebula widgets"></a> | <a href="assets/showcase/desktop.jpg"><img src="assets/showcase/desktop.jpg" alt="Nebula desktop"></a> |

---

## Installation

Arch Linux and CachyOS are supported (other Arch derivatives may work, with no guarantee).

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/mora1ss/Nebula/master/install/install.sh)"
```

The installer clones into `~/.cache/nebula-installer`, installs `yay-bin` if no AUR helper is present, and opens an interactive TUI:

- **Package Overview** — inspect required, optional, and AUR packages with installed/missing filters and search.
- **SDDM login manager** — `Enabled` installs the Nebula theme and enables SDDM for the next boot; `Disabled` leaves your current display manager untouched.
- **Wallpaper pack** — `Full` copies all wallpapers; `3 random + default` copies three random images plus the fallback.
- **System update** — toggle whether to run `pacman -Syu` before installing.

Press **Install** (or **Update** / **Reinstall** when already installed) and enter `sudo` once. Existing Hyprland, kitty, Fastfetch, and Starship configs are backed up with a timestamp; existing `hyprland.lua` files are kept and only receive Nebula's `require` lines and `~/.config/hypr/nebula/` files.

For non-interactive runs, use `install/install.sh --no-tui` (add `--skip-sysupdate` to skip `pacman -Syu`).

> [!NOTE]
> **Displays**, **Windows**, **Keyboard & mouse**, and **Shortcuts** in Settings stay off until enabled under **Settings › Features**. Each writes to a Nebula-owned file in `~/.config/hypr/nebula/` or a marked block at the end of a file you choose. Re-running the installer overwrites files in `~/.config/hypr/nebula/`, so keep custom edits in your own file.

## Running & CLI

After logging back in, run the initial setup wizard:

```bash
nebula setup
```

Manage the shell and workflow from the terminal:

```bash
nebula start                          # or stop, restart
nebula setup                          # wallpaper, colours and apps, step by step
nebula wallpaper set ~/Pictures/Wallpapers/forest.png
nebula scheme set --mode light        # or --variant vibrant
nebula apps                           # which apps follow the palette
nebula doctor                         # check dependencies and environment
nebula uninstall                      # remove Nebula (--purge deletes settings too)
```

Run `nebula help` for all subcommands.

### App Theming

Palettes are written to `~/.cache/quickshell/colors.json` and can be applied to kitty, tmux, Starship, btop, Hyprland, GTK, Qt, Papirus folders, Firefox and Zen (via Pywalfox), Obsidian, Waybar, and nwg-dock using matugen-style templates in `~/.config/matugen/templates/`. Toggle targets via `nebula setup` or `nebula apps enable|disable <id>`; existing custom files are backed up as `<file>.bak` on first write.

## Features

| Area | Capabilities | Location |
|---|---|---|
| **Desktop & layout** | Edge-selectable bar/dock with drag-and-drop items and in-place undo; grid dashboards and desktop widgets; local & Wallhaven wallpaper browser | Bar, dock, dashboard, desktop, wallpaper selector |
| **Launcher & search** | App launch, math (`=`), shell commands (`>`), emojis (`:`), and open window switching (`w`) | Launcher |
| **Lock & session** | Seven animated lock screen layouts; integrated power, lock, and session controls | Lock screen, session / shutdown UI |
| **Everyday tools** | Notifications, clipboard history, screenshots/screen recording, and KDE Connect phone integration (files, links, clipboard, battery, notifications, calls) | Notifications, clipboard, screenshot tools, phone panel |
| **Theming** | Wallpaper-driven Material You palettes, CLI wallpaper/scheme controls, and app template sync | `nebula setup`, `nebula scheme`, `nebula wallpaper`, `nebula apps` |

<br><br><br>

<div align="center">
  <h3>Credits &amp; Acknowledgements</h3>
  <br>

  <a href="https://github.com/end-4"><img src="https://avatars.githubusercontent.com/u/97237370?v=4&s=48" width="48" height="48" alt="end-4"></a>
  <a href="https://github.com/soramanew"><img src="https://avatars.githubusercontent.com/u/61896496?v=4&s=48" width="48" height="48" alt="soramanew"></a>
  <a href="https://github.com/outfoxxed"><img src="https://avatars.githubusercontent.com/u/83010835?v=4&s=48" width="48" height="48" alt="outfoxxed"></a>

  <p>
    <a href="https://github.com/end-4">end_4</a> (inspiration, Quickshell patterns &amp; <a href="https://github.com/end-4/rounded-polygon-qmljs">rounded-polygon-qmljs</a>) ·
    <a href="https://github.com/soramanew">soramane</a> (design inspiration) ·
    <a href="https://github.com/outfoxxed">outfoxxed</a> (<a href="https://quickshell.outfoxxed.me">Quickshell</a>)
  </p>
</div>

<br><br>


## License

Copyright (C) 2026 mora1ss

Licensed under the [GNU GPL v3.0](LICENSE). Material shape geometry in `plugins/Nebula/shapes.cpp` is a C++ port of `rounded-polygon-qmljs` by end_4 under the [Apache License 2.0](modules/MatrialShapes/LICENSE).

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=mora1ss/Nebula&type=Date)](https://star-history.com/#mora1ss/Nebula&Date)
