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
        local name = addon.channels.displayName("player") or L.fallbackPlayer
        addon.banner.show(strings.warningMessage(name), HoldThePullDB.ownBannerSound)
    end,
    marks = function() addon.partyMarks.toggle() end,
    whatsnew = function() addon.whatsNew.show() end,
    toggle = function()
        local enabled = not HoldThePullDB.enabled
        addon.settings.set("enabled", enabled)
        strings.localMessage(enabled and L.enabled or L.disabled)
    end,
}

local function run(command)
    local action = commands[command]
    if not action then
        strings.localMessage(L.slashHelp)
    elseif command ~= "whatsnew" and command ~= "marks" and inCombat() then
        pending = pending or {}
        pending[command] = command ~= "toggle" or not pending[command]
    else
        action()
    end
end

local replayOrder = { "toggle", "", "test" }
local function afterCombat()
    local queued = pending
    pending = nil
    if queued then
        for _, command in ipairs(replayOrder) do
            if queued[command] then run(command) end
        end
    end
end

addon.access = {
    inCombat = inCombat,
    openOptions = function() run("") end,
    preview = function() run("test") end,
    toggle = function() run("toggle") end,
    afterCombat = afterCombat,
    slashCommand = function(input) run(input:match("^%s*(.-)%s*$"):lower()) end,
}
