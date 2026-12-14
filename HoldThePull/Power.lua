local _, addon = ...
local isSecret = addon.isSecret

local classHeals = { PRIEST = 2061, DRUID = 5185, SHAMAN = 331, PALADIN = 635 }

local function defaultHeal()
    local _, class = UnitClass("player")
    if isSecret(class) then return end
    local spellId = classHeals[class]
    local getName = C_Spell and C_Spell.GetSpellName
    if not spellId or not getName then return end
    local ok, name = pcall(getName, spellId)
    if ok and not isSecret(name) and type(name) == "string" and name ~= "" then return name end
end

local function readResource(kind)
    local current, maximum
    if kind == "drink" then
        local mana = Enum and Enum.PowerType and Enum.PowerType.Mana
        if mana == nil or not UnitPower or not UnitPowerMax then return end
        current, maximum = UnitPower("player", mana), UnitPowerMax("player", mana)
        if not isSecret(maximum) and maximum == 0 then return nil, nil, true end
    else
        if not UnitHealth or not UnitHealthMax then return end
        current, maximum = UnitHealth("player", false), UnitHealthMax("player")
    end
    if not isSecret(current) and type(current) == "number" and not isSecret(maximum) and type(maximum) == "number"
        and current >= 0 and maximum > 0 and current <= maximum and maximum < math.huge then
        return current, maximum
    end
end

local function resource(kind)
    local ok, current, maximum, noManaPool = pcall(readResource, kind)
    if ok then return current, maximum, noManaPool end
end

local function allowsDrink()
    if not HoldThePullDB.needMana then return true end

    local spell = HoldThePullDB.heal
    if not (addon.isPositiveInteger(spell)
        or (not isSecret(spell) and type(spell) == "string" and spell:find("%S"))) then return false end
    local ask = C_Spell and C_Spell.IsSpellUsable
    if not ask then return false end
    local ok, _, insufficientPower = pcall(ask, spell)
    return ok and not isSecret(insufficientPower) and insufficientPower == true
end

addon.power = {
    defaultHeal = defaultHeal,
    resource = resource,
    allowsDrink = allowsDrink,
}
