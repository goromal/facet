import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

// StatusNotifier tray icons, desaturated until hovered.
Row {
    id: root

    required property var window

    spacing: 8

    Repeater {
        model: SystemTray.items

        MouseArea {
            id: item

            required property SystemTrayItem modelData

            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onClicked: event => {
                if (event.button === Qt.LeftButton && !modelData.onlyMenu) {
                    modelData.activate();
                } else if (modelData.hasMenu) {
                    const p = root.window.contentItem.mapFromItem(item, 0, height + 8);
                    modelData.display(root.window, p.x, p.y);
                }
            }

            IconImage {
                anchors.fill: parent
                source: item.modelData.icon
                opacity: item.containsMouse ? 1 : 0.6

                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
        }
    }
}
