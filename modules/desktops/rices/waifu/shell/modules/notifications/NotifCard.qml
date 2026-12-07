import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.components
import qs.services

// One notification: app icon, "app · time", summary, body and its actions.
Rectangle {
    id: root

    required property var notif
    property bool toast: false
    // 0..1 of the toast's time left, drawn as a thin line along the bottom.
    property real remaining: 1
    readonly property bool hovered: hover.hovered
    readonly property bool critical: notif?.urgency === NotificationUrgency.Critical
    signal dismissed

    implicitHeight: body.implicitHeight + 30
    radius: 18
    color: toast ? Theme.panel : Theme.surface
    border.width: 1
    border.color: critical ? Theme.alpha(Theme.urgent, 0.6) : toast ? Theme.alpha(Theme.line, 0.9) : Theme.alpha(Theme.line, 0.5)
    clip: true

    HoverHandler {
        id: hover
    }

    RowLayout {
        id: body

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 15
        spacing: 13

        ClippingRectangle {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 42
            Layout.preferredHeight: 42
            radius: 21
            color: Theme.surface2

            Image {
                id: img

                anchors.fill: parent
                source: root.notif ? Notifs.icon(root.notif) : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(84, 84)
                asynchronous: true
                visible: status === Image.Ready
            }

            Glyph {
                anchors.centerIn: parent
                visible: img.status !== Image.Ready
                size: 16
                text: Theme.icon.bell
                color: root.critical ? Theme.urgent : Theme.accent
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Label {
                    Layout.fillWidth: true
                    text: (root.notif?.appName || "notification") + " · " + Qt.formatTime(Notifs.timeOf(root.notif ?? {}), "hh:mm")
                    size: Theme.textSmall
                    color: Theme.sub
                }

                MouseArea {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    opacity: root.hovered ? 1 : 0
                    onEntered: Sfx.play("hover")
                    onClicked: {
                        Sfx.play("popClose");
                        root.dismissed();
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 150
                        }
                    }

                    Glyph {
                        anchors.centerIn: parent
                        size: 11
                        text: Theme.icon.close
                        color: parent.containsMouse ? Theme.urgent : Theme.sub
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                text: root.notif?.summary ?? ""
                size: Theme.textBody
                bold: true
                maximumLineCount: 2
                wrapMode: Text.Wrap
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.notif?.body ?? ""
                textFormat: Text.StyledText
                size: Theme.textSmall
                color: Theme.mix(Theme.fg, Theme.sub, 0.45)
                wrapMode: Text.Wrap
                maximumLineCount: root.toast ? 3 : 6
                linkColor: Theme.accent
                onLinkActivated: l => Qt.openUrlExternally(l)
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 6
                visible: (root.notif?.actions?.length ?? 0) > 0

                Repeater {
                    model: root.notif?.actions ?? []

                    PillButton {
                        required property var modelData

                        implicitHeight: 30
                        text: modelData.text || "Open"
                        onClicked: {
                            modelData.invoke();
                            root.dismissed();
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: root.toast
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: 18
        width: (parent.width - 36) * root.remaining
        height: 2
        radius: 1
        color: root.critical ? Theme.urgent : Theme.accent
        opacity: 0.7
    }
}
