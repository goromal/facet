import QtQuick
import Quickshell

// A dropdown panel hanging under a bar item, right-aligned to it (or left-aligned,
// for items at the left end of the bar). Clicking
// anywhere outside closes it, like GNOME's top-bar menus.
PopupWindow {
    id: root

    required property Item anchorItem
    property int panelWidth: 320
    property bool alignLeft: false
    default property alias content: body.data

    // When the popup last closed. A click on the bar item that opened it first
    // closes it (outside click) and must not immediately reopen it.
    property real closedAt: 0

    function toggle() {
        if (visible) visible = false;
        else if (Date.now() - closedAt > 250) visible = true;
    }

    anchor.item: anchorItem
    anchor.rect.x: 0
    anchor.rect.y: 0
    anchor.rect.width: anchorItem.width
    anchor.rect.height: anchorItem.height + Theme.gap / 2
    anchor.edges: Edges.Bottom | (alignLeft ? Edges.Left : Edges.Right)
    anchor.gravity: Edges.Bottom | (alignLeft ? Edges.Right : Edges.Left)
    grabFocus: true
    color: "transparent"
    implicitWidth: panelWidth
    implicitHeight: body.implicitHeight + 36
    onVisibleChanged: if (!visible) closedAt = Date.now()

    NeonPanel {
        anchors.fill: parent
        fill: Theme.alpha(Theme.bg, 0.96)
        cut: 12
    }

    Column {
        id: body

        x: 18
        y: 18
        width: parent.width - 36
        spacing: 14
    }
}
