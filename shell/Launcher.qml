import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Application launcher over a dimmed screen. Toggle it with `facet ipc call launcher toggle`.
PanelWindow {
    id: root

    readonly property bool open: Ui.launcherOpen
    property string query: ""

    readonly property var apps: Apps.search(query)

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

        NeonPanel {
            anchors.fill: parent
            fill: Theme.alpha(Theme.bg, 0.94)
            cut: 14
        }

        // Swallow clicks so they don't reach the dismiss area behind the panel.
        MouseArea {
            anchors.fill: parent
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
            Keys.onReturnPressed: list.launchCurrent()
            Keys.onEnterPressed: list.launchCurrent()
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

        AppList {
            id: list

            anchors {
                top: rule.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 8
            }
            apps: root.apps
            onLaunched: entry => root.launch(entry)
        }
    }
}
