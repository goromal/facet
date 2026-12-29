pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Every font and metric the shell uses, and the selected color palette. Tune the look here first.
Singleton {
    id: root

    // Tron: black surfaces, one electric light. The palettes are in themes.json, which
    // Hyprland's config, the GTK menus and the pointer use too. `facet theme` writes
    // the selected palette's name to the state file watched here.
    readonly property var palettes: JSON.parse(palettesFile.text())
    readonly property string name: {
        const saved = nameFile.text().trim();
        return palettes[saved] ? saved : "cyan";
    }
    readonly property var palette: palettes[name]

    readonly property color bg: palette.bg
    readonly property color backdrop: palette.backdrop
    readonly property color surface: palette.surface
    readonly property color surfaceHi: palette.surfaceHi
    readonly property color line: palette.line
    readonly property color lineHi: palette.lineHi

    readonly property color text: palette.text
    readonly property color muted: palette.muted
    readonly property color faint: palette.faint

    // One electric accent; one contrasting color reserved for things that need attention.
    readonly property color accent: palette.accent
    readonly property color accentDim: palette.accentDim
    readonly property color alert: palette.alert

    readonly property string sans: "Space Grotesk"
    readonly property string mono: "JetBrains Mono"

    readonly property int gap: 10
    readonly property int barHeight: 34
    readonly property int barRadius: 8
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

    FileView {
        id: palettesFile

        path: Quickshell.shellPath("themes.json")
        blockLoading: true
    }

    FileView {
        id: nameFile

        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/facet/theme"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
}
