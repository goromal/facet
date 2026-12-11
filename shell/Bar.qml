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

        Mark {
            anchors.verticalCenter: parent.verticalCenter
            size: 14
        }

        Workspaces {
            anchors.verticalCenter: parent.verticalCenter
            monitor: root.monitor
        }
    }

    Label {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width * 0.4)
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

        Tray {
            anchors.verticalCenter: parent.verticalCenter
            window: root
        }

        Status {
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
