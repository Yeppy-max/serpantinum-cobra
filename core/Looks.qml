import QtQuick
import Quickshell.Io
import qs as Shell
import "../lib/Colour.js" as Colour
import "../lib/Sun.js" as Sun

// The colours of the shell: from the wallpaper, or from a theme. Themes are those of Serpantinum, in its folders and its format,
// so what is made here is in Settings → Theme too, and the other way round.
Item {
    id: root

    required property var host
    readonly property var plugin: host.plugin
    readonly property bool allowed: plugin.permissions.has("theme-control") && plugin.permissions.has("shell-settings")

    readonly property var config: (Shell.Config.rawSettings || {}).theme || {}
    readonly property bool fromWallpaper: config.matugen !== undefined ? config.matugen === true : true
    readonly property string scheme: String(config.schemeType || "scheme-tonal-spot").replace(/^scheme-/, "")
    readonly property string theme: fromWallpaper ? "" : String(config.activePreset || "")
    // What is on the screen: a theme is light or dark by itself
    readonly property string shown: fromWallpaper ? (config.mode === "light" ? "light" : "dark") : Shell.Matugen.modeOfColors(config.colors)
    readonly property bool automatic: host.setting("sunMode", false)

    readonly property var schemes: ["tonal-spot", "vibrant", "expressive", "fidelity", "content", "fruit-salad", "rainbow", "neutral", "monochrome"]

    property var builtIn: []
    property var own: []
    readonly property string ownFolder: Shell.Caching.stateDir + "/themes"

    function may() {
        if (!allowed) host.complain("no_theme");
        return allowed;
    }

    function save(changes) {
        Shell.AppTheming.requestColorSchemeSync();
        Shell.Config.updateJsonBulk(changes);
        Shell.Config.flushWrite();
    }

    function useWallpaper(scheme) {
        if (may()) save({ "theme.matugen": true, "theme.activePreset": "Matugen", "theme.schemeType": "scheme-" + scheme });
    }

    function useTheme(theme) {
        if (may()) save({ "theme.matugen": false, "theme.activePreset": theme.name, "theme.colors": theme.colors });
    }

    // Light and dark

    function setMode(mode) {
        if (!may()) return;
        plugin.setSetting("sunMode", mode === "auto");
        if (mode !== "auto") save({ "theme.mode": mode });
    }

    function followSun() {
        sunset.stop();
        if (!automatic || !allowed) return;
        const place = plugin.location;
        const sun = Sun.now(new Date(), place ? place.latitude : NaN, place ? place.longitude : NaN);
        const mode = sun.light ? "light" : "dark";
        if (config.mode !== mode) save({ "theme.mode": mode });
        // At most an hour, because a computer that sleeps does not count the time
        sunset.interval = Math.max(1000, Math.min(3600000, sun.next.getTime() - Date.now() + 1000));
        sunset.start();
    }

    // Later, because this comes while the shell is still storing the switch. Storing the mode in the middle of
    // that would be undone by the rest of it.
    onAutomaticChanged: Qt.callLater(followSun)

    Timer {
        id: sunset
        onTriggered: root.followSun()
    }

    // Themes

    function readThemes() {
        host.ask(["themes", "--", Shell.Caching.serpantinumDir + "/assets/themes", ownFolder], answer => {
            if (!answer.themes) return;
            builtIn = answer.themes[0];
            own = answer.themes[1];
        });
    }

    // The same names as the shell allows. An ă becomes an a instead of nothing.
    function fileName(name) {
        return String(name).normalize("NFD").replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
    }

    function saveTheme(name, colours, before) {
        const file = fileName(name);
        if (file === "") return "theme_no_name";
        if (builtIn.some(theme => theme.name.toLowerCase() === file.toLowerCase())) return "theme_taken";
        if (file !== before && own.some(theme => theme.name.toLowerCase() === file.toLowerCase())) return "theme_taken";
        const theme = { name: file, colors: colours, isCustom: true, category: "user" };
        Shell.Caching.getStateDir("themes");
        writer.path = ownFolder + "/" + file + ".json";
        writer.setText(JSON.stringify(theme, null, 2) + "\n");
        if (before && before !== file) removeTheme(before);
        own = own.filter(other => other.name !== file).concat([theme]);
        useTheme(theme);
        return "";
    }

    function removeTheme(name) {
        const file = fileName(name);
        if (file === "" || !own.some(theme => theme.name === name)) return;
        plugin.exec(["rm", "-f", "--", ownFolder + "/" + file + ".json"], null);
        own = own.filter(theme => theme.name !== name);
    }

    FileView {
        id: writer
        preload: false
        printErrors: false
        atomicWrites: true
        onSaveFailed: root.host.complain("write_failed")
    }

    // The colours the shell has right now, as a start for a new theme. Those from a wallpaper are roles and not hues,
    // and their yellow may be a dark green, so then only the three that matter are taken.
    function current() {
        const out = {};
        for (const key of fromWallpaper ? ["base", "text", "mauve"] : Colour.KEYS) {
            const slot = ["text", "subtext0", "subtext1"].indexOf(key) >= 0 ? "_" + key : key;
            out[key] = String(plugin.theme[slot]).slice(0, 7);
        }
        return out;
    }

    // What matugen makes of a picture, in all its schemes. File of the thumbnail -> schemes.
    property var tried: ({})

    function tryOn(item) {
        if (!item || item.thumbFile === "" || tried[item.thumbFile] !== undefined) return;
        remember(item.thumbFile, null);
        host.ask(["schemes", "--cache", plugin.cacheDir, "--", item.thumbFile], answer => remember(item.thumbFile, answer.schemes || {}));
    }

    function remember(file, schemes) {
        const all = Object.assign({}, tried);
        all[file] = schemes;
        tried = all;
    }

    // Themes of other people: the colours of the presets on the website of Serpantinum

    property var shared: []
    property string next: ""
    property bool sharedBusy: false
    property string sharedTrouble: ""
    property int sharedTurn: 0
    property string wanted: ""

    // Names from the internet: a button of the shell would draw what looks like HTML
    function plain(name) {
        return String(name || "").replace(/[<>&]/g, "").slice(0, 60);
    }

    function askShared(query, more) {
        const mine = ++sharedTurn;
        if (!more) {
            shared = [];
            next = "";
        }
        sharedTrouble = "";
        const address = Shell.CommunityPresets.apiBase + "/v1/presets?sort=popular&q=" + encodeURIComponent(query) + (more && next !== "" ? "&cursor=" + encodeURIComponent(next) : "");
        sharedBusy = plugin.fetch(address, {}, (status, text, json) => {
            if (mine !== sharedTurn) return;
            sharedBusy = false;
            if (status !== 200 || !json || !Array.isArray(json.presets)) {
                sharedTrouble = "offline";
                return;
            }
            shared = shared.concat(json.presets.filter(preset => preset && Array.isArray(preset.accent)).map(preset => ({
                id: String(preset.id), name: plain(preset.name), author: plain((preset.author || {}).login), accent: preset.accent.filter(Colour.valid)
            })));
            next = String(json.next || "");
        });
        if (!sharedBusy) sharedTrouble = "no_network";
    }

    function useShared(preset) {
        if (!may() || !/^[a-z0-9]{6,32}$/.test(preset.id)) return;
        wanted = preset.id;
        const sent = plugin.fetch(Shell.CommunityPresets.apiBase + "/v1/presets/" + preset.id, {}, (status, text, json) => {
            if (wanted !== preset.id) return;
            wanted = "";
            const palette = status === 200 && json ? json.palette || (json.preset || {}).palette : null;
            if (palette && Colour.KEYS.every(key => Colour.valid(palette[key]))) {
                const colours = {};
                for (const key of Colour.KEYS) colours[key] = palette[key];
                useTheme({ name: preset.name, colors: colours });
            } else {
                host.complain("offline");
            }
        });
        if (!sent) {
            wanted = "";
            host.complain("no_network");
        }
    }
}
