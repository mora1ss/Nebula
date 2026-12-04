import QtQuick
import qs.modules.settings

BarButtonItem {
    id: root

    readonly property bool paging: GlobalStates.barEditMode && !!root.host && !!root.host.frame
    icon: root.paging && root.host.frame.editPage === 1 ? "first_page" : "more_horiz"
    label: I18n.t("bar.bar_item_more.label_more", "More")
    tip: root.paging ? I18n.t("ui.bar.item.more_blocks", "Show the other blocks") : I18n.t("ui.bar.item.more_items", "More items")
    active: !!root.host && (root.host.panelKind !== "" || (root.paging && root.host.frame.editPage === 1))
    onActivated: if (root.host) root.host.openPanel("more", root)
}
