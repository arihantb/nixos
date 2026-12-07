pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// NetworkManager through Quickshell.Networking: the Wi-Fi radio, the networks
// it sees (strongest first, the connected one on top) and the wired link.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var networks: {
        const all = wifi ? wifi.networks.values.filter(n => n.name) : [];
        // One row per name: the strongest access point of each.
        const best = {};
        for (const n of all)
            if (!best[n.name] || n.signalStrength > best[n.name].signalStrength || n.connected)
                best[n.name] = n;
        // The one being joined first, so a click shows at once; then the connected one.
        return Object.values(best).sort((a, b) => ((b.name === pending) - (a.name === pending)) || (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength));
    }
    readonly property var active: networks.find(n => n.connected) ?? null
    readonly property bool wiredUp: wired?.connected ?? false
    readonly property string status: wiredUp ? "Ethernet" : active ? active.name : wifiEnabled ? "Not connected" : "Off"

    // The network being joined: shown as connecting from the click, not only
    // once NetworkManager reports it (which takes a few seconds).
    property string pending: ""

    function connectTo(n, psk) {
        pending = n.name;
        pendingTimeout.restart();
        if (psk !== undefined)
            n.connectWithPsk(psk);
        else
            n.connect();
    }

    onActiveChanged: if (active && active.name === pending)
        pending = ""

    Timer {
        id: pendingTimeout

        interval: 30000
        onTriggered: root.pending = ""
    }

    // A failed attempt ends the wait at once.
    Instantiator {
        model: root.wifi ? root.wifi.networks : null

        delegate: Connections {
            required property var modelData

            target: modelData

            function onConnectionFailed() {
                if (modelData.name === root.pending)
                    root.pending = "";
            }
        }
    }

    function setWifi(on) {
        Networking.wifiEnabled = on;
    }

    function secured(n) {
        return n.security !== undefined && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Unknown;
    }

    function strength(n) {
        const s = n.signalStrength ?? 0;
        return s > 1 ? s / 100 : s;
    }
}
