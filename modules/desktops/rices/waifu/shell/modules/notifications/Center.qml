import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.services

// Notification centre (Super+N, the bell on the bar, or right click on the clock): slides in from the
// right edge with everything that has not been dismissed.
ShellPanel {
    id: win

    name: "center"
    anchors.top: true
    anchors.right: true
    anchors.bottom: true
    margins.top: 46
    margins.bottom: 8
    margins.right: 0
    implicitWidth: 460
    openDuration: 420

    Card {
        id: card

        x: 14 + (1 - win.t) * (width + 40)
        y: 6
        width: 420
        height: Math.min(parent.height - 20, col.implicitHeight + 34)
        opacity: 0.4 + 0.6 * win.t

        FocusScope {
            anchors.fill: parent
            focus: win.shown
            Keys.onEscapePressed: Panels.close()

            ColumnLayout {
                id: col

                anchors.fill: parent
                anchors.margins: 17
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                        text: "Notifications"
                        size: Theme.textTitle
                        bold: true
                    }

                    Rectangle {
                        visible: Notifs.count > 0
                        implicitWidth: Math.max(20, countText.implicitWidth + 10)
                        implicitHeight: 20
                        radius: 10
                        color: Theme.surface3

                        Label {
                            id: countText

                            anchors.centerIn: parent
                            text: Notifs.count
                            size: Theme.textSmall
                            color: Theme.sub
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    IconButton {
                        icon: Settings.data.dnd ? Theme.icon.bellOff : Theme.icon.bell
                        active: Settings.data.dnd
                        sound: Settings.data.dnd ? "toggleOff" : "toggleOn"
                        onClicked: Settings.data.dnd = !Settings.data.dnd
                    }

                    IconButton {
                        icon: Theme.icon.trash
                        sound: "slide"
                        onClicked: Notifs.dismissAll()
                    }
                }

                SoundList {
                    id: list

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: contentHeight
                    rowHeight: 90
                    spacing: 8
                    visible: Notifs.count > 0

                    model: ScriptModel {
                        values: Notifs.list
                    }

                    add: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: 250
                        }
                    }

                    remove: Transition {
                        NumberAnimation {
                            property: "x"
                            to: 460
                            duration: 260
                            easing.type: Easing.InCubic
                        }
                    }

                    displaced: Transition {
                        NumberAnimation {
                            property: "y"
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    delegate: NotifCard {
                        required property var modelData

                        notif: modelData
                        width: list.width
                        onDismissed: modelData.dismiss()
                    }
                }

                // Nothing left
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: empty.implicitHeight + 48
                    visible: Notifs.count === 0

                    Column {
                        id: empty

                        anchors.centerIn: parent
                        spacing: 8

                        Glyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 34
                            text: Theme.icon.bell
                            color: Theme.alpha(Theme.accent, 0.5)
                        }

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "All caught up ✿"
                            color: Theme.sub
                            size: Theme.textBody
                        }
                    }
                }
            }
        }
    }
}
