pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Small facts for headers: who, how long up, a greeting, the power profile, night light.
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER")
    property string uptime: ""
    property string powerProfile: "balanced"
    readonly property bool hasPowerProfiles: profileGet.found

    readonly property string greeting: {
        const h = clock.date.getHours();
        return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : h < 22 ? "Good evening" : "Good night";
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
        onDateChanged: uptimeFile.reload()
    }

    FileView {
        id: uptimeFile

        path: "/proc/uptime"
        onLoaded: {
            const s = Math.floor(Number(text().split(" ")[0]));
            const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
            root.uptime = "up " + (d ? d + "d " : "") + (h ? h + "h " : "") + m + "m";
        }
    }

    // power-profiles-daemon
    readonly property var profiles: ["power-saver", "balanced", "performance"]
    readonly property var profileNames: ({
            "power-saver": "Power saver",
            "balanced": "Balanced",
            "performance": "Performance"
        })

    function cycleProfile() {
        setProfile(profiles[(profiles.indexOf(powerProfile) + 1) % profiles.length]);
    }

    function setProfile(p) {
        powerProfile = p;
        profileSet.command = ["powerprofilesctl", "set", p];
        profileSet.running = true;
    }

    Process {
        id: profileGet

        property bool found: true

        command: ["powerprofilesctl", "get"]
        running: true
        onExited: code => found = code === 0

        stdout: StdioCollector {
            onStreamFinished: if (text.trim())
                root.powerProfile = text.trim()
        }
    }

    Process {
        id: profileSet
    }

    // Night light: hyprsunset runs while it is on, restarted (a moment after the
    // slider settles) when the temperature changes.
    Process {
        id: sunset

        running: Settings.data.nightLight
        command: ["hyprsunset", "-t", String(Settings.data.nightTemperature)]
    }

    Connections {
        target: Settings.data

        function onNightTemperatureChanged() {
            if (Settings.data.nightLight)
                sunsetRestart.restart();
        }
    }

    Timer {
        id: sunsetRestart

        interval: 250
        onTriggered: {
            sunset.running = false;
            Qt.callLater(() => sunset.running = Settings.data.nightLight);
        }
    }

    // `waifu-shell ipc call toggle night`, for keybinds.
    IpcHandler {
        target: "toggle"

        function night(): void {
            Settings.data.nightLight = !Settings.data.nightLight;
        }

        function dnd(): void {
            Settings.data.dnd = !Settings.data.dnd;
        }

        function sounds(): void {
            Settings.data.sfx = !Settings.data.sfx;
        }

        function visualizer(): void {
            Settings.data.desktopVisualizer = !Settings.data.desktopVisualizer;
        }

        function lyrics(): void {
            Settings.data.lyrics = !Settings.data.lyrics;
        }

        function beat(): void {
            Settings.data.beatWallpaper = !Settings.data.beatWallpaper;
        }
    }

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }
}
