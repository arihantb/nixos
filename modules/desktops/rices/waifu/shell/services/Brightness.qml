pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen backlight. The level is read from sysfs a few times a second (sysfs
// sends no change events), so the OSD shows changes made by any means: the
// brightness keys, brightnessctl, this shell's slider.
Singleton {
    id: root

    property string device: ""
    property real max: 1
    property real value: 0
    readonly property bool available: device !== ""
    // Raised when the level changes from outside the quick-settings slider.
    signal changed
    property real lastSet: 0

    function set(v) {
        v = Math.max(0.01, Math.min(1, v));
        value = v;
        lastSet = Date.now();
        setProc.command = ["brightnessctl", "-q", "set", Math.round(v * 100) + "%"];
        setProc.running = true;
    }

    Process {
        command: ["brightnessctl", "-m"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                // intel_backlight,backlight,24000,20%,120000
                const f = text.trim().split("\n")[0]?.split(",") ?? [];
                if (f.length >= 5 && f[1] === "backlight") {
                    root.max = Number(f[4]);
                    root.value = Number(f[2]) / root.max;
                    root.device = f[0];
                }
            }
        }
    }

    FileView {
        id: level

        path: root.device ? "/sys/class/backlight/" + root.device + "/brightness" : ""
        onLoaded: {
            const v = Number(text()) / root.max;
            if (Math.abs(v - root.value) > 0.004) {
                root.value = v;
                if (Date.now() - root.lastSet > 600)
                    root.changed();
            }
        }
    }

    Timer {
        running: root.available
        interval: 220
        repeat: true
        onTriggered: level.reload()
    }

    Process {
        id: setProc
    }

    IpcHandler {
        target: "brightness"

        function up(): void {
            Quickshell.execDetached(["brightnessctl", "-q", "set", "5%+"]);
        }

        function down(): void {
            Quickshell.execDetached(["brightnessctl", "-q", "set", "5%-"]);
        }
    }
}
