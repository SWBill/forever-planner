# Game Plan: in-game addon design

**Game Plan: Legacy and Alt Planner** is the World of Warcraft: Forever addon that goes with the planner website (`index.html` in this repo). This document is the reference for building it, and for the website changes that keep the two matched.

Status: design 3, 19 December 2026. Build steps 1 to 8 done (client check, core, style and window, data, scans, logic, pages, gear).

**History:** a first prototype was built to design 2 under the name Forever Legacy Planner. The design principles then changed: Blizzard UI frames, game data only, and a stricter quality bar. So the addon is being rebuilt from scratch to these rules rather than adapted. The prototype is removed from the repo when the rebuild starts.

---

## 0. Quality bar

AI-written addons have a bad name for messy, wasteful code. This addon has to stand up to an experienced addon author reading it. A build step isn't done until it meets every rule here.

**Resource footprint**
- No idle work. With the window closed, the addon only acts at the moments listed in section 6. Nothing runs every frame. `OnUpdate` only runs while something is being dragged, and stops on release.
- Frames are made once and reused. Changing a setting or resizing the window re-lays out existing frames; it never builds new ones. Long lists show one screen of rows and recycle them.
- Work happens when it's needed. A page is built the first time it's opened. Results are only recalculated when something they depend on changes.
- Nothing heavy runs in combat, and nothing taints: we never touch Blizzard's protected frames or functions.
- Memory and frame counts are measured on every build (section 11), and the figures go in each release's notes.
- Saved data stays compact: item IDs and counts, not item links or descriptions.

**Code**
- The whole structure is decided before coding starts (section 3). Each chunk of work fills its planned place. If the plan turns out wrong, this document changes first, then the code.
- Small files with one job each. `PascalCase` for anything shared through `ns`, `camelCase` for locals.
- One way to do each thing: shared widgets and helpers, never copy-paste variants.
- No dead code, no commented-out code, no debug leftovers.
- Comments explain why, not what. Each file starts with one or two lines saying what it's for.
- Every file starts with `local _, ns = ...`. The only globals are `GamePlanDB`, the slash command (`SLASH_GAMEPLAN1`), the addon compartment functions the TOC names, and three kinds of name the game itself needs: the window `GamePlanFrame` (so Escape closes it), the minimap button `GamePlanMinimapButton` (so button collectors can find it) and our font objects `GamePlanFont_<role>`. The test runner fails on any other global.

**Behaviour players notice**
- Silent on login: no chat messages unless the player asks for something.
- Every visible extra can be turned off, the minimap button included.
- Never changes, hides or moves Blizzard's windows.
- Errors are never swallowed. They go to the game's error handler (`geterrorhandler()`), so BugSack and similar tools catch them.

**Honesty**
- Disclosed plainly: designed and tested by the owner, Lua written with Claude. No "AI Not Used" label.

---

## 1. Goals and ground rules

1. **The website, in game.** The same pages, sections, wording, order and logic as the website. Anyone who knows one can find everything in the other. When this document says nothing on a point, do what the website does.
2. **Part of the game.** Blizzard's own frames and fonts, so it feels like a built-in tool, not something bolted on.
3. **The game is the source of facts.** Anything the game confirms wins over anything typed by hand, on both sides: levels, skills, honour rank, reputations, items owned, recipes known and Legacy challenges done.
4. **Plans belong to the player.** Goals, planned challenges, effort tags, notes, gear plans and manual ticks can be changed on either side. Changes from the other side go through an Accept/Ignore review list.
5. **Fully independent.** Character data only ever comes from the game. Nothing is read from other addons.
6. **Characters exist once they've been logged into.** A character the addon hasn't seen while logged in doesn't exist for it, even if the website knows them (section 4.2).
7. **No sync with the website** (decided 22 Dec 2026). The website inspired the addon and is being phased out; publicly, the addon is its own thing. Nothing in the addon mentions or needs the website.
8. **Built to be published.** The owner comes first, but it should be clean enough for CurseForge.

---

## 2. Identity

| Item | Value |
|---|---|
| Name in game | Game Plan |
| CurseForge title | Game Plan: Legacy and Alt Planner |
| Short form | GP |
| Folder | `GamePlan` |
| Saved data | `GamePlanDB` (account-wide, holds everything) |
| Slash commands | `/gameplan` (and `/gp` if no common addon claims it). Subcommands: `help`, `minimap`, `reset`, `mem`. Hidden: `link`, `unlink`, `debug`. |
| Icon | `inv_inscription_scroll_kings`, file ID 979575. Loaded by file ID, with `Interface\Icons\inv_inscription_scroll_kings` as the fallback. Used in the addon list, on the minimap button, in the addon compartment and as the window's portrait. |
| Interface | `16001` (Forever 1.60.x). Forever-only TOC. |
| Optional dependencies | `LibSharedMedia-3.0` only, to list extra fonts if another addon has loaded it. |
| Bundled libraries | None. |
| Fonts | Blizzard's standard UI fonts by default. Fonts from LibSharedMedia can be picked if present. No fonts bundled. |
| Licence | All Rights Reserved (`LICENSE.txt` in the addon folder). No GPL code may be copied in; other addons are for learning from only. |
| Name check | No addon called "Game Plan" was found, 18 Dec 2026. Near neighbours: War Plan and Master Plan (retail mission tables), and Forever's class "Plan" family (MagePlan, WarriorPlan). |

---

## 3. Architecture

### 3.1 Files

```
GamePlan/
  GamePlan.toc
  LICENSE.txt
  Libs/LibDeflate/

  Locale/enUS.lua          every word shown to the player, keyed (section 9.5)

  Core/Init.lua            namespace, constants, error routing
  Core/Events.lua          one event frame; register/unregister by owner; routes to handlers
  Core/Bus.lua             internal messages (STATE_CHANGED, FACTS_CHANGED, STYLE_CHANGED, SYNC_CHANGED)
  Core/DB.lua              saved data: defaults, upgrade steps, accessors
  Core/Slash.lua           slash commands
  Core/Util.lua            small shared helpers (copy, clamp, time, colour)
  Core/Codec.lua           GP1 codes: JSON -> deflate -> base64url + checksum

  Data/Master.lua          GENERATED from data/master.json (section 5.1)
  Data/Locations.lua       GENERATED: places to pick from and item sources (section 5.2)

  Model/State.lua          the plan, same shape as the website (section 4.1); normalising
  Model/Facts.lua          snapshots per character (section 4.3)
  Model/Characters.lua     which characters exist, matching, the "logged in once" rule

  Scan/Character.lua       level, class, race, faction, professions, honour, reputations
  Scan/Items.lua           bags, equipped, bank, gold, currencies
  Scan/Recipes.lua         recipes known, read from an open profession window
  Scan/Legacy.lua          Legacy challenges, points, perks, Explorer, quest chains
  Scan/Schedule.lua        when each scan runs (section 6); the "done is done" rule

  Logic/Legacy.lua         port of the website's Legacy totals, charStatus, account, contributions
  Logic/Advisor.lua        port of advSuggestions, advPrereqs, effort tags, tallies
  Logic/Professions.lua    port of allProfs and profession coverage
  Logic/Gear.lua           port of the shopping list, craft status and cost totals
  Logic/WowheadImport.lua  port of the website's Wowhead Sources reader


  UI/Style.lua             fonts and text size: our own font objects (section 8.3)
  UI/Colors.lua            class colours and the few website colours used inside pages (added with the first page that uses them)
  UI/Widgets.lua           thin wrappers over Blizzard templates, plus pills, bars, tables
  UI/Layout.lua            measuring and placing: columns, rows, wrapping, re-layout
  UI/Pool.lua              frame pools for rows and repeated widgets (added with the first list)
  UI/Window.lua            the main window, tabs, sub-tabs, page lifecycle
  UI/Minimap.lua           own minimap button, addon compartment, LibDataBroker launcher
  UI/Pages/Roster.lua      one file per page, mirroring the website (section 8.5)
  UI/Pages/Character.lua
  UI/Pages/Gear.lua
  UI/Pages/GearImport.lua
  UI/Pages/Professions.lua
  UI/Pages/Legacy.lua
  UI/Pages/Account.lua
  UI/Pages/Settings.lua
```

### 3.2 How the parts talk

