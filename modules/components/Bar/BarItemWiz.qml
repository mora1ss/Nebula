import QtQuick
import qs.modules.services

BarButtonItem {
    id: root

    icon: ServiceWiz.on ? "lightbulb" : "light_off"
    label: ServiceWiz.on ? Math.round(ServiceWiz.dimming * 100) + "%" : I18n.t("ui.bar.item.light", "Light")
    tip: !ServiceWiz.ready
        ? I18n.t("ui.bar.item.light_prefix", { status: ServiceWiz.status === "notfound" ? I18n.t("ui.bar.item.wiz_notfound", "not found") : I18n.t("ui.bar.item.wiz_searching", "searching") })
        : ServiceWiz.on ? I18n.t("ui.bar.item.light_on", { percent: Math.round(ServiceWiz.dimming * 100) })
        : I18n.t("ui.bar.item.light_off", "Light off")
    active: ServiceWiz.on
    onActivated: if (root.host) root.host.openPanel("wiz", root)

    Component.onCompleted: ServiceWiz.retain()
    Component.onDestruction: ServiceWiz.release()
}
