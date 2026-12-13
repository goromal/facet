import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// GNOME-style overview: live thumbnails of every window (minimized ones included)
// laid out in a grid; click or Enter focuses one. Typing searches applications
// instead. Toggle with a Super tap, the bar's mark, or `facet ipc call overview toggle`.
PanelWindow {
    id: root

    readonly property bool open: Ui.overviewOpen
    property string query: ""
    property int selected: 0

    readonly property bool searching: query.trim() !== ""
    readonly property var apps: searching ? Apps.search(query) : []

    // Windows on the current workspace first, then minimized ones.
    readonly property var windows: {
        const all = Hyprland.toplevels.values.filter(t => t.wayland);
        const minimized = t => t.workspace?.name === "special:minimized";
        return all.filter(t => !minimized(t)).concat(all.filter(minimized));
    }

    // Grid geometry: the column count that gives the largest cards.
    readonly property rect area: Qt.rect(64, 150, width - 128, height - 150 - 64)
    readonly property var grid: {
        const n = Math.max(1, windows.length), gap = 28, aspect = 16 / 10;
        let best = { cols: 1, w: 0, h: 0 };
        for (let cols = 1; cols <= n; cols++) {
            const rows = Math.ceil(n / cols);
            let w = (area.width - (cols - 1) * gap) / cols;
            let h = (area.height - (rows - 1) * gap) / rows;
            w = Math.min(w, (h - 36) * aspect, 560);
            if (w > best.w) best = { cols: cols, w: w, h: w / aspect + 36 };
        }
        return best;
    }

    function close() {
        Ui.overviewOpen = false;
    }

    function addressOf(t) {
        return t.address.startsWith("0x") ? t.address : "0x" + t.address;
    }

    // The window to bring forward once the overview has closed.
    property var pendingActivate: null

    // Close first: while the overview is open it holds exclusive keyboard focus,
    // so focusing a window from here doesn't take, and Hyprland's bring_to_top
    // (which ignores its window argument) raised whatever window was focused
    // before. Once the overlay is gone, focus the chosen window and raise it by
    // address.
    function activate(t) {
        if (!t) return;
        pendingActivate = t;
        close();
        activateLater.restart();
    }

    function finishActivate() {
        const t = pendingActivate;
        pendingActivate = null;
        if (!t) return;
        const selector = `address:${addressOf(t)}`;
        if (t.workspace?.name === "special:minimized") {
            const ws = Hyprland.focusedWorkspace?.id ?? 1;
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${ws}, follow = false, window = "${selector}" })`);
        }
        Hyprland.dispatch(`hl.dsp.focus({ window = "${selector}" })`);
        Hyprland.dispatch(`hl.dsp.window.alter_zorder({ mode = "top", window = "${selector}" })`);
    }

    Timer {
        id: activateLater

        interval: 60
        onTriggered: root.finishActivate()
    }

    function move(delta) {
        if (windows.length === 0) return;
        selected = (selected + delta + windows.length) % windows.length;
    }

    onOpenChanged: {
        if (open) {
            Hyprland.refreshToplevels();
            query = "";
            search.text = "";
            selected = 0;
            search.forceActiveFocus();
        }
    }

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    visible: open
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "facet-overview"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "overview"

        function toggle(): void {
            Ui.toggleOverview();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.6)

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    // Search field: always focused, so typing anywhere searches.
    NeonPanel {
        id: searchBox

        width: 520
        height: 48
        anchors.horizontalCenter: parent.horizontalCenter
        y: 56
        cut: 10

        Mark {
            id: mark

            x: 18
            anchors.verticalCenter: parent.verticalCenter
            size: 16
        }

        TextInput {
            id: search

            anchors {
                left: mark.right
                leftMargin: 14
                right: parent.right
                rightMargin: 18
                verticalCenter: parent.verticalCenter
            }
            color: Theme.text
            selectionColor: Theme.accentDim
            font.family: Theme.sans
            font.pixelSize: 17
            onTextChanged: {
                root.query = text;
                results.currentIndex = 0;
            }

            Keys.onEscapePressed: root.close()
            Keys.onReturnPressed: root.searching ? results.launchCurrent() : root.activate(root.windows[root.selected])
            Keys.onEnterPressed: root.searching ? results.launchCurrent() : root.activate(root.windows[root.selected])
            Keys.onLeftPressed: event => { if (root.searching) event.accepted = false; else root.move(-1); }
            Keys.onRightPressed: event => { if (root.searching) event.accepted = false; else root.move(1); }
            Keys.onUpPressed: root.searching ? results.decrementCurrentIndex() : root.move(-root.grid.cols)
            Keys.onDownPressed: root.searching ? results.incrementCurrentIndex() : root.move(root.grid.cols)
            Keys.onTabPressed: root.searching ? results.incrementCurrentIndex() : root.move(1)

            Label {
                visible: !search.text
                text: "Type to search applications"
                font.pixelSize: 17
                color: Theme.faint
            }
        }
    }

    // App results while searching.
    NeonPanel {
        visible: root.searching
        width: 520
        height: Math.min(results.count, 8) * 40 + 16
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: searchBox.bottom
        anchors.topMargin: 12
        cut: 10
        fill: Theme.alpha(Theme.bg, 0.94)

        MouseArea {
            anchors.fill: parent
        }

        AppList {
            id: results

            anchors.fill: parent
            anchors.margins: 8
            apps: root.apps
            onLaunched: entry => {
                entry.execute();
                root.close();
            }
        }
    }

    Label {
        visible: !root.searching && root.windows.length === 0
        anchors.centerIn: parent
        caps: true
        text: "No open windows"
        font.pixelSize: 12
        color: Theme.muted
    }

    // Window cards.
    Grid {
        visible: !root.searching
        columns: root.grid.cols
        spacing: 28
        x: root.area.x + (root.area.width - width) / 2
        y: root.area.y + Math.max(0, (root.area.height - height) / 2)

        Repeater {
            model: root.windows

            MouseArea {
                id: card

                required property var modelData
                required property int index
                readonly property bool minimized: modelData.workspace?.name === "special:minimized"
                readonly property bool current: index === root.selected

                width: root.grid.w
                height: root.grid.h
                hoverEnabled: true
                onEntered: root.selected = index
                onClicked: root.activate(modelData)

                Item {
                    id: frame

                    width: parent.width
                    height: parent.height - 36

                    ScreencopyView {
                        id: thumb

                        anchors.centerIn: parent
                        captureSource: root.open ? card.modelData.wayland : null
                        live: root.open
                        constraintSize: Qt.size(frame.width - 8, frame.height - 8)
                        opacity: card.minimized ? 0.45 : 1
                    }

                    // Outline hugging the thumbnail: lit when selected.
                    Rectangle {
                        anchors.centerIn: thumb
                        width: thumb.width + 6
                        height: thumb.height + 6
                        radius: 6
                        color: "transparent"
                        border.width: card.current ? 2 : 1
                        border.color: card.current ? Theme.accent : Theme.line

                        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                    }

                    Label {
                        visible: card.minimized
                        anchors.centerIn: thumb
                        caps: true
                        text: "minimized"
                        font.pixelSize: 10
                        color: Theme.text
                    }

                    // Close button, shown while hovering, like GNOME's.
                    MouseArea {
                        visible: card.containsMouse
                        x: thumb.x + thumb.width - width / 2
                        y: thumb.y - height / 2
                        width: 24
                        height: 24
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.modelData.wayland?.close()

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Theme.bg
                            border.color: Theme.accent
                        }

                        Label {
                            anchors.centerIn: parent
                            text: "×"
                            font.pixelSize: 14
                            color: Theme.accent
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    spacing: 8

                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 18
                        source: Apps.iconFor(card.modelData.wayland?.appId)
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, card.width - 40)
                        elide: Text.ElideRight
                        text: card.modelData.title
                        font.pixelSize: 12
                        color: card.current ? Theme.text : Theme.muted
                    }
                }
            }
        }
    }
}
