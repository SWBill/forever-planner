# Forever Legacy Planner addon

The in-game version of the planner, for WoW Forever. See `../ADDON_DESIGN.md` for the full design.

**Install:** copy the `ForeverLegacyPlanner` folder into
`World of Warcraft\_forever_\Interface\AddOns\`, then start (or fully restart) the game.
New image and font files are only seen after a full restart, not `/reload`.

**Use:** `/flp` opens the window; `/flp help` lists commands. Settings are under the gear icon.

**Test outside the game:** `pip install lupa pillow`, then `python3 tools/wowstub/run.py`
(screenshots are written to `../shots/` next to the repo).
