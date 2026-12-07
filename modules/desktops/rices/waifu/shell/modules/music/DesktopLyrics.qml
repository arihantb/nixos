import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.services

// Synced lyrics on the desktop: the line being sung fills with pink word by
// word under a soft glow; the line before fades above, the next waits below.
PanelWindow {
    id: win

    readonly property bool wanted: Settings.data.lyrics && Lyrics.status === "ok" && Players.playing && Lyrics.index >= 0
    property real t: wanted ? 1 : 0

    Behavior on t {
        NumberAnimation {
            duration: 600
            easing.type: Easing.InOutQuad
        }
    }

    screen: Panels.screen
    visible: t > 0.001
    color: "transparent"
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    margins.bottom: Settings.data.desktopVisualizer ? 230 : 90
    implicitHeight: 190
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "waifu-lyrics"
    mask: Region {}

    // Each new line rises into place.
    property real shift: 0

    Connections {
        target: Lyrics

        function onIndexChanged() {
            rise.restart();
        }
    }

    NumberAnimation {
        id: rise

        target: win
        property: "shift"
        from: 22
        to: 0
        duration: 420
        easing.type: Easing.OutCubic
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: win.shift
        width: parent.width - 200
        spacing: 10
        opacity: win.t

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Lyrics.previous
            font.family: Theme.font
            font.pixelSize: Theme.textHeading
            color: Theme.alpha(Theme.fg, 0.35)
            elide: Text.ElideRight
            style: Text.Outline
            styleColor: Theme.alpha("#000000", 0.25)
        }

        // The sung line: a dim copy underneath, the pink copy clipped to the
        // part already sung, with a glow.
        Item {
            id: line

            width: parent.width
            height: base.implicitHeight

            Text {
                id: base

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, parent.width)
                text: Lyrics.current
                font.family: Theme.font
                font.pixelSize: Theme.textHero
                font.weight: Font.Bold
                color: Theme.alpha("#ffffff", 0.9)
                elide: Text.ElideRight
                style: Text.Outline
                styleColor: Theme.alpha("#000000", 0.35)
            }

            Item {
                x: base.x
                width: base.width * Lyrics.progress
                height: base.height
                clip: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: Theme.accent
                    shadowOpacity: 0.9
                    shadowBlur: 0.8
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                    blurMax: 24
                    brightness: 0.08
                }

                Behavior on width {
                    NumberAnimation {
                        duration: 180
                    }
                }

                Text {
                    width: base.width
                    text: base.text
                    font: base.font
                    color: Theme.accent
                    elide: Text.ElideRight
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Lyrics.next
            font.family: Theme.font
            font.pixelSize: Theme.textHeading
            color: Theme.alpha(Theme.fg, 0.5)
            elide: Text.ElideRight
            style: Text.Outline
            styleColor: Theme.alpha("#000000", 0.25)
        }
    }
}
