import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    id: root

    icon: ServiceScenes.restoring ? "hourglass_top" : "view_quilt"
    label: I18n.t("bar.bar_item_scenes.label_scenes", "Scenes")
    tip: ServiceScenes.restoring ? ServiceScenes.status : "Scenes"
    active: ServiceScenes.restoring || (!!root.host && root.host.panelKind === "scenes")
    onActivated: if (root.host) root.host.openPanel("scenes", root)
}
