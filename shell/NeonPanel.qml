import QtQuick

// A black chamfered panel with an accent-colored edge that glows inward, like a lit Tron
// outline. The glow is a few inset outlines of fading strength rather than a
// blurred layer: the blur's cached layer wasn't re-rendered when a panel shrank
// (the launcher, as results narrowed), leaving a stale glowing outline behind.
Item {
    id: root

    property color fill: Theme.alpha(Theme.bg, 0.9)
    property color edge: Theme.accent
    property real cut: Theme.cut
    property real glow: 0.55

    ChamferRect {
        anchors.fill: parent
        cut: root.cut
        fill: root.fill
        stroke: "transparent"
        strokeWidth: 0
    }

    Repeater {
        model: [0.45, 0.25, 0.12]

        ChamferRect {
            required property real modelData
            required property int index
            readonly property real inset: index + 1

            x: inset
            y: inset
            width: root.width - 2 * inset
            height: root.height - 2 * inset
            cut: Math.max(0, root.cut - inset * 0.4)
            fill: "transparent"
            stroke: Theme.alpha(root.edge, modelData * root.glow / 0.55)
            strokeWidth: 1
        }
    }

    ChamferRect {
        anchors.fill: parent
        cut: root.cut
        fill: "transparent"
        stroke: root.edge
        strokeWidth: 1
    }
}
