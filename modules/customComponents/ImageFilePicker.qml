pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt.labs.folderlistmodel
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Popup {
    id: root

    property string pickerTitle: "Select image"
    property url selectedUrl: ""
    property string currentFolder: {
        const home = Quickshell.env("HOME") ?? ""
        const pic = home + "/Pictures"
        return pic
    }
    property var nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif", "*.PNG", "*.JPG", "*.JPEG", "*.WEBP", "*.GIF"]

    signal accepted(string path)

    function openPicker(startPath) {
        let p = startPath || ""
        if (p !== "") {
            p = p.replace(/^file:\/\//, "")
            const lastSlash = p.lastIndexOf("/")
            if (lastSlash > 0)
                p = p.substring(0, lastSlash)
        }
        if (p === "")
            p = root.currentFolder
        folderModel.folder = "file://" + p
        root.selectedUrl = ""
        root.open()
    }

    function cleanPath(urlOrPath) {
        return String(urlOrPath || "").replace(/^file:\/\//, "")
    }

    function fileName(path) {
        const p = root.cleanPath(path)
        const i = p.lastIndexOf("/")
        return i >= 0 ? p.substring(i + 1) : p
    }

    function parentFolder(folderUrl) {
        const p = root.cleanPath(folderUrl)
        if (p === "/" || p === "")
            return p
        const i = p.lastIndexOf("/")
        return i <= 0 ? "/" : p.substring(0, i)
    }

    function isImage(fileNameText) {
        const n = (fileNameText || "").toLowerCase()
        return n.endsWith(".png") || n.endsWith(".jpg") || n.endsWith(".jpeg") || n.endsWith(".webp") || n.endsWith(".gif")
    }

    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    padding: 0
    margins: 24

    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: Math.min(parent.width - 48, 860)
    height: Math.min(parent.height - 48, 620)

    onOpened: {
        GlobalStates.fileDialogOpen = true
        forceActiveFocus()
    }
    onClosed: {
        GlobalStates.fileDialogOpen = false
    }

    Overlay.modal: Rectangle {
        color: Qt.alpha(Colors.scrim, 0.45)
    }

    background: Rectangle {
        radius: 16
        color: Colors.surfaceContainerHigh
        border.width: 1
        border.color: Qt.alpha(Colors.outlineVariant, 0.22)
    }

    contentItem: Item {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    radius: 12
                    color: Colors.primaryContainer

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "photo_library"
                        iconSize: 24
                        customColor: Colors.primaryContainerText
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: root.pickerTitle
                        color: Colors.surfaceText
                        font.pixelSize: 18
                        font.weight: Font.Medium
                        font.family: SettingsConfig.general.displayFont ?? "Titan One"
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.cleanPath(folderModel.folder)
                        color: Colors.surfaceVariantText
                        font.pixelSize: 12
                        elide: Text.ElideMiddle
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 6
                    color: closeArea.containsMouse ? Qt.alpha(Colors.surfaceVariant, 0.65) : "transparent"

                    MaterialIconSymbol {
                        anchors.centerIn: parent
                        content: "close"
                        iconSize: 18
                        customColor: Colors.surfaceVariantText
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                M3Button {
                    size: "small"
                    variant: "tonal"
                    icon: "arrow_upward"
                    label: I18n.t("custom.image_file_picker.label_up", "Up")
                    enabled: root.cleanPath(folderModel.folder) !== "/"
                    onClicked: folderModel.folder = "file://" + root.parentFolder(folderModel.folder)
                }

                M3Button {
                    size: "small"
                    variant: "text"
                    icon: "home"
                    label: I18n.t("custom.image_file_picker.label_home", "Home")
                    onClicked: folderModel.folder = "file://" + (Quickshell.env("HOME") ?? "/")
                }

                M3Button {
                    size: "small"
                    variant: "text"
                    icon: "image"
                    label: I18n.t("custom.image_file_picker.label_pictures", "Pictures")
                    onClicked: folderModel.folder = "file://" + (Quickshell.env("HOME") ?? "") + "/Pictures"
                }

                M3Button {
                    size: "small"
                    variant: "text"
                    icon: "wallpaper"
                    label: I18n.t("custom.image_file_picker.label_wallpapers", "Wallpapers")
                    onClicked: folderModel.folder = "file://" + (Quickshell.env("HOME") ?? "") + "/Pictures/Wallpapers"
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: folderModel.count + " items"
                    color: Colors.outline
                    font.pixelSize: 12
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 12
                color: Qt.alpha(Colors.surfaceContainer, 0.55)
                border.width: 1
                border.color: Qt.alpha(Colors.outlineVariant, 0.16)
                clip: true

                GridView {
                    id: grid
                    anchors.fill: parent
                    anchors.margins: 10
                    cellWidth: 150
                    cellHeight: 150
                    model: folderModel
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Item {
                        id: fileDelegate
                        required property string fileName
                        required property string filePath
                        required property url fileUrl
                        required property bool fileIsDir

                        width: grid.cellWidth
                        height: grid.cellHeight

                        readonly property bool selected: !fileIsDir && String(root.selectedUrl) === String(fileUrl)
                        readonly property bool imageFile: !fileIsDir && root.isImage(fileName)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            radius: 6
                            color: fileDelegate.selected ? Qt.alpha(Colors.primaryContainer, 0.75)
                                 : hoverArea.containsMouse ? Qt.alpha(Colors.surfaceContainerHighest, 0.8)
                                 : "transparent"
                            border.width: fileDelegate.selected ? 2 : 0
                            border.color: Colors.primary

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 8
                                    color: fileDelegate.fileIsDir ? Qt.alpha(Colors.secondaryContainer, 0.45)
                                         : Qt.alpha(Colors.surfaceContainerHighest, 0.7)
                                    clip: true

                                    MaterialIconSymbol {
                                        anchors.centerIn: parent
                                        visible: fileDelegate.fileIsDir || !fileDelegate.imageFile
                                        content: fileDelegate.fileIsDir ? "folder" : "image"
                                        iconSize: 34
                                        customColor: fileDelegate.fileIsDir ? Colors.secondary : Colors.outline
                                    }

                                    Image {
                                        anchors.fill: parent
                                        visible: fileDelegate.imageFile
                                        source: fileDelegate.imageFile ? fileDelegate.fileUrl : ""
                                        sourceSize: Qt.size(256, 256)
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectCrop
                                        cache: true
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: fileDelegate.fileName
                                    color: Colors.surfaceText
                                    font.pixelSize: 11
                                    elide: Text.ElideMiddle
                                    horizontalAlignment: Text.AlignHCenter
                                    maximumLineCount: 1
                                }
                            }

                            MouseArea {
                                id: hoverArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (fileDelegate.fileIsDir) return
                                    if (fileDelegate.imageFile)
                                        root.selectedUrl = fileDelegate.fileUrl
                                }
                                onDoubleClicked: {
                                    if (fileDelegate.fileIsDir) {
                                        folderModel.folder = fileDelegate.fileUrl
                                        return
                                    }
                                    if (fileDelegate.imageFile) {
                                        root.selectedUrl = fileDelegate.fileUrl
                                        root.accepted(root.cleanPath(fileDelegate.fileUrl))
                                        root.close()
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: folderModel.count === 0
                        text: I18n.t("custom.image_file_picker.text_no_images_or_folders_here", "No images or folders here")
                        color: Colors.outline
                        font.pixelSize: 14
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: root.selectedUrl !== "" ? root.fileName(root.selectedUrl) : "Select an image"
                    color: root.selectedUrl !== "" ? Colors.surfaceText : Colors.outline
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }

                M3Button {
                    size: "small"
                    variant: "text"
                    label: I18n.t("custom.image_file_picker.label_cancel", "Cancel")
                    onClicked: {
                        root.rejected()
                        root.close()
                    }
                }

                M3Button {
                    size: "small"
                    variant: "filled"
                    icon: "check"
                    label: I18n.t("custom.image_file_picker.label_select", "Select")
                    enabled: root.selectedUrl !== ""
                    onClicked: {
                        root.accepted(root.cleanPath(root.selectedUrl))
                        root.close()
                    }
                }
            }
        }
    }

    FolderListModel {
        id: folderModel
        showDirs: true
        showFiles: true
        showDotAndDotDot: false
        showHidden: false
        nameFilters: root.nameFilters
        sortField: FolderListModel.Name
        sortReversed: false
    }
}