- **Layers:** Scan → Facts, and UI → State. Logic reads State and Facts and returns plain tables. Pages read Logic results and draw them.
- **Lower layers never call upper ones.** Scan never touches UI; Logic never touches frames.
- **Changes are announced on the bus.** Scan writes Facts and fires `FACTS_CHANGED`. Editors write State and fire `STATE_CHANGED`. Pages that are visible listen and refresh; hidden pages are marked stale and refresh when next shown.
- **Logic is ported, not reinvented.** Each Logic function is a port of the matching website function, under the same name, with a comment naming its JavaScript original. When the website's logic changes, the matching Lua changes in the same commit, and the parity tests (section 11) prove they agree.
- **Events are owned.** Each module registers its events through `Core/Events.lua` under its own name and can drop all of them in one call. This is how the window's listeners go on when it opens and off when it closes (section 6).

### 3.3 Page lifecycle

1. The tabs are listed in one place (`UI/Pages/Tabs.lua`); each page file adds its page: `Build(frame)`, `Refresh(frame)`, `Layout(frame, width)`.
2. **Build** runs once, the first time the page is opened. It creates the page's fixed frames, and pools for repeated ones.
3. **Refresh** puts the current data in. It runs when the page is shown, and on the next frame after any plan or game-fact change while it's visible. It may take more frames from a pool when there's more data; showing the same data again creates nothing.
4. **Layout** then places everything for the width and text size. It also runs after a resize or a style change, and when a page asks (a notes box growing). It moves and resizes existing frames and never creates new ones.
5. If Build errors, the page shows a short note, the error goes to the error handler, and Build is tried again next time.

---

## 4. Data model

### 4.1 Plan state, same shape as the website

The addon keeps exactly the website's state object, with identical keys, so the two can be compared field by field:

```
state = { v = 2, account = Account, chars = { Char, ... }, sel = charId }

Account = { name, faction, ruleset, notes,
            zones = {}, recipeSkill = {}, currencies = {}, effort = {} }

Char = { id, name, surname, cls, race, spec1, spec2, hc, faction,
         level, levelGoal,
         profs = { Prof, Prof },        -- Prof = { p, skill, goal, drop, after = { p, skill, goal } }
         firstAid, fishing, cooking,    -- "", "Levelling", "Max"
         rank, rankGoal,
         t = { [challengeId] = "plan" | "done" | "ignore" },
         notes,
         gear = { link, src, pieces = { Piece, ... } },
         recipes = { [itemId] = true | false },
         effort = { [challengeId] = "q" | "m" | "b" | "h" },
         noLegacy }

Piece = { k = "g" | "e", slot, idType = "item" | "spell", id, src = { t = type, ... }, have }
```

Addon-only fields go under a `gp` key on each object (e.g. `char.gp = { guid, lastSeen, bank = true }`). The website keeps that key and hands it back untouched.

### 4.2 Which characters exist

- **A character exists once it has been logged into with the addon installed.** At that point it gets a facts snapshot and appears in the roster.
- **Matched by name** (one realm, one account). On first login the GUID is stored in `char.gp.guid`, and matching uses the GUID from then on.
- **Characters only on the website:** their plans are kept in saved data and handed back to the website unchanged at every sync, so nothing is lost. They aren't shown in game until they're logged into.
- **A logged-in character with no plan** is added to the plan automatically, filled in from facts.
- **Deleting a character from the plan** deletes its snapshot too.

### 4.3 Facts: one snapshot per character

```
facts[guid] = {
  name, cls, race, faction, level, seen = time,
  skills  = { [profession] = { skill, max } },
  rank,                                  -- highest honour rank reached
  reps    = { [factionId] = standing },  -- only reps still needed for an open challenge
  items   = { [itemId] = { bags = n, bank = n, equipped = n } },   -- everything, IDs and counts only
  bankSeen = time,                       -- when the bank was last read
  gold, currencies = { [currencyId] = n },
  recipes = { [profession] = { seen = time, [itemOrSpellId] = true } },   -- everything known
  perks   = { [perkId] = ranks },        -- Legacy perks bought (read only)
  explore = done | { parts... },         -- Explore Azeroth progress
}
legacy = { [challengeId] = true, points = n, max = n }   -- account-wide
quests = { [questId] = true }                             -- finished quests we track; never re-checked
```

**How facts override the plan:**

| Fact | Plan field it overrides |
|---|---|
| level | `char.level` (raised only, never lowered) |
| skills | the matching `char.profs[i].skill`; `firstAid`/`fishing`/`cooking` become "Max" at 300 |
| rank | `char.rank` |
| Legacy challenge done | `char.t[id] = "done"` on the credited character (section 6.2) |
| items | a gear piece's `have`, when that item is anywhere on that character |
| recipes | `char.recipes[itemId] = true` |

A value that comes from the game shows a small game marker, with a tooltip giving its age (e.g. "Level 42 · seen 3 days ago"), and can't be edited while the fact stands. The same marker appears on the website after an import.

---

## 5. Shipped data

### 5.1 Master data

The challenge list, classes, races, professions, rank names, rewards, zones, gear slots, gear categories and default effort tags must be identical on both sides.

- **One master file,** `data/master.json`, holding the website's tables: `CLASSES`, `SPECS`, `RACES`, `CRAFT`, `GATHER`, `SECONDARY`, `SEC_STATES`, `LV`, `SK`, `RANKS`, `CATS`, `TOGGLES`, `REWARDS`, `SPEND_CAP`, `TOTAL`, `ZONES`, `SKILLS`, `GEAR_SLOTS`, `GEAR_CATS`, `PROF_LEVEL`, `DNG_LEVEL`, `FIXED_EFFORT`, `RANK_EFFORT`, `EFFORT_TAGS`, and `ACHIEVEMENTS` (each challenge's achievement ID, filled once read from the game).
- **One script,** `tools/build-data.js`, writes the master data into a marked block in `index.html` and into `Data/Master.lua`. Neither copy is edited by hand. The script also builds the full challenge list (`ALL`, 65 entries) once, so both sides get it in the same order, and `--check` fails the tests if either copy is out of date.
- **One version number,** `DATA_VERSION`, in both copies and in every sync payload. A sync between different versions is refused, with a message saying which side to update.

### 5.2 Locations and item sources

For entering gear sources by hand, and for tidying imported ones.

