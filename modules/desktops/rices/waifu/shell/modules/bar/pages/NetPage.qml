import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.services

// Wi-Fi page of the bar's drop-down: the radio switch, the networks in range, and a
// password field that slides open under a secured network.
Item {
    id: win

    property bool here: false

    implicitWidth: 360
    implicitHeight: col.implicitHeight + 32

    property string expanded: ""

    onHereChanged: {
        expanded = "";
        if (Net.wifi)
            Net.wifi.scannerEnabled = here;
        if (here)
            list.currentIndex = -1;
    }

    function activate(n) {
        if (n.connected)
            expanded = expanded === n.name ? "" : n.name;
        else if (n.known || !Net.secured(n)) {
            expanded = "";
            Net.connectTo(n);
        } else
            expanded = expanded === n.name ? "" : n.name;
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
                color: Net.wifiEnabled ? Theme.accent : Theme.surface2

                Glyph {
                    anchors.centerIn: parent
                    size: 17
                    text: Theme.icon.wifi
                    color: Net.wifiEnabled ? Theme.accentInk : Theme.sub
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Label {
                    text: "Wi-Fi"
                    size: Theme.textTitle
                    bold: true
                }

                Label {
                    Layout.fillWidth: true
                    text: Net.status
                    size: Theme.textSmall
                    color: Theme.sub
                }
            }

            Switch {
                checked: Net.wifiEnabled
                onToggled: on => Net.setWifi(on)
            }
        }

        // Wired link, when there is one
        ListRow {
            Layout.fillWidth: true
            visible: Net.wired !== null
            icon: Theme.icon.ethernet
            title: "Ethernet"
            subtitle: Net.wiredUp ? "Connected" : "Cable unplugged"
            active: Net.wiredUp
            trailing: Net.wiredUp ? Theme.icon.check : ""
            trailingColor: Theme.accent
        }

        RowLayout {
            Layout.fillWidth: true
            visible: Net.wifiEnabled

            Label {
                Layout.fillWidth: true
                text: "NETWORKS"
                size: Theme.textSmall
                bold: true
                color: Theme.accent
                font.letterSpacing: 1.2
            }

            Label {
                text: Net.networks.length + " in range"
                size: Theme.textSmall
                color: Theme.sub
            }
        }

        SoundList {
            id: list

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 330)
            visible: Net.wifiEnabled
            focus: true
            spacing: 2
            model: Net.networks

            Keys.onReturnPressed: if (currentIndex >= 0)
                win.activate(Net.networks[currentIndex])

            delegate: ListRow {
                id: rowItem

                required property var modelData
                required property int index
                readonly property var n: modelData
                readonly property bool open: win.expanded === n.name
                readonly property bool joining: Net.pending === n.name && !n.connected

                width: list.width
                icon: Theme.icon.wifi
                iconOpacity: 0.35 + 0.65 * Net.strength(n)
                title: n.name
                subtitle: n.connected ? (Net.pending && Net.pending !== n.name ? "Switching…" : "Connected") : joining || n.stateChanging ? "Connecting…" : n.known ? "Saved" : Net.secured(n) ? "Secured · " + Math.round(Net.strength(n) * 100) + "%" : "Open · " + Math.round(Net.strength(n) * 100) + "%"
                active: n.connected || joining
                busy: joining || n.stateChanging
                selected: list.currentIndex === index
                trailing: n.connected ? Theme.icon.check : Net.secured(n) ? Theme.icon.lock : ""
                trailingColor: n.connected ? Theme.accent : Theme.dim
                extraHeight: open ? 50 : 0
                onClicked: win.activate(n)

                // Disconnect / forget for the connected network,
                // a password field for a new secured one.
                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 6
                    anchors.bottomMargin: 8
                    spacing: 8
                    visible: rowItem.open

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !rowItem.n.connected
                        radius: 12
                        color: Theme.surface
                        border.width: 1
                        border.color: pw.activeFocus ? Theme.accent : Theme.line

                        TextInput {
                            id: pw

                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: Theme.textBody
                            selectionColor: Theme.accent
                            focus: rowItem.open
                            onTextEdited: Sfx.play("hover")
                            onAccepted: connectBtn.clicked(null)
                            Keys.onEscapePressed: win.expanded = ""

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !pw.text
                                text: "Password"
                                color: Theme.dim
                                size: Theme.textBody
                            }
                        }
                    }

                    PillButton {
                        id: connectBtn

                        visible: !rowItem.n.connected
                        text: "Connect"
                        primary: true
                        onClicked: {
                            Net.connectTo(rowItem.n, pw.text);
                            win.expanded = "";
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        visible: rowItem.n.connected
                    }

                    PillButton {
                        visible: rowItem.n.connected
                        text: "Forget"
                        onClicked: {
                            rowItem.n.forget();
                            win.expanded = "";
                        }
                    }

                    PillButton {
                        visible: rowItem.n.connected
                        text: "Disconnect"
                        primary: true
                        onClicked: {
                            rowItem.n.disconnect();
                            win.expanded = "";
                        }
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            visible: Net.wifiEnabled && Net.networks.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: "Looking for networks…"
            color: Theme.sub
            size: Theme.textSmall
        }

        PillButton {
            Layout.fillWidth: true
            text: "Network settings"
            icon: Theme.icon.sliders
            onClicked: {
                Panels.close();
                System.run("kitty --class floating-nmtui -e nmtui");
            }
        }
    }
}
