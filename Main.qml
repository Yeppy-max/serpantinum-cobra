import QtQuick
import Quickshell
import qs as Shell
import qs.sdk
import "core"
import "lib/Cards.js" as Cards

// Everything that has to live longer than the deck: the wallpapers, the search, the themes and the widget profiles.
PluginMain {
    id: root

    readonly property string script: plugin.path + "/cobra.py"
    property bool ready: false

    readonly property alias library: library
    readonly property alias online: online
    readonly property alias engine: engine
    readonly property alias looks: looks
    readonly property alias profiles: profiles

    readonly property var screens: Quickshell.screens.map(screen => screen.name)

    // The deck picks up where it was closed
    property string tab: "local"
    property string query: ""
    property string sorting: "name"
    property var tint: null
    // The card in the middle, for each tab
    property var chosen: ({})

    // A line for the deck, such as "ffmpeg is not installed"
    property string trouble: ""
    signal troubled()

    function setting(key, otherwise) {
        const value = plugin ? plugin.setting(key, otherwise) : otherwise;
        return value === undefined || value === null ? otherwise : value;
    }

    function complain(code, detail) {
        plugin.log.warn(code);
        trouble = plugin.t("err_" + code, code) + (detail ? ": " + detail : "");
        troubled();
        // Your own command runs without the deck too, and then nobody would see why the wallpaper stays
        if (code === "command_failed" && !plugin.windows.isOpen("deck")) plugin.notify(plugin.name, trouble);
    }

    // Runs cobra.py once. done always gets an object. What went wrong is shown before.
    function ask(argv, done) {
        const started = plugin.exec(["python3", script].concat(argv), (code, out, err) => {
            let answer;
            try {
                answer = JSON.parse(out.trim().split("\n").pop());
            } catch (e) {
                answer = { error: code === -1 ? "no_python" : "broken", detail: err };
            }
            if (answer.error) {
                plugin.log.warn("cobra.py " + argv[0] + ": " + answer.error + " " + (answer.detail || ""));
                complain(answer.error, answer.error === "command_failed" ? answer.detail : "");
            }
            done(answer);
        });
        if (!started) {
            complain("no_exec");
            done({ error: "no_exec" });
        }
    }

    onLoaded: {
        sorting = setting("sorting", "name");
        if (setting("remember", false)) {
            const last = setting("last", {});
            tab = ["local", "stars", "online"].includes(last.tab) ? last.tab : "local";
            query = String(last.query || "");
            tint = last.tint || null;
        }
        ready = true;
        library.rescan();
        looks.readThemes();
        looks.followSun();
        profiles.compare();
        engine.resend();
    }

    onUnloading: {
        library.stop();
        engine.handBack();
    }

    function rememberDeck() {
        if (setting("remember", false)) plugin.setSetting("last", { tab: tab, query: query, tint: tint });
    }

    // The monitors that get the next wallpaper: those chosen before, or all
    readonly property var targets: {
        const wanted = setting("targets", []).filter(name => screens.includes(name));
        return wanted.length > 0 ? wanted : screens;
    }

    // Puts a wallpaper on the chosen monitors. One from Wallhaven is downloaded first.
    function apply(item, done) {
        if (item.online) {
            online.take(item, path => done(path !== "" && engine.put(path, targets)));
        } else {
            done(engine.put(item.path, targets));
        }
    }

    Library { id: library; host: root }
    Online { id: online; host: root }
    Engine { id: engine; host: root }
    Looks { id: looks; host: root }
    Profiles {
        id: profiles
        host: root
        onChoose: if (!root.plugin.windows.isOpen("deck")) root.plugin.windows.open("choose")
    }

    Ipc {
        function rescan(): string {
            library.rescan();
            return "ok";
        }

        // A wallpaper by chance, from the favourites if you say so
        function random(from: string): string {
            const items = from === "favourites" ? library.items.filter(library.hasStar) : library.items;
            if (items.length === 0) return "error: no wallpapers";
            if (!plugin.permissions.has("wallpaper")) return "error: changing the wallpaper is switched off";
            const item = items[Math.floor(Math.random() * items.length)];
            root.apply(item, () => {});
            return item.path;
        }

        function mode(name: string): string {
            if (!["dark", "light", "auto"].includes(name)) return "error: dark, light or auto";
            if (!looks.allowed) return "error: changing the theme is switched off";
            looks.setMode(name);
            return name;
        }

        function profiles(): string {
            return root.profiles.profiles.map(profile => profile.name).join("\n");
        }

        // Puts a widget profile on every monitor it has a layout for
        function profile(name: string): string {
            const found = root.profiles.profiles.find(other => other.name.toLowerCase() === String(name).toLowerCase());
            if (!found) return "error: no such profile";
            for (const screen of root.screens) root.profiles.apply(found.id, screen);
            return found.name;
        }
    }
}
