-- Recipes: the shipped recipe data, what this character knows, filtering, text for sources, favorites and the tree of
-- what favorites need. No UI here.
local _, ns = ...
local R = {}
ns.Recipes = R

R.PROFESSION = "Leatherworking"

-- Source kinds of a recipe, in chip order: label, badge text, colour.
R.KINDS = {
    { key = "trainer",   label = "Trainer",    badge = "TRAINER",   color = { 0.21, 0.93, 0.73 } },
    { key = "vendor",    label = "Vendor",     badge = "VENDOR",    color = { 1, 0.81, 0.36 } },
    { key = "drop",      label = "Drop",       badge = "DROP",      color = { 1, 0.62, 0.36 } },
    { key = "dungeon",   label = "Dungeon",    badge = "DUNGEON",   color = { 0.79, 0.61, 1 } },
    { key = "world",     label = "World drop", badge = "WORLD DROP", color = { 0.54, 0.72, 1 } },
    { key = "quest",     label = "Quest",      badge = "QUEST",     color = { 0.95, 0.96, 0.96 } },
    { key = "object",    label = "Chests",     badge = "CHEST",     color = { 0.78, 0.79, 0.8 } },
    { key = "container", label = "Containers", badge = "CONTAINER", color = { 0.78, 0.79, 0.8 } },
    { key = "auto",      label = "With the profession", badge = "KNOWN", color = { 0.21, 0.93, 0.73 }, noChip = true },
}
R.KIND = {}
for _, k in ipairs(R.KINDS) do R.KIND[k.key] = k end

-- Where a material comes from (MATS kinds); drop kinds reuse the recipe ones.
R.MAT_KIND = {
    skin   = { badge = "SKINNING",  color = { 0.21, 0.93, 0.73 } },
    herb   = { badge = "HERBALISM", color = { 0.24, 0.86, 0.35 } },
    mine   = { badge = "MINING",    color = { 0.78, 0.79, 0.8 } },
    vendor = R.KIND.vendor,
    craft  = { badge = "CRAFTED",   color = { 0.79, 0.61, 1 } },
    use    = { badge = "USE ITEM",  color = { 0.78, 0.79, 0.8 } },
    drop = R.KIND.drop, dungeon = R.KIND.dungeon, world = R.KIND.world, object = R.KIND.object,
    container = R.KIND.container, quest = R.KIND.quest,
}
R.LW_CRAFT = { badge = "CRAFT", color = { 0.79, 0.61, 1 } }
R.MISSING = { 1, 0.54, 0.58 }
R.UNKNOWN = { badge = "UNKNOWN", color = { 0.55, 0.57, 0.59 } }

-- Item quality colours (readable on the dark window), and the quality filter.
R.QUALITY_COLOR = {
    [0] = { 0.62, 0.62, 0.62 }, [1] = { 0.95, 0.96, 0.96 }, [2] = { 0.24, 0.86, 0.35 },
    [3] = { 0.29, 0.64, 1 }, [4] = { 0.71, 0.42, 1 }, [5] = { 1, 0.5, 0 },
}
R.QUALITIES = {
    { key = 1, label = "Common" }, { key = 2, label = "Uncommon" }, { key = 3, label = "Rare" }, { key = 4, label = "Epic" },
}

-- Skill ranges for the skill filter.
R.SKILL_RANGES = {
    { label = "Any skill" },
    { label = "Up to my skill", mine = true },
    { label = "1 - 75", lo = 1, hi = 75 },
    { label = "76 - 150", lo = 76, hi = 150 },
    { label = "151 - 225", lo = 151, hi = 225 },
    { label = "226 - 300", lo = 226, hi = 300 },
    { label = "301 and up", lo = 301, hi = 9999 },
}

local all, byId, makers = {}, {}, {}

function R.Item(id)
    local it = ns.ITEMS and ns.ITEMS[id]
    if it then return it[1], it[2], "Interface\\Icons\\" .. it[3] end
    return "Item #" .. tostring(id), 1, "Interface\\Icons\\INV_Misc_QuestionMark"
