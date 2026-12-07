import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.components
import qs.services

// Overview (Super+Tab): live previews of every window on a tilted ring that
// spins to bring the chosen one to the front. Tab / arrows / wheel spin it,
// Enter or a click on the front window focuses it.
ShellPanel {
    id: win

    name: "overview"
    modal: true
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    openDuration: 520

    readonly property var windows: ToplevelManager.toplevels.values.filter(t => t.appId !== "" || t.title !== "")
    readonly property int count: windows.length
    property int current: 0
    // The ring's angle; follows `current` with an eased spin.
    property real spin: 0

    Behavior on spin {
        NumberAnimation {
            duration: 520
            easing.type: Easing.OutExpo
        }
    }

    onShownChanged: if (shown) {
        const a = windows.findIndex(t => t.activated);
        // Start on the window after the focused one, like alt-tab.
        current = count > 1 ? (a + 1) % count : 0;
        spin = current - 1.2;
        spin = current;
    }

    function step(d) {
        if (count < 2)
            return;
        current = (current + d + count) % count;
        // Spin the short way round.
        let target = spin + d;
        spin = target;
        Sfx.play("step");
    }

    function focusCurrent() {
        const t = windows[current];
        Sfx.play("select");
        Panels.close();
        if (t)
            t.activate();
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.72 * win.t)

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }
    }

    FocusScope {
        anchors.fill: parent
        focus: win.shown
        Keys.onEscapePressed: Panels.close()
        Keys.onLeftPressed: win.step(-1)
        Keys.onRightPressed: win.step(1)
        Keys.onTabPressed: win.step(1)
        Keys.onBacktabPressed: win.step(-1)
        Keys.onReturnPressed: win.focusCurrent()
        Keys.onSpacePressed: win.focusCurrent()
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Q && win.windows[win.current]) {
                Sfx.play("close");
                win.windows[win.current].close();
            }
        }

        WheelHandler {
            onWheel: e => win.step(e.angleDelta.y > 0 ? -1 : 1)
        }

        Item {
            id: ring

            anchors.fill: parent
            opacity: win.t
            scale: 0.85 + 0.15 * win.t

            readonly property real cx: width / 2
            readonly property real cy: height / 2 - 30
            readonly property real rx: Math.min(width * 0.36, 160 + win.count * 70)
            readonly property real ry: Math.min(height * 0.12, 40 + win.count * 12)

            Repeater {
                model: win.windows

                Item {
                    id: card

                    required property var modelData
                    required property int index
                    // Angle of this card on the ring, 0 = front.
                    readonly property real angle: (index - win.spin) / Math.max(1, win.count) * Math.PI * 2
                    readonly property real depth: Math.cos(angle)
                    readonly property real k: (depth + 1) / 2
                    readonly property bool front: index === win.current

                    width: 560
                    height: 340
                    x: ring.cx + Math.sin(angle) * ring.rx - width / 2
                    y: ring.cy - depth * ring.ry * -1 - height / 2 - (1 - k) * 90
                    z: Math.round(k * 100)
                    scale: win.count === 1 ? 1 : 0.42 + 0.58 * Math.pow(k, 1.6)
                    opacity: win.count === 1 ? 1 : 0.25 + 0.75 * Math.pow(k, 1.2)

                    Rectangle {
                        id: frame

                        anchors.fill: parent
                        radius: 22
                        color: Theme.surface
                        border.width: card.front ? 3 : 1
                        border.color: card.front ? Theme.accent : Theme.line
                        layer.enabled: card.front
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: Theme.accent
                            shadowOpacity: 0.45
                            shadowBlur: 1
                            blurMax: 48
                        }

                        ClippingRectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            radius: 17
                            color: Theme.bg

                            ScreencopyView {
                                id: shot

                                anchors.fill: parent
                                captureSource: win.shown ? card.modelData : null
                                live: win.shown && card.k > 0.3
                                paintCursor: false
                            }

                            // App icon when there is no picture (minimised, other monitor…)
                            IconImage {
                                anchors.centerIn: parent
                                visible: !shot.hasContent
                                implicitSize: 96
                                source: Quickshell.iconPath(DesktopEntries.heuristicLookup(card.modelData.appId)?.icon ?? card.modelData.appId, "application-x-executable")
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (card.front)
                                win.focusCurrent();
                            else {
                                // Spin the short way to the clicked card.
                                let d = card.index - win.current;
                                if (d > win.count / 2)
                                    d -= win.count;
                                if (d < -win.count / 2)
                                    d += win.count;
                                win.current = card.index;
                                win.spin += d;
                                Sfx.play("step");
                            }
                        }
                    }
                }
            }
        }

        // The front window's name
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.12
            spacing: 8
            opacity: win.t
            visible: win.count > 0

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                IconImage {
                    implicitSize: 30
                    source: {
                        const t = win.windows[win.current];
                        return t ? Quickshell.iconPath(DesktopEntries.heuristicLookup(t.appId)?.icon ?? t.appId, "application-x-executable") : "";
                    }
                }

                Label {
                    height: 30
                    text: DesktopEntries.heuristicLookup(win.windows[win.current]?.appId ?? "")?.name ?? win.windows[win.current]?.appId ?? ""
                    size: Theme.textHeading
                    bold: true
                }
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, 800)
                horizontalAlignment: Text.AlignHCenter
                text: win.windows[win.current]?.title ?? ""
                size: Theme.textBody
                color: Theme.sub
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: 10
                text: (win.current + 1) + " / " + win.count + "     Tab / ← →  spin     Enter  focus     Q  close window     Esc  back"
                size: Theme.textSmall
                color: Theme.dim
            }
        }

        Label {
            anchors.centerIn: parent
            visible: win.count === 0
            opacity: win.t
            text: "No windows open ✿"
            size: Theme.textHeading
            color: Theme.sub
        }
    }
}
