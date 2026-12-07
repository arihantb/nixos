import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services

// The launcher's other searches, picked by the first character typed:
//   >  run a command (Ctrl+Enter runs it in kitty)
//   ?  search the web; a first word picks the site: ?y lofi, ?gh quickshell
//   @  jump to an open window
//   /  files and folders in home (Ctrl+Enter opens the folder)
//   !  system actions; the drastic ones ask for a second Enter
// Rows are { key, title, sub, mat (Material icon) or icon (theme icon), confirm?, pick(alt) }.
Item {
    id: root

    property string prefix: ""
    property string text: ""
    property string armed: ""
    property var fileHits: []
    readonly property bool searching: files.running || fileTimer.running

    readonly property var info: ({
            ">": { icon: "terminal", placeholder: "Run a command · Ctrl+Enter in a terminal", empty: "Type a command" },
            "?": { icon: "travel_explore", placeholder: "Search the web · ?y YouTube  ?w Wikipedia  ?gh GitHub  ?nix packages", empty: "Type what to search for" },
            "@": { icon: "select_window", placeholder: "Open windows", empty: "No windows open" },
            "/": { icon: "folder_open", placeholder: "Files in home · Ctrl+Enter opens the folder", empty: "Type part of a file name" },
            "!": { icon: "bolt", placeholder: "System actions", empty: "" }
        })

    readonly property var engines: [
        { bang: "", name: "Google", icon: "search", url: "https://www.google.com/search?q=%s" },
        { bang: "y", name: "YouTube", icon: "smart_display", url: "https://www.youtube.com/results?search_query=%s" },
        { bang: "w", name: "Wikipedia", icon: "menu_book", url: "https://en.wikipedia.org/w/index.php?search=%s" },
        { bang: "gh", name: "GitHub", icon: "code", url: "https://github.com/search?q=%s" },
        { bang: "nix", name: "NixOS packages", icon: "deployed_code", url: "https://search.nixos.org/packages?channel=unstable&query=%s" },
        { bang: "opt", name: "NixOS options", icon: "tune", url: "https://search.nixos.org/options?channel=unstable&query=%s" },
        { bang: "m", name: "Maps", icon: "map", url: "https://www.google.com/maps/search/%s" },
        { bang: "t", name: "Translate", icon: "translate", url: "https://translate.google.com/?sl=auto&text=%s" },
        { bang: "r", name: "Reddit", icon: "forum", url: "https://www.reddit.com/search/?q=%s" },
        { bang: "ddg", name: "DuckDuckGo", icon: "search", url: "https://duckduckgo.com/?q=%s" }
    ]

    onPrefixChanged: {
        armed = "";
        if (prefix === "@")
            Hyprland.refreshToplevels();
        if (prefix === "/")
            fileTimer.restart();
    }
    onTextChanged: {
        armed = "";
        if (prefix === "/")
            fileTimer.restart();
    }

    function match(hay, q) {
        return q.split(/\s+/).every(w => hay.includes(w));
    }

    readonly property var items: {
        const q = text.trim().toLowerCase();
        switch (prefix) {
        case ">":
            return runItems(text.trim());
        case "?":
            return webItems(text.trim());
        case "@":
            return windowItems(q);
        case "/":
            return q ? fileHits : [];
        case "!":
            return actionItems(q);
        }
        return [];
    }

    // ---- > run ----

    function runItems(cmd) {
        if (!cmd)
            return [];
        return [{
                key: "run",
                mat: "play_arrow",
                title: cmd,
                sub: "Run  ·  Ctrl+Enter in a terminal",
                pick: alt => Quickshell.execDetached(alt ? ["kitty", "--hold", "sh", "-c", cmd] : ["sh", "-c", cmd])
            }];
    }

    // ---- ? web ----

    function webItems(raw) {
        const m = raw.match(/^(\S+)\s+(.*)$/);
        const bang = m && engines.some(e => e.bang && e.bang === m[1].toLowerCase()) ? m[1].toLowerCase() : "";
        const q = (bang ? m[2] : raw).trim();
        if (!q)
            return [];
        const list = bang ? [engines.find(e => e.bang === bang)].concat(engines.filter(e => e.bang !== bang)) : engines;
        return list.map(e => ({
                    key: "web:" + e.name,
                    mat: e.icon,
                    title: `${e.name}: ${q}`,
                    sub: e.bang ? "?" + e.bang : "Default",
                    pick: () => Qt.openUrlExternally(e.url.replace("%s", encodeURIComponent(q)))
                }));
    }

    // ---- @ windows ----

    function windowItems(q) {
        return Hyprland.toplevels.values.filter(t => t.lastIpcObject?.mapped !== false).map(t => {
            const cls = t.lastIpcObject?.class ?? "";
            const entry = DesktopEntries.heuristicLookup(cls);
            return {
                key: "w:" + t.address,
                icon: entry?.icon || cls || "application-x-executable",
                title: t.title || cls,
                sub: `${entry?.name ?? cls}  ·  workspace ${t.workspace?.name ?? "?"}`,
                pick: () => Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${String(t.address).replace(/^0x/, "")}" })`)
            };
        }).filter(i => !q || match((i.title + " " + i.sub).toLowerCase(), q));
    }

    // ---- / files ----

    Timer {
        id: fileTimer

        interval: 150
        onTriggered: {
            const q = root.text.trim();
            if (!q) {
                root.fileHits = [];
                return;
            }
            files.running = false;
            files.query = q;
            files.running = true;
        }
    }

    Process {
        id: files

        property string query

        command: ["sh", "-c", 'fd -t d -i --max-results 12 -F -- "$1" "$HOME" | sed "s/^/d /"; fd -t f -i --max-results 40 -F -- "$1" "$HOME" | sed "s/^/f /"', "sh", query]
        stdout: StdioCollector {
            onStreamFinished: {
                if (files.query !== root.text.trim())
                    return;
                const home = Quickshell.env("HOME");
                root.fileHits = text.split("\n").filter(l => l).map(l => ({
                            dir: l[0] === "d",
                            path: l.slice(2).replace(/\/$/, "")
                        }))
                    // Shallow, short paths first: usually what's meant.
                    .sort((a, b) => a.path.split("/").length - b.path.split("/").length || a.path.length - b.path.length).slice(0, 40).map(f => {
                        const name = f.path.split("/").pop();
                        const ext = f.dir ? "" : (name.match(/\.([^.]+)$/)?.[1] ?? "").toLowerCase();
                        return {
                            key: "f:" + f.path,
                            mat: f.dir ? "folder" : root.fileIcon(ext),
                            title: name,
                            sub: f.path.replace(home, "~"),
                            pick: alt => Qt.openUrlExternally("file://" + (alt && !f.dir ? f.path.replace(/\/[^/]*$/, "") : f.path))
                        };
                    });
            }
        }
    }

    function fileIcon(ext) {
        if (/^(png|jpe?g|gif|webp|svg|bmp|avif|heic)$/.test(ext))
            return "image";
        if (/^(mp4|mkv|webm|mov|avi)$/.test(ext))
            return "movie";
        if (/^(mp3|flac|ogg|opus|wav|m4a)$/.test(ext))
            return "music_note";
        if (/^(pdf|epub|djvu)$/.test(ext))
            return "picture_as_pdf";
        if (/^(zip|tar|gz|xz|zst|7z|rar)$/.test(ext))
            return "folder_zip";
        if (/^(nix|qml|js|ts|py|lua|sh|c|cpp|h|rs|go|java|json|toml|ya?ml|conf|ini|css|html)$/.test(ext))
            return "code";
        return "description";
    }

    // ---- ! actions ----

    function actionItems(q) {
        const onOff = on => on ? "On" : "Off";
        const sh = cmd => () => Quickshell.execDetached(["sh", "-c", cmd]);
        const all = [
            { key: "lock", mat: "lock", title: "Lock", words: "lock screen", pick: sh("hyprlock") },
            { key: "suspend", mat: "bedtime", title: "Suspend", words: "sleep suspend", pick: sh("systemctl suspend") },
            { key: "logout", mat: "logout", title: "Log out", words: "logout exit sign out", confirm: true, pick: () => Hyprland.dispatch("hl.dsp.exit()") },
            { key: "reboot", mat: "restart_alt", title: "Restart", words: "reboot restart", confirm: true, pick: sh("systemctl reboot") },
            { key: "poweroff", mat: "power_settings_new", title: "Shut down", words: "shutdown poweroff power off", confirm: true, pick: sh("systemctl poweroff") },
            { key: "caffeine", mat: "coffee", title: "Caffeine", sub: onOff(Idle.caffeine), words: "caffeine awake idle", pick: () => Idle.toggleCaffeine() },
            { key: "game", mat: "sports_esports", title: "Game mode", sub: onOff(Hypr.gameMode), words: "game mode performance", pick: () => Hypr.gameMode = !Hypr.gameMode },
            { key: "night", mat: "nightlight", title: "Night light", sub: onOff(Settings.data.nightLight), words: "night light warm", pick: () => Settings.data.nightLight = !Settings.data.nightLight },
            { key: "dnd", mat: "notifications_off", title: "Do not disturb", sub: onOff(Settings.data.dnd), words: "dnd do not disturb silence", pick: () => Settings.data.dnd = !Settings.data.dnd },
            { key: "shot", mat: "screenshot_region", title: "Screenshot an area", words: "screenshot capture", pick: sh("sleep 0.4; screenshot --copy") },
            { key: "rec", mat: "screen_record", title: Alerts.recording ? "Stop recording" : "Record the screen", words: "record video capture", pick: sh(Alerts.recording ? "record stop" : "sleep 0.4; record screen") },
            { key: "pick", mat: "colorize", title: "Pick a colour", words: "color colour picker hex", pick: sh("sleep 0.4; hyprpicker -a -n") },
            { key: "wnext", mat: "wallpaper", title: "Next wallpaper", words: "wallpaper next", pick: () => Wall.step(1) },
            { key: "wrand", mat: "shuffle", title: "Random wallpaper", words: "wallpaper random", pick: () => Wall.random() },
            { key: "wpick", mat: "photo_library", title: "Wallpapers", words: "wallpaper picker", pick: () => Panels.show("picker") },
            { key: "clip", mat: "content_paste", title: "Clipboard history", words: "clipboard history paste", pick: () => Panels.show("clipboard") },
            { key: "settings", mat: "settings", title: "Settings", words: "settings preferences", pick: () => Panels.show("settings") },
            { key: "keys", mat: "keyboard", title: "Keybinds", words: "keybinds shortcuts keys", pick: () => Panels.show("keys") },
            { key: "reload", mat: "refresh", title: "Reload Hyprland", words: "reload hyprland config", pick: sh("hyprctl reload") }
        ];
        return all.filter(a => !q || match((a.title + " " + a.words).toLowerCase(), q)).map(a => Object.assign({ sub: a.confirm ? "Asks again first" : "" }, a));
    }
}
