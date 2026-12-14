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

local monitor, warned
local elapsed = 0

local function onUpdate(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.5 then return end
    elapsed = 0
    local channel = addon.channels.route()
    if not channel or channel == "LOCAL" then return end
    local spell = HoldThePullDB.heal
    local known = C_SpellBook.IsSpellKnown(spell)
    if isSecret(known) or known ~= true then return end
    local ok, usable, insufficient = pcall(C_Spell.IsSpellUsable, spell)
    if not ok or isSecret(usable) or isSecret(insufficient) then return end
    if usable == true and insufficient == false then
        warned = false
    elseif usable == false and insufficient == true and not warned then
        -- A blocked send still consumes this warning. Never replay it when chat opens.
        warned = true
        addon.comms.outOfMana(channel)
    end
end

local function updateMonitor()
    local db = HoldThePullDB
    local active = db.enabled and db.announceOutOfMana and addon.isPositiveInteger(db.heal)
    if active and not monitor then monitor = CreateFrame("Frame") end
    if monitor then
        elapsed = 0
        monitor:SetScript("OnUpdate", active and onUpdate or nil)
    end
end

addon.power = {
    resource = resource,
    updateMonitor = updateMonitor,
}
