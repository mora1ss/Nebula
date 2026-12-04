import QtQuick
import qs.modules.settings

BarButtonItem {
    icon: "screenshot_monitor"
    active: GlobalStates.toolsWidgetOpen
    label: I18n.t("bar.bar_item_tools.label_tools", "Tools")
    tip: I18n.t("ui.bar.tips.screenshot_recording_tools", "Screenshot and recording tools")
    onActivated: GlobalStates.toolsWidgetOpen = !GlobalStates.toolsWidgetOpen
}
