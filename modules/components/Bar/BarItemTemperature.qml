import QtQuick
import qs.modules.services
import qs.modules.settings

BarStatItem {
    widthTemplate: "100°"
    icon: "device_thermostat"
    defaultShape: "sunny"
    value: ServiceSystemInfo.cpuTemp / 100
    label: Math.round(ServiceSystemInfo.cpuTemp) + "°"
    tip: I18n.t("ui.bar.tips.cpu_temp", { value: Math.round(ServiceSystemInfo.cpuTemp) })
}
