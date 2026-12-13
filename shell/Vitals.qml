import QtQuick
import Quickshell

// Bar readouts in the spirit of GNOME's Vitals extension (memory, 1-minute load,
// download rate). Clicking opens a panel with every sensor group.
MouseArea {
    id: root

    readonly property var d: Sensors.data

    function toggle() {
        panel.toggle();
    }

    implicitWidth: readout.implicitWidth
    implicitHeight: Theme.barHeight
    cursorShape: Qt.PointingHandCursor
    onClicked: panel.toggle()

    Row {
        id: readout

        anchors.verticalCenter: parent.verticalCenter
        spacing: 14
        opacity: Sensors.ready ? 1 : 0.4

        Reading {
            tag: "mem"
            value: Math.round(Sensors.memPct * 100) + "%"
            hot: Sensors.memPct > 0.85
        }

        Reading {
            tag: "load"
            value: root.d ? root.d.load[0].toFixed(2) : "–"
        }

        Reading {
            tag: "↓"
            value: root.d ? Sensors.rate(root.d.net.rx) : "–"
        }
    }

    component Reading: Row {
        property string tag
        property string value
        property bool hot: false

        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Label {
            anchors.verticalCenter: parent.verticalCenter
            caps: true
            text: parent.tag
            font.pixelSize: 10
            color: Theme.muted
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            mono: true
            text: parent.value
            font.pixelSize: 11
            color: parent.hot ? Theme.alert : Theme.text
        }
    }

    Popout {
        id: panel

        anchorItem: root
        panelWidth: 300

        Section {
            title: "System"

            StatRow {
                label: "Processor"
                value: root.d ? root.d.cpu.toFixed(0) + "% · " + (root.d.freq / 1000).toFixed(2) + " GHz" : "–"
                fraction: root.d ? root.d.cpu / 100 : -1
            }
            StatRow { label: "Load"; value: root.d ? root.d.load.map(l => l.toFixed(2)).join("  ") : "–" }
            StatRow { label: "Processes"; value: root.d ? root.d.procs.split("/")[1] : "–" }
            StatRow { label: "Uptime"; value: root.d ? Sensors.duration(root.d.uptime) : "–" }
        }

        Section {
            title: "Memory"

            StatRow {
                label: "Used"
                value: root.d ? Sensors.bytes(root.d.mem.used) + " / " + Sensors.bytes(root.d.mem.total) : "–"
                fraction: Sensors.memPct
            }
            StatRow {
                label: "Swap"
                value: root.d ? Sensors.bytes(root.d.mem.swapUsed) + " / " + Sensors.bytes(root.d.mem.swapTotal) : "–"
                fraction: root.d && root.d.mem.swapTotal > 0 ? root.d.mem.swapUsed / root.d.mem.swapTotal : -1
            }
        }

        Section {
            title: "Temperature"

            Repeater {
                model: root.d ? Sensors.hottestPerDevice(root.d.temps) : []

                StatRow {
                    required property var modelData

                    label: Sensors.deviceName(modelData.device)
                    value: modelData.value.toFixed(0) + " °C"
                    valueColor: modelData.value >= 85 ? Theme.alert : Theme.text
                }
            }
        }

        Section {
            title: "Fans"
            visible: root.d && root.d.fans.length > 0

            Repeater {
                model: root.d ? root.d.fans : []

                StatRow {
                    required property var modelData

                    label: Sensors.deviceName(modelData.device) + (/^fan\d+$/.test(modelData.label) ? "" : " · " + modelData.label)
                    value: modelData.value.toFixed(0) + " rpm"
                }
            }
        }

        Section {
            title: "Voltage"
            visible: root.d && root.d.volts.length > 0

            Repeater {
                model: root.d ? root.d.volts : []

                StatRow {
                    required property var modelData

                    label: Sensors.deviceName(modelData.device)
                    value: modelData.value.toFixed(2) + " V"
                }
            }
        }

        Section {
            title: "Network"

            StatRow { label: "Download"; value: root.d ? Sensors.rate(root.d.net.rx) : "–" }
            StatRow { label: "Upload"; value: root.d ? Sensors.rate(root.d.net.tx) : "–" }
            StatRow {
                label: "Since boot"
                value: root.d ? "↓ " + Sensors.bytes(root.d.net.rxTotal) + "   ↑ " + Sensors.bytes(root.d.net.txTotal) : "–"
            }
        }

        Section {
            title: "Storage"
            visible: root.d && root.d.disk !== null

            StatRow {
                label: "/"
                value: root.d && root.d.disk ? Sensors.bytes(root.d.disk.used) + " / " + Sensors.bytes(root.d.disk.size) : "–"
                fraction: root.d && root.d.disk && root.d.disk.size > 0 ? root.d.disk.used / root.d.disk.size : -1
                alertAt: 0.9
            }
        }
    }
}
