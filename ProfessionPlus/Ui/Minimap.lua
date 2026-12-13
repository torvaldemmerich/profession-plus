-- Minimap button: click opens the window, drag moves it around the minimap edge (the angle is saved).
local _, ns = ...
local T = ns.Theme
local Button = {}
ns.MinimapButton = Button

local RADIUS = 80
local ICON = "Interface\\Icons\\Trade_LeatherWorking"

local function Place(b, angle)
    local r = math.rad(angle)
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(r) * RADIUS, math.sin(r) * RADIUS)
end

function Button:Create()
    if self.frame then return end
    local b = CreateFrame("Button", "ProfessionPlusMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:SetScript("OnClick", function() ns.Main:Toggle() end)
    b:SetScript("OnDragStart", function(btn)
        btn:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            local angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            ns.db.minimapAngle = angle
            Place(btn, angle)
        end)
    end)
    b:SetScript("OnDragStop", function(btn) btn:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
        GameTooltip:SetText("Profession Plus", 1, 1, 1)
        local c = T.c.light
        GameTooltip:AddLine("Click: every Leatherworking recipe and its source", c[1], c[2], c[3])
        GameTooltip:AddLine("Drag: move this button", c[1], c[2], c[3])
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.frame = b
    self:Update()
end

function Button:Update()
    if not self.frame then return end
    Place(self.frame, ns.db.minimapAngle or 200)
    self.frame:Show()
end

ns.On("PLAYER_LOGIN", function() Button:Create() end)
