.pragma library

// Colours are "#rrggbb" everywhere in here.

const ROLES = ["primary", "secondary", "tertiary", "container", "surface"];

// The names a theme of Serpantinum has to have, in groups for the editor
const GROUPS = [
    { id: "back", keys: ["base", "mantle", "crust", "surface0", "surface1", "surface2"] },
    { id: "words", keys: ["text", "subtext0", "subtext1", "overlay0", "overlay1", "overlay2"] },
    { id: "accents", keys: ["mauve", "blue", "sapphire", "teal", "green", "yellow", "peach", "red", "maroon", "pink"] }
];
const KEYS = GROUPS.reduce((all, group) => all.concat(group.keys), []);

function valid(value) {
    return typeof value === "string" && /^#[0-9a-fA-F]{6}$/.test(value);
}

function split(hex) {
    return [1, 3, 5].map(at => parseInt(hex.slice(at, at + 2), 16) / 255);
}

function join(r, g, b) {
    return "#" + [r, g, b].map(part => Math.round(Math.max(0, Math.min(1, part)) * 255).toString(16).padStart(2, "0")).join("");
}

function toHsl(hex) {
    const [r, g, b] = split(hex);
    const high = Math.max(r, g, b);
    const low = Math.min(r, g, b);
    const l = (high + low) / 2;
    const d = high - low;
    if (d === 0) return { h: 0, s: 0, l: l };
    const h = high === r ? (g - b) / d + (g < b ? 6 : 0) : high === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return { h: h * 60, s: d / (1 - Math.abs(2 * l - 1)), l: l };
}

function fromHsl(h, s, l) {
    const a = s * Math.min(l, 1 - l);
    const part = n => {
        const k = (n + (((h % 360) + 360) % 360) / 30) % 12;
        return l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1));
    };
    return join(part(0), part(8), part(4));
}

function mix(a, b, share) {
    const x = split(a);
    const y = split(b);
    return join(...x.map((part, at) => part * (1 - share) + y[at] * share));
}

function light(hex) {
    const [r, g, b] = split(hex).map(part => part <= 0.04045 ? part / 12.92 : Math.pow((part + 0.055) / 1.055, 2.4));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrast(a, b) {
    const x = light(a);
    const y = light(b);
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}

// The one of the two that can be read on top of back
function readable(back, one, other) {
    return contrast(back, one) >= contrast(back, other) ? one : other;
}

// How far two hues are apart, 0 to 180
function gap(a, b) {
    const d = Math.abs(a - b) % 360;
    return d > 180 ? 360 - d : d;
}

// The six colours a card is painted with. Without matugen they are made from the colour of the picture.
function dress(item, mode) {
    const own = item.palette && item.palette[mode];
    if (own && !item.grey) return own;
    const h = item.grey ? 0 : item.hue || 0;
    const s = item.grey ? 0 : 1;
    return mode === "light"
        ? { primary: fromHsl(h, 0.45 * s, 0.36), secondary: fromHsl(h, 0.2 * s, 0.4), tertiary: fromHsl(h + 60, 0.3 * s, 0.4), container: fromHsl(h, 0.7 * s, 0.86), surface: fromHsl(h, 0.3 * s, 0.93), text: fromHsl(h, 0.1 * s, 0.11) }
        : { primary: fromHsl(h, 0.7 * s, 0.8), secondary: fromHsl(h, 0.25 * s, 0.76), tertiary: fromHsl(h + 60, 0.4 * s, 0.78), container: fromHsl(h, 0.45 * s, 0.3), surface: fromHsl(h, 0.14 * s, 0.13), text: fromHsl(h, 0.12 * s, 0.9) };
}

// How well the picture fits the hue, 0 for exactly, or -1 when it does not. filter: { hue, width, roles }
function match(item, filter) {
    if (item.grey || item.hue === undefined) return -1;
    let best = -1;
    for (const role of filter.roles) {
        const hex = item.palette ? item.palette.dark[role] : role === "primary" ? item.colour : "";
        if (!valid(hex)) continue;
        const colour = toHsl(hex);
        if (colour.s < 0.05) continue;
        // The main colour is what people see. The others count, but come after it.
        const far = gap(colour.h, filter.hue);
        if (far > filter.width) continue;
        const score = far + ROLES.indexOf(role) * 8;
        if (best < 0 || score < best) best = score;
    }
    // What the picture itself shows most, whatever the palette made of it
    const far = gap(item.hue, filter.hue);
    if (filter.roles.indexOf("primary") >= 0 && far <= filter.width && (best < 0 || far < best)) best = far;
    return best;
}

// Fills in a whole theme from the few colours that matter: { base, text, mauve, ... }
function complete(seed) {
    const base = valid(seed.base) ? seed.base : "#1e1e2e";
    const dark = light(base) < 0.2;
    const text = valid(seed.text) ? seed.text : dark ? "#e6e6ec" : "#22222a";
    const accent = valid(seed.mauve) ? seed.mauve : dark ? "#b9a6f5" : "#6a4bd1";
    const tone = toHsl(accent);
    const s = Math.max(0.35, Math.min(0.85, tone.s));
    const l = dark ? 0.74 : 0.42;
    const edge = dark ? "#000000" : "#ffffff";
    const out = {
        base: base, mantle: mix(base, dark ? edge : text, dark ? 0.18 : 0.04), crust: mix(base, dark ? edge : text, dark ? 0.32 : 0.08),
        surface0: mix(base, text, 0.09), surface1: mix(base, text, 0.17), surface2: mix(base, text, 0.25),
        overlay0: mix(base, text, 0.4), overlay1: mix(base, text, 0.5), overlay2: mix(base, text, 0.6),
        text: text, subtext0: mix(base, text, 0.74), subtext1: mix(base, text, 0.86),
        mauve: accent, blue: fromHsl(218, s, l), sapphire: fromHsl(198, s, l), teal: fromHsl(172, s * 0.8, l), green: fromHsl(120, s * 0.7, l),
        yellow: fromHsl(44, s, dark ? 0.76 : 0.38), peach: fromHsl(22, s, l), red: fromHsl(350, s, dark ? 0.72 : 0.45),
        maroon: fromHsl(356, s * 0.7, l), pink: fromHsl(316, s, dark ? 0.8 : 0.5)
    };
    for (const key of KEYS) if (valid(seed[key])) out[key] = seed[key].toLowerCase();
    return out;
}

// What the terminal gets from a theme. The same choice as the shell makes when it writes the colours of the terminals.
function terminal(colours) {
    const all = ["crust", "red", "green", "yellow", "blue", "pink", "teal", "text", "overlay0", "maroon", "green", "yellow", "blue", "mauve", "teal", "text"];
    return all.map(key => colours[key]);
}

// Which pairs of a theme are too close to read
function unreadable(colours) {
    const pairs = [["text", "base", 4.5], ["text", "surface0", 4.5], ["subtext0", "base", 3], ["mauve", "base", 3]];
    return pairs.filter(pair => contrast(colours[pair[0]], colours[pair[1]]) < pair[2]).map(pair => [pair[0], pair[1]]);
}
