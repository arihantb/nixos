pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

// What happens when nobody touches the computer (Settings → Power): lock, then
// the screen goes dark, then (optionally) the laptop sleeps. Apps that inhibit
// idle (a film playing, a call) hold it off; so does Caffeine, from quick
// settings or `shellctl idle caffeine`.
Singleton {
    id: root

    // Session only: a reboot never leaves the screen on by accident.
    property bool caffeine: false

    readonly property var d: Settings.data

    function toggleCaffeine() {
        caffeine = !caffeine;
    }

    IdleMonitor {
        enabled: !root.caffeine && root.d.idleLockMinutes > 0
        timeout: root.d.idleLockMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Quickshell.execDetached(["sh", "-c", "pidof hyprlock >/dev/null || hyprlock"])
    }

    IdleMonitor {
        enabled: !root.caffeine && root.d.idleScreenMinutes > 0
        timeout: root.d.idleScreenMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: Quickshell.execDetached(["hyprctl", "dispatch", `hl.dsp.dpms({ action = "${isIdle ? "off" : "on"}" })`])
    }

    // Sleep only on battery unless asked to on the charger too.
    IdleMonitor {
        enabled: !root.caffeine && root.d.idleSuspendMinutes > 0 && (UPower.onBattery || root.d.suspendOnCharger)
        timeout: root.d.idleSuspendMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle)
            Quickshell.execDetached(["systemctl", "suspend"])
    }

    IpcHandler {
        target: "idle"

        function caffeine(): void {
            root.toggleCaffeine();
        }
    }
}
