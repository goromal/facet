import QtQuick

// One "label ........ value" line in a panel.
Item {
    property string label
    property string value
    property color valueColor: Theme.text

    width: parent ? parent.width : 0
    implicitHeight: 18

    Label {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: parent.label
        font.pixelSize: 11
        color: Theme.muted
    }

    Label {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        mono: true
        text: parent.value
        font.pixelSize: 11
        color: parent.valueColor
    }
}
