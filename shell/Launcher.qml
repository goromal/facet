import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// Application launcher over a dimmed screen. Toggle it with `facet ipc call launcher toggle`.
PanelWindow {
    id: root

    readonly property bool open: Ui.launcherOpen
    property string query: ""

    readonly property var apps: {
        const q = query.trim().toLowerCase();
        const scored = [];
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue;
            const name = e.name.toLowerCase();
            let score;
            if (!q) score = 0;
            else if (name.startsWith(q)) score = 0;
            else if (name.includes(q)) score = 1;
            else if (`${e.genericName} ${e.keywords} ${e.comment}`.toLowerCase().includes(q)) score = 2;
            else continue;
            scored.push({ entry: e, score: score });
        }
        scored.sort((a, b) => a.score - b.score || a.entry.name.localeCompare(b.entry.name));
        return scored.map(s => s.entry);
    }

    function close() {
        Ui.launcherOpen = false;
    }

    function launch(entry) {
        if (!entry) return;
        entry.execute();
        close();
    }

    onOpenChanged: {
        if (open) {
            query = "";
            search.text = "";
            list.currentIndex = 0;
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
    WlrLayershell.namespace: "facet-launcher"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            Ui.toggleLauncher();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.55)

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }

    Item {
        id: panel

        width: 560
        height: 64 + Math.min(list.count, 8) * 40 + 16
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.22

        ChamferRect {
            anchors.fill: parent
            fill: Theme.alpha(Theme.surface, 0.94)
            stroke: Theme.lineHi
            cut: 14
        }

        // Swallow clicks so they don't reach the dismiss area behind the panel.
        MouseArea {
            anchors.fill: parent
        }

        Rectangle {
            x: 14 + 8
            y: 0
            width: 48
            height: 2
            color: Theme.accent
        }

        Mark {
            id: mark

            x: 24
            y: 24
            size: 16
        }

        TextInput {
            id: search

            anchors {
                left: mark.right
                leftMargin: 14
                right: parent.right
                rightMargin: 24
                verticalCenter: mark.verticalCenter
            }
            color: Theme.text
            selectionColor: Theme.accentDim
            font.family: Theme.sans
            font.pixelSize: 18
            onTextChanged: {
                root.query = text;
                list.currentIndex = 0;
            }

            Keys.onEscapePressed: root.close()
            Keys.onReturnPressed: root.launch(root.apps[list.currentIndex])
            Keys.onEnterPressed: root.launch(root.apps[list.currentIndex])
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onTabPressed: list.incrementCurrentIndex()

            Label {
                visible: !search.text
                text: "Search applications"
                font.pixelSize: 18
                color: Theme.faint
            }
        }

        Rectangle {
            id: rule

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                topMargin: 64
                leftMargin: 1
                rightMargin: 1
            }
            height: 1
            color: Theme.line
        }

        ListView {
            id: list

            anchors {
                top: rule.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 8
            }
            clip: true
            model: root.apps
            highlightMoveDuration: Theme.fast
            boundsBehavior: Flickable.StopAtBounds

            highlight: Item {
                ChamferRect {
                    anchors.fill: parent
                    fill: Theme.surfaceHi
                    stroke: "transparent"
                    strokeWidth: 0
                    cut: 6
                }

                Rectangle {
                    width: 2
                    height: parent.height - 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.accent
                }
            }

            delegate: MouseArea {
                id: row

                required property var modelData
                required property int index

                width: ListView.view.width
                height: 40
                hoverEnabled: true
                onEntered: list.currentIndex = index
                onClicked: root.launch(modelData)

                IconImage {
                    id: icon

                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 20
                    source: Quickshell.iconPath(row.modelData.icon, "application-x-executable")
                }

                Label {
                    anchors {
                        left: icon.right
                        leftMargin: 14
                        verticalCenter: parent.verticalCenter
                    }
                    text: row.modelData.name
                    font.pixelSize: 13
                    color: row.ListView.isCurrentItem ? Theme.text : Theme.muted
                }

                Label {
                    anchors {
                        right: parent.right
                        rightMargin: 16
                        verticalCenter: parent.verticalCenter
                    }
                    caps: true
                    text: row.modelData.genericName
                    font.pixelSize: 9
                    color: Theme.faint
                }
            }
        }
    }
}
