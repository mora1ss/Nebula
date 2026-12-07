import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

Scope{
    id: root

    readonly property bool preview: GlobalStates.launcherPreview && !GlobalStates.appLauncherOpen
    readonly property bool want: !GlobalStates.launcherHosted
        && (GlobalStates.appLauncherOpen || GlobalStates.launcherPreview)

    onWantChanged: {
        if (root.want) {
            animationTimer.stop()
            loader.active = true
        } else if (loader.active) {
            animationTimer.start()
        }
    }

    Loader{
        id: loader
        active: false
        sourceComponent: PanelWindow{
            id: panelWindow

            property bool shown: false
            property real openT: 0

            onShownChanged: {
                if (panelWindow.shown) {
                    closeAnim.stop()
                    openAnim.restart()
                } else {
                    openAnim.stop()
                    closeAnim.restart()
                }
            }

            NumberAnimation {
                id: openAnim
                target: panelWindow
                property: "openT"
                to: 1
                duration: M3Motion.spatialDuration("default")
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1]
            }

            NumberAnimation {
                id: closeAnim
                target: panelWindow
                property: "openT"
                to: 0
                duration: Math.min(300, Appearance.duration.large - 60)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.3, 0.0, 0.8, 0.15, 1, 1]
            }

            anchors.left: true
            anchors.right: true
            anchors.top: true
            anchors.bottom: true
            WlrLayershell.namespace: "quickshell:appLauncher"
            WlrLayershell.layer: WlrLayer.Top
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.keyboardFocus: root.preview ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
            color: "transparent"

            Component.onCompleted: Qt.callLater(() => panelWindow.shown = Qt.binding(() => root.want))

            property Region inputRegion: Region {
                item: maskRect
                intersection: Intersection.Xor

                Region {
                    item: container
                    intersection: Intersection.Subtract
                }
            }
            property Region noInput: Region {}

            property Region handleInput: Region {
                Region { item: handleLeft }
                Region { item: handleRight }
                Region { item: handleTop }
                Region { item: handleBottom }
            }

            mask: root.preview ? panelWindow.handleInput : panelWindow.inputRegion

            property bool resizing: false
            property real anchorX: 0
            property real anchorY: 0

            readonly property real screenW: panelWindow.screen ? panelWindow.screen.width : panelWindow.width
            readonly property real insetL: 0
            readonly property real insetR: 0
            readonly property bool bottomMode: ServiceLauncher.position !== "center"
            readonly property real bottomBorder: (ServiceGaps.borderOn && ServiceGaps.borderFor("bottom") > 0) ? ServiceGaps.borderFor("bottom") : 0
            readonly property real bottomOffset: panelWindow.bottomMode ? panelWindow.bottomBorder : 0
            readonly property real joinR: (panelWindow.bottomMode && panelWindow.bottomBorder <= 0)
                ? Math.max(10, Math.min(ServiceLauncher.radius, 32))
                : 0

            function beginResize() {
                panelWindow.resizing = true
                panelWindow.anchorX = container.x + container.width / 2
                panelWindow.anchorY = container.y + container.height / 2
                ServiceLauncher.draft = { w: ServiceLauncher.panelWidth, h: child.height }
            }

            function dragTo(side, p) {
                const d = ServiceLauncher.draft
                if (!d) return
                const cx = panelWindow.anchorX
                const cy = panelWindow.anchorY
                let w = d.w
                let h = d.h
                if (side === "left") w = 2 * (cx - p.x)
                else if (side === "right") w = 2 * (p.x - cx)
                else if (side === "top") h = 2 * (cy - p.y)
                else h = 2 * (p.y - cy)
                ServiceLauncher.draft = {
                    w: ServiceLauncher.clampW(Math.min(w, panelWindow.screenW - panelWindow.insetL - panelWindow.insetR - 32)),
                    h: ServiceLauncher.clampH(Math.min(h, panelWindow.height - 32))
                }
            }

            function endResize() {
                const d = ServiceLauncher.draft
                panelWindow.resizing = false
                if (d) ServiceLauncher.setSize(d.w, d.h)
            }

            Rectangle {
                id: maskRect
                anchors.fill: parent
                color: "transparent"
            }

            HyprlandFocusGrab{
                id: grab
                windows: [panelWindow]
                active: loader.active && GlobalStates.appLauncherOpen
                onCleared: () => {
                    if (!active && !GlobalStates.toolsWidgetOpen && !ServiceTools.screenshotActive) {
                        GlobalStates.appLauncherOpen = false
                    }
                }
            }

            Item {
                id: container
                z: 10
                width: Math.max(20, child.width)
                height: Math.max(100, child.height)
                x: Math.max(16, Math.min(panelWindow.width - container.width - 16,
                    panelWindow.insetL + (panelWindow.width - panelWindow.insetL - panelWindow.insetR - container.width) / 2))
                y: panelWindow.bottomMode
                    ? Math.max(8, panelWindow.height - container.height - panelWindow.bottomOffset)
                    : (panelWindow.height - container.height) / 2

                Item {
                    id: card
                    readonly property real t: !panelWindow.resizing ? panelWindow.openT : 1
                    readonly property real pillW: Math.min(container.width, Math.max(240, container.width * 0.6))
                    readonly property real pillH: 56
                    readonly property real baseR: Math.min(card.height / 2, card.pillH / 2 + (ServiceLauncher.radius - card.pillH / 2) * card.t)
                    readonly property real topR: panelWindow.bottomMode ? Math.min(ServiceLauncher.radius, baseR) : baseR
                    readonly property real bottomR: panelWindow.bottomMode ? 0 : baseR
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: panelWindow.bottomMode
                        ? (container.height - height) + (1 - card.t) * 18
                        : (container.height - height) / 2 + (1 - card.t) * 36
                    width: card.pillW + (container.width - card.pillW) * card.t
                    height: card.pillH + (container.height - card.pillH) * card.t
                    opacity: Math.min(1, card.t * 5)
                    clip: card.t < 1

                    Rectangle {
                        anchors.fill: parent
                        topLeftRadius: card.topR
                        topRightRadius: card.topR
                        bottomLeftRadius: card.bottomR
                        bottomRightRadius: card.bottomR
                        color: Settings.layoutColor
                    }

                    Item {
                        id: child
                        anchors.centerIn: parent
                        width: ServiceLauncher.panelWidth
                        height: Math.min(ServiceLauncher.panelHeight, panelWindow.height - 32 - panelWindow.bottomOffset)
                        clip: true

                        AppLauncherContent{
                            anchors.fill: parent
                            preview: root.preview
                            enabled: !root.preview
                            entranceDelay: 170
                            entranceRise: 14
                            onClosed:{
                                GlobalStates.appLauncherOpen = false
                            }
                        }
                    }
                }

                // Concave corner "ears" joining the bottom-attached launcher to the screen edge.
                Shape {
                    id: joinCorners
                    visible: panelWindow.bottomMode && panelWindow.joinR > 0 && card.t > 0.95
                    x: card.x - joinCorners.r - 2
                    y: card.y + card.height - joinCorners.r - 2
                    width: card.width + (joinCorners.r + 2) * 2
                    height: joinCorners.r + 4
                    preferredRendererType: Shape.CurveRenderer
                    antialiasing: true

                    readonly property real r: panelWindow.joinR
                    readonly property real lx: r + 2
                    readonly property real rx: width - (r + 2)
                    readonly property real by: r + 2

                    // Bottom-left ear: extends outward along the screen edge and curves up to the card side.
                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillColor: Settings.layoutColor
                        startX: joinCorners.lx
                        startY: joinCorners.by

                        PathLine { x: joinCorners.lx - joinCorners.r; y: joinCorners.by }
                        PathQuad {
                            controlX: joinCorners.lx
                            controlY: joinCorners.by
                            x: joinCorners.lx
                            y: joinCorners.by - joinCorners.r
                        }
                        PathLine { x: joinCorners.lx; y: joinCorners.by }
                    }

                    // Bottom-right ear.
                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillColor: Settings.layoutColor
                        startX: joinCorners.rx
                        startY: joinCorners.by

                        PathLine { x: joinCorners.rx + joinCorners.r; y: joinCorners.by }
                        PathQuad {
                            controlX: joinCorners.rx
                            controlY: joinCorners.by
                            x: joinCorners.rx
                            y: joinCorners.by - joinCorners.r
                        }
                        PathLine { x: joinCorners.rx; y: joinCorners.by }
                    }
                }
            }

            SizeHandle {
                id: handleLeft
                win: panelWindow
                side: "left"
                x: container.x - width / 2 + 4
                y: container.y + container.height / 2 - height / 2
            }
            SizeHandle {
                id: handleRight
                win: panelWindow
                side: "right"
                x: container.x + container.width - width / 2 - 4
                y: container.y + container.height / 2 - height / 2
            }
            SizeHandle {
                id: handleTop
                win: panelWindow
                side: "top"
                x: container.x + container.width / 2 - width / 2
                y: container.y - height / 2 + 4
            }
            SizeHandle {
                id: handleBottom
                win: panelWindow
                side: "bottom"
                x: container.x + container.width / 2 - width / 2
                y: container.y + container.height - height / 2 - 4
            }

            Rectangle {
                z: 61
                visible: panelWindow.resizing
                x: container.x + (container.width - width) / 2
                y: container.y + (container.height - height) / 2
                width: sizeText.implicitWidth + 24
                height: 32
                radius: 16
                color: Colors.inverseSurface
                CustomText {
                    id: sizeText
                    anchors.centerIn: parent
                    content: ServiceLauncher.panelWidth + " × " + ServiceLauncher.panelHeight
                    size: 13
                    weight: 700
                    customColor: Colors.inverseSurfaceText
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    component SizeHandle: MouseArea {
        id: handle
        property string side: "right"
        property var win: null
        readonly property bool vertical: handle.side === "left" || handle.side === "right"
        z: 60
        visible: root.preview
        width: handle.vertical ? 18 : 80
        height: handle.vertical ? 80 : 18
        hoverEnabled: true
        preventStealing: true
        cursorShape: handle.vertical ? Qt.SizeHorCursor : Qt.SizeVerCursor
        onPressed: handle.win.beginResize()
        onPositionChanged: mouse => {
            if (handle.pressed)
                handle.win.dragTo(handle.side, handle.mapToItem(null, mouse.x, mouse.y))
        }
        onReleased: handle.win.endResize()
        onCanceled: handle.win.endResize()

        Rectangle {
            anchors.centerIn: parent
            width: handle.vertical ? 5 : (handle.containsMouse || handle.pressed ? 60 : 46)
            height: handle.vertical ? (handle.containsMouse || handle.pressed ? 60 : 46) : 5
            radius: 2.5
            color: handle.pressed ? Colors.primary : handle.containsMouse ? Qt.alpha(Colors.primary, 0.85)
                                                                          : Qt.alpha(Colors.outline, 0.9)
            Behavior on width { SpatialAnim { speed: "fast" } }
            Behavior on height { SpatialAnim { speed: "fast" } }
        }
    }

    Timer{
        id: animationTimer
        interval: Appearance.duration.large
        onTriggered:{
            loader.active = false
        }
    }

    GlobalShortcut{
        name: "appLauncher"
        onPressed:{
            GlobalStates.appLauncherOpen = !GlobalStates.appLauncherOpen
        }
    }

}
