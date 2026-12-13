r"""Generate ProfessionPlus/Data.lua: every Leatherworking recipe on the server with its sources, and where to get
each reagent.

Usage: python -I tools/gen_data.py <DBFilesClient dir>

Needs:
  - the CoA world database in the Docker container `coa-world-db` (snapshot + all SQL updates; see README "Data")
  - client DBCs: SkillLineAbility, Spell, SkillLine, AreaTable, Map, Lock, WorldMapArea, ItemDisplayInfo
Writes ProfessionPlus/Data.lua (item names, quality and icons are shipped too: CoA clears the item cache at every
start, so the game can't be asked for them).
"""
import collections
import datetime
import struct
import subprocess
import sys
from pathlib import Path

DBCDIR = Path(sys.argv[1])
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ProfessionPlus" / "Data.lua"

LW, SKINNING = 165, 393
BOOK_OF_ARTISANS = 200001  # summonable trainer that mirrors the real ones: not a source
OPEN_MAPS = {0, 1, 530, 571}
# Map 530 (Outland) also holds the blood elf and draenei starting zones, which are part of Azeroth.
AZEROTH_ON_530 = {3430, 3433, 3487, 3524, 3525, 3557}
WORLD_DROP_MOBS = 12  # more creatures than this drop it: a world drop


def q(sql):
    out = subprocess.run(["docker", "exec", "coa-world-db", "mysql", "-uroot", "-pcoa", "-B", "-N",
                          "--default-character-set=utf8mb4", "acore_world", "-e", sql],
                         capture_output=True, text=True, encoding="utf-8", check=True).stdout
    rows = []
    for line in out.splitlines():
        rows.append([None if v == "NULL" else (int(v) if v.lstrip("-").isdigit() else v) for v in line.split("\t")])
    return rows


def dbc(name, fmt=None):
    b = (DBCDIR / name).read_bytes()
    _, n, f, rs, _ = struct.unpack("<4s4I", b[:20])
    recs, strings = b[20:20 + n * rs], b[20 + n * rs:]

    def s(off):
        return strings[off:strings.find(b"\0", off)].decode("utf-8", "replace")
    return [struct.unpack_from(fmt or f"<{f}I", recs, i * rs) for i in range(n)], s


# ---- client ------------------------------------------------------------------------------------------------------
areas, astr = dbc("AreaTable.dbc")
areaName = {r[0]: astr(r[11]) for r in areas}
maps, mstr = dbc("Map.dbc")
mapName = {r[0]: mstr(r[5]) for r in maps}
mapType = {r[0]: r[2] for r in maps}  # 0 world, 1 dungeon, 2 raid, 3 battleground, 4 arena
mapExp = {r[0]: r[63] for r in maps}  # 0 classic, 1 TBC, 2 WotLK
locks, _ = dbc("Lock.dbc")
lockSkill = {}  # lock id -> (lock type, required skill); lock type 2 herbalism, 3 mining
for r in locks:
    for i in range(8):
        if r[1 + i] == 2:
            lockSkill[r[0]] = (r[9 + i], r[17 + i])
skillLines, slstr = dbc("SkillLine.dbc")
skillName = {r[0]: slstr(r[3]) for r in skillLines}
displays, dstr = dbc("ItemDisplayInfo.dbc")
displayIcon = {r[0]: dstr(r[5]) for r in displays}

wmaRaw = (DBCDIR / "WorldMapArea.dbc").read_bytes()
_, wn, wf, wrs, _ = struct.unpack("<4s4I", wmaRaw[:20])
zoneRects = collections.defaultdict(list)
for i in range(wn):
    off = 20 + i * wrs
    wid, wmap, warea = struct.unpack_from("<3I", wmaRaw, off)
    left, right, top, bottom = struct.unpack_from("<4f", wmaRaw, off + 16)
    if warea:
        zoneRects[wmap].append((warea, left, right, top, bottom, (left - right) * (top - bottom)))
for m in zoneRects:
    zoneRects[m].sort(key=lambda z: z[5])


