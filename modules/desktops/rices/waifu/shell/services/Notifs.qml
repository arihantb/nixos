pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification daemon. Every notification stays in the centre until dismissed;
// new ones also pop up as a toast unless Do Not Disturb is on.
Singleton {
    id: root

    readonly property var list: server.trackedNotifications.values.slice().reverse()
    readonly property int count: list.length
    property var toasts: []
    property var times: ({})

    function dismissAll() {
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
        toasts = [];
    }

    function dropToast(n) {
        toasts = toasts.filter(t => t !== n);
    }

    function timeOf(n) {
        return times[n.id] ?? new Date();
    }

    function icon(n) {
        if (n.image)
            return n.image;
        if (n.appIcon)
            return n.appIcon.startsWith("/") || n.appIcon.includes("://") ? n.appIcon : Quickshell.iconPath(n.appIcon, true);
        const entry = DesktopEntries.byId(n.desktopEntry);
        return entry ? Quickshell.iconPath(entry.icon, true) : "";
    }

    NotificationServer {
        id: server

        keepOnReload: true
        actionsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            const t = Object.assign({}, root.times);
            t[n.id] = new Date();
            root.times = t;
            if (Settings.data.dnd && n.urgency !== NotificationUrgency.Critical)
                return;
            root.toasts = [n, ...root.toasts].slice(0, 4);
            Sfx.play(n.urgency === NotificationUrgency.Critical ? "urgent" : "notify");
        }
    }

    IpcHandler {
        target: "notifications"

        function clear(): void {
            root.dismissAll();
        }

        function toggleDnd(): void {
            Settings.data.dnd = !Settings.data.dnd;
        }
    }
}
