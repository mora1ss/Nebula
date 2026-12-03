import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    icon: "coffee"
    active: ServiceIdleInhibit.active
    label: I18n.t("bar.bar_item_caffeine.label_caffeine", "Caffeine")
    tip: ServiceIdleInhibit.active ? "Staying awake" : "Caffeine off"
    onActivated: ServiceIdleInhibit.toggle()
}