def zoneAt(mp, x, y):
    """The smallest world-map zone holding the point (the server leaves zoneId at 0)."""
    for area, left, right, top, bottom, _ in zoneRects.get(mp, []):
        if right <= y <= left and bottom <= x <= top:
            return area
    return 0


def placeOf(mp, zone):
    """(place name, expansion) of a spawn: dungeons by map name, the open world by zone."""
    if mp in OPEN_MAPS:
        name = areaName.get(zone) or mapName.get(mp, f"map {mp}")
        if mp == 571:
            return name, 2
        if mp == 530:
            return name, 0 if zone in AZEROTH_ON_530 else 1
        return name, 0
    return mapName.get(mp, f"map {mp}"), mapExp.get(mp, 0)


sla, _ = dbc("SkillLineAbility.dbc")
spells, sstr = dbc("Spell.dbc")
spellRec = {r[0]: r for r in spells}
EFF, ITEMTYPE, TRIGGER, BASEPTS = (71, 72, 73), (107, 108, 109), (116, 117, 118), (80, 81, 82)


def signed(v):
    return v - (1 << 32) if v >= 1 << 31 else v


def created(sp):
    """(item, count) a spell creates, or (None, 0)."""
    for i in range(3):
        if sp[EFF[i]] == 24 and sp[ITEMTYPE[i]]:
            return sp[ITEMTYPE[i]], max(1, signed(sp[BASEPTS[i]]) + 1)
    return None, 0


recipes = {}
craftedBy = collections.defaultdict(list)  # item -> [(profession, recipe name)] for every profession
for r in sla:
    sp = spellRec.get(r[2])
    if not sp:
        continue
    item, count = created(sp)
    if r[1] in skillName and item and r[1] != LW:
        craftedBy[item].append((skillName[r[1]], sstr(sp[136])))
    if r[1] != LW:
        continue
    reagents = [(sp[52 + i], sp[60 + i]) for i in range(8) if sp[52 + i]]
    if not reagents:
        continue
    recipes[r[2]] = {"id": r[2], "name": sstr(sp[136]), "reagents": reagents, "item": item, "count": count,
                     "auto": r[9] in (1, 2), "skill": None, "pattern": None, "sources": []}


def recipeOf(sid, depth=0):
    """The recipe a spell teaches (directly or through "learn" spells)."""
    if sid in recipes:
        return sid
    sp = spellRec.get(sid)
    if not sp or depth > 2:
        return None
    for i in range(3):
        if sp[EFF[i]] == 36 and sp[TRIGGER[i]]:
            got = recipeOf(sp[TRIGGER[i]], depth + 1)
            if got:
                return got
    return None


# ---- server lookups ----------------------------------------------------------------------------------------------
print("lookups...", flush=True)
items = {}
for e, nm, quality, disp, inv, cls, sub in q(
        "SELECT entry, name, Quality, displayid, InventoryType, class, subclass FROM item_template"):
    items[e] = (nm, quality, disp, inv, cls, sub)
ctName, ctInfo = {}, {}
for e, nm, lvl1, lvl2, loot, skin, tflags in q(
        "SELECT entry, name, minlevel, maxlevel, lootid, skinloot, type_flags FROM creature_template"):
    ctName[e] = nm
    ctInfo[e] = (lvl1, lvl2, loot, skin, tflags)
spawns = collections.defaultdict(collections.Counter)  # creature -> Counter((place, expansion))
# Outland and Northrend are not in the game (and won't be shown): spawns there don't count, so whatever is only
# found there drops out.
for cid, mp, zone, x, y in q("SELECT id, map, zoneId, ROUND(position_x), ROUND(position_y) FROM creature"):
    place = placeOf(mp, zone or zoneAt(mp, x, y))
    if place[1] == 0:
        spawns[cid][place] += 1
goSpawns = collections.defaultdict(collections.Counter)
for gid, mp, zone, x, y in q("SELECT id, map, zoneId, ROUND(position_x), ROUND(position_y) FROM gameobject"):
    place = placeOf(mp, zone or zoneAt(mp, x, y))
    if place[1] == 0:
        goSpawns[gid][place] += 1
