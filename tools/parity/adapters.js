// Parity adapters, website side: run one website function on a test case and return plain data,
// with characters given by ID. tools/parity/adapters.lua does the same for the addon; the two
// must stay in step. Each case is { S: plan, ...arguments }.

function __idOf(c) { return c ? c.id : null; }
function __ids(list) { return list.map(__idOf); }
var __ALL_INDEX = {}; ALL.forEach(function (a, i) { __ALL_INDEX[a.id] = i; });
function __byAll(a, b) { return __ALL_INDEX[a] - __ALL_INDEX[b]; }
function __plan(i) { S = normState(JSON.parse(JSON.stringify(i.S))); return account(S.chars); }

function t_contributions(i) {
    var acc = __plan(i);
    return S.chars.map(function (c) {
        var o = contributions(acc, c);
        return { id: c.id, done: o.done.slice().sort(__byAll), plan: o.plan.slice().sort(__byAll),
            dup: o.dup.slice().sort(function (a, b) { return __byAll(a.id, b.id); })
                .map(function (d) { return { id: d.id, by: __idOf(d.by) }; }) };
    });
}

function t_legacySummary(i) { var acc = __plan(i); return legacySummary(acc, S.chars); }

function t_profCoverage(i) {
    __plan(i);
    var cov = profCoverage(S.chars);
    function row(r) { return { p: r.p, kept: r.kept, status: r.status, list: r.list.map(function (o) { return { c: o.c.id, x: o.x }; }) }; }
    return { craft: cov.craft.map(row), gather: cov.gather.map(row),
        secondary: cov.secondary.map(function (s) { return { key: s.key, name: s.name, max: __ids(s.max), lev: __ids(s.lev) }; }) };
}

function __suggestion(o) {
    return { id: o.id, c: __idOf(o.c), effort: o.effort, why: o.why, act: o.act, cat: o.cat, name: o.name,
        status: o.status, credit: __idOf(o.credit), base: o.base, est: o.est, acctTag: o.acctTag,
        charTag: o.charTag, levelDefault: o.levelDefault, custom: o.custom, cur: o.cur,
        raisedFrom: o.raisedFrom || null, raisedBy: o.raisedBy ? o.raisedBy.id : null, pre: advPrereqs(o) };
}

// A case is one plan with several runs: { who, cat, ratingWho }.
function t_advSuggestions(i) {
    var acc = __plan(i);
    return i.runs.map(function (r) { return advSuggestions(acc, r.who, r.cat, r.ratingWho).map(__suggestion); });
}

function t_advView(i) {
    var acc = __plan(i), v = advView(acc, i.who, i.cat);
    return { counts: advCounts(acc, i.who), list: v.list.map(__suggestion), open: v.open.map(__suggestion),
        planned: v.planned.map(__suggestion), tally: v.tally, next: v.next, gap: v.gap };
}

// Adds the picked suggestions one after another, each from a fresh list, and returns what each
// said and the plan at the end.
function t_applyAdvice(i) {
    __plan(i);
    var said = i.picks.map(function (k) {
        var list = advSuggestions(account(S.chars), i.who, "all");
        if (!list.length) return "";
        ui.advMsg = "";
        applyAdvice(list[k % list.length]);
        return ui.advMsg;
    });
    return { said: said, S: S };
}

function __group(g) {
    return { stop: g.stop, items: g.items, ench: g.ench, chars: g.chars, reag: g.reag, cost: g.cost, score: g.score,
        entries: g.entries.map(function (e) { return { c: e.c.id, slot: e.p.slot, id: e.p.id }; }) };
}

function t_shoppingList(i) {
    __plan(i);
    var L = shoppingList(S.chars), all = [];
    L.cats.forEach(function (c) { all = all.concat(c.groups); });
    return { cats: L.cats.map(function (c) { return { key: c.key, name: c.name, groups: c.groups.map(__group) }; }),
        best: L.best.map(__group), total: L.total, totalE: L.totalE, stops: L.stops,
        bestCost: sumCosts(L.best), allCost: sumCosts(all) };
}

function t_crafting(i) {
    __plan(i);
    return {
        status: i.recipes.map(function (r) {
            var st = craftStatus(r[0], r[1]);
            return { state: st.state, who: __ids(st.who), low: st.low.map(function (o) { return { c: o.c.id, x: o.x }; }) };
        }),
        wanted: wantedRecipes().map(function (r) {
            return { spell: r.spell, skill: r.skill, makes: r.makes, wanted: r.wanted.map(function (w) { return { c: w.c.id, id: w.p.id }; }) };
        }),
    };
}

// The reader returns pieces, or throws a message for the player.
function t_parseSources(i) {
    try { return { pieces: parseSources(i.text) }; } catch (e) { return { error: e.message }; }
}
