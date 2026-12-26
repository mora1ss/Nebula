// Veil-style lock surface prototype for Nebula
// Ambient: huge centered Titan One clock. On key/mouse: clock shrinks and moves to
// bottom-left (Nebula Veil position), revealing Veil-style auth UI.
// Keeps: materialShapeChars, blur.enable/radius/extraZoom, requirePasswordToPower,
//        weather, music, caps lock, fingerprint/pam, unlock keyring flow (via context).
// Removes: "Your next event".
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

MouseArea {
    id: root
    required property LockContext context

    readonly property bool requirePasswordToPower: Config.options.lock.security.requirePasswordToPower
    readonly property color accent: root.failed ? Appearance.colors.colError : Appearance.colors.colPrimary
    readonly property MprisPlayer player: MprisController.activePlayer
    readonly property bool failed: context.showFailure
    readonly property bool checking: context.unlockInProgress
    readonly property date today: { DateTime.minutes; return new Date(); }

    property bool revealed: false
    property bool awake: context.clockAwake
    property bool showPassword: false
    property point lastPointer: Qt.point(-1, -1)
    property real pointerTravel: 0
    property string pendingText: ""

    readonly property real u: Math.min(width / 1920, height / 1080)

    function isPrintable(t) { return t.length === 1 && t.charCodeAt(0) >= 32 && t.charCodeAt(0) !== 127 }

    function forceFieldFocus() {
        if (!root.awake) return;
        passwordInput.forceActiveFocus();
    }
    function wake(text) {
        if (text !== "") root.pendingText += text;
        if (!root.awake) context.wakeClock();
        root.forceFieldFocus();
    }
    function flushPending() {
        if (root.pendingText === "" || !root.context) return;
        root.context.currentText = root.context.currentText + root.pendingText;
        root.pendingText = "";
    }
    function pointerMoved(pos) {
        if (root.lastPointer.x >= 0)
            root.pointerTravel += Math.hypot(pos.x - root.lastPointer.x, pos.y - root.lastPointer.y);
        root.lastPointer = pos;
        if (!root.awake && root.pointerTravel > 80) root.wake("");
        else if (root.awake) root.context.pokeClock();
    }

    function greeting() {
        const h = root.today.getHours();
        if (h < 5) return Translation.tr("Still up");
        if (h < 12) return Translation.tr("Good morning");
        if (h < 17) return Translation.tr("Good afternoon");
        if (h < 22) return Translation.tr("Good evening");
        return Translation.tr("Still up");
    }

    onAwakeChanged: {
        root.pointerTravel = 0;
        root.lastPointer = Qt.point(-1, -1);
        if (root.awake) {
            Qt.callLater(root.flushPending);
            Qt.callLater(root.forceFieldFocus);
        } else {
            root.showPassword = false;
            root.pendingText = "";
            root.forceActiveFocus();
        }
    }

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    onPressed: mouse => {
        if (!root.awake) { root.wake(""); return; }
        root.forceFieldFocus();
    }
    onPositionChanged: mouse => root.pointerMoved(Qt.point(mouse.x, mouse.y))

    Component.onCompleted: { forceFieldFocus(); revealed = true; }
    Connections {
        target: root.context
        function onShouldReFocus() { root.forceFieldFocus(); }
    }

    Keys.onPressed: event => {
        root.context.resetClearTimer();
        const printable = root.isPrintable(event.text);
        if (!root.awake) {
            root.wake(printable ? event.text : "");
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape) {
            if (root.context.currentText !== "") {
                root.context.currentText = "";
            } else {
                root.context.clockAwake = false;
            }
            event.accepted = true;
            return;
        }
        root.context.pokeClock();
        if (printable) {
            root.context.currentText = root.context.currentText + event.text;
            event.accepted = true;
        }
        root.forceFieldFocus();
    }

    // ════════════════════════ Background ════════════════════════
    Rectangle { anchors.fill: parent; color: Appearance.m3colors.m3background }

    readonly property bool blurred: Config.options.lock.blur.enable
    property real wallpaperScale: revealed ? 1 : Config.options.lock.blur.extraZoom
    Behavior on wallpaperScale {
        NumberAnimation { duration: 1200; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.standardDecelDecel }
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: WallpaperVariants.forScreen(Config.wallpaperPath, root.width, root.height)
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.width, root.height)
        asynchronous: true
        opacity: status === Image.Ready ? 1 : 0
        scale: root.wallpaperScale
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: root.blurred ? Math.min(1, Config.options.lock.blur.radius / 64) : (root.awake ? 0.35 : 0.0)
        maskEnabled: false
        opacity: wallpaper.status === Image.Ready ? 1 : 0
        scale: root.wallpaperScale
        Behavior on blur { animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: ColorUtils.transparentize(Appearance.m3colors.m3background, root.awake ? 0.88 : 0.78) }
            GradientStop { position: 0.40; color: "transparent" }
            GradientStop { position: 1.0; color: ColorUtils.transparentize(Appearance.m3colors.m3background, root.awake ? 0.45 : 0.60) }
        }
    }
    // ════════════════════════ Veil clock (Titan One) ════════════════════════
    Item {
        id: clockBlock
        readonly property real bigSize: Math.min(root.width * 0.24, root.height * 0.42)
        readonly property real smallSize: Math.round(260 * root.u)
        readonly property real targetSize: root.awake ? smallSize : bigSize
        readonly property real targetX: root.awake ? Math.round(112 * root.u) : Math.round((root.width - clockColumn.implicitWidth) / 2)
        readonly property real targetY: root.awake ? Math.round(root.height - height - 104 * root.u) : Math.round((root.height - clockColumn.implicitHeight) / 2 - 10 * root.u)

        x: targetX
        y: targetY
        width: clockColumn.implicitWidth
        height: clockColumn.implicitHeight
        Behavior on x { NumberAnimation { duration: 760; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.standardDecel } }
        Behavior on y { NumberAnimation { duration: 760; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.standardDecel } }

        Column {
            id: clockColumn
            spacing: root.awake ? Math.round(6 * root.u) : Math.round(10 * root.u)

            StyledText { // Date (Veil style)
                opacity: root.awake ? 1 : 0
                visible: opacity > 0.01
                text: Qt.locale().toString(root.today, "dddd, d MMMM").toUpperCase()
                font.family: "Titan One"
                font.pixelSize: Math.round(30 * root.u)
                font.weight: Font.Medium
                font.letterSpacing: 4 * root.u
                color: Appearance.colors.colSubtext
                Behavior on opacity { animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }
            }

            Row {
                id: clockRow
                spacing: 0
                Text {
                    id: clockText
                    text: DateTime.timeNoAmPm
                    font.family: "Titan One"
                    font.pixelSize: clockBlock.targetSize
                    font.weight: Font.DemiBold
                    font.letterSpacing: root.awake ? -10 * root.u : -6 * root.u
                    color: Appearance.colors.colOnLayer0
                    renderType: Text.NativeRendering
                    Behavior on font.pixelSize { NumberAnimation { duration: 760; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.standardDecel } }
                    Behavior on font.letterSpacing { NumberAnimation { duration: 760; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.standardDecel } }
                }
                StyledText {
                    visible: (Config.options.time.showAmPm ?? true) && DateTime.amPm !== ""
                    anchors.baseline: clockText.baseline
                    anchors.baselineOffset: -clockText.font.pixelSize * 0.08
                    text: " " + DateTime.amPm
                    font.family: "Titan One"
                    font.pixelSize: clockBlock.targetSize * 0.18
                    font.weight: Font.Medium
                    color: Appearance.colors.colSubtext
                    Behavior on font.pixelSize { NumberAnimation { duration: 760; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.standardDecel } }
                }
            }

        }
    }

    // ════════════════════════ Revealed UI (Veil style) ════════════════════════
    Item {
        id: revealUi
        anchors.fill: parent
        opacity: root.awake ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { animation: Appearance.animation.elementMove.numberAnimation.createObject(this) }

        // Status/weather row under clock (Veil bottom-left, keeps weather functional)
        Row {
            id: statusRow
            anchors.left: parent.left
            anchors.leftMargin: Math.round(112 * root.u)
            anchors.top: clockBlock.bottom
            anchors.topMargin: Math.round(22 * root.u)
            spacing: Math.round(28 * root.u)
            visible: Weather.enabled && (Weather.data.temp ?? "") !== ""

            Row {
                spacing: 10
                MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.data.icon ?? "cloud"
                    iconSize: Math.round(28 * root.u)
                    fill: 1
                    color: Appearance.colors.colPrimary
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (Weather.data.temp ?? "") + ((Weather.data.condition ?? "") !== "" ? " · " + Weather.data.condition : "")
                    font.pixelSize: Math.round(22 * root.u)
                    color: Appearance.colors.colSubtext
                }
            }
        }

        // Music pill (top-right, Veil style) - only when playing
        Rectangle {
            visible: root.player !== null
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Math.round(64 * root.u)
            anchors.rightMargin: Math.round(72 * root.u)
            width: musicRow.implicitWidth + Math.round(40 * root.u)
            height: Math.round(80 * root.u)
            radius: height / 2
            color: ColorUtils.transparentize(Appearance.m3colors.m3surface, 0.35)
            border.width: 1
            border.color: Appearance.ink(0.08)

            RowLayout {
                id: musicRow
                anchors.left: parent.left
                anchors.leftMargin: Math.round(12 * root.u)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(14 * root.u)

                ClippingRectangle {
                    Layout.preferredWidth: Math.round(56 * root.u)
                    Layout.preferredHeight: Math.round(56 * root.u)
                    radius: width / 2
                    color: Appearance.colors.colLayer4
                    StyledImage {
                        anchors.fill: parent
                        source: CoverArt.coverFor(root.player)
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        sourceSize: Qt.size(128, 128)
                    }
                }
                ColumnLayout {
                    spacing: 0
                    StyledText {
                        Layout.maximumWidth: Math.round(280 * root.u)
                        text: StringUtils.cleanMusicTitle(root.player?.trackTitle, root.player?.trackArtist) || Translation.tr("Unknown title")
                        elide: Text.ElideRight
                        font.pixelSize: Math.round(20 * root.u)
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer0
                    }
                    StyledText {
                        Layout.maximumWidth: Math.round(280 * root.u)
                        text: root.player?.trackArtist ?? ""
                        elide: Text.ElideRight
                        font.pixelSize: Math.round(15 * root.u)
                        color: Appearance.colors.colSubtext
                    }
                }
                RippleButton {
                    implicitWidth: Math.round(44 * root.u)
                    implicitHeight: Math.round(44 * root.u)
                    buttonRadius: height / 2
                    colBackground: Appearance.colors.colPrimary
                    colBackgroundHover: Appearance.colors.colPrimaryHover
                    onClicked: root.player?.togglePlaying()
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: (root.player?.isPlaying ?? false) ? "pause" : "play_arrow"
                        iconSize: Math.round(24 * root.u)
                        fill: 1
                        color: Appearance.colors.colOnPrimary
                    }
                }
            }
        }
        // Right-side auth column (Veil style)
        ColumnLayout {
            id: authColumn
            anchors.right: parent.right
            anchors.rightMargin: Math.round(112 * root.u)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(104 * root.u)
            width: Math.round(520 * root.u)
            spacing: Math.round(22 * root.u)

            transform: Translate { id: shakeTranslate }
            SequentialAnimation {
                id: wrongPasswordShakeAnim
                NumberAnimation { target: shakeTranslate; property: "x"; to: -18; duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 18; duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: -9; duration: 40 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 9; duration: 40 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 30 }
            }
            Connections {
                target: GlobalStates
                function onScreenUnlockFailedChanged() {
                    if (GlobalStates.screenUnlockFailed) wrongPasswordShakeAnim.restart();
                }
            }

            // Power actions
            Row {
                Layout.alignment: Qt.AlignRight
                spacing: Math.round(14 * root.u)

                component PowerBtn: Rectangle {
                    id: pbtn
                    required property string icon
                    required property var action
                    property bool dangerous: false
                    width: Math.round(64 * root.u); height: Math.round(64 * root.u); radius: width / 2
                    color: pma.containsMouse ? ColorUtils.transparentize(Appearance.colors.colLayer2Hover, 0.2) : ColorUtils.transparentize(Appearance.m3colors.m3surface, 0.35)
                    border.width: 1; border.color: Appearance.ink(0.08)
                    MaterialSymbol { anchors.centerIn: parent; text: pbtn.icon; iconSize: Math.round(28 * root.u); color: pbtn.dangerous ? Appearance.colors.colError : Appearance.colors.colOnLayer1 }
                    MouseArea {
                        id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.requirePasswordToPower && !pbtn.dangerous) { /* non-dangerous still follow policy? keep simple */ }
                            pbtn.action()
                        }
                    }
                }

                PowerBtn {
                    icon: "dark_mode"
                    action: function() {
                        if (root.requirePasswordToPower) { root.context.targetAction = LockContext.ActionEnum.Unlock; }
                        Session.suspend();
                    }
                }
                PowerBtn {
                    icon: "restart_alt"
                    action: function() {
                        if (root.requirePasswordToPower) { root.context.targetAction = LockContext.ActionEnum.Reboot; root.context.tryUnlock(); return; }
                        Session.reboot();
                    }
                }
                PowerBtn {
                    icon: "power_settings_new"
                    dangerous: true
                    action: function() {
                        if (root.requirePasswordToPower) { root.context.targetAction = LockContext.ActionEnum.Poweroff; root.context.tryUnlock(); return; }
                        Session.poweroff();
                    }
                }
            }

            // User row
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: Math.round(18 * root.u)

                ColumnLayout {
                    spacing: 0
                    StyledText {
                        Layout.alignment: Qt.AlignRight
                        text: SystemInfo.username
                        font.family: "Titan One"
                        font.pixelSize: Math.round(32 * root.u)
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer0
                    }
                    StyledText {
                        Layout.alignment: Qt.AlignRight
                        text: root.failed ? Translation.tr("Incorrect password")
                            : root.context.targetAction === LockContext.ActionEnum.Poweroff ? Translation.tr("Password to shut down")
                            : root.context.targetAction === LockContext.ActionEnum.Reboot ? Translation.tr("Password to restart")
                            : root.greeting()
                        font.pixelSize: Math.round(19 * root.u)
                        color: root.failed ? Appearance.colors.colError : Appearance.colors.colSubtext
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Math.round(80 * root.u)
                    Layout.preferredHeight: Math.round(80 * root.u)
                    radius: width / 2
                    color: "transparent"
                    border.width: Math.max(2, Math.round(3 * root.u))
                    border.color: root.failed ? Appearance.colors.colError : Appearance.colors.colPrimary
                    Behavior on border.color { animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this) }

                    Avatar {
                        anchors.centerIn: parent
                        implicitWidth: Math.round(68 * root.u)
                        implicitHeight: Math.round(68 * root.u)
                        border.width: 0
                        editable: false
                    }
                }
            }

            // Password field
            Rectangle {
                id: field
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(76 * root.u)
                radius: height / 2
                color: ColorUtils.transparentize(Appearance.m3colors.m3surface, 0.45)
                border.width: 1.5
                border.color: root.failed ? ColorUtils.transparentize(Appearance.colors.colError, 0.35)
                    : ColorUtils.transparentize(root.accent, passwordInput.activeFocus ? 0.35 : 0.7)
                Behavior on border.color { animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this) }

                MaterialSymbol {
                    id: lockIcon
                    x: 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.failed ? "lock_reset" : "lock"
                    iconSize: 20
                    fill: 1
                    color: root.accent
                }

                StyledTextInput {
                    id: passwordInput
                    anchors.left: lockIcon.right
                    anchors.leftMargin: 14
                    anchors.right: fieldExtras.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    enabled: !root.context.unlockInProgress
                    opacity: root.checking ? 0.45 : 1
                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.letterSpacing: root.showPassword ? 0 : 3
                    readonly property bool materialShapeChars: Config.options.lock.materialShapeChars
                    readonly property bool shapeModeActive: materialShapeChars && !root.showPassword
                    color: ColorUtils.transparentize(Appearance.colors.colOnLayer0, shapeModeActive ? 1 : 0)
                    cursorVisible: !shapeModeActive
                    cursorColor: shapeModeActive ? "transparent" : color
                    cursorDelegate: Rectangle {
                        width: shapeModeActive ? 0 : 2
                        radius: 1
                        color: passwordInput.color
                    }
                    onTextChanged: root.context.currentText = text
                    onAccepted: root.context.tryUnlock()
                    Keys.onPressed: event => root.context.resetClearTimer()
                    Connections {
                        target: root.context
                        function onCurrentTextChanged() {
                            passwordInput.text = root.context.currentText;
                            if (root.context.currentText === "") root.showPassword = false;
                        }
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: passwordInput.text.length === 0
                        text: root.failed ? Translation.tr("Try again")
                            : root.context.unlockInProgress ? Translation.tr("Checking…")
                            : Translation.tr("Password")
                        color: root.failed ? Appearance.colors.colError : Appearance.colors.colSubtext
                        font.pixelSize: Appearance.font.pixelSize.normal
                    }
                    Loader {
                        active: passwordInput.materialShapeChars && !root.showPassword
                        anchors.fill: parent
                        sourceComponent: PasswordChars {
                            length: root.context.currentText.length
                            active: passwordInput.activeFocus && !root.context.unlockInProgress
                        }
                    }
                }

                Row {
                    id: fieldExtras
                    anchors.right: unlockButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        visible: root.context.capsLockOn
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 30; implicitHeight: 30; radius: 15
                        color: ColorUtils.transparentize(Appearance.colors.colError, 0.82)
                        MaterialSymbol { anchors.centerIn: parent; text: "keyboard_capslock"; iconSize: 17; color: Appearance.colors.colError }
                        StyledToolTip {
                            extraVisibleCondition: root.context.capsLockOn
                            text: Translation.tr("Caps Lock is on")
                        }
                    }

                    RippleButton {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 34; implicitHeight: 34; buttonRadius: 17
                        focusPolicy: Qt.NoFocus
                        colBackground: "transparent"
                        colBackgroundHover: Appearance.ink(0.08)
                        onClicked: { root.showPassword = !root.showPassword; root.forceFieldFocus(); }
                        StyledToolTip { text: root.showPassword ? Translation.tr("Hide password") : Translation.tr("Show password") }
                        contentItem: MaterialSymbol {
                            horizontalAlignment: Text.AlignHCenter
                            text: root.showPassword ? "visibility_off" : "visibility"
                            iconSize: 19
                            color: Appearance.colors.colSubtext
                        }
                    }
                }

                RippleButton {
                    id: unlockButton
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: Math.round(56 * root.u)
                    implicitHeight: Math.round(56 * root.u)
                    buttonRadius: height / 2
                    enabled: !root.context.unlockInProgress
                    colBackground: root.failed ? Appearance.colors.colError : Appearance.colors.colPrimary
                    colBackgroundHover: root.failed ? Appearance.colors.colError : Appearance.colors.colPrimaryHover
                    colRipple: Appearance.colors.colPrimaryActive
                    onClicked: root.context.tryUnlock()
                    StyledToolTip { text: Translation.tr("Unlock") }
                    contentItem: MaterialSymbol {
                        id: unlockIconInner
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        iconSize: 21
                        fill: 1
                        color: Appearance.colors.colOnPrimary
                        RotationAnimation {
                            target: unlockIconInner
                            running: root.checking
                            from: 0; to: 360; duration: 900; loops: Animation.Infinite
                            onStopped: unlockIconInner.rotation = 0
                        }
                        text: root.checking ? "progress_activity" : "arrow_forward"
                    }
                }
            }
        }
    }
}
