pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Application lookup shared by the launcher, the overview and window cards.
Singleton {
    id: root

    // Ids of entries meant for other desktops (OnlyShowIn/NotShowIn) or whose
    // TryExec isn't installed, from scripts/hidden-apps.sh.
    property var hidden: ({})

    readonly property int entryCount: DesktopEntries.applications.values.length
    onEntryCountChanged: scan.running = true

    Process {
        id: scan

        running: true
        command: ["bash", Quickshell.shellPath("scripts/hidden-apps.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const map = {};
                    for (const id of JSON.parse(text)) map[id] = true;
                    root.hidden = map;
                } catch (e) {
                    console.warn("facet apps: bad hidden-apps output:", e);
                }
            }
        }
    }

    // Visible desktop entries matching query, best matches first: name prefix,
    // then name substring, then generic name / keywords / comment.
    function search(query) {
        const q = query.trim().toLowerCase();
        const scored = [];
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay || hidden[e.id]) continue;
            const name = e.name.toLowerCase();
            let score;
            if (!q || name.startsWith(q)) score = 0;
            else if (name.includes(q)) score = 1;
            else if (`${e.genericName} ${e.keywords} ${e.comment}`.toLowerCase().includes(q)) score = 2;
            else continue;
            scored.push({ entry: e, score: score });
        }
        scored.sort((a, b) => a.score - b.score || a.entry.name.localeCompare(b.entry.name));
        return scored.map(s => s.entry);
    }

    // Icon for a window's app id / class, falling back to a generic icon.
    function iconFor(appId) {
        const entry = appId ? DesktopEntries.heuristicLookup(appId) : null;
        return Quickshell.iconPath(entry?.icon ?? appId ?? "", "application-x-executable");
    }
}
