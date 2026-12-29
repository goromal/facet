import QtQuick

// The desktop's look: the color themes, and a strip of wallpaper thumbnails to scroll or
// drag through. Click one to use it. The panel stays open, so several can be tried in a row.
Popout {
    id: root

    alignLeft: true
    panelWidth: 760

    onVisibleChanged: if (visible) {
        const at = Wallpapers.available.findIndex(w => w.index === Wallpapers.current);
        strip.positionViewAtIndex(Math.max(0, at), ListView.Center);
    }

    Section {
        title: "Theme"

        ThemePicker {
            width: parent.width
        }
    }

    Section {
        title: "Wallpaper"
        visible: Wallpapers.available.length > 0

        ListView {
            id: strip

            width: parent.width
            height: 117
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Wallpapers.available

            function scrollBy(delta) {
                const target = (glide.running ? glide.to : contentX) + delta;
                glide.to = Math.max(originX, Math.min(originX + contentWidth - width, target));
                glide.restart();
            }

            NumberAnimation {
                id: glide

                target: strip
                property: "contentX"
                duration: Theme.fast
                easing.type: Easing.OutCubic
            }

            // A plain mouse wheel scrolls the strip sideways too.
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => strip.scrollBy(-(event.angleDelta.y || event.angleDelta.x) * 1.8)
            }

            delegate: MouseArea {
                id: card

                required property var modelData
                readonly property bool current: Wallpapers.current === modelData.index
                readonly property bool pending: Wallpapers.pending === modelData.index

                width: 208
                height: 117
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Wallpapers.select(modelData.index)

                Image {
                    anchors.fill: parent
                    source: "file://" + card.modelData.thumbnail
                    asynchronous: true
                    opacity: card.current || card.containsMouse || card.pending ? 1 : 0.6

                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: card.current ? 2 : 1
                    border.color: card.current || card.containsMouse ? Theme.accent : Theme.line
                }

                Rectangle {
                    anchors.centerIn: parent
                    visible: card.pending
                    width: applying.implicitWidth + 16
                    height: 20
                    color: Theme.alpha(Theme.bg, 0.8)

                    Label {
                        id: applying

                        anchors.centerIn: parent
                        caps: true
                        text: "applying"
                        font.pixelSize: 9
                        color: Theme.accent
                    }
                }
            }
        }

        // Where the strip is scrolled to.
        Item {
            width: parent.width
            height: 6

            Rectangle {
                y: 4
                width: parent.width
                height: 1
                color: Theme.line
            }

            Rectangle {
                y: 3
                x: parent.width * strip.visibleArea.xPosition
                width: parent.width * strip.visibleArea.widthRatio
                height: 3
                color: Theme.accent
            }
        }
    }
}
