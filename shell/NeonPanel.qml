import QtQuick
import QtQuick.Effects

// A black chamfered panel with a cyan edge that glows inward, like a lit
// Tron outline. The glow stays inside the item, so it works in a window that is
// exactly the panel's size.
Item {
    id: root

    property color fill: Theme.alpha(Theme.bg, 0.9)
    property color edge: Theme.accent
    property real cut: Theme.cut
    property real glow: 0.55

    // The glow source: a thick edge, blurred into a soft inner halo.
    ChamferRect {
        id: halo

        anchors.fill: parent
        cut: root.cut
        fill: "transparent"
        stroke: root.edge
        strokeWidth: 4
        visible: false
        layer.enabled: true
    }

    ChamferRect {
        anchors.fill: parent
        cut: root.cut
        fill: root.fill
        stroke: "transparent"
        strokeWidth: 0
    }

    MultiEffect {
        anchors.fill: parent
        source: halo
        blurEnabled: true
        blur: 1.0
        blurMax: 12
        opacity: root.glow
    }

    ChamferRect {
        anchors.fill: parent
        cut: root.cut
        fill: "transparent"
        stroke: root.edge
        strokeWidth: 1
    }
}
