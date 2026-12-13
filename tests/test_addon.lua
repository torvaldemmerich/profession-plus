-- Offline test of Profession Plus against a fake game client: the recipe model on the real Data.lua, then a smoke
-- run of every view (catches nil globals and fields). Run from the workspace root: lua5.1 tests/test_addon.lua
local failures = 0
local function check(name, cond, detail)
    if cond then print("ok   " .. name) else
        failures = failures + 1
        print("FAIL " .. name .. (detail and ("\n     " .. tostring(detail)) or ""))
    end
end

-- fake client ---------------------------------------------------------------------------------------------------------
strlower, strtrim = string.lower, function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert, wipe = table.insert, function(t) for k in pairs(t) do t[k] = nil end return t end
unpack = unpack or table.unpack
function geterrorhandler() return function(e) error(e, 0) end end
UISpecialFrames, SlashCmdList = {}, {}
DEFAULT_CHAT_FRAME = { AddMessage = function() end }

-- Any frame method works: setters do nothing, getters return plausible values.
local Frame = {}
local GETTERS = {
    GetWidth = 300, GetHeight = 400, GetStringWidth = 60, GetStringHeight = 14, GetText = "", GetVerticalScroll = 0,
    GetEffectiveScale = 1, GetScale = 1, GetFrameLevel = 1, IsEnabled = 1, GetValue = 0,
}
Frame.__index = function(f, k)
    if not k:find("^%u") then return nil end -- fields the addon sets (lower case) stay nil until set
    if k == "IsShown" or k == "IsVisible" then return function(self) return self.shown end end
    if k == "Show" then return function(self) self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
    if k == "Hide" then return function(self) self.shown = false end end
    if k == "SetScript" then return function(self, n, fn) self.scripts[n] = fn end end
    if k == "GetScript" then return function(self, n) return self.scripts[n] end end
    if k == "HookScript" then return function(self, n, fn) self.scripts[n] = fn end end
    if k == "SetText" then return function(self, t) self.text = t end end
    if k == "GetText" then return function(self) return self.text or "" end end
    if k == "GetMinMaxValues" then return function() return 0, 100 end end
    if k == "GetCenter" then return function() return 0, 0 end end
    if k == "SetFont" then return function() return true end end
    if k == "Click" then return function(self, ...) if self.scripts.OnClick then self.scripts.OnClick(self, ...) end end end
    if GETTERS[k] ~= nil then return function() return GETTERS[k] end end
    if k == "GetThumbTexture" then
        return function(self)
            self.thumb = self.thumb or setmetatable({ scripts = {} }, Frame)
            return self.thumb
        end
    end
    if k:find("^Create") then
        return function() return setmetatable({ scripts = {}, shown = true }, Frame) end
    end
    return function() end
end
function CreateFrame(_, name)
    local f = setmetatable({ scripts = {}, shown = true }, Frame)
    if name then _G[name] = f end
    return f
end
UIParent, Minimap = CreateFrame(), CreateFrame()
GameTooltip = CreateFrame()
function GetCursorPosition() return 0, 0 end
function IsShiftKeyDown() return false end
local known = {}
function IsSpellKnown(id) return known[id] or false end
local bags = {}
function GetItemCount(id) return bags[id] or 0 end
function GetNumSkillLines() return 1 end
function GetSkillLineInfo() return "Leatherworking", nil, nil, 250 end
local trade = {}
function GetTradeSkillLine() return "Leatherworking", 250, 300 end
function GetNumTradeSkills() return #trade end
function GetTradeSkillRecipeLink(i) return "|cffffd000|Henchant:" .. trade[i] .. "|h[x]|h|r" end

-- load the addon ------------------------------------------------------------------------------------------------------
local ns = {}
local function load(path)
    local chunk = assert(loadfile("ProfessionPlus/" .. path))
    chunk("ProfessionPlus", ns)
end
for line in io.lines("ProfessionPlus/ProfessionPlus.toc") do
    if line:find("%.lua$") then load((line:gsub("\\", "/"))) end
end
ns.Fire("ADDON_LOADED", "ProfessionPlus")
ns.Fire("PLAYER_LOGIN")
local R = ns.Recipes

-- model -------------------------------------------------------------------------------------------------------------
local function byName(name)
    for _, r in ipairs(R.All()) do if r.name == name then return r end end