instanceMaps = {mapName[m] for m in mapType if mapType[m] in (1, 2)}


def places(counter, limit):
    """Up to `limit` place names (Azeroth first, then by spawn count) and the lowest expansion among them."""
    if not counter:
        return [], 0
    ordered = sorted(counter.items(), key=lambda kv: (kv[0][1], -kv[1]))
    seen, out = set(), []
    for (name, _), _ in ordered:
        if name not in seen:
            seen.add(name)
            out.append(name)
    return out[:limit], min(e for (_, e) in counter)


def instanceOf(counter):
    names = {name for (name, _) in counter}
    inst = [n for n in names if n in instanceMaps]
    return inst[0] if inst and len(inst) == len(names) else None


refItems, refKids = collections.defaultdict(list), collections.defaultdict(list)
for e, item, ref, ch in q("SELECT Entry, Item, Reference, Chance FROM reference_loot_template"):
    (refKids if ref else refItems)[e].append(ref if ref else (item, ch))


def flatten(e, seen=None):
    seen = seen or set()
    if e in seen:
        return []
    seen.add(e)
    out = list(refItems.get(e, []))
    for k in refKids.get(e, []):
        out += flatten(k, seen)
    return out


def loot(table):
    """item -> [(owner loot entry, chance)]"""
    out = collections.defaultdict(list)
    for e, item, ref, ch in q(f"SELECT Entry, Item, Reference, Chance FROM {table}"):
        for it, c in (flatten(ref) if ref else [(item, ch)]):
            out[it].append((e, float(c or 0)))
    return out


creatureLoot = loot("creature_loot_template")
lootOwners = collections.defaultdict(list)
for c, (lvl1, lvl2, lootid, skin, tflags) in ctInfo.items():
    if lootid:
        lootOwners[lootid].append(c)
goTemplates = {e: (nm, typ, d0, d1) for e, nm, typ, d0, d1 in
               q("SELECT entry, name, type, Data0, Data1 FROM gameobject_template")}
goLootOwners = collections.defaultdict(list)
for e, (nm, typ, d0, d1) in goTemplates.items():
    if typ == 3 and d1:
        goLootOwners[d1].append(e)
objectLoot = loot("gameobject_loot_template")
containerLoot = loot("item_loot_template")
vendors = collections.defaultdict(list)
for v, item, ext in q("SELECT entry, item, ExtendedCost FROM npc_vendor WHERE item > 0"):
    vendors[item].append((v, ext))
quests = collections.defaultdict(list)
for row in q("SELECT ID, LogTitle, RewardItem1, RewardItem2, RewardItem3, RewardItem4, RewardChoiceItemID1, "
             "RewardChoiceItemID2, RewardChoiceItemID3, RewardChoiceItemID4, RewardChoiceItemID5, RewardChoiceItemID6 "
             "FROM quest_template"):
    for it in row[2:]:
        if it:
            quests[it].append(row[1])


def npcList(ids, limit=6):
    """[{name, zone}] Azeroth first, and the lowest expansion among them."""
    rows = []
    for c in ids:
        if not spawns.get(c):
            continue
        where, exp = places(spawns[c], 1)
        rows.append((exp, ctName.get(c) or f"#{c}", where[0] if where else ""))
    rows.sort()
    return [[n, z] for _, n, z in rows[:limit]], len(rows), (rows[0][0] if rows else 0)


