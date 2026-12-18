# Game Plan addon

The in-game version of the planner, for WoW Forever. The design is in `../ADDON_DESIGN.md`.

**Install:** copy the `GamePlan` folder into `World of Warcraft\_forever_\Interface\AddOns\`,
then restart the game fully (a new addon folder is only found at start-up).

**Tests:** `pip install lupa`, then `python3 tools/stub/run.py` from the repo root. The tests
in `tests/addon/` run in a stand-in for the game (`tools/stub/wow.lua`) under Lua 5.1.
