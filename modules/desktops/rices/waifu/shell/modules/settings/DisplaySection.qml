import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

// Settings → Display: resolution, refresh rate and scale of each monitor.
// A change applies at once and rolls back after 15 s unless kept, so a mode
// the screen can't show never sticks. Kept ones are saved and re-applied on
// every start (services/Hypr.qml).
ColumnLayout {
    id: root

    property bool shown: true
    property var monitors: []
    // A change waiting to be kept: { name, rule, previous }
    property var pending: null
    property int countdown: 0

    spacing: 10

    Component.onCompleted: query.running = true

    function ruleOf(m) {
        return `${m.width}x${m.height}@${m.refreshRate.toFixed(2)},${m.x}x${m.y},${m.scale}`;
    }

    function change(m, mode, scale) {
        const rule = `${mode},${m.x}x${m.y},${scale}`;
        const previous = pending?.name === m.name ? pending.previous : ruleOf(m);
        Hypr.setMonitor(`${m.name},${rule}`);
        pending = { name: m.name, rule: rule, previous: previous };
        countdown = 15;
        tick.restart();
        later.restart();
    }

    function keep() {
        const all = Object.assign({}, Settings.data.monitors);
        all[pending.name] = pending.rule;
        Settings.data.monitors = all;
        pending = null;
        tick.stop();
        Sfx.play("confirm");
    }

    function revert() {
        Hypr.setMonitor(`${pending.name},${pending.previous}`);
        pending = null;
        tick.stop();
        later.restart();
    }

    function forget(name) {
        const all = Object.assign({}, Settings.data.monitors);
        delete all[name];
        Settings.data.monitors = all;
        Quickshell.execDetached(["hyprctl", "reload"]);
        later.restart();
    }

    Process {
        id: query

        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.monitors = JSON.parse(text);
                } catch (e) {}
            }
        }
    }

    Timer {
        id: later

        interval: 700
        onTriggered: query.running = true
    }

    Timer {
        id: tick

        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown--;
            if (root.countdown <= 0)
                root.revert();
        }
    }

    // Keep or roll back
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 60
        visible: root.pending !== null
        radius: 16
        color: Theme.alpha(Theme.accent, 0.14)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, 0.5)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 12
            spacing: 10

            Label {
                Layout.fillWidth: true
                text: "Keep this display setting? Going back in " + root.countdown + " s"
                size: Theme.textBody
                bold: true
            }

            PillButton {
                text: "Revert"
                onClicked: root.revert()
            }

            PillButton {
                text: "Keep"
                primary: true
                onClicked: root.keep()
            }
        }
    }

    Repeater {
        model: root.monitors

        ColumnLayout {
            id: mon

            required property var modelData
            readonly property var modes: [...new Set((modelData.availableModes ?? []).map(s => s.replace(/Hz$/, "")))]
            readonly property var resolutions: [...new Set(modes.map(s => s.split("@")[0]))].sort((a, b) => Number(b.split("x")[0]) * Number(b.split("x")[1]) - Number(a.split("x")[0]) * Number(a.split("x")[1]))
            readonly property string res: modelData.width + "x" + modelData.height
            readonly property var rates: modes.filter(s => s.startsWith(res + "@")).map(s => Number(s.split("@")[1])).sort((a, b) => b - a)

            Layout.fillWidth: true
            spacing: 10

            function bestMode(r) {
                const top = mon.modes.filter(s => s.startsWith(r + "@")).map(s => Number(s.split("@")[1])).sort((a, b) => b - a)[0];
                return r + "@" + (top ?? 60).toFixed(2);
            }

            SectionTitle {
                Layout.topMargin: 4
                title: mon.modelData.name + (mon.modelData.model ? " · " + mon.modelData.model : "")
                note: mon.res + " at " + Math.round(mon.modelData.refreshRate) + " Hz, scale " + mon.modelData.scale + (Settings.data.monitors[mon.modelData.name] ? " · saved by the shell" : " · from the Nix config")
            }

            Label {
                text: "Resolution"
                size: Theme.textBody
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: mon.resolutions

                    Chips {
                        required property string modelData

                        options: [{ value: modelData, label: modelData.replace("x", " × ") }]
                        value: mon.res
                        onPicked: v => root.change(mon.modelData, mon.bestMode(v), mon.modelData.scale)
                    }
                }
            }

            SettingRow {
                title: "Refresh rate"

                Chips {
                    options: mon.rates.map(r => ({ value: Math.round(r), label: Math.round(r) + " Hz", rate: r }))
                    value: Math.round(mon.modelData.refreshRate)
                    onPicked: v => root.change(mon.modelData, mon.res + "@" + mon.rates.find(r => Math.round(r) === v).toFixed(2), mon.modelData.scale)
                }
            }

            SettingRow {
                title: "Scale"
                note: "Bigger text and panels on dense screens"

                Chips {
                    options: [1, 1.25, 1.5, 1.6, 2].map(v => ({ value: v, label: Math.round(v * 100) + "%" }))
                    value: Math.round(mon.modelData.scale * 100) / 100
                    onPicked: v => root.change(mon.modelData, mon.res + "@" + mon.modelData.refreshRate.toFixed(2), v)
                }
            }

            PillButton {
                visible: Settings.data.monitors[mon.modelData.name] !== undefined
                icon: Theme.icon.rotate
                text: "Back to the Nix config"
                onClicked: root.forget(mon.modelData.name)
            }
        }
    }

    Label {
        visible: root.monitors.length === 0
        text: "Looking for displays…"
        color: Theme.sub
    }
}
