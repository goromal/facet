import QtQuick
import QtQuick.Shapes

// A rectangle with 45-degree cuts on chosen corners: the shell's base panel shape.
Shape {
    id: root

    property color fill: Theme.surface
    property color stroke: Theme.line
    property real strokeWidth: 1
    property real cut: Theme.cut
    property bool cutTopLeft: true
    property bool cutTopRight: false
    property bool cutBottomRight: true
    property bool cutBottomLeft: false

    readonly property real _o: strokeWidth / 2
    readonly property real _l: _o
    readonly property real _t: _o
    readonly property real _r: width - _o
    readonly property real _b: height - _o

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        // Never fully transparent: when the fill turns transparent, the curve renderer
        // ignores a stroke color that changes with it, leaving the old outline.
        fillColor: Qt.rgba(root.fill.r, root.fill.g, root.fill.b, Math.max(root.fill.a, 1 / 255))
        strokeColor: root.strokeWidth > 0 ? root.stroke : "transparent"
        strokeWidth: root.strokeWidth
        joinStyle: ShapePath.MiterJoin

        PathPolyline {
            path: {
                const c = root.cut, l = root._l, t = root._t, r = root._r, b = root._b;
                const p = [];
                if (root.cutTopLeft) p.push(Qt.point(l, t + c), Qt.point(l + c, t));
                else p.push(Qt.point(l, t));
                if (root.cutTopRight) p.push(Qt.point(r - c, t), Qt.point(r, t + c));
                else p.push(Qt.point(r, t));
                if (root.cutBottomRight) p.push(Qt.point(r, b - c), Qt.point(r - c, b));
                else p.push(Qt.point(r, b));
                if (root.cutBottomLeft) p.push(Qt.point(l + c, b), Qt.point(l, b - c));
                else p.push(Qt.point(l, b));
                p.push(p[0]);
                return p;
            }
        }
    }
}
