import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Wayland

// Notification daemon plus popup cards stacked under the bar's right end.
Scope {
    id: root

    NotificationServer {
        id: server

        actionsSupported: true
        bodyMarkupSupported: false
        imageSupported: false
        onNotification: n => n.tracked = true
    }

    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        visible: server.trackedNotifications.values.length > 0
        color: "transparent"
        implicitWidth: 360
        implicitHeight: stack.implicitHeight
        anchors {
            top: true
            right: true
        }
        margins {
            top: Theme.gap
            right: Theme.gap
        }
        exclusionMode: ExclusionMode.Normal
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "facet-notifications"

        Column {
            id: stack

            width: parent.width
            spacing: 8

            Repeater {
                model: server.trackedNotifications

                MouseArea {
                    id: card

                    required property Notification modelData
                    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical

                    width: stack.width
                    height: body.implicitHeight + 28
                    hoverEnabled: true
                    onClicked: modelData.dismiss()

                    Timer {
                        running: !card.critical && !card.containsMouse
                        interval: card.modelData.expireTimeout > 0 ? card.modelData.expireTimeout : 6000
                        onTriggered: card.modelData.expire()
                    }

                    ChamferRect {
                        anchors.fill: parent
                        fill: Theme.alpha(Theme.surface, 0.95)
                        stroke: card.critical ? Theme.alert : Theme.lineHi
                    }

                    Rectangle {
                        x: 0
                        y: Theme.cut
                        width: 2
                        height: parent.height - Theme.cut * 2
                        color: card.critical ? Theme.alert : Theme.accent
                    }

                    Column {
                        id: body

                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 14
                            leftMargin: 18
                        }
                        spacing: 4

                        Label {
                            caps: true
                            text: card.modelData.appName || "notice"
                            font.pixelSize: 9
                            color: Theme.muted
                        }

                        Label {
                            width: parent.width
                            text: card.modelData.summary
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Label {
                            width: parent.width
                            visible: text !== ""
                            text: card.modelData.body
                            textFormat: Text.PlainText
                            font.pixelSize: 11
                            color: Theme.muted
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                        }

                        Row {
                            visible: card.modelData.actions.length > 0
                            spacing: 12
                            topPadding: 4

                            Repeater {
                                model: card.modelData.actions

                                Label {
                                    required property NotificationAction modelData

                                    caps: true
                                    text: modelData.text
                                    font.pixelSize: 10
                                    color: Theme.accent

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: parent.modelData.invoke()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
