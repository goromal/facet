import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The floating top bar: mark and pinned apps, focused window title, vitals, tray and status.
PanelWindow {
    id: root

    required property var modelData
    readonly property var monitor: Hyprland.monitorFor(modelData)

    screen: modelData
    color: "transparent"
    implicitHeight: Theme.barHeight
    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: Theme.gap
        left: Theme.gap
        right: Theme.gap
    }
    WlrLayershell.namespace: "facet-bar"

    Connections {
        target: Ui

        function onPanelRequested(name) {
            if (!root.monitor?.focused) return;
            if (name === "quick") quick.toggle();
            else if (name === "vitals") vitals.toggle();
        }
    }

    NeonPanel {
        anchors.fill: parent
        radius: Theme.barRadius
    }

    Row {
        id: left

        anchors {
            left: parent.left
            leftMargin: Theme.cut + 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 14

        // The mark opens the overview, like GNOME's Activities corner.
        MouseArea {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: Theme.barHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.toggleOverview()

            Mark {
                anchors.centerIn: parent
                size: 14
                color: parent.containsMouse || Ui.overviewOpen ? Theme.text : Theme.accent
            }
        }

        WallpaperButton {
            anchors.verticalCenter: parent.verticalCenter
        }

        CaptureButton {
            anchors.verticalCenter: parent.verticalCenter
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 14
            color: Theme.line
        }

        Pinned {
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // The title gets whatever room the left and right groups leave, centered on
    // the bar when it fits and elided rather than overlapping either side.
    Label {
        readonly property real room: right.x - left.x - left.width - 48

        x: Math.max(left.x + left.width + 24, Math.min((parent.width - width) / 2, right.x - 24 - width))
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, room))
        visible: room > 60
        caps: true
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 10
        color: Theme.alert
        text: {
            const t = Hyprland.activeToplevel;
            return t && t.workspace?.id === root.monitor?.activeWorkspace?.id ? t.title : "";
        }
    }

    Row {
        id: right

        anchors {
            right: parent.right
            rightMargin: Theme.cut + 12
            verticalCenter: parent.verticalCenter
        }
        spacing: 18

        Vitals {
            id: vitals

            anchors.verticalCenter: parent.verticalCenter
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 14
            color: Theme.line
        }

        Tray {
            anchors.verticalCenter: parent.verticalCenter
            window: root
        }

        // Volume, battery and clock; clicking opens quick settings.
        MouseArea {
            id: statusArea

            anchors.verticalCenter: parent.verticalCenter
            width: status.implicitWidth
            height: Theme.barHeight
            cursorShape: Qt.PointingHandCursor
            onClicked: quick.toggle()

            Status {
                id: status

                anchors.verticalCenter: parent.verticalCenter
            }

            QuickSettings {
                id: quick

                anchorItem: statusArea
            }
        }
    }
}
