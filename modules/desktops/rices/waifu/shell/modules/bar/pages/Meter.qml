import QtQuick
import qs.components
import qs.services

// One level in a drop-down, after quickshell-dots: a round icon button (mute or
// toggle), the name and value, and a slim track to drag, click or scroll.
Column {
    id: root

    property string icon
    property string title
    property real value: 0
    property string valueText: Math.round(value * 100) + "%"
    // Dimmed and drawn empty (muted, switched off).
    property bool off: false
    property bool iconEnabled: true
    readonly property bool pressed: drag.pressed

    signal moved(real v)
    signal iconClicked

    width: parent.width
    spacing: 10

    Item {
        width: parent.width
        height: 30

        Rectangle {
            id: btn

            width: 30
            height: 30
            radius: 15
            color: root.off ? Theme.barPill : Theme.alpha(Theme.accent, btnArea.containsMouse ? 0.24 : 0.15)

            Behavior on color {
                ColorAnimation {
                    duration: 200
                }
            }

            Icon {
                anchors.centerIn: parent
                size: 18
                fill: root.off ? 0 : 1
                text: root.icon
                color: root.off ? Theme.sub : Theme.accent
            }

            MouseArea {
                id: btnArea

                anchors.fill: parent
                enabled: root.iconEnabled
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: Sfx.play("hover")
                onClicked: {
                    Sfx.play("click");
                    root.iconClicked();
                }
            }
        }

        Label {
            anchors.left: btn.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            size: Theme.textBody
        }

        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.valueText
            size: Theme.textBody
            color: Theme.sub
        }
    }

    Item {
        id: track

        readonly property real shown: root.off ? 0 : Math.max(0, Math.min(1, root.value))

        width: parent.width
        height: 16

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 6
            radius: 3
            color: Theme.surface3
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(6, parent.width * track.shown)
            height: 6
            radius: 3
            color: root.off ? Theme.dim : Theme.accent

            Behavior on width {
                enabled: !drag.pressed
                NumberAnimation {
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }
        }

        // Knob
        Rectangle {
            x: Math.max(0, Math.min(parent.width - width, parent.width * track.shown - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            radius: 8
            color: Theme.fg
            scale: drag.pressed ? 1.15 : drag.containsMouse ? 1 : 0.8

            Behavior on scale {
                NumberAnimation {
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on x {
                enabled: !drag.pressed
                NumberAnimation {
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }
        }

        MouseArea {
            id: drag

            property int lastStep: -1

            function setFrom(x) {
                const v = Math.max(0, Math.min(1, x / track.width));
                const step = Math.round(v * 20);
                if (step !== lastStep) {
                    lastStep = step;
                    Sfx.play("step");
                }
                root.moved(v);
            }

            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            onPressed: m => setFrom(m.x - 6)
            onPositionChanged: m => {
                if (pressed)
                    setFrom(m.x - 6);
            }
            onWheel: w => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.02 : -0.02))))
        }
    }
}
