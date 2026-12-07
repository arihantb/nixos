import QtQuick
import qs.services

// An on/off switch with a sliding knob.
MouseArea {
    id: root

    property bool checked: false
    signal toggled(bool on)

    width: 46
    height: 26
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: Sfx.play("hover")
    onClicked: {
        Sfx.play(checked ? "toggleOff" : "toggleOn");
        toggled(!checked);
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.accent : Theme.surface3

        Behavior on color {
            ColorAnimation {
                duration: 180
            }
        }

        Rectangle {
            x: root.checked ? parent.width - width - 3 : 3
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            radius: 10
            color: root.checked ? Theme.accentInk : Theme.sub

            Behavior on x {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutBack
                }
            }
        }
    }
}