end
local storm = byName("Stormshroud Armor")
check("data loads", #R.All() > 250, #R.All())
check("skill read from the skill list", R.MySkill() == 250, R.MySkill())
check("Stormshroud Armor is a rare chest drop", storm and storm.quality == 3 and storm.kinds.drop, storm and storm.quality)
check("source hint", R.SourceHint(R.MainSource(storm)):find("Arkkoran Oracle · Azshara · 2.1%%"),
    R.SourceHint(R.MainSource(storm)))
check("chance text", R.Chance(0) == "rare" and R.Chance(0.03) == "0.03%" and R.Chance(2.06) == "2.1%" and R.Chance(83.8) == "84%")

local all = R.Filter({ text = "", learned = "all", kinds = {}, qualities = {}, range = 1 })
local _, total = R.Progress()
check("every recipe listed without filters", #all == total and total == #R.All(), #all .. " " .. total)
local azshara = R.Filter({ text = "azshara", learned = "all", kinds = {}, qualities = {}, range = 1 })
local found = false
for _, r in ipairs(azshara) do if r == storm then found = true end end
check("search finds zones", found)
local drops = R.Filter({ text = "", learned = "all", kinds = { drop = true }, qualities = { [3] = true }, range = 1 })
local ok = #drops > 0
for _, r in ipairs(drops) do ok = ok and r.kinds.drop and r.quality == 3 end
check("source + quality filters", ok, #drops)
local mine = R.Filter({ text = "", learned = "all", kinds = {}, qualities = {}, range = 2 })
ok = #mine > 0
for _, r in ipairs(mine) do ok = ok and r.skill <= 250 end
check("up to my skill", ok)
local kinds, qualities = R.Counts({ text = "", learned = "all", kinds = { drop = true }, qualities = {}, range = 1 })
check("chip counts ignore their own group", (kinds.trainer or 0) > 0 and (qualities[3] or 0) > 0)

-- learned: from the spell list, and from the profession window
known[storm.id] = true
check("known via IsSpellKnown", R.IsKnown(storm))
known[storm.id] = nil
trade = { storm.id }
ns.Fire("TRADE_SKILL_SHOW")
check("known via the profession window", R.IsKnown(storm) and ns.char.known[storm.id])
local learned = R.Filter({ text = "", learned = "yes", kinds = {}, qualities = {}, range = 1 })
check("learned filter", #learned == 1 and learned[1] == storm, #learned)

-- favorites tree: Stormshroud Armor needs a Cured Rugged Hide, made from Rugged Hide + Refined Deeprock Salt
R.ToggleFavorite(storm)
check("favorite", R.IsFavorite(storm) and R.FavoriteCount() == 1)
local rows, totals = R.Tree({}, true)
local names = {}
for _, row in ipairs(rows) do names[#names + 1] = string.rep("  ", row.depth) .. row.qty .. " " .. (R.Item(row.item)) end
local text = table.concat(names, "\n")
check("tree opens Cured Rugged Hide", text:find("\n  1 Cured Rugged Hide\n    1 Rugged Hide") ~= nil, text)
local leaves = {}
for _, m in ipairs(totals.leaves) do leaves[(R.Item(m.item))] = m.need end
check("totals: leaves", leaves["Rugged Leather"] == 16 and leaves["Rugged Hide"] == 1 and not leaves["Cured Rugged Hide"],
    text)
check("totals: crafted along the way", #totals.crafted == 1)
check("totals: no missing pattern (learned)", #totals.patterns == 0 or totals.patterns[1] ~= storm)
local rows2, totals2 = R.Tree({}, false)
local leaves2 = {}
for _, m in ipairs(totals2.leaves) do leaves2[(R.Item(m.item))] = m.need end
check("craft-self off: crafted materials are bought", leaves2["Cured Rugged Hide"] == 1 and #rows2 < #rows)
local closed = R.Tree({ ["fav" .. storm.id] = false }, true)
check("closed favorite shows one row", #closed == 1)
check("item link uses the game's colours", R.ItemLink(15056):find("^|cff0070dd|Hitem:15056:"), R.ItemLink(15056))

-- UI smoke run --------------------------------------------------------------------------------------------------------
local okUi, err = pcall(function()
    ns.Main:Show()
    ns.RecipesView.search:SetText("leather")
    ns.RecipesView.search.scripts.OnTextChanged(ns.RecipesView.search)
    ns.RecipesView:Select(storm, true)
    ns.RecipesView:ToggleSkillMenu()
    ns.RecipesView.list.rows[1]:Click()
    ns.RecipesView:ResetFilters()
    ns.RecipesView.sortBtn:Click()
    local sorted = ns.RecipesView.rows
    assert(sorted[1].skill >= sorted[#sorted].skill and sorted[1].skill > sorted[#sorted].skill, "highest first")
    ns.RecipesView.sortBtn:Click()
    sorted = ns.RecipesView.rows
    assert(sorted[1].skill < sorted[#sorted].skill, "lowest first")
    ns.Main:ToggleSettings()
    ns.db.scale = 0.8
    ns.Main:ApplyScale()
    ns.Main:SetView("favorites")
    ns.FavoritesView.list.rows[1]:Click("LeftButton")
    ns.FavoritesView.list.rows[1]:Click("RightButton")
    ns.Main:Show("favorites")
    ns.FavoritesView.expand:Click()
    ns.FavoritesView.craftSelf:Click()
    ns.Fire("BAG_UPDATE")
    SlashCmdList.PROFESSIONPLUS("")
end)
check("views render without errors", okUi, err)

print(failures == 0 and "ALL PASSED" or (failures .. " FAILED"))
os.exit(failures == 0 and 0 or 1)
