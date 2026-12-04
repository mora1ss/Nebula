import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import SddmComponents 2.0
import "i18n.js" as I18n

Rectangle {
    id: root
    width: Screen.width
    height: Screen.height
    color: "#111318"

    readonly property real u: Math.min(width / 1920, height / 1080)
    readonly property real s: height / 768

    property bool isQuickshell: typeof sddm === "undefined" || sddm.hostName === undefined
    property int sessionIndex: (typeof sessionModel !== "undefined" && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    property int userIndex: (typeof userModel !== "undefined" && userModel.lastIndex >= 0) ? userModel.lastIndex : 0
    property bool busy: false
    property bool failed: false
    property int failedAttempts: 0
    property bool capsLockOn: typeof keyboard !== "undefined" ? keyboard.capsLock : false
    property var now: new Date()

    readonly property string themeMode: (typeof config !== "undefined" && config.mode) ? String(config.mode).toLowerCase() : "dark"
    readonly property bool isDark: themeMode !== "light"

    // Nebula dark palette (veil-inspired)
    readonly property color cText: "#e1e2e9"
    readonly property color cSub: "#c3c6cf"
    readonly property color cMuted: "#8d9199"
    readonly property color cPrimary: "#a8c7fa"
    readonly property color cOnPrimary: "#062e6f"
    readonly property color cPrimaryContainer: "#244777"
    readonly property color cOnPrimaryContainer: "#d6e3ff"
    readonly property color cSurface: Qt.rgba(0.098, 0.11, 0.125, 0.55)
    readonly property color cSurfaceSolid: "#191c20"
    readonly property color cField: Qt.rgba(0.882, 0.886, 0.914, 0.12)
    readonly property color cFieldIdle: Qt.rgba(0.882, 0.886, 0.914, 0.20)
    readonly property color cError: "#ffb4ab"
    readonly property color cErrorContainer: "#93000a"
    readonly property color cOnError: "#690005"
    readonly property color shade: "#111318"

    FontLoader { id: rubikFont; source: "fonts/Rubik[wght].ttf" }
    FontLoader { id: titanFont; source: "fonts/TitanOne-Regular.ttf" }
    readonly property string sans: rubikFont.status === FontLoader.Ready ? rubikFont.name : "Rubik"
    readonly property string displayFont: titanFont.status === FontLoader.Ready ? titanFont.name : sans

    readonly property var icons: ({
        "power": "<path d='M18.36 6.64a9 9 0 1 1-12.73 0'/><line x1='12' y1='2' x2='12' y2='12'/>",
        "reboot": "<polyline points='23 4 23 10 17 10'/><path d='M20.49 15a9 9 0 1 1-2.12-9.36L23 10'/>",
        "sleep": "<path d='M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z'/>",
        "user": "<path d='M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/>",
        "session": "<circle cx='12' cy='12' r='3'/><path d='M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1 0 2.83 2 2 0 0 1-2.83 0l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-2 2 2 2 0 0 1-2-2v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 0 1-2.83 0 2 2 0 0 1 0-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1-2-2 2 2 0 0 1 2-2h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 0-2.83 2 2 0 0 1 2.83 0l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 2-2 2 2 0 0 1 2 2v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 0 1 2.83 0 2 2 0 0 1 0 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 2 2 2 2 0 0 1-2 2h-.09a1.65 1.65 0 0 0-1.51 1z'/>",
        "arrow": "<line x1='5' y1='12' x2='19' y2='12'/><polyline points='12 5 19 12 12 19'/>",
        "close": "<line x1='18' y1='6' x2='6' y2='18'/><line x1='6' y1='6' x2='18' y2='18'/>",
        "caps": "<path d='M12 2L3 11h5v4h8v-4h5z'/><rect x='8' y='18' width='8' height='3' rx='1'/>"
    })

    function iconSource(name) {
        const p = icons[name] || ""
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'>" + p + "</svg>"
    }

    function userName() {
        return (userHelper.currentItem && userHelper.currentItem.uName) ? userHelper.currentItem.uName : (typeof userModel !== "undefined" && userModel.lastUser ? userModel.lastUser : "User")
    }
    function userLogin() {
        return (userHelper.currentItem && userHelper.currentItem.uLogin) ? userHelper.currentItem.uLogin : (typeof userModel !== "undefined" && userModel.lastUser ? userModel.lastUser : "user")
    }
    function userIcon() {
        const i = (userHelper.currentItem && userHelper.currentItem.uIcon) ? userHelper.currentItem.uIcon : ""
        if (i !== "") return i
        const login = userLogin()
        if (login !== "" && login !== "user") {
            const faces = [
                "file:///var/lib/AccountsService/icons/" + login,
                "file:///home/" + login + "/.face.icon",
                "file:///home/" + login + "/.face"
            ]
            for (let f = 0; f < faces.length; f++)
                if (faces[f] !== "") return faces[f]
        }
        return ""
    }
    function sessionName() {
        return (sessionHelper.currentItem && sessionHelper.currentItem.sName) ? sessionHelper.currentItem.sName : I18n.tr("ui.sddm.session", "Session")
    }

    function greeting() {
        const h = now.getHours()
        if (h < 5) return I18n.tr("ui.sddm.greeting_still_up", "Still up")
        if (h < 12) return I18n.tr("ui.sddm.greeting_morning", "Good morning")
        if (h < 17) return I18n.tr("ui.sddm.greeting_afternoon", "Good afternoon")
        if (h < 22) return I18n.tr("ui.sddm.greeting_evening", "Good evening")
        return I18n.tr("ui.sddm.greeting_night", "Good night")
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    ListView {
        id: sessionHelper
        model: typeof sessionModel !== "undefined" ? sessionModel : null
        currentIndex: root.sessionIndex
        opacity: 0
        width: 100
        height: 100
        z: -100
        delegate: Item { property string sName: model.name || "" }
    }
    ListView {
        id: userHelper
        model: typeof userModel !== "undefined" ? userModel : null
        currentIndex: root.userIndex
        opacity: 0
        width: 100
        height: 100
        z: -100
        delegate: Item {
            property string uName: model.realName || model.name || ""
            property string uLogin: model.name || ""
            property string uIcon: model.icon || ""
        }
    }

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null
        function onLoginFailed() {
            busyGuard.stop()
            root.busy = false
            root.failed = true
            root.failedAttempts += 1
            passInput.text = ""
            shakeAnim.restart()
            errTimer.restart()
            passInput.forceActiveFocus()
        }
        function onLoginSucceeded() {
            busyGuard.stop()
            root.busy = false
        }
    }

    Timer { id: errTimer; interval: 3500; onTriggered: root.failed = false }
    Timer { id: focusTimer; interval: 250; running: true; onTriggered: passInput.forceActiveFocus() }
    Timer { id: busyGuard; interval: 15000; onTriggered: { root.busy = false; passInput.forceActiveFocus() } }

    Component.onCompleted: {
        if (typeof keyboard !== "undefined" && keyboard.enabled !== undefined) {
            try { keyboard.enabled = true } catch(e) {}
        }
        passInput.forceActiveFocus()
    }

    // Background
    Image {
        id: wallpaper
        anchors.fill: parent
        source: (typeof config !== "undefined" && config.background) ? config.background : "assets/nebula-default.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
    }

    // Veil gradient overlay
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.00; color: Qt.alpha(root.shade, 0.30) }
            GradientStop { position: 0.18; color: Qt.alpha(root.shade, 0.00) }
            GradientStop { position: 0.40; color: Qt.alpha(root.shade, 0.00) }
            GradientStop { position: 0.64; color: Qt.alpha(root.shade, 0.55) }
            GradientStop { position: 1.00; color: Qt.alpha(root.shade, 0.92) }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: passInput.forceActiveFocus()
    }

    component Ico: Item {
        id: ico
        property string name: "power"
        property color tint: root.cText
        property real size: 20
        width: size; height: size
        Image {
            id: icoImg
            anchors.fill: parent
            source: root.iconSource(ico.name)
            sourceSize.width: Math.max(1, ico.size * 2)
            sourceSize.height: Math.max(1, ico.size * 2)
            visible: false
        }
        MultiEffect {
            anchors.fill: icoImg
            source: icoImg
            brightness: 1.0
            colorization: 1.0
            colorizationColor: ico.tint
        }
    }

    // Left bottom: date + clock
    ColumnLayout {
        id: leftBlock
        x: 112 * root.u
        y: root.height - implicitHeight - 104 * root.u
        spacing: 0

        Text {
            text: (Qt.formatDate(root.now, "dddd, d MMMM")).toUpperCase()
            font.family: root.sans
            font.pixelSize: Math.round(30 * root.u)
            font.weight: Font.Medium
            font.letterSpacing: 4 * root.u
            color: root.cSub
            renderType: Text.NativeRendering
        }

        Item { Layout.preferredHeight: 2 * root.u }

        Row {
            id: clockRow
            Layout.leftMargin: -10 * root.u
            spacing: 0
            baselineOffset: hourText.baselineOffset

            FontMetrics {
                id: clockFm
                font.family: root.displayFont
                font.pixelSize: Math.round(300 * root.u)
                font.weight: Font.DemiBold
            }

            readonly property int h24: root.now.getHours()
            readonly property string hourStr: {
                const h = h24 % 12 === 0 ? 12 : h24 % 12
                return String(h)
            }
            readonly property string minStr: Qt.formatTime(root.now, "mm")
            readonly property rect zeroBox: clockFm.tightBoundingRect("0")
            readonly property rect colonBox: clockFm.tightBoundingRect(":")
            readonly property real colonShift: Math.round((zeroBox.y + zeroBox.height / 2) - (colonBox.y + colonBox.height / 2))

            Text {
                id: hourText
                text: clockRow.hourStr
                font.family: root.displayFont
                font.pixelSize: Math.round(300 * root.u)
                font.weight: Font.DemiBold
                font.letterSpacing: -13 * root.u
                color: root.cText
                renderType: Text.NativeRendering
                lineHeight: 0.86
            }
            Text {
                id: colonText
                text: ":"
                y: clockRow.colonShift
                font.family: root.displayFont
                font.pixelSize: Math.round(300 * root.u)
                font.weight: Font.DemiBold
                font.letterSpacing: -13 * root.u
                color: root.cText
                renderType: Text.NativeRendering
                lineHeight: 0.86
            }
            Text {
                id: minuteText
                text: clockRow.minStr
                font.family: root.displayFont
                font.pixelSize: Math.round(300 * root.u)
                font.weight: Font.DemiBold
                font.letterSpacing: -13 * root.u
                color: root.cText
                renderType: Text.NativeRendering
                lineHeight: 0.86
            }
        }
    }

    // Right bottom: power, user, password
    ColumnLayout {
        id: rightBlock
        x: root.width - width - 112 * root.u
        y: root.height - implicitHeight - 104 * root.u
        width: 520 * root.u
        spacing: 22 * root.u

        // Power actions
        Row {
            Layout.alignment: Qt.AlignRight
            spacing: 14 * root.u

            component PowerBtn: Rectangle {
                id: pbtn
                property string iconName: "power"
                property string label: I18n.tr("ui.sddm.power", "Power")
                property var cmd: function() {}
                property bool enabledBtn: true
                property int confirmState: 0 // 0 idle, 1 armed
                width: 64 * root.u
                height: 64 * root.u
                radius: height / 2
                color: !enabledBtn ? Qt.alpha(root.cSurface, 0.25)
                     : confirmState === 1 ? root.cErrorContainer
                     : pma.containsMouse ? Qt.alpha("#41484d", 0.8)
                     : Qt.alpha(root.cSurfaceSolid, 0.5)
                opacity: enabledBtn ? 1 : 0.45
                scale: pma.pressed ? 0.96 : 1.0
                Behavior on color { ColorAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                Ico {
                    anchors.centerIn: parent
                    name: pbtn.confirmState === 1 ? "close" : pbtn.iconName
                    tint: pbtn.confirmState === 1 ? root.cError : root.cText
                    size: 28 * root.u
                }

                MouseArea {
                    id: pma
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: pbtn.enabledBtn
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (pbtn.confirmState === 0) {
                            pbtn.confirmState = 1
                            confirmTimer.restart()
                        } else {
                            pbtn.confirmState = 0
                            confirmTimer.stop()
                            pbtn.cmd()
                        }
                    }
                }

                Timer {
                    id: confirmTimer
                    interval: 4000
                    onTriggered: pbtn.confirmState = 0
                }

                ToolTipLike {
                    visible: pma.containsMouse
                    text: pbtn.confirmState === 1 ? I18n.trArgs("ui.sddm.click_again", { label: pbtn.label }) : pbtn.label
                }
            }

            PowerBtn {
                iconName: "sleep"
                label: I18n.tr("ui.sddm.suspend", "Suspend")
                enabledBtn: root.isQuickshell || (typeof sddm !== "undefined" && sddm.canSuspend)
                cmd: function() { if (!root.isQuickshell && typeof sddm !== "undefined") sddm.suspend() }
            }
            PowerBtn {
                iconName: "reboot"
                label: I18n.tr("ui.sddm.reboot", "Reboot")
                enabledBtn: root.isQuickshell || (typeof sddm !== "undefined" && sddm.canReboot)
                cmd: function() { if (!root.isQuickshell && typeof sddm !== "undefined") sddm.reboot() }
            }
            PowerBtn {
                iconName: "power"
                label: I18n.tr("ui.sddm.power_off", "Power off")
                enabledBtn: root.isQuickshell || (typeof sddm !== "undefined" && sddm.canPowerOff)
                cmd: function() { if (!root.isQuickshell && typeof sddm !== "undefined") sddm.powerOff() }
            }
        }

        // User
        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: 18 * root.u

            ColumnLayout {
                spacing: 0
                Text {
                    Layout.alignment: Qt.AlignRight
                    text: root.userName()
                    font.family: root.sans
                    font.pixelSize: Math.round(32 * root.u)
                    font.weight: Font.DemiBold
                    color: root.cText
                    renderType: Text.NativeRendering
                }
                Text {
                    Layout.alignment: Qt.AlignRight
                    text: root.isQuickshell ? I18n.tr("ui.sddm.sign_in", "Sign in to continue") : root.greeting()
                    font.family: root.sans
                    font.pixelSize: Math.round(19 * root.u)
                    font.weight: Font.Normal
                    color: root.cSub
                    renderType: Text.NativeRendering
                }
            }

            Item {
                Layout.preferredWidth: 80 * root.u
                Layout.preferredHeight: 80 * root.u
                visible: true

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.alpha(root.cPrimary, 0.18)
                }

                property var avatarCandidates: {
                    const out = []
                    const i = (userHelper.currentItem && userHelper.currentItem.uIcon) ? userHelper.currentItem.uIcon : ""
                    if (i !== "") out.push(i)
                    const login = root.userLogin()
                    if (login !== "" && login !== "user") {
                        out.push("file:///var/lib/AccountsService/icons/" + login)
                        out.push("file:///home/" + login + "/.face.icon")
                        out.push("file:///home/" + login + "/.face")
                    }
                    return out
                }
                property int avatarCandidateIndex: 0
                onAvatarCandidatesChanged: avatarCandidateIndex = 0

                Image {
                    id: avatarImg
                    anchors.fill: parent
                    source: parent.avatarCandidates.length > parent.avatarCandidateIndex ? parent.avatarCandidates[parent.avatarCandidateIndex] : ""
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    asynchronous: true
                    visible: status === Image.Ready
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: avatarMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }
                    onStatusChanged: {
                        if (status === Image.Error && parent.avatarCandidateIndex < parent.avatarCandidates.length - 1)
                            parent.avatarCandidateIndex += 1
                    }
                }
                Item {
                    id: avatarMask
                    anchors.fill: parent
                    layer.enabled: true
                    visible: false
                    Rectangle { anchors.fill: parent; radius: width / 2 }
                }

                Ico {
                    anchors.centerIn: parent
                    visible: avatarImg.status !== Image.Ready
                    name: "user"
                    tint: root.cPrimary
                    size: 34 * root.u
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4 * root.u
                    radius: width / 2
                    color: "transparent"
                    border.width: 3 * root.u
                    border.color: root.failed ? root.cError : root.cPrimary
                    Behavior on border.color { ColorAnimation { duration: 180 } }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (typeof userModel !== "undefined" && ((userModel.count !== undefined && userModel.count > 1) || (userModel.rowCount !== undefined && userModel.rowCount() > 1))) {
                            const uc = userModel.count !== undefined ? userModel.count : userModel.rowCount(); root.userIndex = (userHelper.currentIndex + 1) % uc; userHelper.currentIndex = root.userIndex
                        }
                        passInput.forceActiveFocus()
                    }
                }
            }
        }

        // Password field (split style)
        Item {
            id: passWrap
            Layout.fillWidth: true
            Layout.preferredHeight: 76 * root.u + 22 * root.u

            property bool ok: false

            Item {
                id: passField
                width: parent.width
                height: 76 * root.u
                transform: Translate { id: shakeX; x: 0 }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: shakeX; property: "x"; to: -10; duration: 45 }
                    NumberAnimation { target: shakeX; property: "x"; to: 10; duration: 45 }
                    NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 45 }
                    NumberAnimation { target: shakeX; property: "x"; to: 8; duration: 45 }
                    NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 45 }
                }

                Rectangle {
                    id: fieldBg
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: submitBtn.left
                    anchors.rightMargin: 3 * root.u
                    radius: height / 2
                    topRightRadius: 8 * root.u
                    bottomRightRadius: 8 * root.u
                    color: root.failed ? Qt.alpha(root.cErrorContainer, 0.45) : root.cField
                    border.width: passInput.activeFocus ? 2 : 1.5
                    border.color: root.failed ? root.cError : passInput.activeFocus ? root.cPrimary : root.cFieldIdle
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 24 * root.u
                        anchors.rightMargin: 14 * root.u
                        spacing: 10 * root.u

                        Item {
                            id: passInputWrap
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property var shapeNames: ["circle","square","squircle","diamond","triangle","pentagon","hexagon","octagon","heart","star5","pill","arch","clover4","cookie4","cookie6","cookie9","cookie12","flower","puffy","bun","ghostish","sunny","verySunny","burst","softBurst","boom","softBoom","pixelCircle","pixelTriangle"]

                            ListModel { id: shapesModel }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("ui.sddm.password", "Password")
                                font.family: root.sans
                                font.pixelSize: Math.round(24 * root.u)
                                color: Qt.alpha(root.cText, 0.6)
                                visible: passInput.text.length === 0 && !passInput.activeFocus
                            }

                            ListView {
                                id: shapesView
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 30 * root.u
                                orientation: Qt.Horizontal
                                spacing: 5 * root.u
                                clip: true
                                interactive: false
                                model: shapesModel

                                onCountChanged: Qt.callLater(positionViewAtEnd)

                                delegate: Item {
                                    id: shapeDelegate
                                    required property int index
                                    required property int shapeIndex
                                    width: 30 * root.u
                                    height: 30 * root.u

                                    property int currentShape: shapeIndex
                                    property real shapeScale: 1.0

                                    NebulaShape {
                                        id: shapeItem
                                        anchors.centerIn: parent
                                        implicitSize: 30 * root.u
                                        shapeName: passInputWrap.shapeNames[shapeDelegate.currentShape] || "circle"
                                        color: root.cText
                                        scale: shapeDelegate.shapeScale
                                        Behavior on scale { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                    }

                                    Timer {
                                        interval: 100
                                        running: true
                                        repeat: false
                                        onTriggered: {
                                            shapeDelegate.currentShape = 0
                                            shapeDelegate.shapeScale = 0.62
                                        }
                                    }
                                }

                                footer: Item {
                                    width: 8 * root.u
                                    height: 30 * root.u
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 2 * root.u
                                        height: 24 * root.u
                                        radius: 1
                                        color: root.cPrimary
                                        visible: passInput.activeFocus
                                        SequentialAnimation on opacity {
                                            running: passInput.activeFocus
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0; duration: 500; easing.type: Easing.InOutSine }
                                            NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutSine }
                                        }
                                    }
                                }
                            }

                            TextInput {
                                id: passInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 20
                                color: "transparent"
                                echoMode: TextInput.Password
                                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                                selectionColor: "transparent"
                                selectedTextColor: "transparent"
                                cursorDelegate: Item {}
                                clip: true
                                enabled: !root.busy
                                focus: true
                                selectByMouse: false

                                property int trackedLength: 0
                                onLengthChanged: {
                                    if (length > trackedLength) {
                                        for (let i = 0; i < length - trackedLength; i++) {
                                            const idx = (shapesModel.count % (passInputWrap.shapeNames.length - 1)) + 1
                                            shapesModel.append({ shapeIndex: idx })
                                        }
                                    } else {
                                        for (let i = 0; i < trackedLength - length; i++)
                                            if (shapesModel.count > 0)
                                                shapesModel.remove(shapesModel.count - 1)
                                    }
                                    trackedLength = length
                                }
                                onTextChanged: root.failed = false
                                onAccepted: doLogin()
                                Keys.onEscapePressed: passInput.text = ""
                            }
                        }

                        Rectangle {
                            visible: root.capsLockOn
                            Layout.preferredWidth: capsRow.implicitWidth + 18 * root.u
                            Layout.preferredHeight: 30 * root.u
                            radius: height / 2
                            color: Qt.alpha("#ffcc6a", 0.2)
                            Row {
                                id: capsRow
                                anchors.centerIn: parent
                                spacing: 6 * root.u
                                Ico { name: "caps"; tint: "#ffcc6a"; size: 15 * root.u; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: I18n.tr("ui.sddm.caps", "Caps"); font.family: root.sans; font.pixelSize: Math.round(11 * root.u); font.weight: Font.Bold; color: "#ffcc6a"; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                }

                Rectangle {
                    id: submitBtn
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 76 * root.u
                    radius: height / 2
                    topLeftRadius: 8 * root.u
                    bottomLeftRadius: 8 * root.u
                    color: !submitMa.enabled ? Qt.alpha(root.cPrimary, 0.5)
                         : submitMa.pressed ? Qt.darker(root.cPrimary, 1.15)
                         : submitMa.containsMouse ? Qt.lighter(root.cPrimary, 1.08)
                         : root.cPrimary
                    scale: submitMa.pressed ? 0.97 : 1.0
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on scale { NumberAnimation { duration: 100 } }

                    Ico {
                        anchors.centerIn: parent
                        visible: !root.busy
                        name: "arrow"
                        tint: root.cOnPrimary
                        size: 24 * root.u
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: root.busy
                        text: "…"
                        font.family: root.sans
                        font.pixelSize: Math.round(28 * root.u)
                        font.weight: Font.Bold
                        color: root.cOnPrimary
                    }

                    MouseArea {
                        id: submitMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.busy
                        onClicked: doLogin()
                    }
                }
            }

            Text {
                anchors.top: passField.bottom
                anchors.topMargin: 6 * root.u
                anchors.left: parent.left
                anchors.leftMargin: 8 * root.u
                text: root.failed ? (root.failedAttempts > 1 ? I18n.trArgs("ui.sddm.wrong_password_attempt", { count: root.failedAttempts }) : I18n.tr("ui.sddm.wrong_password_try_again", "Wrong password — try again")) : ""
                font.family: root.sans
                font.pixelSize: Math.round(12 * root.u)
                font.weight: Font.Medium
                color: root.cError
                opacity: root.failed ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
        }

        // Session selector (subtle)
        Row {
            Layout.alignment: Qt.AlignRight
            spacing: 8 * root.u
            visible: typeof sessionModel !== "undefined" && ((sessionModel.count !== undefined && sessionModel.count > 1) || (sessionModel.rowCount !== undefined && sessionModel.rowCount() > 1))

            Rectangle {
                width: sessRow.implicitWidth + 24 * root.u
                height: 34 * root.u
                radius: height / 2
                color: sessMa.containsMouse ? Qt.alpha(root.cSurfaceSolid, 0.7) : Qt.alpha(root.cSurfaceSolid, 0.45)
                Behavior on color { ColorAnimation { duration: 140 } }
                Row {
                    id: sessRow
                    anchors.centerIn: parent
                    spacing: 8 * root.u
                    Ico { name: "session"; tint: root.cSub; size: 14 * root.u; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: root.sessionName(); font.family: root.sans; font.pixelSize: Math.round(13 * root.u); color: root.cSub; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: sessMa
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (typeof sessionModel !== "undefined" && sessionModel.count > 0) {
                            const sc = sessionModel.count !== undefined ? sessionModel.count : sessionModel.rowCount(); root.sessionIndex = (sessionHelper.currentIndex + 1) % sc; sessionHelper.currentIndex = root.sessionIndex
                        }
                        passInput.forceActiveFocus()
                    }
                }
            }
        }
    }

    // Simple tooltip
    component ToolTipLike: Rectangle {
        property string text: ""
        visible: false
        z: 100
        anchors.bottom: parent.top
        anchors.bottomMargin: 8 * root.u
        anchors.horizontalCenter: parent.horizontalCenter
        width: tipText.implicitWidth + 16 * root.u
        height: tipText.implicitHeight + 10 * root.u
        radius: 8 * root.u
        color: Qt.alpha("#1f2329", 0.96)
        border.color: Qt.alpha(root.cText, 0.08)
        Text {
            id: tipText
            anchors.centerIn: parent
            text: parent.text
            font.family: root.sans
            font.pixelSize: Math.round(12 * root.u)
            color: root.cText
        }
    }

    function doLogin() {
        if (root.busy) return
        const pass = passInput.text
        if (pass.length === 0) return
        root.busy = true
        root.failed = false
        if (root.isQuickshell) {
            root.busy = false
            return
        }
        if (typeof sddm !== "undefined") {
            busyGuard.restart()
            let user = root.userLogin()
            if (!user || user.length === 0) {
                if (typeof userModel !== "undefined" && userModel.lastUser)
                    user = userModel.lastUser
            }
            let sIdx = root.sessionIndex
            if (typeof sessionModel !== "undefined") {
                if (sIdx < 0 && sessionModel.lastIndex >= 0) sIdx = sessionModel.lastIndex
                if (sIdx < 0) sIdx = 0
            }
            sddm.login(user, pass, sIdx)
        } else {
            root.busy = false
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (passInput.text.length > 0) passInput.text = ""
            else passInput.forceActiveFocus()
        }
    }

    // Caps lock
    Timer {
        interval: 400
        running: true
        repeat: true
        onTriggered: {
            if (typeof keyboard !== "undefined" && keyboard.capsLock !== undefined)
                root.capsLockOn = keyboard.capsLock
        }
    }

    // Entrance fade
    Rectangle {
        id: introRect
        anchors.fill: parent
        color: "#111318"
        z: 200
        visible: opacity > 0.01
        NumberAnimation on opacity { from: 1; to: 0; duration: 450; easing.type: Easing.OutCubic; running: true }
    }
}
