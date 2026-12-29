import QtQuick

// One "label ........ value" line in a panel. With a fraction in [0, 1], a level
// bar sits under the line (alert-colored above alertAt).
Column {
    id: root

    property string label
    property string value
    property color valueColor: Theme.text
    property real fraction: -1
    property real alertAt: 0.85

    width: parent ? parent.width : 0
    spacing: 4

    Item {
        width: parent.width
        implicitHeight: 18

        Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            font.pixelSize: 11
            color: Theme.muted
        }

        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            mono: true
            text: root.value
            font.pixelSize: 11
            color: root.valueColor
        }
    }

    Meter {
        visible: root.fraction >= 0
        x: 2
        value: Math.max(0, root.fraction)
        segments: 24
        segmentHeight: 5
        segmentWidth: Math.max(2, Math.floor((root.width - 4 - (segments - 1) * spacing) / segments))
        color: root.fraction > root.alertAt ? Theme.alert : Theme.accent
    }
}
