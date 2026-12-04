pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

Scope {
    id: root

    property bool loaded: false

    Connections {
        target: ServicePolkit
        function onIsActiveChanged() {
            if (ServicePolkit.isActive) {
                unloadTimer.stop();
                root.loaded = true;
            } else {
                unloadTimer.restart();
            }
        }
    }

    Component.onCompleted: {
        if (ServicePolkit.isActive)
            root.loaded = true;
    }

    Timer {
        id: unloadTimer
        interval: 3000
        onTriggered: if (!ServicePolkit.isActive) root.loaded = false
    }

    LazyLoader {
        activeAsync: root.loaded

        component: PanelWindow {
            id: win

            readonly property bool shouldOpen: ServicePolkit.isActive
            property real openProgress: win.shouldOpen ? 1 : 0
            Behavior on openProgress {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            visible: win.shouldOpen || win.openProgress > 0.01
            color: "transparent"
            anchors { top: true; left: true; right: true; bottom: true }

            WlrLayershell.namespace: "quickshell:polkit"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.shouldOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            property bool isAuthenticating: false
            property bool pendingSubmit: false

            readonly property string resolvedIconPath: {
                if (!ServicePolkit.flow || !ServicePolkit.flow.iconName)
                    return "";
                const p = Quickshell.iconPath(ServicePolkit.flow.iconName, true);
                return p ? String(p) : "";
            }

            function acquireFocus() {
                passwordField.forceActiveFocus();
            }

            function submitPassword() {
                if (!ServicePolkit.flow || win.isAuthenticating)
                    return;
                if (ServicePolkit.flow.isResponseRequired === false) {
                    win.pendingSubmit = true;
                    return;
                }
                win.pendingSubmit = false;
                win.isAuthenticating = true;
                ServicePolkit.submit(passwordField.text);
            }

            onVisibleChanged: {
                if (visible) {
                    win.isAuthenticating = false;
                    win.pendingSubmit = false;
                    passwordField.text = "";
                    Qt.callLater(function() { win.acquireFocus(); });
                } else {
                    win.pendingSubmit = false;
                }
            }

            Connections {
                target: ServicePolkit

                function onRequestStarted() {
                    win.isAuthenticating = false;
                    win.pendingSubmit = false;
                    passwordField.text = "";
                    Qt.callLater(function() { win.acquireFocus(); });
                }

                function onAuthenticationFailed() {
                    win.isAuthenticating = false;
                    win.pendingSubmit = false;
                    passwordField.text = "";
                    Qt.callLater(function() { win.acquireFocus(); });
                }

                function onAuthenticationSucceeded() {
                    win.isAuthenticating = false;
                    win.pendingSubmit = false;
                }
            }

            Connections {
                target: ServicePolkit.flow
                ignoreUnknownSignals: true

                function onIsResponseRequiredChanged() {
                    if (ServicePolkit.flow && ServicePolkit.flow.isResponseRequired) {
                        if (win.pendingSubmit && passwordField.text.length > 0 && !win.isAuthenticating)
                            win.submitPassword();
                        else if (win.visible)
                            Qt.callLater(function() { win.acquireFocus(); });
                    }
                }
            }

            Shortcut {
                sequences: ["Escape"]
                enabled: win.visible
                onActivated: ServicePolkit.cancel()
            }

            Shortcut {
                sequences: ["Return", "Enter"]
                enabled: win.visible && passwordField.text.length > 0 && !win.isAuthenticating
                onActivated: win.submitPassword()
            }

            // Scrim
            Rectangle {
                anchors.fill: parent
                color: Qt.alpha(Colors.scrim, 0.45)
                opacity: win.openProgress

                MouseArea {
                    anchors.fill: parent
                    onClicked: ServicePolkit.cancel()
                }
            }

            // Dialog card
            Rectangle {
                id: card
                anchors.centerIn: parent
                width: Math.min(parent.width - 80, 500)
                implicitHeight: content.implicitHeight + 32
                height: implicitHeight
                radius: 8
                color: Colors.surfaceContainerHigh
                border.width: 1
                border.color: Qt.alpha(Colors.outlineVariant, 0.22)
                opacity: win.openProgress
                scale: 0.97 + 0.03 * win.openProgress

                // Prevent scrim click-through
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    id: content
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14

                        Rectangle {
                            Layout.preferredWidth: 56
                            Layout.preferredHeight: 56
                            Layout.alignment: Qt.AlignTop
                            radius: 10
                            color: Colors.primaryContainer

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.width: 1
                                border.color: Qt.alpha(Colors.primary, 0.12)
                            }

                            Image {
                                id: iconImage
                                anchors.fill: parent
                                anchors.margins: 10
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                source: win.resolvedIconPath
                                visible: source !== "" && status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !iconImage.visible
                                text: "shield_lock"
                                font.family: IconFont.family
                                font.pixelSize: 30
                                color: Colors.primaryContainerText
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: (ServicePolkit.flow && ServicePolkit.flow.message)
                                    ? ServicePolkit.flow.message: I18n.t("polkit.polkit_dialog.message_authentication_required", "Authentication required")
                                color: Colors.surfaceText
                                font.pixelSize: 18
                                font.weight: Font.Medium
                                font.family: SettingsConfig.general.displayFont ?? "Titan One"
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                text: (ServicePolkit.flow && ServicePolkit.flow.actionId)
                                    ? ServicePolkit.flow.actionId
                                    : I18n.t("ui.polkit.request", "An application is requesting administrative access.")
                                color: Colors.surfaceVariantText
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                                elide: Text.ElideRight
                                maximumLineCount: 2
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            Layout.alignment: Qt.AlignTop
                            radius: 10
                            color: closeArea.containsMouse ? Qt.alpha(Colors.surfaceVariant, 0.65) : Qt.alpha(Colors.surfaceContainerHighest, 0.5)

                            Text {
                                anchors.centerIn: parent
                                text: "close"
                                font.family: IconFont.family
                                font.pixelSize: 16
                                color: Colors.surfaceVariantText
                            }

                            MouseArea {
                                id: closeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ServicePolkit.cancel()
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: ServicePolkit.errorMessage !== ""
                        implicitHeight: visible ? errorRow.implicitHeight + 12 : 0
                        radius: 6
                        color: Qt.alpha(Colors.errorContainer, 0.45)

                        RowLayout {
                            id: errorRow
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 8

                            Text {
                                text: "error"
                                font.family: IconFont.family
                                font.pixelSize: 16
                                color: Colors.error
                            }

                            Text {
                                Layout.fillWidth: true
                                text: ServicePolkit.errorMessage
                                color: Colors.error
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 12
                        color: Colors.surfaceContainerHighest
                        border.width: passwordField.activeFocus ? 2 : 1
                        border.color: ServicePolkit.errorMessage !== ""
                            ? Colors.error
                            : passwordField.activeFocus ? Colors.primary : Qt.alpha(Colors.outlineVariant, 0.4)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 6
                            spacing: 8

                            Text {
                                text: "key"
                                font.family: IconFont.family
                                font.pixelSize: 18
                                color: passwordField.activeFocus ? Colors.primary : Colors.outline
                            }

                            CustomShapeInput {
                                id: passwordField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                placeholderText: {
                                    if (ServicePolkit.flow && ServicePolkit.flow.inputPrompt) {
                                        let p = ServicePolkit.flow.inputPrompt.trim();
                                        if (p.endsWith(":"))
                                            p = p.slice(0, -1);
                                        return p;
                                    }
                                    return "Password";
                                }
                                placeholderColor: Colors.outline
                                placeholderSize: 13
                                accentColor: ServicePolkit.errorMessage !== "" ? Colors.error : Colors.primary
                                enabled: !win.isAuthenticating

                                onAccepted: win.submitPassword()
                            }

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                radius: 15
                                color: submitArea.containsMouse && !win.isAuthenticating
                                    ? Colors.primary
                                    : Qt.alpha(Colors.primary, 0.16)
                                opacity: passwordField.text.length > 0 ? 1 : 0.45

                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: submitIcon
                                    anchors.centerIn: parent
                                    text: win.isAuthenticating ? "progress_activity" : "arrow_forward"
                                    font.family: IconFont.family
                                    font.pixelSize: 18
                                    color: submitArea.containsMouse && !win.isAuthenticating
                                        ? Colors.primaryText
                                        : Colors.primary
                                    rotation: 0

                                    RotationAnimation on rotation {
                                        running: win.isAuthenticating
                                        from: 0; to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        onStopped: submitIcon.rotation = 0
                                    }
                                }

                                MouseArea {
                                    id: submitArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: passwordField.text.length > 0 && !win.isAuthenticating
                                    onClicked: win.submitPassword()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
