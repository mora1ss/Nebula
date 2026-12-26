import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services
import qs.modules.sidebarRight.resourceMonitor
import qs.modules.sidebarRight.quickToggles
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower

/**
 * System dashboard drawer (Option A): anchored to the network icon.
 * Divided sections: consumption (top), connectivity, bluetooth, quick shortcuts.
 */
BarDrawerPopup {
    id: root
    openOnHover: false
    wanted: GlobalStates.systemPanelOpen

    readonly property bool online: Network.ethernet || Network.wifiStatus === "connected"
    readonly property string networkLabel: Network.ethernet
        ? (Network.networkName || Translation.tr("Ethernet"))
        : (Network.networkName || Translation.tr("Not connected"))
    readonly property string networkState: {
        if (Network.ethernet) {
            const speed = Network.linkSpeedText(Network.wiredDevice?.linkSpeed ?? 0);
            return speed ? `${Translation.tr("Connected")} · ${speed}` : Translation.tr("Connected");
        }
        if (!Network.wifiEnabled) return Translation.tr("Wi-Fi off");
        if (Network.wifiStatus === "connecting") return Translation.tr("Connecting…");
        if (Network.wifiStatus === "connected") return Network.wifi?.ssid ? Translation.tr("Connected") : Translation.tr("Connected");
        if (Network.wifiStatus === "limited") return Translation.tr("Limited");
        return Translation.tr("Disconnected");
    }
    readonly property string bluetoothState: {
        if (!(Bluetooth.defaultAdapter?.enabled ?? false)) return Translation.tr("Off");
        const on = Bluetooth.devices.values.filter(d => d.connected);
        return on.length === 1 ? on[0].name : on.length > 1 ? Translation.tr("%1 connected").arg(on.length) : Translation.tr("On");
    }

    Item {
        id: wrap
        implicitWidth: 420
        implicitHeight: mainCol.implicitHeight + 24

        GlassWell {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: mainCol.implicitHeight + 24
        }

        ColumnLayout {
            id: mainCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 12; bottomMargin: 12 }
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                MaterialSymbol {
                    text: "space_dashboard"
                    iconSize: 20
                    fill: 1
                    color: Appearance.colors.colPrimary
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        text: Translation.tr("System")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer0
                    }
                    StyledText {
                        text: root.online ? root.networkLabel : Translation.tr("No network connection")
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSubtextGlass
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                RippleButton {
                    implicitWidth: 32
                    implicitHeight: 32
                    buttonRadius: 16
                    colBackground: "transparent"
                    colBackgroundHover: Appearance.ink(0.08)
                    colRipple: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.7)
                    onPressed: {
                        GlobalStates.systemPanelOpen = false;
                        Quickshell.execDetached([Quickshell.shellPath("scripts/open-settings.sh")]);
                    }
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "settings"
                        iconSize: 18
                        color: Appearance.colors.colSubtextGlass
                    }
                    StyledToolTip { text: Translation.tr("Settings") }
                }
            }

            // Consumption
            SectionLabel { label: Translation.tr("Consumption") }
            ResourceMonitorWidget {
                Layout.fillWidth: true
            }

            // Connectivity
            SectionLabel { label: Translation.tr("Connectivity") }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                InfoCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    symbol: Network.materialSymbol
                    title: Network.ethernet ? Translation.tr("Ethernet") : Translation.tr("Wi-Fi")
                    value: root.networkLabel
                    status: root.networkState
                    active: root.online
                    onClicked: {
                        GlobalStates.systemPanelOpen = false;
                        GlobalStates.openControlCenter("wifi");
                    }
                }

                InfoCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    symbol: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                    title: Translation.tr("Bluetooth")
                    value: root.bluetoothState
                    status: BluetoothStatus.enabled ? (BluetoothStatus.connected ? Translation.tr("Connected") : Translation.tr("Ready")) : Translation.tr("Disabled")
                    active: BluetoothStatus.connected
                    onClicked: {
                        GlobalStates.systemPanelOpen = false;
                        GlobalStates.openControlCenter("bluetooth");
                    }
                }
            }

            // Quick toggles
            SectionLabel { label: Translation.tr("Toggles") }
            Item {
                Layout.fillWidth: true
                implicitHeight: togglesColumn.implicitHeight
                ColumnLayout {
                    id: togglesColumn
                    anchors { left: parent.left; right: parent.right }
                    spacing: 8
                    Loader {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: false
                        visible: active
                        active: Config.options.sidebar.quickToggles.style === "classic"
                        sourceComponent: ClassicQuickPanel {}
                        onLoaded: {
                            if (!item) return;
                            item.openAudioOutputPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("sound"); });
                            item.openAudioInputPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("sound"); });
                            item.openBluetoothPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("bluetooth"); });
                            item.openNightLightPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("display"); });
                            item.openWifiPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("wifi"); });
                            item.openMore.connect(() => {});
                        }
                    }
                    Loader {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: true
                        visible: active
                        active: Config.options.sidebar.quickToggles.style === "android"
                        sourceComponent: AndroidQuickPanel { editMode: false }
                        onLoaded: {
                            if (!item) return;
                            item.openAudioOutputPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("sound"); });
                            item.openAudioInputPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("sound"); });
                            item.openBluetoothPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("bluetooth"); });
                            item.openNightLightPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("display"); });
                            item.openWifiPage.connect(() => { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("wifi"); });
                            item.openMore.connect(() => {});
                        }
                    }
                }
            }

            // Quick shortcuts
            SectionLabel { label: Translation.tr("Quick access") }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                QuickAction { symbol: "volume_up"; label: Translation.tr("Sound"); onClicked: { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("sound"); } }
                QuickAction { symbol: "brightness_6"; label: Translation.tr("Display"); onClicked: { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("display"); } }
                QuickAction { symbol: "bolt"; label: Translation.tr("Power"); onClicked: { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter("power"); } }
                QuickAction { symbol: "tune"; label: Translation.tr("Control"); onClicked: { GlobalStates.systemPanelOpen = false; GlobalStates.openControlCenter(""); } }
            }

            // Shell actions
            SectionLabel { label: Translation.tr("Actions") }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                QuickAction {
                    symbol: "refresh"
                    label: Translation.tr("Reload shell")
                    onClicked: {
                        GlobalStates.systemPanelOpen = false;
                        Quickshell.reload(true);
                    }
                }
                QuickAction {
                    symbol: "restart_alt"
                    label: Translation.tr("Reload Hyprland")
                    onClicked: {
                        GlobalStates.systemPanelOpen = false;
                        Quickshell.execDetached(["hyprctl", "reload"]);
                    }
                }
            }
        }
    }

    component SectionLabel: StyledText {
        required property string label
        Layout.fillWidth: true
        Layout.topMargin: 2
        text: label
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.weight: Font.DemiBold
        color: Appearance.colors.colSubtextGlass
    }

    component InfoCard: RippleButton {
        id: card
        required property string symbol
        required property string title
        required property string value
        required property string status
        property bool active: false
        implicitHeight: 84
        buttonRadius: Appearance.rounding.normal
        colBackground: card.active ? ColorUtils.transparentize(Appearance.colors.colPrimary, 0.88) : Appearance.ink(0.04)
        colBackgroundHover: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.82)
        colRipple: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.7)
        StyledToolTip { text: card.title }

        contentItem: Item {
            anchors.fill: parent
            ColumnLayout {
                anchors { fill: parent; margins: 12 }
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    MaterialSymbol {
                        text: card.symbol
                        iconSize: 20
                        fill: card.active ? 1 : 0
                        color: card.active ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: card.title
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.Medium
                        color: Appearance.colors.colSubtextGlass
                        elide: Text.ElideRight
                    }
                    MaterialSymbol {
                        text: "chevron_right"
                        iconSize: 16
                        color: Appearance.colors.colSubtextGlass
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    text: card.value
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colOnLayer0
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: card.status
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: card.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtextGlass
                    elide: Text.ElideRight
                }
            }
        }
    }

    component QuickAction: RippleButton {
        id: action
        required property string symbol
        required property string label
        Layout.fillWidth: true
        implicitHeight: 56
        buttonRadius: Appearance.rounding.small
        colBackground: Appearance.ink(0.04)
        colBackgroundHover: Appearance.ink(0.08)
        colRipple: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.7)
        contentItem: Item {
            anchors.fill: parent
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 4
                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: action.symbol
                    iconSize: 18
                    color: Appearance.colors.colOnLayer0
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: action.label
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtextGlass
                }
            }
        }
    }
}
