// Runs one of the website's own functions on test inputs, for the parity tests.
// The function and everything it needs are copied out of index.html as they are, so the test
// always checks against the website's current code, not a copy of it.
//
//   node tools/parity/website.js <function> <helper,helper,...> < inputs.json > outputs.json
//
// Character IDs are numbered c1, c2, ... instead of random, so both sides can be compared.

"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const html = fs.readFileSync(path.join(__dirname, "..", "..", "index.html"), "utf8");

// The master data block and the plain data lines after it, up to BY_ID.
function dataSource() {
    const start = html.indexOf("/* ===== MASTER DATA");
    const end = html.indexOf("var BY_ID=", start);
    return html.slice(start, html.indexOf("\n", end) + 1);
}

// A whole `function name(...){...}` from the page, found by matching braces.
function functionSource(name) {
    const start = html.indexOf("function " + name + "(");
    if (start < 0) throw new Error("index.html has no function " + name);
    let depth = 0;
    for (let i = html.indexOf("{", start); i < html.length; i++) {
        if (html[i] === "{") depth++;
        else if (html[i] === "}" && --depth === 0) return html.slice(start, i + 1);
    }
    throw new Error("unbalanced braces in " + name);
}

const [target, helpers] = process.argv.slice(2);
const names = (helpers ? helpers.split(",") : []).concat([target]);
const source = dataSource() + "\n" + names.map(functionSource).join("\n") +
    "\nvar __n = 0; function uid(){ return \"c\" + (++__n); }\n";
const context = {};
vm.createContext(context);
vm.runInContext(source.replace(/^var /gm, "var "), context);

const inputs = JSON.parse(fs.readFileSync(0, "utf8"));
const outputs = inputs.map((input) => {
    vm.runInContext("__n = 0", context);
    return context[target](input);
});
process.stdout.write(JSON.stringify(outputs));
