-- Profession Plus: every profession recipe on Conquest of Azeroth and where it comes from.
-- Core: saved settings, a small event bus and the slash command.
local addonName, ns = ...
ns.name = addonName
ns.version = "0.1.0"

local DEFAULTS = {
    minimapAngle = 200,   -- degrees around the minimap
    scale = 1,            -- window scale
    craftSelf = true,     -- Favorites: open crafted materials into what they are made of
}

local frame = CreateFrame("Frame")
local handlers = {}

-- ns.On(event, fn): game events and the addon's own (names starting "PP_").
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        if not event:find("^PP_") then frame:RegisterEvent(event) end
    end
    local list = handlers[event]
    list[#list + 1] = fn
end

function ns.Fire(event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], event, ...)
        if not ok then geterrorhandler()(err) end
    end
end

frame:SetScript("OnEvent", function(_, event, ...) ns.Fire(event, ...) end)

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff35eebbProfession Plus:|r " .. tostring(msg))
end

ns.On("ADDON_LOADED", function(_, name)
    if name ~= addonName then return end
    ProfessionPlusDB = ProfessionPlusDB or {}
    for k, v in pairs(DEFAULTS) do
        if ProfessionPlusDB[k] == nil then ProfessionPlusDB[k] = v end
    end
    ProfessionPlusCharDB = ProfessionPlusCharDB or {}
    local char = ProfessionPlusCharDB
    char.favorites = char.favorites or {} -- recipe spell id -> true
    char.known = char.known or {}         -- recipe spell id -> true, read from the profession window
    ns.db, ns.char = ProfessionPlusDB, ProfessionPlusCharDB
end)

SLASH_PROFESSIONPLUS1 = "/prof"
SLASH_PROFESSIONPLUS2 = "/profplus"
SlashCmdList.PROFESSIONPLUS = function(msg)
    local cmd = strlower(strtrim(msg or ""))
    if cmd == "" then
        ns.Main:Toggle()
    elseif cmd == "fav" or cmd == "favorites" then
        ns.Main:Show("favorites")
    else
        ns.Print("/prof - open or close the window")
        ns.Print("/prof fav - open your Favorites")
    end
end
