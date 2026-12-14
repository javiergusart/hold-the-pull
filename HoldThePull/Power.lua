local _, addon = ...
local isSecret = addon.isSecret

local function readResource(kind)
    if kind == "drink" then
        local mana = Enum and Enum.PowerType and Enum.PowerType.Mana
        if mana == nil or not UnitPowerMax then return end
        local maximum = UnitPowerMax("player", mana)
        if not isSecret(maximum) and maximum == 0 then return nil, nil, true end
        return
    end
    if not UnitHealth or not UnitHealthMax then return end
    local current, maximum = UnitHealth("player", false), UnitHealthMax("player")
    if not isSecret(current) and type(current) == "number" and not isSecret(maximum) and type(maximum) == "number"
        and current >= 0 and maximum > 0 and current <= maximum and maximum < math.huge then
        return current, maximum
    end
end

local function resource(kind)
    local ok, current, maximum, noManaPool = pcall(readResource, kind)
    if ok then return current, maximum, noManaPool end
end

local healerClasses = { PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true }
local eligible, watched, monitor, warned
local elapsed = 0

local function canWatch()
    return eligible == true
end

local function resolveHeal()
    local db = HoldThePullDB
    if not eligible or not db.enabled or not db.announceOutOfMana or db.heal == 0 then return end
    -- Forever's deprecated IsPlayerSpell wrapper is optional.
    local knows = IsPlayerSpell or C_SpellBook.IsSpellKnown
    for _, id in ipairs(addon.spellRanks[db.heal] or { db.heal }) do
        local known = knows(id)
        if not isSecret(known) and known == true then return id end
    end
end

local function checkMana(channel)
    if not watched or not channel or channel == "LOCAL" then return end
    local ok, usable, insufficient = pcall(C_Spell.IsSpellUsable, watched)
    if not ok or isSecret(usable) or isSecret(insufficient) then return end
    if usable == true and insufficient == false then
        warned = false
    elseif usable == false and insufficient == true then
        if not warned then warned = addon.comms.outOfMana(channel) end
        -- A continuing shortage also takes priority after the warning has gone out.
        return true
    end
end

local function onUpdate(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.5 then return end
    elapsed = 0
    checkMana(addon.channels.route())
end

local function updateMonitor()
    local spell = resolveHeal()
    if spell == watched then return end
    watched = spell
    if watched and not monitor then monitor = CreateFrame("Frame") end
    if monitor then
        elapsed = 0
        monitor:SetScript("OnUpdate", watched and onUpdate or nil)
    end
end

local function login(frame)
    local _, class = UnitClass("player")
    if isSecret(class) then return end
    eligible = healerClasses[class]
    if not eligible then return end
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:RegisterEvent("LEARNED_SPELL_IN_SKILL_LINE")
    addon.registerOptionalEvent(frame, "LEARNED_SPELL_IN_TAB")
    updateMonitor()
end

addon.power = {
    resource = resource,
    login = login,
    canWatch = canWatch,
    checkMana = checkMana,
    updateMonitor = updateMonitor,
}
