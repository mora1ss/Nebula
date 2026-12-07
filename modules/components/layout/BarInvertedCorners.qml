import QtQuick
import QtQuick.Shapes
import qs.modules.utils
import qs.modules.components.Bar

Item {
    id: root

    required property var surface

    visible: BarLayout.isInverted(surface.edge) && surface.present && surface.visible
    anchors.fill: parent

    readonly property real cornerR: {
        const g = surface.gaps
        const r = g && typeof g.radius === "number" ? g.radius : 20
        const h = Math.max(0, surface.barH)
        if (r < 0) return Math.min(20, h > 0 ? h : 20)
        return Math.max(0, Math.min(r, h > 0 ? h : 20, 72))
    }

    // Bottom of the bar strip in bar-local coords (distance from near screen edge).
    readonly property real barBottom: {
        const b = surface.sdfBot
        if (b > 0)
            return b
        return surface.edgeInset + surface.barH
    }

    readonly property real leftEnd: Math.max(0, surface.sideStart)
    readonly property real rightEnd: Math.min(surface.width, surface.width - surface.sideEnd)
    readonly property bool wideEnough: (rightEnd - leftEnd) > cornerR * 2 + 8
    readonly property bool leftAtEdge: surface.sideStart < 2
    readonly property bool rightAtEdge: surface.sideEnd < 2

    // Map a point from bar-local coords to this item's coords (pre-transform).
    function p(lx, ly) {
        return surface.toScreen(lx, ly, 0, 0)
    }

    // Concave "ear": extends bar background down the screen edge and curves
    // inward to meet the bar's inner edge. Quadratic curve bowed toward the
    // junction gives a smooth concave scoop (Caelestia-style inverted corner).
    component Corner: Shape {
        id: corner
        required property real jx
        required property real jy
        required property real ex
        required property real ey
        required property real bx
        required property real by

        x: Math.min(jx, ex, bx) - 1
        y: Math.min(jy, ey, by) - 1
        width: Math.max(jx, ex, bx) - Math.min(jx, ex, bx) + 2
        height: Math.max(jy, ey, by) - Math.min(jy, ey, by) + 2
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Colors.surface
            startX: corner.jx - corner.x
            startY: corner.jy - corner.y

            PathLine {
                x: corner.ex - corner.x
                y: corner.ey - corner.y
            }
            PathQuad {
                controlX: corner.jx - corner.x
                controlY: corner.jy - corner.y
                x: corner.bx - corner.x
                y: corner.by - corner.y
            }
            PathLine {
                x: corner.jx - corner.x
                y: corner.jy - corner.y
            }
        }
    }

    // Left/start corner (bar-local: junction at leftEnd,barBottom)
    Corner {
        visible: root.visible && root.wideEnough && root.leftAtEdge && root.cornerR > 0
        readonly property point pj: root.p(root.leftEnd, root.barBottom)
        readonly property point pe: root.p(root.leftEnd, root.barBottom + root.cornerR)
        readonly property point pb: root.p(root.leftEnd + root.cornerR, root.barBottom)
        jx: pj.x; jy: pj.y
        ex: pe.x; ey: pe.y
        bx: pb.x; by: pb.y
    }

    // Right/end corner
    Corner {
        visible: root.visible && root.wideEnough && root.rightAtEdge && root.cornerR > 0
        readonly property point pj: root.p(root.rightEnd, root.barBottom)
        readonly property point pe: root.p(root.rightEnd, root.barBottom + root.cornerR)
        readonly property point pb: root.p(root.rightEnd - root.cornerR, root.barBottom)
        jx: pj.x; jy: pj.y
        ex: pe.x; ey: pe.y
        bx: pb.x; by: pb.y
    }
}
