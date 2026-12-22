// Builds the addon's location data (addon/GamePlan/Data/Locations.lua) from the owner's pre-BiS
// lists (data/prebis/*.txt, Wowhead Sources exports), the hand-checked NPC names (data/npcs.json)
// and the compiled places (data/places.json: every dungeon and raid with its bosses, the
// reputation factions, the quartermasters and the currency vendor), and the wing each item drops
// in (data/wings.json, compiled from AtlasLoot by tools/extract-wings.py). The lists are read with the
// website's own reader, copied out of index.html, so the addon's table holds exactly what the
// website would read.
//
//   node tools/build-locations.js           write the file
//   node tools/build-locations.js --check   only report whether it's up to date
"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.join(__dirname, "..");
const OUT = path.join(ROOT, "addon", "GamePlan", "Data", "Locations.lua");
const html = fs.readFileSync(path.join(ROOT, "index.html"), "utf8");

function functionSource(name) {
    const start = html.indexOf("function " + name + "(");
    let depth = 0;
    for (let i = html.indexOf("{", start); i < html.length; i++) {
        if (html[i] === "{") depth++;
        else if (html[i] === "}" && --depth === 0) return html.slice(start, i + 1);
    }
    throw new Error("no function " + name);
}
const context = {};
vm.createContext(context);
vm.runInContext(functionSource("parseSources") + functionSource("parseSource"), context);

// item ID -> its source, from the first list that has it (lists in name order, so it's stable).
const sources = {};
const lists = fs.readdirSync(path.join(ROOT, "data", "prebis")).filter((f) => f.endsWith(".txt")).sort();
for (const file of lists) {
    const pieces = context.parseSources(fs.readFileSync(path.join(ROOT, "data", "prebis", file), "utf8"));
    for (const piece of pieces) {
        if (piece.idType !== "item" || sources[piece.id]) continue;
        const src = Object.assign({}, piece.src);
        delete src.raw;
        if (src.t === "other") continue;
        sources[piece.id] = src;
    }
}
const npcs = JSON.parse(fs.readFileSync(path.join(ROOT, "data", "npcs.json"), "utf8"));
delete npcs._note;
const places = JSON.parse(fs.readFileSync(path.join(ROOT, "data", "places.json"), "utf8"));
const wings = JSON.parse(fs.readFileSync(path.join(ROOT, "data", "wings.json"), "utf8"));
const enchants = JSON.parse(fs.readFileSync(path.join(ROOT, "data", "enchants.json"), "utf8"));
for (const id of Object.keys(places.npcs)) {
    if (npcs[id] && npcs[id] !== places.npcs[id]) throw new Error("NPC " + id + " is named twice: " + npcs[id] + " / " + places.npcs[id]);
    npcs[id] = places.npcs[id];
}

function lua(value, indent) {
    indent = indent || "";
    if (value === null || value === undefined) return "nil";
    if (typeof value === "number") return String(value);
    if (typeof value === "boolean") return String(value);
    if (typeof value === "string") return JSON.stringify(value);
    if (Array.isArray(value)) return "{ " + value.map((v) => lua(v, indent)).join(", ") + " }";
    const keys = Object.keys(value).filter((k) => value[k] !== null && value[k] !== undefined);
    return "{ " + keys.map((k) => (/^[A-Za-z_]\w*$/.test(k) ? k : "[" + (/^\d+$/.test(k) ? k : JSON.stringify(k)) + "]") + " = " + lua(value[k], indent)).join(", ") + " }";
}

const lines = [
    "-- Game Plan -- Data/Locations.lua",
    "-- Written by tools/build-locations.js from data/prebis/*.txt, data/npcs.json, data/places.json",
    "-- data/wings.json and data/enchants.json.",
    "-- Do not edit by hand.",
    "-- NPCS: NPC names (the game can't tell an addon an NPC's name).",
    "-- ITEM_SOURCES: where each item in the owner's pre-BiS lists comes from, as the website reads it.",
    "-- INSTANCES: every dungeon and raid with its bosses, by NPC (or by name where no ID is known).",
    "-- VENDORS: the reputation quartermasters and the currency vendor; FACTIONS and CURRENCIES:",
    "-- English names, used until the game gives its own.",
    "-- ITEM_WINGS: zone -> item -> the wing it drops in, for dungeons with wings; TRIBUTE: the items",
    "-- in Dire Maul North's tribute chest.",
    "-- ENCHANT_SPELLS, ENCHANT_ITEMS: the enchant ID an enchanting spell or enchant item puts on gear.",
    "",
    "local _, ns = ...",
    "ns.Locations = {",
    "    NPCS = {",
];
for (const id of Object.keys(npcs).sort((a, b) => a - b)) lines.push("        [" + id + "] = " + JSON.stringify(npcs[id]) + ",");
lines.push("    },", "    ITEM_SOURCES = {");
for (const id of Object.keys(sources).sort((a, b) => a - b)) lines.push("        [" + id + "] = " + lua(sources[id]) + ",");
lines.push("    },", "    INSTANCES = {");
for (const inst of places.instances) lines.push("        " + lua(inst) + ",");
lines.push("    },", "    VENDORS = {");
for (const v of places.vendors) lines.push("        " + lua(v) + ",");
lines.push("    },", "    FACTIONS = {");
for (const id of Object.keys(places.factions).sort((a, b) => a - b)) lines.push("        [" + id + "] = " + JSON.stringify(places.factions[id]) + ",");
lines.push("    },", "    CURRENCIES = {");
for (const id of Object.keys(places.currencies).sort((a, b) => a - b)) lines.push("        [" + id + "] = " + JSON.stringify(places.currencies[id]) + ",");
lines.push("    },", "    ITEM_WINGS = {");
for (const zone of Object.keys(wings.wings).sort((a, b) => a - b)) {
    lines.push("        [" + zone + "] = {");
    const items = wings.wings[zone];
    const ids = Object.keys(items).sort((a, b) => a - b);
    for (let i = 0; i < ids.length; i += 6) {
        lines.push("            " + ids.slice(i, i + 6).map((id) => "[" + id + "] = " + JSON.stringify(items[id])).join(", ") + ",");
    }
    lines.push("        },");
}
lines.push("    },", "    TRIBUTE = {");
for (let i = 0; i < wings.tribute.length; i += 8) {
    lines.push("        " + wings.tribute.slice(i, i + 8).map((id) => "[" + id + "] = true").join(", ") + ",");
}
for (const [name, map] of [["ENCHANT_SPELLS", enchants.spells], ["ENCHANT_ITEMS", enchants.items]]) {
    lines.push("    },", "    " + name + " = {");
    const ids = Object.keys(map).sort((a, b) => a - b);
    for (let i = 0; i < ids.length; i += 8) {
        lines.push("        " + ids.slice(i, i + 8).map((id) => "[" + id + "] = " + map[id]).join(", ") + ",");
    }
}
lines.push("    },", "}", "");
const text = lines.join("\n");

if (process.argv.includes("--check")) {
    const current = fs.existsSync(OUT) ? fs.readFileSync(OUT, "utf8") : "";
    if (current !== text) { console.error("Data/Locations.lua is out of date: run node tools/build-locations.js"); process.exit(1); }
    console.log("Location data is up to date.");
} else {
    fs.writeFileSync(OUT, text);
    console.log("Wrote Data/Locations.lua: " + Object.keys(npcs).length + " NPC names, " + Object.keys(sources).length + " item sources, " +
        places.instances.length + " instances, " + places.vendors.length + " vendors.");
}
