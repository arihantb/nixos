import QtQuick
import qs.services

// A quick-settings tile: pink when on. The chevron part opens more.
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool chevron: false
    signal toggled
    signal expand

    implicitHeight: 58

    Rectangle {
        id: bg

        anchors.fill: parent
        radius: 18
        color: root.active ? (area.containsMouse ? Qt.lighter(Theme.accent, 1.06) : Theme.accent) : (area.containsMouse || more.containsMouse ? Theme.surface3 : Theme.surface2)
        scale: area.pressed ? 0.97 : 1

        Behavior on color {
            ColorAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 120
            }
        }
    }

    Rectangle {
        id: iconBubble

        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        height: 38
        radius: 19
        color: root.active ? Theme.alpha(Theme.accentInk, 0.12) : Theme.alpha(Theme.fg, 0.06)

        Glyph {
            anchors.centerIn: parent
            size: 16
            text: root.icon
            color: root.active ? Theme.accentInk : Theme.fg
        }
    }

    Column {
        anchors.left: iconBubble.right
        anchors.leftMargin: 10
        anchors.right: root.chevron ? more.left : parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        Label {
            width: parent.width
            text: root.title
            size: Theme.textBody
            bold: true
            color: root.active ? Theme.accentInk : Theme.fg
        }

        Label {
            width: parent.width
            text: root.subtitle
            size: Theme.textSmall
            color: root.active ? Theme.alpha(Theme.accentInk, 0.72) : Theme.sub
            visible: text !== ""
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        anchors.rightMargin: root.chevron ? more.width : 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: Sfx.play("hover")
        onClicked: {
            Sfx.play(root.active ? "toggleOff" : "toggleOn");
            root.toggled();
        }
    }

    MouseArea {
        id: more

        visible: root.chevron
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 34
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: Sfx.play("hover")
        onClicked: {
            Sfx.play("click");
            root.expand();
        }

        Glyph {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: more.containsMouse ? 2 : 0
            size: 11
            text: Theme.icon.chevron
            color: root.active ? Theme.accentInk : Theme.sub

            Behavior on anchors.horizontalCenterOffset {
                NumberAnimation {
                    duration: 150
                }
            }
        }
    }
}
