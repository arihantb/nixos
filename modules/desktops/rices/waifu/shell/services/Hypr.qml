pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower

// Hyprland options the Settings window changes live (Appearance, Input,
// Display, Power): applied as Lua with `hyprctl eval` when the shell starts,
// after every change and after every config reload. The defaults are the ones
// the Nix config sets, so leaving them alone changes nothing.
Singleton {
    id: root

    readonly property var d: Settings.data

    // Game mode (quick settings): no gaps, rounding, blur, shadows or
    // animations. Session only.
    property bool gameMode: false
    // Battery saver: blur, shadows and animations off while unplugged.
    readonly property bool saving: d.batterySaver && UPower.onBattery
    readonly property bool lean: gameMode || saving

    // A JS value as a Lua literal (numbers, booleans, strings, nested objects).
    function lua(v) {
        if (typeof v === "object")
            return "{ " + Object.keys(v).map(k => `${k} = ${lua(v[k])}`).join(", ") + " }";
        return typeof v === "string" ? JSON.stringify(v) : String(v);
    }

    function animation(leaf, speed, bezier, style) {
        const a = { leaf: leaf, enabled: true, speed: speed, bezier: bezier };
        if (style)
            a.style = style;
        return `hl.animation(${lua(a)})`;
    }

    readonly property string code: {
        const config = {
            general: {
                gaps_in: gameMode ? 0 : d.gapsIn,
                gaps_out: gameMode ? 0 : d.gapsOut,
                border_size: d.borderSize
            },
            decoration: {
                rounding: gameMode ? 0 : d.rounding,
                inactive_opacity: gameMode ? 1 : d.inactiveOpacity,
                blur: { enabled: d.blur && !lean },
                shadow: { enabled: d.shadows && !lean }
            },
            animations: { enabled: d.animations && !lean },
            input: {
                repeat_rate: d.repeatRate,
                repeat_delay: d.repeatDelay,
                sensitivity: d.pointerSpeed,
                touchpad: {
                    natural_scroll: d.naturalScroll,
                    tap_to_click: d.tapToClick,
                    disable_while_typing: d.disableWhileTyping
                }
            }
        };
        const lines = [
            `hl.config(${lua(config)})`,
            animation("windowsIn", 4.1 / d.animSpeed, "easeOutQuint", d.windowAnim),
            animation("windowsOut", 1.49 / d.animSpeed, "linear", d.windowAnim),
            animation("windows", 4.79 / d.animSpeed, "easeOutQuint"),
            animation("workspaces", 3 / d.animSpeed, "easeOutQuint", d.workspaceAnim)
        ];
        // monitor_rule() comes from the generated Hyprland config.
        for (const name in d.monitors)
            lines.push(`monitor_rule(${JSON.stringify(name + "," + d.monitors[name])})`);
        return lines.join("\n");
    }

    function apply() {
        later.restart();
    }

    // One monitor rule, "output,mode,position,scale", right away.
    function setMonitor(rule) {
        Quickshell.execDetached(["hyprctl", "eval", `monitor_rule(${JSON.stringify(rule)})`]);
    }

    onCodeChanged: apply()
    Component.onCompleted: apply()

    Timer {
        id: later

        interval: 150
        onTriggered: Quickshell.execDetached(["hyprctl", "eval", root.code])
    }

    // The cursor's size: Hyprland's own cursor, then GTK's.
    Connections {
        target: root.d

        function onCursorSizeChanged() {
            Quickshell.execDetached(["sh", "-c", `hyprctl setcursor waifu-dot ${root.d.cursorSize}; command -v gsettings >/dev/null && gsettings set org.gnome.desktop.interface cursor-size ${root.d.cursorSize}`]);
        }
    }

    // A reload (nixos-rebuild, `hyprctl reload`) resets every option.
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.apply();
        }
    }

    IpcHandler {
        target: "game"

        function toggle(): void {
            root.gameMode = !root.gameMode;
        }
    }
}
