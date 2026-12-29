import QtQuick
import Quickshell
import Quickshell.Io
import qs as Shell
import "../lib/Layouts.js" as Layouts

// Layouts of desktop widgets with a name, tied to wallpapers. When a wallpaper changes, only the monitor
// it changed on gets another layout. Whatever was there before goes into the backups first.
Item {
    id: root

    required property var host
    readonly property var plugin: host.plugin
    readonly property bool allowed: plugin.permissions.has("shell-settings")
    readonly property bool automatic: host.setting("autoProfiles", true)

    property var state: Layouts.clean(null)
    readonly property var profiles: state.profiles
    readonly property var backups: state.backups

    // Wallpaper of every monitor as it was seen last. The first one after a start is only remembered:
    // the shell puts it back by itself, and the layout with it.
    property var seen: ({})
    // Two or more profiles fit: { screens, wallpaper, profiles }. Monitors with the same choice are asked about together.
    property var questions: []
    readonly property var question: questions.length > 0 ? questions[0] : null

    signal choose()

    Shell.JsonStateFile {
        id: file
        path: root.plugin.dataDir + "/profiles.json"
        onLoaded: json => root.state = Layouts.clean(JSON.parse(json))
    }

    function keep(next) {
        state = next;
        file.save(next);
    }

    function screen(name) {
        return Quickshell.screens.find(other => other.name === name) || null;
    }

    FileView {
        id: layoutFile
        blockAllReads: true
        printErrors: false
    }

    // The widgets that are on a monitor now, or null when that cannot be read
    function read(name) {
        const on = screen(name);
        if (!on) return null;
        layoutFile.path = Shell.Caching.getStateDir("widgets/" + name.replace(/[^a-zA-Z0-9_-]/g, "_")) + "/layout.json";
        layoutFile.reload();
        let widgets = [];
        const text = layoutFile.text();
        if (text && text.trim() !== "") {
            try {
                widgets = JSON.parse(text) || [];
            } catch (e) {
                plugin.log.warn("The layout of " + name + " cannot be read: " + e);
                return null;
            }
        }
        return { width: on.width, height: on.height, widgets: Array.isArray(widgets) ? widgets : [] };
    }

    function may() {
        if (!allowed) host.complain("no_layout");
        return allowed;
    }

    // Saves what is on the monitors now. With an id, that profile gets the new layout, and those of other monitors stay.
    function snapshot(name, screens, id) {
        if (!may()) return "";
        const old = profiles.find(profile => profile.id === id);
        const layouts = old ? Object.assign({}, old.screens) : {};
        for (const on of screens) {
            const layout = read(on);
            if (layout) layouts[on] = layout;
        }
        if (Object.keys(layouts).length === 0) return "";
        const profile = { id: old ? old.id : "p" + Date.now().toString(36), name: name.trim() || (old ? old.name : plugin.t("profile")), time: Date.now(), screens: layouts };
        keep(Layouts.put(state, profile));
        return profile.id;
    }

    function rename(id, name) {
        const old = profiles.find(profile => profile.id === id);
        if (!old || name.trim() === "") return;
        keep(Object.assign({}, state, { profiles: profiles.map(profile => profile === old ? Object.assign({}, old, { name: name.trim() }) : profile) }));
    }

    function remove(id) {
        keep(Layouts.drop(state, id));
    }

    function tie(id, wallpaper, screen, on) {
        keep(Layouts.tie(state, id, wallpaper, screen, on));
    }

    function apply(id, name) {
        const profile = profiles.find(other => other.id === id);
        const layout = profile ? Layouts.layoutFor(profile, name) : null;
        if (layout && may()) change(name, layout);
    }

    function change(name, layout) {
        const on = screen(name);
        const now = read(name);
        // Without a backup nothing is touched
        if (!on || !now) return;
        const widgets = Layouts.fit(layout.widgets, layout, { width: on.width, height: on.height });
        if (Layouts.same(widgets, now.widgets)) return;
        keep(Layouts.backUp(state, name, now, Date.now()));
        if (widgets.length > 0) Shell.WidgetSync.applyPreset(name, widgets, true);
        else Shell.WidgetSync.clearWidgets(name);
    }

    function restore(at) {
        const backup = backups[at];
        if (backup && may()) change(backup.screen, backup.layout);
    }

    Connections {
        target: Shell.Wallpaper
        function onScreenWallpaperPathsChanged() {
            root.compare();
        }
    }

    function compare() {
        const paths = Shell.Wallpaper.screenWallpaperPaths;
        for (const name in paths) {
            const before = seen[name];
            if (paths[name] === "" || before === paths[name]) continue;
            seen[name] = paths[name];
            if (before !== undefined && automatic && allowed) follow(name, paths[name]);
        }
    }

    function follow(name, wallpaper) {
        const fitting = Layouts.candidates(state, wallpaper, name).map(profile => ({ id: profile.id, name: profile.name }));
        // What was asked about this monitor before is about another wallpaper
        let open = questions.map(old => Object.assign({}, old, { screens: old.screens.filter(screen => screen !== name) })).filter(old => old.screens.length > 0);
        if (fitting.length > 1) {
            const twin = open.find(old => old.wallpaper === wallpaper && JSON.stringify(old.profiles) === JSON.stringify(fitting));
            if (twin) twin.screens.push(name);
            else open = open.concat([{ screens: [name], wallpaper: wallpaper, profiles: fitting }]);
        }
        questions = open;
        if (fitting.length === 1) apply(fitting[0].id, name);
        else if (fitting.length > 1) choose();
    }

    function answer(id) {
        if (question && id !== "") for (const name of question.screens) apply(id, name);
        questions = questions.slice(1);
    }
}
