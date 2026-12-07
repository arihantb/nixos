import QtQuick
import qs.services

// A list row: icon bubble, title, subtitle and a trailing glyph. Highlighted
// when hovered or chosen with the keyboard.
Item {
    id: root

    property string icon: ""
    property real iconOpacity: 1
    property string title: ""
    property string subtitle: ""
    property string trailing: ""
    property color trailingColor: Theme.sub
    property bool selected: false
    property bool active: false
    property bool busy: false
    readonly property bool hovered: area.containsMouse
    default property alias extra: extraBox.data
    property real extraHeight: 0
    signal clicked

    implicitHeight: 52 + extraHeight

    Behavior on extraHeight {
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: root.selected || area.containsMouse ? Theme.surface2 : "transparent"
        border.width: root.selected ? 1 : 0
        border.color: Theme.alpha(Theme.accent, 0.35)

        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }

    Rectangle {
        id: bubble

        x: 8
        y: 8
        width: 36
        height: 36
        radius: 18
        color: root.active ? Theme.accent : Theme.alpha(Theme.fg, 0.06)

        Glyph {
            anchors.centerIn: parent
            size: 15
            text: root.icon
            opacity: root.iconOpacity
            color: root.active ? Theme.accentInk : Theme.fg
        }

        RotationAnimator on rotation {
            running: root.busy
            from: 0
            to: 360
            duration: 1200
            loops: Animation.Infinite
            onRunningChanged: if (!running)
                bubble.rotation = 0
        }
    }

    Column {
        anchors.left: bubble.right
        anchors.leftMargin: 12
        anchors.right: trailingGlyph.left
        anchors.rightMargin: 8
        y: 8
        height: 36
        spacing: 1

        Label {
            width: parent.width
            height: subtitleLabel.visible ? 19 : 36
            text: root.title
            size: Theme.textBody
            bold: root.active
            color: root.active ? Theme.accent : Theme.fg
        }

        Label {
            id: subtitleLabel

            width: parent.width
            text: root.subtitle
            size: Theme.textSmall
            color: Theme.sub
            visible: text !== ""
        }
    }

    Glyph {
        id: trailingGlyph

        anchors.right: parent.right
        anchors.rightMargin: 10
        y: 8
        height: 36
        size: 12
        text: root.trailing
        color: root.trailingColor
    }

    MouseArea {
        id: area

        x: 0
        y: 0
        width: parent.width
        height: 52
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: Sfx.play("hover")
        onClicked: {
            Sfx.play("click");
            root.clicked();
        }
    }

    Item {
        id: extraBox

        x: 12
        y: 52
        width: parent.width - 24
        height: root.extraHeight
        clip: true
    }
}
