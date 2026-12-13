pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Shell-wide UI state shared by components that don't reference each other.
Singleton {
    id: root

    property bool launcherOpen: false
    property bool overviewOpen: false

    // Asks the bar on the focused monitor to toggle one of its dropdowns.
    signal panelRequested(string name)
    // Asks the lock screen to lock the session.
    signal lockRequested

    function toggleLauncher() {
        overviewOpen = false;
        launcherOpen = !launcherOpen;
    }

    function toggleOverview() {
        launcherOpen = false;
        overviewOpen = !overviewOpen;
    }

    IpcHandler {
        target: "panel"

        // name: "quick" (quick settings) or "vitals" (sensor panel)
        function toggle(name: string): void {
            root.panelRequested(name);
        }
    }
}
