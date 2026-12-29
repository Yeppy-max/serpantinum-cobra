import QtQuick
import qs as Shell

// Puts wallpapers on the monitors. The shell always gets them first, because its lock screen, its colours and its
// own picker need them. With an engine of your own, the shell's picture is taken away once yours is up.
Item {
    id: root

    required property var host
    readonly property var plugin: host.plugin

    readonly property bool own: host.setting("engine", "shell") === "own" && command.trim() !== ""
    readonly property string command: String(host.setting("command", ""))
    readonly property string hook: String(host.setting("hook", ""))
    property bool handedOver: false
    property var pending: ({})

    onOwnChanged: own ? resend() : handBack()
    onCommandChanged: if (own) resend()

    // screens: names of monitors
    function put(path, screens) {
        if (!plugin.permissions.has("wallpaper")) {
            host.complain("no_wallpaper");
            return false;
        }
        for (const name of screens) Shell.Wallpaper.setWallpaper(name, path, "");
        return true;
    }

    // Everything that changes a wallpaper comes through here: this plugin, the shell's picker and its slide show
    Connections {
        target: Shell.Wallpaper
        function onWallpaperChanged(screenName, path) {
            if (!root.own && root.hook.trim() === "") return;
            for (const name of screenName === "all" ? root.host.screens : [screenName]) root.pending[name] = path;
            gather.restart();
        }
    }

    Timer {
        id: gather
        interval: 60
        onTriggered: root.flush()
    }

    function flush() {
        const byPath = {};
        for (const name in pending) (byPath[pending[name]] = byPath[pending[name]] || []).push(name);
        pending = {};
        for (const path in byPath) {
            if (own) run(command, path, byPath[path], () => runHook(path, byPath[path]));
            else runHook(path, byPath[path]);
        }
    }

    function runHook(path, screens) {
        if (own) {
            handedOver = true;
            veil();
        }
        if (hook.trim() !== "") run(hook, path, screens, () => {});
    }

    function run(line, path, screens, done) {
        const outputs = [];
        for (const name of screens) outputs.push("--output", name);
        host.ask(["run", "--path", path].concat(outputs, ["--", line]), answer => {
            if (answer.ok) done();
        });
    }

    // After the start of the shell, or when the engine was just switched on
    function resend() {
        if (!own || !host.ready) return;
        for (const name of host.screens) {
            const path = Shell.Wallpaper.getWallpaperPath(name);
            if (path !== "") pending[name] = path;
        }
        gather.restart();
    }

    function handBack() {
        handedOver = false;
        veil();
    }

    function veil() {
        for (const name in Shell.Wallpaper.engines) {
            const engine = Shell.Wallpaper.engines[name];
            if (engine) engine.visible = !handedOver;
        }
    }

    Connections {
        target: Shell.Wallpaper
        // A monitor that was plugged in
        function onEnginesChanged() {
            if (root.handedOver) root.veil();
        }
    }
}
