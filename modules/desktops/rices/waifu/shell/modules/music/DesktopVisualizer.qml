import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.services

// A spectrum along the bottom of the desktop, above the wallpaper and below
// the windows. Bars, mirror, wave or dots; it fades away when the music stops.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData
        readonly property bool wanted: Settings.data.desktopVisualizer && Cava.level > 0.004
        property real t: wanted ? 1 : 0

        Behavior on t {
            NumberAnimation {
                duration: 700
                easing.type: Easing.InOutQuad
            }
        }

        screen: modelData
        visible: t > 0.001
        color: "transparent"
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        implicitHeight: 300
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "waifu-visualizer"
        mask: Region {}

        readonly property string style: Settings.data.visualizerStyle
        readonly property int n: 48
        readonly property real gap: 6
        readonly property real barW: (width - 80 - gap * (n - 1)) / n

        Item {
            id: stage

            anchors.fill: parent
            anchors.leftMargin: 40
            anchors.rightMargin: 40
            opacity: win.t
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Theme.accent
                shadowOpacity: 0.8
                shadowBlur: 1
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
                blurMax: 40
            }

            // Bars and mirror
            Repeater {
                model: win.style === "bars" || win.style === "mirror" || win.style === "dots" ? win.n : 0

                Item {
                    id: bar

                    required property int index
                    readonly property real v: Cava.values[index] ?? 0
                    readonly property color c: Theme.mix(Theme.lavender, Theme.accent, Math.abs(index / (win.n - 1) * 2 - 1))

                    x: index * (win.barW + win.gap)
                    width: win.barW
                    height: stage.height

                    Rectangle {
                        visible: win.style === "bars"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        width: parent.width
                        height: Math.max(4, (stage.height - 30) * bar.v)
                        radius: width / 2
                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: bar.c
                            }
                            GradientStop {
                                position: 1
                                color: Theme.alpha(bar.c, 0.25)
                            }
                        }
                    }

                    Rectangle {
                        visible: win.style === "mirror"
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: Math.max(4, (stage.height - 40) * bar.v)
                        radius: width / 2
                        color: Theme.alpha(bar.c, 0.85)
                    }

                    Column {
                        visible: win.style === "dots"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        spacing: 4

                        Repeater {
                            model: Math.round(bar.v * 22)

                            Rectangle {
                                width: Math.min(win.barW, 9)
                                height: width
                                radius: width / 2
                                color: Theme.alpha(bar.c, 0.9)
                            }
                        }
                    }
                }
            }

            // Wave
            Canvas {
                id: wave

                anchors.fill: parent
                visible: win.style === "wave"
                renderStrategy: Canvas.Cooperative

                Connections {
                    target: Cava
                    enabled: wave.visible && win.visible

                    function onValuesChanged() {
                        wave.requestPaint();
                    }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const v = Cava.values, n = v.length, w = width, h = height;
                    if (!n)
                        return;
                    const pts = [];
                    for (let i = 0; i < n; i++)
                        pts.push([i / (n - 1) * w, h - 14 - (h - 40) * v[i]]);
                    const grad = ctx.createLinearGradient(0, 0, w, 0);
                    grad.addColorStop(0, Theme.lavender);
                    grad.addColorStop(0.5, Theme.accent);
                    grad.addColorStop(1, Theme.lavender);
                    ctx.beginPath();
                    ctx.moveTo(0, h);
                    ctx.lineTo(pts[0][0], pts[0][1]);
                    for (let i = 1; i < n; i++) {
                        const mx = (pts[i - 1][0] + pts[i][0]) / 2, my = (pts[i - 1][1] + pts[i][1]) / 2;
                        ctx.quadraticCurveTo(pts[i - 1][0], pts[i - 1][1], mx, my);
                    }
                    ctx.lineTo(w, pts[n - 1][1]);
                    ctx.lineTo(w, h);
                    ctx.closePath();
                    ctx.globalAlpha = 0.28;
                    ctx.fillStyle = grad;
                    ctx.fill();
                    ctx.globalAlpha = 1;
                    ctx.lineWidth = 3;
                    ctx.strokeStyle = grad;
                    ctx.beginPath();
                    ctx.moveTo(pts[0][0], pts[0][1]);
                    for (let i = 1; i < n; i++) {
                        const mx = (pts[i - 1][0] + pts[i][0]) / 2, my = (pts[i - 1][1] + pts[i][1]) / 2;
                        ctx.quadraticCurveTo(pts[i - 1][0], pts[i - 1][1], mx, my);
                    }
                    ctx.stroke();
                }
            }
        }
    }
}
