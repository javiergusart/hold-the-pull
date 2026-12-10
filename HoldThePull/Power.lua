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

local function productRemainder(value, factor, rounded)
    local fraction, exponent = math.frexp(value)
    local high = math.ldexp(math.floor(fraction * 2 ^ 26), exponent - 26)
    -- Each half multiplies exactly by the small integer factor.
    return (high * factor - rounded) + (value - high) * factor
end

local function allowsDrink(current, maximum)
    local limit = HoldThePullDB.manaPercent
    if isSecret(limit) or type(limit) ~= "number" or not (limit >= 0 and limit <= 100) then limit = 60 end
    if limit == 0 then return false end
    if current then
        local mana, cutoff = current * 100, maximum * limit
        if mana == math.huge and cutoff == math.huge then
            -- Scale by a power of two to keep both products finite.
            current, maximum = current / 128, maximum / 128
            mana, cutoff = current * 100, maximum * limit
        end
        local reached = mana >= cutoff
        if mana == cutoff and limit % 1 == 0 then
            reached = productRemainder(current, 100, mana) >= productRemainder(maximum, limit, cutoff)
        end
        if reached then return false end
    end
    if not HoldThePullDB.needMana then return true end

    local spell = HoldThePullDB.heal
    if isSecret(spell) or not ((type(spell) == "number" and spell > 0 and spell < math.huge and spell % 1 == 0)
        or (type(spell) == "string" and spell:find("%S"))) then return false end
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
