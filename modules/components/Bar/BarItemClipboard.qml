import QtQuick
import qs.modules.settings

BarButtonItem {
    icon: "content_paste"
    active: GlobalStates.clipboardOpen
    label: I18n.t("bar.bar_item_clipboard.label_clipboard", "Clipboard")
    onActivated: GlobalStates.clipboardOpen = !GlobalStates.clipboardOpen
}
