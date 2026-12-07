pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The media player to show: the one picked by hand, else whichever plays,
// else Spotify, else the first one around.
Singleton {
    id: root

    readonly property var list: Mpris.players.values
    property var picked: null
    readonly property var active: {
        if (picked && list.includes(picked))
            return picked;
        return list.find(p => p.isPlaying) ?? list.find(p => /spotify/i.test(p.identity)) ?? list[0] ?? null;
    }
    readonly property bool playing: active?.isPlaying ?? false
    readonly property bool anyPlaying: list.some(p => p.isPlaying)
    readonly property string title: active?.trackTitle || ""
    readonly property string artist: active?.trackArtist || ""
    readonly property string art: active?.trackArtUrl || ""

    // MPRIS only reports position on seeks; ask for it while playing.
    Timer {
        running: root.playing
        interval: 200
        repeat: true
        onTriggered: root.active.positionChanged()
    }

    function fmt(s) {
        s = Math.max(0, Math.floor(s || 0));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
}
