-- Widgets shared by the views: source badges, item icons, the favorite star, section labels, a virtual scrolling
-- list and a scrolling box.
local _, ns = ...
local T = ns.Theme
local R = ns.Recipes
local W = {}
ns.Widgets = W

local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" -- the raid marker star

-- Small caps label over a section ("REAGENTS").
function W.Label(parent, text, size)
    local fs = T.Text(parent, size or 10, T.c.muted, T.font.bold)
    fs:SetText(text)
    return fs
end

function W.Divider(parent)
    local d = T.Rect(parent, T.c.line, "ARTWORK")
    d:SetHeight(1)
    return d
end

-- A source badge: a thin coloured frame with the kind in capitals. W.SetBadge(b, { badge = "DROP", color = {...} }).
function W.Badge(parent)
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(16)
    b.text = T.Text(b, 9, T.c.text, T.font.bold)
    b.text:SetPoint("CENTER", 0, 0)
    return b
end

function W.SetBadge(b, info)
    if not info then b:Hide() return end
    local c = info.color
    T.Paint(b, { c[1] * 0.12, c[2] * 0.12, c[3] * 0.12, 0.9 }, { c[1], c[2], c[3], 0.55 }, 1)
    b.text:SetText(info.badge)
    T.SetTextColor(b.text, c)
    b:SetWidth(math.max(40, b.text:GetStringWidth() + 12))
    b:Show()
end

-- Item icon with a quality frame. Hover shows the item; shift-click links it in chat.
function W.ItemIcon(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    T.Paint(b, T.c.deep, T.c.border, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b:SetScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.item .. ":0:0:0:0:0:0:0")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        if self.item and IsShiftKeyDown() and ChatEdit_InsertLink then
            ChatEdit_InsertLink(R.ItemLink(self.item))
        elseif self.onClick then
            self.onClick(self)
        end
    end)
    return b
end

function W.SetItem(b, item)
    b.item = item
    local _, quality, icon = R.Item(item)
    b.icon:SetTexture(icon)
    local c = R.QualityColor(quality)
    T.SetBorder(b, quality and quality >= 2 and { c[1], c[2], c[3], 0.9 } or T.c.border2)
end