def dropSources(item):
    """Creature drop sources of an item: one "world" source, or a "drop" / "dungeon" one with the best mobs."""
    mobs = {}
    for lootid, ch in creatureLoot.get(item, []):
        for c in lootOwners.get(lootid, []):
            if spawns.get(c):
                mobs[c] = max(mobs.get(c, 0), ch)
    if not mobs:
        return []
    allSpawns = collections.Counter()
    for c in mobs:
        allSpawns.update(spawns[c])
    if len(mobs) > WORLD_DROP_MOBS:
        lv = [ctInfo[c][0] for c in mobs] + [ctInfo[c][1] for c in mobs]
        zones, exp = places(allSpawns, 5)
        return [{"k": "world", "n": len(mobs), "lv": [min(lv), max(lv)], "zones": zones, "exp": exp}]
    inst = instanceOf(allSpawns)
    top = sorted(mobs, key=lambda c: (min(e for (_, e) in spawns[c]), -mobs[c]))[:5]
    rows = []
    for c in top:
        where, _ = places(spawns[c], 1)
        rows.append([ctName.get(c) or f"#{c}", where[0] if where else "", round(mobs[c], 2)])
    _, exp = places(allSpawns, 1)
    src = {"k": "dungeon" if inst else "drop", "mobs": rows, "exp": exp}
    if inst:
        src["inst"] = inst
    if len(mobs) > len(rows):
        src["more"] = len(mobs) - len(rows)
    return [src]


def objectNames(item, limit=4):
    objs = {o for lootid, _ in objectLoot.get(item, []) for o in goLootOwners.get(lootid, []) if goSpawns.get(o)}
    if not objs:
        return [], 0, 0
    allSpawns = collections.Counter()
    for o in objs:
        allSpawns.update(goSpawns[o])
    _, exp = places(allSpawns, 1)
    return sorted({goTemplates[o][0] for o in objs})[:limit], len(objs), exp


# ---- Leatherworking recipe sources -------------------------------------------------------------------------------
print("recipe sources...", flush=True)
trainerOf = collections.defaultdict(dict)
for cid, sid, rank in q("SELECT d.CreatureId, s.SpellId, s.ReqSkillRank FROM creature_default_trainer d "
                        f"JOIN trainer_spell s ON s.TrainerId = d.TrainerId WHERE d.TrainerId <> {BOOK_OF_ARTISANS}"):
    rid = recipeOf(sid)
    if rid:
        trainerOf[rid][cid] = rank
        r = recipes[rid]
        r["skill"] = rank if r["skill"] is None else min(r["skill"], rank)


def add(rid, src):
    recipes[rid]["sources"].append(src)


for rid, npcs in trainerOf.items():
    at, n, exp = npcList(npcs)
    if n:
        add(rid, {"k": "trainer", "n": n, "at": at, "exp": exp})

recipeItems = {}
for e, sk, s1, s2, s3 in q("SELECT entry, RequiredSkillRank, spellid_1, spellid_2, spellid_3 FROM item_template "
                           f"WHERE class = 9 AND RequiredSkill = {LW}"):
    for s in (s1, s2, s3):
        rid = s and s > 0 and recipeOf(s)
        if rid:
            recipeItems[e] = rid
            if recipes[rid]["skill"] is None:
                recipes[rid]["skill"] = sk
            break

for item, rid in sorted(recipeItems.items()):
    found = []
    if vendors.get(item):
        at, n, exp = npcList({v for v, _ in vendors[item]})
        if n:
            src = {"k": "vendor", "n": n, "at": at, "exp": exp}
            if any(ext for _, ext in vendors[item]):
                src["tokens"] = True
            found.append(src)
    found += dropSources(item)
    names, n, exp = objectNames(item)
    if names:
        found.append({"k": "object", "names": names, "n": n, "exp": exp})
    conts = sorted({items[c][0] for c, _ in containerLoot.get(item, []) if c in items})
    if conts:
        found.append({"k": "container", "names": conts[:4], "n": len(conts), "exp": 0})
    if quests.get(item):
        found.append({"k": "quest", "names": quests[item][:3], "n": len(quests[item]), "exp": 0})
    if found:
        r = recipes[rid]
        if r["pattern"] is None:
            r["pattern"] = item
        for src in found:
            src["item"] = item
            add(rid, src)

for r in recipes.values():
    if r["auto"] and not r["sources"]:
        add(r["id"], {"k": "auto", "exp": 0})

kept = sorted((r for r in recipes.values() if r["sources"] and r["item"] in items),
              key=lambda r: (r["skill"] or 0, r["name"]))

