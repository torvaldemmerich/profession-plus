-- Recipes view: the recipe list with search and filters (middle) and the selected recipe (right): reagents with
-- where to get each one, and every source of the recipe.
local _, ns = ...
local T = ns.Theme
local R = ns.Recipes
local W = ns.Widgets
local View = {}
ns.RecipesView = View

local MID_W = 540
local ROW_H = 42
local PAD = 12

View.filter = { text = "", learned = "all", kinds = {}, qualities = {}, range = 1 }

-- List rows -----------------------------------------------------------------------------------------------------------

local function CreateRow(list)
    local b = CreateFrame("Button", nil, list)
    b:RegisterForClicks("LeftButtonUp")
    b.bg = T.Rect(b, T.c.selection, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = T.Rect(b, T.c.accent, "ARTWORK")
    b.edge:SetPoint("TOPLEFT")
    b.edge:SetPoint("BOTTOMLEFT")
    b.edge:SetWidth(2)
    b.sep = T.Rect(b, T.c.line, "BACKGROUND")
    b.sep:SetPoint("BOTTOMLEFT", 8, 0)
    b.sep:SetPoint("BOTTOMRIGHT", -8, 0)
    b.sep:SetHeight(1)
    b.icon = W.ItemIcon(b, 28)
    b.icon:SetPoint("LEFT", 10, 0)
    b.icon.onClick = function() b:Click() end
    b.star = W.Star(b, 18)
    b.star:SetPoint("RIGHT", -8, 0)
    b.badge = W.Badge(b)
    b.badge:SetPoint("RIGHT", b.star, "LEFT", -8, 0)
    b.skill = T.Text(b, 11, T.c.light, T.font.bold)
    b.skill:SetPoint("RIGHT", -132, 0)
    b.skill:SetJustifyH("RIGHT")
    b.name = T.Text(b, 12, T.c.text, T.font.bold)
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, -1)
    b.name:SetPoint("RIGHT", b.skill, "LEFT", -8, 0)
    b.name:SetHeight(16)
    b.hint = T.Text(b, 10, T.c.muted, T.font.body)
    b.hint:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
    b.hint:SetPoint("RIGHT", b.skill, "LEFT", -8, 0)
    b.hint:SetHeight(14)
    b:SetScript("OnEnter", function(self) self.hover = true View.PaintRow(self) end)
    b:SetScript("OnLeave", function(self) self.hover = false View.PaintRow(self) end)
    b:SetScript("OnClick", function(self)
        if IsShiftKeyDown() and ChatEdit_InsertLink then
            ChatEdit_InsertLink(R.RecipeLink(self.recipe))
        else
            View:Select(self.recipe)
        end
    end)
    b.star.onClick = function() R.ToggleFavorite(b.recipe) end
    return b
end

function View.PaintRow(b)
    local selected = View.selected == b.recipe
    T.Shown(b.bg, selected or b.hover)
    b.bg:SetTexture(unpack(selected and T.c.selection or T.c.card))
    T.Shown(b.edge, selected)
end

local function UpdateRow(b, r)
    b.recipe = r
    W.SetItem(b.icon, r.item)
    b.name:SetText(r.name)
    T.SetTextColor(b.name, R.QualityColor(r.quality))
    local main = R.MainSource(r)
    b.hint:SetText(main and R.SourceHint(main) or "")
    W.SetBadge(b.badge, main and R.KIND[main.k])
    b.skill:SetText(r.skill)
    local mine = R.MySkill()
    T.SetTextColor(b.skill, (mine and r.skill > mine) and R.MISSING or T.c.light)
    b.star:SetOn(R.IsFavorite(r))
    View.PaintRow(b)
end

-- Building the view -------------------------------------------------------------------------------------------------

local function Panel(parent)
    local p = T.Panel(parent, T.c.surface, T.c.border, "round")
    return p
end

