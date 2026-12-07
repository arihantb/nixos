pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Everything the user can change, kept in ~/.local/state/waifu-shell/settings.json.
// Writes go straight back to the file; edits made by hand are picked up live.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/waifu-shell"
    // Wallpapers that ship with the rice (set by the Nix wrapper), next to the user's own.
    readonly property string bundledWallpapers: Quickshell.env("WAIFU_WALLPAPERS") || Quickshell.shellDir + "/wallpapers"
    readonly property string defaultWallpaper: Quickshell.env("WAIFU_DEFAULT_WALLPAPER") || ""
    readonly property alias data: adapter

    FileView {
        id: file

        path: root.stateDir + "/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: adapter

            // Wallpaper
            property string wallpaper: ""
            property string wallpaperDir: root.home + "/Pictures/Wallpapers"
            property string transition: "circle"
            property real transitionDuration: 1.2
            property bool transitionFromCursor: true
            property int slideshowMinutes: 0

            // Interface sounds
            property bool sfx: true
            property real sfxVolume: 0.55

            // Music effects
            property bool barVisualizer: true
            property bool desktopVisualizer: true
            property string visualizerStyle: "bars"
            property bool beatWallpaper: true
            property bool lyrics: true
            property real fxIntensity: 1.0

            // Quick toggles
            property bool dnd: false
            property bool nightLight: false
            property int nightTemperature: 4200

            // Appearance (applied live by Hypr.qml; these match the Nix config)
            property int gapsIn: 5
            property int gapsOut: 14
            property int borderSize: 2
            property int rounding: 12
            property real inactiveOpacity: 0.95
            property bool blur: true
            property bool shadows: true
            property bool animations: true
            property real animSpeed: 1.0
            property string windowAnim: "popin 87%"
            property string workspaceAnim: "slidefade 15%"

            // Input
            property int repeatRate: 50
            property int repeatDelay: 300
            property real pointerSpeed: 0
            property bool naturalScroll: true
            property bool tapToClick: true
            property bool disableWhileTyping: true
            property int cursorSize: 32

            // Display: monitor name -> "WxH@Hz,position,scale", kept once confirmed
            property var monitors: ({})

            // Power
            property bool batterySaver: true
            property int idleLockMinutes: 15
            property int idleScreenMinutes: 20
            property int idleSuspendMinutes: 0
            property bool suspendOnCharger: false
            property int batteryWarn: 15

            // Launcher: currency answers go to this one (the locale's when empty)
            property string currencyBase: ""
        }
    }
}