-- Favorite star: gold when on, a faint outline when off. star.onClick(star).
function W.Star(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 18, size or 18)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexture(STAR)
    b.SetOn = function(self, on)
        self.on = on
        if on then
            self.tex:SetDesaturated(false)
            self.tex:SetAlpha(1)
        else
            self.tex:SetDesaturated(true) -- a grey star, brighter on hover
            self.tex:SetAlpha(self.hover and 0.9 or 0.45)
        end
    end
    b:SetScript("OnEnter", function(self)
        self.hover = true
        self:SetOn(self.on)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(self.on and "Remove from Favorites" or "Add to Favorites", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        self:SetOn(self.on)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
    b:SetOn(false)
    return b
end

-- Thin vertical scrollbar. bar:Set(max, value); bar.onScroll(value).
local function ScrollBar(parent)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("VERTICAL")
    s:SetWidth(6)
    T.Paint(s, T.c.deep, T.c.deep, 1)
    s:SetThumbTexture(T.WHITE)
    local thumb = s:GetThumbTexture()
    thumb:SetVertexColor(T.c.accentDeep[1], T.c.accentDeep[2], T.c.accentDeep[3])
    thumb:SetSize(6, 40)
    s:SetValueStep(1)
    s:SetScript("OnValueChanged", function(self, v)
        if self.setting then return end
        if self.onScroll then self.onScroll(math.floor(v + 0.5)) end
    end)
    s.Set = function(self, max, value, visible, total)
        self.setting = true
        self:SetMinMaxValues(0, math.max(0, max))
        self:SetValue(value)
        self.setting = false
        local h = self:GetHeight()
        if total and total > 0 and h > 0 then
            thumb:SetHeight(math.max(24, h * math.min(1, visible / total)))
        end
        T.Shown(self, max > 0)
    end
    return s
end

-- Virtual list: creates just enough rows for its height and reuses them while scrolling.
-- list = W.List(parent, rowHeight, create(row), update(row, item, index)); list:SetData(items); list:Refresh()
function W.List(parent, rowHeight, create, update)
    local l = CreateFrame("Frame", nil, parent)
    l.rows, l.data, l.offset, l.rowHeight = {}, {}, 0, rowHeight
    l.bar = ScrollBar(l)
    l.bar:SetPoint("TOPRIGHT", 0, 0)
    l.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    l.bar.onScroll = function(v) l.offset = v l:Refresh() end
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(self, delta) self:Scroll(-delta * 3) end)
    l:SetScript("OnSizeChanged", function(self) self:Refresh() end)

    function l:Visible() return math.max(1, math.floor((self:GetHeight() or 0) / self.rowHeight)) end

    function l:MaxOffset() return math.max(0, #self.data - self:Visible()) end

    function l:Scroll(n)
        self.offset = math.max(0, math.min(self:MaxOffset(), self.offset + n))
        self:Refresh()
    end

    function l:ScrollTo(index)
        local vis = self:Visible()
        if index <= self.offset then self.offset = index - 1
        elseif index > self.offset + vis then self.offset = index - vis end
        self.offset = math.max(0, math.min(self:MaxOffset(), self.offset))
        self:Refresh()
    end

    function l:SetData(data, keepOffset)
        self.data = data
        if not keepOffset then self.offset = 0 end
        self.offset = math.min(self.offset, self:MaxOffset())
        self:Refresh()
    end

    function l:Refresh()
        local vis = self:Visible()
        for i = #self.rows + 1, vis do
            local row = create(self)
            row:SetHeight(self.rowHeight)
            row:SetPoint("TOPLEFT", 0, -(i - 1) * self.rowHeight)
            row:SetPoint("RIGHT", self.bar, "LEFT", -4, 0)
            self.rows[i] = row
        end
        for i, row in ipairs(self.rows) do
            local item = i <= vis and self.data[self.offset + i]
            if item then
                update(row, item, self.offset + i)
                row:Show()
            else
                row:Hide()
            end
        end
        self.bar:Set(self:MaxOffset(), self.offset, vis, #self.data)
    end

    return l
end

-- Scrolling box for free content: box.content is laid out by the caller, then box:SetContentHeight(h).
function W.ScrollBox(parent)
    local box = CreateFrame("Frame", nil, parent)
    local sf = CreateFrame("ScrollFrame", nil, box)
    sf:SetPoint("TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", -10, 0)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(10, 10)
    sf:SetScrollChild(content)
    box.scroll, box.content = sf, content
    box.bar = ScrollBar(box)
    box.bar:SetPoint("TOPRIGHT", 0, 0)
    box.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    box.bar.onScroll = function(v) sf:SetVerticalScroll(v) end
    local function Update()
        content:SetWidth(sf:GetWidth())
        local max = math.max(0, (box.contentHeight or 0) - sf:GetHeight())
        local cur = math.min(sf:GetVerticalScroll(), max)
        sf:SetVerticalScroll(cur)
        box.bar:Set(max, cur, sf:GetHeight(), box.contentHeight or 0)
    end
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, delta)
        local max = math.max(0, (box.contentHeight or 0) - sf:GetHeight())
        local v = math.max(0, math.min(max, sf:GetVerticalScroll() - delta * 40))
        sf:SetVerticalScroll(v)
        box.bar:Set(max, v, sf:GetHeight(), box.contentHeight or 0)
    end)
    box:SetScript("OnSizeChanged", Update)
    function box:SetContentHeight(h)
        self.contentHeight = h
        content:SetHeight(math.max(1, h))
        Update()
    end
    return box
end

-- Lays chips out left to right, wrapping to a new line when the width runs out. Returns the height used.
function W.Flow(chips, parent, x, y, width, gap)
    local cx, cy, h = x, y, 0
    for _, chip in ipairs(chips) do
        if chip:IsShown() then
            local w = chip:GetWidth()
            if cx > x and cx + w > x + width then
                cx, cy = x, cy - h - gap
            end
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", parent, "TOPLEFT", cx, cy)
            cx = cx + w + gap
            h = math.max(h, chip:GetHeight())
        end
    end
    return (y - cy) + h
end

-- A pool of widgets made on demand: pool:Get() returns the next one (shown), pool:Reset() hides them all.
function W.Pool(make)
    local p = { items = {}, used = 0 }
    function p:Get()
        self.used = self.used + 1
        local w = self.items[self.used]
        if not w then
            w = make()
            self.items[self.used] = w
        end
        w:Show()
        return w
    end
    function p:Reset()
        for i = 1, #self.items do self.items[i]:Hide() end
        self.used = 0
    end
    return p
end
