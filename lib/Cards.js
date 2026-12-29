.pragma library
.import "Colour.js" as Colour

const SORTS = ["name", "colour", "newest"];

// The name of the file without its ending. The favourites of the shell go by it.
function bare(path) {
    return String(path).split("/").pop().replace(/\.(jpg|jpeg|png|webp|gif|bmp|avif|mp4|mkv|mov|webm)$/i, "");
}

// "north-wind_02" is a file, "North wind 02" is a title
function title(path) {
    const words = bare(path).replace(/[-_.]+/g, " ").replace(/\s+/g, " ").trim();
    return words === "" ? bare(path) : words.charAt(0).toUpperCase() + words.slice(1);
}

function byName(a, b) {
    return a.title.localeCompare(b.title, undefined, { numeric: true }) || (a.id < b.id ? -1 : 1);
}

// Round the wheel, and what has no colour at the end
function byColour(a, b) {
    const x = place(a);
    const y = place(b);
    return x - y || byName(a, b);
}

function place(item) {
    return item.hue === undefined ? 720 : item.grey ? 361 : item.hue;
}

function sort(items, how) {
    const all = items.slice();
    if (how === "colour") all.sort(byColour);
    else if (how === "newest") all.sort((a, b) => b.time - a.time || byName(a, b));
    else all.sort(byName);
    return all;
}

// Words in any order, each one somewhere in the name or the folder
function search(items, query) {
    const words = query.toLowerCase().split(/\s+/).filter(word => word !== "");
    if (words.length === 0) return items;
    return items.filter(item => {
        const text = (item.title + " " + item.folder).toLowerCase();
        return words.every(word => text.indexOf(word) >= 0);
    });
}

// The best matches first. filter is { hue, width, roles } or null.
function tinted(items, filter) {
    if (!filter) return items;
    return items.map(item => ({ item: item, score: Colour.match(item, filter) }))
        .filter(entry => entry.score >= 0)
        .sort((a, b) => a.score - b.score || byName(a.item, b.item))
        .map(entry => entry.item);
}

// The ribbon: count hues round the wheel and one more place for grey. Every band knows its cards.
function bands(items, count) {
    const all = [];
    for (let i = 0; i <= count; i++) all.push({ hue: i < count ? (i + 0.5) * 360 / count : -1, cards: [] });
    items.forEach((item, at) => {
        if (item.hue === undefined) return;
        all[item.grey ? count : Math.floor(item.hue / 360 * count) % count].cards.push(at);
    });
    return all;
}

// A click on a band: its next card, and round again after the last one. An empty band gives the nearest hue.
function jump(items, band, current) {
    if (band.cards.length > 0) {
        const next = band.cards.find(at => at > current);
        return next !== undefined ? next : band.cards[0];
    }
    let best = -1;
    items.forEach((item, at) => {
        if (item.hue === undefined || item.grey !== (band.hue < 0)) return;
        if (best < 0 || band.hue >= 0 && Colour.gap(item.hue, band.hue) < Colour.gap(items[best].hue, band.hue)) best = at;
    });
    return best;
}

// Which card a place of the deck shows. The deck has a fixed number of places and every card keeps
// its own while the deck moves, so that no picture is loaded twice.
function cardAt(slot, slots, first) {
    return first + ((slot - first) % slots + slots) % slots;
}
