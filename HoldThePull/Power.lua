local _, addon = ...
local isSecret = addon.isSecret

local manaClasses = {
    PALADIN = true, HUNTER = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true,
}
local eligible

local function canWatch()
    return eligible == true
end

local function shortSpell()
    local db = HoldThePullDB
    if not eligible or not db.enabled or not db.announceOutOfMana then return end
    -- The mana error alone qualifies for Any Spell. A legacy choice still needs its book entry.
    if db.watchedSpell == "" and not db.heal then return true end
    local watched = addon.spellBook.id(db.watchedSpell)
    if not watched then return end
    local ok, usable, insufficient = pcall(C_Spell.IsSpellUsable, watched)
    if not ok or isSecret(usable) or isSecret(insufficient) then return end
    if usable == false and insufficient == true then return watched end
end

local function login(frame)
    local _, class = UnitClass("player")
    if isSecret(class) then return end
    eligible = manaClasses[class]
    if not eligible then return end
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:RegisterEvent("SPELL_TEXT_UPDATE")
    addon.spellBook.scan()
end

addon.power = {
    login = login,
    canWatch = canWatch,
    shortSpell = shortSpell,
}
