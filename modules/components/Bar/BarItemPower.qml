import QtQuick
import qs.modules.customComponents
import qs.modules.settings

BarButtonItem {
    id: root

    icon: "power_settings_new"
    label: I18n.t("bar.bar_item_power.label_power", "Power")
    tip: I18n.t("ui.bar.tips.power_menu", "Power menu")
    active: !!root.host && root.host.panelKind === "power"
    onActivated: if (root.host) root.host.openPanel("power", root)

    HeroTag { key: "power"; item: root; owner: root }
}
