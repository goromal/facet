import QtQuick
import QtQuick.Shapes

// The facet logo: a hexagon outline with one filled facet.
Shape {
    id: root

    property real size: 16
    property color color: Theme.accent

    readonly property real _r: size / 2
    function vertex(i) {
        const a = -Math.PI / 2 + i * Math.PI / 3;
        return Qt.point(_r + _r * Math.cos(a), _r + _r * Math.sin(a));
    }

    width: size
    height: size
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "transparent"
        strokeColor: root.color
        strokeWidth: 1.2
        joinStyle: ShapePath.MiterJoin

        PathPolyline {
            path: [0, 1, 2, 3, 4, 5, 0].map(i => root.vertex(i))
        }
    }

    ShapePath {
        fillColor: root.color
        strokeColor: "transparent"

        PathPolyline {
            path: [root.vertex(0), root.vertex(1), Qt.point(root._r, root._r), root.vertex(0)]
        }
    }
}
