import QtQuick

// A row of sheared segments that fill from left to right, for levels like volume and charge.
Row {
    id: root

    property real value: 0
    property int segments: 6
    property color color: Theme.accent
    property color emptyColor: Theme.faint
    property int segmentWidth: 4
    property int segmentHeight: 11

    spacing: 3

    Repeater {
        model: root.segments

        Rectangle {
            required property int index
            readonly property bool lit: root.value > (index + 0.5) / root.segments

            width: root.segmentWidth
            height: root.segmentHeight
            antialiasing: true
            color: lit ? root.color : root.emptyColor
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, Theme.slant, 0, -Theme.slant * root.segmentHeight / 2,
                                     0, 1, 0, 0,
                                     0, 0, 1, 0,
                                     0, 0, 0, 1)
            }

            Behavior on color { ColorAnimation { duration: Theme.fast } }
        }
    }
}
