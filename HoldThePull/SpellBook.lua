local _, addon = ...
local isSecret = addon.isSecret
local spells = {}
local watchedName, watchedID, sortedChoices
local deferred, retryPending
local loginRetries = 3

local function manaCost(id)
    local costs = C_Spell.GetSpellPowerCost(id)
    if isSecret(costs) or type(costs) ~= "table" then return false end
    for _, entry in ipairs(costs) do
        if not isSecret(entry) and not isSecret(entry.type) and entry.type == Enum.PowerType.Mana
            and not isSecret(entry.cost) and type(entry.cost) == "number" and entry.cost > 0 then
            return entry.cost
        end
    end
    return false
end

local function rankText(item)
    local text = item.subName
    if not isSecret(text) and type(text) == "string" and text ~= "" then return text end
end

local function readBook()
    local book, bank = C_SpellBook, Enum.SpellBookSpellBank.Player
    local found, checkedCosts = {}
    for index = 1, book.GetNumSpellBookSkillLines() or 0 do
        local line = book.GetSpellBookSkillLineInfo(index)
        if line and type(line.itemIndexOffset) == "number" and type(line.numSpellBookItems) == "number" then
            for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                local item = book.GetSpellBookItemInfo(slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive
                    and addon.isPositiveInteger(item.spellID) and not isSecret(item.name)
                    and type(item.name) == "string" and item.name ~= "" then
                    if not found[item.spellID] then
                        checkedCosts = true
                        local ok, mana = pcall(manaCost, item.spellID)
                        if ok and mana then
                            found[item.spellID] = {
                                name = item.name, rank = rankText(item), slot = slot, cost = mana,
                                highest = book.IsSpellBookItemLowRank(slot, bank) == false,
                            }
                        end
                    end
                end
            end
        end
    end
    return found, checkedCosts
end

local function scan()
    if not addon.power.canWatch() then return end
    deferred = addon.access.inCombat()
    if deferred and next(spells) then return end

    local checkedCosts
    spells, checkedCosts = readBook()
    watchedName, watchedID, sortedChoices = nil, nil, nil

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
    if not deferred then addon.settings.refreshSpells() end
end

local function textUpdated(id)
    local spell = spells[id]
    if not spell or spell.rank then return end
    if addon.access.inCombat() then
        deferred = true
        return
    end
    local item = C_SpellBook.GetSpellBookItemInfo(spell.slot, Enum.SpellBookSpellBank.Player)
    if item and item.spellID == id then
        spell.rank = rankText(item)
        if spell.rank then
            sortedChoices = nil
            addon.settings.refreshSpells()
        end
    end
end

-- The dropdown stores a name for Highest Rank or the exact spell ID as a string.
local function resolve(choice)
    local id = tonumber(choice)
    if id then return spells[id] and id end
    if watchedID and choice == watchedName then return watchedID end
    for spellID, spell in pairs(spells) do
        if spell.highest and spell.name == choice then
            watchedName, watchedID = choice, spellID
            return spellID
        end
    end
end

local function spellName(choice)
    local id = resolve(choice)
    return id and spells[id].name
end

local function lowMana()
    local maximum = UnitPowerMax("player", Enum.PowerType.Mana)
    if not addon.isPositiveInteger(maximum) then return false end
    local best, bestCost, bestID, low
    for id, spell in pairs(spells) do
        local cost = spell.cost
        -- Full Mana Forever uses 10% to 36% when looking for a spell near 30%.
        if cost >= maximum * 0.10 and cost <= maximum * 0.36 then
            local distance = math.abs(cost - maximum * 0.30)
            if not best or distance < best
                or (distance == best and (cost < bestCost or (cost == bestCost and id < bestID))) then
                local ok, usable, insufficient = pcall(C_Spell.IsSpellUsable, id)
                if ok and not isSecret(usable) and not isSecret(insufficient) and (usable or insufficient) then
                    best, bestCost, bestID, low = distance, cost, id, insufficient
                end
            end
        end
    end
    return low == true
end

local function choices()
    if sortedChoices then return sortedChoices end
    local result = {}
    for id, spell in pairs(spells) do
        if spell.highest then
            result[#result + 1] = { key = spell.name, name = spell.name, order = 0 }
        end
        if spell.rank then
            result[#result + 1] = {
                key = tostring(id), name = spell.name, rank = spell.rank,
                order = tonumber(spell.rank:match("%d+")) or math.huge,
            }
        end
    end
    table.sort(result, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.order < b.order
    end)
    sortedChoices = result
    return result
end

addon.spellBook = {
    scan = scan,
    afterCombat = function() if deferred then scan() end end,
    textUpdated = textUpdated,
    choices = choices,
    lowMana = lowMana,
    id = resolve,
    name = spellName,
}
