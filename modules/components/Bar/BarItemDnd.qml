import QtQuick
import qs.modules.settings

BarButtonItem {
    id: root

    readonly property bool dndOn: SettingsConfig.notifications?.doNotDisturb ?? false

    icon: root.dndOn ? "do_not_disturb_on" : "do_not_disturb_off"
    active: root.dndOn
    label: I18n.t("bar.bar_item_dnd.label_do_not_disturb", "Do not disturb")
    tip: root.dndOn ? I18n.t("ui.bar.tips.dnd_on", "Do not disturb on") : I18n.t("ui.bar.tips.dnd_off", "Do not disturb off")
    onActivated: SettingsConfig.notifications = Object.assign({}, SettingsConfig.notifications, { doNotDisturb: !root.dndOn })
}
