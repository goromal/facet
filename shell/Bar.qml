import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The floating top bar: mark and workspaces, active window title, tray and status.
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

    ChamferRect {
        anchors.fill: parent
        fill: Theme.alpha(Theme.surface, 0.82)
        stroke: Theme.line
    }

    // A short accent tick along the top edge, offset past the cut corner.
    Rectangle {
        x: Theme.cut + 6
        y: 0
        width: 36
        height: 2
        color: Theme.accent
    }

    Row {
        anchors {
            left: parent.left
            leftMargin: Theme.cut + 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 14

        // The mark opens the launcher, like GNOME's Activities corner.
        MouseArea {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: Theme.barHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.toggleLauncher()

            Mark {
                anchors.centerIn: parent
                size: 14
                color: parent.containsMouse || Ui.launcherOpen ? Theme.text : Theme.accent
            }
        }

        Workspaces {
            anchors.verticalCenter: parent.verticalCenter
            monitor: root.monitor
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

    Label {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width * 0.25)
        caps: true
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 10
        color: Theme.muted
        text: {
            const t = Hyprland.activeToplevel;
            return t && t.workspace?.id === root.monitor?.activeWorkspace?.id ? t.title : "";
        }
    }

    Row {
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