# ---- where to get each reagent -------------------------------------------------------------------------------------
print("reagents...", flush=True)
LEATHER = (7, 6)
SKIN_HERB, SKIN_MINE = 0x100, 0x200
skinLoot = collections.defaultdict(list)
for e, item, ref, ch in q("SELECT Entry, Item, Reference, Chance FROM skinning_loot_template"):
    for it, c in (flatten(ref) if ref else [(item, ch)]):
        skinLoot[e].append(it)


def skinSkill(level):  # the server's rule: what skinning a creature of this level needs
    return 1 if level < 10 else ((level - 10) * 10 if level < 20 else level * 5)


skinFrom = collections.defaultdict(list)  # item -> [creature]
for c, (lvl1, lvl2, lootid, skin, tflags) in ctInfo.items():
    if skin and spawns.get(c) and not tflags & (SKIN_HERB | SKIN_MINE):
        for it in set(skinLoot.get(skin, [])):
            skinFrom[it].append(c)

gatherFrom = collections.defaultdict(lambda: collections.defaultdict(list))  # item -> lock type -> [node]
nodeLoot = collections.defaultdict(list)
for it, owners in objectLoot.items():
    for lootid, ch in owners:
        nodeLoot[lootid].append(it)
for e, (nm, typ, d0, d1) in goTemplates.items():
    lock = lockSkill.get(d0)
    if typ == 3 and lock and lock[0] in (2, 3) and goSpawns.get(e):
        for it in set(nodeLoot.get(d1, [])):
            gatherFrom[it][lock[0]].append(e)


madeByUsing = collections.defaultdict(set)  # item -> names of items whose use creates it (Salt Shaker)
for e, s1, s2, s3 in q("SELECT entry, spellid_1, spellid_2, spellid_3 FROM item_template WHERE class <> 9"):
    for s in (s1, s2, s3):
        sp = s and s > 0 and spellRec.get(s)
        if sp:
            made, _ = created(sp)
            if made and made != e:
                madeByUsing[made].add(items[e][0])


def materialSources(item):
    out = []
    if skinFrom.get(item):
        mobs = skinFrom[item]
        allSpawns = collections.Counter()
        for c in mobs:
            allSpawns.update(spawns[c])
        zones, exp = places(allSpawns, 4)
        low = min(ctInfo[c][0] for c in mobs)
        out.append({"k": "skin", "skill": skinSkill(low), "zones": zones, "exp": exp})
    for lockType, nodes in gatherFrom.get(item, {}).items():
        allSpawns = collections.Counter()
        for o in nodes:
            allSpawns.update(goSpawns[o])
        zones, exp = places(allSpawns, 4)
        skill = min(lockSkill[goTemplates[o][2]][1] for o in nodes)
        out.append({"k": "herb" if lockType == 2 else "mine", "skill": skill, "zones": zones, "exp": exp})
    if vendors.get(item):
        free = {v for v, ext in vendors[item] if not ext}
        at, n, exp = npcList(free or {v for v, _ in vendors[item]}, 3)
        if n:
            out.append({"k": "vendor", "n": n, "at": at, "exp": exp})
    for prof, name in craftedBy.get(item, [])[:2]:
        out.append({"k": "craft", "prof": prof, "name": name, "exp": 0})
    if madeByUsing.get(item):
        out.append({"k": "use", "names": sorted(madeByUsing[item])[:2], "exp": 0})
    if not skinFrom.get(item) and not gatherFrom.get(item):
        out += dropSources(item)
    if not out:
        names, n, exp = objectNames(item, 3)
        if names:
            out.append({"k": "object", "names": names, "n": n, "exp": exp})
    if not out:
        conts = sorted({items[c][0] for c, _ in containerLoot.get(item, []) if c in items})
        if conts:
            out.append({"k": "container", "names": conts[:3], "n": len(conts), "exp": 0})
    if not out and quests.get(item):
        out.append({"k": "quest", "names": quests[item][:2], "n": len(quests[item]), "exp": 0})
    return out


lwMade = {r["item"] for r in kept}
reagentIds = sorted({i for r in kept for i, _ in r["reagents"]})
mats = {i: materialSources(i) for i in reagentIds}

