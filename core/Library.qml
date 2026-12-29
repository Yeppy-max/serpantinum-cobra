import QtQuick
import Quickshell.Io
import qs as Shell
import "../lib/Cards.js" as Cards

// The wallpapers on this computer and the favourites. cobra.py reads the folders and answers line by line,
// so the first cards are there at once and the rest get their colours one after the other.
Item {
    id: root

    required property var host
    readonly property var plugin: host.plugin

    property var items: []
    property bool busy: false
    property int waiting: 0
    property int finished: 0
    property var stars: ({})
    property var starred: []
    // What the last run found out: { count, failed, ffmpeg, matugen }
    property var outcome: null

    readonly property string home: Shell.Caching.home
    readonly property string mainFolder: Shell.Wallpaper.wallpaperDir
    readonly property var moreFolders: host.setting("folders", [])
    readonly property string downloads: host.setting("downloads", "") !== "" ? tidy(host.setting("downloads", "")) : mainFolder
    readonly property bool deep: host.setting("deep", true)
    readonly property var folders: {
        const all = [mainFolder].concat(moreFolders, [downloads]).map(tidy).filter(folder => folder !== "");
        return all.filter((folder, at) => all.indexOf(folder) === at);
    }

    // Everything the run says goes in here first. Showing each line on its own would make the deck stutter.
    property var byPath: ({})
    property bool again: false

    signal found()

    function tidy(folder) {
        const path = String(folder).trim().replace(/^~(?=\/|$)/, home);
        return path.length > 1 ? path.replace(/\/+$/, "") : path;
    }

    onFoldersChanged: if (host.ready) rescan()
    onDeepChanged: if (host.ready) rescan()

    function rescan() {
        if (!plugin.permissions.has("exec")) {
            host.complain("no_exec");
            return;
        }
        if (reader.running) {
            again = true;
            return;
        }
        again = false;
        waiting = 0;
        finished = 0;
        reader.command = ["python3", host.script, "index", "--cache", plugin.cacheDir].concat(deep ? [] : ["--flat"], ["--"], folders);
        busy = true;
        reader.running = true;
    }

    function stop() {
        again = false;
        reader.running = false;
    }

    function prepare(raw) {
        const parts = raw.path.split("/");
        return {
            id: raw.path, path: raw.path, online: false, title: Cards.title(raw.path), folder: parts[parts.length - 2] || "",
            thumb: raw.thumb ? Shell.Caching.fileUrl(raw.thumb) : "", thumbFile: raw.thumb || "", full: Shell.Caching.fileUrl(raw.path),
            w: raw.w || 0, h: raw.h || 0, hue: raw.hue, grey: raw.grey === true, colour: raw.colour || "", palette: raw.palette || null,
            time: raw.time, bytes: raw.bytes, video: raw.video
        };
    }

    function hear(line) {
        let answer;
        try {
            answer = JSON.parse(line);
        } catch (e) {
            plugin.log.warn("cobra.py said: " + line.slice(0, 200));
            return;
        }
        if (answer.error) {
            host.complain(answer.error);
        } else if (answer.kind === "list") {
            const all = {};
            for (const raw of answer.items) all[raw.path] = prepare(raw);
            byPath = all;
            waiting = answer.waiting;
            show();
        } else if (answer.kind === "items") {
            for (const raw of answer.items) {
                if (raw.bad) delete byPath[raw.path];
                else byPath[raw.path] = prepare(raw);
            }
            finished += answer.items.length;
            if (!pause.running) pause.start();
        } else if (answer.kind === "done") {
            outcome = answer;
            pause.stop();
            show();
            found();
            if (!answer.ffmpeg && answer.count > 0) host.complain("no_ffmpeg");
        }
    }

    function show() {
        items = Object.keys(byPath).map(path => byPath[path]);
    }

    function byId(id) {
        return items.find(item => item.id === id) || null;
    }

    Timer {
        id: pause
        interval: root.items.length > 1500 ? 1500 : 500
        onTriggered: root.show()
    }

    Process {
        id: reader
        stdout: SplitParser {
            onRead: line => root.hear(line)
        }
        stderr: StdioCollector { id: grumble }
        onRunningChanged: {
            if (running || !root.busy) return;
            // Without python3 it never starts, and then there is no exit either
            root.busy = false;
            if (root.again) root.rescan();
        }
        onExited: code => {
            if (code !== 0 && grumble.text.trim() !== "") root.plugin.log.error("cobra.py index: " + grumble.text.trim().slice(-2000));
        }
    }

    // Favourites are those of the shell's own picker, in its file: one name on each line

    FileView {
        id: starFile
        path: Shell.Caching.getCacheDir("wallpaper") + "/favorites.txt"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.readStars(text())
        onLoadFailed: root.readStars("")
    }

    function readStars(text) {
        const names = text.split("\n").map(name => name.trim()).filter(name => name !== "");
        const all = {};
        for (const name of names) all[Cards.bare(name)] = true;
        starred = names;
        stars = all;
    }

    // A picture on Wallhaven has one when the file it was saved as has one
    function hasStar(item) {
        return item !== null && stars[Cards.bare(item.online ? item.full : item.path)] === true;
    }

    function toggleStar(item) {
        const name = Cards.bare(item.path);
        const names = starred.filter(other => Cards.bare(other) !== name);
        if (names.length === starred.length) names.unshift(item.path.split("/").pop());
        const text = names.join("\n") + "\n";
        readStars(text);
        starFile.setText(text);
    }
}
