import QtQuick
import qs.modules.settings

BarButtonItem {
    icon: "settings"
    active: GlobalStates.settingsOpen
    label: I18n.t("bar.bar_item_settings.label_settings", "Settings")
    onActivated: GlobalStates.settingsOpen = !GlobalStates.settingsOpen
}
