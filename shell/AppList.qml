import QtQuick
import Quickshell
import Quickshell.Widgets

// A keyboard-navigable list of applications; emits launched(entry) on Enter or click.
ListView {
    id: root

    property var apps: []
    signal launched(var entry)

    function launchCurrent() {
        if (apps[currentIndex]) launched(apps[currentIndex]);
    }

    clip: true
    model: apps
    highlightMoveDuration: Theme.fast
    boundsBehavior: Flickable.StopAtBounds

    highlight: Item {
        ChamferRect {
            anchors.fill: parent
            fill: Theme.surfaceHi
            stroke: "transparent"
            strokeWidth: 0
            cut: 6
        }

        Rectangle {
            width: 2
            height: parent.height - 12
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.accent
        }
    }

    delegate: MouseArea {
        id: row

        required property var modelData
        required property int index

        width: ListView.view.width
        height: 40
        hoverEnabled: true
        onEntered: root.currentIndex = index
        onClicked: root.launched(modelData)

        IconImage {
            id: icon

            x: 16
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 22
            source: Quickshell.iconPath(row.modelData.icon, "application-x-executable")
        }

        Label {
            anchors {
                left: icon.right
                leftMargin: 14
                verticalCenter: parent.verticalCenter
            }
            text: row.modelData.name
            font.pixelSize: 13
            color: row.ListView.isCurrentItem ? Theme.text : Theme.muted
        }

        Label {
            anchors {
                right: parent.right
                rightMargin: 16
                verticalCenter: parent.verticalCenter
            }
            caps: true
            text: row.modelData.genericName
            font.pixelSize: 9
            color: Theme.faint
        }
    }
}
