import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    id: root

    icon: "auto_stories"
    label: I18n.t("bar.bar_item_kindle.label_kindle", "Kindle")
    tip: ServiceKindle.name !== "" ? "Kindle frame: " + ServiceKindle.name : "Kindle frame"
    active: !!root.host && root.host.panelKind === "kindle"
    onActivated: if (root.host) root.host.openPanel("kindle", root)
}
