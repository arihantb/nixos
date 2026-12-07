import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.components
import qs.services

// Quick settings page of the bar's drop-down (the ⋮ button, Super+I): a
// greeting with shortcuts, the toggles no other drop-down has, and the player.
// Levels live in their own drop-downs (sound under the speaker; brightness,
// power mode and night light under the battery; Wi-Fi and Bluetooth under
// theirs), so nothing here repeats them.
Item {
    id: root

    property bool here: false

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var btConnected: adapter ? adapter.devices.values.filter(d => d.connected) : []
    readonly property bool airplane: !Net.wifiEnabled && !(adapter?.enabled ?? false)

    implicitWidth: 420
    implicitHeight: content.implicitHeight + 14 + 18

    ColumnLayout {
        id: content

        x: 18
        y: 14
        width: parent.width - 36
        spacing: 14

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    Layout.fillWidth: true
                    text: System.greeting + ", " + System.user
                    size: Theme.textTitle
                    bold: true
                }

                Label {
                    text: System.uptime
                    size: Theme.textSmall
                    color: Theme.sub
                }
            }

            IconButton {
                icon: Theme.icon.images
                onClicked: Panels.show("picker")
            }

            IconButton {
                icon: Theme.icon.gear
                onClicked: Panels.show("settings")
            }

            IconButton {
                icon: Theme.icon.lock
                onClicked: {
                    Panels.close();
                    System.run("hyprlock");
                }
            }

            IconButton {
                icon: Theme.icon.power
                onClicked: Panels.show("power")
            }
        }

        // Toggles
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "\uf072"
                title: "Airplane mode"
                subtitle: root.airplane ? "Radios off" : "Off"
                active: root.airplane
                onToggled: {
                    const on = !root.airplane;
                    Net.setWifi(!on);
                    if (root.adapter)
                        root.adapter.enabled = !on;
                }
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Settings.data.dnd ? Theme.icon.bellOff : Theme.icon.bell
                title: "Do not disturb"
                subtitle: Settings.data.dnd ? "Silenced" : "Off"
                active: Settings.data.dnd
                onToggled: Settings.data.dnd = !Settings.data.dnd
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "\uf0f4"
                title: "Caffeine"
                subtitle: Idle.caffeine ? "Staying awake" : "Off"
                active: Idle.caffeine
                chevron: true
                onToggled: Idle.toggleCaffeine()
                onExpand: {
                    SettingsState.section = "power";
                    Panels.show("settings");
                }
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.gamepad
                title: "Game mode"
                subtitle: Hypr.gameMode ? "No effects, no gaps" : Hypr.saving ? "Battery saver on" : "Off"
                active: Hypr.gameMode
                onToggled: Hypr.gameMode = !Hypr.gameMode
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.film
                title: "Screen record"
                subtitle: Alerts.recording ? "Recording · click to stop" : "Whole screen"
                active: Alerts.recording
                onToggled: {
                    if (Alerts.recording) {
                        Alerts.stopRecording();
                    } else {
                        Panels.close();
                        System.run("record screen");
                    }
                }
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "\uf030"
                title: "Screenshot"
                subtitle: "Area, to clipboard"
                onToggled: {
                    Panels.close();
                    System.run("sleep 0.35; screenshot --copy");
                }
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: "\uf1fb"
                title: "Colour picker"
                subtitle: "Copies the hex"
                onToggled: {
                    Panels.close();
                    System.run("sleep 0.35; hyprpicker -a -n");
                }
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.clipboard
                title: "Clipboard"
                subtitle: "History · Super+V"
                onToggled: Panels.show("clipboard")
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.chart
                title: "Visualizer"
                subtitle: Settings.data.desktopVisualizer ? Settings.data.visualizerStyle.charAt(0).toUpperCase() + Settings.data.visualizerStyle.slice(1) : "Off"
                active: Settings.data.desktopVisualizer
                chevron: true
                onToggled: Settings.data.desktopVisualizer = !Settings.data.desktopVisualizer
                onExpand: {
                    SettingsState.section = "music";
                    Panels.show("settings");
                }
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.lyrics
                title: "Lyrics"
                subtitle: !Settings.data.lyrics ? "Off" : !Players.active ? "Waiting for music" : Lyrics.status === "ok" ? "Synced" : Lyrics.status === "loading" ? "Searching…" : "None found"
                active: Settings.data.lyrics
                onToggled: Settings.data.lyrics = !Settings.data.lyrics
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.sparkle
                title: "Wallpaper FX"
                subtitle: Settings.data.beatWallpaper ? "On the beat" : "Off"
                active: Settings.data.beatWallpaper
                onToggled: Settings.data.beatWallpaper = !Settings.data.beatWallpaper
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                icon: Theme.icon.image
                title: "Wallpaper"
                subtitle: Wall.name
                chevron: true
                onToggled: Panels.show("picker")
                onExpand: {
                    SettingsState.section = "wallpaper";
                    Panels.show("settings");
                }
            }
        }

        MediaCard {
            Layout.fillWidth: true
            visible: Players.active !== null
        }
    }
}
