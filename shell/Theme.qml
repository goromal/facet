pragma Singleton

import QtQuick
import Quickshell

// Every color, font and metric the shell uses. Tune the look here first.
Singleton {
    // Near-black surfaces separated by hairlines rather than shadows.
    readonly property color bg: "#08090c"
    readonly property color surface: "#0f1116"
    readonly property color surfaceHi: "#171a21"
    readonly property color line: "#252932"
    readonly property color lineHi: "#3a3f4b"

    readonly property color text: "#dde0e7"
    readonly property color muted: "#6d7383"
    readonly property color faint: "#3b404c"

    // One cold accent; one warm color reserved for things that need attention.
    readonly property color accent: "#7cc4ff"
    readonly property color accentDim: "#24435e"
    readonly property color alert: "#ff6a4d"

    readonly property string sans: "Space Grotesk"
    readonly property string mono: "JetBrains Mono"

    readonly property int gap: 10
    readonly property int barHeight: 34
    // Size of the 45-degree corner cut on every panel.
    readonly property int cut: 9
    // Horizontal shear of meter segments and workspace pips.
    readonly property real slant: -0.35

    readonly property int fast: 140
    readonly property int slow: 260

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // CSS color string for Canvas, which does not accept QML color values.
    function css(c, a) {
        const ch = v => Math.round(v * 255);
        return `rgba(${ch(c.r)}, ${ch(c.g)}, ${ch(c.b)}, ${a === undefined ? c.a : a})`;
    }
}
