import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.components
import qs.services

// The top bar, after quickshell-dots: a solid night strip, 42 px, with 30 px
// pills one step lighter. Left: the logo and workspace dots, then the tray.
// Centre: the music visualizer. Right: the status icons (with a soft pill that
// glides to whichever is hovered or has its panel open), the clock and power.
// The window reaches down the screen for the drop-downs (./Drawer.qml); clicks
// pass through everywhere except the bar and the open drop-down.
PanelWindow {
    id: bar

    // Status buttons, for the gliding hover pill.
    readonly property var buttons: [more, network, bluetooth, volume, battery, bell]
    readonly property Item pillItem: buttons.find(b => b.visible && b.hovered) ?? buttons.find(b => b.visible && b.lit) ?? null

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: screen ? Math.round(screen.height * 0.9) : 900
    exclusiveZone: 42
    visible: Panels.barVisible
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "waifu-bar"
    WlrLayershell.keyboardFocus: drawer.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: barRect

        Region {
            item: drawer.hitbox
        }
    }

    // A click anywhere else closes the open drop-down. Armed once it is on
    // screen, or the grab clears at once.
    HyprlandFocusGrab {
        windows: [bar]
        active: drawer.open && armed.running === false && drawer.reveal > 0.5
        onCleared: Panels.close()
    }

    Timer {
        id: armed

        interval: 80
        running: drawer.open
    }

    Drawer {
        id: drawer

        anchors.fill: parent
        barHeight: 42
        screen: bar.screen
        anchors_: ({
                net: network,
                bt: bluetooth,
                volume: volume,
                battery: battery,
                quicksettings: more,
                calendar: clockPill,
                media: bar.mediaAnchor ?? visualizer
            })
    }

    // While a drop-down is open on this bar, pointing at another icon that has
    // one moves it there: no click needed, the panel glides across and morphs.
    function slide(name) {
        if (drawer.open && Panels.open !== name)
            Panels.swap(name);
    }

    // The tray icon the player drop-down hangs from when opened from Spotify's
    // tray icon; the visualizer otherwise.
    property Item mediaAnchor: null

    Connections {
        target: Panels

        function onOpenChanged() {
            if (Panels.open !== "media")
                bar.mediaAnchor = null;
        }
    }

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    // The bar itself, above the drop-down sliding out from behind it.
    Rectangle {
        id: barRect

        width: parent.width
        height: 42
        color: Theme.barBg

        // ---- Left: logo and workspaces ----

        Rectangle {
            id: leftPill

            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: leftRow.implicitWidth + 28
            height: 30
            radius: 15
            color: Theme.barPill

            Row {
                id: leftRow

                anchors.centerIn: parent
                spacing: 14

                // NixOS logo: opens the launcher, right click the overview.
                Item {
                    id: logo

                    width: 22
                    height: 30

                    Shape {
                        anchors.centerIn: parent
                        width: 40
                        height: 40
                        opacity: logoArea.containsMouse ? 1 : 0
                        preferredRendererType: Shape.CurveRenderer

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 200
                            }
                        }

                        ShapePath {
                            strokeWidth: -1
                            fillGradient: RadialGradient {
                                centerX: 20
                                centerY: 20
                                centerRadius: 20
                                focalX: 20
                                focalY: 20

                                GradientStop {
                                    position: 0
                                    color: Theme.alpha(Theme.accent, 0.42)
                                }
                                GradientStop {
                                    position: 0.35
                                    color: Theme.alpha(Theme.accent, 0.2)
                                }
                                GradientStop {
                                    position: 0.7
                                    color: Theme.alpha(Theme.accent, 0.05)
                                }
                                GradientStop {
                                    position: 1
                                    color: "transparent"
                                }
                            }

                            PathRectangle {
                                x: 0
                                y: 0
                                width: 40
                                height: 40
                            }
                        }
                    }

                    Glyph {
                        anchors.centerIn: parent
                        size: 19
                        text: ""
                        color: Theme.accent
                        scale: logoArea.pressed ? 0.9 : logoArea.containsMouse ? 1.12 : 1

                        Behavior on scale {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    MouseArea {
                        id: logoArea

                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: Sfx.play("hover")
                        onClicked: m => Panels.toggle(m.button === Qt.RightButton ? "overview" : "launcher")
                    }
                }

                Workspaces {
                    anchors.verticalCenter: parent.verticalCenter
                    screen: bar.screen
                }
            }
        }

        Rectangle {
            x: leftPill.x + leftPill.width + 8
            anchors.verticalCenter: parent.verticalCenter
            width: tray.width + 28
            height: 30
            radius: 15
            color: Theme.barPill
            visible: tray.count > 0

            Tray {
                id: tray

                anchors.centerIn: parent
                onMediaRequested: item => {
                    if (Panels.open !== "media")
                        bar.mediaAnchor = item;
                    Panels.toggle("media");
                }
                onEntered: item => {
                    if (drawer.open && Panels.open !== "media") {
                        bar.mediaAnchor = item;
                        Panels.swap("media");
                    }
                }
            }
        }

        // ---- Centre: the visualizer ----

        Visualizer {
            id: visualizer

            anchors.centerIn: parent
            onEntered: bar.slide("media")
        }

        // ---- Right: status, clock, power ----

        Row {
            id: rightRow

            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            // Screen recording: a red pill with the time; a click stops it.
            Rectangle {
                id: recPill

                property int secs: 0

                anchors.verticalCenter: parent.verticalCenter
                visible: Alerts.recording
                width: recRow.implicitWidth + 24
                height: 30
                radius: 15
                color: recArea.containsMouse ? Theme.alpha(Theme.urgent, 0.3) : Theme.alpha(Theme.urgent, 0.16)

                Timer {
                    running: Alerts.recording
                    interval: 1000
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: recPill.secs = Math.round((Date.now() - Alerts.recordingSince) / 1000)
                }

                Row {
                    id: recRow

                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 9
                        height: 9
                        radius: 5
                        color: Theme.urgent

                        SequentialAnimation on opacity {
                            running: Alerts.recording
                            loops: Animation.Infinite

                            NumberAnimation {
                                to: 0.25
                                duration: 700
                            }
                            NumberAnimation {
                                to: 1
                                duration: 700
                            }
                        }
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: recArea.containsMouse ? "Stop" : Players.fmt(recPill.secs)
                        size: Theme.textSmall
                        bold: true
                        color: Theme.urgent
                    }
                }

                MouseArea {
                    id: recArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: Sfx.play("hover")
                    onClicked: {
                        Sfx.play("click");
                        Alerts.stopRecording();
                    }
                }
            }

            Rectangle {
                id: statusPill

                anchors.verticalCenter: parent.verticalCenter
                width: status.implicitWidth + 28
                height: 30
                radius: 15
                color: Theme.barPill

                // Hover / open-panel pill, gliding between the icons.
                Rectangle {
                    id: glide

                    property real target: 0
                    property real targetWidth: 0

                    function place() {
                        const item = bar.pillItem;
                        if (!item)
                            return;
                        target = item.mapToItem(statusPill, 0, 0).x - 7;
                        targetWidth = item.width + 14;
                    }

                    x: target
                    width: targetWidth
                    height: 24
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 12
                    color: Theme.alpha(Theme.accent, bar.pillItem?.lit ? 0.18 : 0.12)
                    opacity: bar.pillItem ? 1 : 0

                    Connections {
                        target: bar

                        function onPillItemChanged() {
                            glide.place();
                        }
                    }

                    Behavior on x {
                        enabled: glide.opacity > 0
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutQuint
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Row {
                    id: status

                    anchors.centerIn: parent
                    spacing: 14

                    // Quick settings
                    BarButton {
                        id: more

                        icon: "more_vert"
                        lit: Panels.open === "quicksettings"
                        onClicked: Panels.toggle("quicksettings")
                        onEntered: bar.slide("quicksettings")
                    }

                    BarButton {
                        id: network

                        readonly property var levels: ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "network_wifi"]

                        icon: Net.wiredUp ? "lan" : !Net.wifiEnabled || !Net.active ? "wifi_off" : levels[Math.max(0, Math.min(4, Math.floor(Net.strength(Net.active) * 5)))]
                        color: Net.wiredUp || Net.active ? Theme.barIcon : Theme.dim
                        lit: Panels.open === "net"
                        onClicked: Panels.toggle("net")
                        onEntered: bar.slide("net")
                        onRightClicked: bar.run("kitty --class floating-nmtui -e nmtui")
                    }

                    BarButton {
                        id: bluetooth

                        readonly property var adapter: Bluetooth.defaultAdapter
                        readonly property bool connected: adapter?.devices.values.some(d => d.connected) ?? false

                        visible: adapter !== null
                        icon: !adapter?.enabled ? "bluetooth_disabled" : connected ? "bluetooth_connected" : "bluetooth"
                        color: !adapter?.enabled ? Theme.dim : connected ? Theme.lavender : Theme.barIcon
                        lit: Panels.open === "bt"
                        onClicked: Panels.toggle("bt")
                        onEntered: bar.slide("bt")
                        onRightClicked: bar.run("kitty -e bluetui")
                    }

                    BarButton {
                        id: volume

                        icon: Audio.muted ? "no_sound" : Audio.volume >= 0.5 ? "volume_up" : Audio.volume > 0 ? "volume_down" : "volume_mute"
                        fill: 1
                        color: Audio.muted ? Theme.dim : Theme.barIcon
                        lit: Panels.open === "volume"
                        onClicked: Panels.toggle("volume")
                        onEntered: bar.slide("volume")
                        onRightClicked: Audio.toggleMute()
                        onMiddleClicked: bar.run("pavucontrol")
                        onScrolled: step => Audio.setVolume(Audio.volume + step * 0.02)
                    }

                    BarButton {
                        id: battery

                        readonly property var dev: UPower.displayDevice
                        readonly property real p: dev?.percentage ?? 0
                        readonly property bool charging: dev?.state === UPowerDeviceState.Charging || dev?.state === UPowerDeviceState.FullyCharged || dev?.state === UPowerDeviceState.PendingCharge
                        readonly property bool low: !charging && p <= 0.2

                        visible: dev?.isLaptopBattery ?? false
                        icon: {
                            if (p >= 0.98)
                                return charging ? "battery_charging_full" : "battery_full";
                            let level = Math.floor(p * 7);
                            // Material has no charging_40 or charging_70.
                            if (charging && (level === 4 || level === 1))
                                level--;
                            return charging ? "battery_charging_" + (level + 3) * 10 : "battery_" + level + "_bar";
                        }
                        fill: 1
                        color: charging ? Theme.mint : p <= 0.1 ? Theme.urgent : low ? Theme.peach : Theme.barIcon
                        lit: Panels.open === "battery"
                        onClicked: Panels.toggle("battery")
                        onEntered: bar.slide("battery")
                    }

                    // The bell: pink with a dot when something waits, crossed out under Do Not Disturb.
                    BarButton {
                        id: bell

                        icon: Settings.data.dnd ? "notifications_off" : Notifs.count ? "notifications_unread" : "notifications"
                        fill: Notifs.count && !Settings.data.dnd ? 1 : 0
                        color: Settings.data.dnd ? Theme.dim : Notifs.count ? Theme.accent : Theme.barIcon
                        lit: Panels.open === "center"
                        onClicked: Panels.toggle("center")
                        onRightClicked: Settings.data.dnd = !Settings.data.dnd
                        onMiddleClicked: Notifs.dismissAll()
                    }
                }
            }

            // Clock: the calendar drops down on a click; right click opens the
            // notification centre.
            Rectangle {
                id: clockPill

                readonly property bool lit: Panels.open === "calendar"

                anchors.verticalCenter: parent.verticalCenter
                width: clockRow.implicitWidth + 28
                height: 30
                radius: 15
                color: Theme.barPill

                SystemClock {
                    id: clock

                    precision: SystemClock.Minutes
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Theme.accent
                    opacity: clockPill.lit ? 0.18 : clockArea.containsMouse ? 0.1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                        }
                    }
                }

                Row {
                    id: clockRow

                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 18
                        text: clockPill.lit ? "calendar_month" : "schedule"
                        color: Theme.accent
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        size: Theme.textTitle
                        font.weight: Font.Bold
                        color: Theme.accent
                    }
                }

                MouseArea {
                    id: clockArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: {
                        Sfx.play("hover");
                        bar.slide("calendar");
                    }
                    onClicked: m => {
                        Sfx.play("click");
                        Panels.toggle(m.button === Qt.RightButton ? "center" : "calendar");
                    }
                }
            }

            Item {
                width: 4
                height: 1
            }

            BarButton {
                id: power

                anchors.verticalCenter: parent.verticalCenter
                icon: "power_settings_new"
                iconSize: 21
                color: hovered ? Theme.urgent : Theme.accent
                lit: false
                onClicked: Panels.toggle("power")
            }
        }
    }
}
