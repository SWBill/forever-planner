// Writes the master data (data/master.json) into the website and the addon, so the two always
// hold the same tables (ADDON_DESIGN.md 5.1). Neither copy is edited by hand.
//
//   node tools/build-data.js           write both copies
//   node tools/build-data.js --check   fail if either copy is out of date (for tests)

"use strict";
const fs = require("fs");
const path = require("path");

const ROOT = path.join(__dirname, "..");
const MASTER = path.join(ROOT, "data", "master.json");
const WEBSITE = path.join(ROOT, "index.html");
const ADDON = path.join(ROOT, "addon", "GamePlan", "Data", "Master.lua");
const START = "/* ===== MASTER DATA: written by tools/build-data.js from data/master.json. Do not edit by hand. ===== */";
const END = "/* ===== END MASTER DATA ===== */";

// The full challenge list, built once here so both sides get exactly the same 65 entries in
// the same order. This is the website's original construction of ALL.
function buildChallenges(m) {
    const all = [];
    m.CLASSES.forEach(([cls]) => m.LV.forEach(([level, title]) =>
        all.push({ id: `cls:${cls}:${level}`, cat: "cls", name: `${title} ${cls}`, desc: `Reach level ${level} on a ${cls} for the first time` })));
    m.CRAFT.forEach(([prof, person]) => m.SK.forEach(([skill, title]) =>
        all.push({ id: `prof:${prof}:${skill}`, cat: "prof", name: `${title} ${person}`, desc: `Reach ${skill} ${prof} for the first time` })));
    m.RANKS.forEach(([rank, title]) =>
        all.push({ id: `rank:${rank}`, cat: "pvp", name: `Rank ${rank}`, desc: `Reach ${title}` }));
    ["pvp", "dng", "raid", "adv"].forEach((cat) => m.TOGGLES[cat].forEach(([id, name, desc]) =>
        all.push({ id, cat, name, desc })));
    if (all.length !== m.TOTAL) throw new Error(`${all.length} challenges built, but TOTAL is ${m.TOTAL}`);
    return all;
}

// Lua literal for a JSON value. Object keys that are whole numbers become number keys, as the
// website uses them (ZONES[2437]).
function lua(value, indent) {
    const pad = "    ".repeat(indent + 1), close = "    ".repeat(indent);
    if (value === null) return "nil";
    if (typeof value === "string") return '"' + value.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"';
    if (typeof value === "number" || typeof value === "boolean") return String(value);
    if (Array.isArray(value)) {
        if (value.every((v) => typeof v !== "object" || v === null)) return "{ " + value.map((v) => lua(v, 0)).join(", ") + " }";
        return "{\n" + value.map((v) => pad + lua(v, indent + 1) + ",").join("\n") + "\n" + close + "}";
    }
    const keys = Object.keys(value);
    if (keys.length === 0) return "{}";
    const key = (k) => /^\d+$/.test(k) ? `[${k}]` : /^[A-Za-z_][A-Za-z0-9_]*$/.test(k) ? k : `["${k}"]`;
    return "{\n" + keys.map((k) => `${pad}${key(k)} = ${lua(value[k], indent + 1)},`).join("\n") + "\n" + close + "}";
}

function build() {
    const master = JSON.parse(fs.readFileSync(MASTER, "utf8"));
    const data = Object.assign({}, master, { ALL: buildChallenges(master) });

    const block = `${START}\nvar MASTER=${JSON.stringify(data)};\n${END}`;
    const html = fs.readFileSync(WEBSITE, "utf8");
    const a = html.indexOf(START), b = html.indexOf(END);
    if (a < 0 || b < 0) throw new Error("index.html has no master data block");
    const website = html.slice(0, a) + block + html.slice(b + END.length);

    const addon = "-- Game Plan -- Data/Master.lua\n" +
        "-- Written by tools/build-data.js from data/master.json. Do not edit by hand.\n\n" +
        "local _, ns = ...\n\n" +
        "ns.Master = " + lua(data, 0) + "\n";
    return { website, addon };
}

const out = build();
if (process.argv.includes("--check")) {
    const stale = [];
    if (fs.readFileSync(WEBSITE, "utf8") !== out.website) stale.push("index.html");
    if (!fs.existsSync(ADDON) || fs.readFileSync(ADDON, "utf8") !== out.addon) stale.push("Data/Master.lua");
    if (stale.length) { console.error("Out of date: " + stale.join(", ") + ". Run node tools/build-data.js"); process.exit(1); }
    console.log("Master data is up to date.");
} else {
    fs.mkdirSync(path.dirname(ADDON), { recursive: true });
    fs.writeFileSync(WEBSITE, out.website);
    fs.writeFileSync(ADDON, out.addon);
    console.log("Wrote index.html and addon/GamePlan/Data/Master.lua.");
}
