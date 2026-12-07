import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.services

// The playing track: cover, title, a seekable progress line and controls,
// with a little spectrum behind it while it plays.
Rectangle {
    id: root

    readonly property var p: Players.active

    implicitHeight: 104
    radius: 18
    color: Theme.surface2
    clip: true

    // Spectrum glow along the bottom
    Row {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: parent.height * 0.7
        spacing: 2
        opacity: 0.22

        Repeater {
            model: 32

            Rectangle {
                required property int index

                anchors.bottom: parent.bottom
                width: (root.width - 31 * 2) / 32
                height: Math.max(2, parent.height * (Cava.values[Math.floor(index * Cava.bars / 32)] ?? 0))
                radius: 2
                color: Theme.accent
            }
        }
    }

    ClippingRectangle {
        id: cover

        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 76
        height: 76
        radius: 14
        color: Theme.surface3

        Image {
            anchors.fill: parent
            source: Players.art
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(152, 152)
        }

        Glyph {
            anchors.centerIn: parent
            visible: !Players.art
            size: 24
            text: Theme.icon.music
            color: Theme.accent
        }
    }

    ColumnLayout {
        anchors.left: cover.right
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Label {
            Layout.fillWidth: true
            text: Players.title || "Nothing playing"
            size: Theme.textBody
            bold: true
        }

        Label {
            Layout.fillWidth: true
            text: Players.artist || (root.p?.identity ?? "")
            size: Theme.textSmall
            color: Theme.sub
        }

        // Progress
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 10
            visible: root.p?.lengthSupported ?? false

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4
                radius: 2
                color: Theme.surface3

                Rectangle {
                    width: parent.width * Math.min(1, (root.p?.position ?? 0) / Math.max(1, root.p?.length ?? 1))
                    height: parent.height
                    radius: 2
                    color: Theme.accent
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: root.p?.canSeek ?? false
                onClicked: m => {
                    root.p.position = root.p.length * m.x / width;
                    Sfx.play("click");
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Label {
                text: Players.fmt(root.p?.position) + " / " + Players.fmt(root.p?.length)
                size: Theme.textSmall
                color: Theme.sub
                visible: root.p?.lengthSupported ?? false
            }

            Item {
                Layout.fillWidth: true
            }

            IconButton {
                size: 28
                iconSize: 12
                icon: Theme.icon.prev
                onClicked: root.p?.previous()
            }

            IconButton {
                size: 32
                iconSize: 13
                active: Players.playing
                icon: Players.playing ? Theme.icon.pause : Theme.icon.play
                onClicked: root.p?.togglePlaying()
            }

            IconButton {
                size: 28
                iconSize: 12
                icon: Theme.icon.next
                onClicked: root.p?.next()
            }
        }
    }
}
