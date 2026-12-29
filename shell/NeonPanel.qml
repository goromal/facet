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
    // When set, the panel has rounded corners instead of cut ones.
    property real radius: 0

    component Outline: Item {
        id: outline

        property color fill
        property color stroke
        property real strokeWidth: 1
        property real inset: 0

        ChamferRect {
            anchors.fill: parent
            visible: root.radius === 0
            cut: Math.max(0, root.cut - outline.inset * 0.4)
            fill: outline.fill
            stroke: outline.stroke
            strokeWidth: outline.strokeWidth
        }

        Rectangle {
            anchors.fill: parent
            visible: root.radius > 0
            radius: Math.max(0, root.radius - outline.inset)
            color: outline.fill
            border.color: outline.stroke
            border.width: outline.strokeWidth
        }
    }

    Outline {
        anchors.fill: parent
        fill: root.fill
        stroke: "transparent"
        strokeWidth: 0
    }

    Repeater {
        model: [0.45, 0.25, 0.12]

        Outline {
            required property real modelData
            required property int index

            inset: index + 1
            x: inset
            y: inset
            width: root.width - 2 * inset
            height: root.height - 2 * inset
            fill: "transparent"
            stroke: Theme.alpha(root.edge, modelData * root.glow / 0.55)
            strokeWidth: 1
        }
    }

    Outline {
        anchors.fill: parent
        fill: "transparent"
        stroke: root.edge
        strokeWidth: 1
    }
}
