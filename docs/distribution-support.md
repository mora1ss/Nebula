# Distribution support

Ninomae Shell has one shared implementation for all supported distributions: the same Quickshell shell,
Hyprland config, components, themes and visuals. Only package management, repositories and system
integration are distribution-specific.

Explicitly supported distributions:

| Distribution | Detection | Adapter |
|---|---|---|
| Fedora | `ID=fedora` in `/etc/os-release` | `setup/distro/fedora.sh` |
| CachyOS Linux | `ID=cachyos` in `/etc/os-release` | `setup/distro/cachyos.sh` |

Plain Arch Linux and other derivatives are **not** advertised as supported. `setup/distro/detect.sh` parses
`/etc/os-release` safely (without sourcing or evaluating it) and refuses unsupported systems with a clear
message before any lock, repository, package or system action. `--news` remains read-only and is allowed on
an unsupported distribution.

## Architecture

```
install.sh
  └─ setup/common.sh                 shared checklist, links, has_pkg
       ├─ setup/distro/detect.sh     os-release parsing + distro identification
       ├─ setup/packages.sh          central dependency manifest + lookup helpers
       ├─ setup/distro/api.sh        adapter interface + shared helpers
       └─ setup/distro/<adapter>.sh  Fedora / CachyOS implementation
            └─ setup/components/*   shared components calling adapter functions only
```

- **`setup/packages.sh`** is the single dependency manifest. Each row is
  `role|fedora|cachyos|scope|flags`:
  - `role` is the logical name used by installer code.
  - `fedora` / `cachyos` hold the package name(s); `-` means the role is not needed there.
  - `scope` is `base` (Packages component), `music` (optional YouTube Music component) or `runtime`
    (looked up by scripts in `config/quickshell`).
  - `flags` currently supports `arch-aur`: the package is optional on CachyOS when not present in official
    repositories.
- **`setup/distro/api.sh`** documents the adapter interface. Core code and shared components call wrapper
  functions (`has_pkg`, `missing_packages`, `ensure_repos`, `install_packages`, `distro_codecs_*`,
  `distro_install_package_role`, etc.) and do not call `dnf`, `rpm`, `pacman` or AUR helpers directly.
- **Runtime helpers** in `config/quickshell/Ninomae/scripts/lib/distro.sh` cover the few shell/QML scripts
  that need package queries or install hints (for example the video-wallpaper missing-package prompt and the
  drawer plugin rebuild helpers). They resolve package names from the same manifest where practical.

## Package policy

### Fedora

Preserves the original behaviour and options: Terra repository, COPR `lionheartp/Hyprland`, RPM Fusion,
codec swaps (`ffmpeg-free` → full `ffmpeg`, AMD/Intel VA-API drivers), hardware fixes, KWin greeter,
keyring PAM check, KDE portal removal, services, update/check/uninstall and all CLI flags. The Fedora
adapter owns the Fedora-only packages (`dnf5-plugins`, `terra-release`, `sddm-wayland-plasma`,
`intel-gpu-firmware`, `ddcutil`, `libva-intel-media-driver`) in addition to the shared manifest rows.

Fedora Workstation already ships `tuned-ppd`, which provides the same Power Profiles API as
`power-profiles-daemon` and conflicts with it. The installer keeps `tuned-ppd` when it is installed and
does not try to replace it. A system without either still gets `power-profiles-daemon`.

### CachyOS

Resolution order is strict:

1. Official Arch/CachyOS repositories (configured pacman sync repositories).
2. AUR only when a package is not available in those repositories **and** it is optional, **and** the user
   explicitly confirms interactively.

AUR rules:

- Never assume `paru` or `yay` exists; never install an AUR helper automatically.
- Never install an AUR package under `-y`, non-interactively or in `--dry-run`.
- Missing/unavailable optional packages are skipped with a warning and a manual command (for example
  `paru -S <package>` or instructions to install a helper yourself). They never block the shell, main
  packages or the run.
- If a helper is already installed and the user explicitly confirms, only that optional package may be
  fetched from the AUR.
- Official packages are preferred wherever available (for example `hyprland` + `uwsm` instead of
  `hyprland-uwsm`, `matugen`, `vesktop-bin`, `mpvpaper`, `pear-desktop` when present in the configured
  repositories).

