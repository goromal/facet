import QtQuick
import Quickshell
import Quickshell.Hyprland

// Workspace pips: a long accent bar for the focused workspace, an outlined
// parallelogram for occupied ones, a faint stub for empty ones.
Row {
    id: root

    required property var monitor
    property int minimum: 5

    readonly property var occupied: {
        const ids = {};
        for (const ws of Hyprland.workspaces.values)
            if (ws.id > 0 && ws.toplevels.values.length > 0) ids[ws.id] = true;
        return ids;
    }
    readonly property int count: {
        let n = minimum;
        for (const ws of Hyprland.workspaces.values)
            if (ws.id > n) n = ws.id;
        return n;
    }
    readonly property int activeId: monitor?.activeWorkspace?.id ?? 1

    spacing: 6

    Repeater {
        model: root.count

        Item {
            id: pip

            required property int index
            readonly property int wsId: index + 1
            readonly property bool active: wsId === root.activeId
            readonly property bool filled: root.occupied[wsId] === true

            width: active ? 26 : 10
            height: Theme.barHeight

            Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: pip.active ? 8 : (pip.filled ? 8 : 4)
                antialiasing: true
                color: pip.active ? Theme.accent : "transparent"
                border.width: pip.active ? 0 : 1
                border.color: pip.filled ? Theme.text : Theme.faint
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, Theme.slant, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }

                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Behavior on height { NumberAnimation { duration: Theme.fast } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Hypr.focusWorkspace(pip.wsId)
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => Hypr.cycleWorkspace(event.angleDelta.y < 0 ? 1 : -1)
    }
}
