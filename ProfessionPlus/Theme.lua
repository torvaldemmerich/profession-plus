-- Theme: palette, fonts and widget factories. Look: "Arcane" (thin accent frames, top-lit gradient panels, embossed
-- buttons, Cinzel for titles and main actions) in the "Night Mint" palette (neutral near-black, one mint accent).
local _, ns = ...
local T = {}
ns.Theme = T

local function hex(h, a)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a }
end

local function lighten(c, f)
    return { c[1] + (1 - c[1]) * f, c[2] + (1 - c[2]) * f, c[3] + (1 - c[3]) * f }
end

local function darken(c, f)
    return { c[1] * (1 - f), c[2] * (1 - f), c[3] * (1 - f) }
end

-- a mixed with b by f (0 = a, 1 = b); keeps colours solid where translucency is not wanted
local function mix(a, b, f)
    return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
end
T.lighten, T.darken, T.mix = lighten, darken, mix

local ACCENT = hex("0cd29d")     -- mint
local SURFACE = hex("19191b")
T.c = {
    -- surfaces (neutral, no tint, so the accent stands out)
    window   = hex("111111"),
    surface  = SURFACE,
    card     = hex("242427"),
    deep     = hex("0c0c0d"),
    -- frames: the accent, faint (a 4th value is the alpha)
    border   = hex("0cd29d", 0.20),
    border2  = hex("0cd29d", 0.38),
    -- text
    text     = hex("f3f4f5"),
    light    = hex("c7cacd"),
    muted    = hex("8c9197"),
    bright   = hex("ffffff"),
    -- accent
    accent   = ACCENT,
    accentHi = hex("35eebb"),
    accentDeep = hex("08a67b"),
    selection = mix(SURFACE, ACCENT, 0.16),
    onAccent = { 0.016, 0.07, 0.05 }, -- dark text on a mint fill
    -- talent node states: learned = mint, can learn = soft blue + pulsing glow, staged add = gold, staged remove = red
    learned  = ACCENT, learnedBg = mix(SURFACE, ACCENT, 0.14),
    available = hex("c7cacd"), availableBg = hex("1e1e21"),
    learnable = hex("8ab8ff"), -- ring and glow of a talent that can take a point now
    added    = hex("ffcf5c"), addedBg = mix(SURFACE, hex("ffcf5c"), 0.14),
    removed  = hex("ff5c6c"), removedBg = mix(SURFACE, hex("ff5c6c"), 0.14),
    locked   = hex("2a2a2e"), lockedFg = hex("5d6167"),
    -- misc
    line     = hex("2a2a2e"),
    lineOn   = hex("08a67b"),
    gate     = hex("ff9f5c"),
    rune     = hex("ffcf5c"),
    danger   = hex("ff5c6c"), dangerBg = mix(SURFACE, hex("ff5c6c"), 0.12), dangerBorder = hex("ff5c6c", 0.45),
    good     = hex("35eebb"),
}

-- Role aliases used across the UI.
T.c.bg = T.c.window
T.c.dark = T.c.deep
T.c.gold = T.c.accent
T.c.goldBg = T.c.selection
T.c.goldText = T.c.accentHi
T.c.green = T.c.available
T.c.blue = T.c.added
T.c.orange = T.c.gate

-- Cinzel for titles, Inter for everything else (both SIL OFL, licenses in Fonts\).
local FONT_DIR = "Interface\\AddOns\\ProfessionPlus\\Fonts\\"
T.font = {
    head = FONT_DIR .. "Cinzel-Bold.ttf",
    body = FONT_DIR .. "Inter-Regular.ttf",
    bold = FONT_DIR .. "Inter-SemiBold.ttf",
}
local FALLBACK = {
    [T.font.head] = "Fonts\\FRIZQT__.TTF",
    [T.font.body] = "Fonts\\ARIALN.TTF",
    [T.font.bold] = "Fonts\\ARIALN.TTF",
}

