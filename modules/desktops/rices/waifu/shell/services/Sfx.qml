pragma Singleton

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io

// Interface sounds (Kenney, CC0), preloaded so they start without a gap.
Singleton {
    id: root

    readonly property list<string> names: ["hover", "step", "click", "select", "toggleOn", "toggleOff", "open", "close", "popOpen", "popClose", "osd", "osdOn", "osdOff", "notify", "urgent", "error", "slide", "confirm"]
    property var effects: ({})
    property var last: ({})

    function play(name) {
        if (!Settings.data.sfx)
            return;
        const e = effects[name];
        if (!e)
            return;
        // Rapid repeats (scrolling, holding an arrow key) retrigger instead of piling up.
        const now = Date.now();
        if (now - (last[name] ?? 0) < 28)
            return;
        last[name] = now;
        e.stop();
        e.play();
    }

    Instantiator {
        model: root.names

        delegate: SoundEffect {
            required property string modelData

            source: "file://" + Quickshell.shellDir + "/sounds/" + modelData + ".wav"
            volume: Settings.data.sfxVolume
        }

        onObjectAdded: (index, object) => {
            const e = Object.assign({}, root.effects);
            e[object.modelData] = object;
            root.effects = e;
        }
    }

    // `waifu-shell ipc call sfx play step`, for keybinds and scripts.
    IpcHandler {
        target: "sfx"

        function play(name: string): void {
            root.play(name);
        }
    }
}
