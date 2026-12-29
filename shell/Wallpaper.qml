import QtQuick
import Quickshell
import Quickshell.Wayland

// The desktop background: the wallpaper picked in the bar (see Wallpapers), scaled to
// cover the screen and cross-faded when it changes.
// If the image is missing, a procedural geometric pattern with a clock stands in.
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

    readonly property bool hasImage: front.status === Image.Ready || back.status === Image.Ready

    // Which layer is showing; the other one loads the next image.
    property Image shown: front

    function reload() {
        const next = shown === front ? back : front;
        next.source = "";
        next.source = "file://" + Wallpapers.image;
    }

    Component.onCompleted: reload()

    Connections {
        target: Wallpapers
        function onChanged() { root.reload(); }
    }

    component Layer: Image {
        id: layer

        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(root.width, root.height)
        opacity: root.shown === layer ? 1 : 0
        onStatusChanged: if (status === Image.Ready) root.shown = layer

        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }

    Item {
        id: fallback

        anchors.fill: parent
        visible: !root.hasImage

        Canvas {
            id: canvas

            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            Connections {
                target: Theme
                function onPaletteChanged() { canvas.requestPaint(); }
            }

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
                g.addColorStop(0, Theme.css(Theme.backdrop));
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
                text: Qt.formatDateTime(clock.date, "h:mm AP")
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

    Layer { id: front }

    Layer { id: back }

    // A drone that follows the pointer while it's over bare desktop. This surface is
    // the compositor's background layer, so it never draws over windows, and it only
    // sees the pointer when nothing covers the desktop there.
    Drone {
        id: drone

        anchors.fill: parent
        pointer: Qt.point(desktop.mouseX, desktop.mouseY)
        pointerPresent: desktop.containsMouse
    }

    // Right-click the desktop to move the drone's pad; left-click sends it home to land
    // or back into the air.
    MouseArea {
        id: desktop

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) drone.toggleRecall();
            else drone.setHome(mouse.x, mouse.y);
        }
    }
}
