local _, addon = ...
local strings = addon.strings
local L = strings.enUS
local pending

local function inCombat()
    local combat = InCombatLockdown and InCombatLockdown()
    return addon.isSecret(combat) or not not combat
end

local commands = {
    [""] = function()
        local category = addon.settings.category
        if category then Settings.OpenToCategory(category:GetID()) end
    end,
    test = function()
        if not (RaidWarningUtil and RaidWarningUtil.AddMessage) then return end
        addon.banner.show("Hold", "player")
    end,
    marks = function() addon.partyMarks.toggle() end,
    whatsnew = function() addon.whatsNew.show() end,
    toggle = function(deferMarks)
        local enabled = not addon.character.enabled
        addon.settings.set("enabled", enabled, deferMarks)
        strings.localMessage(enabled and L.enabled or L.disabled)
    end,
}

local function run(command)
    local action = commands[command]
    if not action then
        strings.localMessage(L.slashHelp)
        local name = HoldThePullDB.profiles[addon.character.profileID].name
        strings.localMessage(L.profileStatus:format(name, addon.character.enabled and L.running or L.paused))
    elseif command ~= "whatsnew" and command ~= "marks" and inCombat() then
        if command == "test" then return strings.localMessage(L.marksCombat) end
        pending = pending or {}
        pending[command] = command ~= "toggle" or not pending[command]
        if command == "toggle" then
            local notice = addon.character.enabled and L.pendingPause or L.pendingResume
            strings.localMessage(pending.toggle and notice or L.toggleCanceled)
        end
    else
        action()
    end
end

local function afterCombat()
    if not pending or inCombat() then return end
    local queued = pending
    pending = nil
    if queued.toggle then commands.toggle(true) end
    if queued[""] then commands[""]() end
    return queued.toggle
end

addon.access = {
    inCombat = inCombat,
    openOptions = function() run("") end,
    preview = function() run("test") end,
    toggle = function() run("toggle") end,
    afterCombat = afterCombat,
    slashCommand = function(input) run(input:match("^%s*(.-)%s*$"):lower()) end,
}
