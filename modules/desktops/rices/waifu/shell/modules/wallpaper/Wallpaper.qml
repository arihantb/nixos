import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The desktop background, one per screen. A new wallpaper loads behind the
// current one, the transition shader blends them, then they swap places.
// While music plays the whole picture runs through the beat shader.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData

        screen: modelData
        color: Theme.bg
        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "waifu-wallpaper"

        property bool aFront: true
        readonly property Image front: aFront ? imgA : imgB
        readonly property Image back: aFront ? imgB : imgA
        property string target: ""

        Component.onCompleted: {
            imgA.source = Wall.current ? "file://" + Wall.current : "";
            target = Wall.current;
        }

        Connections {
            target: Wall

            function onCurrentChanged() {
                if (!Wall.current || Wall.current === win.target)
                    return;
                win.target = Wall.current;
                anim.stop();
                fx.progress = 0;
                win.back.source = "file://" + Wall.current;
                if (win.back.status === Image.Ready)
                    win.begin();
            }
        }

        function begin() {
            fx.mode = Wall.modeFor(Settings.data.transition);
            fx.origin = Wall.origin;
            fx.seed = Math.random() * 100;
            fx.visible = true;
            anim.restart();
        }

        Item {
            id: scene

            anchors.fill: parent

            Image {
                id: imgA

                anchors.fill: parent
                z: win.aFront ? 1 : 0
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(win.width, win.height)
                onStatusChanged: if (status === Image.Ready && !win.aFront && win.target && source.toString().endsWith(win.target))
                    win.begin()
            }

            Image {
                id: imgB

                anchors.fill: parent
                z: win.aFront ? 0 : 1
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(win.width, win.height)
                onStatusChanged: if (status === Image.Ready && win.aFront && win.target && source.toString().endsWith(win.target))
                    win.begin()
            }

            ShaderEffectSource {
                id: fromSrc

                sourceItem: win.front
                live: fx.visible
                hideSource: false
                visible: false
            }

            ShaderEffectSource {
                id: toSrc

                sourceItem: win.back
                live: fx.visible
                visible: false
            }

            ShaderEffect {
                id: fx

                anchors.fill: parent
                z: 2
                visible: false
                property var fromTex: fromSrc
                property var toTex: toSrc
                property real progress: 0
                property real aspect: width / Math.max(1, height)
                property real seed: 0
                property real mode: 0
                property point origin: Qt.point(0.5, 0.5)
                property color tint: Theme.accent
                fragmentShader: Qt.resolvedUrl("../../shaders/transition.frag.qsb")

                NumberAnimation on progress {
                    id: anim

                    running: false
                    from: 0
                    to: 1
                    duration: Settings.data.transitionDuration * 1000
                    easing.type: Easing.Linear
                    onFinished: {
                        win.aFront = !win.aFront;
                        fx.visible = false;
                        fx.progress = 0;
                        // Free the old picture; it is reloaded when needed.
                        win.back.source = "";
                    }
                }
            }
        }

        // Music: the beat shader over everything, only while there is sound.
        readonly property bool beating: Settings.data.beatWallpaper && (Cava.level > 0.002 || Cava.kick > 0.002)

        ShaderEffectSource {
            id: sceneSrc

            anchors.fill: parent
            sourceItem: scene
            hideSource: win.beating
            live: win.beating
            visible: false
        }

        ShaderEffect {
            anchors.fill: parent
            visible: win.beating
            property var source: sceneSrc
            property real bass: Cava.bass
            property real kick: Cava.kick
            property real level: Cava.level
            property real time: Cava.clock
            property real intensity: Settings.data.fxIntensity
            property real aspect: width / Math.max(1, height)
            property color tint: Theme.accent
            fragmentShader: Qt.resolvedUrl("../../shaders/beat.frag.qsb")
        }
    }
}
