import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.components
import qs.services

// Bluetooth page of the bar's drop-down: the adapter switch, paired devices
// first, then whatever a scan finds. Click to connect, disconnect or pair.
// Opening it scans for 20 s; "Scan" scans again. Connecting trusts the device
// (so it reconnects by itself later); a failed attempt offers Retry and Forget.
Item {
    id: win

    property bool here: false

    implicitWidth: 360
    implicitHeight: col.implicitHeight + 32

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: {
        if (!adapter)
            return [];
        return adapter.devices.values.filter(d => d.paired || d.connected || (d.name && d.name !== d.address.replace(/:/g, "-"))).sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name));
    }

    onHereChanged: {
        if (here) {
            list.currentIndex = -1;
            scan();
        } else if (adapter?.discovering)
            adapter.discovering = false;
    }

    function iconFor(d) {
        const i = d.icon || "";
        if (/headset|headphone|audio-card/.test(i))
            return Theme.icon.headphones;
        if (/phone/.test(i))
            return Theme.icon.mobile;
        if (/mouse/.test(i))
            return Theme.icon.mouse;
        if (/keyboard/.test(i))
            return Theme.icon.keyboard;
        if (/gaming|joystick/.test(i))
            return Theme.icon.gamepad;
        if (/computer|laptop/.test(i))
            return Theme.icon.laptop;
        if (/video|display|tv/.test(i))
            return Theme.icon.tv;
        return Theme.icon.bluetooth;
    }

    // Addresses whose last connection attempt failed.
    property var failed: ({})
    property var trying: ({})

    function mark(map, d, on) {
        const m = Object.assign({}, map);
        if (on)
            m[d.address] = true;
        else
            delete m[d.address];
        return m;
    }

    function scan() {
        if (!adapter?.enabled)
            return;
        adapter.discovering = true;
        scanStop.restart();
    }

    Timer {
        id: scanStop

        interval: 20000
        onTriggered: if (win.adapter?.discovering)
            win.adapter.discovering = false
    }

    function activate(d) {
        failed = mark(failed, d, false);
        if (d.connected)
            return d.disconnect();
        // Scanning while connecting slows the connection down.
        if (adapter?.discovering)
            adapter.discovering = false;
        trying = mark(trying, d, true);
        d.trusted = true;
        if (d.paired)
            d.connect();
        else
            d.pair();
    }

    function forget(d) {
        failed = mark(failed, d, false);
        d.forget();
        scan();
    }

    function fail(d) {
        trying = mark(trying, d, false);
        failed = mark(failed, d, true);
        Sfx.play("error");
    }

    // Watches the adapter's own device model, not win.devices: that array is
    // rebuilt whenever any device's paired/connected state changes, which
    // recreated these watchers mid-attempt so they could miss the change.
    Instantiator {
        model: win.adapter?.devices ?? []

        delegate: Connections {
            required property var modelData

            target: modelData

            // A pairing we started connects as soon as it completes.
            function onPairedChanged() {
                const d = modelData;
                if (win.trying[d.address] && d.paired && !d.connected)
                    d.connect();
            }

            // Pairing that ends without the device paired failed.
            function onPairingChanged() {
                const d = modelData;
                if (win.trying[d.address] && !d.pairing && !d.paired)
                    win.fail(d);
            }

            // An attempt that falls back to disconnected without connecting failed.
            function onStateChanged() {
                const d = modelData;
                if (!win.trying[d.address] || d.pairing)
                    return;
                if (d.connected)
                    win.trying = win.mark(win.trying, d, false);
                else if (d.state === BluetoothDeviceState.Disconnected && d.paired)
                    win.fail(d);
            }
        }
    }

    // Scan once the adapter has actually powered on; asking straight after
    // switching it on fails with "Resource Not Ready".
    Connections {
        target: win.adapter

        function onEnabledChanged() {
            if (win.here && win.adapter.enabled)
                win.scan();
        }
    }

    ColumnLayout {
id: col

        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                width: 40
                height: 40
                radius: 20
                color: win.adapter?.enabled ? Theme.accent : Theme.surface2

                Glyph {
                    anchors.centerIn: parent
                    size: 17
                    text: Theme.icon.bluetooth
                    color: win.adapter?.enabled ? Theme.accentInk : Theme.sub
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Label {
                    text: "Bluetooth"
                    size: Theme.textTitle
                    bold: true
                }

                Label {
                    Layout.fillWidth: true
                    text: !win.adapter ? "No adapter" : !win.adapter.enabled ? "Off" : win.adapter.discovering ? "Scanning · " + win.adapter.name : win.adapter.name
                    size: Theme.textSmall
                    color: Theme.sub
                }
            }

            Switch {
                checked: win.adapter?.enabled ?? false
                onToggled: on => {
                    if (!win.adapter)
                        return;
                    win.adapter.enabled = on;
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: win.adapter?.enabled ?? false

            Label {
                Layout.fillWidth: true
                text: "DEVICES"
                size: Theme.textSmall
                bold: true
                color: Theme.accent
                font.letterSpacing: 1.2
            }

            // Scan: a spinning icon while it looks.
            Rectangle {
                id: scanBtn

                Layout.alignment: Qt.AlignVCenter
                implicitWidth: scanRow.implicitWidth + 20
                implicitHeight: 26
                radius: 13
                color: scanArea.containsMouse ? Theme.surface3 : Theme.surface2

                Row {
                    id: scanRow

                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        size: 15
                        text: "refresh"
                        color: Theme.accent

                        RotationAnimator on rotation {
                            running: win.adapter?.discovering ?? false
                            from: 0
                            to: 360
                            duration: 1100
                            loops: Animation.Infinite
                            onRunningChanged: if (!running)
                                parent.rotation = 0
                        }
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.adapter?.discovering ? "Scanning" : "Scan"
                        size: Theme.textSmall
                        bold: true
                        color: Theme.fg
                    }
                }

                MouseArea {
                    id: scanArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Sfx.play("click");
                        win.scan();
                    }
                }
            }
        }

        SoundList {
            id: list

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 330)
            visible: win.adapter?.enabled ?? false
            focus: true
            spacing: 2
            model: win.devices

            Keys.onReturnPressed: if (currentIndex >= 0)
                win.activate(win.devices[currentIndex])

            delegate: ListRow {
                id: devRow

                required property var modelData
                required property int index
                readonly property var d: modelData
                readonly property bool working: d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting || d.pairing
                readonly property bool broken: win.failed[d.address] ?? false

                width: list.width
                icon: win.iconFor(d)
                title: d.name || d.address
                subtitle: broken ? "Couldn't connect" : d.pairing ? "Pairing…" : d.state === BluetoothDeviceState.Connecting ? "Connecting…" : d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…" : d.connected ? "Connected" + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "") : d.paired ? "Paired" : "Tap to pair"
                active: d.connected
                busy: working
                selected: list.currentIndex === index
                trailing: d.connected ? Theme.icon.check : ""
                trailingColor: Theme.accent
                extraHeight: broken ? 50 : 0
                onClicked: win.activate(d)

                // After a failure: try again, or forget it to pair afresh (put the
                // device in pairing mode first).
                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 6
                    anchors.bottomMargin: 8
                    spacing: 8
                    visible: devRow.broken

                    Label {
                        Layout.fillWidth: true
                        text: "Pair again if it keeps failing"
                        size: Theme.textSmall
                        color: Theme.sub
                        wrapMode: Text.WordWrap
                    }

                    PillButton {
                        text: "Forget"
                        onClicked: win.forget(devRow.d)
                    }

                    PillButton {
                        text: "Retry"
                        primary: true
                        onClicked: win.activate(devRow.d)
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            visible: (win.adapter?.enabled ?? false) && win.devices.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: "Looking for devices…"
            color: Theme.sub
            size: Theme.textSmall
        }
    }
}
