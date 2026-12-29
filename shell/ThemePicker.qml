import QtQuick
import Quickshell

// One button per color theme; the swatch shows that theme's accent.
Row {
    id: root

    spacing: 8

    Repeater {
        id: buttons

        model: Object.keys(Theme.palettes)

        delegate: MouseArea {
            id: themeButton

            required property string modelData
            readonly property bool current: Theme.name === modelData

            width: (root.width - (buttons.count - 1) * root.spacing) / buttons.count
            implicitHeight: 30
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: if (!current) Quickshell.execDetached(["facet", "theme", modelData])

            ChamferRect {
                anchors.fill: parent
                cut: 6
                fill: themeButton.current ? Theme.accentDim : (themeButton.containsMouse ? Theme.surfaceHi : "transparent")
                stroke: themeButton.current ? Theme.accent : Theme.line
            }

            Row {
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.palettes[themeButton.modelData].accent
                }

                Label {
                    caps: true
                    text: themeButton.modelData
                    font.pixelSize: 9
                    color: themeButton.current ? Theme.text : Theme.muted
                }
            }
        }
    }
}