- **Nothing is typed but the item.** Every place is picked from a list, so there are no NPC, quest, faction or zone IDs to know.
- **The shipped places** (`data/places.json`, compiled once from factual sources and committed):
  - every Forever dungeon (wings kept as headings) and the three open raids, with their bosses: 316 in all. Dungeon bosses come from the Forever Dungeon Journal's lists, each NPC ID checked against forever-db's NPC names. Hyjal Summit and The Barrow Deeps bosses ship by name, because no NPC IDs are published yet; a drop from one is stored with a boss name in place of an NPC (the website shows it as written).
  - the reputation factions with their IDs (AltStable's measured Forever list; the classic ones also match quest rewards), and every quartermaster that sells for reputation, with its faction and zone.
  - no other vendors, as there are too many, except Pix Xizzix in Stranglethorn Vale, who sells for the Tarnished Undermine Real (currency 3469).
  - new zones (the nine Forever dungeons, the two raids, Riverglades, Zephras Isle, Shen'dralas) are in the master data's ZONES, so the website names them too.
- **The shipped item sources:** the source of every item in the owner's pre-BiS lists (Wowhead Sources exports, in `data/prebis/`), read with the website's own reader.
- **`tools/build-locations.js`** writes `Data/Locations.lua` from the lists, `data/npcs.json` (hand-checked NPC names) and `data/places.json`.
- **Places a plan already names** (an imported list may name a boss or vendor we don't ship) are offered in the lists too, so editing an imported piece never loses its place.

---

## 6. Reading the game

### 6.1 When things are read

**Nothing is read at logout.** The first in-game test (19 Dec 2026) showed that by `PLAYER_LOGOUT` Forever is tearing the character down: bags, worn gear and professions read as empty and Legacy points as 0, and those reads overwrote good data. AltStable's notes say the same for rested XP. So things are read **a few seconds after login** (once the game has loaded them), **when the window opens**, and **when the game says they changed**. A burst of changes leads to one read two seconds after it ends. The saved data is still written at logout, with what was last read.

| Data | When it's read |
|---|---|
| Name, surname, class, race, faction | Login (straight away). Forever gives every character a surname: from client 1.60.1.70009 it's the second return of `UnitName("player")` (the old realm slot); earlier builds gave "First Surname" as one string (both measured by AltStable). Both shapes are read. A plan character is linked by first name and surname. |
| Level | Login, window open. Also a level-up listener (it fires 59 times in a character's life), which turns itself off at max level or for characters marked as bank characters. |
| Profession skills (main and secondary) | Login, window open, and after a skill-up (`SKILL_LINES_CHANGED`) |
| Recipes known | While a profession window is open (the only time the game shows them), half a second after the list stops changing. Never from a linked, guild or NPC crafting window, nor while the window reports a profession name we don't know (it can be blank while filling in). |
| Bags and equipped gear | Login, window open, and after bag or gear changes (`BAG_UPDATE_DELAYED`, `PLAYER_EQUIPMENT_CHANGED`) |
| Bank | When the bank opens, and after bag changes while it's open. Not on closing: the game has already stopped showing it. |
| Legacy challenges and points | Login, window open. Plus "achievement earned", which reads only when the achievement is a Legacy challenge. A done challenge is never re-read. |
| Worn enchants | With the bags and worn gear: each worn item link's enchant ID (0.8.0). |
| Reputations | Login, window open, and five seconds after a burst of `UPDATE_FACTION` (reputation comes with every kill). Shown on the Character card's Reputation tab (0.7.3). |

**Left out until a feature needs them** (section 0: nothing is read that nothing uses): honour rank (Forever has no API for it found so far), gold, currencies, Legacy perks, Explore Azeroth per character and quest chains. The website doesn't use any of them yet; each comes back with the feature that does.

**Listeners, window open or closed:** level-up (below max level, not on bank characters), bag changes, gear changes, skill-ups, reputation changes, entering a new zone (for the dungeon line), the bank opening, a profession window opening and "achievement earned". The closing events (bank, profession window) are only listened for while that window is open. Bag and skill events are frequent in play, but each burst costs one short read.

**Combat:** a scan due during combat waits for combat to end.

**Never replace good data with nothing.** A read is skipped as a whole, keeping the last good snapshot, when:
- the game hides a value (a "secret value");
- the bags (or the bank) show no slots at all: the game isn't showing them;
- the profession list comes back empty for a character who had professions;
- Legacy points read lower than before (they're never lost) or the maximum reads 0. (The logout read in the first test gave a maximum of 130; read normally it's 65, one point per challenge.)

**What a read changes in the plan** (`Model/FromGame.lua`, the only file that writes game facts into the plan):
- Level only ever goes up.
- Professions go into the slot that plans them (or its replacement), otherwise into an empty slot or one the character no longer has. Goals are kept. Secondaries become Max at 300, otherwise Levelling.
- Recipes are added to `char.recipes`, keyed by recipe ID as a string, as the website does.
- A gear piece is ticked as owned once it's in the bags, bank or worn. A tick is never taken away by the addon.
- Legacy challenges: see 6.2.

### 6.2 What the game gives

- **Legacy challenges are achievements.** An achievement is a Legacy challenge when `C_Traits.GetTraitCurrencyForAchievement(4225, id) > 0`. There are 65, readable from login. Completion is **one state for the whole Battle.net account**, and the game doesn't say which character earned it. Learned from AltStableLegacy's notes on the 1.60.1 client.
  - **Finding them:** the achievement list is walked once per game build (`GetBuildInfo`), and the IDs are saved. Each is matched to one of our 65 challenges by `Master.ACHIEVEMENTS` (all 65 IDs, confirmed in game 19 Dec 2026 on build 71542), then by name or description for any new ones. The hidden command `/gameplan legacy` lists any the game has that we couldn't match. If the list comes back empty, it's tried again next read.
  - **Credit:** when the game says a challenge is done and the plan doesn't already count it, it's credited automatically to one character who exists in the game: first the character who has it planned, then the highest-level character who qualifies (bank characters never; class challenges need that class, craft challenges that profession, PvP challenges a character who isn't hardcore), ties going to the first in the roster. This uses the website's own `charStatus` and `account` rules, ported early from step 6 with parity tests. Who gets the credit matters little (owner, 19 Dec 2026); what matters is that it counts.
  - **Counted even with nobody to credit:** if no character who has logged in could have done it (Master Warlock done in game, but only a warrior logged in so far), it stays uncredited and still counts as earned, shown as done in game with no character named (`Legacy.WithGame`, on top of the website's `account`).
  - A tradeskill challenge's criteria hold the account's best skill in that craft. Explorer is per character.
- **Legacy points** are renown on the Legacy Track (faction 2802), out of `GetMaxAvailableTraitCurrency(4225, false)`. They're shown beside our own count, and flagged if the two differ.
- **Legacy perks** are a trait config, the same system as class talents. Read only. We never buy or refund perks.
- **Reputations:** `C_Reputation.GetFactionDataByIndex` lists what the player's Reputation window shows, headings included, in its order; `currentStanding` is the raw value (Classic standings: Neutral from 0, Friendly 3000, Honored 9000, Revered 21000, Exalted 42000). A faction under a heading the player has folded isn't listed, but `GetFactionDataByID` still answers for it (measured by AltStable), so the shipped factions and any the character had before are read by ID. Headings are never opened or shut by us: that would change the player's own window. The game's names, headings and order are kept for the account (`db.factions`); each character's standings go in its facts (`reps`). A faction under the Inactive heading keeps the heading it was last seen under.
- **Quests:** `C_QuestLog.IsQuestFlaggedCompleted`.
- **Field of Honor:** each week is a quest in a chain (weeks 1 to 4 are quests 96912 to 96915; the later IDs are still to be found). The Legacy challenges for weeks 4, 7 and 10 are achievements in the Legacy PvP category (15620), so they're read like every other challenge, and no quests need watching.

---

## 7. Sync with the website (dropped)

Dropped on 22 Dec 2026, before it was built: sync was only ever for the owner to move data across quickly, and the website is being phased out. The hidden `/gameplan link` and `unlink` commands, the hidden Sync tab and the saved `sync` setting were taken out in 0.8.0 (saved data version 4 removes the setting). The plan's shape still follows the website's where the logic was ported with parity tests, which costs nothing and keeps those tests meaningful.

## 8. User interface

### 8.0 Design conventions (from the redesign mock-ups, 21 Dec 2026)

Every page was redrawn with the owner, page by page; the agreed pages are in 12, step 8d. These are the rules that came out of it, for any page added later.

1. **Lists of things live in a raised side list.** When a page is about one of several things (characters, Legacy categories, settings sections), the things sit in a raised panel on the left: a heading with a count, a lighter fill, brighter top and left edges, a soft dark shadow texture below right. Each entry is a small card with a coloured left edge (class colour, or gold), a name, a short second line, and a value on the right (points, pieces left, a small bar). The picked entry is lit gold. A whole-account entry ("All characters", "All categories") comes first, set apart by a line. A gold divider that fades at both ends separates the list from the right side, whose cards are a shade darker, so the list reads as the higher level. The picked thing is shared between pages that show the same kind of thing.
2. **The picked thing gets one card, shaped like the character card.** An icon in a gold ring, the name large (class colour for a character), one coloured line under it, then chips of current values only (goals and plans go inside the tabs). A button for the most likely next step sits in the header's top right ("Gear planner · 8 to get →"). A full-size progress bar goes in the header when the thing has one.
3. **Sub-pages are tabs nested in that card,** under the header (Blizzard's top-tab look), not buttons on the window. A tab can carry a small count. The window keeps only its bottom tabs.
4. **Sections inside a tab use underlined section tabs:** "All" first, then one per section with a count badge, one size smaller than the card's tabs. Empty sections get no tab. The last pick is remembered. Who-pickers use the same style (Everyone, then names in class colour with counts).
5. **Things you collect are icon tiles:** the slot or kind above, the icon with a quality border (round for spells and enchants), and one detail line below (where it comes from, a price, a skill level, a standing). Pointing shows the game's own tooltip. Owned or done gets a green tick badge on the corner and keeps full colour. Empty places are dashed sockets with a slot glyph, clicked to fill.
6. **Groups of tiles are cards in a grid,** under section headings: the heading in gold capitals with a gold count badge and its totals on the right; each card with its name, a count badge, a short subtitle, sub-rows (a boss, a character) with their own counts, and a totals line where money is owed. Within a section, the card covering the most goes first and carries a "Best next stop" ribbon.
7. **Progress is a bar:** green for earned or skill now, blue for planned, a blue mark for a goal, faint lines at milestones. Counts read "earned +planned / total". Status icons: green tick earned, blue clock planned, grey dash not covered.
8. **Adding and importing happen in popups** over the window (a dim behind, a gold-edged dialog, a title saying what and where, the fields, then the action and Cancel). The page itself stays a clean view of the plan.
9. **Actions are quick and undoable:** a click ticks in place with an Undo bar for a few seconds, a ✕ clears at once with Undo, and things don't jump about until the page is left. Only destroying a whole plan (Start fresh, deleting a profile) asks for a second click.
10. **It's a planner, so nothing is dimmed, hidden or locked** for level, reputation or skill. Requirements show as facts in tooltips, never as gates.
11. **Every number on a summary is a way in:** stat cards and chips open the page or tab that explains them.
12. **Counts and names everywhere:** headings, cards, tabs and list entries show their counts; characters always appear in class colour.
13. **Text that says the obvious goes.** Pages don't explain themselves in paragraphs; a short grey note under a control is enough, and only where a choice needs it.

How the code keeps to these (learned building them in 0.7.0):

- **One home for the look.** `UI/Parts.lua` holds every shared piece: Box (card, deep and raised fills), Badge, Divider, SideList and SideLayout, Header, CardTabs, SectionTabs, SectionHead, Tiles, Popup and Undo. A page composes them and never draws its own variant; a new look goes into Parts first.
- **A tab's controls live on a frame of their own,** the size of the page and shown only while the tab is picked. Hiding a tab is one call, and its cards draw above the header card's box because a child frame sits over its parent.
- **Page tabs are remembered in `ui.sub[page]`** (and `ui.sub.shopping`, `ui.sub.legacyCat` for the inner pickers), read through `Pages.Sub`. `Window.Open(tab, sub)` hands `sub` to the page's own `Open(sub)`; the window has no sub-tabs of its own.
- **Popups belong to the page that opens them:** made on first use over the window frame, laid out by that page's Layout step while open, closed when the page is opened again.
- **The UI reshapes, the ported logic stays the website's.** Splitting dungeons by wing, keeping ticked pieces in place and counting what's left happen after the parity-tested `Gear.ShoppingList`, in `UI/Pages/GearShop.lua`.
- **Timed UI (Undo) checks the clock** (`GetTime`) rather than clearing itself from a timer, so the stand-in game, which runs every timer at once, sees what a player sees.
- **No leftover words:** the wording check fails on a string nothing uses, as well as on a missing or doubled one.

### 8.1 Blizzard frames, website layout

Checked 18 Dec 2026 against Forever addons that run on the 1.60 client, then confirmed in game by the owner on 19 Dec 2026 with build 0.1.0 (window, bottom tabs, sub-tabs, menus, sliders, scrolling, minimap button; no errors in BugSack). A frame counts as **confirmed** when an addon built only for Forever uses it, and as **likely** when only an addon that supports several game versions uses it, or when Blizzard's own Forever interface depends on the same system. Anything not confirmed is created with a fallback, and gets a check on the first in-game test.

| Part | Template or system | Status on Forever | Evidence | Fallback |
|---|---|---|---|---|
| Window | `PortraitFrameTemplate` | Confirmed | Alts Forever, DungeonJournal | `ButtonFrameTemplate` (Syndicator, DungeonJournal) |
| Tabs | `PanelTabButtonTemplate`, along the bottom edge, with `PanelTemplates_SelectTab`/`DeselectTab` | Confirmed in game | TSM (merchant tab); the select functions are confirmed by OneForAll | the same tab drawn from Blizzard's `uiframe-tab` art, as Altoholic Forever does |
| Sub-tabs | A row of `UIPanelButtonTemplate` buttons, the current one held lit (`LockHighlight`). Replaced in 0.7.0 by tabs inside each page's card, drawn from plain textures (`Parts.CardTabs`) | Confirmed | AltStable, Alts Forever and others | none needed. (`TabSystemTemplate` was dropped: TSM only uses it on retail.) |
| Buttons | `UIPanelButtonTemplate` | Confirmed | AltStable, Altoholic Forever and others | none needed |
| Check boxes | `UICheckButtonTemplate` | Confirmed | AltStable (every module) | none needed |
| Text boxes | `InputBoxTemplate` | Confirmed | AltStable, Altoholic Forever | none needed |
| Multi-line paste box | `InputScrollFrameTemplate` | Likely | Bagnon (BagBrother) | a plain edit box in a `ScrollFrame` |
| Dropdowns | A `UIPanelButtonTemplate` button showing the current choice, opening `MenuUtil.CreateContextMenu` with radio entries | Confirmed | Alts Forever, Altoholic Forever | none needed. (`WowStyle1DropdownTemplate` was dropped: only multi-version addons use it.) |
| Sliders | `OptionsSliderTemplate` | Confirmed | AltStable, Altoholic Forever | none needed. (`MinimalSliderWithSteppersTemplate` was dropped: no Forever addon uses it.) |
| Scroll lists | `WowScrollBoxList` with `CreateScrollBoxListLinearView` and `MinimalScrollBar` | Likely (checked when the first list is built) | Syndicator (list), DungeonJournal (scroll bar); Blizzard's own settings panel on Forever is built on ScrollBox | none planned; checked first in game |
| Panels inside pages | `InsetFrameTemplate` | Confirmed | Alts Forever, OneForAll | none needed |
| Our font objects | `CreateFont` | Confirmed | OneForAll, Skillet | none needed |
| Options page | `Settings.RegisterCanvasLayoutCategory` | Confirmed | Blackthornes, Alts Forever | none needed |
| Addon compartment | `AddonCompartmentFrame` / TOC fields | Confirmed | OneForAll, TSM, BagSync | none needed |
| Memory check | `UpdateAddOnMemoryUsage`, `GetAddOnMemoryUsage` | Confirmed | several | none needed |
| Tooltips | `GameTooltip` | Confirmed | all | none needed |

**Kept from the website, drawn inside those frames:**
- the same pages, sections, headings and wording, in the same order;
- class colours on character names;
- status pills (Plan, Done, Ignore, Covered, Nobody and so on) in the website's colours;
- the Legacy progress track with reward marks;
- the summary bars and counts.

The website's dark panels, rounded boxes and banner are not reproduced.

**Depth (19 Dec 2026, after the owner found the first pages flat):** every section is a card: a dark panel with a thin gold-grey edge and a gold header band (a class-colour band for a character's header), drawn as textures on the page behind its content so it can never cover text or controls. Tables have a darker header band, alternating stripes, and the Auction House row highlight and selection atlases (a plain colour if a client lacks them). The Roster's numbers are small cards with an icon and a coloured top edge; the character picker's entries are small cards with a class-coloured edge. Effort tags are coloured Quick green to Huge red. Bars use Blizzard's status-bar texture in a thin frame. Every texture and atlas used is one other Forever addons already use. The colours and strengths live in `UI/Kit.lua`, so the look is tuned in one place.

### 8.2 Navigation, same as the website

| Tab | Inside it (8.0: side list, card tabs, section tabs) |
|---|---|
| Roster | stat cards, the roster, Professions and Classes |
| Character | character list · card tabs Details · Professions · Legacy |
| Gear | All characters + character list · card tabs Gear planner · Shopping list (section tabs) |
| Professions | a card per profession, grouped |
| Legacy Points | summary · category list · card tabs Progress · Advisor (Who tabs) |
| Account & data | one card · tabs Details · Data |
| Sync | none (only when unlocked) |

Settings opens from a button in the title bar, and from right-clicking the minimap button; it has a side list of sections. The last tab, the card tab inside each page and the section tab are remembered. Until 8d the sub-pages were buttons on the window (8.1's "Sub-tabs" row); they move into the cards.

### 8.3 Fonts and text size

- **Our own font objects.** `UI/Style.lua` creates one font object per role (body, small, note, label, heading, large heading, number) with `CreateFont`, based on Blizzard's standard fonts. Every font string in the addon uses one of them. Changing a font or the text size updates the font objects, so all text updates at once, then a re-layout pass runs. Nothing is rebuilt.
- **Text size is independent of window size.** The window's scale applies to frames. Font objects are sized as the chosen size divided by the window's scale, so text appears at the chosen size whatever the window size.
- **Two exceptions, both window chrome:** the bottom tabs keep Blizzard's fixed-height tab art, so their text is capped at a size that always fits; and the title bar keeps Blizzard's own title font.
- **Nothing that holds text has a fixed height.** Rows, buttons, inputs and headings take their height from the font object's line height, plus padding. Column widths come from measured content. Bigger text in a smaller window grows rows and wraps instead of overflowing.
- **Choices:**
  - Font for body text, headings and numbers. Default: Blizzard's standard fonts. Extra fonts are listed if LibSharedMedia is loaded.
  - Text size: Small, Normal, Large and Extra large, plus a slider.
  - Window size: a percentage slider.

### 8.4 Minimap button

- Our own button, with no LibDBIcon. It sits on the minimap's edge, drags around it, remembers its angle, and works on square minimaps.
- If a minimap-button collector takes the button, we stop positioning it.
- Left-click opens or closes the window. Right-click opens Settings.
- The tooltip shows the account's Legacy points, the next reward, and the Advisor's top pick.
- Also in the game's addon compartment.
- A LibDataBroker launcher is registered only if another addon has already loaded LibDataBroker.
- The button can be turned off.

### 8.5 Pages

The redesign in step 8d (section 12) replaces the layouts below; the contents stay. Before it, each page mirrored the website section by section, and sections that folded on the website folded here.

- **Roster:** the character table (with drag to reorder), class and race icons, and the race and class summary.
- **Character**, with the summary line, badges and the Ignore for Legacy Points tick:
  - **Details:** name, surname, class, race, specs, hardcore, faction, level and goal, notes.
  - **Professions:** the two slots, drop at max and the replacement profession, secondary professions, recipes wanted.
  - **Legacy:** the challenge list with —/Plan/Done/Ignore, rank and rank goal, and "Legacy Points this character adds".
  - Game-confirmed values show the game marker and are locked.
- **Gear:**
  - **Gear planner:** Gear and Enchants panels, Import (section 8.6), and adding or editing pieces by hand (section 8.7).
  - **Shopping list:** cards per category, item names, ticks with Undo, the cost total and vendor totals, and an account-wide view.
  - "Have" is ticked automatically from bags, bank and equipped items.
- **Professions:** profession coverage, the same table as the website.
- **Legacy Points:**
  - **Overview:** account totals, rewards progress, and the Horde and Alliance breakdown. The game's own points total is shown beside ours.
  - **Legacy Advisor:** Who, category filters (empty ones hidden), effort tags editable for the account and per character, prerequisites raising a tag, the tally by tag, and planned above unplanned.
- **Account & data:** account name, faction, ruleset, notes, and Start fresh (with confirmation).
- **Sync** (hidden): status, last sync, paste code and Review, show export code, the review list.
- **Settings:**
  - Sections: General, Appearance (fonts, text size, window size, class colour), Minimap, Sync (hidden).
  - Each option has a short grey line under it.
  - Destructive buttons need a second click within 4 seconds.

### 8.6 Importing a Wowhead list

The game can't open web pages, so this is copy and paste.

1. **Import** on the Gear planner opens a window with a large text box, Import and Cancel buttons, and short numbered steps:
   1. Open Wowhead's WoW Forever Gear Planner.
   2. Build or open the set.
   3. Open the Sources panel and copy its export.
   4. Paste it here.

   The steps sit beside a copyable box holding `https://www.wowhead.com/forever/gear-planner`.
2. **Reading it:** the same reader as the website (`Logic/WowheadImport.lua`), so both read it identically.
3. **Sources** are kept as read; the places they name are offered when adding or editing pieces by hand (section 5.2).
4. **Errors:** a plain message, such as "This doesn't look like Wowhead's Sources export", or a list of lines that couldn't be read. Everything else still imports.

**Possible later addition:** Wowhead's Forever planner links are scrambled today. If Wowhead moves Forever to the readable link format its Classic planner uses, pasting a link could be added. It would bring items only, with sources filled from the location tables.

### 8.7 Adding gear by hand

1. **Item:** shift-click an item link into the box, type an item ID, or drop an item from the bags. For an enchant, pick the spell instead.
2. **Slot:** guessed from the item, and changeable.
3. **Source:** filled in automatically if the item is in the shipped item source table. Otherwise choose:
   - **type:** Dungeon or raid, Vendor, Reputation, Quest, Crafted, Drops in a zone, World drop, Other;
   - **place,** picked from a list for the type: the dungeon or raid, then its boss or "Anything in it (trash)"; the vendor; the faction; the zone; the profession (the recipe is optional);
   - **optional details:** cost (gold, or an amount of a currency picked from a list) and standing.
4. Pieces can be edited and removed, as on the website.

### 8.8 Website-only features

Google Drive sync, CSV export and import, and Wowhead links. In game, game tooltips take their place.

### 8.9 Docking (later)

When a vendor window opens, the shopping list can sit beside it, filtered to that vendor's items. Optional and off by default.

---

## 9. Behaviour details

1. **Saved data upgrades:** `GamePlanDB.version` is checked at load, and upgrade steps run in order.
2. **The plan stays valid:** the website's `normChar` and `normState` rules are ported, so bad data from either side is cleaned the same way.
3. **Item info loads in the background.** Rows show "Loading…" until the game has the item, then fill in.
4. **Combat:** the window can be open in combat, but editing pauses with a note, and scans wait until combat ends.
5. **Language:** English only for now. Every string goes through `L.KEY` from `Locale/enUS.lua`, using the website's wording, so translations can be added as new files later.
6. **Memory command:** `/gameplan mem` prints the addon's memory use, for the pre-release check.

---

## 10. Website changes

1. Rename to **Game Plan** (title, header, footer). The GitHub address stays the same.
2. Generate the master data block from `data/master.json`, with `DATA_VERSION`.
3. Keep the `gp` key on characters and the account, unused.
4. Facts storage, the game marker with its age, and locking game-confirmed fields.
5. Hidden sync controls: Import from game (remembering the file in Chrome and Edge), Export to game (`GP1:` code), the review list and the baseline.
6. Manual gear editing with the same source types and location table as the addon. The website also loads the shipped location table and player-shared additions.
7. The challenge → achievement ID mapping in the master data.
8. The game's own Legacy points total shown beside ours after an import.
9. Challenges the game says are done count as earned on the website too, even with no character carrying them (from the payload's `legacy`), as `Legacy.WithGame` does in the addon.

---

## 11. Testing

- **Logic parity:** a shared set of test plans (`tests/cases/*.json`) is run through the website's logic (Node) and the addon's Logic files (Lua 5.1). `tools/parity/website.js` copies the named functions straight out of `index.html`, so the test always checks the website's current code. Legacy totals, contributions, Advisor lists and tallies, shopping lists and cost totals must match exactly. Run on every change to either side.
  - Functions that need the whole plan go through a pair of adapters (`tools/parity/adapters.js` and `adapters.lua`, kept in step) that run them on a case and give characters by ID.
  - Most cases are generated from a fixed seed by `tools/parity/make_cases.py` (random but realistic plans, every source type, Hardcore and bank characters, ties), plus hand-written ones for edge cases. Rerun it after changing the master data.
  - The tests are checked by breaking a port on purpose: each break that changes a result must fail a test. Done for step 6: 16 breaks, every one that can change a result caught.
  - Matching JavaScript exactly means: a stable sort (`Util.StableSort`), `localeCompare` order for names (`Util.CompareText`), the same bracketing in float sums (the order changes the last digits and so ties), and treating an unknown effort tag as "never harder", as JavaScript's comparison with `undefined` does.
- **Wowhead reader parity:** the same Sources exports, read on both sides, must give identical pieces.
- **Codec:** codes made on one side decode on the other, including large plans and names with accents.
- **Stand-in game:** `tools/stub/wow.lua` and `tools/stub/run.py`, a fake WoW API under real Lua 5.1. It is strict: an undefined game function, frame method or global is an error, so a misspelt API fails a test. Every test runs in a fresh Lua state and fails if any error reached the error handler or any global beyond those in section 0 was left behind. It loads the addon, opens every page, uses every control, tries every font and the extreme text and window sizes, and reports errors and unknown API calls. It also counts frames and memory before and after each page opens, and fails if a re-layout creates new frames. Run before every commit.
- **Syntax:** every Lua file compiles cleanly under Lua 5.1.
- **In game, before each release:** BugSack installed, every tab opened, `/gameplan mem` noted, and a short `/etrace` check that nothing fires constantly. Blizzard's per-addon profiler is used if the Forever client has it.

---

## 12. Build order

Built in sections, each tested by the owner before the next.

1. **Check the client:** done 18 Dec 2026 (section 8.1 and 6.2). The "likely" templates get checked on the first in-game test.
2. **Core:** Init, Events, Bus, DB, Slash, Util; the stand-in game and test runner. Done 18 Dec 2026: 23 tests.
3. **Style and window:** font objects, the window, tabs and sub-tabs, the page lifecycle, the minimap button, Settings (Appearance and Minimap). This proves the look and the font rule early. Done 18 Dec 2026: 58 tests in all, including one that fails if restyling or resizing creates any new frame. The other tabs show placeholder pages until built (`UI/Pages/Placeholders.lua`, deleted line by line as real pages arrive). The Settings class colour option waits for the character pages.
4. **Data:** master data and its build script, State, Characters, Facts. Done 19 Dec 2026. The website now reads its tables from the generated block (checked page by page against the old version: identical) and keeps the `gp` field. Parity tests (`tools/parity/`) run the website's own `normState` against the addon's port on messy plans. 78 tests in all.
5. **Scans:** every scan in section 6, with the schedule and the "done is done" rule. Done 19 Dec 2026: 126 tests in all. The first in-game test of it found that logout reads come back empty, so the schedule now reads after login and on change instead (6.1). The read list was cut to what the website uses (section 6.1). `Logic/Legacy.lua` (allProfs, charStatus, account) came forward from step 6 because crediting needs it.
6. **Logic:** Legacy, Professions, Advisor and Gear ports, with parity tests. Done 19 Dec 2026: 485 tests in all: 130 addon tests and 355 parity cases (the Advisor's run each plan for every Who, 321 runs in all).
   - Logic the website kept inside its page code was first moved into named website functions, unchanged in behaviour: `legacySummary`, `profCoverage`, `advCounts` and `advView`. Checked page by page (13 pages) and view by view (97 Advisor, Legacy and Professions views, with and without Hardcore characters): identical.
   - Ported: `contributions`, `legacySummary` (Logic/Legacy.lua); `profCoverage` (Logic/Professions.lua); `levelCost`, `effortLabel`, `advSuggestions`, `advPrereqs`, `advCounts`, `advView`, `applyAdvice` (Logic/Advisor.lua); `stopOf`, `shoppingList`, `sumCosts`, `profOf`, `craftStatus`, `wantedRecipes` (Logic/Gear.lua).
   - Gear names (NPCs, factions, zones) come from a names source passed in. `Gear.Names(state)` works as the website does before it has any Wowhead names; step 8 adds names from the game and the location tables.
   - `Legacy.Contributions` lists challenges in master-data order; the website's order is the order it happened to find them in. Same content, compared in that order.
   - The Advisor's reasons go through the locale table with the website's wording, so they can be translated and are still checked word for word.
   - The Wowhead Sources reader moves to step 8 with the rest of gear import.
7. **Pages:** Roster, Character, Professions, Legacy Overview and Advisor, Account. Done 19 Dec 2026: 508 tests in all, 22 of them for the pages (every page with a full plan and every character, every control clicked and every box typed into, no frames made when showing the same plan again, and what each page shows).
   - Shared pieces in `UI/Kit.lua`: pooled tables (columns sized from their text, wrapping columns giving way when narrow, rows that can be dragged to reorder), coloured text in place of the website's pills and chips, class and race icons as inline text (the atlases AltStable found on Forever), the points track and form fields.
   - The website's header strip (characters, classes, crafts, Legacy points) sits at the top of the Roster.
   - Every Legacy total includes challenges the game says are done that no character carries (`Legacy.WithGame`), shown as "Done (in game)".
   - Values the game has confirmed (name, class, race, faction, level, profession and secondary skills) are locked, with "from the game, 3 hours ago" by the label.
   - Moved: the character's "recipes wanted" panel to step 8 (it belongs with gear); the sub-tab badges ("2 to check", Legacy counts) and the minimap tooltip to step 10.
   - Not built: the "Horde and Alliance breakdown" listed for the Overview in 8.5. The website has no such section; to discuss.
8. **Gear:** the planner, shopping list, Wowhead import, manual entry and the place tables. In parts:
   - **8a, done 20 Dec 2026** (550 tests):
     - The owner's nine pre-BiS lists are in `data/prebis/`. Read with the website's reader, they showed forms it didn't know (token items handed in at a vendor, class quests with a gold price, a bare Drop, Quest ([zone]) with no ID, cells with several source lines). The website's reader now reads them all, with two new source types, token and world drop. Existing plans show identically on every page.
     - `Logic/WowheadImport.lua` ports the reader; 20 parity cases (the nine lists and edge cases) match the website exactly.
     - `tools/build-locations.js` writes `Data/Locations.lua` from the lists and `data/npcs.json`: hand-checked NPC names, and the source of every item in the lists (137) for adding gear by hand in 8b. Names the game gives (items, spells, quests, factions, currencies, areas) come from the game (`Scan/Names.lua`), loaded on demand. NPC names can't, so only checked ones ship (8c adds every boss and quartermaster). NPC 250076 (a Hyjal Summit boss in the warrior list) shows as "NPC 250076" until confirmed.
     - The Gear planner: one character or the whole account, the plan card with the Wowhead link, the import (steps, the planner address to copy, a paste box), the Gear and Enchants tables (a click toggles Have; the game ticks what's in the bags, bank or worn, including straight after an import), and the shopping summary. The import sits inside the plan card, as on the website, rather than in a window of its own.
     - The Shopping list: a card per category, stops with counts and costs, a click marks a piece Have with Undo, the total cost.
     - Recipes wanted, on the Character's Professions tab. Opening a profession window settles Known and Not known for every recipe a plan wants from it.
     - Item names are in their quality colour, and pointing at a piece shows the game's own tooltip.
     - Left for later: the website's "Copy as text" (the game can't write the clipboard, so it needs a select-and-copy box) and its zone and currency namers (names typed on the website reach the addon with sync).
   - **8b, done 20 Dec 2026** (566 tests):
     - The Add a piece card on the Gear planner: Item or Enchant; the item box takes a typed ID, a Wowhead address, a shift-clicked link (a hook after the game's `ChatFrameUtil.InsertLink` / `ChatEdit_InsertLink`, only while the box has focus) or an item dropped from the bags (`GetCursorInfo`). The slot is guessed from `C_Item.GetItemInfoInstant` (a second ring or trinket goes in slot 2). An item in the shipped list fills its source in.
     - Otherwise: Comes from (boss or NPC drop, zone drop, world drop, quest, vendor, token at a vendor, crafted, reputation, other), then Where, from every known location of that kind (the shipped list, every piece in the plan, the player's own) with New location... at the end; then cost (gold or a currency), standing, or the recipe as needed. The form says what's still missing, and shows the piece as it will read.
     - Right-click a piece in the planner to edit or remove it in the same form; a price read to the copper is kept unless changed.
     - Sources stay in the website's shape (`Logic/Locations.lua`), so sync and the Gear logic read hand-added pieces as imported ones.
     - A location the player adds is kept in `GamePlanDB.locations` (with an NPC name they type) and offered from then on. Settings has Share my added locations: a `GPL1:` code (an ordered text of the locations, in base64, so the same locations always give the same code) to copy and post. `ReadShareCode` reads one back, for checking codes before merging them into the shipped table.
     - Not built: matching imported sources to existing locations by name. Sources are matched by ID (an NPC, quest, faction or zone ID is the same everywhere), which covers it without guessing.
     - Replaced in 8c: typed-in locations, `GamePlanDB.locations` and the share code.
   - **8c, done 20 Dec 2026** (572 tests): the owner found the form too complex, so every place is now picked from a list (section 5.2), and nothing is typed but the item.
     - Comes from → Dungeon or raid (dungeons, then raids, by name) → Boss (in the journal's order, under wing headings, with "Anything in it (trash)" last, which is a zone drop); Vendor (quartermasters labelled with their faction); Reputation (factions by name); Quest (an optional zone; no quest ID); Crafted (the profession; the recipe is optional and takes a shift-clicked link); Drops in a zone; World drop; Other (a note). Costs pick their currency from a list (shipped, named on the account, or used in the plan).
     - Faction and currency names come from the game, falling back to the shipped English names.
     - The website: a drop may name its boss instead of an NPC; a crafted piece may have no recipe (spell 0), which wants no recipe on the Professions page. The parity cases include both. Existing plans show identically on every page.
     - Saved data version 2 drops the old `GamePlanDB.locations`.
     - A piece imported as a token at a vendor keeps its source when edited; tokens aren't offered for new pieces, as one needs the token's item ID.
8d. **UI redesign, agreed from mockups. Built in 0.7.0 (21 Dec 2026)** as below, with these details settled in the build:
   - The Add popup keeps a Slot box (filled from the socket and the item, so a ring or trinket can go in either slot); an item for another slot says "(goes in Wrist)". A piece added to, or edited into, a slot that has one replaces it.
   - Enchant sockets: Head, Shoulders, Back, Chest, Wrist, Hands, Legs, Feet, Main Hand, Off Hand, Ranged, plus any other slot an imported enchant names.
   - Ticking enchants from the worn item is not built (still a possible extra).
   - Wing card names read "Blackrock Spire · Upper", "Dire Maul · East"; trash reads "Stratholme (any wing)".
   - 0.7.4: a piece's wing is its boss's, else the item's own from `data/wings.json` (compiled by `tools/extract-wings.py` from AtlasLoot Classic Forever's dungeon tables: Blackrock Spire, Dire Maul and Scarlet Monastery, trash included; an item AtlasLoot lists in two wings stays on "(any wing)"). Dire Maul North's tribute-chest items get their own "Tribute run" row on the North card, and "Tribute" under the tile on the planner.
   - 0.7.4: right-click edits a piece on the shopping list too (picking whose piece it is in All characters), and every tile's tooltip says "Click: tick or untick · Right-click: edit". Shift-click is left to the game (linking the item in chat).
   - The profile picker sits in the Account card's top right; the Data tab renames, copies, adds and deletes profiles.
   - Characters set to Ignore professions also drop out of Recipes wanted (website too).
   - The roster's top row: This character (with a level bar and a "Shopping list · N pieces" button), then Characters, Professions and Legacy Points cards that open their tabs.
   - **Shopping list (agreed 21 Dec 2026):** every section (Dungeons, Raids, Vendors, Reputation, Quests, Crafted, Enchants, World drops) is a heading with its totals, holding one card per stop.
     - Each piece is an item icon (quality border) with its slot above and the character's name (class colour) below, then one detail line: the price for vendors (game coin or currency icon), the standing for reputation, the required skill level for crafts and enchants. Pointing at it shows the game's tooltip; a click marks it Have (greyed, with a tick).
     - Crafted pieces show the finished item's icon; enchants show the spell's icon, drawn round to tell them from items. A craft with no recipe has no level line.
     - Card subtitles: the vendor's faction and zone; who can craft or enchant (the old "who can make this" line).
     - Totals: each section heading has a gold count badge of the pieces in it (with stops and money owed on the right), each card a count badge by its name; a boss with more than one piece shows its count; a vendor card ends with its total price.
     - Section tabs inside the Shopping list tab: **All**, then one per section with its count (Dungeons 6, Raids 1, ...), one size smaller than the character card's tabs (underlined, count badges); sections with nothing needed get no tab; the last one picked is remembered; counts follow ticks.
     - Within each section, cards are sorted by how many pieces they cover, and the top one carries a gold "Best next stop" ribbon (only when the section has more than one card).
     - Nothing is dimmed or hidden for level, reputation or skill: it's a planner, so requirements don't gate the list.
     - Ticking a piece on the list puts the green tick badge on it in place, with an "Undo" bar for a few seconds; ticked pieces keep their place until the page is left, so cards don't jump about.
     - Crafted and enchant cards list who can make them as class-coloured names with their skill ("Udder 300 / 300", "Soul Juice 205 / 300").
     - Dungeon and raid cards have a row per boss, the boss's name above its icons. Dungeons are split by wing (Dire Maul East/West/North, Lower/Upper Blackrock Spire, Scarlet Monastery, Stratholme) using the shipped boss wings; trash drops go on a "<dungeon> (any wing)" card.
   - **Roster (agreed 21 Dec 2026):**
     - Top row, every card clickable to its tab (gold border on hover, a "Tab →" hint):
       1. **This character**, twice as wide: the logged-in character's class icon in a ring, name in class colour with race and class, "Level 42 → 60" with a progress bar to the goal, their Legacy "6 +4 planned", and a "Shopping list · N pieces →" button that opens their own shopping list. When the window is narrow it takes a row of its own.
       2. **Characters**: the count, then one line per Legacy level milestone from the master data ("At 25: 2", "At 45: 0", "At 60: 0"; reached, so a 60 counts on every line). Icon: the logged-in character's faction banner. Opens the Character tab.
       3. **Professions** (was Crafts kept at max): "8 / 9" professions anyone has (6 crafting + 3 gathering), "3 at max on the account", "This character: 1 of 2". Opens Professions.
       4. **Legacy Points**: as before ("12 / 65", "+20 planned · 3 to next"), then after a gap "This character: 6 earned". Opens Legacy.
     - The roster table drops Race and Specs (still on the character's Details), shows five rows with its own scroll bar (the wheel scrolls the list while over it; dragging a row to the edge scrolls it), and says "Scroll for N more".
     - The Races card is replaced by **Professions**: Crafting and Gathering lines with each profession's icon and how many characters have it now, unused ones greyed; the note says "N of 6 crafts covered". Classes stays on the right.
   - **Character (agreed 21 Dec 2026):**
     - The character list sits in a raised panel ("Characters 7" heading; lighter fill, brighter top and left edges, a soft dark shadow texture below right), with a gold divider fading at both ends between it and the right side, whose cards are a shade darker.
     - The right side is one card: the class icon in a ring, the name large in class colour, a class-coloured line "Troll Warlock · Horde · #1 in levelling order", then chips of current values only: "Level 42", "Tailoring 205", "Enchanting 190". Goals live in the tabs. A "Gear planner · N to get →" button in the header's top right opens the Gear planner for this character.
     - Details, Professions and Legacy become tabs nested in that card under the header (Blizzard's top-tab style), replacing the window's sub-tab buttons. Professions shows its recipes-wanted count and Legacy its "6 +4" on the tab.
     - A fourth tab, Reputation (0.7.3, asked for after the redesign), with the count of factions read: a heading per game heading (count badge, "N exalted"), and a small card per faction with its standing in the game's colour, a bar for how far into it, and "500 / 12000". A character not read yet says to log in on it.
     - Details: one Name box for name and surname (WoW names are one word, so it splits at the first space and the saved data keeps both fields); Class, Race, Spec 1, Spec 2, Level goal; no Level now box (a character exists once logged in, so the level is the game's). Tick boxes: Ignore for Legacy Points, and a new **Ignore professions** (the character drops out of profession coverage, Recipes wanted and the Advisor's profession suggestions; needs the same flag on the website, kept in parity). Notes below.
     - **Hardcore is not supported** (decided 21 Dec 2026): the addon is for non-Hardcore play, and the CurseForge page says so. The Hardcore tick box, the HC tag and the Hardcore pool line go from the addon. The Legacy logic keeps its Hardcore rules for parity with the website, so a plan synced from the website still adds up the same.
   - **Gear (agreed 21 Dec 2026):**
     - Same layout as the Character page: the raised character list on the left, starting with **All characters** (set apart by a line; shows the whole account's shopping list), then each character with the number of pieces still to get on the right ("no plan" greyed). The One character / Whole account switch and the character dropdown go. The picked character is shared with the Character tab.
     - The right side is the character card (class icon, large name, "Troll Warlock · Horde · Level 42", chips "Gear 3 / 12", "Enchants 1 / 4", "Still to get from 9 stops"), with **Gear planner** and **Shopping list** as tabs nested under it (replacing the window's sub-tab buttons; the Shopping list tab shows its count). With All characters picked, only the account Shopping list shows.
     - An **Import from Wowhead** button at the right end of the tab strip opens an **Import popup** over the window, styled like the Add popup: the steps, the planner address to copy, the paste box, and Import gear / Cancel (with the note that ticked pieces stay ticked). Errors show in the popup. For a character with no plan, the planner shows an "Import from Wowhead" prompt over the empty sockets instead of opening the popup by itself. The Wowhead link field is gone from the addon entirely (the website keeps it; the addon doesn't show it).
     - **Gear planner tab:** every gear slot always shows, in slot order (Head ... Ranged), as an icon tile like the shopping list (slot above, quality border, where it comes from below); an empty slot is a dashed socket with a slot glyph. A second card does the same for the enchantable slots (round icons). Card notes: "3 / 12 collected · 5 empty".
       - Owned pieces get a green tick badge on the icon's corner and keep full colour; the tooltip says where the game found it (Equipped / In your bags / In the bank) or "Ticked by hand". A click ticks or unticks by hand; right-click edits; pointing shows a ✕ in the corner that clears the slot at once, with Undo for a few seconds.
       - Enchants are ticked by hand; a possible extra: read the enchant off the worn item in that slot and tick it automatically.
       - Clicking an empty socket opens an **Add popup** over the window ("Add a piece: Hands" / "Add an enchant: Chest"): one box for an item ID or link (typed, shift-clicked or dropped from the bags; spell link or ID for enchants), then the item it found with its icon and the slot it detected (an item for another slot goes to that slot, said in the popup), then Comes from and the pick-list fields for that type (as in 8c), Add piece / Cancel. Items in the shipped list fill the source in. Right-click edit uses the same popup. The old Add a piece card goes.
     - **Shopping list tab:** the agreed icon cards (above); for one character the names under the icons are left out.
   - **Professions (agreed 21 Dec 2026), option A as drawn:** one page, no tabs.
     - A heading per group (Crafting, Gathering, Secondary) with a gold count badge; Crafting's heading notes "Legacy Points at 150 / 225 / 300".
     - One card per profession in a grid: profession icon, name, and a status badge (green "N kept" / "N max", amber "None at max" / "Nobody" for secondary, red "All drop" / "Nobody" for crafts).
     - A row per character who has it: class-coloured name (with an amber "drop" or "from 60" tag), a skill bar (gold fill for skill now from the game, a blue mark for the goal, faint lines at 150 and 225), and "205 / 300". "Nobody has it" in red when empty.
     - Crafting cards end with "Legacy: N earned · N planned of 3".
     - A small legend under the page: Skill now, Goal, drop.
   - **Legacy Points (agreed 21 Dec 2026):**
     - Top, full width: an account summary card: Earned "12 / 65", With plan "32 / 65", "Each character can spend 12 / 16", the game's own count on the right; the points bar (earned green, planned blue) with the 16 spend cap marked, and each reward as an icon tile at its point value (lit when unlocked, blue outline when the plan reaches it, dim otherwise; tooltip with the reward, its kind and "On plan · 3 to go" / "8 short of plan"); a legend and the "claim from Innkeeper Wiley" note.
     - Below, the Character layout: a raised **Categories** list, starting with **All categories** (set apart by a line), then Classes, Tradeskills, PvP, Dungeons, Raids, Adventure, each with its icon, "5 +12 / 27" and a small earned/planned bar. The last pick is remembered.
     - The picked category opens a card like the character card: icon in a ring, the name large, a one-line note ("First time reaching 25, 45 and 60 on each class"), a full-size bar with "12 earned · +20 planned of 27". The window's Overview / Legacy Advisor buttons go; the card has two tabs:
       - **Progress**: smaller cards: a card per class (class icon and colour, "1 +2 / 3", a row per tier with a status icon: green tick earned, blue clock planned, grey dash not covered, and the credited character in class colour); a card per craft the same way for 150 / 225 / 300; a card per challenge for PvP, Dungeons, Raids and Adventure (name, what it takes, status and who). All categories shows every category's cards in one list.
       - **Advisor**: the side list is its category filter (All categories = the whole account). **Who** is a row of underlined name tabs like the shopping list's section tabs: Everyone, then each character in class colour with how many suggestions they have left. Then the tally by effort tag, then the suggestions, planned first, then the rest easiest first: status icon, challenge name, the reason line (in Everyone, the character's name first in class colour), the effort tag (editable; with a character picked it applies to that character only), and Add to plan / "On the plan". The Advisor tab shows its count of suggestions not yet planned.
   - **Account & data (agreed 21 Dec 2026):** one card like the character card, no side list (there's one account): the addon icon in a ring, the account name large, "Horde · Normal ruleset" in faction colour, chips "Characters 7", "Legacy 12 +20 / 65", "Gear still to get 41". Two tabs:
     - **Details**: Account name, Faction, Ruleset (with the PvP ruleset note), Account notes.
     - **Data**: a short summary (saved on logout or /reload; how many characters and how they're added; last read from the game), then **Start fresh** in a red-edged box, second click to confirm.
   - **Settings (agreed 21 Dec 2026):** still opened by the gear icon in the title bar. The Character layout: a raised list of sections (General, Appearance, Minimap button), each entry with its icon and a one-line description; the picked section opens a card (icon in a ring, name large, description) with its options, a grey note under each. General: Reset window. Appearance: text size and window size sliders, heading / body / number fonts, and a live preview of the fonts. Minimap button: show it, reset its position.
   - **Profiles (requested 21 Dec 2026):** several named plans that can be swapped, as most addons offer.
     - A profile holds the plan: the account details, every character's planned values and notes, gear plans, effort tags, ignored challenges. What the game reports (facts: levels, skills, items, recipes, Legacy progress, names) is shared by every profile, so switching never loses game data, and every profile sees the same characters.
     - Saved data: `GamePlanDB.profiles[name]` holds each plan, `GamePlanDB.profile` the one in use; existing data becomes the "Default" profile in a saved-data upgrade.
     - UI: the Account & data card gains a Profile picker in its header (where the Gear planner button sits on the Character page) and a Profiles section in its Data tab: new (blank), copy the current one, rename, delete (second click to confirm; the last profile can't be deleted).
   - Further pages to follow as they are mocked up.
8e. **After the redesign (0.8.0, 22 Dec 2026)**, agreed from Claude's suggestions, each kept to the planner's scope:
   - **Gear lists.** A character keeps several lists: the active one (`char.gear`) feeds the shopping list, ticks and the dungeon line; the others (`char.gearLists`) are planned ahead, e.g. pre-BiS active while phase 1 raid gear is planned. The planner opens on the active list; a picker views another ("Planning ahead. The shopping list uses Main list." with Make active), and a Lists popup names, adds, deletes and makes lists active (`Model/GearLists.lua`). Importing, adding, clearing and editing work on the list being viewed; the game ticks pieces in every list. The website keeps the lists round-trip (`gearLists`, `gear.name`) but doesn't show them.
   - **Undo after import, and Clear all** for the list being viewed (second click to confirm, then Undo).
   - **Pieces another character can send.** Bags and bank also count copies that aren't soulbound (`bagsFree`, `bankFree`; worn gear is always bound). A piece another character holds that way gets a small bag badge and "Forthe has one to send, in their bank". It isn't ticked: it hasn't reached the character yet.
   - **Enchants from worn gear.** Item links carry the enchant's ID; `data/enchants.json` (compiled by `tools/extract-enchants.py` from OneForAll's table, generated from the Forever client database) says which ID each enchanting spell or enchant item applies; all 88 enchants in the owner's lists are covered. Two checks: the enchant on the planned item (or in a slot with no item planned) ticks itself; the enchant on a different item, a stand-in until the planned piece is got, shows an amber tick and says so. Read with the bags (`facts.worn`).
   - **Reputation on the shopping list.** A reputation card's faction name is green when every piece's character has the standing it needs, red when one hasn't (white until the game has shown their reputations), and opens that character's Reputation tab. Each tile's standing is coloured the same way.
   - **The dungeon line.** Entering a dungeon or raid, one chat line: "Soul needs 3 pieces here (North 2, East 1) [Shopping list]", for the logged-in character's active list, once a visit, nothing when nothing's needed. The link opens the shopping list on that section (addon links reach EventRegistry's "SetItemRef", as Alts Forever and Syndicator use). On by default; Settings > General turns it off.
   - **Not done, by choice:** more on the minimap button (kept plain), material counts across the account (inventory addons do it), and sync (section 7).
8f. **Info tab (0.8.1, 22 Dec 2026)**, the seventh tab: one page of three cards, no side list. **Game Plan**: name, "Legacy and Alt Planner", version and credit chips, and the CurseForge page in a copy box (the game can't open a web page: click, then Ctrl+C). **Report missing data**: what to report (an enchant that never ticks, a boss, quartermaster or faction missing from the lists, a piece on the wrong wing, Legacy challenges via `/gameplan legacy`), what to include (the ID or link, the source, and the version and game build, filled in), and where (the CurseForge page). **Regrowth**: the guild's banner (`Media/Regrowth.tga`, 256×256 with its transparency, the one texture of our own) at the top left with the name and "Horde · EU · WoW Forever" beside it, Discord and website copy boxes, then About, Our history and Join us (text from Zar's ezAltTracker, shortened). Thanks to the addons whose data was compiled go on the CurseForge page, not in game.
9. **Sync:** dropped (section 7).
10. **Polish:** first-run help, `/gameplan help`, the in-game check list, a closed test with a few players, then the public beta.

---

## 13. Releases

- **Developed privately in sections;** the first public release is the full feature set, marked beta.
- **A closed test first,** with a few guildmates or friends, to catch what one tester can't.
- **The CurseForge page and patch notes are written by the owner.** Claude provides a plain list of facts for each release (what's new, what's fixed, known issues, client version tested) and proofreads.
- **Disclosure,** where asked: "Designed and tested by me; Lua written with Claude."

---

## 14. Open items

1. **Pre-BiS lists from the owner:** one Wowhead Sources export per class or spec, to seed the location tables (needed for build step 8).
2. **First in-game test:** passed 19 Dec 2026. Still to check when they're first used: the multi-line paste box and ScrollBox lists.
3. **`/gp`:** check that no common Forever addon uses it before claiming it.
