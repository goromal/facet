import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// GNOME's snap preview. While a window is dragged against a screen edge, the
// facet-csd plugin sends a "facetsnap" event ("left,<monitor>", "right,<monitor>",
// "maximize,<monitor>" or "none"), and this outlines where the window lands if it
// is dropped there: the rectangles facet.snap in hyprland.lua fills.
PanelWindow {
    id: root

    required property var modelData
    readonly property var monitor: Hyprland.monitorFor(modelData)

    // The zone offered on this monitor, or "".
    property string zone: ""
    // The last zone offered, kept while the outline fades out.
    property string shownZone: ""

    // Same geometry as facet.snap: below the bar, gaps all round.
    readonly property int top: Theme.gap + Theme.barHeight + Theme.gap
    readonly property int half: Math.floor((width - 3 * Theme.gap) / 2)

    screen: modelData
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "facet-snap"
    // Takes no input: the drag and its release belong to the compositor.
    mask: Region {}
    visible: zone !== "" || outline.opacity > 0

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "facetsnap") return;
            const [zone, name] = event.data.split(",");
            root.zone = zone !== "none" && name === root.monitor?.name ? zone : "";
            if (root.zone !== "") root.shownZone = root.zone;
        }
    }

    NeonPanel {
        id: outline

        readonly property bool settled: opacity === 1

        x: root.shownZone === "right" ? 2 * Theme.gap + root.half : Theme.gap
        y: root.top
        width: root.shownZone === "maximize" ? root.width - 2 * Theme.gap : root.half
        height: root.height - root.top - Theme.gap
        fill: Theme.alpha(Theme.accent, 0.14)
        glow: 0.9
        opacity: root.zone !== "" ? 1 : 0
        scale: root.zone !== "" ? 1 : 0.97

        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        // Slides between zones only while already showing.
        Behavior on x { enabled: outline.settled; NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: outline.settled; NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
    }
}
