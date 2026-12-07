pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Audio spectrum from cava, sampled only while something plays.
// values: 0..1 per band; level: loudness; bass: low-end envelope;
// kick: jumps on a beat and drains, for effects that punch.
Singleton {
    id: root

    readonly property int bars: 48
    readonly property bool wanted: Settings.data.barVisualizer || Settings.data.desktopVisualizer || Settings.data.beatWallpaper
    readonly property bool active: wanted && Players.anyPlaying
    property list<real> values: Array(bars).fill(0)
    property real level: 0
    property real bass: 0
    property real kick: 0
    property real bassAvg: 0
    // Seconds of music heard, for shaders that drift with time.
    property real clock: 0

    Process {
        running: root.active
        command: ["cava", "-p", Quickshell.shellDir + "/cava.conf"]

        stdout: SplitParser {
            onRead: line => root.feed(line)
        }
    }

    function feed(line) {
        const raw = line.split(";");
        if (raw.length < root.bars)
            return;
        const gain = Settings.data.fxIntensity;
        const prev = values;
        const v = new Array(bars);
        let sum = 0, low = 0;
        const lowN = 6;
        for (let i = 0; i < bars; i++) {
            const x = Math.min(1, Number(raw[i]) / 100 * gain);
            const p = prev[i] ?? 0;
            // Instant attack, short release: hits land on the frame they happen.
            v[i] = x > p ? x : p * 0.78 + x * 0.22;
            sum += v[i];
            if (i < lowN)
                low += v[i];
        }
        values = v;
        level = level * 0.7 + sum / bars * 0.3;
        low /= lowN;
        bass = low > bass ? bass + (low - bass) * 0.65 : bass * 0.9 + low * 0.1;
        // A kick is the low end jumping well above its recent average.
        const hit = Math.max(0, low - bassAvg - 0.1) * 2.6;
        kick = Math.min(1, Math.max(kick * 0.86, hit));
        bassAvg = bassAvg * 0.94 + low * 0.06;
        clock += 1 / 60;
    }

    // When the music stops, everything sinks back to rest instead of freezing.
    FrameAnimation {
        running: !root.active && (root.level > 0.002 || root.kick > 0.002 || root.bass > 0.002)
        onTriggered: {
            const f = Math.pow(0.03, frameTime / 0.5);
            root.values = root.values.map(x => x * f);
            root.level *= f;
            root.bass *= f;
            root.kick *= f;
            root.bassAvg *= f;
            if (root.level < 0.003 && root.bass < 0.003 && root.kick < 0.003) {
                root.values = Array(root.bars).fill(0);
                root.level = root.bass = root.kick = root.bassAvg = 0;
            }
        }
    }

    // Averages the spectrum down to n bands, for small widgets.
    function bands(n) {
        const step = bars / n, out = [];
        for (let i = 0; i < n; i++) {
            const a = Math.floor(i * step), b = Math.max(a + 1, Math.floor((i + 1) * step));
            let s = 0;
            for (let j = a; j < b; j++)
                s += values[j];
            out.push(s / (b - a));
        }
        return out;
    }
}
