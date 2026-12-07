import QtQuick
import qs.components
import qs.services

// One icon in the bar's status pill. The bar draws the hover pill behind it;
// `lit` marks the button whose panel is open.
Item {
    id: root

    property string icon
    property real iconSize: 20
    property real fill: 0
    property color color: Theme.barIcon
    property bool lit: false
    readonly property bool hovered: area.containsMouse

    signal clicked
    signal rightClicked
    signal middleClicked
    signal scrolled(int step)
    signal entered

    implicitWidth: 22
    implicitHeight: 30

    Icon {
        anchors.centerIn: parent
        size: root.iconSize
        fill: root.fill
        text: root.icon
        color: root.lit ? Theme.accent : root.color
        scale: area.pressed ? 0.88 : 1

        Behavior on scale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onEntered: root.entered()
        onClicked: m => {
            Sfx.play("click");
            if (m.button === Qt.RightButton)
                root.rightClicked();
            else if (m.button === Qt.MiddleButton)
                root.middleClicked();
            else
                root.clicked();
        }
        onWheel: w => root.scrolled(w.angleDelta.y > 0 ? 1 : -1)
    }
}
