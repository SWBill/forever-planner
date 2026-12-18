# Forever Legacy Planner (FLP): in-game addon design

Status: draft 2, 18 December 2026. Build step 1 (foundations) is done; the rest is still to build.

This document describes the World of Warcraft: Forever addon that goes with the Forever Legacy Planner web app (`index.html` in this repo). It is the reference for building the addon, and for the changes the web app needs so the two stay matched.

---

## 0. Quality bar

AI-written addons have a bad name for messy, wasteful code. This addon has to stand up to an experienced addon author reading it. Every build step is held to these rules, and a step isn't done until it meets them.

**Resource footprint**
- No idle work: nothing runs every frame. Timers and `OnUpdate` only run while something is moving (a drag, an animation) and stop straight after. Bursts of events (bags, skills) are batched into one update.
- Frames are made once and reused. Style changes and resizes re-lay out existing frames instead of building new ones. Long lists recycle a screen's worth of rows.
- Work is done when it's needed: a page is built the first time it's opened, and data is only recalculated when something it depends on changes.
- Nothing heavy in combat, and no taint: we never touch Blizzard's protected frames or functions.
- Memory and CPU are measured each build (the stand-in test reports frames and memory before and after opening every page). The numbers go in the release notes.
- Saved data stays small: no copies of things the game can tell us, and nothing kept that isn't used.
- Images are sized to what's drawn.

**Code**
- Small files with one job each, named after that job. Consistent names: `PascalCase` for functions and tables shared through `ns`, `camelCase` for locals.
- One way to do each thing: shared widgets and helpers, no copy-paste variants.
- No dead code, no commented-out code, no debug leftovers.
- Comments say why, not what. File headers say what the file is for in one or two lines.
- Only `ForeverLegacyPlannerDB`, the slash command and the addon compartment functions are global.

**Behaviour players notice**
- Silent on login: no chat messages unless the player asks for something.
- Every visible extra can be turned off (the minimap button included).
- Never changes, hides or moves Blizzard's windows.
- Errors are never swallowed: they go to the game's error handler (`geterrorhandler()`), so BugSack and similar tools catch them.

**Honesty**
- No "AI Not Used" label. Credit is given plainly; the code quality is the answer to the stigma.

---

## 1. Goals and ground rules

1. **The addon is the web app, in game.** It has the same tabs, the same wording, the same numbers, the same colours and the same logic. A player who knows one should feel at home in the other. When this document is silent on something, copy what the web app does.
2. **The game is the engine for facts.** Anything the game can confirm overrides anything typed by hand, on both sides. That covers levels, skills, honour rank, reputations, items owned or equipped, recipes known and Legacy challenges completed.
3. **Plans belong to the player.** Planned challenges, goals, effort tags, notes, gear plans and manual ticks can be changed on either side. Changes go through an Accept/Ignore review list when they arrive from the other side.
4. **Sync is hidden.** A normal player who downloads the addon never sees anything about the web app. Import and export only appear after a hidden unlock (section 7.1). The web app is never linked or named in the addon.
5. **Works on its own.** With no other addons installed, FLP reads the game for the logged-in character and remembers each character as you log in on it. Other addons only add data for characters that aren't logged in (section 6).
6. **Never harms anything.** It only reads other addons' data and never writes to it. It never touches Blizzard's frames, and never buys or refunds Legacy perks.
7. **Built to be published.** Designed around the owner's use, but tidy enough to go on CurseForge: no errors, a clean first-run experience, and help text.

---

## 2. Identity

