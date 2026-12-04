import QtQuick
import qs.modules.services

BarButtonItem {
    id: root

    shown: BarLayout.opt(root.itemId, "onlyMuted") !== true || ServicePipewire.micMuted
    icon: ServicePipewire.micMuted ? "mic_off" : "mic"
    active: ServicePipewire.micMuted
    alert: ServicePipewire.micMuted
    label: ServicePipewire.micMuted ? I18n.t("ui.bar.item.mic_off", "Mic off") : I18n.t("ui.bar.item.mic", "Mic")
    tip: ServicePipewire.micMuted ? I18n.t("ui.bar.item.microphone_muted", "Microphone muted") : I18n.t("ui.bar.item.microphone_on", "Microphone on")
    onActivated: ServicePipewire.toggleMicMute()
}
