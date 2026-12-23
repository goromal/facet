import QtQuick
import Quickshell

// Remembers the open windows ("facet windows save"), which Facet reopens and
// puts back at the next login (once; the capture is then forgotten). Each click replaces what was remembered; the
// icon lights up briefly to acknowledge it.
MouseArea {
    id: root

    property bool flash: false

    width: 22
    height: Theme.barHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onClicked: {
        flash = true;
        flashOff.restart();
        Quickshell.execDetached(["facet", "windows", "save"]);
    }

    Timer {
        id: flashOff

        interval: 1200
        onTriggered: root.flash = false
    }

    // A capture frame: four corner brackets around a small window.
    Canvas {
        id: icon

        anchors.centerIn: parent
        width: 14
        height: 14

        readonly property color tint: root.flash || root.containsMouse ? Theme.accent : Theme.muted
        onTintChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const c = Theme.css(tint), e = 1, l = 4, s = 13;
            ctx.strokeStyle = c;
            ctx.fillStyle = c;
            ctx.lineWidth = 1.4;
            ctx.beginPath();
            for (const [x, y, dx, dy] of [[e, e, 1, 1], [s, e, -1, 1], [e, s, 1, -1], [s, s, -1, -1]]) {
                ctx.moveTo(x, y + dy * l);
                ctx.lineTo(x, y);
                ctx.lineTo(x + dx * l, y);
            }
            ctx.stroke();
            ctx.fillRect(4.5, 5, 5, 4);
        }
    }
}
