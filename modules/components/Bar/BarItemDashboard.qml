import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    id: root

    icon: "space_dashboard"
    label: I18n.t("bar.bar_item_dashboard.label_dashboard", "Dashboard")
    tip: I18n.t("ui.bar.tips.dashboard", "Dashboard")
    active: !!root.host && root.host.panelKind === "dashboard"
    onActivated: if (root.host) root.host.openPanel("dashboard", root)
}
