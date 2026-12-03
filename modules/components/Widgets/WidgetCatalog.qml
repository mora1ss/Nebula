pragma Singleton

import Quickshell
import QtQuick
import qs.modules.settings
import qs.modules.utils

Singleton {
    id: root

    Component.onCompleted: {
        EditSession.namers.widget = key => {
            const f = root.familyFor(key)
            return f ? (f.items.length > 1 ? f.section : f.items[0].label) : key
        }
        EditSession.namers.widgetShow = show => {
            for (const sec of root.catalog) {
                const it = sec.items.find(i => i.show === show)
                if (it)
                    return sec.items.filter(i => i.show === show).length > 1 ? sec.section : it.label
            }
            return show.replace(/^show/, "")
        }
        EditSession.searchers.widgets = q => {
            let n = 0
            for (const sec of root.catalog)
                for (const it of sec.items)
                    if (it.label.toLowerCase().indexOf(q) >= 0 || sec.section.toLowerCase().indexOf(q) >= 0)
                        n++
            return n
        }
    }

    readonly property Component cProfileBadge:   Component { ProfileBadgeWidget   { preview: true } }
    readonly property Component cProfileDay:     Component { ProfileDayWidget     { preview: true } }
    readonly property Component cProfileStatus:  Component { ProfileStatusWidget  { preview: true } }
    readonly property Component cProfileMachine: Component { ProfileMachineWidget { preview: true } }
    readonly property Component cProfileShape:   Component { ProfileShapeWidget   { preview: true } }
    readonly property Component cProfileRings:   Component { ProfileRingsWidget   { preview: true } }
    readonly property Component cPhotoFrame:    Component { PhotoFrameWidget       { preview: true } }
    readonly property Component cClockVeil:      Component { ClockVeil      { preview: true } }
    readonly property Component cClockBloom:     Component { ClockBloom     { preview: true } }
    readonly property Component cClockOrbit:     Component { ClockOrbit     { preview: true } }
    readonly property Component cClockScript:    Component { ClockScript    { preview: true } }
    readonly property Component cClockStack:     Component { ClockStack     { preview: true } }
    readonly property Component cClockCondensed: Component { ClockCondensed { preview: true } }
    readonly property Component cClockDisplay:   Component { ClockDisplay   { preview: true } }
    readonly property Component cAnalogClassic: Component { AnalogClockClassic     { preview: true } }
    readonly property Component cAnalogMinimal: Component { AnalogClockMinimal     { preview: true } }
    readonly property Component cAnalogShape:   Component { AnalogClockShape       { preview: true } }
    readonly property Component cWeatherHourly: Component { WeatherHourlyWidget    { preview: true } }
    readonly property Component cWeatherPoster:   Component { WeatherPosterWidget   { preview: true } }
    readonly property Component cWeatherHours:    Component { WeatherHoursWidget    { preview: true } }
    readonly property Component cWeatherDayClock: Component { WeatherDayClockWidget { preview: true } }
    readonly property Component cWeatherWind:     Component { WeatherWindWidget     { preview: true } }
    readonly property Component cWeatherTileHourly: Component { WeatherTileHourly { preview: true } }
    readonly property Component cWeatherTileThermo: Component { WeatherTileThermo { preview: true } }
    readonly property Component cWeatherTileDays: Component { WeatherTileDays { preview: true } }
    readonly property Component cWeatherTileWeek: Component { WeatherTileWeek { preview: true } }
    readonly property Component cWeatherTileStats: Component { WeatherTileStats { preview: true } }
    readonly property Component cWeatherTileMini: Component { WeatherTileMini { preview: true } }
    readonly property Component cWeatherTileSky: Component { WeatherTileSky { preview: true } }
    readonly property Component cWeatherTileList: Component { WeatherTileList { preview: true } }
    readonly property Component cSunArc:        Component { SunArcWidget           { preview: true } }
    readonly property Component cClaudeCode:    Component { ClaudeCodeWidget       { preview: true } }
    readonly property Component cYearAgo: Component { YearAgoWidget { preview: true } }
    readonly property Component cPhone: Component { PhoneWidget { preview: true } }
    readonly property Component cCountdowns: Component { CountdownsWidget { preview: true } }
    readonly property Component cMusicExpressive: Component { MusicExpressiveWidget { preview: true } }
    readonly property Component cMusicTicket: Component { MusicTicketWidget { preview: true } }
    readonly property Component cMusicDisc: Component { MusicDiscWidget { preview: true } }
    readonly property Component cMusicDeck: Component { MusicDeckWidget { preview: true } }
    readonly property Component cMusicRail: Component { MusicRailWidget { preview: true } }
    readonly property Component cMusicPulse: Component { MusicPulseWidget { preview: true } }
    readonly property Component cStickyNote:    Component { StickyNoteWidget       { preview: true } }
    readonly property Component cCalendarMini:  Component { CalendarMiniWidget    { preview: true } }
    readonly property Component cCalendarYarn:  Component { CalendarYarnWidget    { preview: true } }
    readonly property Component cCalendarAlm:   Component { CalendarAlmanacWidget { preview: true } }
    readonly property Component cCalendarWindows: Component { CalendarWindowsWidget { preview: true } }
    readonly property Component cCalendarYear: Component { CalendarYearWidget { preview: true } }
    readonly property Component cCalendarMoon: Component { CalendarMoonWidget { preview: true } }
    readonly property Component cPomodoro:      Component { PomodoroWidget         { preview: true } }
    readonly property Component cWorldClock:    Component { WorldClockWidget       { preview: true } }
    readonly property Component cHeadlines:     Component { HeadlinesWidget        { preview: true } }
    readonly property Component cSysPulse:      Component { SystemMonitorPulse     { preview: true } }
    readonly property Component cSysCores: Component { SysCoresWidget { preview: true } }
    readonly property Component cSysQuad: Component { SysQuadWidget { preview: true } }
    readonly property Component cSysChrono: Component { SysChronoWidget { preview: true } }
    readonly property Component cSysSilhouette: Component { SysSilhouetteWidget { preview: true } }
    readonly property Component cSysMemory: Component { SysMemoryWidget { preview: true } }
    readonly property Component cSysBattery: Component { SysBatteryWidget { preview: true } }
    readonly property Component cSysThermals: Component { SysThermalsWidget { preview: true } }
    readonly property Component cSysNet: Component { SysNetWidget { preview: true } }
    readonly property Component cSysOrbit: Component { SysOrbitWidget { preview: true } }

    // show      — the SettingsConfig.widgets key that turns the family on
    // styleKey  — the key holding which variant is active (omitted if only one)
    // style     — this card's variant value
    // def       — the family's default variant, for the ?? fallback
    readonly property var catalog: root.allCatalog
        .map(sec => Object.assign({}, sec, { items: sec.items.filter(i => Features.widgetOn(i.show)) }))
        .filter(sec => sec.items.length > 0)

    readonly property var allCatalog: [
        { section: "Personal", icon: "person", items: [
            { label: I18n.t("widgets.widget_catalog.label_badge", "Badge"), key: "profileBadge", comp: root.cProfileBadge, show: "showProfileBadge" },
            { label: I18n.t("widgets.widget_catalog.label_your_day", "Your day"), key: "profileDay", comp: root.cProfileDay, show: "showProfileDay" },
            { label: I18n.t("widgets.widget_catalog.label_status", "Status"), key: "profileStatus", comp: root.cProfileStatus, show: "showProfileStatus" },
            { label: I18n.t("widgets.widget_catalog.label_machine", "Machine"), key: "profileMachine", comp: root.cProfileMachine, show: "showProfileMachine" },
            { label: I18n.t("widgets.widget_catalog.label_shape", "Shape"), key: "profileShape", comp: root.cProfileShape, show: "showProfileShape" },
            { label: I18n.t("widgets.widget_catalog.label_rings", "Rings"), key: "profileRings", comp: root.cProfileRings, show: "showProfileRings" },
            { label: I18n.t("widgets.widget_catalog.label_photo_frame", "Photo Frame"), key: "photoFrame", comp: root.cPhotoFrame, show: "showPhotoFrame" },
            { label: I18n.t("widgets.widget_catalog.label_a_year_ago", "A year ago"), key: "yearAgo", comp: root.cYearAgo, show: "showYearAgo" },
            { label: I18n.t("widgets.widget_catalog.label_phone", "Phone"), key: "phone", comp: root.cPhone, show: "showPhone" },
            { label: I18n.t("widgets.widget_catalog.label_countdowns", "Countdowns"), key: "countdowns", comp: root.cCountdowns, show: "showCountdowns" }
        ]},
        { section: "Music", icon: "music_note", items: [
            { label: I18n.t("widgets.widget_catalog.label_expressive", "Expressive"), key: "musicExpressive", comp: root.cMusicExpressive, show: "showMusicExpressive" },
            { label: I18n.t("widgets.widget_catalog.label_ticket", "Ticket"), key: "musicTicket", comp: root.cMusicTicket, show: "showMusicTicket" },
            { label: I18n.t("widgets.widget_catalog.label_morph_disc", "Morph Disc"), key: "musicDisc", comp: root.cMusicDisc, show: "showMusicDisc" },
            { label: I18n.t("widgets.widget_catalog.label_button_deck", "Button Deck"), key: "musicDeck", comp: root.cMusicDeck, show: "showMusicDeck" },
            { label: I18n.t("widgets.widget_catalog.label_rail", "Rail"), key: "musicRail", comp: root.cMusicRail, show: "showMusicRail" },
            { label: I18n.t("widgets.widget_catalog.label_pulse", "Pulse"), key: "musicPulse", comp: root.cMusicPulse, show: "showMusicPulse" }
        ]},
        { section: "Digital Clock", icon: "schedule", items: [
            { label: I18n.t("widgets.widget_catalog.label_veil", "Veil"),      key: "clock", comp: root.cClockVeil,      show: "showClock", styleKey: "digitalClockStyle", style: "veil",      def: "veil" },
            { label: I18n.t("widgets.widget_catalog.label_bloom", "Bloom"),     key: "clock", comp: root.cClockBloom,     show: "showClock", styleKey: "digitalClockStyle", style: "bloom",     def: "veil" },
            { label: I18n.t("widgets.widget_catalog.label_orbit", "Orbit"),     key: "clock", comp: root.cClockOrbit,     show: "showClock", styleKey: "digitalClockStyle", style: "orbit",     def: "veil" },
            { label: I18n.t("widgets.widget_catalog.label_script", "Script"),    key: "clock", comp: root.cClockScript,    show: "showClock", styleKey: "digitalClockStyle", style: "script",    def: "veil" },
            { label: I18n.t("widgets.widget_catalog.label_stack", "Stack"),     key: "clock", comp: root.cClockStack,     show: "showClock", styleKey: "digitalClockStyle", style: "stack",     def: "veil" },
            { label: I18n.t("widgets.widget_catalog.label_condensed", "Condensed"), key: "clock", comp: root.cClockCondensed, show: "showClock", styleKey: "digitalClockStyle", style: "condensed", def: "veil" },
            { label: I18n.t("widgets.widget_catalog.label_display", "Display"),   key: "clock", comp: root.cClockDisplay,   show: "showClock", styleKey: "digitalClockStyle", style: "display",   def: "veil" }
        ]},
        { section: "Analog Clock", icon: "watch", items: [
            { label: I18n.t("widgets.widget_catalog.label_classic", "Classic"), key: "analogClock", comp: root.cAnalogClassic, show: "showAnalogClock", styleKey: "analogClockStyle", style: "classic", def: "classic" },
            { label: I18n.t("widgets.widget_catalog.label_minimal", "Minimal"), key: "analogClock", comp: root.cAnalogMinimal, show: "showAnalogClock", styleKey: "analogClockStyle", style: "minimal", def: "classic" },
            { label: I18n.t("widgets.widget_catalog.label_shape_2", "Shape"),   key: "analogClock", comp: root.cAnalogShape,   show: "showAnalogClock", styleKey: "analogClockStyle", style: "shape",   def: "classic" }
        ]},
        { section: "Weather", icon: "partly_cloudy_day", items: [
            { label: I18n.t("widgets.widget_catalog.label_hourly", "Hourly"),   key: "weatherHourly",    comp: root.cWeatherHourly, show: "showWeatherHourly" },
            { label: I18n.t("widgets.widget_catalog.label_sun_arc", "Sun Arc"),  key: "sunArc",           comp: root.cSunArc,        show: "showSunArc" },
            { label: I18n.t("widgets.widget_catalog.label_poster", "Poster"),   key: "weatherPoster",    comp: root.cWeatherPoster, show: "showWeatherPoster" },
            { label: I18n.t("widgets.widget_catalog.label_hours", "Hours"),    key: "weatherHours",     comp: root.cWeatherHours,  show: "showWeatherHours" },
            { label: I18n.t("widgets.widget_catalog.label_day_clock", "Day Clock"), key: "weatherDayClock", comp: root.cWeatherDayClock, show: "showWeatherDayClock" },
            { label: I18n.t("widgets.widget_catalog.label_wind", "Wind"),     key: "weatherWind",      comp: root.cWeatherWind,   show: "showWeatherWind" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_hourly", "Tiles: hourly"), key: "weatherTileHourly", comp: root.cWeatherTileHourly, show: "showWeatherTileHourly" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_thermometer", "Tiles: thermometer"), key: "weatherTileThermo", comp: root.cWeatherTileThermo, show: "showWeatherTileThermo" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_5_days", "Tiles: 5 days"), key: "weatherTileDays", comp: root.cWeatherTileDays, show: "showWeatherTileDays" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_week", "Tiles: week"), key: "weatherTileWeek", comp: root.cWeatherTileWeek, show: "showWeatherTileWeek" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_conditions", "Tiles: conditions"), key: "weatherTileStats", comp: root.cWeatherTileStats, show: "showWeatherTileStats" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_mini", "Tiles: mini"), key: "weatherTileMini", comp: root.cWeatherTileMini, show: "showWeatherTileMini" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_sun_and_sky", "Tiles: sun and sky"), key: "weatherTileSky", comp: root.cWeatherTileSky, show: "showWeatherTileSky" },
            { label: I18n.t("widgets.widget_catalog.label_tiles_hourly_list", "Tiles: hourly list"), key: "weatherTileList", comp: root.cWeatherTileList, show: "showWeatherTileList" }
        ]},
        { section: "Calendar", icon: "calendar_month", items: [
            { label: I18n.t("widgets.widget_catalog.label_mini", "Mini"),    key: "calendarMini",    comp: root.cCalendarMini, show: "showCalendarMini" },
            { label: I18n.t("widgets.widget_catalog.label_yarn", "Yarn"),    key: "calendarYarn",    comp: root.cCalendarYarn, show: "showCalendarYarn" },
            { label: I18n.t("widgets.widget_catalog.label_almanac", "Almanac"), key: "calendarAlmanac", comp: root.cCalendarAlm,  show: "showCalendarAlmanac" },
            { label: I18n.t("widgets.widget_catalog.label_windows", "Windows"), key: "calendarWindows", comp: root.cCalendarWindows, show: "showCalendarWindows" },
            { label: I18n.t("widgets.widget_catalog.label_year", "Year"), key: "calendarYear", comp: root.cCalendarYear, show: "showCalendarYear" },
            { label: I18n.t("widgets.widget_catalog.label_moon", "Moon"), key: "calendarMoon", comp: root.cCalendarMoon, show: "showCalendarMoon" }
        ]},
        { section: "Productivity", icon: "task_alt", items: [
            { label: I18n.t("widgets.widget_catalog.label_claude_code", "Claude Code"), key: "claudeCode", comp: root.cClaudeCode, show: "showClaudeCode" },
            { label: I18n.t("widgets.widget_catalog.label_note", "Note"),        key: "stickyNote", comp: root.cStickyNote, show: "showStickyNote" },
            { label: I18n.t("widgets.widget_catalog.label_pomodoro", "Pomodoro"),    key: "pomodoro",   comp: root.cPomodoro,   show: "showPomodoro" },
            { label: I18n.t("widgets.widget_catalog.label_world_clock", "World Clock"), key: "worldClock", comp: root.cWorldClock, show: "showWorldClock" }
        ]},
        { section: "News", icon: "newspaper", items: [
            { label: I18n.t("widgets.widget_catalog.label_headlines", "Headlines"), key: "headlines", comp: root.cHeadlines, show: "showHeadlines" }
        ]},
        { section: "System", icon: "memory", items: [
            { label: I18n.t("widgets.widget_catalog.label_pulse_2", "Pulse"), key: "sysMonitor", comp: root.cSysPulse, show: "showSystemMonitor" },
            { label: I18n.t("widgets.widget_catalog.label_core_garden", "Core Garden"), key: "sysCores", comp: root.cSysCores, show: "showSysCores" },
            { label: I18n.t("widgets.widget_catalog.label_quad_shapes", "Quad Shapes"), key: "sysQuad", comp: root.cSysQuad, show: "showSysQuad" },
            { label: I18n.t("widgets.widget_catalog.label_memory_pill", "Memory Pill"), key: "sysMemory", comp: root.cSysMemory, show: "showSysMemory" },
            { label: I18n.t("widgets.widget_catalog.label_battery_capsule", "Battery Capsule"), key: "sysBattery", comp: root.cSysBattery, show: "showSysBattery" },
            { label: I18n.t("widgets.widget_catalog.label_thermals", "Thermals"), key: "sysThermals", comp: root.cSysThermals, show: "showSysThermals" },
            { label: I18n.t("widgets.widget_catalog.label_net_tide", "Net Tide"), key: "sysNet", comp: root.cSysNet, show: "showSysNet" },
            { label: I18n.t("widgets.widget_catalog.label_orbit_2", "Orbit"), key: "sysOrbit", comp: root.cSysOrbit, show: "showSysOrbit" },
            { label: I18n.t("widgets.widget_catalog.label_chrono", "Chrono"), key: "sysChrono", comp: root.cSysChrono, show: "showSysChrono" },
            { label: I18n.t("widgets.widget_catalog.label_silhouette", "Silhouette"), key: "sysSilhouette", comp: root.cSysSilhouette, show: "showSysSilhouette" }
        ]}
    ]

    function tileSize(item) {
        let probe = null
        try {
            probe = item.comp.createObject(null)
            if (probe && probe.implicitWidth > 0 && probe.implicitHeight > 0)
                return Qt.size(probe.implicitWidth, probe.implicitHeight)
        } catch (e) {
        } finally {
            if (probe) probe.destroy()
        }
        return WidgetSizes.small
    }

    function place(item, w, h) {
        root._land(item, WidgetLayout.firstFree(w, h))
    }

    function placeAt(item, col, halfRow, w, h) {
        root._land(item, WidgetLayout.spotAt(col, halfRow, w, h))
    }

    function _land(item, p) {
        const patch = {}
        patch[item.show] = true
        if (item.styleKey) patch[item.styleKey] = item.style
        patch[item.key + "X"] = p.x
        patch[item.key + "Y"] = p.y
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function familyOn(item) {
        return SettingsConfig.widgets[item.show] ?? false
    }

    function familyFor(key) {
        for (let s = 0; s < root.catalog.length; s++) {
            const items = root.catalog[s].items.filter(i => i.key === key)
            if (items.length > 0) return { section: root.catalog[s].section, items: items }
        }
        return null
    }

    readonly property var _legacyStyles: ({
        "digitalClockStyle": { "shapes": "bloom", "stacked": "stack" }
    })

    function styleValue(item) {
        const raw = SettingsConfig.widgets[item.styleKey] ?? item.def
        const map = root._legacyStyles[item.styleKey]
        if (!map)
            return raw
        if (map[raw] !== undefined)
            return map[raw]
        const known = root.catalog.some(sec => sec.items.some(i => i.styleKey === item.styleKey && i.style === raw))
        return known ? raw : item.def
    }

    function isActive(item) {
        if (!(SettingsConfig.widgets[item.show] ?? false)) return false
        if (!item.styleKey) return true
        return root.styleValue(item) === item.style
    }

    function selectStyle(item) {
        const patch = {}
        patch[item.show] = true
        if (item.styleKey) patch[item.styleKey] = item.style
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function remove(key) {
        const family = root.familyFor(key)
        if (!family) return
        const patch = {}
        patch[family.items[0].show] = false
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, patch)
    }

    function resetLayout(key) {
        const next = Object.assign({}, SettingsConfig.widgets)
        delete next[key + "X"]
        delete next[key + "Y"]
        delete next[key + "W"]
        delete next[key + "H"]
        delete next[key + "Turned"]
        SettingsConfig.widgets = next
    }
}
