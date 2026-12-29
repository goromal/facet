import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

// GNOME-style quick settings: battery, volume and brightness sliders, toggles
// for Wi-Fi, Bluetooth, power mode and the microphone, and session actions.
Popout {
    id: root

    panelWidth: 340

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var battery: UPower.displayDevice
    readonly property var backlight: Sensors.data ? Sensors.data.backlight : null
    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNetwork: wifiDevice ? (wifiDevice.networks.values.find(n => n.connected) ?? null) : null
    readonly property var bluetooth: Bluetooth.defaultAdapter

    // Brightness requested by the slider, shown until the sampler catches up.
    property real pendingBrightness: -1

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    Timer {
        id: brightnessSettle

        interval: 4000
        onTriggered: root.pendingBrightness = -1
    }

    // Battery and power-source summary.
    Item {
        width: parent.width
        height: 22
        visible: root.battery?.isLaptopBattery ?? false

        Label {
            anchors.verticalCenter: parent.verticalCenter
            mono: true
            text: Math.round((root.battery?.percentage ?? 0) * (root.battery?.percentage > 1 ? 1 : 100)) + "%"
            font.pixelSize: 18
            font.weight: Font.Light
        }

        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            caps: true
            font.pixelSize: 9
            color: Theme.muted
            text: {
                const b = root.battery;
                if (!b) return "";
                if (b.state === UPowerDeviceState.Charging)
                    return b.timeToFull > 0 ? "full in " + Sensors.duration(b.timeToFull) : "charging";
                if (b.state === UPowerDeviceState.FullyCharged) return "fully charged";
                return b.timeToEmpty > 0 ? Sensors.duration(b.timeToEmpty) + " left" : "on battery";
            }
        }
    }

    Section {
        title: "Volume · " + (root.sink?.description ?? "no output")

        Slider {
            width: parent.width
            value: root.sink?.audio?.muted ? 0 : (root.sink?.audio?.volume ?? 0)
            onMoved: v => {
                if (!root.sink?.audio) return;
                root.sink.audio.muted = false;
                root.sink.audio.volume = v;
            }
        }
    }

    Section {
        title: "Brightness"
        visible: root.backlight !== null

        Slider {
            width: parent.width
            value: root.pendingBrightness >= 0 ? root.pendingBrightness
                : (root.backlight ? root.backlight.current / root.backlight.max : 0)
            onMoved: v => {
                // Never set 0: on many panels that turns the backlight fully off.
                const pct = Math.max(1, Math.round(v * 100));
                root.pendingBrightness = pct / 100;
                brightnessSettle.restart();
                Quickshell.execDetached(["brightnessctl", "--quiet", "set", pct + "%"]);
            }
        }
    }

    Grid {
        width: parent.width
        columns: 2
        columnSpacing: 8
        rowSpacing: 8

        readonly property real cell: (width - columnSpacing) / 2

        Tile {
            width: parent.cell
            title: "Wi-Fi"
            on: Networking.wifiEnabled
            detail: !Networking.wifiEnabled ? "Off" : (root.wifiNetwork?.name ?? "Not connected")
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        }

        Tile {
            width: parent.cell
            title: "Power mode"
            on: PowerProfiles.profile !== PowerProfile.Balanced
            detail: ({
                [PowerProfile.PowerSaver]: "Power saver",
                [PowerProfile.Balanced]: "Balanced",
                [PowerProfile.Performance]: "Performance"
            })[PowerProfiles.profile] ?? "–"
            onClicked: {
                const order = [PowerProfile.PowerSaver, PowerProfile.Balanced];
                if (PowerProfiles.hasPerformanceProfile) order.push(PowerProfile.Performance);
                PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length];
            }
        }

        Tile {
            width: parent.cell
            title: "Microphone"
            on: !(root.source?.audio?.muted ?? true)
            detail: root.source?.audio?.muted ? "Muted" : "Live"
            onClicked: if (root.source?.audio) root.source.audio.muted = !root.source.audio.muted
        }

        Tile {
            width: parent.cell
            visible: root.bluetooth !== null
            title: "Bluetooth"
            on: root.bluetooth?.enabled ?? false
            detail: root.bluetooth?.enabled ? "On" : "Off"
            onClicked: if (root.bluetooth) root.bluetooth.enabled = !root.bluetooth.enabled
        }
    }

    Section {
        title: "Theme"

        Row {
            id: themes

            width: parent.width
            spacing: 8

            Repeater {
                model: Object.keys(Theme.palettes)

                ThemeButton {
                    width: (themes.width - 2 * themes.spacing) / 3
                }
            }
        }
    }

    // Everything else: GNOME Settings, told it runs under GNOME (it refuses
    // otherwise). Its service-backed panels (Wi-Fi, Bluetooth, sound, power,
    // printers, users...) work here.
    SessionButton {
        width: parent.width
        text: "All settings"
        needsConfirm: false
        command: ["env", "XDG_CURRENT_DESKTOP=GNOME", "gnome-control-center"]
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.line
    }

    Row {
        width: parent.width
        spacing: 6

        readonly property real cell: (width - 4 * spacing) / 5

        SessionButton {
            width: parent.cell
            text: "Lock"
            needsConfirm: false
            onConfirmed: Ui.lockRequested()
        }

        // The lock screen also locks itself on logind's PrepareForSleep.
        SessionButton {
            width: parent.cell
            text: "Suspend"
            command: ["systemctl", "suspend"]
        }

        SessionButton {
            width: parent.cell
            text: "Log out"
            onConfirmed: Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit")
        }

        SessionButton {
            width: parent.cell
            text: "Restart"
            command: ["systemctl", "reboot"]
        }

        SessionButton {
            width: parent.cell
            text: "Power off"
            command: ["systemctl", "poweroff"]
        }
    }

    // Switches to one color theme; its swatch shows that theme's accent.
    component ThemeButton: MouseArea {
        id: themeButton

        required property string modelData
        readonly property bool current: Theme.name === modelData

        implicitHeight: 30
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: if (!current) Quickshell.execDetached(["facet", "theme", modelData])

        ChamferRect {
            anchors.fill: parent
            cut: 6
            fill: themeButton.current ? Theme.accentDim : (themeButton.containsMouse ? Theme.surfaceHi : "transparent")
            stroke: themeButton.current ? Theme.accent : Theme.line
        }

        Row {
            anchors.centerIn: parent
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: Theme.palettes[themeButton.modelData].accent
            }

            Label {
                caps: true
                text: themeButton.modelData
                font.pixelSize: 9
                color: themeButton.current ? Theme.text : Theme.muted
            }
        }
    }

    // Session actions (except Lock) take two clicks: the first arms the button
    // for a few seconds, the second runs it.
    component SessionButton: MouseArea {
        id: button

        property string text
        property var command: []
        property bool needsConfirm: true
        property bool armed: false
        signal confirmed

        implicitHeight: 30
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: {
            if (needsConfirm && !armed) {
                armed = true;
                disarm.restart();
                return;
            }
            armed = false;
            root.visible = false;
            if (command.length > 0) Quickshell.execDetached(command);
            confirmed();
        }

        Timer {
            id: disarm

            interval: 3000
            onTriggered: button.armed = false
        }

        ChamferRect {
            anchors.fill: parent
            cut: 6
            fill: button.armed ? Theme.alpha(Theme.alert, 0.18) : (button.containsMouse ? Theme.surfaceHi : "transparent")
            stroke: button.armed ? Theme.alert : Theme.line
        }

        Label {
            anchors.centerIn: parent
            caps: true
            text: button.armed ? "confirm" : button.text
            font.pixelSize: 9
            color: button.armed ? Theme.alert : Theme.muted
        }
    }
}
