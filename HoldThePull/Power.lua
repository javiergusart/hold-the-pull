local _, addon = ...
local isSecret = addon.isSecret

local manaClasses = {
    PALADIN = true, HUNTER = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true,
}
-- A mana event rescans buffs during a meal, so listen to one event instead of three.
local manaEvents = { UNIT_POWER_UPDATE = true }
local eligible

local function canWatch()
    return eligible == true
end

local function shortSpell()
    local character = addon.character
    if not eligible or not character.enabled then return end
    if character.watchedSpell == "" then return true end
    local watched = addon.spellBook.id(character.watchedSpell)
    if not watched then return end
    local ok, usable, insufficient = pcall(C_Spell.IsSpellUsable, watched)
    if not ok or isSecret(usable) or isSecret(insufficient) then return end
    if usable == false and insufficient == true then return watched end
end

local function login(frame)
    local _, class = UnitClass("player")
    if isSecret(class) then return end
    eligible = manaClasses[class]
    if not eligible then return addon.settings.refreshSpells() end
    for event in pairs(manaEvents) do frame:RegisterUnitEvent(event, "player") end
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:RegisterEvent("SPELL_TEXT_UPDATE")
    addon.spellBook.scan()
end

addon.power = {
    login = login,
    manaEvents = manaEvents,
    canWatch = canWatch,
    shortSpell = shortSpell,
}
