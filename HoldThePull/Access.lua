local _, addon = ...
local strings = addon.strings
local L = strings.enUS
local pendingOpen, pendingPreview, pendingToggle

local function inCombat()
    local combat = InCombatLockdown and InCombatLockdown()
    return addon.isSecret(combat) or not not combat
end

local function openOptions()
    if inCombat() then
        pendingOpen = true
    elseif addon.settings.category then
        Settings.OpenToCategory(addon.settings.category:GetID())
    end
end

local function preview()
    if inCombat() then
        pendingPreview = true
        return
    end
    local renderer = RaidWarningUtil and RaidWarningUtil.AddMessage
    if not renderer then return end
    local name = addon.channels.displayName("player") or L.fallbackPlayer
    addon.banner.show(strings.warningMessage(name))
end

local function toggle()
    if inCombat() then
        pendingToggle = not pendingToggle
        return
    end
    local enabled = not HoldThePullDB.enabled
    addon.settings.set("enabled", enabled)
    strings.localMessage(enabled and L.enabled or L.disabled)
end

local function afterCombat()
    local open, test, flip = pendingOpen, pendingPreview, pendingToggle
    pendingOpen, pendingPreview, pendingToggle = nil, nil, nil
    if flip then toggle() end
    if open then openOptions() end
    if test then preview() end
end

local function slashCommand(input)
    local command = input:match("^%s*(.-)%s*$"):lower()
    if command == "" then
        openOptions()
    elseif command == "test" then
        preview()
    elseif command == "toggle" then
        toggle()
    elseif command == "whatsnew" then
        addon.whatsNew.show(true)
    else
        strings.localMessage(L.slashHelp)
    end
end

addon.access = {
    inCombat = inCombat,
    openOptions = openOptions,
    preview = preview,
    toggle = toggle,
    afterCombat = afterCombat,
    slashCommand = slashCommand,
}
