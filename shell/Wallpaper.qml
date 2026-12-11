import QtQuick
import Quickshell
import Quickshell.Wayland

// A procedural wallpaper: dot grid, nested hexagons and 60-degree rules, plus a large clock.
// Everything is drawn from Theme colors, so there is no image file to keep in sync.
PanelWindow {
    id: root

    required property var modelData

    screen: modelData
    color: Theme.bg
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "facet-wallpaper"

    Canvas {
        id: canvas

        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function hexagon(ctx, cx, cy, r, rot) {
            ctx.beginPath();
            for (let i = 0; i <= 6; i++) {
                const a = rot + i * Math.PI / 3;
                const x = cx + r * Math.cos(a), y = cy + r * Math.sin(a);
                if (i === 0) ctx.moveTo(x, y);
                else ctx.lineTo(x, y);
            }
            ctx.stroke();
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width, h = height;
            ctx.reset();

            const g = ctx.createLinearGradient(0, 0, w * 0.4, h);
            g.addColorStop(0, "#0d0f14");
            g.addColorStop(1, Theme.css(Theme.bg));
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, w, h);

            // Dot grid.
            const step = 28;
            ctx.fillStyle = Theme.css(Theme.lineHi, 0.35);
            for (let x = step; x < w; x += step)
                for (let y = step; y < h; y += step)
                    ctx.fillRect(x, y, 1, 1);

            // Long 60-degree rules crossing the frame.
            ctx.lineWidth = 1;
            ctx.strokeStyle = Theme.css(Theme.line, 0.55);
            const k = Math.tan(Math.PI / 3);
            for (const x0 of [w * 0.18, w * 0.52, w * 0.86]) {
                ctx.beginPath();
                ctx.moveTo(x0, h);
                ctx.lineTo(x0 + h / k, 0);
                ctx.stroke();
            }

            // Nested hexagons, fading outward, with one accent ring.
            const cx = w * 0.7, cy = h * 0.46, base = Math.min(w, h) * 0.09;
            for (let i = 1; i <= 7; i++) {
                ctx.strokeStyle = Theme.css(Theme.lineHi, 0.5 - i * 0.055);
                ctx.lineWidth = 1;
                hexagon(ctx, cx, cy, base * i, 0);
            }
            ctx.strokeStyle = Theme.css(Theme.accent, 0.45);
            ctx.lineWidth = 1.5;
            hexagon(ctx, cx, cy, base * 3, 0);
            ctx.strokeStyle = Theme.css(Theme.accent, 0.18);
            ctx.lineWidth = 1;
            hexagon(ctx, cx, cy, base * 3.35, Math.PI / 6);

            // Spokes from the center to every other vertex of the outer ring.
            ctx.strokeStyle = Theme.css(Theme.lineHi, 0.18);
            for (let i = 0; i < 6; i += 2) {
                const a = i * Math.PI / 3;
                ctx.beginPath();
                ctx.moveTo(cx, cy);
                ctx.lineTo(cx + base * 7 * Math.cos(a), cy + base * 7 * Math.sin(a));
                ctx.stroke();
            }
            ctx.fillStyle = Theme.css(Theme.accent);
            ctx.fillRect(cx - 2, cy - 2, 4, 4);

            // Ruler ticks along the left edge.
            ctx.strokeStyle = Theme.css(Theme.muted, 0.4);
            for (let y = 80, i = 0; y < h - 60; y += 12, i++) {
                ctx.beginPath();
                ctx.moveTo(24, y);
                ctx.lineTo(i % 5 === 0 ? 40 : 31, y);
                ctx.stroke();
            }
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Column {
        anchors {
            left: parent.left
            bottom: parent.bottom
            leftMargin: 64
            bottomMargin: 56
        }
        spacing: 2

        Label {
            mono: true
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 88
            font.weight: Font.Light
            font.letterSpacing: -2
            color: Theme.alpha(Theme.text, 0.9)
        }

        Row {
            spacing: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 2
                color: Theme.accent
            }

            Label {
                caps: true
                text: Qt.formatDateTime(clock.date, "dddd · d MMMM yyyy")
                font.pixelSize: 13
                color: Theme.muted
            }
        }
    }
}
