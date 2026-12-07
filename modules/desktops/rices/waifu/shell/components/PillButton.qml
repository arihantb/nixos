import QtQuick
import qs.services

// A rounded text button; pink when primary.
MouseArea {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 36
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: Sfx.play("hover")
    onPressed: Sfx.play("click")

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.primary ? (root.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent) : (root.containsMouse ? Theme.surface3 : Theme.surface2)
        scale: root.pressed ? 0.96 : 1

        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 100
            }
        }
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: 8

        Glyph {
            visible: root.icon !== ""
            size: 13
            height: 20
            width: 18
            text: root.icon
            color: root.primary ? Theme.accentInk : Theme.accent
        }

        Label {
            height: 20
            text: root.text
            size: Theme.textSmall
            bold: true
            color: root.primary ? Theme.accentInk : Theme.fg
        }
    }
}
