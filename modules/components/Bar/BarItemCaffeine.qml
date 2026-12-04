import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    icon: "coffee"
    active: ServiceIdleInhibit.active
    label: I18n.t("bar.bar_item_caffeine.label_caffeine", "Caffeine")
    tip: ServiceIdleInhibit.active ? I18n.t("ui.bar.item.staying_awake", "Staying awake")
                                   : I18n.t("ui.bar.item.caffeine_off", "Caffeine off")
    onActivated: ServiceIdleInhibit.toggle()
}
