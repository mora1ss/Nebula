pragma Singleton
import Quickshell
import QtQuick
import Quickshell.Io
import qs.modules.utils
import qs.modules.settings

Singleton{
    id: settings

    property string layoutColor: Colors.surface
    property string activeTheme: "Wallpaper"
    property int    dashboardHeight: 400
    property string wallpaper: Colors.wallpaper
    property string matugenSetting: "Light"
    property string matugenTheme: matugenSetting.toLowerCase()
    property string currentDisplayMode: "Extended"
    property string currentMatugenStyle: "default"
    property string matugenScheme: "scheme-content"

    property string firstColor:"#833ab4"
    property string secondColor:"#fd1d1d"
    property string thirdColor:"#fcb045"

    property var quickIcons:[
        {
            name: "Airplane",
            icon: "travel",
            iconActive: "airplanemode_inactive"

        },
        {
            name: "Notification",
            icon: "notifications",
            iconActive: "notifications_off"
        },
        {
            name: "Speaker",
            icon: "volume_up",
            iconActive: "volume_off"
        },
        {
            name: "Mic",
            icon: "mic",
            iconActive: "mic_off"
        },
        {
            name: "Awake",
            icon: "bedtime",
            iconActive: "coffee"
        }

    ]
    property var themeModes:[
        {
            name: I18n.t("settings_core.settings.theme_modes.dark","Dark"),
            icon: "bedtime"
        },
        {
            name: I18n.t("settings_core.settings.theme_modes.light","Light"),
            icon: "sunny"
        }
    ]

    property var pages:[
        {
            name: I18n.t("settings_core.settings.pages.theme","Theme"),
            icon: "palette",
        },
        {
            name: I18n.t("settings_core.settings.pages.sound","Sound"),
            icon: "volume_up"
        },
        {
            name: I18n.t("settings_core.settings.pages.notifications","Notifications"),
            icon: "notifications"
        },
        {
            name: I18n.t("settings_core.settings.pages.widgets","Widgets"),
            icon: "widgets"
        },
        {
            name: I18n.t("settings_core.settings.pages.networking","Networking"),
            icon: "android_wifi_4_bar"
        },
        {
            name: I18n.t("settings_core.settings.pages.bluetooth","Bluetooth"),
            icon: "bluetooth"
        },
        {
            name: I18n.t("settings_core.settings.pages.weather","Weather"),
            icon: "partly_cloudy_day"
        },
        {
            name: I18n.t("settings_core.settings.pages.media","Media"),
            icon: "perm_media"
        },
        {
            name: I18n.t("settings_core.settings.pages.about","About"),
            icon: 'info'
        },
        {
            name: I18n.t("settings_core.settings.pages.appearance","Appearance"),
            icon: "style"
        },
        {
            name: I18n.t("settings_core.settings.pages.sleep","Sleep"),
            icon: "bedtime"
        },
        {
            name: I18n.t("settings_core.settings.pages.storage","Storage"),
            icon: "hard_drive"
        },
        {
            name: I18n.t("settings_core.settings.pages.lock_screen","Lock Screen"),
            icon: "lock"
        },
        {
            name: I18n.t("settings_core.settings.pages.sticky_notes","Sticky Notes"),
            icon: "sticky_note_2"
        },
        {
            name: I18n.t("settings_core.settings.pages.layouts","Layouts"),
            icon: "dashboard_customize"
        },
        {
            name: I18n.t("settings_core.settings.pages.displays","Displays"),
            icon: "monitor"
        },
        {
            name: I18n.t("settings_core.settings.pages.windows","Windows"),
            icon: "select_window"
        },
        {
            name: I18n.t("settings_core.settings.pages.input","Input"),
            icon: "mouse"
        },
        {
            name: I18n.t("settings_core.settings.pages.keybinds","Keybinds"),
            icon: "keyboard"
        },
        {
            name: I18n.t("settings_core.settings.pages.profile","Profile"),
            icon: "account_circle"
        },
        {
            name: I18n.t("settings_core.settings.pages.features","Features"),
            icon: "toggle_on"
        }
    ]

    property var displayModes:[
        {
            name: I18n.t("settings_core.settings.display_modes.extended","Extended"),
            icon: "pan_zoom"
        },
        {
            name: I18n.t("settings_core.settings.display_modes.mirror","Mirror"),
            icon: "tv_displays"
        },
        {
            name: I18n.t("settings_core.settings.display_modes.single","Single"),
            icon: "monitor"
        }
    ]

    property var fonts: [
        { name: "Adwaita Sans" },
        { name: "Cantarell" },
        { name: "DejaVu Sans" },
        { name: "Fira Sans" },
        { name: "Liberation Sans" },
        { name: "Noto Sans" },
        { name: "Readex Pro" },
        { name: "Rubik" }
    ]

    property var displayFonts: [
        { name: "Titan One" },
        { name: "Google Sans Flex Clock" },
        { name: "Orbitron" },
        { name: "Michroma" },
        { name: "Just Another Hand" },
        { name: "Fira Sans" }
    ]

    property var transitionTypes: [
        { name: "ink" },
        { name: "ember" },
        { name: "shatter" },
        { name: "hex" },
        { name: "shockwave" },
        { name: "vortex" },
        { name: "light" },
        { name: "melt" },
        { name: "blinds" },
        { name: "glitch" },
        { name: "mosaic" },
        { name: "random" },
        { name: "none" }
    ]

    property var wallpaperFills: [
        { value: "crop", label: I18n.t("settings_core.settings.label_crop", "Crop"), icon: "crop" },
        { value: "fill", label: I18n.t("settings_core.settings.label_fill", "Fill"), icon: "open_in_full" },
        { value: "full", label: I18n.t("settings_core.settings.label_full", "Full"), icon: "fit_screen" }
    ]

    function wallpaperFillOrDefault(f) {
        return settings.wallpaperFills.some(x => x.value === f) ? f : "crop"
    }

    function transitionOrDefault(t) {
        return settings.transitionTypes.some(x => x.name === t) ? t : "ink"
    }

    property var matugen:[
        {
            name: "scheme-tonal-spot"
        },
        {
            name: "scheme-content"
        },
        {
            name: "scheme-expressive"
        },
        {
            name: "scheme-fidelity"
        },
        {
            name: "scheme-fruit-salad"
        },
        {
            name:"scheme-monochrome"
        },
        {
            name:"scheme-neutral"
        },
        {
            name: "scheme-vibrant"
        },
        {
            name: "scheme-rainbow"
        },
        {
            name: "scheme-kindle"
        }
    ]

    function setActiveTheme(theme): void{
        settings.activeTheme = theme
    }

    function setMatugenTheme(theme): void{
        settings.matugenTheme = theme
    }

    function setMatugenSetting(type): void{
        settings.matugenSetting = type
    }
}