function View:Create(parent)
    if self.frame then return end
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints()
    self.frame = f

    local mid = Panel(f)
    mid:SetPoint("TOPLEFT", 0, 0)
    mid:SetPoint("BOTTOMLEFT", 0, 0)
    mid:SetWidth(MID_W)
    self.mid = mid

    -- search + skill range
    local search = T.EditBox(mid, 10, 28, "Search recipes, reagents, NPCs, zones")
    search:SetPoint("TOPLEFT", PAD, -PAD)
    search:SetPoint("RIGHT", mid, "RIGHT", -(PAD + 138 + 112), 0)
    search:SetScript("OnTextChanged", function(e)
        e:UpdatePlaceholder()
        View.filter.text = strlower(strtrim(e:GetText() or ""))
        View:Refresh()
    end)
    self.search = search
    local skillBtn = T.Button(mid, 130, 28, "Any skill", "secondary")
    skillBtn.labelSize = 11
    skillBtn:SetPoint("LEFT", search, "RIGHT", 8, 0)
    T.AddArrow(skillBtn)
    skillBtn:SetScript("OnClick", function() View:ToggleSkillMenu() end)
    self.skillBtn = skillBtn
    -- sort by skill: lowest first (default) or highest first
    local sortBtn = T.Button(mid, 104, 28, "Lowest first", "secondary")
    sortBtn.labelSize = 11
    sortBtn:SetPoint("RIGHT", skillBtn, "LEFT", -8, 0)
    sortBtn.tooltipTitle = "Sort by skill"
    sortBtn.tooltipText = "Click to switch between lowest and highest skill first."
    sortBtn:SetScript("OnClick", function()
        View.sortDesc = not View.sortDesc
        View:Refresh()
    end)
    self.sortBtn = sortBtn
    skillBtn:ClearAllPoints()
    skillBtn:SetPoint("TOPRIGHT", mid, "TOPRIGHT", -PAD, -PAD)

    -- learned: All / Learned / Not learned
    self.learnedChips = {}
    for _, o in ipairs({ { "all", "All" }, { "yes", "Learned" }, { "no", "Not learned" } }) do
        local c = T.Chip(mid, o[2], 22)
        c.value = o[1]
        c:SetScript("OnClick", function()
            View.filter.learned = o[1]
            View:Refresh()
        end)
        self.learnedChips[#self.learnedChips + 1] = c
    end
    self.summary = T.Text(mid, 10, T.c.muted, T.font.body)
    self.summary:SetJustifyH("RIGHT")
    self.reset = T.SmallButton(mid, 60, "Reset", "secondary")
    self.reset:SetHeight(22)
    self.reset:SetScript("OnClick", function() View:ResetFilters() end)

    -- source chips
    self.sourceLabel = W.Label(mid, "SOURCE")
    self.kindChips = {}
    for _, k in ipairs(R.KINDS) do
        if not k.noChip then
            local c = T.Chip(mid, k.label, 22)
            c.key = k.key
            c.accent = k.color
            c:SetScript("OnClick", function(chip)
                View.filter.kinds[chip.key] = (not View.filter.kinds[chip.key]) or nil
                View:Refresh()
            end)
            self.kindChips[#self.kindChips + 1] = c
        end
    end
    -- quality chips
    self.qualityLabel = W.Label(mid, "QUALITY")
    self.qualityChips = {}
    for _, q in ipairs(R.QUALITIES) do
        local c = T.Chip(mid, q.label, 22)
        c.key = q.key
        c.fg = R.QualityColor(q.key)
        c.tooltipTitle = q.label
        c.tooltipText = "Quality of the item the recipe makes."
        c:SetScript("OnClick", function(chip)
            View.filter.qualities[chip.key] = (not View.filter.qualities[chip.key]) or nil
            View:Refresh()
        end)
        self.qualityChips[#self.qualityChips + 1] = c
    end

    self.listTop = W.Divider(mid)
    self.list = W.List(mid, ROW_H, CreateRow, UpdateRow)
    self.empty = T.Text(mid, 11, T.c.muted, T.font.body)
    self.empty:SetJustifyH("CENTER")
    self.empty:SetPoint("TOP", self.list, "TOP", 0, -40)
    self.empty:SetWidth(MID_W - 60)

    -- right: the selected recipe
    local right = Panel(f)
    right:SetPoint("TOPLEFT", mid, "TOPRIGHT", 12, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    self.right = right
    self.detail = W.ScrollBox(right)
    self.detail:SetPoint("TOPLEFT", PAD, -PAD)
    self.detail:SetPoint("BOTTOMRIGHT", -6, PAD)
    self:CreateDetail()
    self:CreateSkillMenu()

    ns.On("PP_CHANGED", function() if f:IsVisible() then View:Refresh(true) end end)
    ns.On("BAG_UPDATE", function() if f:IsVisible() and View.selected then View:RenderDetail() end end)
    self:Layout()
end

-- Positions the filter rows (chip rows wrap) and the list under them.
function View:Layout()
    local mid = self.mid
    local width = MID_W - PAD * 2
    local y = -PAD - 28 - 10
    local x = PAD
    for _, c in ipairs(self.learnedChips) do
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", mid, "TOPLEFT", x, y)
        x = x + c:GetWidth() + 6
    end
    self.reset:ClearAllPoints()
    self.reset:SetPoint("TOPRIGHT", mid, "TOPRIGHT", -PAD, y)
    self.summary:ClearAllPoints()
    if self.reset:IsShown() then
        self.summary:SetPoint("RIGHT", self.reset, "LEFT", -8, 0)
    else
        self.summary:SetPoint("TOPRIGHT", mid, "TOPRIGHT", -PAD, y - 5)
    end
    self.summary:SetWidth(MID_W - PAD - x - 70)
    y = y - 22 - 10
    self.sourceLabel:ClearAllPoints()
    self.sourceLabel:SetPoint("TOPLEFT", mid, "TOPLEFT", PAD, y - 6)
    local h = W.Flow(self.kindChips, mid, PAD + 62, y, width - 62, 6)
    y = y - h - 8
    self.qualityLabel:ClearAllPoints()
    self.qualityLabel:SetPoint("TOPLEFT", mid, "TOPLEFT", PAD, y - 6)
    h = W.Flow(self.qualityChips, mid, PAD + 62, y, width - 62, 6)
    y = y - h - 10
    self.listTop:ClearAllPoints()
    self.listTop:SetPoint("TOPLEFT", mid, "TOPLEFT", PAD, y)
    self.listTop:SetPoint("TOPRIGHT", mid, "TOPRIGHT", -PAD, y)
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", mid, "TOPLEFT", 6, y - 4)
    self.list:SetPoint("BOTTOMRIGHT", mid, "BOTTOMRIGHT", -6, 6)
end

-- Skill range menu ----------------------------------------------------------------------------------------------------

function View:CreateSkillMenu()
    local p = T.Popover(self.mid, 160)
    p:SetPoint("TOPRIGHT", self.skillBtn, "BOTTOMRIGHT", 0, -4)
    p.buttons = {}
    for i, range in ipairs(R.SKILL_RANGES) do
        local b = T.Chip(p, range.label, 24)
        b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 28)
        b:SetPoint("RIGHT", -6, 0)
        b:SetScript("OnClick", function()
            View.filter.range = i
            p:Hide()
            View:Refresh()
        end)
        p.buttons[i] = b
    end
    p:SetHeight(12 + #R.SKILL_RANGES * 28 - 4)
    self.skillMenu = p
end

function View:ToggleSkillMenu()
    local p = self.skillMenu
    if p:IsShown() then p:Hide() return end
    local mine = R.MySkill()
    for i, b in ipairs(p.buttons) do
        local range = R.SKILL_RANGES[i]
        b:SetText2(range.label, range.mine and (mine and ("(" .. mine .. ")") or "(open your profession)") or nil)
        b:SetPoint("RIGHT", -6, 0)
        b:SetOn(View.filter.range == i)
    end
    p:Show()
end

-- Refresh -------------------------------------------------------------------------------------------------------------

function View:ResetFilters()
    local f = self.filter
    f.learned, f.kinds, f.qualities, f.range = "all", {}, {}, 1
    self.search:SetText("")
    self.search:UpdatePlaceholder()
    self:Refresh()
end

local function Filtered(f)
    return (f.text ~= "") or f.learned ~= "all" or next(f.kinds) or next(f.qualities) or f.range ~= 1
end

function View:Refresh(keepScroll)
    if not self.frame then return end
    local f = self.filter
    local rows = R.Filter(f) -- by skill, lowest first
    if self.sortDesc then
        table.sort(rows, function(a, b)
            if a.skill ~= b.skill then return a.skill > b.skill end
            return a.lname < b.lname
        end)
    end
    self.sortBtn.label:SetText(self.sortDesc and "Highest first" or "Lowest first")
    self.rows = rows
    self.list:SetData(rows, keepScroll)
    T.Shown(self.empty, #rows == 0)
    self.empty:SetText("No recipe matches these filters.")

    local kinds, qualities = R.Counts(f)
    for _, c in ipairs(self.learnedChips) do c:SetOn(f.learned == c.value) end
    for _, c in ipairs(self.kindChips) do
        c:SetText2(R.KIND[c.key].label, tostring(kinds[c.key] or 0))
        c:SetOn(f.kinds[c.key])
    end
    for _, c in ipairs(self.qualityChips) do
        c:SetText2(R.QUALITIES[c.key].label, tostring(qualities[c.key] or 0))
        c:SetOn(f.qualities[c.key])
        T.SetTextColor(c.label, R.QualityColor(c.key))
    end
    local range = R.SKILL_RANGES[f.range]
    self.skillBtn.label:SetText(range.label)
    self.summary:SetText(#rows .. (#rows == 1 and " recipe" or " recipes"))
    T.Shown(self.reset, Filtered(f))
    self:Layout()

    if not self.selected then
        self.selected = rows[1]
    end
    self:RenderDetail()
    ns.Main:UpdateHeader()
end

-- Selects a recipe (from the list, a reagent or the favorites) and shows it.
function View:Select(r, scroll)
    self.selected = r
    for _, row in ipairs(self.list.rows) do
        if row:IsShown() then View.PaintRow(row) end
    end
    if scroll and self.rows then
        local found
        for i, x in ipairs(self.rows) do
            if x == r then found = i break end
        end
        if not found then
            self:ResetFilters()
            for i, x in ipairs(self.rows) do
                if x == r then found = i break end
            end
            self.selected = r
        end
        if found then self.list:ScrollTo(found) end
    end
    self:RenderDetail()
end

-- Detail panel --------------------------------------------------------------------------------------------------------

function View:CreateDetail()
    local c = self.detail.content
    local d = {}
    self.d = d
    d.icon = W.ItemIcon(c, 40)
    d.icon:SetPoint("TOPLEFT", 0, 0)
    d.name = T.Text(c, 14, T.c.text, T.font.bold)
    d.name:SetPoint("TOPLEFT", d.icon, "TOPRIGHT", 10, -1)
    d.name:SetPoint("RIGHT", c, "RIGHT", -4, 0)
    d.name:SetJustifyV("TOP")
    d.sub = T.Text(c, 10, T.c.muted, T.font.body)
    d.sub:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -3)
    d.sub:SetPoint("RIGHT", c, "RIGHT", -4, 0)
    d.fav = T.SmallButton(c, 150, "Add to Favorites", "accent")
    d.fav:SetHeight(22)
    d.fav:SetScript("OnClick", function() if View.selected then R.ToggleFavorite(View.selected) end end)
    d.status = W.Badge(c)

    d.texts = W.Pool(function()
        local fs = T.Text(c, 11, T.c.light, T.font.body)
        fs:SetJustifyV("TOP")
        fs:SetSpacing(2)
        return fs
    end)
    d.labels = W.Pool(function() return W.Label(c, "") end)
    d.badges = W.Pool(function() return W.Badge(c) end)
    d.icons = W.Pool(function() return W.ItemIcon(c, 24) end)
    d.lines = W.Pool(function() return W.Divider(c) end)
    d.reagents = W.Pool(function()
        local b = CreateFrame("Button", nil, c)
        b:SetHeight(34)
        b.hl = T.Rect(b, T.c.card, "BACKGROUND")
        b.hl:SetAllPoints()
        b.hl:Hide()
        b.icon = W.ItemIcon(b, 28)
        b.icon:SetPoint("LEFT", 0, 0)
        b.icon.onClick = function() b:Click() end
        b.name = T.Text(b, 11, T.c.text, T.font.bold)
        b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, -1)
        b.name:SetPoint("RIGHT", -4, 0)
        b.name:SetHeight(15)
        b.info = T.Text(b, 10, T.c.muted, T.font.body)
        b.info:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
        b.info:SetPoint("RIGHT", -4, 0)
        b.info:SetHeight(14)
        b.have = T.Text(b, 10, T.c.muted, T.font.bold)
        b.have:SetPoint("TOPRIGHT", -4, -2)
        b.have:SetJustifyH("RIGHT")
        b:SetScript("OnEnter", function(row) if row.maker then row.hl:Show() end end)
        b:SetScript("OnLeave", function(row) row.hl:Hide() end)
        b:SetScript("OnClick", function(row)
            if IsShiftKeyDown() and ChatEdit_InsertLink then
                ChatEdit_InsertLink(R.ItemLink(row.item))
            elseif row.maker then
                View:Select(row.maker, true)
            end
        end)
        return b
    end)
end

local function C(color) return string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255) end

-- The lines of text for a source block.
local function SourceLines(s)
    local light, muted, bright = C(T.c.light), C(T.c.muted), C(T.c.text)
    local out = {}
    local function Line(a, b, c)
        out[#out + 1] = bright .. a .. "|r" .. (b and b ~= "" and (muted .. "  ·  " .. b .. "|r") or "")
            .. (c and (light .. "   " .. c .. "|r") or "")
    end
    local k = s.k
    if k == "trainer" or k == "vendor" then
        if k == "trainer" and s.n > 1 then out[#out + 1] = light .. "Taught by " .. s.n .. " trainers, for example:|r" end
        for _, a in ipairs(s.at) do Line(a[1], a[2]) end
        if s.n > #s.at then out[#out + 1] = muted .. "and " .. (s.n - #s.at) .. " more|r" end
        if s.tokens then out[#out + 1] = muted .. "Costs tokens rather than gold.|r" end
    elseif k == "drop" or k == "dungeon" then
        if s.inst then out[#out + 1] = light .. s.inst .. "|r" end
        for _, m in ipairs(s.mobs) do Line(m[1], s.inst and "" or m[2], R.Chance(m[3])) end
        if s.more then out[#out + 1] = muted .. "and " .. s.more .. " more creatures|r" end
    elseif k == "world" then
        out[#out + 1] = light .. "Drops from " .. s.n .. " creatures, level " .. s.lv[1] .. "-" .. s.lv[2] .. "|r"
        out[#out + 1] = muted .. "Mostly in " .. R.Join(s.zones) .. "|r"
    elseif k == "object" or k == "container" or k == "quest" then
        for _, n in ipairs(s.names) do Line(n) end
        if s.n and s.n > #s.names then out[#out + 1] = muted .. "and " .. (s.n - #s.names) .. " more|r" end
    elseif k == "auto" then
        out[#out + 1] = light .. "Known when you learn Leatherworking.|r"
    end
    return table.concat(out, "\n")
end

function View:RenderDetail()
    local d, r = self.d, self.selected
    local box = self.detail
    local c = box.content
    d.texts:Reset() d.labels:Reset() d.badges:Reset() d.icons:Reset() d.reagents:Reset() d.lines:Reset()
    if not r then
        d.icon:Hide() d.name:Hide() d.sub:Hide() d.fav:Hide() d.status:Hide()
        box:SetContentHeight(0)
        return
    end
    d.icon:Show() d.name:Show() d.sub:Show() d.fav:Show()
    local width = box.scroll:GetWidth()
    c:SetWidth(width)
    W.SetItem(d.icon, r.item)
    d.name:SetText(r.name)
    T.SetTextColor(d.name, R.QualityColor(r.quality))
    d.sub:SetText(R.PROFESSION .. " " .. r.skill .. "  ·  " .. r.kind .. (r.count and ("  ·  makes " .. r.count) or ""))
    local fav = R.IsFavorite(r)
    d.fav.label:SetText(fav and "Remove from Favorites" or "Add to Favorites")
    d.fav.style = fav and "secondary" or "accent"
    d.fav:Repaint()
    local known = R.IsKnown(r)
    local mine = R.MySkill()
    local status
    if known then
        status = { badge = "LEARNED", color = R.KIND.trainer.color }
    elseif mine and r.skill > mine then
        status = { badge = "NOT LEARNED  ·  NEEDS " .. r.skill .. " (YOU HAVE " .. mine .. ")", color = R.MISSING }
    else
        status = { badge = "NOT LEARNED", color = R.MISSING }
    end
    W.SetBadge(d.status, status)
    local y = -math.max(44, 4 + d.name:GetStringHeight() + 3 + d.sub:GetStringHeight()) - 8
    d.status:ClearAllPoints()
    d.status:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
    d.fav:ClearAllPoints()
    d.fav:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y - 24)
    y = y - 16 - 8 - 22 - 16

    -- reagents
    local label = d.labels:Get()
    label:SetText("REAGENTS")
    label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
    y = y - 16
    for i = 1, #r.reagents, 2 do
        local item, n = r.reagents[i], r.reagents[i + 1]
        local b = d.reagents:Get()
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        b:SetWidth(width)
        b.item = item
        W.SetItem(b.icon, item)
        local name, quality = R.Item(item)
        b.name:SetText(n .. " x  " .. name)
        T.SetTextColor(b.name, R.QualityColor(quality))
        local makerList = R.MakersOf(item)
        b.maker = nil
        local info, text = R.MaterialInfo(item)
        if makerList[1] and info == R.UNKNOWN then
            b.maker = makerList[1]
            b.info:SetText(C(R.LW_CRAFT.color) .. R.PROFESSION .. " " .. b.maker.skill .. "|r  ·  click to open the recipe")
        else
            b.maker = makerList[1]
            b.info:SetText(C(info.color) .. info.badge .. "|r  " .. text)
        end
        local have = R.Have(item)
        b.have:SetText(have > 0 and (have .. " / " .. n) or "")
        T.SetTextColor(b.have, have >= n and T.c.good or T.c.muted)
        y = y - 38
    end

    -- sources
    y = y - 10
    label = d.labels:Get()
    label:SetText("WHERE TO GET IT")
    label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
    y = y - 18
    if r.pattern then
        local icon = d.icons:Get()
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        W.SetItem(icon, r.pattern)
        local fs = d.texts:Get()
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", icon, "RIGHT", 8, 0)
        fs:SetWidth(width - 34)
        local pname, pq = R.Item(r.pattern)
        fs:SetText(C(T.c.muted) .. "Item:|r  " .. C(R.QualityColor(pq)) .. pname .. "|r")
        y = y - 32
    end
    for _, s in ipairs(R.Sources(r)) do
        local sep = d.lines:Get()
        sep:ClearAllPoints()
        sep:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        sep:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, y)
        y = y - 8
        local badge = d.badges:Get()
        W.SetBadge(badge, R.KIND[s.k])
        badge:ClearAllPoints()
        badge:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        local fs = d.texts:Get()
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y - 22)
        fs:SetWidth(width)
        fs:SetText(SourceLines(s))
        y = y - 22 - fs:GetStringHeight() - 10
    end
    y = y - 6
    local hint = d.texts:Get()
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
    hint:SetWidth(width)
    hint:SetText(C(T.c.muted) .. "Shift-click the recipe, a reagent or the item to link it in chat.|r")
    y = y - hint:GetStringHeight() - 4
    box:SetContentHeight(-y)
end

function View:Show()
    self.frame:Show()
    self:Refresh(true)
end

function View:Hide()
    if self.frame then self.frame:Hide() end
    if self.skillMenu then self.skillMenu:Hide() end
end
