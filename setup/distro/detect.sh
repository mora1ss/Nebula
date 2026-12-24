# shellcheck shell=bash
# shellcheck disable=SC2034 # this module sets DISTRO_* state globals consumed by api.sh/adapters/core
# Distribution detection from /etc/os-release. Supported explicitly: Fedora and CachyOS.
# Other distributions (including plain Arch Linux and derivatives) are detected and refused clearly
# before any installer action. The adapter name is kept separate from the family so a future
# distribution can add its own setup/distro/<adapter>.sh without changing the core.

# Parses os-release without eval: KEY=VALUE, comments, single/double quotes and the usual escapes.
distro_os_release_parse() {
    local file=${1:-${NINOMAE_OS_RELEASE:-/etc/os-release}} line key val
    DISTRO_ID="" DISTRO_LIKE="" DISTRO_NAME="" DISTRO_PRETTY_NAME=""
    DISTRO_VERSION_ID="" DISTRO_VERSION=""
    [[ -r $file ]] || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] || continue
        key=${BASH_REMATCH[1]} val=${BASH_REMATCH[2]}
        if [[ $val == \"*\" && ${#val} -ge 2 ]]; then
            val=${val:1:${#val}-2}
            val=${val//\\\"/\"} val=${val//\\\\/\\}
        elif [[ $val == \'*\' && ${#val} -ge 2 ]]; then
            val=${val:1:${#val}-2}
        fi
        case $key in
            ID) DISTRO_ID=${val,,} ;;
            ID_LIKE) DISTRO_LIKE=${val,,} ;;
            NAME) DISTRO_NAME=$val ;;
            PRETTY_NAME) DISTRO_PRETTY_NAME=$val ;;
            VERSION_ID) DISTRO_VERSION_ID=$val ;;
            VERSION) DISTRO_VERSION=$val ;;
        esac
    done <"$file"
    [[ -n $DISTRO_ID ]]
}

# Populates DISTRO_* and DISTRO_SUPPORTED / DISTRO_ADAPTER / DISTRO_FAMILY / DISTRO_UNSUPPORTED_MSG.
# Returns 0 when the distribution is supported, 1 otherwise (the caller decides how to report it).
distro_identify() {
    local file=${NINOMAE_OS_RELEASE:-/etc/os-release} label name
    DISTRO_SUPPORTED=0 DISTRO_FAMILY="" DISTRO_ADAPTER="" DISTRO_UNSUPPORTED_MSG=""
    if ! distro_os_release_parse "$file"; then
        DISTRO_UNSUPPORTED_MSG="Could not read $file (or it has no ID= line). Supported: Fedora and CachyOS."
        return 1
    fi
    DISTRO_PRETTY=${DISTRO_PRETTY_NAME:-${DISTRO_NAME:-$DISTRO_ID}}
    label=$DISTRO_PRETTY
    case $DISTRO_ID in
        fedora)
            DISTRO_SUPPORTED=1 DISTRO_FAMILY=fedora DISTRO_ADAPTER=fedora
            ;;
        cachyos)
            # CachyOS is Arch-based but has its own adapter and support status: Arch itself isn't announced yet.
            DISTRO_SUPPORTED=1 DISTRO_FAMILY=arch DISTRO_ADAPTER=cachyos
            ;;
        arch)
            DISTRO_FAMILY=arch
            DISTRO_UNSUPPORTED_MSG="Arch Linux is not supported by this installer yet. Supported distributions: Fedora and CachyOS."
            ;;
        *)
            case " ${DISTRO_LIKE:-} " in
                *" fedora "*) DISTRO_FAMILY=fedora ;;
                *" arch "*) DISTRO_FAMILY=arch ;;
                *) DISTRO_FAMILY=unknown ;;
            esac
            if [[ $DISTRO_FAMILY != unknown ]]; then
                DISTRO_UNSUPPORTED_MSG="$label is not supported by this installer yet (${DISTRO_FAMILY}-based derivative). Supported distributions: Fedora and CachyOS."
            else
                name=${DISTRO_NAME:-$DISTRO_ID}
                DISTRO_UNSUPPORTED_MSG="$name is not supported by this installer. Supported distributions: Fedora and CachyOS."
            fi
            ;;
    esac
    (( DISTRO_SUPPORTED ))
}

# Human-readable distribution label for the banner. Adapters may override distro_banner_info.
distro_display_name() {
    printf '%s' "${DISTRO_PRETTY:-${DISTRO_PRETTY_NAME:-${DISTRO_NAME:-${DISTRO_ID:-Unknown}}}}"
}
