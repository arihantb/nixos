import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.components
import qs.services

// Player page of the bar's drop-down, after quickshell-dots' media popout: the
// cover over a blurred wash of itself, the player's name, title and artist, a
// seek line you can drag with the times under it, then the controls (player
// volume, shuffle, previous, play, next, repeat, lyrics). Opens under the
// visualizer, or under Spotify's tray icon when that is clicked.
// Space plays / pauses, ← → skip.
FocusScope {
    id: root

    property bool here: false
    readonly property var p: Players.active
    readonly property real progress: Math.min(1, (p?.position ?? 0) / Math.max(1, p?.length ?? 1))

    implicitWidth: 400
    implicitHeight: col.implicitHeight + 14 + 18
    focus: here

    Keys.onSpacePressed: p?.togglePlaying()
    Keys.onLeftPressed: p?.previous()
    Keys.onRightPressed: p?.next()

    // The cover, blurred, as a soft wash behind everything.
    Item {
        anchors.fill: parent
        clip: true
        visible: Players.art !== ""

        Image {
            id: wash

            anchors.centerIn: parent
            width: parent.width * 1.3
            height: width
            source: Players.art
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectCrop
            visible: false
        }

        MultiEffect {
            anchors.fill: wash
            source: wash
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.2
            opacity: 0.28
        }

        // Fades the wash into the panel towards the bottom.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0.3
                    color: "transparent"
                }
                GradientStop {
                    position: 1
                    color: Theme.barBg
                }
            }
        }
    }

    ColumnLayout {
        id: col

        x: 18
        y: 14
        width: parent.width - 36
        spacing: 12

        // Cover and track
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            ClippingRectangle {
                Layout.preferredWidth: 84
                Layout.preferredHeight: 84
                radius: 14
                color: Theme.surface2

                Image {
                    anchors.fill: parent
                    source: Players.art
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(168, 168)
                }

                Icon {
                    anchors.centerIn: parent
                    visible: !Players.art
                    size: 34
                    text: "music_note"
                    color: Theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                Label {
                    Layout.fillWidth: true
                    text: (root.p?.identity ?? "No player").toUpperCase()
                    size: Theme.textSmall
                    color: Theme.dim
                    font.letterSpacing: 1.2
                }

                Label {
                    Layout.fillWidth: true
                    text: Players.title || "Nothing playing"
                    size: Theme.textTitle
                    bold: true
                }

                Label {
                    Layout.fillWidth: true
                    text: Players.artist || "Play something in Spotify or the browser"
                    size: Theme.textBody
                    color: Theme.sub
                }
            }

            // Bring the player's window up (Spotify lives in the Super+M scratchpad).
            Ctl {
                Layout.alignment: Qt.AlignTop
                icon: "open_in_new"
                size: 18
                onClicked: {
                    Panels.close();
                    if (/spotify/i.test(root.p?.identity ?? ""))
                        Quickshell.execDetached(["music-toggle"]);
                    else
                        root.p?.raise();
                }
            }
        }

        // Seek line: click or drag
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 16
            visible: root.p?.lengthSupported ?? false

            property real dragged: -1
            readonly property real shown: dragged >= 0 ? dragged : root.progress

            Rectangle {
                id: track

                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 5
                radius: 3
                color: Theme.surface3

                Rectangle {
                    width: parent.width * parent.parent.shown
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }

            Rectangle {
                x: track.width * parent.shown - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: seek.containsMouse || seek.pressed ? 14 : 4
                height: 14
                radius: width / 2
                color: Theme.fg

                Behavior on width {
                    NumberAnimation {
                        duration: 140
                    }
                }
            }

            MouseArea {
                id: seek

                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.p?.canSeek ?? false
                onPressed: m => parent.dragged = Math.max(0, Math.min(1, m.x / width))
                onPositionChanged: m => {
                    if (pressed)
                        parent.dragged = Math.max(0, Math.min(1, m.x / width));
                }
                onReleased: {
                    root.p.position = root.p.length * parent.dragged;
                    parent.dragged = -1;
                    Sfx.play("click");
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: -6
            visible: root.p?.lengthSupported ?? false

            Label {
                text: Players.fmt(root.p?.position)
                size: Theme.textSmall
                color: Theme.sub
            }

            Item {
                Layout.fillWidth: true
            }

            Label {
                text: Players.fmt(root.p?.length)
                size: Theme.textSmall
                color: Theme.sub
            }
        }

        // Controls
        RowLayout {
            Layout.fillWidth: true
            spacing: 0

            // The player's own volume: scroll to change, click to mute.
            Ctl {
                property real before: 1

                enabled: root.p?.volumeSupported ?? false
                icon: (root.p?.volume ?? 1) <= 0.001 ? "volume_off" : (root.p?.volume ?? 1) < 0.5 ? "volume_down" : "volume_up"
                onClicked: {
                    if (root.p.volume > 0.001) {
                        before = root.p.volume;
                        root.p.volume = 0;
                    } else {
                        root.p.volume = before;
                    }
                }
                onScrolled: step => root.p.volume = Math.max(0, Math.min(1, root.p.volume + step * 0.05))
            }

            Item {
                Layout.fillWidth: true
            }

            Ctl {
                enabled: root.p?.shuffleSupported ?? false
                icon: "shuffle"
                on: root.p?.shuffle ?? false
                onClicked: root.p.shuffle = !root.p.shuffle
            }

            Ctl {
                enabled: root.p?.canGoPrevious ?? false
                icon: "skip_previous"
                fill: 1
                size: 26
                onClicked: root.p.previous()
            }

            // Play / pause
            MouseArea {
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                implicitWidth: 46
                implicitHeight: 46
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.p?.canTogglePlaying ?? false
                onEntered: Sfx.play("hover")
                onClicked: {
                    Sfx.play("click");
                    root.p.togglePlaying();
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: parent.containsMouse ? Theme.mix(Theme.accent, "#ffffff", 0.15) : Theme.accent
                    scale: parent.pressed ? 0.92 : 1

                    Behavior on scale {
                        NumberAnimation {
                            duration: 100
                        }
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    size: 26
                    fill: 1
                    text: Players.playing ? "pause" : "play_arrow"
                    color: Theme.accentInk
                }
            }

            Ctl {
                enabled: root.p?.canGoNext ?? false
                icon: "skip_next"
                fill: 1
                size: 26
                onClicked: root.p.next()
            }

            Ctl {
                enabled: root.p?.loopSupported ?? false
                icon: root.p?.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                on: (root.p?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                onClicked: root.p.loopState = root.p.loopState === MprisLoopState.None ? MprisLoopState.Playlist : root.p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
            }

            Item {
                Layout.fillWidth: true
            }

            Ctl {
                icon: "lyrics"
                on: Settings.data.lyrics
                onClicked: Settings.data.lyrics = !Settings.data.lyrics
            }
        }

        Label {
            Layout.fillWidth: true
            visible: Settings.data.lyrics && Lyrics.current !== ""
            horizontalAlignment: Text.AlignHCenter
            text: "♪  " + Lyrics.current
            size: Theme.textSmall
            color: Theme.accent
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: Players.list.length > 1

            Repeater {
                model: Players.list

                PillButton {
                    required property var modelData

                    implicitHeight: 30
                    primary: modelData === Players.active
                    text: modelData.identity
                    icon: modelData.isPlaying ? Theme.icon.play : Theme.icon.pause
                    onClicked: Players.picked = modelData
                }
            }
        }
    }

    // A flat control: dim, pink when on or hovered.
    component Ctl: MouseArea {
        id: ctl

        property string icon
        property bool on: false
        property real fill: 0
        property real size: 22
        signal scrolled(int step)

        implicitWidth: 38
        implicitHeight: 38
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        opacity: enabled ? 1 : 0.35
        onEntered: Sfx.play("hover")
        onPressed: Sfx.play("click")
        onWheel: w => ctl.scrolled(w.angleDelta.y > 0 ? 1 : -1)

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.accent
            opacity: ctl.containsMouse ? 0.12 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }
        }

        Icon {
            anchors.centerIn: parent
            size: ctl.size
            fill: ctl.fill || (ctl.on ? 1 : 0)
            text: ctl.icon
            color: ctl.on || ctl.containsMouse ? Theme.accent : Theme.sub
            scale: ctl.pressed ? 0.88 : 1

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }
        }
    }
}
