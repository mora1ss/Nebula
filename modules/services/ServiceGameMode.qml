pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.modules.settings

// Game mode — one runtime flag the rest of the shell reads to get out of the
// way while a game is running. Toggled from the Appearance settings page; the
// settings panel has its own `quickshell:settingOpen` shortcut, so it stays
// reachable once the bar is hidden.
//
// Deliberately NOT persisted: if the shell restarts mid-game you come back to
// a normal desktop rather than an invisible one with no obvious way out.
Singleton {
    id: root

    property bool active: false

    // Which sub-effects are enabled, from settings
    readonly property bool optHideWidgets: SettingsConfig.gameMode?.hideWidgets ?? true
    readonly property bool optDnd:         SettingsConfig.gameMode?.dnd         ?? true
    readonly property bool optHyprPerf:    SettingsConfig.gameMode?.hyprPerf    ?? true

    // What consumers actually bind to
    readonly property bool hideBar:     false
    readonly property bool hideWidgets: active && optHideWidgets
    readonly property bool dndActive:   active && optDnd

    // Toast text — flipped on every transition, consumed by GameModeToast
    property bool toastVisible: false
    property string toastText: ""

    function toggle() { root.active = !root.active }
    function enable()  { root.active = true }
    function disable() { root.active = false }

    // ── Hyprland perf tweaks ────────────────────────────────────────────
    // Applying is a one-liner. Reverting is the hard part: we never knew the
    // user's original blur/animation values, so instead of snapshotting them
    // we `hyprctl reload`, which re-reads hyprland.conf and restores exactly
    // what they configured.
    function _applyHyprPerf() {
        Quickshell.execDetached(["hyprctl", "eval",
            "hl.config({ decoration = { blur = { enabled = false }, shadow = { enabled = false } }," +
            " animations = { enabled = false } })"])
    }

    function _revertHyprPerf() {
        Quickshell.execDetached(["hyprctl", "reload"])
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.active && root.optHyprPerf)
                root._applyHyprPerf()
        }
    }

    onActiveChanged: {
        if (root.active) {
            if (root.optHyprPerf) root._applyHyprPerf()
        } else {
            if (root.optHyprPerf) root._revertHyprPerf()
        }

        root.toastText = root.active ? I18n.t("ui.services.game.on", "Game Mode On")
                                     : I18n.t("ui.services.game.off", "Game Mode Off")
        root.toastVisible = true
        toastTimer.restart()
    }

    Timer {
        id: toastTimer
        interval: 1500
        repeat: false
        onTriggered: root.toastVisible = false
    }

    GlobalShortcut {
        name: "gameModeToggle"
        description: I18n.t("services.service_game_mode.description_toggle_game_mode", "Toggle game mode")
        onPressed: root.toggle()
    }

    IpcHandler {
        target: "gamemode"
        function toggle(): void { root.toggle() }
        function on(): void { root.enable() }
        function off(): void { root.disable() }
    }
}
