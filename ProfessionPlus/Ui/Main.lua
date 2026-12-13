-- Main window: title bar, the professions list with Favorites on the left, and the current view (Recipes or
-- Favorites) on the right. Settings in a small popover.
local _, ns = ...
local T = ns.Theme
local R = ns.Recipes
local W = ns.Widgets
local Main = {}
ns.Main = Main

local WIDTH, HEIGHT = 1190, 680
local NAV_W = 220
local HEAD_H = 58
local PAD = 14

-- A list entry on the left: a label, a count on the right, a mint edge when selected.
local function NavButton(parent, text, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(34)
    b.bg = T.Rect(b, T.c.selection, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = T.Rect(b, T.c.accent, "ARTWORK")
    b.edge:SetPoint("TOPLEFT")
    b.edge:SetPoint("BOTTOMLEFT")
    b.edge:SetWidth(2)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(20, 20)
    b.icon:SetPoint("LEFT", 10, 0)
    b.icon:SetTexture(icon)
    if icon:find("Icons") then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    b.count = T.Text(b, 10, T.c.muted, T.font.body)
    b.count:SetPoint("RIGHT", -10, 0)
    b.count:SetJustifyH("RIGHT")
    b.label = T.Text(b, 11, T.c.light, T.font.bold)
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    b.label:SetPoint("RIGHT", b.count, "LEFT", -6, 0)
    b.label:SetHeight(14)
    b.label:SetText(text)
    b.SetOn = function(self, on)
        self.on = on
        T.Shown(self.bg, on or self.hover)
        self.bg:SetTexture(unpack(on and T.c.selection or T.c.card))
        T.Shown(self.edge, on)
        T.SetTextColor(self.label, on and T.c.bright or T.c.light)
    end
    b:SetScript("OnEnter", function(self) self.hover = true self:SetOn(self.on) end)
    b:SetScript("OnLeave", function(self) self.hover = false self:SetOn(self.on) end)
    b:SetOn(false)
    return b
end

function Main:Create()
    if self.frame then return end
    local f = CreateFrame("Frame", "ProfessionPlusFrame", UIParent)
    T.Paint(f, T.c.window, T.c.border2, "round")
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER", 0, 20)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
    f:SetScript("OnDragStop", function(frame) frame:StopMovingOrSizing() end)
    f:SetScript("OnHide", function() if Main.settings then Main.settings:Hide() end end)
    f:Hide()
    tinsert(UISpecialFrames, "ProfessionPlusFrame")
    self.frame = f
    f:SetScale(ns.db.scale or 1)

    -- title bar
    local title = T.Text(f, 18, T.c.accentHi, T.font.head)
    title:SetPoint("TOPLEFT", PAD + 4, -14)
    title:SetText("Profession Plus")
    local sub = T.Text(f, 10, T.c.muted, T.font.body)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    sub:SetText("Every recipe on Conquest of Azeroth and where it comes from")

    local close = T.Button(f, 30, 30, "X", "secondary")
    close:SetPoint("TOPRIGHT", -PAD, -14)
    close:SetScript("OnClick", function() f:Hide() end)
    local settings = T.Button(f, 96, 30, "Settings", "secondary")
    settings:SetPoint("RIGHT", close, "LEFT", -8, 0)
    settings:SetScript("OnClick", function() Main:ToggleSettings() end)
    self.settingsBtn = settings
    self.progress = T.Text(f, 11, T.c.light, T.font.body)
    self.progress:SetPoint("RIGHT", settings, "LEFT", -14, 0)
    self.progress:SetJustifyH("RIGHT")

    -- left: professions and Favorites
    local nav = T.Panel(f, T.c.surface, T.c.border, "round")
    nav:SetPoint("TOPLEFT", PAD, -HEAD_H)
    nav:SetPoint("BOTTOMLEFT", PAD, PAD)
    nav:SetWidth(NAV_W)
    local crafting = W.Label(nav, "CRAFTING")
    crafting:SetPoint("TOPLEFT", 12, -14)
    self.navRecipes = NavButton(nav, R.PROFESSION, "Interface\\Icons\\Trade_LeatherWorking")
    self.navRecipes:SetPoint("TOPLEFT", 4, -30)
    self.navRecipes:SetPoint("RIGHT", -4, 0)
    self.navRecipes:SetScript("OnClick", function() Main:SetView("recipes") end)
    local more = T.Text(nav, 10, T.c.muted, T.font.body)
    more:SetPoint("TOPLEFT", 14, -72)
    more:SetPoint("RIGHT", -12, 0)
    more:SetText("More professions later.")
    local div = W.Divider(nav)
    div:SetPoint("TOPLEFT", 10, -96)
    div:SetPoint("TOPRIGHT", -10, -96)
    self.navFav = NavButton(nav, "Favorites", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    self.navFav:SetPoint("TOPLEFT", 4, -104)
    self.navFav:SetPoint("RIGHT", -4, 0)
    self.navFav:SetScript("OnClick", function() Main:SetView("favorites") end)
    local foot = T.Text(nav, 10, T.c.muted, T.font.body)
    foot:SetPoint("BOTTOMLEFT", 12, 12)
    foot:SetWidth(NAV_W - 24)
    foot:SetHeight(110)
    foot:SetJustifyV("BOTTOM")
    foot:SetSpacing(2)
    foot:SetText("Learned recipes come from the game's spell list and your profession window. "
        .. "Open your Leatherworking window once to bring them up to date.\n\nData: " .. (ns.DATA_DATE or "?"))

    -- views
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 12, 0)
    content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    self.content = content
    ns.RecipesView:Create(content)
    ns.FavoritesView:Create(content)
    ns.FavoritesView:Hide()
    self:CreateSettings()
    self.view = "recipes"
end

function Main:SetView(view)
    self.view = view
    self.navRecipes:SetOn(view == "recipes")
    self.navFav:SetOn(view == "favorites")
    if view == "favorites" then
        ns.RecipesView:Hide()
        ns.FavoritesView:Show()
    else
        ns.FavoritesView:Hide()
        ns.RecipesView:Show()
    end
end

function Main:UpdateHeader()
    if not self.frame then return end
    local known, total = R.Progress()
    self.progress:SetText(known .. " of " .. total .. " " .. R.PROFESSION .. " recipes learned"
        .. (R.MySkill() and ("  ·  skill " .. R.MySkill()) or ""))
    self.navRecipes.count:SetText(known .. "/" .. total)
    self.navFav.count:SetText(R.FavoriteCount())
end

-- Settings ------------------------------------------------------------------------------------------------------------

function Main:CreateSettings()
    local p = T.Popover(self.frame, 260)
    p:SetPoint("TOPRIGHT", self.settingsBtn, "BOTTOMRIGHT", 0, -6)
    local label = W.Label(p, "WINDOW SCALE")
    label:SetPoint("TOPLEFT", 14, -14)
    local value = T.Text(p, 10, T.c.light, T.font.bold)
    value:SetPoint("TOPRIGHT", -14, -13)
    local slider = T.Slider(p, 232, 0.6, 1.4, 0.05)
    slider:SetPoint("TOPLEFT", 14, -34)
    local function Show(v) value:SetText(math.floor(v * 100 + 0.5) .. "%") end
    slider.onChange = Show
    slider.onRelease = function(v)
        ns.db.scale = v
        Main:ApplyScale()
    end
    local reset = T.SmallButton(p, 70, "100%", "secondary")
    reset:SetPoint("TOPLEFT", 14, -58)
    reset:SetScript("OnClick", function()
        slider:SetValue(1)
        ns.db.scale = 1
        Main:ApplyScale()
    end)
    local note = T.Text(p, 10, T.c.muted, T.font.body)
    note:SetPoint("LEFT", reset, "RIGHT", 10, 0)
    note:SetPoint("RIGHT", -14, 0)
    note:SetText("Drag, or use the mouse wheel.")
    p:SetHeight(96)
    p:SetScript("OnShow", function()
        slider:SetValue(ns.db.scale or 1)
        Show(ns.db.scale or 1)
    end)
    self.settings = p
end

-- Scales the window, keeping its centre where it is.
function Main:ApplyScale()
    local f = self.frame
    if not f then return end
    local old = f:GetScale()
    local new = ns.db.scale or 1
    local x, y = f:GetCenter()
    f:SetScale(new)
    if x and y then
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * old / new, y * old / new)
    end
end

function Main:ToggleSettings()
    T.Shown(self.settings, not self.settings:IsShown())
end

-- Open / close ----------------------------------------------------------------------------------------------------------

function Main:Show(view)
    self:Create()
    self.frame:Show()
    self:SetView(view or self.view or "recipes")
end

function Main:Toggle()
    if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Show() end
end

-- Opens the Recipes view on a recipe (from the favorites tree).
function Main:ShowRecipe(r)
    self:Show("recipes")
    ns.RecipesView:Select(r, true)
end
