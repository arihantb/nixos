import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

// Settings → Network: this machine's addresses, an internet speed test
// (Cloudflare's speed endpoints through curl, nothing to install) and the
// VPNs: NetworkManager's VPN / WireGuard connections and Tailscale.
ColumnLayout {
    id: root

    property string localIp: ""
    property string publicIp: ""
    property var vpns: []
    property string tailscale: ""
    property string speedState: ""
    property real down: -1
    property real up: -1
    property real ping: -1

    spacing: 10

    Component.onCompleted: {
        ipQuery.running = true;
        vpnQuery.running = true;
        tsQuery.running = true;
    }

    Process {
        id: ipQuery

        command: ["sh", "-c", "ip -4 route get 1.1.1.1 2>/dev/null | grep -o 'src [0-9.]*' | cut -d' ' -f2"]
        stdout: StdioCollector {
            onStreamFinished: root.localIp = text.trim()
        }
    }

    Process {
        id: publicQuery

        command: ["curl", "-s", "--max-time", "6", "https://api.ipify.org"]
        stdout: StdioCollector {
            onStreamFinished: root.publicIp = text.trim() || "unreachable"
        }
    }

    // NAME:TYPE:DEVICE for every VPN-ish connection; DEVICE is set when it is up.
    Process {
        id: vpnQuery

        command: ["nmcli", "-t", "-f", "NAME,TYPE,DEVICE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.vpns = text.split("\n").filter(l => /:(vpn|wireguard):/.test(l)).map(l => {
                    const f = l.split(":");
                    return { name: f[0], type: f[1], up: f[2] !== "" };
                })
        }
    }

    Process {
        id: tsQuery

        command: ["sh", "-c", "command -v tailscale >/dev/null && tailscale status --json 2>/dev/null | grep -o '\"BackendState\": *\"[A-Za-z]*\"' | head -1 | grep -o '[A-Za-z]*\"$' | tr -d '\"'"]
        stdout: StdioCollector {
            onStreamFinished: root.tailscale = text.trim()
        }
    }

    Timer {
        id: requery

        interval: 1500
        onTriggered: {
            vpnQuery.running = true;
            tsQuery.running = true;
        }
    }

    // Latency, then 25 MB down, then 10 MB up; curl reports bytes per second.
    Process {
        id: speed

        command: ["sh", "-c", `
            curl -s -o /dev/null --max-time 5 -w 'ping %{time_connect}\\n' https://speed.cloudflare.com/__down?bytes=0
            curl -s -o /dev/null --max-time 20 -w 'down %{speed_download}\\n' 'https://speed.cloudflare.com/__down?bytes=25000000'
            head -c 10000000 /dev/zero | curl -s -o /dev/null --max-time 20 -w 'up %{speed_upload}\\n' --data-binary @- https://speed.cloudflare.com/__up
        `]
        stdout: SplitParser {
            onRead: line => {
                const [k, v] = line.trim().split(" ");
                if (k === "ping") {
                    root.ping = Number(v) * 1000;
                    root.speedState = "Downloading…";
                } else if (k === "down") {
                    root.down = Number(v) * 8 / 1e6;
                    root.speedState = "Uploading…";
                } else if (k === "up") {
                    root.up = Number(v) * 8 / 1e6;
                }
            }
        }
        onExited: root.speedState = root.down > 0 ? "done" : "failed"
    }

    SectionTitle {
        title: "This computer"
    }

    SettingRow {
        title: "Network"
        note: Net.status

        PillButton {
            icon: Theme.icon.wifi
            text: "Wi-Fi menu"
            onClicked: Panels.show("net")
        }
    }

    SettingRow {
        title: "Local address"
        note: "On your own network"

        Label {
            text: root.localIp || "offline"
            bold: true
            color: root.localIp ? Theme.fg : Theme.sub
        }
    }

    SettingRow {
        title: "Public address"
        note: "What websites see; asked from ipify.org only when you click"

        PillButton {
            text: root.publicIp || "Show"
            onClicked: {
                root.publicIp = "…";
                publicQuery.running = true;
            }
        }
    }

    SectionTitle {
        Layout.topMargin: 10
        title: "Speed test"
        note: "Downloads 25 MB from and sends 10 MB to Cloudflare's speed test."
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Repeater {
            model: [
                { label: "Ping", value: root.ping, unit: "ms" },
                { label: "Download", value: root.down, unit: "Mbit/s" },
                { label: "Upload", value: root.up, unit: "Mbit/s" }
            ]

            Rectangle {
                required property var modelData

                Layout.fillWidth: true
                Layout.preferredHeight: 74
                radius: 16
                color: Theme.surface2

                Column {
                    anchors.centerIn: parent
                    spacing: 2

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.value < 0 ? "—" : modelData.value < 10 ? modelData.value.toFixed(1) : Math.round(modelData.value)
                        size: Theme.textHeading
                        bold: true
                        color: Theme.accent
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label + " · " + modelData.unit
                        size: Theme.textSmall
                        color: Theme.sub
                    }
                }
            }
        }
    }

    RowLayout {
        spacing: 10

        PillButton {
            primary: true
            icon: Theme.icon.gauge
            text: speed.running ? root.speedState : "Run test"
            onClicked: {
                if (speed.running)
                    return;
                root.ping = root.down = root.up = -1;
                root.speedState = "Connecting…";
                speed.running = true;
            }
        }

        Label {
            visible: root.speedState === "failed"
            text: "Couldn't reach Cloudflare"
            color: Theme.urgent
        }
    }

    SectionTitle {
        Layout.topMargin: 10
        title: "VPN"
        note: root.vpns.length || root.tailscale ? "" : "No VPN connections yet. Import one with nmcli or the Network settings."
    }

    SettingRow {
        visible: root.tailscale !== ""
        title: "Tailscale"
        note: root.tailscale === "Running" ? "Connected" : root.tailscale === "NeedsLogin" ? "Not signed in: run `sudo tailscale up` once" : root.tailscale

        Switch {
            visible: root.tailscale === "Running" || root.tailscale === "Stopped"
            checked: root.tailscale === "Running"
            onToggled: on => {
                Quickshell.execDetached(["tailscale", on ? "up" : "down"]);
                requery.restart();
            }
        }
    }

    Repeater {
        model: root.vpns

        SettingRow {
            required property var modelData

            title: modelData.name
            note: (modelData.type === "wireguard" ? "WireGuard" : "VPN") + (modelData.up ? " · connected" : "")

            Switch {
                checked: modelData.up
                onToggled: on => {
                    Quickshell.execDetached(["nmcli", "connection", on ? "up" : "down", modelData.name]);
                    requery.restart();
                }
            }
        }
    }
}