| Item | Value |
|---|---|
| Name | Forever Legacy Planner |
| Short name | FLP |
| Folder | `ForeverLegacyPlanner` |
| Slash commands | `/flp` (opens the window); `/flp help`; `/flp minimap`; `/flp reset` (resets window position and size) |
| Interface | `16001` (Forever 1.60.x). Forever-only TOC. |
| Saved data | `ForeverLegacyPlannerDB` (account-wide, holds everything) |
| Optional dependencies | Syndicator, DataStore (and its modules), Blackthornes_TS, AltStable, AltStableLegacy, AltStableProfessions, AltStableWarband, BagSync, BagBrother, AltsForever, TradeSkillMaster, ArkInventory, Skillet, LibSharedMedia-3.0 |
| Bundled libraries | LibDeflate (zlib licence) only. No Ace3; the windows are hand-built, as in Blackthornes and OneForAll. |
| Bundled fonts | Cinzel and Source Sans 3, the website's own fonts (SIL Open Font License, licence files in `Media/Fonts`). Defaults: Source Sans 3 for body and numbers, Cinzel for headings. |
| Licence | All Rights Reserved (`addon/ForeverLegacyPlanner/LICENSE.txt`). No GPL code may be copied in; other addons are for learning from only. |
| Name check | No addon called "Forever Legacy Planner" or "FLP" was found, 18 Dec 2026. "Forever Loot Planner" exists and uses `/flt`. |

---

## 3. Architecture

### 3.1 Files

```
ForeverLegacyPlanner/
  ForeverLegacyPlanner.toc
  Libs/LibDeflate/
  Locale/enUS.lua           every word shown to the player, keyed (section 9.6)
  Core/Init.lua             namespace, events, slash commands, saved-data upgrade
  Core/Util.lua             helpers (copy, clamp, time, colour)
  Core/JSON.lua             small JSON encode/decode (sync payloads)
  Core/Codec.lua            FLP1 code: JSON -> deflate -> base64url + checksum
  Data/Master.lua           GENERATED from data/master.json (section 5)
  Data/Zones.lua            GENERATED: zone list for gear sources
  Model/State.lua           the plan state, same shape as the web app (section 4)
  Model/Facts.lua           what the game and providers report (section 4.3)
  Logic/Legacy.lua          port of the web app's Legacy totals, charStatus, account(), contributions()
  Logic/Advisor.lua         port of advSuggestions, advPrereqs, effort tags, tallies
  Logic/Gear.lua            port of parseSources, shoppingList, craftStatus, cost totals
  Logic/Professions.lua     port of allProfs and profession coverage
  Providers/Registry.lua    detection, priority, per-character overrides, fallback
  Providers/Game.lua        live reads for the logged-in character
  Providers/Syndicator.lua  one file per supported addon (section 6)
  Providers/...             DataStore, Blackthornes, AltStable, BagSync, BagBrother,
                            AltsForever, TSM, ArkInventory, Skillet
  Sync/Export.lua           writes the export string into saved data, builds the code
  Sync/Import.lua           reads a code, works out changes, builds the review list
  Sync/Baseline.lua         last-synced snapshot for the three-way compare
  UI/Theme.lua              colours and sizes, copied from the web app's CSS variables
  UI/Fonts.lua              font choice and text size (section 8.4)
  UI/Widgets.lua            buttons, pills, segmented controls, inputs, dropdowns, tables,
                            cards, collapsible sections, scroll lists
  UI/Window.lua             main window, tab bar, sub-tabs, lazy page building
  UI/Minimap.lua            own minimap button and LibDataBroker launcher if present
  UI/Pages/Roster.lua ... one file per page (section 8.6)
  UI/Pages/Settings.lua
  UI/Pages/Sync.lua         hidden until unlocked
```

### 3.2 Layers

- **Logic is separate from the UI.** Logic files take state and facts in and return plain tables. They never touch frames. This lets us test them outside the game against the web app (section 11).
- **Ported, not reinvented.** Each Logic file is a line-for-line port of the matching web app function, with the same names in camelCase (e.g. `advSuggestions`). A comment above each function names its JavaScript original. When the web app's logic changes, the matching Lua changes in the same commit.
- **One namespace.** Everything hangs off the addon's private table `ns`. Only `ForeverLegacyPlannerDB` and the slash commands are global.
- **Events:** `ADDON_LOADED` loads the saved data. `PLAYER_LOGIN` reads the logged-in character's facts. Bag, bank, skill, level, honour, reputation and achievement events refresh facts, at most once per second. The window redraws only the visible page.
- **Combat:** the window can be open in combat, but editing is paused and a note says so. Nothing heavy runs in combat; facts refresh after combat ends.