-- SetFont returns nil when the file cannot be loaded; fall back to a game font then.
function T.SetFont(region, font, size, flags)
    if not region:SetFont(font, size, flags) then
        region:SetFont(FALLBACK[font] or "Fonts\\FRIZQT__.TTF", size, flags)
    end
end

T.size = {
    node = 38,
    step = 52,
    half = 18,
    choice = 34,     -- each side of a side-by-side choice
    choiceGap = 16,  -- room for the "or" pill between them
    railGap = 26,
}

T.WHITE = "Interface\\Buttons\\WHITE8X8"

-- Crisp 1px / 2px frames. "round" (the name is kept for the callers) is the Arcane panel: a thin accent frame and a
-- top-lit vertical gradient over the fill.
local SQUARE1 = { bgFile = T.WHITE, edgeFile = T.WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
local SQUARE2 = { bgFile = T.WHITE, edgeFile = T.WHITE, edgeSize = 2, insets = { left = 2, right = 2, top = 2, bottom = 2 } }

local function Gradient(frame)
    local g = frame.panelGradient
    if not g then
        g = frame:CreateTexture(nil, "BACKGROUND")
        g:SetPoint("TOPLEFT", 1, -1)
        g:SetPoint("BOTTOMRIGHT", -1, 1)
        g:SetTexture(T.WHITE)
        frame.panelGradient = g
        local hl = frame:CreateTexture(nil, "BORDER") -- a hairline of light along the top edge
        hl:SetPoint("TOPLEFT", 1, -1)
        hl:SetPoint("TOPRIGHT", -1, -1)
        hl:SetHeight(1)
        hl:SetTexture(1, 1, 1, 0.05)
        frame.panelHighlight = hl
    end
    return g
end

-- kind: nil/1 = 1px frame, 2 = 2px frame, "round" = Arcane panel (frame + gradient). Colours may carry an alpha.
function T.Paint(frame, bg, border, kind)
    local panel = kind == "round"
    local backdrop = ((kind == 2 or kind == true) and SQUARE2) or SQUARE1
    if frame.backdropKind ~= backdrop then
        frame:SetBackdrop(backdrop)
        frame.backdropKind = backdrop
    end
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    local b = border or bg
    frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
    if panel and not frame.sheen then
        local top, a = lighten(bg, 0.05), bg[4] or 1 -- keep a translucent fill translucent
        Gradient(frame):SetGradientAlpha("VERTICAL", bg[1], bg[2], bg[3], a, top[1], top[2], top[3], a)
        frame.panelGradient:Show()
        frame.panelHighlight:Show()
    elseif frame.panelGradient then
        frame.panelGradient:Hide()
        frame.panelHighlight:Hide()
    end
end

function T.Panel(parent, bg, border, kind)
    local f = CreateFrame("Frame", nil, parent)
    T.Paint(f, bg or T.c.surface, border or T.c.border, kind or "round")
    return f
end

function T.Text(parent, size, color, font, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    T.SetFont(fs, font or T.font.body, size or 13)
    local col = color or T.c.text
    fs:SetTextColor(col[1], col[2], col[3])
    fs:SetJustifyH("LEFT")
    return fs
end

function T.SetTextColor(fs, color)
    fs:SetTextColor(color[1], color[2], color[3])
end

function T.Shown(region, shown)
    if shown then region:Show() else region:Hide() end
end

function T.Rect(parent, color, layer)
    local tex = parent:CreateTexture(nil, layer or "ARTWORK")
    tex:SetTexture(color[1], color[2], color[3], color[4] or 1)
    return tex
end

-- Vertical sheen inside a rounded frame: lighter at the top, base colour at the bottom.
function T.Sheen(frame)
    local tex = frame:CreateTexture(nil, "BORDER")
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
    tex:SetTexture(T.WHITE)
    frame.sheen = tex
    return tex
end

-- base at the bottom; top is a colour or an amount to lighten base by.
function T.SetSheen(frame, base, top)
    if type(top) ~= "table" then top = lighten(base, top or 0.10) end
    frame.sheen:SetGradientAlpha("VERTICAL", base[1], base[2], base[3], 1, top[1], top[2], top[3], 1)
end

-- Buttons ---------------------------------------------------------------------
-- primary: embossed mint (gradient, dark edge, dark Cinzel label). accent: mint-tinted. secondary: neutral raised.
-- danger: red tint. Each style: bottom / top gradient colours, border, label colour, hover border.
local BLACK_EDGE = { 0, 0, 0, 0.6 }
local STYLES = {
    primary   = { bg = "accent", top = "accentHi", border = BLACK_EDGE, fg = { 0.016, 0.07, 0.05 }, hover = "bright", font = "head" },
    accent    = { bg = "selection", border = "border2", fg = "text", hover = "accent" },
    secondary = { bg = "surface", top = "card", border = "border", fg = "text", hover = "border2" },
    danger    = { bg = "dangerBg", border = "dangerBorder", fg = "danger", hover = "danger" },
}

local function Color(v) return type(v) == "table" and v or T.c[v] end

local function IsEnabled(button)
    local e = button:IsEnabled()
    return e == 1 or e == true
end

local function ButtonPaint(button)
    local style = STYLES[button.style] or STYLES.secondary
    local enabled = IsEnabled(button)
    local base, top, border, fg = Color(style.bg), Color(style.top) or nil, Color(style.border), Color(style.fg)
    if not enabled then
        base, top, border, fg = T.c.surface, nil, T.c.border, T.c.lockedFg
    elseif button.pressed then
        base, top = darken(base, 0.15), nil
    elseif button.hover then
        base = lighten(base, 0.06)
        top = top and lighten(top, 0.06)
        border = Color(style.hover)
    end
    T.Paint(button, base, border, 1)
    T.SetSheen(button, base, top or (enabled and 0.10 or 0.02))
    local font = button.font or style.font -- button.font: a per-button override ("head" = Cinzel)
    if button.styleFont ~= font then
        button.styleFont = font
        T.SetFont(button.label, font == "head" and T.font.head or T.font.bold, button.labelSize or 12)
    end
    button.label:SetTextColor(fg[1], fg[2], fg[3])
    if button.arrow then
        button.arrow:SetVertexColor(fg[1], fg[2], fg[3])
    end
    button.label:ClearAllPoints()
    local dx = button.arrow and -7 or 0
    if button.pressed and enabled then
        button.label:SetPoint("CENTER", dx + 1, -1)
    else
        button.label:SetPoint("CENTER", dx, 0)
    end
end

function T.Button(parent, width, height, label, style)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    b.style = style or "secondary"
    T.Sheen(b)
    b.label = T.Text(b, 12, nil, T.font.bold)
    b.label:SetText(label)
    b.Repaint = ButtonPaint
    b:SetScript("OnEnter", function(self)
        self.hover = true
        ButtonPaint(self)
        if self.tooltipTitle then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(self.tooltipTitle, 1, 1, 1)
            if self.tooltipText then
                GameTooltip:AddLine(self.tooltipText, nil, nil, nil, true)
            end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.hover, self.pressed = false, false
        ButtonPaint(self)
        GameTooltip:Hide()
    end)
    b:SetScript("OnMouseDown", function(self) self.pressed = true ButtonPaint(self) end)
    b:SetScript("OnMouseUp", function(self) self.pressed = false ButtonPaint(self) end)
    b:SetScript("OnEnable", ButtonPaint)
    b:SetScript("OnDisable", ButtonPaint)
    ButtonPaint(b)
    return b
end

-- A small down-chevron on the right side of a button (for drop-down style buttons).
function T.AddArrow(button)
    local arrow = button:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", -10, 0)
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    -- the texture points right; rotate it 90 degrees clockwise so it points down
    arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
    button.arrow = arrow
    ButtonPaint(button)
end

function T.SetButtonEnabled(button, enabled)
    if enabled then button:Enable() else button:Disable() end
    ButtonPaint(button)
end

-- A small flat button for rows inside menus (Armory, Import, rename).
function T.SmallButton(parent, width, label, style)
    local b = T.Button(parent, width, 24, label, style)
    b.labelSize, b.styleFont = 10, nil
    b:Repaint()
    return b
end

-- Drop-down panel shown under a button. Closed by its button, by opening another one or when the window hides.
function T.Popover(parent, width)
    local p = CreateFrame("Frame", nil, parent)
    p:SetWidth(width)
    p:SetFrameStrata("DIALOG")
    p:SetToplevel(true)
    p:EnableMouse(true)
    T.Paint(p, T.c.card, T.c.border2, "round")
    p:Hide()
    return p
end

-- SetBackdropBorderColor with a theme colour (keeps its alpha; the frame colours are translucent).
function T.SetBorder(frame, c)
    frame:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1)
end

-- Single-line text field with a placeholder.
function T.EditBox(parent, width, height, placeholder)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(width, height)
    e:SetAutoFocus(false)
    e:SetTextInsets(10, 10, 0, 0)
    T.SetFont(e, T.font.body, 12)
    e:SetTextColor(T.c.text[1], T.c.text[2], T.c.text[3])
    T.Paint(e, T.c.deep, T.c.border, 1) -- inset field: darker than the panel
    e.placeholder = T.Text(e, 12, T.c.muted, T.font.body)
    e.placeholder:SetPoint("LEFT", 10, 0)
    e.placeholder:SetText(placeholder or "")
    local function UpdatePlaceholder(self)
        T.Shown(self.placeholder, self:GetText() == "" and not self.hasFocus)
    end
    e:SetScript("OnEditFocusGained", function(self)
        self.hasFocus = true
        UpdatePlaceholder(self)
        self:SetBackdropBorderColor(T.c.accent[1], T.c.accent[2], T.c.accent[3], 1)
    end)
    e:SetScript("OnEditFocusLost", function(self)
        self.hasFocus = false
        UpdatePlaceholder(self)
        T.SetBorder(self, self.highlightBorder or T.c.border)
    end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e.UpdatePlaceholder = UpdatePlaceholder

    -- An "x" at the end clears the text (shown while there is text). A small watcher shows it, so callers can
    -- set their own OnTextChanged freely. Clearing goes through OnTextChanged like typing; focus is left as it is.
    e:SetTextInsets(10, 28, 0, 0)
    local clear = CreateFrame("Button", nil, e)
    clear:SetSize(22, 22)
    clear:SetPoint("RIGHT", -4, 0)
    clear.text = T.Text(clear, 13, T.c.muted, T.font.bold)
    clear.text:SetPoint("CENTER", 0, 1)
    clear.text:SetText("x")
    clear:SetScript("OnEnter", function(b)
        T.SetTextColor(b.text, T.c.bright)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText("Clear", 1, 1, 1)
        GameTooltip:Show()
    end)
    clear:SetScript("OnLeave", function(b)
        T.SetTextColor(b.text, T.c.muted)
        GameTooltip:Hide()
    end)
    clear:SetScript("OnClick", function()
        e:SetText("")
        UpdatePlaceholder(e)
    end)
    clear:Hide()
    local watcher = CreateFrame("Frame", nil, e)
    watcher:SetScript("OnUpdate", function()
        local has = e:GetText() ~= ""
        if has ~= clear:IsShown() then T.Shown(clear, has) end
    end)
    e.clearButton = clear
    return e
end

-- Pill-shaped toggle (filter chips). chip:SetOn(bool); chip.label; optional chip.count text.
local function ChipPaint(chip)
    local on, c = chip.on, T.c
    local accent = chip.accent or c.accent
    local bg = on and c.selection or (chip.hover and c.card or c.surface)
    local border = on and accent or (chip.hover and c.border2 or c.border)
    T.Paint(chip, bg, border, 1)
    T.SetTextColor(chip.label, on and c.bright or (chip.fg or c.light))
end

function T.Chip(parent, text, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(height or 26)
    b.label = T.Text(b, 11, T.c.light, T.font.bold)
    b.label:SetPoint("LEFT", 11, 0)
    b.count = T.Text(b, 10, T.c.muted, T.font.body)
    b.count:SetPoint("LEFT", b.label, "RIGHT", 5, 0)
    b.SetOn = function(self, on)
        self.on = on and true or false
        ChipPaint(self)
    end
    b.SetText2 = function(self, label, count)
        self.label:SetText(label)
        self.count:SetText(count or "")
        local w = self.label:GetStringWidth() + 22 + (count and count ~= "" and (self.count:GetStringWidth() + 5) or 0)
        self:SetWidth(w)
    end
    b:SetScript("OnEnter", function(self)
        self.hover = true
        ChipPaint(self)
        if self.tooltipTitle then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(self.tooltipTitle, 1, 1, 1)
            if self.tooltipText then GameTooltip:AddLine(self.tooltipText, nil, nil, nil, true) end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.hover = false
        ChipPaint(self)
        GameTooltip:Hide()
    end)
    b:SetText2(text or "")
    b:SetOn(false)
    return b
end

-- Small checkbox with a label. box:SetChecked(bool); box.onChange(checked).
-- A horizontal slider: inset track, mint fill up to a mint thumb. onRelease(value) runs when a drag ends
-- (and on each mouse-wheel step); onChange(value) runs while it moves.
function T.Slider(parent, width, minValue, maxValue, step)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width, 14)
    s:SetMinMaxValues(minValue, maxValue)
    s:SetValueStep(step)
    local track = T.Panel(s, T.c.deep, T.c.border2, 1)
    track:SetHeight(6)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)
    track:SetFrameLevel(s:GetFrameLevel())
    s:SetThumbTexture(T.WHITE)
    local thumb = s:GetThumbTexture()
    thumb:SetVertexColor(T.c.accentHi[1], T.c.accentHi[2], T.c.accentHi[3])
    thumb:SetSize(8, 14)
    s.fill = T.Rect(track, T.c.accentDeep, "ARTWORK")
    s.fill:SetPoint("TOPLEFT", 1, -1)
    s.fill:SetPoint("BOTTOMLEFT", 1, 1)
    local function Snap(v) return math.floor(v / step + 0.5) * step end
    local function UpdateFill()
        local lo, hi = s:GetMinMaxValues()
        s.fill:SetWidth(math.max(1, (width - 2) * (s:GetValue() - lo) / (hi - lo)))
    end
    s:SetScript("OnValueChanged", function(self, v)
        UpdateFill()
        if self.onChange then self.onChange(Snap(v)) end
    end)
    s:SetScript("OnMouseUp", function(self)
        if self.onRelease then self.onRelease(Snap(self:GetValue())) end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        local lo, hi = self:GetMinMaxValues()
        local v = math.max(lo, math.min(hi, Snap(self:GetValue()) + delta * step))
        self:SetValue(v)
        if self.onRelease then self.onRelease(v) end
    end)
    UpdateFill()
    return s
end

function T.Check(parent, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    b.box = T.Panel(b, T.c.deep, T.c.border2, 1)
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 0, 0)
    b.mark = T.Rect(b.box, T.c.accent, "OVERLAY")
    b.mark:SetPoint("TOPLEFT", 3, -3)
    b.mark:SetPoint("BOTTOMRIGHT", -3, 3)
    b.label = T.Text(b, 10, T.c.light, T.font.body)
    b.label:SetPoint("LEFT", b.box, "RIGHT", 6, 0)
    b.label:SetText(text or "")
    b:SetWidth(b.label:GetStringWidth() + 22)
    b.SetChecked = function(self, on)
        self.checked = on and true or false
        T.Shown(self.mark, self.checked)
    end
    b:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if self.onChange then self.onChange(self.checked) end
    end)
    b:SetChecked(false)
    return b
end
