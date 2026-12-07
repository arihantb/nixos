pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Synced lyrics for the playing track from lrclib.net (free, no account).
// index: the line being sung; progress: how far through it (0..1), for the karaoke fill.
Singleton {
    id: root

    readonly property bool enabled: Settings.data.lyrics
    readonly property var player: Players.active
    readonly property string key: player ? player.trackArtist + "\u0001" + player.trackTitle : ""
    property string loadedKey: ""
    property var lines: []
    property string status: "idle" // idle, loading, ok, none
    readonly property real position: player?.position ?? 0
    readonly property int index: {
        let i = -1;
        for (let j = 0; j < lines.length; j++) {
            if (lines[j].t <= position + 0.15)
                i = j;
            else
                break;
        }
        return i;
    }
    readonly property string current: index >= 0 ? lines[index].text : ""
    readonly property string previous: index >= 1 ? lines[index - 1].text : ""
    readonly property string next: index + 1 < lines.length ? lines[index + 1].text : ""
    readonly property real progress: {
        if (index < 0)
            return 0;
        const start = lines[index].t;
        const end = index + 1 < lines.length ? lines[index + 1].t : start + 5;
        // Sing a line over at most 85% of its gap, so long pauses do not drag the fill.
        const span = Math.max(0.4, Math.min((end - start) * 0.85, 0.35 * lines[index].text.length + 0.6));
        return Math.max(0, Math.min(1, (position - start) / span));
    }

    onKeyChanged: fetchTimer.restart()
    onEnabledChanged: fetchTimer.restart()

    // Wait for the metadata to settle (players send title and artist separately).
    Timer {
        id: fetchTimer

        interval: 600
        onTriggered: {
            if (!root.enabled || !root.player || !root.player.trackTitle || root.key === root.loadedKey)
                return;
            root.loadedKey = root.key;
            root.lines = [];
            root.status = "loading";
            const p = root.player;
            const args = ["curl", "-sfG", "--max-time", "8", "-A", "waifu-shell/1.0", "https://lrclib.net/api/get", "--data-urlencode", "track_name=" + p.trackTitle, "--data-urlencode", "artist_name=" + p.trackArtist];
            if (p.trackAlbum)
                args.push("--data-urlencode", "album_name=" + p.trackAlbum);
            if (p.lengthSupported && p.length > 0)
                args.push("--data-urlencode", "duration=" + Math.round(p.length));
            fetch.command = args;
            fetch.running = true;
        }
    }

    Process {
        id: fetch

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.lines = root.parse(r.syncedLyrics || "");
                } catch (e) {
                    root.lines = [];
                }
                root.status = root.lines.length ? "ok" : "none";
            }
        }
    }

    // `waifu-shell ipc call lyrics state` to see what was found.
    IpcHandler {
        target: "lyrics"

        function state(): string {
            return JSON.stringify({
                status: root.status,
                lines: root.lines.length,
                index: root.index,
                position: root.position,
                current: root.current,
                command: fetch.command
            });
        }

        function reload(): void {
            root.loadedKey = "";
            fetchTimer.restart();
        }
    }

    function parse(lrc) {
        const out = [];
        for (const raw of lrc.split("\n")) {
            // QML's JavaScript has no matchAll: walk the time tags with exec.
            const re = /\[(\d+):(\d+(?:\.\d+)?)\]/g;
            const text = raw.replace(/\[[^\]]*\]/g, "").replace(/<[^>]*>/g, "").trim();
            let m;
            while ((m = re.exec(raw)) !== null)
                out.push({
                    t: Number(m[1]) * 60 + Number(m[2]),
                    text: text || "♪"
                });
        }
        return out.sort((a, b) => a.t - b.t);
    }
}
