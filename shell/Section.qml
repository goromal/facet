import QtQuick

// A titled group of rows in a panel: small caps heading over a hairline.
Column {
    property string title
    default property alias rows: list.data

    width: parent ? parent.width : 0
    spacing: 6

    Row {
        spacing: 8

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: 6
            rotation: 45
            antialiasing: true
            color: Theme.accent
        }

        Label {
            caps: true
            text: parent.parent.title
            font.pixelSize: 9
            color: Theme.muted
        }
    }

    Column {
        id: list

        width: parent.width
        spacing: 3
    }
}
