local _, addon = ...
local isSecret = addon.isSecret
local spells = {}
local deferred, retryPending
local loginRetries = 3

local function costsMana(id)
    local costs = C_Spell.GetSpellPowerCost(id)
    if isSecret(costs) or type(costs) ~= "table" then return false end
    for _, entry in ipairs(costs) do
        if not isSecret(entry) and not isSecret(entry.type) and entry.type == Enum.PowerType.Mana
            and not isSecret(entry.cost) and type(entry.cost) == "number" and entry.cost > 0 then
            return true
        end
    end
    return false
end

local function readBook(legacyID)
    local book, bank = C_SpellBook, Enum.SpellBookSpellBank.Player
    local found, legacyName, checkedCosts = {}
    for index = 1, book.GetNumSpellBookSkillLines() or 0 do
        local line = book.GetSpellBookSkillLineInfo(index)
        if line and type(line.itemIndexOffset) == "number" and type(line.numSpellBookItems) == "number" then
            for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                local item = book.GetSpellBookItemInfo(slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive
                    and addon.isPositiveInteger(item.spellID) and not isSecret(item.name)
                    and type(item.name) == "string" and item.name ~= "" then
                    -- The old picker could save a rank below the one we watch now.
                    if item.spellID == legacyID then legacyName = item.name end
                    if not found[item.name] and book.IsSpellBookItemLowRank(slot, bank) == false then
                        checkedCosts = true
                        local ok, mana = pcall(costsMana, item.spellID)
                        if ok and mana then found[item.name] = item.spellID end
                    end
                end
            end
        end
    end
    return found, legacyName, checkedCosts
end

local function scan()
    if not addon.power.canWatch() then return end
    deferred = addon.access.inCombat()
    if deferred then return end

    local legacyName, checkedCosts
    spells, legacyName, checkedCosts = readBook(HoldThePullDB.heal)
    if legacyName then addon.settings.set("watchedSpell", legacyName) end
    addon.power.updateMonitor()

    if next(spells) then
        loginRetries = 0
    elseif checkedCosts and loginRetries > 0 and not retryPending then
        loginRetries = loginRetries - 1
        retryPending = true
        C_Timer.After(2, function()
            retryPending = false
            if not next(spells) then scan() end
        end)
    end
end

local function names()
    local result = {}
    for name in pairs(spells) do result[#result + 1] = name end
    table.sort(result)
    return result
end

addon.spellBook = {
    scan = scan,
    afterCombat = function() if deferred then scan() end end,
    names = names,
    id = function(name) return spells[name] end,
}
