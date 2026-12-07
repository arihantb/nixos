import QtQuick
import qs.services

// A round icon button that lights up pink on hover.
MouseArea {
    id: root

    property string icon: ""
    property real size: 34
    property real iconSize: 15
    property bool active: false
    property color tint: Theme.fg
    property string sound: "click"

    width: size
    height: size
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: Sfx.play("hover")
    onPressed: Sfx.play(sound)

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.active ? Theme.accent : root.containsMouse ? Theme.surface3 : Theme.alpha(Theme.surface2, 0.7)
        scale: root.pressed ? 0.92 : 1

        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 100
            }
        }
    }

    Glyph {
        anchors.centerIn: parent
        size: root.iconSize
        text: root.icon
        color: root.active ? Theme.accentInk : root.containsMouse ? Theme.accent : root.tint

        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
