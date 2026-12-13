import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell

// The facet mark: the user's logo ($FACET_LOGO, a white-on-transparent image)
// tinted to `color`. Without a logo, a hexagon with one filled facet stands in.
Item {
    id: root

    property real size: 16
    property color color: Theme.accent

    readonly property string logo: Quickshell.env("FACET_LOGO") ?? ""

    width: size
    height: size

    Image {
        id: image

        anchors.fill: parent
        visible: false
        source: root.logo ? "file://" + root.logo : ""
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }

    MultiEffect {
        anchors.fill: parent
        visible: image.status === Image.Ready
        source: image
        colorization: 1.0
        colorizationColor: root.color
    }

    Shape {
        id: hex

        anchors.fill: parent
        visible: image.status !== Image.Ready
        preferredRendererType: Shape.CurveRenderer

        readonly property real r: root.size / 2
        function vertex(i) {
            const a = -Math.PI / 2 + i * Math.PI / 3;
            return Qt.point(r + r * Math.cos(a), r + r * Math.sin(a));
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: 1.2
            joinStyle: ShapePath.MiterJoin

            PathPolyline {
                path: [0, 1, 2, 3, 4, 5, 0].map(i => hex.vertex(i))
            }
        }

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"

            PathPolyline {
                path: [hex.vertex(0), hex.vertex(1), Qt.point(hex.r, hex.r), hex.vertex(0)]
            }
        }
    }
}
