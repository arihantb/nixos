import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

// Settings → Appearance: how windows look and move. Applied live through
// Hyprland (services/Hypr.qml); "Reset" goes back to the Nix config's values.
ColumnLayout {
    spacing: 10

    readonly property var d: Settings.data

    SectionTitle {
        title: "Windows"
        note: "Gaps, borders and corners of tiled windows."
    }

    SettingRow {
        title: "Gaps between windows"

        Chips {
            options: [0, 3, 5, 8, 12].map(v => ({ value: v, label: v + " px" }))
            value: d.gapsIn
            onPicked: v => d.gapsIn = v
        }
    }

    SettingRow {
        title: "Gaps around the screen"

        Chips {
            options: [0, 6, 10, 14, 20, 30].map(v => ({ value: v, label: String(v) }))
            value: d.gapsOut
            onPicked: v => d.gapsOut = v
        }
    }

    SettingRow {
        title: "Border"

        Chips {
            options: [0, 1, 2, 3, 4].map(v => ({ value: v, label: v ? v + " px" : "None" }))
            value: d.borderSize
            onPicked: v => d.borderSize = v
        }
    }

    SettingRow {
        title: "Rounded corners"

        Chips {
            options: [0, 6, 12, 18, 24].map(v => ({ value: v, label: v ? String(v) : "Square" }))
            value: d.rounding
            onPicked: v => d.rounding = v
        }
    }

    SettingRow {
        title: "Unfocused windows"
        note: "How see-through windows without focus are"

        Chips {
            options: [1, 0.95, 0.9, 0.85, 0.8].map(v => ({ value: v, label: Math.round(v * 100) + "%" }))
            value: d.inactiveOpacity
            onPicked: v => d.inactiveOpacity = v
        }
    }

    SettingRow {
        title: "Blur"
        note: "Frosted glass behind see-through windows and panels"

        Switch {
            checked: d.blur
            onToggled: on => d.blur = on
        }
    }

    SettingRow {
        title: "Shadows"

        Switch {
            checked: d.shadows
            onToggled: on => d.shadows = on
        }
    }

    SectionTitle {
        Layout.topMargin: 10
        title: "Animations"
        note: Hypr.lean ? "Off for now: " + (Hypr.gameMode ? "game mode is on." : "battery saver is on while unplugged.") : "Window and workspace motion."
    }

    SettingRow {
        title: "Animations"

        Switch {
            checked: d.animations
            onToggled: on => d.animations = on
        }
    }

    SettingRow {
        title: "Speed"

        Chips {
            options: [
                { value: 0.6, label: "Relaxed" },
                { value: 1, label: "Normal" },
                { value: 1.5, label: "Quick" },
                { value: 2.5, label: "Snappy" }
            ]
            value: d.animSpeed
            onPicked: v => d.animSpeed = v
        }
    }

    SettingRow {
        title: "Windows open"

        Chips {
            options: [
                { value: "popin 87%", label: "Pop in" },
                { value: "popin 40%", label: "Zoom" },
                { value: "slide", label: "Slide" },
                { value: "gnomed", label: "Unfold" }
            ]
            value: d.windowAnim
            onPicked: v => d.windowAnim = v
        }
    }

    SettingRow {
        title: "Workspaces switch"

        Chips {
            options: [
                { value: "slidefade 15%", label: "Slide + fade" },
                { value: "slide", label: "Slide" },
                { value: "slidevert", label: "Vertical" },
                { value: "fade", label: "Fade" }
            ]
            value: d.workspaceAnim
            onPicked: v => d.workspaceAnim = v
        }
    }

    RowLayout {
        Layout.topMargin: 10
        spacing: 10

        PillButton {
            icon: Theme.icon.rotate
            text: "Reset to defaults"
            onClicked: {
                d.gapsIn = 5;
                d.gapsOut = 14;
                d.borderSize = 2;
                d.rounding = 12;
                d.inactiveOpacity = 0.95;
                d.blur = true;
                d.shadows = true;
                d.animations = true;
                d.animSpeed = 1;
                d.windowAnim = "popin 87%";
                d.workspaceAnim = "slidefade 15%";
            }
        }
    }
}
