import QtQuick
import qs.modules.settings

BarButtonItem {
    icon: "apps"
    active: GlobalStates.appLauncherOpen
    label: I18n.t("bar.bar_item_launcher.label_apps", "Apps")
    onActivated: GlobalStates.appLauncherOpen = !GlobalStates.appLauncherOpen
}