---

## 4. Data model

### 4.1 Same state shape as the web app

The addon keeps exactly the web app's state object. The keys are identical, so the two can be swapped and compared field for field:

```
state = { v = 2, account = Account, chars = { Char, ... }, sel = charId }

Account = { name, faction, ruleset, notes,
            zones = {}, recipeSkill = {}, currencies = {}, effort = {} }

Char = { id, name, surname, cls, race, spec1, spec2, hc, faction,
         level, levelGoal,
         profs = { Prof, Prof },          -- Prof = { p, skill, goal, drop, after = { p, skill, goal } }
         firstAid, fishing, cooking,      -- "", "Levelling", "Max"
         rank, rankGoal,
         t = { [challengeId] = "plan" | "done" | "ignore" },
         notes,
         gear = { link, src, pieces = { Piece, ... } },
         recipes = { [itemId] = true | false },
         effort = { [challengeId] = "q" | "m" | "b" | "h" },
         noLegacy }

Piece = { k = "g" | "e", slot, idType = "item" | "spell", id,
          src = { t = type, ... }, have }
```

Addon-only fields go under a separate `flp` key on each object, e.g. `char.flp = { guid, realm, lastSeen }`. The web app keeps and returns this key without using it, so nothing is lost in a round trip.

### 4.2 Characters

- **Matched by name** (single realm, single account, as agreed). When a logged-in character's name matches a planned character, the addon stores its GUID in `char.flp.guid`, and from then on matches by GUID, so a later rename doesn't break the link.
- **Planned characters that don't exist in game yet** stay as they are, marked "Not created yet" in the roster.
- **Characters the game knows but the plan doesn't** appear in an "Add to plan?" list on the Roster page, with their class, race, level and professions filled in from facts.

### 4.3 Facts layer

Facts are kept apart from the plan:

```
facts[guid] = {
  name, cls, race, faction, level,
  skills  = { [profession] = { skill, max } },
  rank,                                -- highest honour rank reached
  reps    = { [factionId] = standing },
  items   = { [itemId] = { bags, bank, equipped, mail } },
  recipes = { [itemId] = true },       -- crafted item IDs this character can make
  perks   = { [perkId] = ranks },      -- Legacy perks spent (read-only)
  seen    = { [field] = { at = time, by = "Game" | providerName } },
}
legacy = { [challengeId] = true }      -- account-wide; read from the game (section 6.2)
```

**How facts feed the plan:**

| Fact | Plan field it overrides |
|---|---|
| level | `char.level` (only ever raised; never lowered) |
| skills | `char.profs[i].skill` for a matching profession, and `firstAid`/`fishing`/`cooking` set to "Max" at 300 |
| rank | `char.rank` |
| legacy challenge done | `char.t[id] = "done"` for whichever character the plan credits (section 6.2) |
| BG reputations at Exalted | the matching `bg:*` challenge, which then also shows as done |
| items | gear `piece.have = true` when owned anywhere on that character, equipped or not |
| recipes | `char.recipes[itemId] = true` |

Each overridden value shows a small "game" marker with a tooltip giving the source and age, e.g. "Level 42 · DataStore · 3 days ago". The same marker appears on the web app after an import.

Plain plan fields with no game equivalent (goals, notes, specs, effort tags, gear plans) are never touched by facts.

---

## 5. Shared master data

The challenge list, class and race tables, profession lists, rank names, rewards, zone list, gear slots, gear categories and default effort tags have to be identical in both apps.

