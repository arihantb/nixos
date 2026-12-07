import QtQuick
import QtQuick.Effects
import Quickshell
import qs.components
import qs.services

// Power menu: the screen dims and five round buttons rise up. Arrow keys or
// the mouse choose, Enter or a click runs; the uptime sits underneath.
ShellPanel {
    id: win

    name: "power"
    modal: true
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    openDuration: 420

    property int current: 1
    readonly property var actions: [
        { label: "Lock", icon: Theme.icon.lock, cmd: "hyprlock" },
        { label: "Suspend", icon: Theme.icon.moon, cmd: "systemctl suspend" },
        { label: "Log out", icon: Theme.icon.logout, cmd: "hyprctl dispatch 'hl.dsp.exit()'" },
        { label: "Reboot", icon: Theme.icon.reboot, cmd: "systemctl reboot" },
        { label: "Shut down", icon: Theme.icon.power, cmd: "systemctl poweroff" }
    ]

    onShownChanged: if (shown)
        current = 1

    function run(i) {
        Sfx.play("select");
        Panels.close();
        // Lock right away; the others after the menu has faded out.
        runTimer.cmd = actions[i].cmd;
        runTimer.interval = i === 0 ? 10 : 260;
        runTimer.restart();
    }

    function move(d) {
        current = (current + d + actions.length) % actions.length;
        Sfx.play("step");
    }

    Timer {
        id: runTimer

        property string cmd: ""

        onTriggered: System.run(cmd)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.78 * win.t)

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }
    }

    FocusScope {
        anchors.fill: parent
        focus: win.shown
        Keys.onEscapePressed: Panels.close()
        Keys.onLeftPressed: win.move(-1)
        Keys.onRightPressed: win.move(1)
        Keys.onTabPressed: win.move(1)
        Keys.onBacktabPressed: win.move(-1)
        Keys.onReturnPressed: win.run(win.current)
        Keys.onSpacePressed: win.run(win.current)
        Keys.onPressed: e => {
            const k = {
                [Qt.Key_L]: 0,
                [Qt.Key_S]: 1,
                [Qt.Key_E]: 2,
                [Qt.Key_R]: 3,
                [Qt.Key_P]: 4
            }[e.key];
            if (k !== undefined)
                win.run(k);
        }

        Row {
            anchors.centerIn: parent
            spacing: 44

            Repeater {
                model: win.actions

                Item {
                    id: slot

                    required property var modelData
                    required property int index
                    readonly property bool on: win.current === index

                    width: 140
                    height: 200
                    opacity: win.t
                    // Each button rises a moment after the one before it.
                    transform: Translate {
                        y: Math.max(0, 1 - win.t * 1.4 + slot.index * 0.08) * 60
                    }

                    Rectangle {
                        id: ring

                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 10
                        width: 140
                        height: 140
                        radius: 70
                        color: slot.on ? Theme.mix(Theme.surface, Theme.accent, 0.16) : Theme.surface
                        border.width: slot.on ? 2 : 0
                        border.color: Theme.accent
                        scale: slot.on ? 1.06 : 1
                        layer.enabled: slot.on
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: Theme.accent
                            shadowBlur: 1
                            shadowOpacity: 0.6
                            blurMax: 40
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutBack
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 200
                            }
                        }

                        Glyph {
                            anchors.centerIn: parent
                            size: 44
                            text: slot.modelData.icon
                            color: slot.on ? Theme.accent : Theme.fg

                            Behavior on color {
                                ColorAnimation {
                                    duration: 200
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: if (win.current !== slot.index) {
                                win.current = slot.index;
                                Sfx.play("step");
                            }
                            onClicked: win.run(slot.index)
                        }
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: ring.bottom
                        anchors.topMargin: 22
                        text: slot.modelData.label
                        size: Theme.textTitle
                        bold: slot.on
                        color: slot.on ? Theme.fg : Theme.sub
                    }
                }
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 56
            opacity: win.t
            text: System.uptime
            size: Theme.textBody
            color: Theme.sub
        }
    }
}
