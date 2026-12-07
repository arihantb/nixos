pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Things the shell keeps an eye on by itself:
//   - the battery: a warning when it drops under the level set in Settings →
//     Power, an urgent one at 5 %; both reset once it charges;
//   - the screen recorder (`record`, wf-recorder): the bar shows a red pill
//     with the time while it runs, and quick settings can stop it.
Singleton {
    id: root

    readonly property bool ready: true

    // ---- Battery ----

    readonly property var dev: UPower.displayDevice
    readonly property int percent: Math.round((dev?.percentage ?? 1) * 100)
    readonly property bool discharging: (dev?.isLaptopBattery ?? false) && UPower.onBattery
    property int warned: 101

    onPercentChanged: check()
    onDischargingChanged: {
        if (!discharging)
            warned = 101;
        check();
    }

    function check() {
        if (!discharging)
            return;
        if (percent <= 5 && warned > 5) {
            warned = 5;
            notify("critical", "Battery almost empty", percent + "% left. Plug in now or the laptop will turn off.");
        } else if (percent <= Settings.data.batteryWarn && warned > Settings.data.batteryWarn) {
            warned = Settings.data.batteryWarn;
            notify("normal", "Battery low", percent + "% left" + (dev.timeToEmpty > 0 ? ", about " + Math.round(dev.timeToEmpty / 60) + " min" : "") + ".");
        }
    }

    function notify(urgency, title, body) {
        Quickshell.execDetached(["notify-send", "-u", urgency, "-a", "Battery", "-i", "battery-caution", title, body]);
    }

    // ---- Screen recording ----

    property bool recording: false
    property real recordingSince: 0

    function stopRecording() {
        Quickshell.execDetached(["record", "stop"]);
        poll.running = true;
    }

    Process {
        id: poll

        command: ["pgrep", "-x", "wf-recorder"]
        onExited: code => {
            const now = code === 0;
            if (now && !root.recording)
                root.recordingSince = Date.now();
            root.recording = now;
        }
    }

    Timer {
        running: true
        interval: 1500
        repeat: true
        triggeredOnStart: true
        onTriggered: poll.running = true
    }
}