- **One master file:** `data/master.json`, holding the exact tables the web app has now: `CLASSES`, `SPECS`, `RACES`, `CRAFT`, `GATHER`, `SECONDARY`, `LV`, `SK`, `RANKS`, `TOGGLES`, `REWARDS`, `SPEND_CAP`, `TOTAL`, `ZONES`, `SKILLS`, `GEAR_SLOTS`, `GEAR_CATS`, `EFFORT_TAGS` and the default effort scores.
- **One build script:** `tools/build-data.js` writes the master data into a marked block in `index.html` and into `Data/Master.lua`. Both are generated, so neither is edited by hand.
- **One version number:** `DATA_VERSION` (an integer, bumped on any change) goes into both, and into every sync payload. A sync from a different version is refused, with a message saying which side to update.
- **Game IDs:** each challenge gets an `achievementId` once we read them from the game (section 6.2), stored in the master file, so challenge completion maps to the web app's IDs.

---

## 6. Data providers

### 6.1 Provider contract

Each supported addon has one file that registers a provider:

```
Provider = {
  key, name,                       -- "syndicator", "Syndicator"
  Detect()     -> true/false       -- is the addon loaded and its data readable
  Version()    -> string
  Characters() -> { guid or name, ... }
  Get(kind, charKey) -> value, seenAt   -- nil when it has nothing
}
kind = "level" | "skills" | "recipes" | "items" | "equipped" | "reps" | "rank" | "gold" | "currencies"
```

- **Reads only.** Every call is wrapped in `pcall`. If a provider errors or returns data in a shape we don't recognise, it is marked "Not readable" for the session and the next provider in line is used. It is not called again until `/reload`.
- **Shape check:** each provider has a small test that checks the data looks right before it's trusted (e.g. Syndicator's `SYNDICATOR_DATA.Characters` is a table of tables with `bags`).
- **Every provider starts as "beta"** in Settings, because they're built from each addon's code without real saved data. The label comes off a provider once someone confirms it with real data.

### 6.2 What the game itself gives (from AltStableLegacy and Blackthornes TS)

- **Legacy challenges are achievements.** An achievement is a Legacy challenge when `C_Traits.GetTraitCurrencyForAchievement(4225, id) > 0`. There are 65 of them, readable from login. Completion and criteria are **one state for the whole Battle.net account**, the same on every character, and the game doesn't say which character earned them.
  - So `legacy[challengeId]` is an account-wide fact. When the game says done but no character in the plan has it marked done, it is credited automatically, with no prompt: first the character who has it planned, then the highest-level character who qualifies, then the first character in the roster. Which character gets it doesn't matter to the player; this only keeps the per-character view tidy.
  - A tradeskill challenge's criterion holds the account's best skill in that craft.
  - Explorer is the one per-character exception.
