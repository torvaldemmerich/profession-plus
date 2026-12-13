-- Favorites view: a tree of what each favorite needs (crafted materials open into what they are made of, down to
-- what you gather, loot or buy), and on the right everything needed for all of them: have / need, what gets crafted
-- along the way and the patterns still to get.
local _, ns = ...
local T = ns.Theme
local R = ns.Recipes
local W = ns.Widgets
local View = {}
ns.FavoritesView = View

local LEFT_W = 600
local ROW_H = 36
local PAD = 12
local INDENT = 22

View.open = {} -- row key -> false when closed (rows start open)

local function C(color) return string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255) end

-- Tree rows ------------------------------------------------------------------------------------------------------------

local function CreateRow(list)
    local b = CreateFrame("Button", nil, list)
    b.bg = T.Rect(b, T.c.card, "BACKGROUND")
    b.bg:SetAllPoints()
    b.toggle = T.Text(b, 13, T.c.muted, T.font.bold)
    b.toggle:SetWidth(14)
    b.toggle:SetJustifyH("CENTER")
    b.icon = W.ItemIcon(b, 24)
    b.icon.onClick = function() b:Click() end
    b.qty = T.Text(b, 11, T.c.light, T.font.bold)
    b.qty:SetJustifyH("RIGHT")
    b.qty:SetWidth(36)
    -- favorites get a gold star at the end of their row: click it to remove the favorite
    b.star = W.Star(b, 18)
    b.star:SetPoint("RIGHT", -10, 0)
    b.star.onClick = function() R.ToggleFavorite(b.row.recipe) end
    b.badge = W.Badge(b)
    b.badge:SetPoint("RIGHT", -36, 0)
    b.name = T.Text(b, 11, T.c.text, T.font.bold)
    b.name:SetHeight(15)
    b.name:SetPoint("RIGHT", b.badge, "LEFT", -8, 0)
    b.info = T.Text(b, 10, T.c.muted, T.font.body)
    b.info:SetHeight(13)
    b.info:SetPoint("RIGHT", b.badge, "LEFT", -8, 0)
    b:SetScript("OnEnter", function(self) if not self.row.root then self.bg:Show() end end)
    b:SetScript("OnLeave", function(self) T.Shown(self.bg, self.row.root) end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        local row = self.row
        if button == "RightButton" then
            if row.recipe then ns.Main:ShowRecipe(row.recipe) end
        elseif IsShiftKeyDown() and ChatEdit_InsertLink then
            ChatEdit_InsertLink(row.root and R.RecipeLink(row.recipe) or R.ItemLink(row.item))
        elseif row.hasKids then
            View.open[row.key] = not row.open
            View:Refresh(true)
        end
    end)
    return b
end

local function UpdateRow(b, row)
    b.row = row
    local x = 8 + row.depth * INDENT
    T.Shown(b.bg, row.root)
    b.toggle:ClearAllPoints()
    b.toggle:SetPoint("LEFT", x, 0)
    b.toggle:SetText(row.hasKids and (row.open and "-" or "+") or "")
    b.qty:ClearAllPoints()
    b.qty:SetPoint("LEFT", x + 10, 0)
    b.qty:SetText(row.root and "" or (row.qty .. " x"))
    b.icon:ClearAllPoints()
    b.icon:SetPoint("LEFT", row.root and (x + 18) or (x + 50), 0)
    W.SetItem(b.icon, row.item)
    local name, quality = R.Item(row.item)
    if row.root then name = row.recipe.name end
    b.name:ClearAllPoints()
    b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, 0)
    b.name:SetPoint("RIGHT", b.badge, "LEFT", -8, 0)
    b.name:SetText(name)
    T.SetFont(b.name, T.font.bold, row.root and 12 or 11)
    T.SetTextColor(b.name, R.QualityColor(quality))
    b.info:ClearAllPoints()
    b.info:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
    b.info:SetPoint("RIGHT", b.badge, "LEFT", -8, 0)
    b.info:SetText(row.info or "")
    W.SetBadge(b.badge, row.badge)
    T.Shown(b.star, row.root)
    if row.root then b.star:SetOn(true) end
end

-- Building ------------------------------------------------------------------------------------------------------------

