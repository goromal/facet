import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

// Launch icons for the GNOME dash favorites (org.gnome.shell favorite-apps),
// so both desktops share one pinned-apps list.
Row {
    id: root

    property var ids: []

    readonly property var entries: {
        DesktopEntries.applications.values; // re-evaluate once entries load
        return ids.map(id => DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id)).filter(e => e);
    }

    spacing: 4

    Process {
        running: true
        command: ["dconf", "read", "/org/gnome/shell/favorite-apps"]
        stdout: StdioCollector {
            // dconf prints a GVariant string array: ['a.desktop', 'b.desktop']
            onStreamFinished: {
                try {
                    root.ids = JSON.parse(text.trim().replace(/'/g, '"')).map(s => s.replace(/\.desktop$/, ""));
                } catch (e) {
                    root.ids = [];
                }
            }
        }
    }

    Repeater {
        model: root.entries

        MouseArea {
            id: app

            required property var modelData

            width: 26
            height: Theme.barHeight
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: modelData.execute()

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                opacity: app.containsMouse ? 1 : 0.7

                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                width: app.containsMouse ? 14 : 0
                height: 2
                color: Theme.accent

                Behavior on width { NumberAnimation { duration: Theme.fast } }
            }
        }
    }
}
