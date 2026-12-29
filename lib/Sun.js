.pragma library

// When the sun is up. Good to about two minutes, which is enough to change a theme.

const RAD = Math.PI / 180;

// { rise, set } as Dates, or { always: "day" | "night" } near the poles
function times(date, latitude, longitude) {
    const noon = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate(), 12);
    const day = Math.round(noon / 86400000 - 10957.5);  // days since 1 January 2000, at noon
    const mean = day - longitude / 360;
    const anomaly = (357.5291 + 0.98560028 * mean) % 360;
    const centre = 1.9148 * Math.sin(anomaly * RAD) + 0.02 * Math.sin(2 * anomaly * RAD) + 0.0003 * Math.sin(3 * anomaly * RAD);
    const lambda = (anomaly + centre + 180 + 102.9372) % 360;
    const transit = mean + 0.0053 * Math.sin(anomaly * RAD) - 0.0069 * Math.sin(2 * lambda * RAD);
    const tilt = Math.asin(Math.sin(lambda * RAD) * Math.sin(23.4397 * RAD));
    const angle = (Math.sin(-0.833 * RAD) - Math.sin(latitude * RAD) * Math.sin(tilt)) / (Math.cos(latitude * RAD) * Math.cos(tilt));
    if (angle < -1) return { always: "day" };
    if (angle > 1) return { always: "night" };
    const half = Math.acos(angle) / RAD / 360;
    const toDate = value => new Date((value + 10957.5) * 86400000);
    return { rise: toDate(transit - half), set: toDate(transit + half) };
}

// Without a place, the day is from seven to seven
function now(date, latitude, longitude) {
    const known = isFinite(latitude) && isFinite(longitude) && (latitude !== 0 || longitude !== 0);
    const turns = [];
    for (let i = -1; i <= 2; i++) {
        const day = new Date(date.getFullYear(), date.getMonth(), date.getDate() + i);
        const sun = known ? times(day, latitude, longitude)
            : { rise: new Date(day.getFullYear(), day.getMonth(), day.getDate(), 7), set: new Date(day.getFullYear(), day.getMonth(), day.getDate(), 19) };
        if (sun.always) return { light: sun.always === "day", next: new Date(date.getTime() + 6 * 3600000) };
        turns.push({ at: sun.rise, light: true }, { at: sun.set, light: false });
    }
    const past = turns.filter(turn => turn.at <= date).pop();
    const next = turns.find(turn => turn.at > date);
    return { light: past ? past.light : false, next: next.at };
}
