import QtQuick
import Quickshell.Services.Pipewire
import qs.components
import qs.services

// Sound page of the bar's drop-down: the speaker, the microphone and the
// interface sounds, the output device when there is a choice, and the track
// playing (the same card as in quick settings).
Item {
    id: root

    property bool here: false
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)

    implicitWidth: 380
    implicitHeight: content.implicitHeight + 14 + 18

    Column {
        id: content

        x: 18
        y: 14
        width: parent.width - 36
        spacing: 16

        Meter {
            icon: Audio.muted || Audio.volume <= 0.001 ? "volume_off" : Audio.volume < 0.34 ? "volume_mute" : Audio.volume < 0.67 ? "volume_down" : "volume_up"
            title: "Output"
            value: Audio.volume
            valueText: Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%"
            off: Audio.muted
            onMoved: v => Audio.setVolume(v)
            onIconClicked: Audio.toggleMute()
        }

        Meter {
            visible: Audio.hasMic
            icon: Audio.micMuted ? "mic_off" : "mic"
            title: "Microphone"
            value: Audio.micVolume
            valueText: Audio.micMuted ? "Muted" : Math.round(Audio.micVolume * 100) + "%"
            off: Audio.micMuted
            onMoved: v => Audio.setMicVolume(v)
            onIconClicked: Audio.toggleMicMute()
        }

        Meter {
            icon: "graphic_eq"
            title: "UI sounds"
            value: Settings.data.sfxVolume
            valueText: Settings.data.sfx ? Math.round(Settings.data.sfxVolume * 100) + "%" : "Off"
            off: !Settings.data.sfx
            onMoved: v => {
                Settings.data.sfxVolume = Math.round(v * 100) / 100;
                Settings.data.sfx = v > 0;
            }
            onIconClicked: Settings.data.sfx = !Settings.data.sfx
        }

        Rectangle {
            visible: root.sinks.length > 1
            width: parent.width
            height: 1
            color: Theme.surface2
        }

        // Output device
        Column {
            visible: root.sinks.length > 1
            width: parent.width
            spacing: 2

            Repeater {
                model: root.sinks

                Rectangle {
                    id: dev

                    required property var modelData
                    readonly property bool current: modelData === Audio.sink

                    width: parent.width
                    height: 36
                    radius: 10
                    color: devArea.containsMouse ? Theme.barPill : "transparent"

                    Icon {
                        id: devIcon

                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        size: 19
                        fill: dev.current ? 1 : 0
                        text: /headphone|headset|airpods|buds/i.test(dev.modelData.description + dev.modelData.name) ? "headphones" : "speaker"
                        color: dev.current ? Theme.accent : Theme.sub
                    }

                    Label {
                        anchors.left: devIcon.right
                        anchors.leftMargin: 10
                        anchors.right: check.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: dev.modelData.description || dev.modelData.nickname || dev.modelData.name
                        size: Theme.textBody
                        color: dev.current ? Theme.fg : Theme.sub
                    }

                    Icon {
                        id: check

                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        size: 18
                        text: "check"
                        color: Theme.accent
                        opacity: dev.current ? 1 : 0
                    }

                    MouseArea {
                        id: devArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: Sfx.play("hover")
                        onClicked: {
                            Sfx.play("click");
                            Pipewire.preferredDefaultAudioSink = dev.modelData;
                        }
                    }
                }
            }
        }

        MediaCard {
            width: parent.width
            visible: Players.active !== null
        }
    }
}
