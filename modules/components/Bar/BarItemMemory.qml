import QtQuick
import qs.modules.services
import qs.modules.settings

BarStatItem {
    widthTemplate: "100%"
    icon: "memory_alt"
    defaultShape: "cookie9"
    panelKind: "memory"
    value: ServiceSystemInfo.memUsage
    label: Math.round(ServiceSystemInfo.memUsage * 100) + "%"
    tip: I18n.t("ui.bar.tips.memory_usage", { used: ServiceSystemInfo.memUsedGb.toFixed(1), total: ServiceSystemInfo.memTotalGb.toFixed(1) })
}
