import QtQuick
import QtQuick.Effects
import qs.services

// The bar's centrepiece: a mirrored spectrum, bass in the middle and the highs
// fanning out to both sides, each bar growing up and down from the centre line.
// It glows with the beat, rests as a dotted line while paused and folds away
// with no track. Click for the media card, right click to play / pause,
// scroll to skip.
Item {
    id: root

    signal entered

    readonly property int bands: 16
    readonly property int barWidth: 3
    readonly property int gap: 3
    readonly property int fullWidth: bands * 2 * barWidth + (bands * 2 - 1) * gap
    readonly property list<real> values: Cava.bands(bands)
    readonly property bool present: Settings.data.barVisualizer && Players.active !== null && Players.title !== ""

    implicitWidth: present ? fullWidth : 0
    implicitHeight: 26
    opacity: !present ? 0 : Cava.active ? 1 : 0.45
    visible: implicitWidth > 0

    Behavior on implicitWidth {
        NumberAnimation {
            duration: 320
            easing.type: Easing.OutCubic
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: 220
        }
    }

    Item {
        anchors.fill: parent
        clip: true

        Row {
            anchors.centerIn: parent
            spacing: root.gap

            Repeater {
                model: root.bands * 2

                Rectangle {
                    required property int index
                    // Distance from the centre: 0 is the bass.
                    readonly property int band: index < root.bands ? root.bands - 1 - index : index - root.bands

                    anchors.verticalCenter: parent.verticalCenter
                    width: root.barWidth
                    // Tapered towards the edges, so the shape swells from the middle.
                    height: Math.max(root.barWidth, (root.values[band] ?? 0) * root.implicitHeight * (1 - 0.45 * Math.pow(band / (root.bands - 1), 1.5)))
                    radius: root.barWidth / 2
                    color: Theme.mix(Theme.accent, Theme.lavender, band / (root.bands - 1))

                    Behavior on height {
                        NumberAnimation {
                            duration: 50
                        }
                    }
                }
            }
        }

        layer.enabled: Cava.active
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.accent
            shadowBlur: 0.6
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            shadowOpacity: Math.min(1, 0.4 + Cava.level * 0.8)
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onEntered: {
            Sfx.play("hover");
            root.entered();
        }
        onClicked: m => {
            Sfx.play("click");
            if (m.button === Qt.LeftButton)
                Panels.toggle("media");
            else
                Players.active?.togglePlaying();
        }
        onWheel: w => {
            Sfx.play("step");
            if (w.angleDelta.y > 0)
                Players.active?.previous();
            else
                Players.active?.next();
        }
    }
}
