pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default speaker and microphone through PipeWire.
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    // With no microphone, PipeWire falls back to the speaker here: that is no mic.
    readonly property var source: Pipewire.defaultAudioSource && !Pipewire.defaultAudioSource.isSink ? Pipewire.defaultAudioSource : null
    readonly property bool hasMic: source !== null
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property bool micMuted: source?.audio?.muted ?? false

    function setVolume(v) {
        if (sink?.audio) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0, Math.min(1, v));
        }
    }

    function setMicVolume(v) {
        if (source?.audio) {
            source.audio.muted = false;
            source.audio.volume = Math.max(0, Math.min(1, v));
        }
    }

    function toggleMute() {
        if (sink?.audio)
            sink.audio.muted = !sink.audio.muted;
    }

    function toggleMicMute() {
        if (source?.audio)
            source.audio.muted = !source.audio.muted;
    }

    function volumeIcon(v, m) {
        if (m || v <= 0.001)
            return Theme.icon.volumeMute;
        return v < 0.34 ? Theme.icon.volumeOff : v < 0.67 ? Theme.icon.volumeLow : Theme.icon.volumeHigh;
    }

    // Bind the default nodes so their volume and mute state stay live.
    PwObjectTracker {
        objects: [root.sink, root.source]
    }
}
