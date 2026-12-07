//@ pragma UseQApplication
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QS_NO_RELOAD_POPUP=1

import QtQuick
import Quickshell
import qs.services
import qs.modules.notifications
import qs.modules.power
import qs.modules.osd
import qs.modules.launcher
import qs.modules.wallpaper
import qs.modules.settings
import qs.modules.overview
import qs.modules.music
import qs.modules.bar

ShellRoot {
    // Services that work on their own, without a panel asking for them.
    Component.onCompleted: {
        Hypr.gameMode;
        Idle.caffeine;
        Alerts.ready;
    }

    // A bar on every monitor.
    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData

            screen: modelData
        }
    }

    Wallpaper {}
    DesktopVisualizer {}
    DesktopLyrics {}
    Toasts {}
    Center {}
    PowerMenu {}
    Osd {}
    Launcher {}
    Launcher {
        mode: "clipboard"
    }
    Launcher {
        mode: "keys"
    }
    Picker {}
    SettingsWindow {}
    Overview {}
}
