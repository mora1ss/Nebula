import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import QtQuick
import qs.modules.settings
import qs.modules.services

QtObject {
    id: root

    property var closer: null

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property int btCount: ServiceBluetooth.connectedDevices

    readonly property var all: [
        { key: "wifi", icon: Networking.wifiEnabled ? "wifi" : "wifi_off", label: I18n.t("bar.dash_actions.label_wi_fi", "Wi-Fi"),
          sub: !Networking.wifiEnabled ? I18n.t("ui.bar.dash.off", "Off")
                                       : ServiceNetwork.connectionLabel || I18n.t("ui.bar.network.not_connected", "Not connected"),
          on: Networking.wifiEnabled },
        { key: "bluetooth", icon: root.adapter?.enabled ? "bluetooth" : "bluetooth_disabled", label: I18n.t("bar.dash_actions.label_bluetooth", "Bluetooth"),
          sub: !(root.adapter?.enabled ?? false) ? "Off" : root.btCount === 1 ? "1 device" : root.btCount + " devices",
          on: root.adapter?.enabled ?? false },
        { key: "dnd", icon: "do_not_disturb_on", label: I18n.t("bar.dash_actions.label_silence", "Silence"),
          sub: ServiceNotification.dnd ? "On" : "Off", on: ServiceNotification.dnd },
        { key: "mic", icon: ServicePipewire.micMuted ? "mic_off" : "mic", label: I18n.t("bar.dash_actions.label_microphone", "Microphone"),
          sub: ServicePipewire.micMuted ? "Muted" : "On", on: !ServicePipewire.micMuted },
        { key: "caffeine", icon: "coffee", label: I18n.t("bar.dash_actions.label_stay_awake", "Stay awake"),
          sub: ServiceIdleInhibit.active ? "On" : "Off", on: ServiceIdleInhibit.active },
        { key: "game", icon: "sports_esports", label: I18n.t("bar.dash_actions.label_game_mode", "Game mode"),
          sub: ServiceGameMode.active ? "On" : "Off", on: ServiceGameMode.active },
        { key: "reading", icon: "menu_book", label: I18n.t("bar.dash_actions.label_reading", "Reading"),
          sub: Features.reading && ServiceReading.active ? ServiceReading.filterName : "Off",
          on: Features.reading && ServiceReading.active },
        { key: "capture", icon: "screenshot_region", label: I18n.t("bar.dash_actions.label_capture", "Capture"), sub: "Region", on: false }
    ]

    function pick(keys) {
        return keys.map(k => root.all.find(t => t.key === k)).filter(t => !!t && (t.key !== "reading" || Features.reading))
    }

    function fire(key) {
        switch (key) {
        case "wifi": Networking.wifiEnabled = !Networking.wifiEnabled; break
        case "bluetooth": if (root.adapter) root.adapter.enabled = !root.adapter.enabled; break
        case "dnd": ServiceNotification.setDnd(!ServiceNotification.dnd, 0); break
        case "mic": ServicePipewire.toggleMicMute(); break
        case "caffeine": ServiceIdleInhibit.toggle(); break
        case "game": ServiceGameMode.toggle(); break
        case "reading": ServiceReading.toggle(); break
        case "capture":
            if (root.closer) root.closer()
            GlobalStates.areaSelectMode = "screenshot"
            GlobalStates.areaSelectOpen = true
            break
        }
    }

    function lock() {
        if (root.closer) root.closer()
        Quickshell.execDetached(["loginctl", "lock-session"])
    }

    function settings() {
        if (root.closer) root.closer()
        GlobalStates.settingsOpen = true
    }

    function power() {
        if (root.closer) root.closer()
        GlobalStates.openPanel("power")
    }
}
