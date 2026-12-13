std = "lua51"
max_line_length = 140
-- Globals this addon defines (WoW requires these names).
globals = {
    "ProfessionPlusDB", "ProfessionPlusCharDB", "SlashCmdList", "SLASH_PROFESSIONPLUS1", "SLASH_PROFESSIONPLUS2",
    "UISpecialFrames",
}
-- WoW 3.3.5 client globals we read.
read_globals = {
    "geterrorhandler", "CreateFrame", "UIParent", "Minimap", "GameTooltip", "DEFAULT_CHAT_FRAME",
    "IsSpellKnown", "GetItemCount", "GetCursorPosition", "IsShiftKeyDown", "ChatEdit_InsertLink",
    "GetTradeSkillLine", "GetNumTradeSkills", "GetTradeSkillRecipeLink", "GetNumSkillLines", "GetSkillLineInfo",
    "strlower", "strtrim", "tinsert", "wipe",
}
files["tests/*.lua"] = { ignore = { "1", "212" } }
files["ProfessionPlus/Theme.lua"] = { ignore = { "211", "212" } }
files["ProfessionPlus/Data.lua"] = { max_line_length = false }
