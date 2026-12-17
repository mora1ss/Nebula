import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root

    property var app: null
    property int size: 32
    readonly property string iconSource: IconUtil.getDesktopIconPath(root.app?.icon || root.app?.id || "")

    Layout.preferredWidth: root.size
    Layout.preferredHeight: root.size
    width: root.size
    height: root.size
    onSizeChanged: ServiceLauncher.noteIconSize(root.size)
    Component.onCompleted: ServiceLauncher.noteIconSize(root.size)

    Image {
        id: iconImage
        anchors.fill: parent
        source: root.iconSource
        sourceSize.width: root.size
        sourceSize.height: root.size
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        visible: root.iconSource !== "" && status === Image.Ready
    }

    Rectangle {
        anchors.fill: parent
        visible: root.iconSource === "" || iconImage.status === Image.Error
        radius: Math.round(root.size * 0.28)
        color: Colors.surfaceContainerHighest

        MaterialIconSymbol {
            anchors.centerIn: parent
            content: "apps"
            iconSize: Math.round(root.size * 0.5)
            customColor: Colors.primary
        }
    }
}
