import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

// Settings → Power: what idling does (services/Idle.qml) and the battery.
ColumnLayout {
    spacing: 10

    readonly property var d: Settings.data

    SectionTitle {
        title: "When idle"
        note: "Videos, calls and Caffeine (quick settings) hold all of this off." + (Idle.caffeine ? " Caffeine is on right now." : "")
    }

    SettingRow {
        title: "Lock after"

        Chips {
            options: [0, 5, 10, 15, 30].map(v => ({ value: v, label: v ? v + " min" : "Never" }))
            value: d.idleLockMinutes
            onPicked: v => d.idleLockMinutes = v
        }
    }

    SettingRow {
        title: "Screen off after"

        Chips {
            options: [0, 5, 10, 20, 30].map(v => ({ value: v, label: v ? v + " min" : "Never" }))
            value: d.idleScreenMinutes
            onPicked: v => d.idleScreenMinutes = v
        }
    }

    SettingRow {
        title: "Sleep after"
        note: d.suspendOnCharger ? "On battery and on the charger" : "Only on battery"

        Chips {
            options: [0, 15, 30, 60].map(v => ({ value: v, label: v ? v + " min" : "Never" }))
            value: d.idleSuspendMinutes
            onPicked: v => d.idleSuspendMinutes = v
        }
    }

    SettingRow {
        title: "Sleep on the charger too"

        Switch {
            checked: d.suspendOnCharger
            onToggled: on => d.suspendOnCharger = on
        }
    }

    SectionTitle {
        Layout.topMargin: 10
        title: "Battery"
    }

    SettingRow {
        title: "Battery saver"
        note: "Blur, shadows and animations off while unplugged" + (Hypr.saving ? " · on now" : "")

        Switch {
            checked: d.batterySaver
            onToggled: on => d.batterySaver = on
        }
    }

    SettingRow {
        title: "Warn at"
        note: "A notification when the battery drops this low, and again at 5%"

        Chips {
            options: [10, 15, 20, 25].map(v => ({ value: v, label: v + "%" }))
            value: d.batteryWarn
            onPicked: v => d.batteryWarn = v
        }
    }
}
