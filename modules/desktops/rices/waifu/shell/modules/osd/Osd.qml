import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.services

// On-screen display for volume, mic, brightness, Caps Lock, night light and
// Do Not Disturb. It keeps quiet while an open panel already shows the level.
PanelWindow {
    id: win

    property string kind: ""
    property string icon: ""
    property string text: ""
    property real value: -1
    property bool muted: false
    property bool shown: false
    property real t: shown ? 1 : 0
    property bool ready: false

    Behavior on t {
        NumberAnimation {
            duration: win.shown ? 320 : 240
            easing.type: win.shown ? Easing.OutBack : Easing.InCubic
        }
    }

    screen: Panels.screen
    visible: t > 0.001
    color: "transparent"
    anchors.bottom: true
    margins.bottom: 70
    implicitWidth: 360
    implicitHeight: 90
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "waifu-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    // Panels that already show a level make its OSD redundant.
    readonly property bool levelsShown: Panels.open === "quicksettings"

    function show(kind, icon, value, text, muted) {
        if (!ready)
            return;
        if ((kind === "volume" || kind === "mic" || kind === "brightness") && levelsShown)
            return;
        const fresh = !shown || win.kind !== kind;
        win.kind = kind;
        win.icon = icon;
        win.value = value;
        win.text = text ?? "";
        win.muted = muted ?? false;
        shown = true;
        hideTimer.restart();
        if (value < 0)
            Sfx.play(muted ? "osdOff" : "osdOn");
        else if (!fresh || kind !== "brightness")
            Sfx.play("osd");
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: win.ready = true
    }

    Timer {
        id: hideTimer

        interval: 1600
        onTriggered: win.shown = false
    }

    Connections {
        target: Audio

        function onVolumeChanged() {
            win.show("volume", Audio.volumeIcon(Audio.volume, Audio.muted), Audio.volume, "", Audio.muted);
        }

        function onMutedChanged() {
            win.show("volume", Audio.volumeIcon(Audio.volume, Audio.muted), Audio.volume, "", Audio.muted);
        }

        function onMicVolumeChanged() {
            if (!Audio.hasMic)
                return;
            win.show("mic", Audio.micMuted ? Theme.icon.micOff : Theme.icon.mic, Audio.micVolume, "", Audio.micMuted);
        }

        function onMicMutedChanged() {
            if (!Audio.hasMic)
                return;
            win.show("mic", Audio.micMuted ? Theme.icon.micOff : Theme.icon.mic, Audio.micMuted ? -1 : Audio.micVolume, Audio.micMuted ? "Microphone off" : "Microphone on", Audio.micMuted);
        }
    }

    Connections {
        target: Brightness

        function onChanged() {
            win.show("brightness", Theme.icon.sun, Brightness.value);
        }
    }

    Connections {
        target: Settings.data

        function onNightLightChanged() {
            win.show("night", Theme.icon.moon, -1, Settings.data.nightLight ? "Night light on" : "Night light off", !Settings.data.nightLight);
        }

        function onDndChanged() {
            win.show("dnd", Settings.data.dnd ? Theme.icon.bellOff : Theme.icon.bell, -1, Settings.data.dnd ? "Do not disturb" : "Notifications on", !Settings.data.dnd);
        }
    }


    // Caps Lock: Hyprland sends no event, so the keybind asks over IPC and the
    // state is read back from the main keyboard.
    Process {
        id: capsProc

        command: ["hyprctl", "devices", "-j"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards;
                    const kb = kbs.find(k => k.main) ?? kbs[0];
                    win.show("caps", Theme.icon.capsOn, -1, kb.capsLock ? "Caps Lock on" : "Caps Lock off", !kb.capsLock);
                } catch (e) {}
            }
        }
    }

    Timer {
        id: capsDelay

        interval: 90
        onTriggered: capsProc.running = true
    }

    IpcHandler {
        target: "osd"

        function caps(): void {
            capsDelay.restart();
        }
    }

    Rectangle {
        id: pill

        anchors.horizontalCenter: parent.horizontalCenter
        y: 14 + (1 - win.t) * 30
        width: win.value >= 0 ? 320 : Math.max(200, label.implicitWidth + 96)
        height: 58
        radius: 29
        color: Theme.panel
        border.width: 1
        border.color: Theme.alpha(Theme.line, 0.9)
        opacity: Math.min(1, win.t)
        scale: 0.9 + 0.1 * Math.min(1, win.t)

        Behavior on width {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            id: bubble

            x: 9
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: 20
            color: win.muted ? Theme.alpha(Theme.urgent, 0.16) : Theme.alpha(Theme.accent, 0.16)

            Glyph {
                anchors.centerIn: parent
                size: 17
                text: win.icon
                color: win.muted ? Theme.urgent : Theme.accent
            }
        }

        // Level bar
        Item {
            visible: win.value >= 0
            anchors.left: bubble.right
            anchors.leftMargin: 14
            anchors.right: percent.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            height: 8

            Rectangle {
                anchors.fill: parent
                radius: 4
                color: Theme.surface3
            }

            Rectangle {
                width: Math.max(8, parent.width * (win.muted ? 0 : Math.min(1, win.value)))
                height: parent.height
                radius: 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: Theme.accentDeep
                    }
                    GradientStop {
                        position: 1
                        color: Theme.accent
                    }
                }

                Behavior on width {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        Label {
            id: percent

            visible: win.value >= 0
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            horizontalAlignment: Text.AlignRight
            text: win.muted ? "off" : Math.round(win.value * 100) + "%"
            size: Theme.textBody
            bold: true
            color: Theme.fg
        }

        Label {
            id: label

            visible: win.value < 0
            anchors.left: bubble.right
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: win.text
            size: Theme.textBody
            bold: true
        }
    }
}