end

function R.QualityColor(q) return R.QUALITY_COLOR[q or 1] or R.QUALITY_COLOR[1] end

local function Lower(s) return strlower(s or "") end

-- Search text of a recipe: its name, what it makes, reagents, and every NPC, mob, zone and object of its sources.
local function SearchText(r)
    local parts = { r.name, (R.Item(r.item)) }
    for i = 1, #r.reagents, 2 do parts[#parts + 1] = (R.Item(r.reagents[i])) end
    for _, s in ipairs(r.src) do
        for _, a in ipairs(s.at or {}) do parts[#parts + 1] = a[1] .. " " .. a[2] end
        for _, m in ipairs(s.mobs or {}) do parts[#parts + 1] = m[1] .. " " .. m[2] end
        for _, z in ipairs(s.zones or {}) do parts[#parts + 1] = z end
        for _, n in ipairs(s.names or {}) do parts[#parts + 1] = n end
        if s.inst then parts[#parts + 1] = s.inst end
    end
    return Lower(table.concat(parts, "\n"))
end

function R.Build()
    if #all > 0 then return end
    for _, r in ipairs(ns.RECIPES or {}) do
        local _, quality = R.Item(r.item)
        r.quality = quality
        r.lname = Lower(r.name)
        r.search = SearchText(r)
        r.kinds = {}
        for _, s in ipairs(r.src) do r.kinds[s.k] = true end
        all[#all + 1] = r
        byId[r.id] = r
        local list = makers[r.item]
        if not list then list = {} makers[r.item] = list end
        list[#list + 1] = r
    end
end

function R.All() R.Build() return all end
function R.Get(id) R.Build() return byId[id] end

-- Only Azeroth is in the data (the generator leaves Outland and Northrend out).
function R.Sources(r) return r.src end

function R.IsKnown(r)
    return (ns.char and ns.char.known[r.id]) or (IsSpellKnown and IsSpellKnown(r.id)) and true or false
end

-- The character's Leatherworking skill (nil when not a leatherworker or not read yet).
function R.MySkill() return ns.char and ns.char.skill end

-- The Leatherworking recipes that make an item (a crafted reagent), learned first, then by skill.
function R.MakersOf(item)
    R.Build()
    local list = {}
    for _, r in ipairs(makers[item] or {}) do list[#list + 1] = r end
    table.sort(list, function(a, b)
        local ka, kb = R.IsKnown(a), R.IsKnown(b)
        if ka ~= kb then return ka end
        return a.skill < b.skill
    end)
    return list
end

-- Filtering ----------------------------------------------------------------------------------------------------------

-- f = { text, learned = "all" | "yes" | "no", kinds = { key = true }, qualities = { n = true }, range = index }
-- skip: a filter group to leave out (for the counts on that group's chips).
function R.Matches(r, f, skip)
    if f.text and f.text ~= "" and not r.search:find(f.text, 1, true) then return false end
    if f.learned == "yes" and not R.IsKnown(r) then return false end
    if f.learned == "no" and R.IsKnown(r) then return false end
    if skip ~= "kinds" and f.kinds and next(f.kinds) then
        local any = false
        for _, s in ipairs(r.src) do
            if f.kinds[s.k] then any = true break end
        end
        if not any then return false end
    end
    if skip ~= "qualities" and f.qualities and next(f.qualities) then
        local q = r.quality <= 1 and 1 or math.min(r.quality, 4)
        if not f.qualities[q] then return false end
    end
    local range = f.range and R.SKILL_RANGES[f.range]
    if range then
        if range.mine then
            local mine = R.MySkill()
            if mine and r.skill > mine then return false end
        elseif range.lo and (r.skill < range.lo or r.skill > range.hi) then
            return false
        end
    end
    return true
end

function R.Filter(f)
    local out = {}
    for _, r in ipairs(R.All()) do
        if R.Matches(r, f) then out[#out + 1] = r end
    end
    return out
end

-- Counts for the chips: per source kind and per quality, with every other filter applied.
function R.Counts(f)
    local kinds, qualities = {}, {}
    for _, r in ipairs(R.All()) do
        if R.Matches(r, f, "kinds") then
            for k in pairs(r.kinds) do kinds[k] = (kinds[k] or 0) + 1 end
        end
        if R.Matches(r, f, "qualities") then
            local q = r.quality <= 1 and 1 or math.min(r.quality, 4)
            qualities[q] = (qualities[q] or 0) + 1
        end
    end
    return kinds, qualities
end

-- learned, total (recipes in the game)
function R.Progress()
    local known, total = 0, 0
    for _, r in ipairs(R.All()) do
        total = total + 1
        if R.IsKnown(r) then known = known + 1 end
    end
    return known, total
end

-- Text ---------------------------------------------------------------------------------------------------------------

function R.Chance(c)
    if not c or c <= 0 then return "rare" end
    if c < 1 then return string.format("%.2f%%", c) end
    if c >= 10 then return string.format("%d%%", math.floor(c + 0.5)) end
    return string.format("%.1f%%", c)
end

local function Join(list, n)
    local out = {}
    for i = 1, math.min(#list, n or #list) do out[i] = list[i] end
    return table.concat(out, ", ")
end
R.Join = Join

local function More(shown, total)
    return (total or 0) > shown and (" and " .. (total - shown) .. " more") or ""
end

-- One line saying where a source is (the recipe list's "where" line).
function R.SourceHint(s)
    local k = s.k
    if k == "trainer" then
        if s.n == 1 then return s.at[1][1] .. " · " .. s.at[1][2] end
        return s.n .. " trainers · " .. Join({ s.at[1][2], s.at[2] and s.at[2][2] }, 2) .. More(2, s.n)
    elseif k == "vendor" then
        return s.at[1][1] .. " · " .. s.at[1][2] .. More(1, s.n) .. (s.tokens and " · tokens" or "")
    elseif k == "drop" or k == "dungeon" then
        local m = s.mobs[1]
        return m[1] .. " · " .. (s.inst or m[2]) .. " · " .. R.Chance(m[3]) .. More(1, #s.mobs + (s.more or 0))
    elseif k == "world" then
        return "World drop · level " .. s.lv[1] .. "-" .. s.lv[2] .. " · " .. Join(s.zones, 2)
    elseif k == "object" or k == "container" then
        return Join(s.names, 2) .. More(math.min(2, #s.names), s.n)
    elseif k == "quest" then
        return "Quest: " .. Join(s.names, 1) .. More(1, s.n)
    elseif k == "auto" then
        return "Known when you learn Leatherworking"
    end
    return ""
end

-- The main source of a recipe (for the list row and the favorites tree).
function R.MainSource(r)
    local shown = R.Sources(r)
    return shown[1]
end

-- One line about a material: its badge info and a short "where".
-- Badge and text for one material source.
local function MaterialSource(s)
    local kind = R.MAT_KIND[s.k] or R.UNKNOWN
    local badge, text = kind.badge
    if s.k == "skin" or s.k == "herb" or s.k == "mine" then
        badge = kind.badge .. " " .. s.skill .. "+"
        text = Join(s.zones)
    elseif s.k == "vendor" then
        text = s.n > 3 and ("Trade supplies · " .. s.n .. " vendors") or (s.at[1][1] .. " · " .. s.at[1][2] .. More(1, s.n))
    elseif s.k == "craft" then
        badge = string.upper(s.prof)
        text = s.prof .. ": " .. s.name
    elseif s.k == "use" then
        text = Join(s.names, 2)
    else
        text = R.SourceHint(s)
    end
    return { badge = badge, color = kind.color }, text
end

function R.MaterialInfo(item)
    local list = (ns.MATS and ns.MATS[item]) or {}
    if not list[1] then return R.UNKNOWN, "No known source", list end
    local info, text = MaterialSource(list[1])
    return info, text, list
end

-- Every way to get a material: { {info, text} ... }, Leatherworking recipes that make it last.
function R.MaterialSources(item)
    local out = {}
    for _, s in ipairs((ns.MATS and ns.MATS[item]) or {}) do
        local info, text = MaterialSource(s)
        out[#out + 1] = { info = info, text = text }
    end
    for _, r in ipairs(R.MakersOf(item)) do
        out[#out + 1] = { info = R.LW_CRAFT, text = R.PROFESSION .. " " .. r.skill .. ": " .. r.name
            .. (R.IsKnown(r) and " (learned)" or "") }
    end
    return out
end

-- Learned recipes from the profession window -------------------------------------------------------------------------

function R.ScanTradeSkill()
    if not (GetTradeSkillLine and ns.char) then return end
    local name, rank = GetTradeSkillLine()
    if name ~= R.PROFESSION then return end
    if rank and rank > 0 then ns.char.skill = rank end
    local changed = false
    for i = 1, GetNumTradeSkills() do
        local link = GetTradeSkillRecipeLink(i)
        local id = link and tonumber(link:match("enchant:(%d+)"))
        if id and not ns.char.known[id] then
            ns.char.known[id] = true
            changed = true
        end
    end
    if changed then ns.Fire("PP_CHANGED") end
end

-- The skill from the character's skill list (works without opening the profession window).
function R.ScanSkills()
    if not (GetNumSkillLines and ns.char) then return end
    for i = 1, GetNumSkillLines() do
        local name, header, _, rank = GetSkillLineInfo(i)
        if not header and name == R.PROFESSION then
            if ns.char.skill ~= rank then
                ns.char.skill = rank
                ns.Fire("PP_CHANGED")
            end
            return
        end
    end
end

ns.On("TRADE_SKILL_SHOW", function() R.ScanTradeSkill() end)
ns.On("TRADE_SKILL_UPDATE", function() R.ScanTradeSkill() end)
ns.On("SKILL_LINES_CHANGED", function() R.ScanSkills() end)
ns.On("PLAYER_LOGIN", function() R.ScanSkills() end)
ns.On("LEARNED_SPELL_IN_TAB", function() ns.Fire("PP_CHANGED") end)

-- Favorites ----------------------------------------------------------------------------------------------------------

function R.IsFavorite(r) return ns.char and ns.char.favorites[r.id] and true or false end

function R.ToggleFavorite(r)
    local favs = ns.char.favorites
    favs[r.id] = (not favs[r.id]) or nil
    ns.Fire("PP_CHANGED")
    return favs[r.id] ~= nil
end

function R.Favorites()
    local out = {}
    for _, r in ipairs(R.All()) do
        if R.IsFavorite(r) then out[#out + 1] = r end
    end
    return out
end

function R.FavoriteCount()
    local n = 0
    for _ in pairs(ns.char and ns.char.favorites or {}) do n = n + 1 end
    return n
end

-- A material opens into what it's made of when crafting it yourself is the only way to get it.
local function CraftOnly(item)
    return #((ns.MATS and ns.MATS[item]) or {}) == 0
end

-- The tree of what the favorites need, as rows, plus the totals.
-- open[key] = true opens a row (roots start open). craftSelf: open crafted materials into their own materials.
-- Row: { key, depth, item, qty, recipe (root or crafted), root, hasKids, open, badge = {badge, color}, info, alt }
-- Totals: { leaves = { {item, need} ... }, crafted = { {item, crafts} ... }, patterns = { recipe ... } }
function R.Tree(open, craftSelf)
    local rows = {}
    local need, needOrder, crafted, craftedOrder, patterns = {}, {}, {}, {}, {}

    local function AddLeaf(item, qty)
        if not need[item] then need[item] = 0 needOrder[#needOrder + 1] = item end
        need[item] = need[item] + qty
    end

    local function Walk(item, qty, depth, path, parentKey)
        local key = parentKey .. ">" .. item
        local makerList = R.MakersOf(item)
        local maker = makerList[1]
        local expand = craftSelf and maker and CraftOnly(item) and not path[item]
        local row = { key = key, depth = depth, item = item, qty = qty }
        rows[#rows + 1] = row
        if expand then
            local crafts = math.ceil(qty / (maker.count or 1))
            row.recipe, row.hasKids = maker, true
            row.open = open[key] ~= false
            row.badge = R.LW_CRAFT
            row.info = R.PROFESSION .. " " .. maker.skill .. (R.IsKnown(maker) and " · learned" or " · not learned")
                .. (crafts ~= qty and (" · " .. crafts .. " crafts") or "")
            if not crafted[item] then crafted[item] = 0 craftedOrder[#craftedOrder + 1] = item end
            crafted[item] = crafted[item] + crafts
            if not R.IsKnown(maker) then patterns[maker] = true end
            path[item] = true
            local start = #rows
            for i = 1, #maker.reagents, 2 do
                Walk(maker.reagents[i], maker.reagents[i + 1] * crafts, depth + 1, path, key)
            end
            path[item] = nil
            if not row.open then
                for i = #rows, start + 1, -1 do rows[i] = nil end
            end
        else
            local badge, info = R.MaterialInfo(item)
            if maker and CraftOnly(item) then
                badge, info = R.LW_CRAFT, R.PROFESSION .. " " .. maker.skill .. " · counted as a material"
            elseif maker then
                info = info .. " · or craft it (" .. R.PROFESSION .. " " .. maker.skill .. ")"
            end
            row.badge, row.info = badge, info
            AddLeaf(item, qty)
        end
    end

    for _, r in ipairs(R.Favorites()) do
        local key = "fav" .. r.id
        local known = R.IsKnown(r)
        local main = R.MainSource(r)
        local root = {
            key = key, depth = 0, item = r.item, qty = r.count or 1, recipe = r, root = true, hasKids = true,
            open = open[key] ~= false,
            badge = known and { badge = "LEARNED", color = R.KIND.trainer.color } or { badge = "PATTERN MISSING", color = R.MISSING },
            info = main and ((R.KIND[main.k] and R.KIND[main.k].label or "") .. " · " .. R.SourceHint(main)) or "",
        }
        rows[#rows + 1] = root
        if not known then patterns[r] = true end
        local start = #rows
        for i = 1, #r.reagents, 2 do
            Walk(r.reagents[i], r.reagents[i + 1], 1, {}, key)
        end
        if not root.open then
            for i = #rows, start + 1, -1 do rows[i] = nil end
        end
    end

    local totals = { leaves = {}, crafted = {}, patterns = {} }
    for _, item in ipairs(needOrder) do totals.leaves[#totals.leaves + 1] = { item = item, need = need[item] } end
    for _, item in ipairs(craftedOrder) do totals.crafted[#totals.crafted + 1] = { item = item, crafts = crafted[item] } end
    for r in pairs(patterns) do totals.patterns[#totals.patterns + 1] = r end
    table.sort(totals.patterns, function(a, b) return a.lname < b.lname end)
    return rows, totals
end

-- Have counts: bags and bank.
function R.Have(item) return GetItemCount and GetItemCount(item, true) or 0 end

-- Chat links: the recipe (like the profession window does) and items.
function R.RecipeLink(r)
    return "|cffffd000|Henchant:" .. r.id .. "|h[" .. R.PROFESSION .. ": " .. r.name .. "]|h|r"
end

-- The game's own quality colours: the server checks them in chat links.
local LINK_COLOR = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }

function R.ItemLink(item)
    local name, quality = R.Item(item)
    return "|c" .. (LINK_COLOR[quality] or LINK_COLOR[1]) .. "|Hitem:" .. item .. ":0:0:0:0:0:0:0:0|h[" .. name .. "]|h|r"
end
