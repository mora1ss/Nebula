# shellcheck shell=bash
# Runtime distribution helpers for the shell's scripts (Fedora and CachyOS). The installer's full adapter
# layer lives in setup/distro/; these small helpers only cover package queries/install hints at runtime.

NINOMAE_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
NINOMAE_REPO_ROOT="$(cd -- "$NINOMAE_SCRIPT_DIR/../../../../.." && pwd)"

ninomae_os_release_file() { printf '%s' "${NINOMAE_OS_RELEASE:-/etc/os-release}"; }

# Lowercase ID from /etc/os-release (safe parser: no eval/sourcing).
ninomae_distro_id() {
    local file; file=$(ninomae_os_release_file)
    [[ -r $file ]] || return 1
    sed -n 's/^[[:space:]]*ID=["'"'"']\{0,1\}\([^"'"'"']*\)["'"'"']\{0,1\}[[:space:]]*$/\1/p' "$file" | head -n1 | tr '[:upper:]' '[:lower:]'
}

ninomae_pkg_manager() {
    case $(ninomae_distro_id) in
        fedora) printf 'dnf' ;;
        cachyos) printf 'pacman' ;;
        *) return 1 ;;
    esac
}

# The package names for one or more roles in setup/packages.sh for this distribution.
ninomae_role_packages() {
    local manifest="$NINOMAE_REPO_ROOT/setup/packages.sh" distro
    [[ -r $manifest ]] || return 1
    distro=$(ninomae_distro_id) || return 1
    case $distro in fedora|cachyos) ;; *) return 1 ;; esac
    # shellcheck source=/dev/null
    source "$manifest"
    local role
    for role in "$@"; do
        manifest_role_packages "$distro" "$role"
    done
}

ninomae_pkg_installed() {
    case $(ninomae_distro_id) in
        fedora) rpm -q "$1" >/dev/null 2>&1 ;;
        cachyos) pacman -T "$1" >/dev/null 2>&1 ;;
        *) return 1 ;;
    esac
}

# Command line (for hints / a terminal) that installs the given package names.
ninomae_pkg_install_command() {
    local distro prefix
    distro=$(ninomae_distro_id) || return 1
    case $distro in
        fedora) prefix='sudo dnf install' ;;
        cachyos) prefix='sudo pacman -S --needed' ;;
        *) return 1 ;;
    esac
    printf '%s' "$prefix"
    local p
    for p in "$@"; do printf ' %q' "$p"; done
}

# Command line that installs all packages for the given manifest roles.
ninomae_roles_install_command() {
    local -a pkgs=()
    mapfile -t pkgs < <(ninomae_role_packages "$@")
    (( ${#pkgs[@]} )) || return 1
    ninomae_pkg_install_command "${pkgs[@]}"
}

# Runs the package install for this distribution (used by small setup scripts).
ninomae_pkg_install() {
    case $(ninomae_distro_id) in
        fedora) sudo dnf install -y "$@" ;;
        cachyos) sudo pacman -S --needed --noconfirm "$@" ;;
        *) printf 'Unsupported distribution for package install: %s\n' "$(ninomae_distro_id 2>/dev/null || echo unknown)" >&2; return 1 ;;
    esac
}

# Qt package versions that make the compiled drawer plugin stale (matches ensure-built.sh's stamp).
ninomae_qt_build_stamp() {
    local -a pkgs=()
    mapfile -t pkgs < <(ninomae_role_packages plugin-stamp-qtbase plugin-stamp-qtdeclarative \
        plugin-stamp-shadertools plugin-stamp-private)
    case $(ninomae_distro_id) in
        fedora) rpm -q "${pkgs[@]}" 2>&1 || true ;;
        cachyos) pacman -Q "${pkgs[@]}" 2>&1 || true ;;
        *) return 1 ;;
    esac
}

ninomae_plugin_build_deps_ok() {
    local -a pkgs=()
    local p
    mapfile -t pkgs < <(ninomae_role_packages plugin-build-qtbase plugin-build-qtdeclarative plugin-build-shadertools)
    (( ${#pkgs[@]} )) || return 1
    for p in "${pkgs[@]}"; do ninomae_pkg_installed "$p" || return 1; done
    return 0
}
