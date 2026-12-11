import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// Right side of the bar: volume and battery meters, then the clock.
Row {
    id: root

    spacing: 18

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real charge: {
        if (!battery) return 0;
        if (battery.energyCapacity > 0) return battery.energy / battery.energyCapacity;
        return battery.percentage > 1 ? battery.percentage / 100 : battery.percentage;
    }

    PwObjectTracker {
        objects: [root.sink]
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    // Click to mute, scroll to change volume.
    MouseArea {
        anchors.verticalCenter: parent.verticalCenter
        width: volume.implicitWidth
        height: Theme.barHeight
        visible: root.sink !== null
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
        onWheel: event => {
            const audio = root.sink?.audio;
            if (!audio) return;
            const step = event.angleDelta.y > 0 ? 0.05 : -0.05;
            audio.volume = Math.max(0, Math.min(1, audio.volume + step));
        }

        Row {
            id: volume

            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Label {
                caps: true
                text: root.sink?.audio?.muted ? "mut" : "vol"
                font.pixelSize: 10
                color: root.sink?.audio?.muted ? Theme.alert : Theme.muted
                anchors.verticalCenter: parent.verticalCenter
            }

            Meter {
                anchors.verticalCenter: parent.verticalCenter
                value: root.sink?.audio?.muted ? 0 : (root.sink?.audio?.volume ?? 0)
                color: Theme.text
            }
        }
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7
        visible: root.hasBattery

        Label {
            caps: true
            text: root.battery?.state === UPowerDeviceState.Charging ? "chg" : "bat"
            font.pixelSize: 10
            color: Theme.muted
            anchors.verticalCenter: parent.verticalCenter
        }

        Meter {
            anchors.verticalCenter: parent.verticalCenter
            value: root.charge
            color: root.charge < 0.15 ? Theme.alert : Theme.text
        }

        Label {
            mono: true
            text: Math.round(root.charge * 100)
            font.pixelSize: 11
            color: Theme.muted
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 14
        color: Theme.line
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Label {
            caps: true
            text: Qt.formatDateTime(clock.date, "ddd d MMM")
            font.pixelSize: 10
            color: Theme.muted
            anchors.verticalCenter: parent.verticalCenter
        }

        Label {
            mono: true
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 13
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
