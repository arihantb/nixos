import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Widgets
import qs.components
import qs.services

// The launcher card, in three modes:
//   apps       (Super+D)  fuzzy search over the installed apps, most used first
//   clipboard  (Super+V)  clipboard history from cliphist; Enter copies it back
//   keys       (Super+F1) every Hyprland keybind; Enter runs it
// Every row it moves across ticks; picking one chimes.
//
// The app search also answers questions, after quickshell-dots: sums and units
// (services/Calc.qml), world time, currency and weather (services/Lookup.qml)
// show as the first row, Enter copies the answer. A first character switches
// to another search: > run a command, ? search the web, @ open windows,
// / files in home, ! system actions (modules/launcher/Modes.qml).
ShellPanel {
    id: win

    property string mode: "apps"

    name: mode === "apps" ? "launcher" : mode
    modal: true
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    property string query: ""
    property point lastPointer: Qt.point(-1, -1)
    property var counts: ({})

    // "?" while searching the web, "" for plain app search.
    readonly property string prefix: mode === "apps" && query.length > 0 && modes.info[query[0]] ? query[0] : ""
    readonly property var answer: mode === "apps" && !prefix ? (Calc.answer(query) ?? (Lookup.query === query ? Lookup.answer : null)) : null

    onQueryChanged: if (mode === "apps")
        Lookup.request(prefix ? "" : query)

    readonly property var apps: mode === "apps" ? DesktopEntries.applications.values.filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)) : []
    property var clips: []
    property var binds: []

    // Rows for the list: { title, sub, icon (theme icon) or glyph, pick() }.
    readonly property var items: {
        const q = query.trim().toLowerCase();
        if (mode === "clipboard")
            return clips.filter(c => !q || c.title.toLowerCase().includes(q));
        if (mode === "keys")
            return binds.filter(b => !q || (b.title + " " + b.sub).toLowerCase().includes(q));
        if (prefix)
            return modes.items;
        const found = answer ? [{
                answer: true,
                title: answer.text,
                sub: answer.hint,
                mat: answer.icon,
                pick: () => Quickshell.execDetached(["wl-copy", "--", answer.copy])
            }] : [];
        return found.concat(results.map(a => ({
                    title: a.name,
                    sub: a.comment || a.genericName || "",
                    icon: a.icon || "application-x-executable",
                    pick: () => win.launch(a)
                })));
    }
    readonly property var results: {
        if (mode !== "apps" || prefix)
            return [];
        const q = query.trim().toLowerCase();
        const scored = [];
        for (const a of apps) {
            const s = q ? score(a, q) : 1;
            if (s > 0)
                scored.push({ app: a, s: s + Math.min(20, (counts[a.id] ?? 0)) * (q ? 0.4 : 1) });
        }
        scored.sort((x, y) => y.s - x.s || x.app.name.localeCompare(y.app.name));
        return scored.map(x => x.app);
    }

    function score(a, q) {
        const name = a.name.toLowerCase();
        if (name === q)
            return 100;
        if (name.startsWith(q))
            return 80;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 60;
        if (name.includes(q))
            return 45;
        const extra = [a.genericName, a.comment, (a.keywords ?? []).join(" "), a.id].join(" ").toLowerCase();
        if (extra.includes(q))
            return 25;
        // Letters in order, anywhere in the name.
        let i = 0;
        for (const c of name)
            if (c === q[i])
                i++;
        return i === q.length ? 12 : 0;
    }

    function launch(a) {
        if (!a)
            return;
        Sfx.play("select");
        const c = Object.assign({}, counts);
        c[a.id] = (c[a.id] ?? 0) + 1;
        counts = c;
        countsFile.setText(JSON.stringify(c));
        if (a.runInTerminal)
            Quickshell.execDetached(["kitty", "-e", ...a.command]);
        else
            a.execute();
        Panels.close();
    }

    // `alt`: Ctrl was held (a command in a terminal, a file's folder).
    function pick(item, alt) {
        if (!item)
            return;
        if (mode === "apps" && !item.answer && !prefix)
            return item.pick();
        if (item.confirm && modes.armed !== item.key) {
            modes.armed = item.key;
            Sfx.play("error");
            return;
        }
        Sfx.play("select");
        // Close first: some picks open another panel.
        Panels.close();
        item.pick(alt);
    }

    Modes {
        id: modes

        prefix: win.prefix
        text: win.prefix ? win.query.slice(1) : ""
    }

    onShownChanged: if (shown) {
        query = "";
        search.text = "";
        list.currentIndex = 0;
        search.forceActiveFocus();
        if (mode === "clipboard")
            clipProc.running = true;
        else if (mode === "keys")
            bindProc.running = true;
    }

    // `cliphist list`: one "id<TAB>preview" line per entry, newest first.
    Process {
        id: clipProc

        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: win.clips = text.split("\n").filter(l => l.includes("\t")).slice(0, 300).map(line => {
                    const preview = line.slice(line.indexOf("\t") + 1);
                    const image = preview.startsWith("[[ binary data");
                    return {
                        title: image ? preview.replace(/^\[\[ binary data /, "").replace(/ \]\]$/, "") : preview.replace(/\s+/g, " ").trim(),
                        sub: image ? "Image" : "",
                        glyph: image ? Theme.icon.image : Theme.icon.clipboard,
                        pick: () => Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "sh", line])
                    };
                })
        }
    }

    // `hyprctl binds -j`: modifier mask, key and description. A bind is run by
    // its keys through bind_dispatcher(), from the generated Hyprland config.
    Process {
        id: bindProc

        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let all = [];
                try {
                    all = JSON.parse(text);
                } catch (e) {}
                const mods = [[64, "SUPER"], [4, "CTRL"], [8, "ALT"], [1, "SHIFT"]];
                win.binds = all.filter(b => b.key && !b.mouse && !b.release).map(b => {
                    const keys = mods.filter(m => b.modmask & m[0]).map(m => m[1]);
                    keys.push(b.key.length === 1 ? b.key.toUpperCase() : b.key);
                    const title = keys.join(" + ");
                    return {
                        title: title,
                        sub: b.description,
                        glyph: Theme.icon.keyboard,
                        pick: () => Hyprland.dispatch(`bind_dispatcher(${JSON.stringify(title)})`)
                    };
                });
            }
        }
    }

    FileView {
        id: countsFile

        path: Settings.stateDir + "/launches.json"
        onLoaded: {
            try {
                win.counts = JSON.parse(text());
            } catch (e) {}
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha("#000000", 0.25 * win.t)

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }
    }

    Card {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.18 - (1 - win.t) * 20
        width: 660
        height: col.implicitHeight + 28
        opacity: win.t
        scale: 0.94 + 0.06 * win.t

        // Clicks inside the card stay inside.
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: col

            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            // Search field
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 16
                color: Theme.surface
                border.width: 1
                border.color: search.activeFocus ? Theme.alpha(Theme.accent, 0.55) : Theme.line

                Item {
                    id: searchIcon

                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20

                    Glyph {
                        anchors.centerIn: parent
                        visible: !win.prefix
                        size: 17
                        text: Theme.icon.search
                        color: Theme.accent
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: win.prefix !== ""
                        size: 21
                        text: modes.info[win.prefix]?.icon ?? ""
                        color: Theme.accent
                    }
                }

                TextInput {
                    id: search

                    anchors.left: searchIcon.right
                    anchors.leftMargin: 10
                    anchors.right: countLabel.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.textTitle
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentInk
                    focus: true
                    onTextEdited: {
                        win.query = text;
                        list.currentIndex = 0;
                        Sfx.play("hover");
                    }

                    Keys.onEscapePressed: Panels.close()
                    Keys.onReturnPressed: e => win.pick(win.items[list.currentIndex], e.modifiers & Qt.ControlModifier)
                    Keys.onEnterPressed: e => win.pick(win.items[list.currentIndex], e.modifiers & Qt.ControlModifier)
                    Keys.onUpPressed: list.step(-1)
                    Keys.onDownPressed: list.step(1)
                    Keys.onTabPressed: list.step(1)
                    Keys.onBacktabPressed: list.step(-1)
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_PageDown) {
                            list.step(7);
                            e.accepted = true;
                        } else if (e.key === Qt.Key_PageUp) {
                            list.step(-7);
                            e.accepted = true;
                        } else if (e.modifiers & Qt.ControlModifier && (e.key === Qt.Key_J || e.key === Qt.Key_N)) {
                            list.step(1);
                            e.accepted = true;
                        } else if (e.modifiers & Qt.ControlModifier && (e.key === Qt.Key_K || e.key === Qt.Key_P)) {
                            list.step(-1);
                            e.accepted = true;
                        }
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !search.text || (win.prefix !== "" && search.text.length === 1)
                        x: win.prefix ? search.contentWidth + 8 : 0
                        text: win.prefix ? modes.info[win.prefix].placeholder : win.mode === "clipboard" ? "Search clipboard history" : win.mode === "keys" ? "Search keybinds" : "Search apps, or 2+2, 10 km to mi, time tokyo…"
                        color: Theme.dim
                        size: win.prefix ? Theme.textBody : Theme.textTitle
                    }
                }

                // The count, or with nothing typed, the prefixes to pick from.
                Row {
                    id: countLabel

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text !== "" || win.mode !== "apps"
                        rightPadding: 4
                        text: win.items.length
                        size: Theme.textSmall
                        color: Theme.dim
                    }

                    Repeater {
                        model: win.mode === "apps" && search.text === "" ? Object.keys(modes.info) : []

                        MouseArea {
                            id: pfx

                            required property string modelData

                            width: 24
                            height: 24
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: Sfx.play("hover")
                            onClicked: {
                                search.text = modelData;
                                win.query = modelData;
                                list.currentIndex = 0;
                                search.forceActiveFocus();
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: pfx.containsMouse ? Theme.alpha(Theme.accent, 0.18) : Theme.surface2
                            }

                            Label {
                                anchors.centerIn: parent
                                text: pfx.modelData
                                size: Theme.textSmall
                                bold: true
                                color: pfx.containsMouse ? Theme.accent : Theme.sub
                            }
                        }
                    }
                }
            }

            SoundList {
                id: list

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count, 7) * 60
                visible: count > 0
                rowHeight: 60
                model: win.items
                currentIndex: 0
                highlightFollowsCurrentItem: true
                highlightMoveDuration: 140

                function step(d) {
                    if (!count)
                        return;
                    const next = Math.max(0, Math.min(count - 1, currentIndex + d));
                    if (next !== currentIndex) {
                        currentIndex = next;
                        Sfx.play("step");
                    }
                }

                highlight: Rectangle {
                    radius: 14
                    color: Theme.surface2

                    Rectangle {
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: parent.height - 24
                        radius: 2
                        color: Theme.accent
                    }
                }

                delegate: MouseArea {
                    id: item

                    required property var modelData
                    required property int index
                    readonly property bool sel: ListView.isCurrentItem

                    width: list.width
                    height: 60
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // Follow the pointer only when it moves: rows scrolling under a
                    // still pointer must not steal the keyboard's selection.
                    onPositionChanged: m => {
                        const g = mapToGlobal(m.x, m.y);
                        if (g.x === win.lastPointer.x && g.y === win.lastPointer.y)
                            return;
                        win.lastPointer = g;
                        if (list.currentIndex !== index) {
                            list.currentIndex = index;
                            Sfx.play("hover");
                        }
                    }
                    onClicked: m => win.pick(modelData, m.modifiers & Qt.ControlModifier)

                    IconImage {
                        id: appIcon

                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 38
                        source: item.modelData.icon ? (item.modelData.icon.startsWith("/") ? "file://" + item.modelData.icon : Quickshell.iconPath(item.modelData.icon, "application-x-executable")) : ""
                        visible: !!item.modelData.icon
                        scale: item.sel ? 1.08 : 1

                        Behavior on scale {
                            NumberAnimation {
                                duration: 180
                                easing.type: Easing.OutBack
                            }
                        }
                    }

                    // Clipboard entries and keybinds get a glyph on a tile instead.
                    Rectangle {
                        anchors.fill: appIcon
                        visible: !item.modelData.icon
                        radius: 12
                        color: item.sel ? Theme.alpha(Theme.accent, 0.18) : Theme.surface2

                        Glyph {
                            anchors.centerIn: parent
                            visible: !item.modelData.mat
                            size: 16
                            text: item.modelData.glyph ?? ""
                            color: item.sel ? Theme.accent : Theme.sub
                        }

                        Icon {
                            anchors.centerIn: parent
                            visible: !!item.modelData.mat
                            size: 22
                            text: item.modelData.mat ?? ""
                            color: item.sel || item.modelData.answer ? Theme.accent : Theme.sub
                        }
                    }

                    Label {
                        id: rowHint

                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== ""
                        text: item.modelData.answer ? "Enter to copy" : item.modelData.confirm && modes.armed === item.modelData.key ? "Enter again to confirm" : ""
                        size: Theme.textSmall
                        color: item.modelData.confirm ? Theme.urgent : Theme.dim
                    }

                    Column {
                        anchors.left: appIcon.right
                        anchors.leftMargin: 14
                        anchors.right: rowHint.visible ? rowHint.left : parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Label {
                            width: parent.width
                            text: item.modelData.title
                            size: item.modelData.answer ? Theme.textHeading : Theme.textBody
                            bold: item.sel || !!item.modelData.answer
                            color: item.sel || !!item.modelData.answer ? Theme.accent : Theme.fg
                        }

                        Label {
                            width: parent.width
                            visible: text !== ""
                            text: item.modelData.sub ?? ""
                            size: Theme.textSmall
                            color: Theme.sub
                        }
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.preferredHeight: 60
                visible: win.items.length === 0
                horizontalAlignment: Text.AlignHCenter
                text: win.prefix === "/" && modes.searching ? "Looking…" : win.prefix && !modes.text.trim() ? modes.info[win.prefix].empty : win.query ? "Nothing matches “" + win.query + "”" : win.mode === "clipboard" ? "The clipboard history is empty" : "Nothing here"
                color: Theme.sub
            }
        }
    }
}
