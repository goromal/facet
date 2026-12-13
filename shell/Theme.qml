pragma Singleton

import QtQuick
import Quickshell

// Every color, font and metric the shell uses. Tune the look here first.
Singleton {
    // Tron: black surfaces, cyan light. Hyprland's borders and title bars use the
    // same values (hypr/hyprland.lua).
    readonly property color bg: "#000000"
    readonly property color surface: "#02070a"
    readonly property color surfaceHi: "#06161c"
    readonly property color line: "#0b3a44"
    readonly property color lineHi: "#13707e"

    readonly property color text: "#d6fbff"
    readonly property color muted: "#5f97a3"
    readonly property color faint: "#1c4650"

    // One electric accent; one warm color reserved for things that need attention.
    readonly property color accent: "#00e5ff"
    readonly property color accentDim: "#003c48"
    readonly property color alert: "#ff3d6e"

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
