import QtQuick
import QtQuick.Layouts
import qs.services

// A row of pill choices; the picked one is pink.
Row {
    property var options: []
    property var value
    signal picked(var v)

    spacing: 6

    Repeater {
        model: parent.options

        MouseArea {
            id: chip

            required property var modelData
            readonly property bool on: chip.parent.value === modelData.value

            width: chipLabel.implicitWidth + 26
            height: 32
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: Sfx.play("hover")
            onClicked: {
                Sfx.play("click");
                chip.parent.picked(modelData.value);
            }

            Rectangle {
                anchors.fill: parent
                radius: 16
                color: chip.on ? Theme.accent : chip.containsMouse ? Theme.surface3 : Theme.surface2

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
            }

            Label {
                id: chipLabel

                anchors.centerIn: parent
                text: chip.modelData.label
                size: Theme.textSmall
                bold: chip.on
                color: chip.on ? Theme.accentInk : Theme.fg
            }
        }
    }
}