- **Legacy points** come from renown on the Legacy Track (faction 2802), out of `GetMaxAvailableTraitCurrency(4225, false)`. This gives a confirmed account total to check our own count against.
- **Legacy perks** are a trait config, the same system class talents use. FLP only reads which perks each character has bought. It never spends or refunds them.
- **Logged-in character:** level, class, race, professions and skills, honour rank, reputations, bags, equipped items, and bank (only while it's open). Recipes known are read while the profession window is open. Quest completion (e.g. Valthalak) comes from `C_QuestLog.IsQuestFlaggedCompleted`.

### 6.3 Supported addons and default order

The first provider in each list that is installed and has data for that character wins. For the logged-in character, **Game always comes first**.

| Data | Default order |
|---|---|
| Level, class, race | Game → DataStore → AltStable → Syndicator → BagSync → Alts Forever |
| Profession skills | Game → Blackthornes → DataStore → AltStable → BagSync → TSM → Skillet → Alts Forever |
| Recipes known | Game → Blackthornes → AltStable Professions → DataStore → TSM → Skillet → BagSync |
| Bags, bank, equipped | Game → Syndicator → DataStore → AltStable Warband → BagSync → Bagnon/BagBrother → ArkInventory → TSM → Alts Forever |
| Reputations | Game → DataStore → AltStable |
| Honour rank | Game → DataStore |
| Gold and currencies | Game → Syndicator → DataStore → BagSync |
| Legacy challenges | Game only (account-wide) |

Saved-data names (from each addon's TOC, for writing the providers):

| Addon | Saved data |
|---|---|
| Syndicator | `SYNDICATOR_DATA`, `SYNDICATOR_SUMMARIES` |
| DataStore | `DataStore_Characters_Info`, `DataStore_Containers_*`, `DataStore_Crafts_*`, `DataStore_Inventory_*`, `DataStore_Reputations_*`, `DataStore_Quests_*`, `DataStore_Currencies_*` |
| Blackthornes TS | `BlackthornesTSDB` (public API in `Logic/PublicAPI.lua`, preferred over raw data) |
| AltStable | `AltStableDB`, `AltStableProfessionsDB`, `AltStableWarbandDB`, `AltStableLegacyDB` |
| BagSync | `BagSyncDB` |
| Bagnon | `BrotherBags` (BagBrother) |
| Alts Forever | `AltsForeverDB` |
| TSM | `TradeSkillMasterDB` (TSM addon API where it covers the data) |
| ArkInventory | `ARKINVDB` |
| Skillet | `SkilletDB` |

**Build waves:**
1. Game, Syndicator, DataStore, Blackthornes, AltStable.
2. BagSync, BagBrother, Alts Forever.
3. TSM, ArkInventory, Skillet.

### 6.4 Data sources settings

A **Data sources** page in Settings, with:

- **Detected addons:** each supported addon shown as found, not installed or not readable, with its version, how many characters it has data for, and "beta" if untested.
- **Order per data type:** "Auto" uses the table above. The player can drag the list to reorder it, or untick an addon to leave it out for that data type.
- **Per-character overrides:** e.g. "Udder · Bags: Game only". If the chosen source has nothing for that character, it falls back down the list, and the status line shows that it did.
- **Freshness:** each character's data shows when it was last seen and by which source.

Saved under `db.providers = { order = { [kind] = { key, ... } }, off = { [kind] = { [key] = true } }, perChar = { [charKey] = { [kind] = key } } }`.

---

## 7. Sync with the web app

### 7.1 Keeping it hidden

- **In the addon:** `/flp link` unlocks sync for this WoW account. It isn't listed in `/flp help` or anywhere else in the UI. Once unlocked, a **Sync** tab appears at the end of the tab bar, and the Settings page gains a Sync section. `/flp unlink` hides it all again.
- **On the web app:** the import-from-game controls only show once sync has been used before, or after the hidden switch (`?link` added to the address once, which is then remembered). Anyone else using the site sees nothing new.

### 7.2 Game → web: the saved data file (main route)

1. On logout or `/reload` (the only times the game writes saved data), the addon writes `ForeverLegacyPlannerDB.export` as one JSON **string**. The website then only has to find and unescape one string, not read a whole Lua table.
2. On the web app, **Import from game** asks for `WTF\Account\<account>\SavedVariables\ForeverLegacyPlanner.lua`.
3. In Chrome and Edge, the site keeps the file handle, so later imports are one click plus the browser's "Allow" prompt. Firefox asks you to pick the file each time.
4. There's no size limit, so full bags, banks and recipes come through.

**Backup route:** the Sync tab can show the same export as an `FLP1:` code to copy.

### 7.3 Web → game: a pasted code

- An addon can't read files, so this is copy and paste. **Export to game** on the web app makes an `FLP1:` code; you paste it into the Sync tab and press **Review**.
- This direction only carries plans: the full plan state, minus anything rebuilt from facts. It stays small.

### 7.4 Code format

```
FLP1:<dataVersion>:<base64url of raw-deflate(JSON payload)>:<crc32 hex>
```

- Web side: built-in `CompressionStream("deflate-raw")` / `DecompressionStream`.
- Game side: LibDeflate `CompressDeflate` / `DecompressDeflate` with our own base64url.
- A bad checksum or the wrong data version is refused with a clear message, and nothing is changed.

### 7.5 Payload

```
{ "app": "flp", "fmt": 1, "dataVersion": N,
  "from": "game" | "web", "at": unixTime,
  "syncId": "s-<random>", "basedOn": "<syncId of the last sync this side accepted>",
  "state": { ...plan state, section 4.1... },
  "facts": { ...section 4.3, game → web only... },
  "legacy": { ...account-wide challenge completion, game → web only... } }
```

### 7.6 Three-way compare and the review list

Both sides keep the **baseline**, a copy of the state as it was at the last accepted sync, under its `syncId`. When a payload arrives, each field is compared three ways: the baseline, this side now, and the incoming copy.

| Case | Result |
|---|---|
| Fact from the game | Applied automatically. It appears in the list as "Updated from game" so you see what changed, but there's nothing to accept. |
| Only the other side changed it | Listed as a change you can **Accept** or **Ignore**. |
| Only this side changed it | Kept. Not listed. |
| Both changed it, to different values | Listed as a conflict showing both values. You pick one. |
| Character added or removed on the other side | Listed, Accept or Ignore. A removal always needs confirming. |

- **Grouped by character,** in the same order as the roster. **Accept all** and **Ignore all** at the top of each group and of the whole list.
- **An ignored change stays ignored** until either side changes that field again.
- The **same review screen exists on both sides** with the same wording.
- After review, this side's accepted state becomes the new baseline with the incoming `syncId`.
- If `basedOn` doesn't match any baseline this side knows (e.g. a sync was skipped), every difference is shown as a change to review, and nothing is applied silently except game facts.

### 7.7 Google Drive

Unchanged on the web side. Drive keeps browsers in step with each other, and the sync baseline is stored in the plan, so it travels with Drive too.

---

## 8. User interface

### 8.1 Look

- **Same palette as the web app.** `UI/Theme.lua` holds the web app's CSS variables as RGB values under the same names (`--bg`, `--surface`, `--line`, `--text`, `--muted`, `--accent` and so on), so a colour change is made in both places to the same name.
- **Class colour mode:** when a character is selected, headings and highlights take that class's colour, as on the website.
- **Built from flat textures** with one-pixel borders and no Blizzard backdrops, so we control the whole look.
- **Icons:** the game's own class and race icons and item icons. The website's embedded icons aren't needed in game.
- **Tooltips:** hovering an item, spell, NPC or zone shows the game's own tooltip, in place of the Wowhead tooltips on the website.

### 8.2 Main window

- **Movable** and kept on screen. **Escape closes it.** Position is saved.
- **Resizable** from the bottom-right corner, between a minimum and maximum size. Each page reflows to the width, like the website's responsive layout.
- **Window scale** (50–150%) sets the size of the frames only (section 8.4).
- **Lazy pages:** a page is built the first time it's opened. If it errors, it's hidden, an error note is shown in its place, and it's rebuilt on the next visit, so the rest of the window keeps working.
- **Header:** the title, the sync status (only when unlocked), the selected-character pill and an Add character button, all in the same places as the website.
- **Banner:** the website's banner, faded behind the header as on the website. It's a placeholder: one file, `Media/Banner.tga`, so a custom banner can replace it later on both sides. A new image needs a full game restart, not just `/reload`.

### 8.3 Navigation (mirrors the website)

A rounded tab bar along the top, with the same tabs in the same order:

| Tab | Sub-tabs |
|---|---|
| Roster | none |
| Character | Details · Professions · Legacy |
| Gear | Gear planner · Shopping list |
| Professions | none |
| Legacy Points | Overview · Legacy Advisor |
| Account & data | none |
| Sync | none; only shown when unlocked |
| Settings | the gear icon at the right of the header, as in OneForAll |

The last tab and sub-tab are remembered.

### 8.4 Fonts and text size (core rule)

- **Text size is independent of window scale.** The window scale applies to frames. Text is drawn at the chosen size whatever the window scale, by dividing the chosen size by the window's effective scale when setting fonts.
- **Nothing has a fixed pixel height.** Every row, button, input and header gets its height from the current line height (`L`, the font size times 1.45), plus padding in multiples of `L`. Column widths come from the widest content, measured, with a minimum. So larger text in a smaller window grows rows and wraps or scrolls rather than overflowing.
- **Fonts:**
  - Always available: the website's own Cinzel and Source Sans 3 (bundled), and the game's Friz Quadrata, Arial Narrow, Skurri and Morpheus.
  - If LibSharedMedia-3.0 has been loaded by another addon, every font it knows is listed too.
  - There are three separate choices: body text, headings and numbers. Defaults match the website: Source Sans 3, Cinzel and Source Sans 3.
- **Text size:** small, normal, large, extra large, or a slider from 10 to 20.
- **Any change applies straight away,** with no `/reload`.

### 8.5 Minimap button

- **Own button,** with no LibDBIcon. It sits on the minimap's edge, can be dragged around the ring, saves its angle, and works on square minimaps.
- **Minimap-button collectors:** if another addon re-parents the button, FLP stops positioning it.
- **Clicks:** left-click opens or closes the window; right-click opens Settings.
- **Tooltip:** Legacy points (account total and next reward), and today's top Advisor pick.
- **LibDataBroker launcher:** registered only if another addon has already loaded LibDataBroker, for info-bar addons.
- The button can be turned off, and also appears in the game's addon compartment.

### 8.6 Pages

Each page mirrors the website section by section, with the same headings, notes and button names. Every heading that folds on the website folds here too, and the folded state is saved.

- **Roster**
  - The character table, with drag-to-reorder by the grip and keyboard up/down.
  - The class/race icon cell and the two summary bubbles (Races, Classes).
  - "Not created yet" markers, and the "Add to plan?" list (section 4.2).
- **Character** (with the summary line, badges and the Ignore for Legacy Points tick):
  - **Details:** name, surname, class, race, specs, hardcore, faction, level and level goal, notes.
  - **Professions:** the two slots, Drop at max and its replacement, the secondary professions, Recipes wanted.
  - **Legacy:** the challenge list with —/Plan/Done/Ignore, rank and rank goal, and "Legacy Points this character adds".
  - Game-confirmed values show the game marker and can't be edited while the fact stands.
- **Gear**
  - **Gear planner:** separate Gear and Enchants panels, and "Import the gear list" (the same Wowhead Sources parser, ported). In-game editing (section 8.7) is added here.
  - **Shopping list:** category cards, item names, ✓ ticks with Undo, the cost bar and vendor totals, and the account-wide view.
  - "Have" is ticked automatically from bags, bank and equipped items.
- **Professions:** profession coverage, the same table as the website.
- **Legacy Points**
  - **Overview:** account totals, rewards progress, and the breakdown by category, split by Horde and Alliance as on the website. The game-confirmed total from renown is shown beside our count, and flagged if they differ.
  - **Legacy Advisor:** Who, category filters (empty ones hidden), effort tags with editing at account and per-character level, prerequisites lifting the tag, the tally by tag, and planned above unplanned.
- **Account & data:** account name, faction, ruleset, notes. Start fresh, with a confirm. CSV and Drive stay website-only (section 8.8).
- **Sync** (hidden): status, last sync, Paste code / Review, Show export code, and the review list (section 7.6).
- **Settings**
  - Sections: General, Appearance (fonts, text size, window scale, class colour on or off), Data sources (section 6.4), Minimap, and Sync (hidden).
  - Each option has a short grey line under it saying what it does.
  - Destructive buttons need a second click within 4 seconds.

### 8.7 Gear editing in game

- **Add a piece:**
  - Choose the item by shift-clicking an item link into the box, typing an item ID, or dropping an item from your bags.
  - Choose the slot, which is guessed from the item and can be changed.
  - For an enchant, choose the spell instead.
- **Source:**
  - Type: Dungeon drop, Raid drop, World drop, Quest, Vendor, Crafted, Reputation, PvP or Other.
  - Location: a dropdown of the names already used plus the zone list, with "New location…" at the end.
  - Optional details: boss/NPC, cost (amount and currency), faction and standing.
- **Edit and remove,** as on the website.
- **The website needs the same manual editing** (section 10), so gear edits can go both ways.

### 8.8 Website-only features

- Google Drive sync.
- CSV export and import.
- Wowhead links.

The game equivalents are the Sync tab, and game tooltips in place of Wowhead links.

### 8.9 Docking (later)

When a vendor window opens, the shopping list can sit beside it, filtered to items that vendor sells. Optional, off by default.

---

## 9. Behaviour details

1. **Saved data upgrades:** `db.version` is checked on load, and upgrade steps run in order, like the website's `normState`.
2. **The plan stays valid:** the same `normChar` / `normState` rules as the website, ported, so bad data from either side is cleaned up the same way.
3. **Performance:** facts are refreshed at most once a second, the window redraws only the visible page, and long lists are recycled scroll lists.
4. **Item names:** item info loads asynchronously, so rows show "Loading…" and fill in when the item arrives.
5. **Errors:** none are shown to the player. A debug mode (`/flp debug`, also hidden) logs to chat.
6. **Language:** English only for now. Every string goes through `L["key"]` from `Locale/enUS.lua`, so translations can be added as new files later. The website's wording is copied exactly.

---

## 10. Changes the web app needs

1. **Master data block** generated from `data/master.json`, plus `DATA_VERSION`.
2. **The `flp` key** on characters and the account, kept but unused.
3. **Facts storage** and the game marker with its source-and-age tooltip.
4. **Hidden sync controls:**
   - Import from game, with a file picker that remembers the file in Chrome and Edge.
   - Export to game, producing the `FLP1:` code.
   - The review list (section 7.6) and the stored baseline.
5. **Manual gear editing:** add, edit or remove a piece, with the same source types and location dropdown as in game.
6. **Locking game-confirmed fields,** with the marker and an explanation.
7. **Challenge to achievement ID mapping** in the master data.
8. **The game-confirmed Legacy total** shown beside our count after an import.

---

## 11. Testing

- **Logic parity:** a shared set of test plans (`tests/cases/*.json`) is run through the web app's logic (Node) and the addon's Logic files (plain Lua 5.1). The outputs (Legacy totals, contributions, Advisor lists and tallies, shopping lists, cost totals) must match exactly. Run on every change to either side.
- **Codec:** codes made in JS decode in Lua and the other way round, including large plans and odd characters in names.
- **Providers:** tested against real saved-data files from the owner's account once available, plus a sample file per addon in `tests/providers/`.
- **Stand-in game:** `tools/wowstub/run.py` loads the addon in a fake WoW API (Lua 5.1 through lupa), opens every page, clicks every control, tries every font and the extreme text and window sizes, and reports any error or unknown API method. It then renders screenshots with the real images and fonts (`tools/wowstub/render.py`), so layouts are checked before the owner tests in game. Run before every commit.
- **Media:** `tools/make-media.py` rebuilds every image in `Media/` from `tools/banner-source.webp` and drawing code.
- **In game:** the owner tests each build; a short checklist goes with each one.

---

## 12. Build order

1. **Foundations:** TOC, saved data, Theme, Fonts, Widgets, the Window with empty tabs, the minimap button and Settings (Appearance). This proves the look and the font/scale rule early.
2. **Model and logic:** master data and build script, State, the Legacy and Professions logic, parity tests.
3. **Read-only pages:** Roster, Character, Professions, Legacy Overview, all filled from a plan pasted via the (hidden) Sync tab.
4. **Game facts:** the Game provider, Legacy achievements, and the game marker.
5. **Sync:** export file, codes, baseline, review list, and the website changes (section 10.1–4).
6. **Editing:** every editor on every page, so the game has full parity.
7. **Gear:** planner, shopping list, Sources import, in-game gear editing, and the website's manual gear editing.
8. **Advisor:** full Legacy Advisor.
9. **Providers:** waves 1, 2 and 3, and the Data sources page.
10. **Polish for publishing:** first-run help, `/flp help`, CurseForge page, docking (optional).

---

## 13. Open questions

1. **Real saved data:** the owner's SavedVariables files from the WoW PC, for testing providers (needed from build step 9).

Settled: challenge credit is automatic (section 6.2); the website banner is used as a placeholder (section 8.2); licence is All Rights Reserved; every provider starts as beta (section 6.1).
