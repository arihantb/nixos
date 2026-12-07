import QtQuick
import Quickshell.Services.UPower
import qs.components
import qs.services

// Battery page of the bar's drop-down: the charge, then the screen and power
// settings: brightness, power mode and night light.
Item {
    id: root

    property bool here: false

    readonly property var dev: UPower.displayDevice
    readonly property real frac: dev?.percentage ?? 0
    readonly property bool hasBattery: dev?.isLaptopBattery ?? false
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging
    readonly property bool full: dev?.state === UPowerDeviceState.FullyCharged || (!UPower.onBattery && frac >= 0.99)
    readonly property bool low: hasBattery && !charging && frac <= 0.15

    function duration(s) {
        const h = Math.floor(s / 3600), m = Math.round(s % 3600 / 60);
        return h ? h + " h " + m + " min" : m + " min";
    }

    readonly property string status: full ? "Fully charged" : charging ? (dev.timeToFull > 0 ? "Full in " + duration(dev.timeToFull) : "Charging") : !UPower.onBattery ? "Plugged in, not charging" : dev?.timeToEmpty > 0 ? duration(dev.timeToEmpty) + " left" : "On battery"

    readonly property var modes: [
        {
            value: "power-saver",
            icon: "energy_savings_leaf",
            label: "Eco"
        },
        {
            value: "balanced",
            icon: "balance",
            label: "Balanced"
        },
        {
            value: "performance",
            icon: "speed",
            label: "Boost"
        }
    ]

    implicitWidth: 340
    implicitHeight: content.implicitHeight + 14 + 18

    Column {
        id: content

        x: 18
        y: 14
        width: parent.width - 36
        spacing: 16

        // Charge
        Item {
            visible: root.hasBattery
            width: parent.width
            height: 40

            Label {
                id: pct

                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.frac * 100) + "%"
                size: Theme.textDisplay
                font.weight: Font.Bold
                color: root.low ? Theme.urgent : Theme.fg
            }

            Column {
                anchors.left: pct.right
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Label {
                    text: root.status
                    size: Theme.textBody
                }

                Label {
                    visible: text !== ""
                    text: Math.abs(root.dev?.changeRate ?? 0) > 0.1 ? Math.abs(root.dev.changeRate).toFixed(1) + " W" : ""
                    size: Theme.textSmall
                    color: Theme.sub
                }
            }
        }

        // Level, with a glint running along it while charging
        Rectangle {
            visible: root.hasBattery
            width: parent.width
            height: 10
            radius: 5
            color: Theme.surface3
            clip: true

            Rectangle {
                id: level

                width: Math.max(parent.height, parent.width * root.frac)
                height: parent.height
                radius: parent.radius
                color: root.low ? Theme.urgent : root.charging ? Theme.mint : Theme.accent
                clip: true

                Rectangle {
                    id: glint

                    visible: root.charging && root.here
                    width: 40
                    height: parent.height
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal

                        GradientStop {
                            position: 0
                            color: "transparent"
                        }
                        GradientStop {
                            position: 0.5
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }
                        GradientStop {
                            position: 1
                            color: "transparent"
                        }
                    }

                    NumberAnimation on x {
                        running: glint.visible
                        loops: Animation.Infinite
                        from: -glint.width
                        to: level.width
                        duration: 1600
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }

        Meter {
            visible: Brightness.available
            icon: "brightness_6"
            title: "Brightness"
            value: Brightness.value
            iconEnabled: false
            onMoved: v => Brightness.set(Math.max(0.02, v))
        }

        // Power mode
        Column {
            visible: System.hasPowerProfiles
            width: parent.width
            spacing: 10

            Label {
                text: "Power mode"
                size: Theme.textBody
            }

            Row {
                id: modeRow

                width: parent.width
                spacing: 6

                Repeater {
                    model: root.modes

                    Rectangle {
                        id: mode

                        required property var modelData
                        readonly property bool on: System.powerProfile === modelData.value

                        width: (modeRow.width - 12) / 3
                        height: 54
                        radius: 14
                        color: on ? Theme.alpha(Theme.accent, 0.18) : modeArea.containsMouse ? Theme.surface2 : Theme.barPill
                        border.width: on ? 1 : 0
                        border.color: Theme.alpha(Theme.accent, 0.5)

                        Behavior on color {
                            ColorAnimation {
                                duration: 200
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                size: 20
                                fill: mode.on ? 1 : 0
                                text: mode.modelData.icon
                                color: mode.on ? Theme.accent : Theme.sub
                            }

                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: mode.modelData.label
                                size: Theme.textSmall
                                bold: mode.on
                                color: mode.on ? Theme.fg : Theme.sub
                            }
                        }

                        MouseArea {
                            id: modeArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: Sfx.play("hover")
                            onClicked: {
                                Sfx.play("select");
                                System.setProfile(mode.modelData.value);
                            }
                        }
                    }
                }
            }
        }

        // Night light: the icon switches it, the track sets how warm.
        Meter {
            icon: "nightlight"
            title: "Night light"
            off: !Settings.data.nightLight
            value: (6500 - Settings.data.nightTemperature) / 4000
            valueText: Settings.data.nightLight ? Settings.data.nightTemperature + " K" : "Off"
            onMoved: v => {
                Settings.data.nightTemperature = Math.round((6500 - v * 4000) / 100) * 100;
                Settings.data.nightLight = true;
            }
            onIconClicked: Settings.data.nightLight = !Settings.data.nightLight
        }
    }
}
