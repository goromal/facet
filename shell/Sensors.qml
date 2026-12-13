pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live system readings from scripts/sensors.sh: CPU, memory, load, network,
// storage, hwmon temperatures/fans/voltages, backlight and wallpaper mtime.
Singleton {
    id: root

    property var data: null
    readonly property bool ready: data !== null

    readonly property real memPct: ready ? data.mem.used / data.mem.total : 0
    readonly property real cpuTemp: {
        if (!ready) return 0;
        const pkg = data.temps.find(t => t.device === "coretemp" && t.label.startsWith("Package"));
        return pkg ? pkg.value : Math.max(0, ...data.temps.map(t => t.value));
    }

    Process {
        id: proc

        running: true
        command: ["bash", Quickshell.shellPath("scripts/sensors.sh"), "3"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.data = JSON.parse(line);
                } catch (e) {
                    console.warn("facet sensors: bad line:", e);
                }
            }
        }
        onExited: restart.start()
    }

    // Restart the sampler if it ever dies, without spinning if it keeps failing.
    Timer {
        id: restart

        interval: 5000
        onTriggered: proc.running = true
    }

    // Readable names for hwmon drivers; anything unlisted keeps its driver name.
    function deviceName(device) {
        const names = {
            coretemp: "CPU",
            nvme: "NVMe drive",
            spd5118: "Memory",
            dell_ddv: "Chassis",
            dell_smm: "Embedded controller",
            amdgpu: "GPU",
            BAT0: "Battery 0",
            BAT1: "Battery 1",
            AC: "AC adapter"
        };
        const usbc = device.match(/^ucsi_source_psy_USBC\d+:0*(\d+)$/);
        if (usbc) return "USB-C " + usbc[1];
        return names[device] ?? device;
    }

    // One reading per device, the hottest one (or coretemp's package sensor).
    function hottestPerDevice(readings) {
        const best = {};
        for (const r of readings) {
            const current = best[r.device];
            if (r.device === "coretemp" && r.label.startsWith("Package"))
                best[r.device] = { device: r.device, value: r.value, pinned: true };
            else if (!current)
                best[r.device] = { device: r.device, value: r.value, pinned: false };
            else if (!current.pinned && r.value > current.value)
                current.value = r.value;
        }
        return Object.values(best).sort((a, b) => b.value - a.value);
    }

    function bytes(n) {
        const units = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (n >= 1024 && i < units.length - 1) {
            n /= 1024;
            i++;
        }
        return (i === 0 ? n.toFixed(0) : n.toFixed(n < 10 ? 1 : 0)) + " " + units[i];
    }

    function rate(n) {
        return bytes(n) + "/s";
    }

    function duration(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return (d ? d + "d " : "") + (d || h ? h + "h " : "") + m + "m";
    }
}
