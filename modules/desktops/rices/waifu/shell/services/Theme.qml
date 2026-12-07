pragma Singleton

import QtQuick
import Quickshell

// One palette for every panel: GitHub-dark night with the wallpaper's sakura pink.
// Each layer (panel, surface, surface2, surface3) is a clear step lighter than the
// one below, and text is bright enough to read over the frosted wallpaper.
Singleton {
    readonly property color bg: "#090c11"
    readonly property color panel: Qt.rgba(14 / 255, 18 / 255, 25 / 255, 0.94)
    readonly property color surface: "#1a212c"
    readonly property color surface2: "#242d3a"
    readonly property color surface3: "#313c4b"
    readonly property color line: "#3b4555"
    readonly property color fg: "#f0f4f8"
    readonly property color sub: "#a3adba"
    readonly property color dim: "#6b7685"
    readonly property color accent: "#f4a8df"
    readonly property color accentDeep: "#d36fb8"
    readonly property color accentInk: "#2b1026"
    readonly property color lavender: "#c3b3ff"
    readonly property color peach: "#ffc3a0"
    readonly property color mint: "#8ce0c4"
    readonly property color urgent: "#ff7a8e"

    // The bar, after quickshell-dots: a solid night strip with pills one step up.
    // Workspace dots use greys tinted towards the accent.
    readonly property color barBg: "#0d1117"
    readonly property color barPill: "#161c24"
    readonly property color barIcon: "#e6edf3"
    readonly property color tintSubtext: "#8f7d88"
    readonly property color tintMuted: "#3d343a"

    readonly property string font: "Maple Mono NF"

    // Type scale: one font everywhere, and only these sizes (px). Body text is
    // 14 px, the same as the 10.5 pt the rest of the system uses.
    readonly property int textSmall: 12
    readonly property int textBody: 14
    readonly property int textTitle: 16
    readonly property int textHeading: 20
    readonly property int textDisplay: 28
    readonly property int textHero: 36
    // Material Symbols Rounded (variable): the bar's icons, drawn centred in a
    // square, so they line up without nudging. The Nix wrapper points at the file.
    readonly property string iconFont: iconLoader.status === FontLoader.Ready ? iconLoader.name : "Material Symbols Rounded"

    FontLoader {
        id: iconLoader

        source: Quickshell.env("WAIFU_ICON_FONT") ? "file://" + Quickshell.env("WAIFU_ICON_FONT") : ""
    }
    readonly property int radius: 20
    readonly property int radiusSmall: 14

    // Font Awesome glyphs from the Nerd Font (nf-fa-*): rounder than the Material set.
    readonly property var icon: ({
            wifi: "",
            ethernet: "",
            bluetooth: "",
            volumeHigh: "",
            volumeLow: "",
            volumeOff: "",
            volumeMute: "",
            mic: "",
            micOff: "",
            sun: "",
            moon: "",
            bell: "",
            bellOff: "",
            lock: "",
            power: "",
            logout: "",
            reboot: "",
            gear: "",
            search: "",
            image: "",
            images: "",
            music: "",
            play: "",
            pause: "",
            next: "",
            prev: "",
            shuffle: "",
            repeat: "",
            chevron: "",
            check: "",
            close: "",
            trash: "",
            keyboard: "",
            gauge: "",
            leaf: "",
            bolt: "",
            wand: "",
            chart: "",
            lyrics: "",
            sparkle: "",
            sliders: "",
            palette: "",
            headphones: "",
            mobile: "",
            laptop: "",
            mouse: "",
            gamepad: "",
            tv: "",
            circle: "",
            ring: "",
            heart: "",
            star: "",
            plug: "",
            shield: "",
            folder: "",
            film: "",
            clock: "",
            rotate: "",
            windows: "",
            capsOn: "",
            feather: "",
            clipboard: "\uf0ea",
            refresh: "",
            dice: ""
        })

    // Accepts colours or "#rrggbb" strings.
    function col(c) {
        return typeof c === "string" ? Qt.color(c) : c;
    }

    function alpha(c, a) {
        c = col(c);
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    function mix(a, b, t) {
        a = col(a);
        b = col(b);
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }
}
