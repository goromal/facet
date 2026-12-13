import QtQuick
import Quickshell

// Regenerates the wallpaper by starting the same user service the timer runs
// (wallpaper-regen.service). The icon spins until the new image lands, which
// Sensors notices as a change in ~/.background-image's mtime, or a minute passes.
MouseArea {
    id: root

    property bool busy: false
    property real startMtime: 0
    readonly property real mtime: Sensors.data ? Sensors.data.wallpaper.mtime : 0

    width: 22
    height: Theme.barHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onClicked: {
        if (busy) return;
        busy = true;
        startMtime = mtime;
        giveUp.restart();
        Quickshell.execDetached(["systemctl", "--user", "start", "wallpaper-regen.service"]);
    }
    onMtimeChanged: if (busy && mtime !== startMtime) busy = false
    onBusyChanged: if (!busy) icon.rotation = 0

    Timer {
        id: giveUp

        interval: 60000
        onTriggered: root.busy = false
    }

    // A circular arrow: an open arc with an arrowhead on its leading end.
    Canvas {
        id: icon

        anchors.centerIn: parent
        width: 14
        height: 14

        readonly property color tint: root.busy || root.containsMouse ? Theme.accent : Theme.muted
        onTintChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const c = Theme.css(tint), cx = 7, cy = 7, r = 5;
            const start = -0.3 * Math.PI, end = 1.45 * Math.PI;
            ctx.strokeStyle = c;
            ctx.fillStyle = c;
            ctx.lineWidth = 1.4;
            ctx.beginPath();
            ctx.arc(cx, cy, r, start, end);
            ctx.stroke();
            // Arrowhead at the arc's start, pointing back along it.
            const px = cx + r * Math.cos(start), py = cy + r * Math.sin(start);
            const dx = Math.sin(start), dy = -Math.cos(start);
            const nx = Math.cos(start), ny = Math.sin(start);
            ctx.beginPath();
            ctx.moveTo(px + dx * 3, py + dy * 3);
            ctx.lineTo(px + nx * 2.4, py + ny * 2.4);
            ctx.lineTo(px - nx * 2.4, py - ny * 2.4);
            ctx.closePath();
            ctx.fill();
        }

        RotationAnimation on rotation {
            running: root.busy
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
    }
}
