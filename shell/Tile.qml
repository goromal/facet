import QtQuick

// A quick-settings toggle: chamfered tile, accent-filled while on.
MouseArea {
    id: root

    property string title
    property string detail
    property bool on: false

    implicitHeight: 48
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true

    ChamferRect {
        anchors.fill: parent
        cut: 8
        fill: root.on ? Theme.accentDim : (root.containsMouse ? Theme.surfaceHi : "transparent")
        stroke: root.on ? Theme.accent : Theme.line
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: 14
            rightMargin: 10
        }
        spacing: 2

        Label {
            caps: true
            text: root.title
            font.pixelSize: 10
            color: root.on ? Theme.text : Theme.muted
        }

        Label {
            width: parent.width
            text: root.detail
            elide: Text.ElideRight
            font.pixelSize: 12
            color: root.on ? Theme.text : Theme.muted
        }
    }
}
