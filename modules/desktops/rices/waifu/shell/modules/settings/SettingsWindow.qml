import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.components
import qs.services

// Settings (Super+,), after quickshell-dots: wallpaper transitions with live
// previews, displays, the look and motion of windows, music effects, interface
// sounds, keyboard / touchpad / cursor, idle and battery, a keybind cheat
// sheet, and the network (addresses, speed test, VPNs).
ShellPanel {
    id: win

    name: "settings"
    modal: true
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    readonly property var sections: [
        { id: "wallpaper", label: "Wallpaper", icon: Theme.icon.image },
        { id: "display", label: "Display", icon: Theme.icon.tv },
        { id: "appearance", label: "Appearance", icon: Theme.icon.palette },
        { id: "music", label: "Music FX", icon: Theme.icon.music },
        { id: "sounds", label: "Sounds", icon: Theme.icon.headphones },
        { id: "input", label: "Input", icon: Theme.icon.mouse },
        { id: "power", label: "Power", icon: Theme.icon.bolt },
        { id: "keys", label: "Keybinds", icon: Theme.icon.keyboard },
        { id: "network", label: "Network", icon: Theme.icon.wifi }
    ]

    function go(d) {
        const i = sections.findIndex(s => s.id === SettingsState.section);
        SettingsState.section = sections[(i + d + sections.length) % sections.length].id;
        Sfx.play("step");
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha("#000000", 0.35 * win.t)

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }
    }

    // The two pictures every transition preview blends between.
    Item {
        id: previewA

        width: 320
        height: 180
        visible: false

        Image {
            anchors.fill: parent
            source: Wall.current ? "file://" + Wall.current : ""
            sourceSize: Qt.size(320, 180)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Item {
        id: previewB

        width: 320
        height: 180
        visible: false

        Image {
            anchors.fill: parent
            source: {
                const others = Wall.list.filter(p => p !== Wall.current);
                return others.length ? "file://" + others[0] : (Wall.current ? "file://" + Wall.current : "");
            }
            sourceSize: Qt.size(320, 180)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            // The same picture mirrored, when there is only one.
            mirror: Wall.list.length < 2
        }
    }

    ShaderEffectSource {
        id: srcA

        sourceItem: previewA
        visible: false
    }

    ShaderEffectSource {
        id: srcB

        sourceItem: previewB
        visible: false
    }

    Card {
        id: card

        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1 - win.t) * 30
        width: Math.min(parent.width - 80, 1000)
        height: Math.min(parent.height - 120, 700)
        opacity: win.t
        scale: 0.96 + 0.04 * win.t

        MouseArea {
            anchors.fill: parent
        }

        FocusScope {
            anchors.fill: parent
            focus: win.shown
            Keys.onEscapePressed: Panels.close()
            Keys.onUpPressed: win.go(-1)
            Keys.onDownPressed: win.go(1)

            // Sidebar
            Rectangle {
                id: sidebar

                width: 220
                height: parent.height
                radius: Theme.radius
                color: Theme.alpha(Theme.bg, 0.6)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6

                    RowLayout {
                        Layout.leftMargin: 8
                        Layout.topMargin: 10
                        Layout.bottomMargin: 14
                        spacing: 10

                        Glyph {
                            size: 18
                            text: Theme.icon.gear
                            color: Theme.accent
                        }

                        Label {
                            text: "Settings"
                            size: Theme.textHeading
                            bold: true
                        }
                    }

                    Repeater {
                        model: win.sections

                        MouseArea {
                            id: navItem

                            required property var modelData
                            readonly property bool on: SettingsState.section === modelData.id

                            Layout.fillWidth: true
                            Layout.preferredHeight: 42
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: Sfx.play("hover")
                            onClicked: {
                                if (!on)
                                    Sfx.play("step");
                                SettingsState.section = modelData.id;
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 14
                                color: navItem.on ? Theme.alpha(Theme.accent, 0.16) : navItem.containsMouse ? Theme.surface2 : "transparent"

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 150
                                    }
                                }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 12
                                spacing: 12

                                Glyph {
                                    size: 15
                                    text: navItem.modelData.icon
                                    color: navItem.on ? Theme.accent : Theme.fg
                                }

                                Label {
                                    height: parent.height
                                    text: navItem.modelData.label
                                    size: Theme.textBody
                                    bold: navItem.on
                                    color: navItem.on ? Theme.accent : Theme.fg
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillHeight: true
                    }

                    Label {
                        Layout.leftMargin: 10
                        Layout.bottomMargin: 6
                        text: "✿ waifu · " + System.uptime
                        size: Theme.textSmall
                        color: Theme.dim
                    }
                }
            }

            // Page
            Flickable {
                id: page

                anchors.left: sidebar.right
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: 26
                contentHeight: pageLoader.item ? pageLoader.item.implicitHeight : 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    onWheel: e => {
                        const y = Math.max(0, Math.min(page.contentHeight - page.height, page.contentY - e.angleDelta.y));
                        if (Math.abs(y - page.contentY) > 1) {
                            page.contentY = y;
                            Sfx.play("step");
                        }
                    }
                }

                Loader {
                    id: pageLoader

                    width: page.width
                    sourceComponent: ({
                            wallpaper: wallpaperPage,
                            display: displayPage,
                            appearance: appearancePage,
                            music: musicPage,
                            sounds: soundsPage,
                            input: inputPage,
                            power: powerPage,
                            keys: keysPage,
                            network: networkPage
                        })[SettingsState.section]
                    onLoaded: page.contentY = 0
                }
            }
        }
    }

    // ---- Pages ----

    Component {
        id: displayPage

        DisplaySection {}
    }

    Component {
        id: appearancePage

        AppearanceSection {}
    }

    Component {
        id: inputPage

        InputSection {}
    }

    Component {
        id: powerPage

        PowerSection {}
    }

    Component {
        id: networkPage

        NetworkSection {}
    }

    Component {
        id: wallpaperPage

        ColumnLayout {
            spacing: 18

            SectionTitle {
                title: "Transition"
                note: "How a new wallpaper replaces the old one, from the picker (Super+Shift+W) or the slideshow. Hover a tile to watch it."
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 14
                rowSpacing: 16

                Repeater {
                    model: Wall.transitions

                    MouseArea {
                        id: tile

                        required property var modelData
                        readonly property bool on: Settings.data.transition === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: width * 9 / 16 + 30
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: Sfx.play("hover")
                        onClicked: {
                            Sfx.play("toggleOn");
                            Settings.data.transition = modelData.id;
                        }

                        ClippingRectangle {
                            id: thumb

                            width: parent.width
                            height: width * 9 / 16
                            radius: 14
                            color: Theme.surface2
                            border.width: tile.on ? 3 : 0
                            border.color: Theme.accent

                            ShaderEffect {
                                id: prev

                                anchors.fill: parent
                                anchors.margins: tile.on ? 3 : 0
                                property var fromTex: srcA
                                property var toTex: srcB
                                property real progress: 0.45
                                property real aspect: width / Math.max(1, height)
                                property real seed: 3
                                property real mode: tile.modelData.id === "random" ? (Math.floor(Date.now() / 1000) % 14) : Wall.modes[tile.modelData.id]
                                property point origin: Qt.point(0.5, 0.5)
                                property color tint: Theme.accent
                                fragmentShader: Qt.resolvedUrl("../../shaders/transition.frag.qsb")

                                SequentialAnimation on progress {
                                    running: tile.containsMouse && win.shown
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running)
                                        prev.progress = 0.45

                                    NumberAnimation {
                                        from: 0
                                        to: 1
                                        duration: 1300
                                    }

                                    PauseAnimation {
                                        duration: 350
                                    }

                                    NumberAnimation {
                                        from: 1
                                        to: 0
                                        duration: 1300
                                    }

                                    PauseAnimation {
                                        duration: 350
                                    }
                                }
                            }
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: thumb.bottom
                            anchors.topMargin: 8
                            spacing: 7

                            Glyph {
                                size: 12
                                height: 18
                                width: 16
                                text: tile.modelData.icon
                                color: tile.on ? Theme.accent : Theme.sub
                            }

                            Label {
                                height: 18
                                text: tile.modelData.label
                                size: Theme.textSmall
                                bold: tile.on
                                color: tile.on ? Theme.accent : Theme.fg
                            }
                        }
                    }
                }
            }

            SettingRow {
                title: "Duration"
                note: Settings.data.transitionDuration.toFixed(1) + " s"

                Slider {
                    width: 300
                    icon: Theme.icon.clock
                    showValue: false
                    value: (Settings.data.transitionDuration - 0.3) / 2.7
                    onMoved: v => Settings.data.transitionDuration = Math.round((0.3 + v * 2.7) * 10) / 10
                }
            }

            SettingRow {
                title: "Start from the cursor"
                note: "Circle, heart, ripple, honeycomb and dream grow out of where the pointer is"

                Switch {
                    checked: Settings.data.transitionFromCursor
                    onToggled: on => Settings.data.transitionFromCursor = on
                }
            }

            SectionTitle {
                Layout.topMargin: 8
                title: "Slideshow"
                note: "Pick a random wallpaper every so often."
            }

            Chips {
                options: [
                    { value: 0, label: "Off" },
                    { value: 5, label: "5 min" },
                    { value: 15, label: "15 min" },
                    { value: 30, label: "30 min" },
                    { value: 60, label: "1 hour" }
                ]
                value: Settings.data.slideshowMinutes
                onPicked: v => Settings.data.slideshowMinutes = v
            }

            SectionTitle {
                Layout.topMargin: 8
                title: "Folder"
                note: "Your own wallpapers go in " + Settings.data.wallpaperDir.replace(Settings.home, "~") + " (jpg, png, webp). " + Wall.list.length + " found, the bundled ones included."
            }

            RowLayout {
                spacing: 10

                PillButton {
                    icon: Theme.icon.images
                    text: "Open picker"
                    primary: true
                    onClicked: Panels.show("picker")
                }

                PillButton {
                    icon: Theme.icon.folder
                    text: "Open folder"
                    onClicked: System.run("mkdir -p '" + Settings.data.wallpaperDir + "' && xdg-open '" + Settings.data.wallpaperDir + "'")
                }

                PillButton {
                    icon: Theme.icon.dice
                    text: "Random now"
                    onClicked: Wall.random()
                }
            }
        }
    }

    Component {
        id: musicPage

        ColumnLayout {
            spacing: 10

            SectionTitle {
                title: "Music effects"
                note: "Driven live by cava while any player is playing (Spotify, the browser, mpv…)."
            }

            SettingRow {
                title: "Bar visualizer"
                note: "A mirrored spectrum in the middle of the bar; click it for the player"

                Switch {
                    checked: Settings.data.barVisualizer
                    onToggled: on => Settings.data.barVisualizer = on
                }
            }

            SettingRow {
                title: "Desktop visualizer"
                note: "A spectrum along the bottom of the desktop, behind your windows"

                Switch {
                    checked: Settings.data.desktopVisualizer
                    onToggled: on => Settings.data.desktopVisualizer = on
                }
            }

            SettingRow {
                title: "Style"

                Chips {
                    options: [
                        { value: "bars", label: "Bars" },
                        { value: "mirror", label: "Mirror" },
                        { value: "wave", label: "Wave" },
                        { value: "dots", label: "Dots" }
                    ]
                    value: Settings.data.visualizerStyle
                    onPicked: v => Settings.data.visualizerStyle = v
                }
            }

            SettingRow {
                title: "Wallpaper on the beat"
                note: "The wallpaper breathes with the bass and flashes pink on each kick"

                Switch {
                    checked: Settings.data.beatWallpaper
                    onToggled: on => Settings.data.beatWallpaper = on
                }
            }

            SettingRow {
                title: "Desktop lyrics"
                note: "Synced lyrics from lrclib.net with a karaoke glow on the line being sung"

                Switch {
                    checked: Settings.data.lyrics
                    onToggled: on => Settings.data.lyrics = on
                }
            }

            SettingRow {
                title: "Intensity"
                note: Math.round(Settings.data.fxIntensity * 100) + "%"

                Slider {
                    width: 300
                    icon: Theme.icon.bolt
                    showValue: false
                    value: (Settings.data.fxIntensity - 0.3) / 1.7
                    onMoved: v => Settings.data.fxIntensity = Math.round((0.3 + v * 1.7) * 100) / 100
                }
            }

            MediaCard {
                Layout.fillWidth: true
                Layout.topMargin: 10
                visible: Players.active !== null
            }
        }
    }

    Component {
        id: soundsPage

        ColumnLayout {
            spacing: 10

            SectionTitle {
                title: "Interface sounds"
                note: "Soft clicks and ticks from Kenney's Interface Sounds (CC0) for panels, menus, the OSD and notifications."
            }

            SettingRow {
                title: "Sounds"

                Switch {
                    checked: Settings.data.sfx
                    onToggled: on => Settings.data.sfx = on
                }
            }

            SettingRow {
                title: "Volume"
                note: Math.round(Settings.data.sfxVolume * 100) + "%"

                Slider {
                    width: 300
                    icon: Theme.icon.volumeHigh
                    showValue: false
                    value: Settings.data.sfxVolume
                    onMoved: v => Settings.data.sfxVolume = Math.round(v * 100) / 100
                }
            }

            SectionTitle {
                Layout.topMargin: 10
                title: "Listen"
            }

            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: Sfx.names

                    PillButton {
                        required property string modelData

                        text: modelData
                        onClicked: Sfx.play(modelData)
                    }
                }
            }
        }
    }

    Component {
        id: keysPage

        ColumnLayout {
            spacing: 6

            SectionTitle {
                title: "Keybinds"
                note: "The ones this desktop adds; Super+F1 lists every bind."
            }

            Repeater {
                model: [
                    ["Super + D  /  Super + R", "App launcher (> run  ? web  @ windows  / files  ! actions)"],
                    ["Super + T", "Terminal"],
                    ["Super + E", "Files (yazi)"],
                    ["Super + I", "Quick settings"],
                    ["Super + ,", "Settings"],
                    ["Super + N", "Notification centre"],
                    ["Super + Shift + N", "Clear notifications"],
                    ["Super + V", "Clipboard history"],
                    ["Super + Tab", "Overview"],
                    ["Super + Escape", "Lock"],
                    ["Super + M  /  Super + Shift + M", "Music scratchpad / media card"],
                    ["Super + Shift + W", "Wallpaper picker"],
                    ["Super + Alt + [  /  ]", "Previous / next wallpaper"],
                    ["Super + Alt + N", "Night light"],
                    ["Super + Alt + D", "Do not disturb"],
                    ["Super + Alt + C", "Caffeine (stay awake)"],
                    ["Super + Alt + G", "Game mode"],
                    ["Super + S  /  Super + Shift + S", "Scratchpad / send window there"],
                    ["Super + [  /  ]", "Previous / next workspace"],
                    ["Super + G", "Group windows into tabs"],
                    ["Super + Q  /  Super + Shift + Q", "Close / kill window"],
                    ["Print  /  Super + Print", "Screenshot an area (copy / save)"],
                    ["Shift + Print", "Start / stop recording an area"],
                    ["Super + Shift + Escape", "Power menu (also Ctrl + Alt + Delete)"],
                    ["Super + Shift + B", "Hide / show the bar"]
                ]

                RowLayout {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    spacing: 14

                    Rectangle {
                        Layout.preferredWidth: 270
                        Layout.preferredHeight: 30
                        radius: 10
                        color: Theme.surface2

                        Label {
                            anchors.centerIn: parent
                            text: modelData[0]
                            size: Theme.textSmall
                            bold: true
                            color: Theme.accent
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        text: modelData[1]
                        size: Theme.textBody
                    }
                }
            }
        }
    }
}
