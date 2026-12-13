# Profession Plus

A World of Warcraft 3.3.5 addon for Conquest of Azeroth: one window listing **every Leatherworking recipe on the
server and where it comes from**. It doesn't replace the profession window; it tells you where to get the recipes
and the materials.

- **Recipes:**
  - search over recipe names, reagents, NPCs and zones
  - All / Learned / Not learned
  - a skill range, including "Up to my skill"
  - source filters (trainer, vendor, drop, dungeon, world drop, quest, chests, containers)
  - a filter on the quality of the crafted item
- **Recipe details:** every reagent with where to get it (skinning skill and zones, vendors, drops, crafted), and
  every source of the recipe (trainers, vendors, mobs with zone and drop chance, dungeons, chests …).
- **Favorites:** star a recipe and see a tree of everything it needs, down to what you gather, loot or buy. On the
  right are the totals for all favorites (have / need, counting bags and bank), what gets crafted along the way, and
  the patterns still to get.
- Only Azeroth: recipes found only in Outland or Northrend are left out.
- Settings: window scale.

## Install

Copy the `ProfessionPlus` folder into `Interface\AddOns`. Open it with the minimap button or `/prof`.

| Command | What |
|---|---|
| `/prof` | open or close the window |
| `/prof fav` | open Favorites |

Learned recipes come from the game's spell list and from your profession window. Open your Leatherworking window
once so the addon can read them.

## Data

`ProfessionPlus/Data.lua` is generated, so don't edit it by hand. `tools/gen_data.py` reads two things:
- the CoA world database: MySQL in the Docker container `coa-world-db`, with the snapshot plus every SQL update
- a few client DBCs

```sh
python -I tools/gen_data.py <folder with SkillLineAbility, Spell, SkillLine, AreaTable, Map, Lock, WorldMapArea, ItemDisplayInfo .dbc>
```

## Development

```sh
luacheck .
lua5.1 tests/test_addon.lua
pwsh tools/install.ps1          # copy into the game's AddOns folder
python -I tools/build_release.py
```

Fonts: Cinzel and Inter (SIL Open Font License, see `ProfessionPlus/Fonts`).
