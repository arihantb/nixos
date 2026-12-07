pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Wallpapers: the bundled ones plus ~/Pictures/Wallpapers. The background layer
// draws the current one and runs the transition shader when it changes.
Singleton {
    id: root

    readonly property string current: Settings.data.wallpaper || Settings.defaultWallpaper
    readonly property string name: {
        const f = current.split("/").pop();
        return f.replace(/\.[^.]+$/, "").replace(/^[a-z0-9]{32}-/, "") || "Wallpaper";
    }
    readonly property var list: {
        const out = [];
        for (const m of [bundled, user])
            for (let i = 0; i < m.count; i++)
                out.push(m.get(i, "filePath"));
        return out;
    }
    // Where the next transition starts, in 0..1 screen coordinates.
    property point origin: Qt.point(0.5, 0.5)
    // Effects in the transition list; "random" picks one each time.
    readonly property var transitions: [
        { id: "circle", label: "Circle", icon: Theme.icon.ring },
        { id: "heart", label: "Heart", icon: Theme.icon.heart },
        { id: "fade", label: "Fade", icon: Theme.icon.feather },
        { id: "slide", label: "Slide", icon: Theme.icon.chevron },
        { id: "wipe", label: "Wipe", icon: Theme.icon.wand },
        { id: "pixels", label: "Pixels", icon: Theme.icon.gamepad },
        { id: "blinds", label: "Blinds", icon: Theme.icon.sliders },
        { id: "ripple", label: "Ripple", icon: Theme.icon.circle },
        { id: "swirl", label: "Swirl", icon: Theme.icon.rotate },
        { id: "burn", label: "Burn", icon: Theme.icon.bolt },
        { id: "honeycomb", label: "Honeycomb", icon: Theme.icon.shield },
        { id: "glitch", label: "Glitch", icon: Theme.icon.tv },
        { id: "zoom", label: "Dream", icon: Theme.icon.star },
        { id: "sakura", label: "Sakura", icon: Theme.icon.leaf },
        { id: "random", label: "Random", icon: Theme.icon.dice }
    ]
    readonly property var modes: ({
            circle: 0,
            heart: 1,
            fade: 2,
            slide: 3,
            wipe: 4,
            pixels: 5,
            blinds: 6,
            ripple: 7,
            swirl: 8,
            burn: 9,
            honeycomb: 10,
            glitch: 11,
            zoom: 12,
            sakura: 13
        })

    function modeFor(id) {
        if (id === "random") {
            const keys = Object.keys(modes);
            return modes[keys[Math.floor(Math.random() * keys.length)]];
        }
        return modes[id] ?? 0;
    }

    // Applies a wallpaper; the transition starts at the cursor when asked to.
    function set(path, fromCursor) {
        if (!path || path === current)
            return;
        if (fromCursor ?? Settings.data.transitionFromCursor)
            cursorProc.running = true;
        else
            origin = Qt.point(0.5, 0.5);
        pending = path;
        if (!cursorProc.running)
            commit();
    }

    property string pending: ""

    function commit() {
        Settings.data.wallpaper = pending;
        Sfx.play("confirm");
    }

    function random() {
        const others = list.filter(p => p !== current);
        if (others.length)
            set(others[Math.floor(Math.random() * others.length)]);
    }

    function step(d) {
        if (!list.length)
            return;
        const i = list.indexOf(current);
        set(list[(i + d + list.length) % list.length]);
    }

    Process {
        id: cursorProc

        command: ["hyprctl", "cursorpos", "-j"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const c = JSON.parse(text);
                    const m = Hyprland.focusedMonitor;
                    root.origin = Qt.point((c.x - (m?.x ?? 0)) / (m?.width ?? 1920), (c.y - (m?.y ?? 0)) / (m?.height ?? 1080));
                } catch (e) {
                    root.origin = Qt.point(0.5, 0.5);
                }
                root.commit();
            }
        }
    }

    // hyprlock and other tools read the current wallpaper through this link.
    // waifu-depth then prepares the lock screen for it: the plain version at
    // once, the depth-effect one (subject over the clock) in the background.
    onCurrentChanged: linkProc.running = true

    Process {
        id: linkProc

        running: true
        command: ["sh", "-c", 'mkdir -p "$1" && ln -sfn "$2" "$1/wallpaper" && { setsid waifu-depth "$2" >/dev/null 2>&1 & }', "sh", Settings.stateDir, root.current]
    }

    Timer {
        running: Settings.data.slideshowMinutes > 0
        interval: Math.max(1, Settings.data.slideshowMinutes) * 60000
        repeat: true
        onTriggered: root.random()
    }

    FolderListModel {
        id: bundled

        folder: "file://" + Settings.bundledWallpapers
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
        showDirs: false
    }

    FolderListModel {
        id: user

        folder: "file://" + Settings.data.wallpaperDir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.PNG"]
        showDirs: false
        sortField: FolderListModel.Time
    }

    IpcHandler {
        target: "wallpaper"

        function set(path: string): void {
            root.set(path, false);
        }

        function random(): void {
            root.random();
        }

        function next(): void {
            root.step(1);
        }

        function previous(): void {
            root.step(-1);
        }
    }
}
