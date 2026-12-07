pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Which panel is open. One at a time: opening one closes the other.
// `waifu-shell ipc call panels toggle <name>` from keybinds and scripts.
Singleton {
    id: root

    // launcher, clipboard, keys, quicksettings, net, bt, volume, battery, calendar,
    // center, media, power, overview, picker, settings
    property string open: ""
    // SUPER+SHIFT+B hides the bar.
    property bool barVisible: true
    // A click outside a panel closes it, and the same click may land on the bar
    // button that toggles it: that toggle must not reopen what just closed.
    property string lastClosed: ""
    property real lastClosedAt: 0

    // The screen panels open on: the one with the focused monitor.
    readonly property var screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    readonly property var modal: ["launcher", "clipboard", "keys", "power", "overview", "picker", "settings"]

    function show(name) {
        if (open === name)
            return;
        Sfx.play(modal.includes(name) ? "open" : "popOpen");
        open = name;
    }

    function close(name) {
        if (name !== undefined && name !== open)
            return;
        if (open === "")
            return;
        Sfx.play(modal.includes(open) ? "close" : "popClose");
        lastClosed = open;
        lastClosedAt = Date.now();
        open = "";
    }

    // Hovering another bar icon while a drop-down is open moves the drop-down
    // there: no open/close sounds, just a soft tick.
    function swap(name) {
        if (open === name || open === "")
            return;
        Sfx.play("hover");
        open = name;
    }

    function toggle(name) {
        if (open === name)
            close();
        else if (lastClosed === name && Date.now() - lastClosedAt < 350)
            return;
        else
            show(name);
    }

    IpcHandler {
        target: "bar"

        function toggle(): void {
            root.barVisible = !root.barVisible;
        }
    }

    IpcHandler {
        target: "panels"

        function toggle(name: string): void {
            root.toggle(name);
        }

        // Not "show": that name is taken by `quickshell ipc show`.
        function open(name: string): void {
            root.show(name);
        }

        function close(): void {
            root.close();
        }
    }
}