function View:Create(parent)
    if self.frame then return end
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints()
    self.frame = f

    local left = T.Panel(f, T.c.surface, T.c.border, "round")
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(LEFT_W)
    self.left = left
    local title = T.Text(left, 15, T.c.text, T.font.head)
    title:SetPoint("TOPLEFT", PAD, -PAD - 2)
    title:SetText("Favorites")
    self.count = T.Text(left, 10, T.c.muted, T.font.body)
    self.count:SetPoint("LEFT", title, "RIGHT", 10, -1)

    self.expand = T.SmallButton(left, 92, "Collapse all", "secondary")
    self.expand:SetPoint("TOPRIGHT", -PAD, -PAD)
    self.expand:SetScript("OnClick", function()
        local anyOpen = false
        for _, r in ipairs(R.Favorites()) do
            if View.open["fav" .. r.id] ~= false then anyOpen = true break end
        end
        if anyOpen then
            for _, r in ipairs(R.Favorites()) do View.open["fav" .. r.id] = false end
        else
            wipe(View.open)
        end
        View:Refresh(true)
    end)
    self.craftSelf = T.Check(left, "Craft the in-between materials myself")
    self.craftSelf:SetPoint("RIGHT", self.expand, "LEFT", -12, 0)
    self.craftSelf.tooltip = true
    self.craftSelf.onChange = function(on)
        ns.db.craftSelf = on
        View:Refresh(true)
    end

    local top = W.Divider(left)
    top:SetPoint("TOPLEFT", PAD, -48)
    top:SetPoint("TOPRIGHT", -PAD, -48)
    self.list = W.List(left, ROW_H, CreateRow, UpdateRow)
    self.list:SetPoint("TOPLEFT", 6, -54)
    self.list:SetPoint("BOTTOMRIGHT", -6, 34)
    self.note = T.Text(left, 10, T.c.muted, T.font.body)
    self.note:SetPoint("BOTTOMLEFT", PAD, 12)
    self.note:SetPoint("RIGHT", -PAD, 0)
    self.note:SetText("Click: open or close a row.  Right-click a recipe: see every source.  Shift-click: link it in chat.")
    self.empty = T.Text(left, 11, T.c.muted, T.font.body)
    self.empty:SetJustifyH("CENTER")
    self.empty:SetPoint("TOP", 0, -110)
    self.empty:SetWidth(LEFT_W - 80)
    self.empty:SetText("No favorites yet.\n\nClick the star next to a recipe to add it here. You'll see everything it needs, "
        .. "down to what you gather, loot or buy.")

    -- right: totals
    local right = T.Panel(f, T.c.surface, T.c.border, "round")
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    self.right = right
    local rt = T.Text(right, 15, T.c.text, T.font.head)
    rt:SetPoint("TOPLEFT", PAD, -PAD - 2)
    rt:SetText("Everything you need")
    self.rsub = T.Text(right, 10, T.c.muted, T.font.body)
    self.rsub:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 0, -4)
    self.box = W.ScrollBox(right)
    self.box:SetPoint("TOPLEFT", PAD, -62)
    self.box:SetPoint("BOTTOMRIGHT", -6, PAD)
    local c = self.box.content
    self.texts = W.Pool(function()
        local fs = T.Text(c, 11, T.c.light, T.font.body)
        fs:SetJustifyV("TOP")
        return fs
    end)
    self.labels = W.Pool(function() return W.Label(c, "") end)
    self.mats = W.Pool(function()
        local b = CreateFrame("Frame", nil, c)
        b:SetHeight(34)
        b:EnableMouse(true)
        b.hl = T.Rect(b, T.c.card, "BACKGROUND")
        b.hl:SetAllPoints()
        b.hl:Hide()
        b.icon = W.ItemIcon(b, 24)
        b.icon:SetPoint("TOPLEFT", 0, -2)
        b.name = T.Text(b, 11, T.c.text, T.font.bold)
        b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, 0)
        b.name:SetHeight(15)
        -- where to get it: wraps onto as many lines as it needs
        b.where = T.Text(b, 10, T.c.muted, T.font.body)
        b.where:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
        b.where:SetJustifyV("TOP")
        b.where:SetSpacing(1)
        b.count = T.Text(b, 11, T.c.light, T.font.bold)
        b.count:SetPoint("TOPRIGHT", -2, -2)
        b.count:SetJustifyH("RIGHT")
        -- hover: every way to get it
        b:SetScript("OnEnter", function(row)
            row.hl:Show()
            GameTooltip:SetOwner(row, "ANCHOR_LEFT")
            local name, quality = R.Item(row.item)
            local q = R.QualityColor(quality)
            GameTooltip:SetText(name, q[1], q[2], q[3])
            for _, s in ipairs(R.MaterialSources(row.item)) do
                local col = s.info.color
                GameTooltip:AddLine(s.info.badge, col[1], col[2], col[3])
                GameTooltip:AddLine(s.text, 0.78, 0.79, 0.8, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(row)
            row.hl:Hide()
            GameTooltip:Hide()
        end)
        return b
    end)

    ns.On("PP_CHANGED", function() if f:IsVisible() then View:Refresh(true) end end)
    ns.On("BAG_UPDATE", function() if f:IsVisible() then View:RenderTotals() end end)
