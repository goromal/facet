pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The wallpapers to choose from (`wallpaper-regen --list`, provided by the system) and
// the one in use. `facet wallpaper N` renders wallpaper N to Facet's own image, which
// nothing else replaces, then saves its number to the file watched here.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/facet"
    readonly property string image: stateDir + "/wallpaper.png"

    // [{ index, thumbnail }]
    property var available: []
    readonly property int current: parseInt(currentFile.text()) || -1
    // The one being rendered, or -1.
    property int pending: -1

    // The image was replaced.
    signal changed

    function select(index) {
        if (pending >= 0) return;
        pending = index;
        render.command = ["facet", "wallpaper", String(index)];
        render.running = true;
    }

    Process {
        id: render

        onExited: root.pending = -1
    }

    Process {
        running: true
        command: ["wallpaper-regen", "--list"]
        stdout: StdioCollector {
            onStreamFinished: root.available = text.trim().split("\n").filter(l => l).map(l => {
                const [index, thumbnail] = l.split("\t");
                return { index: parseInt(index), thumbnail: thumbnail };
            })
        }
    }

    FileView {
        id: currentFile

        path: root.stateDir + "/wallpaper"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: {
            reload();
            root.changed();
        }
    }
}