CachyOS also uses the official `ffmpeg` (full codecs) and Mesa VA-API, and installs `intel-media-driver` for
Intel GPUs. `tesseract-data-eng` and `mpv` are installed in the same transaction as `tesseract` and
`mpvpaper`, so pacman does not stop to pick a `tessdata` or `libmpv.so` provider. It checks the configured pacman repositories, warns if `multilib` is needed for Steam but
disabled (without editing `/etc/pacman.conf`), uses KWin + `plasma-keyboard` for the SDDM greeter, and warns
about SDDM's keyring PAM configuration without editing PAM automatically.

## Boot splash safety

The boot splash is optional and **off by default** (`--boot` or `--only boot`; direct command
`sudo themes/boot/install-boot-theme.sh`).

- **Fedora:** the original Plymouth implementation is preserved (`plymouth-set-default-theme -R ninomae`).
- **CachyOS:** the script first detects and verifies, read-only, the bootloader and initramfs path:
  - Limine with `limine-mkinitcpio` hook (checks `limine-entry-tool` and the installed alpm hook script),
  - `mkinitcpio --allpresets` with Limine/GRUB/systemd-boot detection,
  - `limine-dracut`, or
  - `dracut --regenerate-all --force` with the corresponding bootloader.
  It also verifies Plymouth is installed and `plymouth` is present in mkinitcpio's `HOOKS` (or the dracut
  plymouth module exists). If any step cannot be identified safely, it aborts **before modifying anything**
  with manual instructions.
- Installed themes can be previewed without root via `themes/boot/install-boot-theme.sh --build DIR`.
- Real bootloader/initramfs/Plymouth changes were not run on the development host; they require a
  disposable VM test before release validation.

## Developer guide: adding another distribution

Do not fork the shell or duplicate QML/components. Add an adapter and manifest mappings instead:

1. **Detection:** update `setup/distro/detect.sh` to recognise the new distribution's `/etc/os-release`
   `ID` (and decide explicitly whether derivatives are supported or refused). Keep unsupported-distribution
   messages clear and list the supported distributions.
2. **Manifest:** extend `setup/packages.sh` with the new distribution column (or adapter mapping) and update
   `manifest_rows` / `manifest_packages_for_distro` / `manifest_role_packages` / `manifest_role_flags`.
   Map every `base`, `music` and `runtime` role; use `-` where a package is unnecessary. Add a flag if the
   distribution needs an optional non-official repository, documenting its policy (the CachyOS `arch-aur`
   flag is the reference).
3. **Adapter:** create `setup/distro/<adapter>.sh` implementing the interface documented at the top of
   `setup/distro/api.sh`: banner/prerequisite hooks, `distro_has_pkg`, `missing_packages`, `ensure_repos`,
   `install_packages`, quickshell migration, hardware fixes, greeter/keyring/portal hooks, optional package
   offer/note, codec functions, plugin build deps, package-role installer and summary labels. Call the
   package manager only from this adapter (and the small runtime helper where strictly needed).
4. **Assets/integration if needed:** add logos or theme conditionals in `themes/sddm/install-theme.sh` and
   `themes/boot/install-boot-theme.sh` rather than creating a separate theme tree. Keep distro-specific
   system integration guarded and read-only/verified before modification.
5. **Tests:** add `/etc/os-release` fixtures in `setup/test.sh`, a package-manager stub, dry-run and package
   resolution checks, unsupported-distribution checks, and policy tests (e.g. AUR confirmation/no-install
   rules). Run `bash -n`, `setup/check.sh` and the installer tests; test real system changes only in a VM.
6. **Docs/CI:** update README and this file; keep shared CI running static checks and mocked tests. Never
   claim a feature is fully verified from code inspection alone.

## Preserved authorship references

Operational repository links point to `mora1ss/Ninomae-Shell` (clone/update URLs, issues, docs and metadata).
Original authorship and third-party provenance are intentionally preserved, for example:

- `themes/sddm/Ninomae/metadata.desktop` — `Author=Doctoena`
- `config/fastfetch/config.jsonc` — `// By Doctoena`
- third-party schema/attribution URLs and notices (for example the Millennium plugin schema and bundle
  NOTICE files) remain unchanged.

These are attribution/provenance references, not operational links to the previous repository.
