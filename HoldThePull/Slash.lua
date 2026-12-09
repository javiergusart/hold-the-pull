local _, addon = ...
local strings, access = addon.strings, addon.access

local function slashCommand(input)
    local command = (input:match("^%s*(.-)%s*$") or ""):lower()
    if command == "" then
        access.openOptions()
    elseif command == "test" then
        access.preview()
    elseif command == "toggle" then
        access.toggle()
    elseif command == "whatsnew" then
        addon.whatsNew.show(true)
    else
        strings.localMessage(strings.enUS.slashHelp)
    end
end

local function register()
    SLASH_HTP1 = "/htp"
    SLASH_HTP2 = "/holdthepull"
    SlashCmdList.HTP = slashCommand
end

addon.slash = { register = register }
