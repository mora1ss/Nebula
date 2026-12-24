// Veil-style SDDM greeter (prototype) — Ninomae-Shell
// Ambient: huge centered Titan One clock. On key/mouse: clock shrinks and moves to
// bottom-left (Nebula Veil position) revealing the login UI.
// Keeps theme.conf options working: background, blur, dim, clock12, passwordShapes.
// Session selection is available in the revealed panel.
import QtQuick
import QtQuick.Effects
import "shapes"
import "shapes/material-shapes.js" as MaterialShapes

Item {
    id: root
    width: Screen.width
    height: Screen.height

    // ── Palette (matugen → theme.conf) ──
    readonly property color colBackground: config.background_color || "#14121c"
    readonly property color colContainer: config.surface_container || "#211e28"
    readonly property color colContainerHigh: config.surface_container_high || "#2b2833"
    readonly property color colOnSurface: config.on_surface || "#e6e0ee"
    readonly property color colOnSurfaceVariant: config.on_surface_variant || "#cac3d8"
    readonly property color colPrimary: config.primary || "#ccbeff"
    readonly property color colOnPrimary: config.on_primary || "#350097"
    readonly property color colSecondaryContainer: config.secondary_container || "#4d3d88"
    readonly property color colError: config.error || "#ffb4ab"
    readonly property color colAccent: failed ? colError : colPrimary
    function ink(a) { return Qt.alpha(colOnSurface, a) }

    // ── Fonts (bundled) ──
    FontLoader { id: fontMain; source: "fonts/RobotoFlex.ttf" }
    FontLoader { id: fontExpressive; source: "fonts/SpaceGrotesk.ttf" }
    FontLoader { id: fontIcons; source: "fonts/MaterialSymbolsRounded.ttf" }
    FontLoader { id: fontClock; source: "fonts/TitanOne-Regular.ttf" }
    readonly property var mainAxes: ({ "YTUC": 716, "YTFI": 716, "YTAS": 716, "YTLC": 490, "XTRA": 488, "wdth": 105, "GRAD": 175, "wght": 350 })

    // ── Motion ──
    readonly property var curveDrawerOpen: [0.12, 0.9, 0.22, 1.08, 1, 1]
    readonly property var curveFastSpatial: [0.42, 1.67, 0.21, 0.90, 1, 1]
    readonly property var curveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1]
    readonly property var curveDecel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var curveStandard: [0.2, 0.0, 0.0, 1.0, 1, 1]

    // ── State ──
    property date now: new Date()
    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string userName: userModel.lastUser
    property string userRealName: ""
    property string userIcon: ""
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property string sessionName: ""
    readonly property bool manualUser: userModel.count === 0
    property bool busy: false
    property bool failed: false
    property string infoMessage: ""
    property string openPopup: ""
    property bool revealed: false
    property bool awake: false
    property real shakeOffset: 0
    property point lastPointer: Qt.point(-1, -1)
    property real pointerTravel: 0
    property string pendingText: ""
    property int batteryPercent: -1
    property bool batteryCharging: false
    property string distroName: "Linux"
    property string distroId: ""
    property string distroLogo: "distro-symbolic.svg"

    function detectDistro() {
        readSysfs("/etc/os-release", text => {
            if (!text) return
            const lines = text.split("\n")
            let id = ""
            let name = ""
            for (let i = 0; i < lines.length; i++) {
                const line = lines[i]
                if (line.indexOf("ID=") === 0) id = line.substring(3).replace(/"/g, "").trim()
                if (line.indexOf("NAME=") === 0) name = line.substring(5).replace(/"/g, "").trim()
            }
            root.distroId = id
            if (id === "cachyos") { root.distroName = "CachyOS"; root.distroLogo = "cachyos-symbolic.svg" }
            else if (id === "fedora") { root.distroName = "Fedora"; root.distroLogo = "fedora-symbolic.svg" }
            else if (name !== "") { root.distroName = name.split(" ")[0] }
        })
    }

    readonly property real blurAmount: Number(config.blur || 0)
    readonly property real dimAmount: Number(config.dim || 0)
    readonly property bool clock12: String(config.clock12) === "true"
    readonly property bool passwordShapes: String(config.passwordShapes) !== "false"

    readonly property real u: Math.min(width / 1920, height / 1080)

    function isPrintable(t) { return t.length === 1 && t.charCodeAt(0) >= 32 && t.charCodeAt(0) !== 127 }

    function wake(text) {
        if (text !== "") pendingText += text
        if (!awake) awake = true
        if (awake) focusPassword()
    }
    function flushPending() {
        if (pendingText === "" || busy) return
        passwordInput.text = passwordInput.text + pendingText
        pendingText = ""
    }
    onAwakeChanged: {
        pointerTravel = 0
        lastPointer = Qt.point(-1, -1)
        if (awake) {
            Qt.callLater(flushPending)
            Qt.callLater(focusPassword)
        } else {
            passwordInput.text = ""
            passwordInput.showPassword = false
            failed = false
            infoMessage = ""
            openPopup = ""
        }
    }

    function login() {
        const user = manualUser ? manualUserInput.text.trim() : userName
        if (user.length === 0) {
            if (manualUser) manualUserInput.forceActiveFocus()
            return
        }
        busy = true
        failed = false
        infoMessage = ""
        sddm.login(user, passwordInput.text, sessionIndex)
    }

    function focusPassword() {
        if (!awake) return
        if (manualUser && manualUserInput.text.length === 0)
            manualUserInput.forceActiveFocus()
        else
            passwordInput.forceActiveFocus()
    }

    function greeting() {
        const h = now.getHours()
        if (h < 5) return "Still up"
        if (h < 12) return "Good morning"
        if (h < 17) return "Good afternoon"
        if (h < 22) return "Good evening"
        return "Still up"
    }

    function timeText() {
        if (clock12)
            return Qt.formatTime(now, "h:mm AP").replace(/\s*[AaPp][Mm]$/, "")
        return Qt.formatTime(now, "hh:mm")
    }
    function ampmText() {
        if (!clock12) return ""
        const t = Qt.formatTime(now, "AP")
        return t || ""
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    function readSysfs(path, done) {
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = () => { if (xhr.readyState === XMLHttpRequest.DONE) done(xhr.responseText.trim()) }
        xhr.open("GET", "file://" + path)
        xhr.send()
    }
    function readBattery() {
        for (const name of ["BAT0", "BAT1", "BAT2"]) {
            const dir = "/sys/class/power_supply/" + name
            readSysfs(dir + "/capacity", text => {
                const value = parseInt(text)
                if (isNaN(value)) return
                root.batteryPercent = value
                readSysfs(dir + "/status", status => root.batteryCharging = status === "Charging" || status === "Full")
            })
        }
    }
    Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.readBattery() }

    Component.onCompleted: { revealed = true; forceActiveFocusOnce(); detectDistro() }
    function forceActiveFocusOnce() { root.forceActiveFocus() }

    Keys.onPressed: event => {
        if (!awake) {
            wake(isPrintable(event.text) ? event.text : "")
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Escape) {
            if (passwordInput.text !== "") {
                passwordInput.text = ""
            } else {
                awake = false
            }
            event.accepted = true
            return
        }
        if (isPrintable(event.text)) {
            // let the focused TextInput handle it; ensure focus
            if (manualUser && manualUserInput.activeFocus) return
            if (!passwordInput.activeFocus) {
                passwordInput.forceActiveFocus()
                passwordInput.text = passwordInput.text + event.text
                event.accepted = true
            }
        }
    }

    // ════════════════════════ Background ════════════════════════
    Rectangle { anchors.fill: parent; color: root.colBackground }

    property real wallpaperScale: revealed ? 1.0 : 1.08
    Behavior on wallpaperScale { NumberAnimation { duration: 1600; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveDecel } }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: status === Image.Ready ? 1 : 0
        scale: root.wallpaperScale
        Behavior on opacity { NumberAnimation { duration: 600 } }
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: root.blurAmount > 0 ? Math.max(0.001, root.blurAmount) : (root.awake ? 0.35 : 0.0)
        maskEnabled: false
        opacity: wallpaper.status === Image.Ready ? 1 : 0
        scale: root.wallpaperScale
        Behavior on blur { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }
    }
    Rectangle {
        anchors.fill: parent
        visible: root.dimAmount > 0
        color: root.colBackground
        opacity: root.dimAmount
    }
    Rectangle { // Veil-style shade
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(root.colBackground, root.awake ? 0.10 : 0.18) }
            GradientStop { position: 0.45; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.alpha(root.colBackground, root.awake ? 0.55 : 0.35) }
        }
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onPositionChanged: mouse => {
            if (root.lastPointer.x >= 0)
                root.pointerTravel += Math.hypot(mouse.x - root.lastPointer.x, mouse.y - root.lastPointer.y)
            root.lastPointer = Qt.point(mouse.x, mouse.y)
            if (!root.awake && root.pointerTravel > 80) root.wake("")
        }
        onPressed: mouse => {
            if (!root.awake) { root.wake(""); return }
            root.openPopup = ""
            root.focusPassword()
        }
    }

    // ════════════════════════ Ambient / Veil clock (Titan One) ════════════════════════
    Item {
        id: clockBlock
        readonly property real bigSize: Math.min(root.width * 0.24, root.height * 0.42)
        readonly property real smallSize: Math.round(260 * root.u)
        readonly property real targetSize: root.awake ? smallSize : bigSize
        readonly property real targetX: root.awake ? Math.round(112 * root.u) : Math.round((root.width - clockRow.implicitWidth) / 2)
        readonly property real targetY: root.awake ? Math.round(root.height - height - 104 * root.u) : Math.round((root.height - height) / 2 - 20 * root.u)
        x: targetX
        y: targetY
        width: clockColumn.implicitWidth
        height: clockColumn.implicitHeight

        Behavior on x { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }
        Behavior on y { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }

        Column {
            id: clockColumn
            spacing: root.awake ? Math.round(6 * root.u) : Math.round(10 * root.u)
            Behavior on spacing { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }

            // Date (visible in revealed Veil state; fades in)
            Text {
                id: dateText
                opacity: root.awake ? 1 : 0
                visible: opacity > 0.01
                text: Qt.formatDate(root.now, "dddd, d MMMM").toUpperCase()
                font.family: fontClock.name
                font.pixelSize: Math.round(30 * root.u)
                font.weight: Font.Medium
                font.letterSpacing: 4 * root.u
                color: root.colOnSurfaceVariant
                Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }
            }

            Row {
                id: clockRow
                spacing: 0
                Text {
                    id: clockText
                    text: root.timeText()
                    font.family: fontClock.name
                    font.pixelSize: clockBlock.targetSize
                    font.weight: Font.DemiBold
                    font.letterSpacing: root.awake ? -10 * root.u : -6 * root.u
                    color: root.colOnSurface
                    renderType: Text.NativeRendering
                    Behavior on font.pixelSize { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }
                    Behavior on font.letterSpacing { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }
                }
                Text {
                    visible: root.ampmText() !== ""
                    anchors.baseline: clockText.baseline
                    anchors.baselineOffset: root.awake ? -clockText.font.pixelSize * 0.1 : -clockText.font.pixelSize * 0.08
                    text: " " + root.ampmText()
                    font.family: fontClock.name
                    font.pixelSize: clockBlock.targetSize * 0.18
                    font.weight: Font.Medium
                    color: root.colOnSurfaceVariant
                    Behavior on font.pixelSize { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }
                }
            }

        }
    }

    // ════════════════════════ Revealed Veil panel (right side) ════════════════════════
    Item {
        id: revealPane
        anchors.fill: parent
        opacity: root.awake ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveStandard } }

        // subtle right-side scrim for readability
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(640 * root.u, root.width * 0.34)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.35; color: Qt.alpha(root.colBackground, 0.10) }
                GradientStop { position: 1.0; color: Qt.alpha(root.colBackground, 0.35) }
            }
        }

        Column {
            id: rightColumn
            anchors.right: parent.right
            anchors.rightMargin: Math.round(112 * root.u)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(104 * root.u)
            width: Math.round(520 * root.u)
            spacing: Math.round(22 * root.u)
            transform: Translate { x: root.shakeOffset }

            // Power actions (icons, Veil style)
            Row {
                anchors.right: parent.right
                spacing: Math.round(14 * root.u)
                visible: sddm.canSuspend || sddm.canReboot || sddm.canPowerOff

                Repeater {
                    model: [
                        { icon: "bedtime", show: sddm.canSuspend, action: function() { sddm.suspend() } },
                        { icon: "restart_alt", show: sddm.canReboot, action: function() { sddm.reboot() } },
                        { icon: "power_settings_new", show: sddm.canPowerOff, action: function() { sddm.powerOff() } }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        visible: modelData.show
                        width: Math.round(64 * root.u)
                        height: Math.round(64 * root.u)
                        radius: width / 2
                        color: powerMouse.containsMouse ? Qt.alpha(root.colContainerHigh, 0.85) : Qt.alpha(root.colContainer, 0.55)
                        border.width: 1
                        border.color: Qt.alpha(root.colOnSurface, 0.08)
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Icon { anchors.centerIn: parent; text: modelData.icon; filled: true; color: root.colOnSurface; font.pixelSize: Math.round(28 * root.u) }
                        MouseArea {
                            id: powerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData.action()
                        }
                    }
                }
            }

            // User + avatar
            Row {
                anchors.right: parent.right
                spacing: Math.round(18 * root.u)

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        anchors.right: parent.right
                        text: root.manualUser ? (manualUserInput.text.trim() || "user") : (root.userRealName || root.userName || "user")
                        font.family: fontClock.name
                        font.pixelSize: Math.round(32 * root.u)
                        font.weight: Font.DemiBold
                        color: root.colOnSurface
                    }
                    Text {
                        anchors.right: parent.right
                        text: root.failed ? "Incorrect password" : (root.awake ? "Sign in to continue" : "")
                        font.family: fontMain.name
                        font.pixelSize: Math.round(19 * root.u)
                        color: root.failed ? root.colError : root.colOnSurfaceVariant
                    }
                }

                Item {
                    width: Math.round(80 * root.u)
                    height: Math.round(80 * root.u)
                    visible: true
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Qt.alpha(root.colSecondaryContainer, 0.9)
                        border.width: Math.max(2, Math.round(3 * root.u))
                        border.color: root.failed ? root.colError : root.colPrimary
                        Behavior on border.color { ColorAnimation { duration: 150 } }
                    }
                    Avatar {
                        anchors.centerIn: parent
                        size: Math.round(68 * root.u)
                        source: root.manualUser ? "" : root.userIcon
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: userModel.count > 1
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.openPopup = root.openPopup === "users" ? "" : "users"
                    }
                }
            }

            // Username field (manual user mode only)
            Rectangle {
                visible: root.manualUser
                width: parent.width
                height: Math.round(56 * root.u)
                radius: height / 2
                color: Qt.alpha(root.colOnSurface, 0.10)
                border.width: 1
                border.color: Qt.alpha(root.colOnSurface, manualUserInput.activeFocus ? 0.35 : 0.18)
                Icon { id: userIcon2; x: 20; anchors.verticalCenter: parent.verticalCenter; text: "person"; filled: true; color: root.colPrimary; font.pixelSize: 20 }
                TextInput {
                    id: manualUserInput
                    anchors { left: userIcon2.right; leftMargin: 12; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                    color: root.colOnSurface
                    font.family: fontMain.name
                    font.pixelSize: Math.round(18 * root.u)
                    selectionColor: root.colSecondaryContainer
                    clip: true
                    onAccepted: passwordInput.forceActiveFocus()
                    Label { visible: !parent.text; text: "Username"; color: Qt.alpha(root.colOnSurface, 0.55); font.pixelSize: Math.round(18 * root.u) }
                }
            }

            // Password field (Veil style)
            Rectangle {
                id: field
                width: parent.width
                height: Math.round(76 * root.u)
                radius: height / 2
                color: Qt.alpha(root.colOnSurface, 0.12)
                border.width: 1.5
                border.color: root.failed ? Qt.alpha(root.colError, 0.8) : (passwordInput.activeFocus ? Qt.alpha(root.colPrimary, 0.7) : Qt.alpha(root.colOnSurface, 0.2))
                Behavior on border.color { ColorAnimation { duration: 120 } }

                MouseArea { anchors.fill: parent; onClicked: root.focusPassword() }

                Icon {
                    id: lockIcon
                    x: 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.failed ? "lock_reset" : "lock"
                    filled: true
                    color: root.colAccent
                    font.pixelSize: Math.round(22 * root.u)
                }

                TextInput {
                    id: passwordInput
                    anchors {
                        left: lockIcon.right; leftMargin: 14
                        right: rightActions.left; rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    height: 28
                    verticalAlignment: TextInput.AlignVCenter
                    property bool showPassword: false
                    echoMode: showPassword ? TextInput.Normal : TextInput.Password
                    color: (root.passwordShapes && !showPassword) ? "transparent" : root.colOnSurface
                    passwordCharacter: "●"
                    selectionColor: "transparent"
                    selectedTextColor: "transparent"
                    cursorDelegate: Rectangle {
                        width: 2; radius: 1; color: root.colPrimary
                        visible: !(root.passwordShapes && !passwordInput.showPassword) && passwordInput.activeFocus && !root.busy
                        SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 1; duration: 500 } NumberAnimation { to: 0; duration: 500 } }
                    }
                    font.family: fontMain.name
                    font.pixelSize: Math.round(20 * root.u)
                    font.letterSpacing: 3
                    enabled: !root.busy
                    opacity: root.busy ? 0.45 : 1
                    focus: false
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    onTextChanged: { if (text.length > 0) { root.failed = false; root.infoMessage = "" } }
                    onAccepted: root.login()
                    Keys.onEscapePressed: {
                        if (text !== "") text = ""
                        else root.awake = false
                    }
                }

                Label {
                    anchors { left: passwordInput.left; verticalCenter: passwordInput.verticalCenter }
                    visible: passwordInput.text.length === 0
                    text: root.busy ? "Checking…" : root.failed ? "Try again" : "Password"
                    color: root.failed ? root.colError : Qt.alpha(root.colOnSurface, 0.6)
                    font.pixelSize: Math.round(20 * root.u)
                    font.family: fontMain.name
                }

                // Material-shape password characters
                Item {
                    visible: root.passwordShapes && !passwordInput.showPassword
                    anchors { left: passwordInput.left; right: passwordInput.right; top: passwordInput.top; bottom: passwordInput.bottom }
                    clip: true
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.min(0, parent.width - width - 4)
                        spacing: 2
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Repeater {
                            model: passwordInput.text.length
                            delegate: Item {
                                required property int index
                                width: 18; height: 18
                                ShapeCanvas {
                                    id: dot
                                    anchors.centerIn: parent
                                    readonly property var shapes: [MaterialShapes.getClover4Leaf, MaterialShapes.getArrow, MaterialShapes.getPill,
                                        MaterialShapes.getSoftBurst, MaterialShapes.getDiamond, MaterialShapes.getClamShell, MaterialShapes.getPentagon]
                                    roundedPolygon: shapes[parent.index % shapes.length]()
                                    polygonIsNormalized: true
                                    width: size; height: size
                                    property real size: 0
                                    color: root.colPrimary
                                    scale: 0.5
                                    opacity: 0
                                    Component.onCompleted: appear.start()
                                    ParallelAnimation {
                                        id: appear
                                        NumberAnimation { target: dot; property: "opacity"; to: 1; duration: 60 }
                                        NumberAnimation { target: dot; property: "scale"; to: 1; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveFastSpatial }
                                        NumberAnimation { target: dot; property: "size"; to: 18; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveFastSpatial }
                                        ColorAnimation { target: dot; property: "color"; to: root.colOnSurface; duration: 1000 }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2; height: 18; radius: 1
                            color: root.colPrimary
                            visible: passwordInput.activeFocus && !root.busy
                            SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 1; duration: 500 } NumberAnimation { to: 0; duration: 500 } }
                        }
                    }
                }

                Row {
                    id: rightActions
                    anchors.right: confirmButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        visible: keyboard.capsLock
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30; radius: 15
                        color: Qt.alpha(root.colError, 0.18)
                        Icon { anchors.centerIn: parent; text: "keyboard_capslock"; color: root.colError; font.pixelSize: 17 }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34; radius: 17
                        color: eyeMouse.containsMouse ? Qt.alpha(root.colOnSurface, 0.08) : "transparent"
                        Icon { anchors.centerIn: parent; text: passwordInput.showPassword ? "visibility_off" : "visibility"; color: root.colOnSurfaceVariant; font.pixelSize: 19 }
                        MouseArea {
                            id: eyeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                passwordInput.showPassword = !passwordInput.showPassword
                                root.focusPassword()
                            }
                        }
                    }
                }

                Rectangle {
                    id: confirmButton
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    width: Math.round(56 * root.u); height: Math.round(56 * root.u)
                    radius: width / 2
                    color: confirmMouse.pressed ? Qt.darker(root.colAccent, 1.08)
                         : confirmMouse.containsMouse ? Qt.lighter(root.colAccent, 1.06) : root.colAccent
                    scale: confirmMouse.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveFastSpatial } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Icon {
                        anchors.centerIn: parent
                        text: root.busy ? "progress_activity" : "arrow_forward"
                        filled: true
                        color: root.failed ? root.colBackground : root.colOnPrimary
                        font.pixelSize: 22
                        RotationAnimator on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
                        onTextChanged: if (!root.busy) rotation = 0
                    }
                    MouseArea {
                        id: confirmMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.busy
                        onClicked: root.login()
                    }
                }
            }

            // Session selector (required)
            Rectangle {
                id: sessionRow
                width: parent.width
                height: Math.round(56 * root.u)
                radius: Math.round(18 * root.u)
                color: sessionMouse.containsMouse ? Qt.alpha(root.colOnSurface, 0.10) : Qt.alpha(root.colOnSurface, 0.06)
                border.width: 1
                border.color: root.openPopup === "sessions" ? Qt.alpha(root.colPrimary, 0.55) : Qt.alpha(root.colOnSurface, 0.08)
                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Rectangle {
                        width: Math.round(36 * root.u); height: Math.round(36 * root.u); radius: Math.round(12 * root.u)
                        color: Qt.alpha(root.colPrimary, 0.16)
                        Icon { anchors.centerIn: parent; text: "desktop_windows"; filled: true; color: root.colPrimary; font.pixelSize: Math.round(20 * root.u) }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Label { text: "Session"; color: root.colOnSurfaceVariant; font.pixelSize: Math.round(13 * root.u) }
                        Label { text: root.sessionName || "Default"; color: root.colOnSurface; font.pixelSize: Math.round(17 * root.u); font.weight: Font.DemiBold; width: sessionRow.width - 120; elide: Text.ElideRight }
                    }
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "expand_more"
                    color: root.colOnSurfaceVariant
                    font.pixelSize: 20
                    rotation: root.openPopup === "sessions" ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 200 } }
                    visible: sessionModel.count > 1
                }
                MouseArea {
                    id: sessionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: sessionModel.count > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    enabled: sessionModel.count > 1
                    onClicked: root.openPopup = root.openPopup === "sessions" ? "" : "sessions"
                }
            }

            // Info / host row (Ninomae style)
            Item {
                width: parent.width
                height: Math.max(hostRow.implicitHeight, msgText.implicitHeight)

                Text {
                    id: msgText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.infoMessage !== "" || keyboard.capsLock
                    text: root.infoMessage !== "" ? root.infoMessage : "Caps Lock is on"
                    color: root.infoMessage !== "" ? root.colPrimary : root.colError
                    font.family: fontMain.name
                    font.pixelSize: Math.round(14 * root.u)
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.Wrap
                    width: parent.width
                }

                Row {
                    id: hostRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(12 * root.u)
                    visible: !msgText.visible

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Label { anchors.right: parent.right; text: "Signing in to"; color: root.colOnSurfaceVariant; font.pixelSize: Math.round(13 * root.u) }
                        Label { anchors.right: parent.right; text: root.distroName; color: root.colOnSurface; font.pixelSize: Math.round(17 * root.u); font.weight: Font.DemiBold }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(40 * root.u); height: Math.round(40 * root.u); radius: width / 2
                        color: Qt.alpha(root.colPrimary, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(root.colPrimary, 0.45)
                        Image {
                            id: distroLogo
                            anchors.centerIn: parent
                            width: Math.round(20 * root.u); height: Math.round(20 * root.u)
                            source: root.distroLogo
                            sourceSize: Qt.size(40, 40)
                            fillMode: Image.PreserveAspectFit
                            visible: false
                        }
                        MultiEffect {
                            anchors.fill: distroLogo
                            source: distroLogo
                            brightness: 1
                            colorization: 1
                            colorizationColor: root.colPrimary
                            visible: distroLogo.status === Image.Ready
                        }
                    }
                }
            }
        }

        // Bottom-left status (keyboard layout / battery) - minimal Veil-like
        Row {
            anchors.left: parent.left
            anchors.leftMargin: Math.round(112 * root.u)
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(48 * root.u)
            spacing: Math.round(18 * root.u)

            Row {
                spacing: 8
                visible: keyboard.layouts.length > 0
                Icon { anchors.verticalCenter: parent.verticalCenter; text: "keyboard_alt"; filled: true; color: root.colPrimary; font.pixelSize: 18 }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        const l = keyboard.layouts[keyboard.currentLayout]
                        return l ? (l.longName.toLowerCase().indexOf("dvorak") >= 0 ? "dvorak" : l.shortName) : "us"
                    }
                    color: root.colOnSurfaceVariant
                    font.pixelSize: Math.round(15 * root.u)
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: keyboard.layouts.length > 1
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
                }
            }

            Row {
                spacing: 6
                visible: root.batteryPercent >= 0
                Icon { anchors.verticalCenter: parent.verticalCenter; text: root.batteryCharging ? "bolt" : "battery_android_full"; filled: true; color: (root.batteryPercent <= 20 && !root.batteryCharging) ? root.colError : root.colPrimary; font.pixelSize: 18 }
                Label { anchors.verticalCenter: parent.verticalCenter; text: root.batteryPercent + "%"; color: root.colOnSurfaceVariant; font.pixelSize: Math.round(15 * root.u) }
            }
        }

        // User popup (near top of right column / user area)
        PopupCard {
            shown: root.openPopup === "users"
            x: rightColumn.x + rightColumn.width - width
            y: rightColumn.y - height - 10
            Repeater {
                model: userModel
                delegate: PopupItem {
                    required property int index
                    required property string name
                    required property string realName
                    required property string icon
                    readonly property bool current: index === root.userIndex
                    selected: current
                    label: realName || name
                    sublabel: realName ? name : ""
                    avatar: icon
                    onCurrentChanged: if (current) { root.userName = name; root.userRealName = realName; root.userIcon = icon }
                    Component.onCompleted: {
                        if (name === userModel.lastUser) root.userIndex = index
                        if (current) { root.userName = name; root.userRealName = realName; root.userIcon = icon }
                    }
                    onClicked: { root.userIndex = index; root.openPopup = ""; passwordInput.text = ""; root.focusPassword() }
                }
            }
        }

        // Session popup (anchored near session row)
        PopupCard {
            shown: root.openPopup === "sessions" && sessionModel.count > 1
            x: rightColumn.x + rightColumn.width - width
            y: rightColumn.y + sessionRow.y - height - 8
            Repeater {
                model: sessionModel
                delegate: PopupItem {
                    required property int index
                    required property string name
                    readonly property bool current: index === root.sessionIndex
                    selected: current
                    label: name
                    iconName: "desktop_windows"
                    onCurrentChanged: if (current) root.sessionName = name
                    Component.onCompleted: if (current) root.sessionName = name
                    onClicked: { root.sessionIndex = index; root.openPopup = ""; root.focusPassword() }
                }
            }
        }
    }

    // ════════════════════════ Wrong-password shake ════════════════════════
    SequentialAnimation {
        id: shake
        NumberAnimation { target: root; property: "shakeOffset"; to: -18; duration: 50 }
        NumberAnimation { target: root; property: "shakeOffset"; to: 18; duration: 50 }
        NumberAnimation { target: root; property: "shakeOffset"; to: -9; duration: 40 }
        NumberAnimation { target: root; property: "shakeOffset"; to: 9; duration: 40 }
        NumberAnimation { target: root; property: "shakeOffset"; to: 0; duration: 30 }
    }
    // shake is applied via transform on rightColumn

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.failed = true
            passwordInput.text = ""
            shake.restart()
            root.focusPassword()
        }
        function onLoginSucceeded() {
            root.revealed = false
            root.awake = false
        }
        function onInformationMessage(message) { root.infoMessage = message }
    }

    // ════════════════════════ Components ════════════════════════
    component Label: Text {
        color: root.colOnSurface
        font.family: fontMain.name
        font.variableAxes: root.mainAxes
        font.pixelSize: 16
        renderType: Text.NativeRendering
    }
    component Icon: Text {
        property bool filled: false
        color: root.colOnSurface
        renderType: filled ? Text.CurveRendering : Text.NativeRendering
        font.family: fontIcons.name !== "" ? fontIcons.name : "Material Symbols Rounded"
        font.hintingPreference: Font.PreferFullHinting
        font.variableAxes: ({ "FILL": filled ? 1 : 0, "opsz": 24, "wght": 500, "GRAD": 0 })
        font.pixelSize: 22
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    component Avatar: Item {
        id: avatar
        property real size: 96
        property alias source: faceImage.source
        width: size; height: size
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.alpha(root.colSecondaryContainer, 0.9)
        }
        Image {
            id: faceImage
            anchors.fill: parent
            anchors.margins: 2
            fillMode: Image.PreserveAspectCrop
            smooth: true
            mipmap: true
            asynchronous: true
            visible: false
            source: (avatar.source && avatar.source !== "") ? ("file://" + avatar.source) : ""
        }
        MultiEffect {
            anchors.fill: faceImage
            source: faceImage
            maskEnabled: true
            maskSource: avatarMask
            visible: faceImage.status === Image.Ready
        }
        Item {
            id: avatarMask
            anchors.fill: parent
            layer.enabled: true
            visible: false
            Rectangle { anchors.fill: parent; radius: width / 2; color: "white" }
        }
        Label {
            anchors.centerIn: parent
            visible: faceImage.status !== Image.Ready
            text: ((root.userRealName || root.userName || "U").charAt(0)).toUpperCase()
            font.pixelSize: avatar.size * 0.36
            font.weight: Font.DemiBold
            color: root.colOnSurface
        }
    }
    component PopupCard: Rectangle {
        id: card
        property bool shown: false
        visible: opacity > 0.01
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.96
        width: Math.round(320 * root.u)
        height: popupCol.implicitHeight + 20
        radius: 20
        color: Qt.alpha(root.colContainer, 0.96)
        border.width: 1
        border.color: Qt.alpha(root.colOnSurface, 0.1)
        z: 50
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: root.curveFastSpatial } }
        default property alias content: popupCol.data
        Column { id: popupCol; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 } spacing: 4 }
    }
    component PopupItem: Rectangle {
        id: pitem
        property bool selected: false
        property string label: ""
        property string sublabel: ""
        property string iconName: ""
        property string avatar: ""
        signal clicked()
        width: parent ? parent.width : 200
        height: 48
        radius: 12
        color: pitem.selected ? Qt.alpha(root.colPrimary, 0.16) : (pMouse.containsMouse ? Qt.alpha(root.colOnSurface, 0.07) : "transparent")
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Rectangle {
                visible: pitem.iconName !== "" && pitem.avatar === ""
                width: 28; height: 28; radius: 8
                color: Qt.alpha(root.colPrimary, 0.14)
                Icon { anchors.centerIn: parent; text: pitem.iconName; filled: true; color: root.colPrimary; font.pixelSize: 16 }
            }
            Avatar { visible: pitem.avatar !== ""; size: 28; source: pitem.avatar }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Label { text: pitem.label; font.pixelSize: 15; color: root.colOnSurface; elide: Text.ElideRight; width: pitem.width - 70 }
                Label { visible: pitem.sublabel !== ""; text: pitem.sublabel; font.pixelSize: 12; color: root.colOnSurfaceVariant; elide: Text.ElideRight; width: pitem.width - 70 }
            }
        }
        MouseArea { id: pMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pitem.clicked() }
    }
}
