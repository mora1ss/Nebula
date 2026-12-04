#!/usr/bin/env bash
# Step 2 — deploy or update the Nebula source tree.

step_source() {
    step_banner "Nebula source"

    if legacy_install; then
        info "Nebula now lives in $INSTALL_DIR so other Quickshell configs can sit beside it."
        "$LEGACY_DIR/bin/nebula" stop >/dev/null 2>&1 && info "Stopped the running shell so its folder can move"
        local move_tmp="$XDG_CONFIG_HOME/.quickshell-nebula-move.$$"
        mv "$LEGACY_DIR" "$move_tmp" && mkdir -p "$LEGACY_DIR" && mv "$move_tmp" "$INSTALL_DIR" \
            || die "Could not move $LEGACY_DIR to $INSTALL_DIR"
        ok "Moved $LEGACY_DIR → $INSTALL_DIR"
    fi

    if [[ -d "$INSTALL_DIR/.git" ]]; then
        if [[ "$NEBULA_ACTION" == "reinstall" ]]; then
            info "Keeping the installed source tree (reinstall)."
            ok "Source: $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
            return 0
        fi

        info "Updating $INSTALL_DIR…"
        git -C "$INSTALL_DIR" fetch --quiet \
            || die "Could not fetch updates for $INSTALL_DIR. Check your connection and retry."

        local branch=""
        branch="$(git -C "$INSTALL_DIR" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)"
        if [[ -n "$branch" ]]; then
            if ! git -C "$INSTALL_DIR" merge --ff-only "@{u}" >/dev/null; then
                die "Local changes in $INSTALL_DIR block the update. Commit or stash them, then retry (or choose Reinstall)."
            fi
        else
            if ! git -C "$INSTALL_DIR" merge --ff-only origin/master >/dev/null; then
                die "Local changes in $INSTALL_DIR block the update. Commit or stash them, then retry (or choose Reinstall)."
            fi
        fi
        ok "Updated to $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
        return 0
    fi

    if [[ -d "$INSTALL_DIR" ]]; then
        die "$INSTALL_DIR exists but is not a git checkout. Move or delete it, then retry."
    fi

    info "Cloning Nebula into $INSTALL_DIR…"
    git clone "$REPO_URL" "$INSTALL_DIR"
    ok "Cloned $(git -C "$INSTALL_DIR" log -1 --format='%h  %cd' --date=format:'%Y-%m-%d %H:%M')"
}
