import QtQuick
import Quickshell
import "../lib/Colour.js" as Colour

// Wallhaven: searching, further pages, and the two kinds of downloads. One is kept in your folder,
// the other only for looking, in a cache with a limit.
Item {
    id: root

    required property var host
    readonly property var plugin: host.plugin

    property var items: []
    property string query: ""
    property int page: 0
    property int pages: 1
    property int total: 0
    property string seed: ""
    property bool busy: false
    property string trouble: ""
    property bool asked: false
    // Address -> file in the cache
    property var looks: ({})
    property var loading: ({})

    readonly property string server: Quickshell.env("COBRA_WALLHAVEN") || "https://wallhaven.cc"
    readonly property string key: String(host.setting("key", "")).trim()
    readonly property bool sharp: host.setting("sharp", true)

    readonly property var sortings: ["date_added", "toplist", "hot", "views", "favorites", "relevance", "random"]
    readonly property var ranges: ["1d", "3d", "1w", "1M", "3M", "6M", "1y"]
    readonly property var resolutions: ["1920x1080", "2560x1080", "2560x1440", "2560x1600", "3440x1440", "3840x1600", "3840x2160", "5120x1440", "5120x2880", "7680x4320", "1080x1920", "1440x2560"]
    readonly property var shapes: ["16x9", "16x10", "21x9", "32x9", "9x16", "10x16", "1x1"]
    readonly property var usual: ({
        general: true, anime: true, people: true, sfw: true, sketchy: false, nsfw: false,
        sorting: "date_added", order: "desc", range: "1M", size: "any", resolution: "1920x1080", ratios: []
    })
    readonly property var wishes: Object.assign({}, usual, host.setting("wallhaven", {}))

    property int turn: 0

    function wish(key, value) {
        const all = Object.assign({}, host.setting("wallhaven", {}));
        if (JSON.stringify(value) === JSON.stringify(usual[key])) delete all[key];
        else all[key] = value;
        plugin.setSetting("wallhaven", all);
        later.restart();
    }

    // Several filters are often changed in a row
    Timer {
        id: later
        interval: 500
        onTriggered: root.search(root.query)
    }

    function address(at) {
        const on = value => value ? "1" : "0";
        const w = wishes;
        const grown = w.nsfw && key !== "";
        const categories = on(w.general) + on(w.anime) + on(w.people);
        const purity = on(w.sfw) + on(w.sketchy) + on(grown);
        const parts = {
            q: query, page: at, sorting: w.sorting, order: w.order,
            categories: categories === "000" ? "111" : categories, purity: purity === "000" ? "100" : purity
        };
        if (w.sorting === "toplist") parts.topRange = w.range;
        if (w.size === "least") parts.atleast = w.resolution;
        if (w.size === "exact") parts.resolutions = w.resolution;
        if (w.ratios.length > 0) parts.ratios = w.ratios.join(",");
        if (w.sorting === "random" && at > 1 && seed !== "") parts.seed = seed;
        return server + "/api/v1/search?" + Object.keys(parts).filter(name => parts[name] !== "")
            .map(name => name + "=" + encodeURIComponent(parts[name])).join("&");
    }

    function search(text) {
        query = text.trim();
        asked = true;
        turn++;
        busy = false;
        items = [];
        page = 0;
        pages = 1;
        total = 0;
        seed = "";
        more();
    }

    function more() {
        if (busy || page >= pages) return;
        const mine = turn;
        const at = page + 1;
        trouble = "";
        // The key goes into a header, because addresses end up in logs
        busy = plugin.fetch(address(at), { headers: key !== "" ? { "X-API-Key": key } : {}, timeout: 20000 }, (status, text, json) => {
            if (mine !== turn) return;
            busy = false;
            if (status !== 200 || !json || !Array.isArray(json.data)) {
                trouble = status === 401 ? "bad_key" : status === 429 ? "too_many" : "offline";
                return;
            }
            const meta = json.meta || {};
            page = at;
            pages = Number(meta.last_page) || at;
            total = Number(meta.total) || json.data.length;
            seed = String(meta.seed || "");
            const known = {};
            for (const item of items) known[item.id] = true;
            items = items.concat(json.data.map(prepare).filter(item => item !== null && !known[item.id]));
        });
        if (!busy) trouble = "no_network";
    }

    function prepare(raw) {
        if (!raw || !/^[a-z0-9]+$/i.test(raw.id) || !raw.thumbs) return null;
        const colours = (raw.colors || []).filter(Colour.valid);
        // The strongest of the five colours, unless all of them are nearly grey
        let main = colours[0] || "#808080";
        let best = 0;
        colours.forEach((hex, at) => {
            const c = Colour.toHsl(hex);
            const weight = c.s * (1 - Math.abs(2 * c.l - 1)) * (1 - at * 0.12);
            if (weight > best) {
                best = weight;
                main = hex;
            }
        });
        return {
            id: "wallhaven-" + raw.id, path: "", online: true, title: raw.id, folder: String(raw.category || ""),
            thumb: String(raw.thumbs.large || raw.thumbs.original || ""), thumbFile: "", full: String(raw.path || ""), page: server + "/w/" + raw.id,
            w: Number(raw.dimension_x) || 0, h: Number(raw.dimension_y) || 0, hue: Math.round(Colour.toHsl(main).h), grey: best < 0.08, colour: main,
            palette: null, time: 0, bytes: Number(raw.file_size) || 0, video: false,
            likes: Number(raw.favorites) || 0, views: Number(raw.views) || 0, purity: String(raw.purity || "sfw")
        };
    }

    // Loads the whole picture for looking at it. The card and the preview take it from looks.
    function look(item) {
        if (!sharp || !item || !item.online || looks[item.full] || loading[item.full]) return;
        loading[item.full] = true;
        const limit = String(Math.round(host.setting("cacheLimit", 300)));
        host.ask(["fetch", "--cache", plugin.cacheDir + "/wallhaven", "--limit", limit, "--", item.full], answer => {
            delete loading[item.full];
            if (!answer.file) return;
            const all = Object.assign({}, looks);
            all[item.full] = answer.file;
            looks = all;
        });
    }

    // Puts the picture into your folder. done gets the path, or nothing when it failed.
    function take(item, done) {
        const file = host.library.downloads + "/" + item.full.split("/").pop();
        host.ask(["fetch", "--to", file, "--", item.full], answer => {
            if (answer.new) host.library.rescan();
            done(answer.file || "");
        });
    }
}
