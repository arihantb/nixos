import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

// Settings → Input: keyboard repeat, pointer and touchpad, cursor size.
// Applied live through Hyprland (services/Hypr.qml).
ColumnLayout {
    spacing: 10

    readonly property var d: Settings.data

    SectionTitle {
        title: "Keyboard"
        note: "How a held key repeats."
    }

    SettingRow {
        title: "Repeat rate"
        note: d.repeatRate + " per second"

        Chips {
            options: [25, 35, 50, 70].map(v => ({ value: v, label: String(v) }))
            value: d.repeatRate
            onPicked: v => d.repeatRate = v
        }
    }

    SettingRow {
        title: "Repeat delay"
        note: "Before repeating starts"

        Chips {
            options: [200, 300, 400, 600].map(v => ({ value: v, label: v + " ms" }))
            value: d.repeatDelay
            onPicked: v => d.repeatDelay = v
        }
    }

    SectionTitle {
        Layout.topMargin: 10
        title: "Mouse and touchpad"
    }

    SettingRow {
        title: "Pointer speed"

        Chips {
            options: [
                { value: -0.5, label: "Slow" },
                { value: -0.25, label: "Calm" },
                { value: 0, label: "Default" },
                { value: 0.25, label: "Brisk" },
                { value: 0.5, label: "Fast" }
            ]
            value: d.pointerSpeed
            onPicked: v => d.pointerSpeed = v
        }
    }

    SettingRow {
        title: "Natural scrolling"
        note: "Content follows your fingers on the touchpad"

        Switch {
            checked: d.naturalScroll
            onToggled: on => d.naturalScroll = on
        }
    }

    SettingRow {
        title: "Tap to click"

        Switch {
            checked: d.tapToClick
            onToggled: on => d.tapToClick = on
        }
    }

    SettingRow {
        title: "Ignore the touchpad while typing"

        Switch {
            checked: d.disableWhileTyping
            onToggled: on => d.disableWhileTyping = on
        }
    }

    SectionTitle {
        Layout.topMargin: 10
        title: "Cursor"
        note: "A dark plum dot with a light rim, so it shows on the pink buttons and on dark panels alike."
    }

    SettingRow {
        title: "Cursor size"

        Chips {
            options: [24, 32, 48, 64].map(v => ({ value: v, label: String(v) }))
            value: d.cursorSize
            onPicked: v => d.cursorSize = v
        }
    }
}
