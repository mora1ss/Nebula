import QtQuick
import qs.modules.settings

BarButtonItem {
    icon: "grid_view"
    active: GlobalStates.overviewOpen
    label: I18n.t("bar.bar_item_overview.label_overview", "Overview")
    onActivated: GlobalStates.overviewOpen = !GlobalStates.overviewOpen
}
