import QtQuick

// A segmented level control: click or drag along it to set a value in [0, 1].
Item {
    id: root

    property real value: 0
    property int segments: 24
    property color color: Theme.text
    signal moved(real value)

    implicitHeight: 14

    Meter {
        anchors.verticalCenter: parent.verticalCenter
        x: 4
        value: root.value
        segments: root.segments
        segmentHeight: 10
        segmentWidth: Math.max(2, Math.floor((root.width - 8 - (root.segments - 1) * spacing) / root.segments))
        color: root.color
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function set(x) {
            const v = Math.max(0, Math.min(1, x / width));
            root.moved(v);
        }

        onPressed: event => set(event.x)
        onPositionChanged: event => { if (pressed) set(event.x); }
        onWheel: event => root.moved(Math.max(0, Math.min(1, root.value + (event.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
