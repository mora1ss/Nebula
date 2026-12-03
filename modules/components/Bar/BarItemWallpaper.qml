import QtQuick
import qs.modules.settings

BarButtonItem {
    icon: "wallpaper"
    active: GlobalStates.wallpaperOpen
    label: I18n.t("bar.bar_item_wallpaper.label_wallpaper", "Wallpaper")
    onActivated: GlobalStates.wallpaperOpen = !GlobalStates.wallpaperOpen
}
