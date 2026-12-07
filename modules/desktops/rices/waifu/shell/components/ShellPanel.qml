import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// A layer-shell panel that animates in and out. `t` runs 0 → 1 as it opens and
// back as it closes; the surface stays mapped until the closing animation ends.
// Modal panels cover the screen and take the keyboard; the others close when
// clicked outside of.
PanelWindow {
    id: win

    required property string name
    property bool modal: false
    property bool keyboard: true
    readonly property bool shown: Panels.open === name
    property real t: shown ? 1 : 0
    property int openDuration: 320
    property int closeDuration: 200

    Behavior on t {
        NumberAnimation {
            duration: win.shown ? win.openDuration : win.closeDuration
            easing.type: win.shown ? Easing.OutExpo : Easing.InCubic
        }
    }

    visible: shown || t > 0.001
    screen: Panels.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "waifu-" + name
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown && keyboard ? (modal ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None

    // The grab only takes once the surface is on screen; arming it earlier
    // clears it at once and closes the panel as it opens.
    property bool armed: false

    onShownChanged: {
        armed = false;
        if (shown)
            armTimer.restart();
    }

    Timer {
        id: armTimer

        interval: 60
        onTriggered: win.armed = win.shown
    }

    HyprlandFocusGrab {
        active: win.armed && !win.modal
        windows: [win]
        onCleared: Panels.close(win.name)
    }
}
