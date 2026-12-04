import QtQuick
import qs.modules.services
import qs.modules.settings

BarStatItem {
    widthTemplate: "100%"
    icon: "memory"
    defaultShape: "cookie12"
    panelKind: "cpu"
    value: ServiceSystemInfo.cpuUsage
    label: Math.round(ServiceSystemInfo.cpuUsage * 100) + "%"
    tip: I18n.t("ui.bar.tips.cpu_usage", { value: Math.round(ServiceSystemInfo.cpuUsage * 100) })
}
