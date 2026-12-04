import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    icon: "sports_esports"
    active: ServiceGameMode.active
    label: I18n.t("bar.bar_item_game_mode.label_game_mode", "Game mode")
    tip: ServiceGameMode.active ? I18n.t("ui.bar.tips.game_mode_on", "Game mode on") : I18n.t("ui.bar.tips.game_mode_off", "Game mode off")
    onActivated: ServiceGameMode.toggle()
}
