import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property var app: null
    property int size: 32

    Layout.preferredWidth: root.size
    Layout.preferredHeight: root.size
    implicitWidth: root.size
    implicitHeight: root.size
    width: root.size
    height: root.size

    readonly property string iconSource: IconUtil.resolveIconSource(root.app?.icon ?? "", root.app?.name ?? "", "application-x-executable")

    onSizeChanged: ServiceLauncher.noteIconSize(root.size)
    Component.onCompleted: ServiceLauncher.noteIconSize(root.size)

    IconImage {
        id: img
        anchors.fill: parent
        source: root.iconSource !== "" ? root.iconSource : Quickshell.iconPath("application-x-executable", "image-missing")
        asynchronous: true
        visible: status === Image.Ready
    }

    Rectangle {
        anchors.fill: parent
        radius: root.size * 0.22
        visible: !img.visible
        color: Qt.alpha(Colors.surfaceText, 0.06)

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: "apps"
            iconSize: Math.round(root.size * 0.56)
            customColor: Qt.alpha(Colors.surfaceText, 0.55)
        }
    }
}
