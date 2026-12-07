import QtQuick
import QtQuick.Shapes
import qs.services
import "pages"

// The bar's drop-downs, after quickshell-dots: one panel in the bar's own
// colour that slides out from behind it, joined to the bar by concave corners,
// centred under the icon that opened it. Switching between drop-downs glides
// the panel across and morphs it to the new page's size.
Item {
    id: root

    // Bar item each drop-down hangs from.
    required property var anchors_
    required property int barHeight
    required property var screen

    readonly property var names: ["net", "bt", "volume", "battery", "quicksettings", "media", "calendar"]
    readonly property bool onThisScreen: Panels.screen === root.screen
    readonly property string current: onThisScreen && names.includes(Panels.open) ? Panels.open : ""
    readonly property bool open: current !== ""
    readonly property Item hitbox: panel
    readonly property int flare: 14
    readonly property int corner: 18
    readonly property int overlap: 6

    property string shownName: ""
    property real center: 0
    property bool instant: false

    readonly property Item page: ({
            net: netPage,
            bt: btPage,
            volume: volumePage,
            battery: batteryPage,
            quicksettings: quickPage,
            media: mediaPage,
            calendar: calendarPage
        })[shownName] ?? null

    onCurrentChanged: {
        if (!current)
            return;
        const item = anchors_[current];
        instant = reveal === 0;
        if (item)
            center = item.mapToItem(root, item.width / 2, 0).x;
        shownName = current;
        instant = false;
    }

    Behavior on center {
        enabled: root.reveal > 0 && !root.instant
        NumberAnimation {
            duration: 420
            easing.type: Easing.OutQuint
        }
    }

    // 0 = tucked behind the bar, 1 = fully out.
    property real reveal: open ? 1 : 0

    Behavior on reveal {
        NumberAnimation {
            duration: root.open ? 260 + 0.4 * panel.height : 200 + 0.3 * panel.height
            easing.type: root.open ? Easing.OutQuint : Easing.InCubic
        }
    }

    Item {
        anchors.fill: parent
        visible: root.reveal > 0

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            // Panel body; the part still behind the bar is hidden by it.
            ShapePath {
                fillColor: Theme.barBg
                strokeWidth: -1

                PathRectangle {
                    x: panel.x
                    y: Math.min(panel.y, root.barHeight) - root.overlap
                    width: panel.width
                    height: panel.y + panel.height - y
                    bottomLeftRadius: root.corner
                    bottomRightRadius: root.corner
                }
            }

            // Concave flares where the panel meets the bar.
            ShapePath {
                id: flares

                readonly property real top: root.barHeight
                readonly property real x0: panel.x
                readonly property real x1: panel.x + panel.width
                readonly property real r: Math.max(0, Math.min(root.flare, panel.y + panel.height - root.corner - top))

                fillColor: Theme.barBg
                strokeWidth: -1

                startX: flares.x0 - flares.r
                startY: flares.top - root.overlap
                PathLine {
                    x: flares.x0 - flares.r
                    y: flares.top
                }
                PathArc {
                    x: flares.x0
                    y: flares.top + flares.r
                    radiusX: flares.r
                    radiusY: flares.r
                    direction: PathArc.Clockwise
                }
                PathLine {
                    x: flares.x0
                    y: flares.top - root.overlap
                }
                PathMove {
                    x: flares.x1
                    y: flares.top - root.overlap
                }
                PathLine {
                    x: flares.x1
                    y: flares.top + flares.r
                }
                PathArc {
                    x: flares.x1 + flares.r
                    y: flares.top
                    radiusX: flares.r
                    radiusY: flares.r
                    direction: PathArc.Clockwise
                }
                PathLine {
                    x: flares.x1 + flares.r
                    y: flares.top - root.overlap
                }
            }
        }

        Item {
            id: panel

            y: root.barHeight - (1 - root.reveal) * height
            width: root.page?.implicitWidth ?? 0
            height: root.page?.implicitHeight ?? 0
            x: Math.round(Math.max(root.flare + 6, Math.min(root.width - width - root.flare - 6, root.center - width / 2)))
            clip: true

            Behavior on width {
                enabled: root.reveal > 0 && !root.instant
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutQuint
                }
            }

            Behavior on height {
                enabled: root.reveal > 0 && !root.instant
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutQuint
                }
            }

            FocusScope {
                anchors.fill: parent
                focus: root.open
                Keys.onEscapePressed: Panels.close()

                Page {
                    id: netPage

                    name: "net"

                    NetPage {
                        here: netPage.here
                    }
                }

                Page {
                    id: btPage

                    name: "bt"

                    BtPage {
                        here: btPage.here
                    }
                }

                Page {
                    id: volumePage

                    name: "volume"

                    VolumePage {
                        here: volumePage.here
                    }
                }

                Page {
                    id: batteryPage

                    name: "battery"

                    BatteryPage {
                        here: batteryPage.here
                    }
                }

                Page {
                    id: quickPage

                    name: "quicksettings"

                    QuickPage {
                        here: quickPage.here
                    }
                }

                Page {
                    id: mediaPage

                    name: "media"

                    MediaPage {
                        here: mediaPage.here
                    }
                }

                Page {
                    id: calendarPage

                    name: "calendar"

                    CalendarPage {
                        here: calendarPage.here
                    }
                }
            }
        }
    }

    component Page: FocusScope {
        required property string name
        readonly property bool here: root.open && root.shownName === name

        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
        width: implicitWidth
        height: implicitHeight
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        focus: here
        opacity: root.shownName === name ? 1 : 0
        visible: opacity > 0
        enabled: here

        transform: Translate {
            y: here ? 0 : -12

            Behavior on y {
                enabled: !root.instant
                NumberAnimation {
                    duration: 420
                    easing.type: Easing.OutQuint
                }
            }
        }

        Behavior on opacity {
            enabled: !root.instant
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }
    }
}
