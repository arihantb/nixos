import QtQuick
import qs.services

// Icon button (mute) + pink track with a pill knob + percentage.
// Drag, click or scroll; each step ticks.
Item {
    id: root

    property real value: 0
    property string icon: ""
    property bool muted: false
    property bool showValue: true
    signal moved(real v)
    signal iconClicked

    implicitHeight: 34

    MouseArea {
        id: iconArea

        width: 34
        height: 34
        anchors.verticalCenter: parent.verticalCenter
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: Sfx.play("hover")
        onClicked: {
            Sfx.play("click");
            root.iconClicked();
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: root.muted ? Theme.alpha(Theme.urgent, 0.18) : iconArea.containsMouse ? Theme.surface3 : Theme.surface2

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }
        }

        Glyph {
            anchors.centerIn: parent
            size: 15
            text: root.icon
            color: root.muted ? Theme.urgent : Theme.accent
        }
    }

    Item {
        id: track

        anchors.left: iconArea.right
        anchors.leftMargin: 14
        anchors.right: valueText.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: 22

        readonly property real shown: root.muted ? 0 : Math.max(0, Math.min(1, root.value))

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 8
            radius: 4
            color: Theme.surface3
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(8, parent.width * track.shown)
            height: 8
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
                enabled: !drag.pressed
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }
        }

        Rectangle {
            id: knob

            x: Math.max(0, Math.min(parent.width - width, parent.width * track.shown - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: drag.pressed || drag.containsMouse ? 8 : 5
            height: 22
            radius: 3
            color: Theme.fg

            Behavior on width {
                NumberAnimation {
                    duration: 120
                }
            }

            Behavior on x {
                enabled: !drag.pressed
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }
        }

        MouseArea {
            id: drag

            property int lastStep: -1

            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            preventStealing: true

            function setFrom(x) {
                const v = Math.max(0, Math.min(1, (x - 6) / track.width));
                const step = Math.round(v * 20);
                if (step !== lastStep) {
                    lastStep = step;
                    Sfx.play("step");
                }
                root.moved(v);
            }

            onPressed: m => setFrom(m.x)
            onPositionChanged: m => {
                if (pressed)
                    setFrom(m.x);
            }
            onWheel: w => {
                Sfx.play("step");
                root.moved(Math.max(0, Math.min(1, Math.round((root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05)) * 100) / 100)));
            }
        }
    }

    Label {
        id: valueText

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: root.showValue ? 40 : 0
        horizontalAlignment: Text.AlignRight
        size: Theme.textSmall
        color: Theme.sub
        text: root.muted ? "off" : Math.round(root.value * 100) + "%"
        visible: root.showValue
    }
}
