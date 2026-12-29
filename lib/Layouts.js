.pragma library

// Profiles of desktop widgets:
// profiles: [{ id, name, time, screens: { name: { width, height, widgets } } }]
// links:    [{ wallpaper, screen, profile }], where screen is the name of a monitor or "*"

const KEEP = 20;

// The layout of a profile for this monitor: its own, or the only one there is
function layoutFor(profile, screen) {
    if (profile.screens[screen]) return profile.screens[screen];
    const names = Object.keys(profile.screens);
    return names.length === 1 ? profile.screens[names[0]] : null;
}

// What is tied to this wallpaper on this monitor. A tie to the monitor itself goes before one to all of them.
function candidates(state, wallpaper, screen) {
    const here = state.links.filter(link => link.wallpaper === wallpaper && (link.screen === screen || link.screen === "*"));
    const own = here.filter(link => link.screen === screen);
    const seen = {};
    return (own.length > 0 ? own : here)
        .map(link => state.profiles.find(profile => profile.id === link.profile))
        .filter(profile => profile && layoutFor(profile, screen) && !seen[profile.id] && (seen[profile.id] = true));
}

function tied(state, profile, wallpaper) {
    return state.links.filter(link => link.profile === profile && link.wallpaper === wallpaper).map(link => link.screen);
}

function tie(state, profile, wallpaper, screen, on) {
    const links = state.links.filter(link => !(link.profile === profile && link.wallpaper === wallpaper && link.screen === screen));
    if (on) links.push({ wallpaper: wallpaper, screen: screen, profile: profile });
    return Object.assign({}, state, { links: links });
}

function put(state, profile) {
    const profiles = state.profiles.filter(other => other.id !== profile.id).concat([profile]);
    return Object.assign({}, state, { profiles: profiles });
}

function drop(state, id) {
    return Object.assign({}, state, { profiles: state.profiles.filter(profile => profile.id !== id), links: state.links.filter(link => link.profile !== id) });
}

// The same widgets in the same places, whatever ids they were given
function same(a, b) {
    const plain = widgets => JSON.stringify(widgets.map(widget => Object.assign({}, widget, { wId: "", id: "" })));
    return plain(a) === plain(b);
}

function backUp(state, screen, layout, time) {
    // Twice the same is once enough
    const last = state.backups.find(backup => backup.screen === screen);
    if (last && same(last.layout.widgets, layout.widgets)) return state;
    return Object.assign({}, state, { backups: [{ screen: screen, time: time, layout: layout }].concat(state.backups).slice(0, KEEP) });
}

function number(value, otherwise) {
    const n = parseFloat(value);
    return isFinite(n) ? n : otherwise;
}

// Moves the widgets to a monitor of another size. Each keeps its distance to the edges that are nearest,
// and its shape. A widget as wide or as high as the screen stays so.
function fit(widgets, from, to) {
    const same = !from || !from.width || !from.height || from.width === to.width && from.height === to.height;
    const scale = same ? 1 : Math.min(to.width / from.width, to.height / from.height);
    return widgets.map((widget, at) => {
        const out = Object.assign({}, widget, { wId: "w_" + Date.now() + "_" + at + "_" + Math.floor(Math.random() * 1000) });
        delete out.id;
        if (same) return out;
        const w = number(widget.wWidth, 250);
        const h = number(widget.wHeight, 120);
        out.wWidth = widget.stretchWidth ? to.width : Math.round(w * scale);
        out.wHeight = widget.stretchHeight ? to.height : Math.round(h * scale);
        const slide = (start, size, before, after, next) => {
            const room = before - size;
            return Math.round(room > 1 ? start / room * (after - next) : 0);
        };
        out.wX = widget.stretchWidth ? 0 : slide(number(widget.wX, 0), w, from.width, to.width, out.wWidth);
        out.wY = widget.stretchHeight ? 0 : slide(number(widget.wY, 0), h, from.height, to.height, out.wHeight);
        return out;
    });
}

// Whatever is in the file, the rest of the plugin gets something it can work with
function clean(state) {
    const list = value => Array.isArray(value) ? value : [];
    const object = value => value && typeof value === "object" && !Array.isArray(value);
    state = object(state) ? state : {};
    const layout = value => object(value) && Array.isArray(value.widgets);
    return {
        profiles: list(state.profiles).filter(profile => object(profile) && typeof profile.id === "string" && typeof profile.name === "string"
            && object(profile.screens) && Object.keys(profile.screens).every(name => layout(profile.screens[name]))),
        links: list(state.links).filter(link => object(link) && typeof link.wallpaper === "string" && typeof link.screen === "string" && typeof link.profile === "string"),
        backups: list(state.backups).filter(backup => object(backup) && typeof backup.screen === "string" && layout(backup.layout)).slice(0, KEEP)
    };
}