end

function View:Refresh(keepScroll)
    if not self.frame then return end
    local favs = R.Favorites()
    self.craftSelf:SetChecked(ns.db.craftSelf)
    local rows, totals = R.Tree(self.open, ns.db.craftSelf)
    self.totals = totals
    self.list:SetData(rows, keepScroll)
    self.count:SetText(#favs == 1 and "1 recipe" or (#favs .. " recipes"))
    T.Shown(self.empty, #favs == 0)
    local anyOpen = false
    for _, r in ipairs(favs) do
        if self.open["fav" .. r.id] ~= false then anyOpen = true break end
    end
    self.expand.label:SetText(anyOpen and "Collapse all" or "Expand all")
    self:RenderTotals()
    ns.Main:UpdateHeader()
end

function View:RenderTotals()
    local t = self.totals
    if not t then return end
    local c = self.box.content
    local width = self.box.scroll:GetWidth()
    c:SetWidth(width)
    self.texts:Reset() self.labels:Reset() self.mats:Reset()
    local n = #R.Favorites()
    self.rsub:SetText(n == 0 and "Add favorites to see their materials." or
        ("For all " .. n .. " favorites, once each. Have = bags and bank."))
    local y = 0
    local function Label(text, right)
        local l = self.labels:Get()
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        l:SetText(text)
        if right then
            local r2 = self.labels:Get()
            r2:ClearAllPoints()
            r2:SetPoint("TOPRIGHT", c, "TOPRIGHT", -2, y)
            r2:SetText(right)
        end
        y = y - 18
    end
    local function Text(s)
        local fs = self.texts:Get()
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        fs:SetWidth(width)
        fs:SetText(s)
        y = y - fs:GetStringHeight() - 6
    end
    if n == 0 then self.box:SetContentHeight(0) return end

    Label("TO GATHER, LOOT OR BUY", "HAVE / NEED")
    for _, m in ipairs(t.leaves) do
        local b = self.mats:Get()
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, y)
        b:SetWidth(width)
        W.SetItem(b.icon, m.item)
        local name, quality = R.Item(m.item)
        b.name:SetText(name)
        T.SetTextColor(b.name, R.QualityColor(quality))
        local info, where = R.MaterialInfo(m.item)
        b.item = m.item
        b.name:SetWidth(width - 32 - 70)
        b.where:SetWidth(width - 32 - 4)
        b.where:SetText(C(info.color) .. info.badge .. "|r  " .. where)
        local h = math.max(30, 2 + 15 + 1 + b.where:GetStringHeight() + 4)
        b:SetHeight(h)
        local have = R.Have(m.item)
        b.count:SetText(have .. " / " .. m.need)
        T.SetTextColor(b.count, have >= m.need and T.c.good or R.MISSING)
        y = y - h - 4
    end
    y = y - 8
    if #t.crafted > 0 then
        Label("CRAFTED ALONG THE WAY")
        local parts = {}
        for _, m in ipairs(t.crafted) do
            local name, quality = R.Item(m.item)
            parts[#parts + 1] = m.crafts .. " x " .. C(R.QualityColor(quality)) .. name .. "|r"
        end
        Text(table.concat(parts, "\n"))
        y = y - 6
    end
    if #t.patterns > 0 then
        Label("PATTERNS STILL TO GET")
        local parts = {}
        for _, r in ipairs(t.patterns) do
            local main = R.MainSource(r)
            parts[#parts + 1] = C(R.QualityColor(r.quality)) .. r.name .. "|r" ..
                (main and ("\n" .. C(T.c.muted) .. R.KIND[main.k].label .. " · " .. R.SourceHint(main) .. "|r") or "")
        end
        Text(table.concat(parts, "\n"))
    end
    self.box:SetContentHeight(-y)
end

function View:Show()
    self.frame:Show()
    self:Refresh(true)
end

function View:Hide()
    if self.frame then self.frame:Hide() end
end
