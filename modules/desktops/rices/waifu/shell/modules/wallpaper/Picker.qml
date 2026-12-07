import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services

// Wallpaper picker (Super+Shift+W): a cover-flow of every wallpaper. Arrows,
// the wheel or a click move through them; Enter or a click on the middle one
// applies it with the chosen transition.
ShellPanel {
    id: win

    name: "picker"
    modal: true
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    openDuration: 450

    onShownChanged: if (shown) {
        const i = Wall.list.indexOf(Wall.current);
        view.currentIndex = Math.max(0, i);
        view.forceActiveFocus();
    }

    function apply(i) {
        const path = Wall.list[i];
        if (!path)
            return;
        Sfx.play("select");
        Panels.close();
        // Let the picker fade first so the whole transition is seen.
        applyTimer.path = path;
        applyTimer.restart();
    }

    Timer {
        id: applyTimer

        property string path: ""

        interval: 230
        onTriggered: Wall.set(path)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.7 * win.t)

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1 - win.t) * 60
        width: parent.width
        spacing: 26
        opacity: win.t

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Glyph {
                size: 20
                text: Theme.icon.images
                color: Theme.accent
            }

            Label {
                text: "Wallpapers"
                size: Theme.textHeading
                bold: true
            }

            Label {
                text: Wall.list.length
                size: Theme.textBody
                color: Theme.sub
            }
        }

        PathView {
            id: view

            Layout.fillWidth: true
            Layout.preferredHeight: 360
            model: Wall.list
            pathItemCount: Math.min(7, Math.max(1, Wall.list.length + (Wall.list.length % 2 ? 0 : 1)))
            preferredHighlightBegin: 0.5
            preferredHighlightEnd: 0.5
            highlightRangeMode: PathView.StrictlyEnforceRange
            highlightMoveDuration: 380
            snapMode: PathView.SnapOneItem
            focus: win.shown
            interactive: true
            onCurrentIndexChanged: if (win.shown)
                Sfx.play("step")

            Keys.onLeftPressed: decrementCurrentIndex()
            Keys.onRightPressed: incrementCurrentIndex()
            Keys.onTabPressed: incrementCurrentIndex()
            Keys.onBacktabPressed: decrementCurrentIndex()
            Keys.onReturnPressed: win.apply(currentIndex)
            Keys.onSpacePressed: win.apply(currentIndex)
            Keys.onEscapePressed: Panels.close()
            Keys.onPressed: e => {
                if (e.key === Qt.Key_R) {
                    Panels.close();
                    Wall.random();
                }
            }

            WheelHandler {
                onWheel: e => {
                    if (e.angleDelta.y > 0 || e.angleDelta.x > 0)
                        view.decrementCurrentIndex();
                    else
                        view.incrementCurrentIndex();
                }
            }

            // Few wallpapers sit close together; many spread to the edges.
            readonly property real spread: Math.min(view.width * 0.58, 300 + 130 * pathItemCount)

            path: Path {
                startX: view.width / 2 - view.spread
                startY: view.height / 2

                PathAttribute {
                    name: "s"
                    value: 0.55
                }

                PathAttribute {
                    name: "z"
                    value: 0
                }

                PathLine {
                    x: view.width / 2
                    y: view.height / 2
                }

                PathAttribute {
                    name: "s"
                    value: 1.0
                }

                PathAttribute {
                    name: "z"
                    value: 10
                }

                PathLine {
                    x: view.width / 2 + view.spread
                    y: view.height / 2
                }

                PathAttribute {
                    name: "s"
                    value: 0.55
                }

                PathAttribute {
                    name: "z"
                    value: 0
                }
            }

            delegate: Item {
                id: slot

                required property string modelData
                required property int index
                readonly property bool isCurrent: PathView.isCurrentItem
                readonly property bool applied: modelData === Wall.current

                width: 520
                height: 320
                scale: PathView.s ?? 1
                z: PathView.z ?? 0
                opacity: 0.35 + 0.65 * ((PathView.s ?? 1) - 0.55) / 0.45

                ClippingRectangle {
                    id: frame

                    anchors.fill: parent
                    radius: 24
                    color: Theme.surface
                    border.width: slot.isCurrent ? 3 : 1
                    border.color: slot.isCurrent ? Theme.accent : Theme.line

                    Image {
                        anchors.fill: parent
                        source: "file://" + slot.modelData
                        sourceSize: Qt.size(640, 400)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                    }

                    // Name strip
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 46
                        opacity: slot.isCurrent ? 1 : 0
                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: "transparent"
                            }
                            GradientStop {
                                position: 1
                                color: Theme.alpha(Theme.bg, 0.85)
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                            }
                        }

                        Label {
                            anchors.left: parent.left
                            anchors.leftMargin: 18
                            anchors.right: parent.right
                            anchors.rightMargin: 18
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            text: slot.modelData.split("/").pop().replace(/\.[^.]+$/, "")
                            size: Theme.textBody
                            bold: true
                        }
                    }
                }

                Rectangle {
                    visible: slot.applied
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 14
                    width: 30
                    height: 30
                    radius: 15
                    color: Theme.accent

                    Glyph {
                        anchors.centerIn: parent
                        size: 13
                        text: Theme.icon.check
                        color: Theme.accentInk
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (slot.isCurrent)
                            win.apply(slot.index);
                        else
                            view.currentIndex = slot.index;
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10

            PillButton {
                icon: Theme.icon.dice
                text: "Random"
                onClicked: {
                    Panels.close();
                    Wall.random();
                }
            }

            PillButton {
                icon: Theme.icon.folder
                text: "Open folder"
                onClicked: {
                    Panels.close();
                    System.run("mkdir -p '" + Settings.data.wallpaperDir + "' && xdg-open '" + Settings.data.wallpaperDir + "'");
                }
            }

            PillButton {
                icon: Theme.icon.gear
                text: "Transition: " + (Wall.transitions.find(t => t.id === Settings.data.transition)?.label ?? "Circle")
                onClicked: {
                    SettingsState.section = "wallpaper";
                    Panels.show("settings");
                }
            }
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: "← →  browse     Enter  apply     R  random     Esc  close     ·     add your own to " + Settings.data.wallpaperDir.replace(Settings.home, "~")
            size: Theme.textSmall
            color: Theme.dim
        }
    }
}