# ---- items --------------------------------------------------------------------------------------------------------
SLOT = {1: "Head", 2: "Neck", 3: "Shoulder", 4: "Shirt", 5: "Chest", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrist",
        10: "Hands", 11: "Finger", 12: "Trinket", 13: "One-Hand", 14: "Shield", 15: "Ranged", 16: "Back",
        17: "Two-Hand", 18: "Bag", 19: "Tabard", 20: "Chest", 21: "Main Hand", 22: "Off Hand", 23: "Held In Off-hand",
        25: "Thrown", 26: "Ranged", 27: "Quiver", 28: "Relic"}
ARMOR = {1: "Cloth", 2: "Leather", 3: "Mail", 4: "Plate"}
CLASS = {0: "Consumable", 1: "Bag", 7: "Trade Goods", 11: "Quiver", 12: "Quest", 15: "Miscellaneous"}


def kindOf(item):
    nm, quality, disp, inv, cls, sub = items[item]
    if inv and inv in SLOT and cls in (2, 4):
        return SLOT[inv] + (" · " + ARMOR[sub] if cls == 4 and sub in ARMOR else "")
    if cls == 1:
        return "Bag"
    return CLASS.get(cls, "Item")


usedItems = set(reagentIds) | {r["item"] for r in kept} | {r["pattern"] for r in kept if r["pattern"]}
for r in kept:
    for s in r["sources"]:
        if s.get("item"):
            usedItems.add(s["item"])


# ---- Lua ----------------------------------------------------------------------------------------------------------
def lua(v):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v) if isinstance(v, int) else (f"{v:g}")
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'
    if isinstance(v, list):
        return "{" + ",".join(lua(x) for x in v) + "}"
    if isinstance(v, dict):
        parts = []
        for k, x in v.items():
            if x is None or k == "exp":
                continue
            parts.append(f"{k}={lua(x)}")
        return "{" + ",".join(parts) + "}"
    raise TypeError(v)


lines = [
    "-- Generated by tools/gen_data.py from the CoA world database and the client files. Do not edit by hand.",
    "-- ITEMS[id] = { name, quality, icon }",
    "-- RECIPES: one per Leatherworking recipe that can be learned somewhere. src kinds: trainer, vendor, drop,",
    "--   dungeon, world, object, container, quest, auto. Only Azeroth: Outland and Northrend are left out.",
    "-- MATS[item] = where to get a reagent: skin, herb, mine, vendor, craft (another profession), drop, ...",
    "local _, ns = ...",
    f'ns.DATA_DATE = "{datetime.date.today().isoformat()}"',
    "ns.ITEMS = {",
]
for i in sorted(usedItems):
    nm, quality, disp, inv, cls, sub = items[i]
    icon = displayIcon.get(disp) or "INV_Misc_QuestionMark"
    lines.append(f"[{i}]={lua([nm, quality, icon])},")
lines.append("}")
lines.append("ns.RECIPES = {")
for r in kept:
    reag = []
    for i, n in r["reagents"]:
        reag += [i, n]
    lines.append(lua({"id": r["id"], "name": r["name"], "skill": r["skill"] or 1, "item": r["item"],
                      "count": r["count"] if r["count"] > 1 else None, "kind": kindOf(r["item"]),
                      "pattern": r["pattern"], "reagents": reag,
                      "src": r["sources"]}) + ",")
lines.append("}")
lines.append("ns.MATS = {")
for i in reagentIds:
    lines.append(f"[{i}]={lua(mats[i])},")
lines.append("}")
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")

kinds = collections.Counter(k for r in kept for k in {s["k"] for s in r["sources"]})
print(f"{len(recipes)} Leatherworking recipes in the client, {len(kept)} with a source in Azeroth")
print("  ", dict(kinds.most_common()))
print(f"   {len(reagentIds)} reagents, {sum(1 for i in reagentIds if not mats[i] and i not in lwMade)} without a source,"
      f" {len(usedItems)} items")
print(f"wrote {OUT} ({OUT.stat().st_size // 1024} KB)")
