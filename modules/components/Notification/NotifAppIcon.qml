import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.customComponents

Item {
    id: root

    property string appIcon: ""
    property string appName: ""
    property string symbol: ""
    property string fallbackSymbol: "notifications"
    property int size: 36
    property real radius: size * 0.28
    property real iconMargin: size * 0.16
    property real symbolSize: size * 0.5
    property color backgroundColor: root.symbol !== "" ? Colors.primaryContainer : Qt.alpha(Colors.primary, 0.12)
    property color symbolColor: Colors.primaryContainerText
    property bool showBackground: true

    readonly property string resolvedSource: root.symbol !== ""
        ? ""
        : IconUtil.resolveIconSource(root.appIcon, root.appName, "application-x-executable")

    implicitWidth: root.size
    implicitHeight: root.size
    width: root.size
    height: root.size

    property bool hideBackgroundWhenReady: false
    readonly property bool iconReady: img.status === Image.Ready

    Rectangle {
        anchors.fill: parent
        visible: root.showBackground && (root.symbol !== "" || !root.iconReady || !root.hideBackgroundWhenReady)
        radius: root.radius
        color: root.backgroundColor
    }

    IconImage {
        id: img
        anchors.fill: parent
        anchors.margins: root.symbol !== "" ? 0 : root.iconMargin
        source: root.resolvedSource
        asynchronous: true
        visible: root.symbol === "" && status === Image.Ready
    }

    MaterialIconSymbol {
        anchors.centerIn: parent
        content: root.symbol !== "" ? root.symbol : root.fallbackSymbol
        iconSize: root.symbolSize
        customColor: root.symbolColor
        visible: root.symbol !== "" || img.status !== Image.Ready
    }
}
