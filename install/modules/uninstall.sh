#!/usr/bin/env bash
# Uninstall — remove Nebula from the session, optionally purging its files.

step_uninstall() {
    step_banner "Uninstalling Nebula"

    local args=(uninstall --yes)
    [[ "$NEBULA_PURGE" == "1" ]] && args+=(--purge)

    local runner=""
    if [[ -x "$INSTALL_DIR/bin/nebula" ]]; then
        runner="$INSTALL_DIR/bin/nebula"
    elif [[ -x "$LEGACY_DIR/bin/nebula" ]]; then
        runner="$LEGACY_DIR/bin/nebula"
    elif [[ -x "$NEBULA_INSTALLER_DIR/bin/nebula" ]]; then
        runner="$NEBULA_INSTALLER_DIR/bin/nebula"
    fi

    [[ -n "$runner" ]] || die "Could not find the nebula command to uninstall."

    NEBULA_VENV="$VENV_DIR" "$runner" "${args[@]}"
    ok "Uninstall finished."
}
