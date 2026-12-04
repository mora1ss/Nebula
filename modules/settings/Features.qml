pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.settings

Singleton {
    id: root

    // Group ids stay stable (they are used for filtering); only the label is
    // translated, so switching language never breaks comparisons.
    readonly property var groupLabels: ({
        "Connect": I18n.t("ui.features.groups.connect", "Connect"),
        "Information": I18n.t("ui.features.groups.information", "Information"),
        "Reading and sound": I18n.t("ui.features.groups.reading_sound", "Reading and sound"),
        "Hyprland": I18n.t("ui.features.groups.hyprland", "Hyprland"),
        "Desktop": I18n.t("ui.features.groups.desktop", "Desktop")
    })

    function groupLabel(id) {
        return root.groupLabels[id] ?? id
    }

    readonly property var list: [
        { id: "phone", name: I18n.t("ui.features.names.phone", "Phone"), icon: "smartphone", group: "Connect", fresh: false,
          description: I18n.t("settings_core.features.description_notifications_calls_files_and_battery_fr", "Notifications, calls, files and battery from your phone over KDE Connect"),
          tool: "kdeconnect-cli", pkg: "kdeconnect",
          bar: ["phoneStatus", "phoneNotifs", "phoneCall"], widgets: ["showPhone"] },
        { id: "clipboard", name: I18n.t("ui.features.names.clipboard", "Clipboard history"), icon: "content_paste", group: "Connect", fresh: true,
          description: I18n.t("settings_core.features.description_keeps_what_you_copy_so_you_can_paste_it", "Keeps what you copy so you can paste it again later"),
          tool: "cliphist", pkg: "cliphist", bar: ["clipboard"], widgets: [] },
        { id: "wiz", name: I18n.t("ui.features.names.wiz", "Smart light"), icon: "lightbulb", group: "Connect", fresh: false,
          description: I18n.t("settings_core.features.description_controls_a_wiz_bulb_on_your_network_and", "Controls a WiZ bulb on your network and can follow your music"),
          bar: ["wiz"], widgets: [] },
        { id: "kindle", name: I18n.t("ui.features.names.kindle", "Kindle dashboard"), icon: "tablet", group: "Connect", fresh: false,
          description: I18n.t("settings_core.features.description_serves_an_e_ink_dashboard_page_to_a_jail", "Serves an e-ink dashboard page to a jailbroken Kindle"),
          bar: ["kindle"], widgets: [] },

        { id: "weather", name: I18n.t("ui.features.names.weather", "Weather"), icon: "partly_cloudy_day", group: "Information", fresh: true,
          description: I18n.t("settings_core.features.description_forecast_in_the_bar_on_the_lock_screen_a", "Forecast in the bar, on the lock screen and in weather widgets"),
          bar: ["weather", "sun"],
          widgets: ["showWeatherHourly", "showSunArc", "showWeatherPoster", "showWeatherHours",
                    "showWeatherDayClock", "showWeatherWind",
                    "showWeatherTileHourly", "showWeatherTileThermo", "showWeatherTileDays", "showWeatherTileWeek",
                    "showWeatherTileStats", "showWeatherTileMini", "showWeatherTileSky", "showWeatherTileList"] },
        { id: "events", name: I18n.t("ui.features.names.events", "Calendar events"), icon: "event", group: "Information", fresh: true,
          description: I18n.t("settings_core.features.description_events_from_your_online_calendars_in_the", "Events from your online calendars in the calendar and dashboard"),
          bar: [], widgets: [] },
        { id: "headlines", name: I18n.t("ui.features.names.headlines", "Headlines"), icon: "newspaper", group: "Information", fresh: false,
          description: I18n.t("settings_core.features.description_top_news_stories_on_a_desktop_widget", "Top news stories on a desktop widget"),
          bar: [], widgets: ["showHeadlines"] },
        { id: "claudeCode", name: I18n.t("ui.features.names.claude_code", "Claude Code usage"), icon: "terminal", group: "Information", fresh: false,
          description: I18n.t("settings_core.features.description_token_use_and_limits_from_your_claude_co", "Token use and limits from your Claude Code sessions"),
          bar: ["claudeCode"], widgets: ["showClaudeCode"] },
        { id: "countdowns", name: I18n.t("ui.features.names.countdowns", "Countdowns"), icon: "hourglass_top", group: "Information", fresh: false,
          description: I18n.t("settings_core.features.description_countdown_and_a_year_ago_widgets_from_yo", "Countdown and \"a year ago\" widgets from your own dates and photos"),
          bar: [], widgets: ["showCountdowns", "showYearAgo"] },
        { id: "screenTime", name: I18n.t("ui.features.names.screen_time", "Screen time"), icon: "hourglass", group: "Information", fresh: false,
          description: I18n.t("settings_core.features.description_logs_which_apps_you_use_and_for_how_long", "Logs which apps you use and for how long, for your profile"),
          key: ["general", "screenTimeLog"], bar: [], widgets: [] },

        { id: "books", name: I18n.t("ui.features.names.books", "Book shelf"), icon: "auto_stories", group: "Reading and sound", fresh: false,
          description: I18n.t("settings_core.features.description_find_download_and_read_books_in_a_reader", "Find, download and read books in a reader panel"),
          bar: [], widgets: [] },
        { id: "reading", name: I18n.t("ui.features.names.reading", "Reading filter"), icon: "eyeglasses", group: "Reading and sound", fresh: false,
          description: I18n.t("settings_core.features.description_warm_sepia_and_e_ink_screen_filters_for", "Warm, sepia and e-ink screen filters for long reading"),
          bar: [], widgets: [] },
        { id: "visualiser", name: I18n.t("ui.features.names.visualiser", "Music visualiser"), icon: "graphic_eq", group: "Reading and sound", fresh: true,
          description: I18n.t("settings_core.features.description_bars_along_the_screen_edge_that_move_wit", "Bars along the screen edge that move with your music"),
          tool: "cava", pkg: "cava", key: ["general", "musicVisOn"], bar: [], widgets: [] },
        { id: "soundFx", name: I18n.t("ui.features.names.sound_fx", "Sound effects"), icon: "equalizer", group: "Reading and sound", fresh: false,
          description: I18n.t("settings_core.features.description_equaliser_and_audio_presets_through_easy", "Equaliser and audio presets through EasyEffects"),
          tool: "easyeffects", pkg: "easyeffects", bar: [], widgets: [] },
        { id: "soundscape", name: I18n.t("ui.features.names.soundscape", "Soundscape"), icon: "forest", group: "Reading and sound", fresh: false,
          description: I18n.t("settings_core.features.description_background_loops_like_rain_and_a_caf_to", "Background loops like rain and a café to mix while you work"),
          tool: "mpv", pkg: "mpv", bar: ["soundscape"], widgets: [] },

        { id: "hyprDisplays", name: I18n.t("ui.features.names.displays", "Displays"), icon: "monitor", group: "Hyprland", fresh: false, hypr: "displays",
          description: I18n.t("settings_core.features.description_resolution_refresh_rate_scale_and_arrang", "Resolution, refresh rate, scale and arrangement of your screens"),
          bar: [], widgets: [] },
        { id: "hyprWindows", name: I18n.t("ui.features.names.windows", "Windows"), icon: "select_window", group: "Hyprland", fresh: false, hypr: "windows",
          description: I18n.t("settings_core.features.description_gaps_borders_rounding_blur_and_the_tilin", "Gaps, borders, rounding, blur and the tiling layout"),
          bar: [], widgets: [] },
        { id: "hyprInput", name: I18n.t("ui.features.names.keyboard_mouse", "Keyboard & mouse"), icon: "mouse", group: "Hyprland", fresh: false, hypr: "input",
          description: I18n.t("settings_core.features.description_keyboard_layouts_key_repeat_pointer_spee", "Keyboard layouts, key repeat, pointer speed, touchpad and cursor"),
          bar: [], widgets: [] },
        { id: "hyprBinds", name: I18n.t("ui.features.names.shortcuts", "Shortcuts"), icon: "keyboard", group: "Hyprland", fresh: false, hypr: "binds",
          description: I18n.t("settings_core.features.description_change_and_add_hyprland_keybinds", "Change and add Hyprland keybinds"),
          bar: [], widgets: [] },

        { id: "notes", name: I18n.t("ui.features.names.desk_notes", "Desk notes"), icon: "sticky_note_2", group: "Desktop", fresh: true,
          description: I18n.t("settings_core.features.description_notes_that_tuck_into_the_screen_edge_and", "Notes that tuck into the screen edge and slide out when you need them"),
          bar: [], widgets: [] },
        { id: "tuck", name: I18n.t("ui.features.names.window_tuck", "Window tuck"), icon: "tab_unselected", group: "Desktop", fresh: false,
          description: I18n.t("settings_core.features.description_tuck_windows_away_into_tabs_on_the_scree", "Tuck windows away into tabs on the screen edge"),
          bar: [], widgets: [] },
        { id: "scenes", name: I18n.t("ui.features.names.desk_scenes", "Desk scenes"), icon: "view_quilt", group: "Desktop", fresh: false,
          description: I18n.t("settings_core.features.description_save_and_restore_which_apps_are_open_and", "Save and restore which apps are open and where they sit"),
          bar: ["scenes"], widgets: [] },
        { id: "genie", name: I18n.t("ui.features.names.dock_genie", "Dock genie"), icon: "auto_awesome", group: "Desktop", fresh: false, optIn: true,
          description: I18n.t("settings_core.features.description_apps_pour_out_of_their_dock_icon_when_th", "Apps pour out of their dock icon when they open and back into it when they close. Loads the genie Hyprland plugin"),
          bar: [], widgets: [] }
    ]

    readonly property var groups: {
        const out = []
        for (const f of root.list)
            if (out.indexOf(f.group) < 0)
                out.push(f.group)
        return out
    }

    readonly property var byId: {
        const out = {}
        for (const f of root.list)
            out[f.id] = f
        return out
    }

    readonly property var _barOwner: {
        const out = {}
        for (const f of root.list)
            for (const b of f.bar)
                out[b] = f.id
        return out
    }

    readonly property var _widgetOwner: {
        const out = {}
        for (const f of root.list)
            for (const w of f.widgets)
                out[w] = f.id
        return out
    }

    readonly property var states: {
        const ready = SettingsConfig.settingsReady
        const saved = SettingsConfig.features ?? {}
        const out = {}
        for (const f of root.list) {
            if (!ready)
                out[f.id] = false
            else if (f.hypr) {
                const t = (SettingsConfig.hypr ?? {}).targets
                out[f.id] = t === undefined || ((t[f.hypr] ?? {}).mode ?? "off") !== "off"
            } else if (f.key)
                out[f.id] = (SettingsConfig[f.key[0]] ?? {})[f.key[1]] ?? true
            else
                out[f.id] = saved[f.id] ?? !f.optIn
        }
        return out
    }

    readonly property bool phone: root.states.phone
    readonly property bool clipboard: root.states.clipboard
    readonly property bool wiz: root.states.wiz
    readonly property bool kindle: root.states.kindle
    readonly property bool weather: root.states.weather
    readonly property bool events: root.states.events
    readonly property bool headlines: root.states.headlines
    readonly property bool claudeCode: root.states.claudeCode
    readonly property bool countdowns: root.states.countdowns
    readonly property bool screenTime: root.states.screenTime
    readonly property bool books: root.states.books
    readonly property bool reading: root.states.reading
    readonly property bool visualiser: root.states.visualiser
    readonly property bool soundFx: root.states.soundFx
    readonly property bool soundscape: root.states.soundscape
    readonly property bool notes: root.states.notes
    readonly property bool tuck: root.states.tuck
    readonly property bool scenes: root.states.scenes
    readonly property bool genie: root.states.genie
    readonly property bool hyprDisplays: root.states.hyprDisplays
    readonly property bool hyprWindows: root.states.hyprWindows
    readonly property bool hyprInput: root.states.hyprInput
    readonly property bool hyprBinds: root.states.hyprBinds

    function on(id) {
        return root.states[id] ?? true
    }

    function set(id, value) {
        const f = root.byId[id]
        if (!f)
            return
        if (f.hypr) {
            const hypr = SettingsConfig.hypr ?? {}
            const all = {}
            for (const g of root.list)
                if (g.hypr)
                    all[g.hypr] = (hypr.targets ?? {})[g.hypr] ?? { mode: hypr.targets === undefined ? "nebula" : "off", file: "" }
            const prev = all[f.hypr]
            all[f.hypr] = value
                ? { mode: prev.lastMode && prev.lastMode !== "off" ? prev.lastMode : (prev.mode !== "off" ? prev.mode : "nebula"), file: prev.file ?? "" }
                : { mode: "off", file: prev.file ?? "", lastMode: prev.mode }
            SettingsConfig.hypr = Object.assign({}, hypr, { targets: all })
            return
        }
        if (f.key) {
            const patch = {}
            patch[f.key[1]] = value
            SettingsConfig[f.key[0]] = Object.assign({}, SettingsConfig[f.key[0]] ?? {}, patch)
            return
        }
        const patch = {}
        patch[id] = value
        SettingsConfig.features = Object.assign({}, SettingsConfig.features ?? {}, patch)
    }

    function barItemOn(itemId) {
        const k = itemId.indexOf("#")
        const owner = root._barOwner[k < 0 ? itemId : itemId.slice(0, k)]
        return owner === undefined || root.on(owner)
    }

    function widgetOn(show) {
        const owner = root._widgetOwner[show]
        return owner === undefined || root.on(owner)
    }

    function freshDefaults() {
        const out = {}
        for (const f of root.list)
            if (!f.key && !f.hypr)
                out[f.id] = f.fresh
        return out
    }

    function freshGeneral(general) {
        const out = Object.assign({}, general ?? {})
        for (const f of root.list)
            if (f.key && f.key[0] === "general")
                out[f.key[1]] = f.fresh
        return out
    }

    property var _last: null
    property bool reloadPending: false
    property bool manageReload: true

    onStatesChanged: root._compare()

    readonly property bool _ready: SettingsConfig.settingsReady
    on_ReadyChanged: if (root._ready) root._last = root.states

    function _compare() {
        const prev = root._last
        if (!root._ready || !prev)
            return
        root._last = root.states
        for (const id in root.states)
            if (prev[id] && !root.states[id])
                root._turnedOff(id)
    }

    function _turnedOff(id) {
        if (!root.manageReload || root.byId[id]?.hypr)
            return
        if (id === "reading" && (SettingsConfig.reading ?? {}).enabled)
            SettingsConfig.reading = Object.assign({}, SettingsConfig.reading, { enabled: false })
        if (id === "soundFx" && (SettingsConfig.general ?? {}).soundFxOn)
            SettingsConfig.general = Object.assign({}, SettingsConfig.general, { soundFxOn: false })
        if (id === "genie")
            Quickshell.execDetached([Quickshell.shellDir + "/plugins/HyprGenie/genie-ctl.sh", "unload"])
        root.reloadPending = true
        root._maybeReload()
    }

    readonly property bool _settingsOpen: GlobalStates.settingsOpen
    on_SettingsOpenChanged: root._maybeReload()

    function _maybeReload() {
        if (root.reloadPending && !root._settingsOpen)
            reloadTimer.restart()
    }

    Timer {
        id: reloadTimer
        interval: 2000
        onTriggered: {
            if (root._settingsOpen)
                return
            root.reloadPending = false
            Quickshell.reload(false)
        }
    }

    property var installed: ({})
    property bool toolsChecked: false

    function missingTool(id) {
        const f = root.byId[id]
        return !!(f && f.tool && root.toolsChecked && !root.installed[f.tool])
    }

    Process {
        running: true
        command: ["sh", "-c", "for t in \"$@\"; do command -v \"$t\" >/dev/null 2>&1 && echo \"$t\"; done", "sh"]
            .concat(root.list.filter(f => f.tool).map(f => f.tool))
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const t of text.split("\n"))
                    if (t.trim() !== "")
                        found[t.trim()] = true
                root.installed = found
                root.toolsChecked = true
                if (SettingsConfig.freshInstall)
                    for (const f of root.list)
                        if (f.tool && !found[f.tool] && root.on(f.id))
                            root.set(f.id, false)
            }
        }
    }
}
