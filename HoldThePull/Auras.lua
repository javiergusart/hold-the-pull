local _, addon = ...
local isSecret, readableBoolean = addon.isSecret, addon.readableBoolean
local positiveInteger = addon.isPositiveInteger

local drink, food = "drink", "food"
local mealSpells = {
    [430] = drink, [431] = drink, [432] = drink, [1133] = drink, [1135] = drink, [1137] = drink,
    [22734] = drink, [24355] = drink, [25696] = drink, [26261] = drink, [26475] = drink, [29007] = drink,
    [25990] = drink, [468767] = drink, [1330734] = drink,
    [833] = drink, [18140] = drink, [23698] = drink, [29039] = drink,
    [25701] = drink, [25887] = drink, [26402] = drink, [26473] = drink, [1291782] = drink,
    [433] = food, [434] = food, [435] = food, [18233] = food,
    [1127] = food, [1129] = food, [1131] = food, [2639] = food, [5004] = food, [5007] = food,
    [6410] = food, [7737] = food, [10256] = food, [24005] = food, [24707] = food, [24869] = food,
    [25660] = food, [25695] = food, [26260] = food, [29008] = food, [29073] = food,
    [470362] = food, [470369] = food, [1225769] = food, [1225771] = food, [1225772] = food,
    [18124] = food, [21149] = food, [26030] = food, [26263] = food, [29038] = food, [29055] = food,
    [1269354] = food, [1312719] = food,
    [25700] = food, [25886] = food, [26401] = food, [26472] = food, [26474] = food,
}

local names = { Drink = "drink", Food = "food" }
local empty = {}

local function readDuration(id, now)
    local duration = C_UnitAuras.GetAuraDuration("player", id)
    if isSecret(duration) or not duration or duration:HasSecretValues() then return end

    local expired = duration:HasExpired()
    if isSecret(expired) or type(expired) ~= "boolean" then return end
    if expired then return true end

    local remaining = duration:GetRemainingDuration()
    if not isSecret(remaining) and type(remaining) == "number" then
        if remaining == 0 then return false end
        if remaining > 0 and remaining < math.huge then return false, now + remaining end
    end
end

local function observeAura(seen, kind, id, expires, spell)
    local previous = seen[kind]
    if not previous then
        previous = { ids = {} }
        seen[kind] = previous
    end
    if kind == "drink" and not previous.ids[id] then
        previous.size = (previous.size or 0) + 1
        previous.byID = previous.byID or {}
        previous.byID[id] = spell
    end
    previous.ids[id] = expires or true
end

local function addMeal(mealIDs, kind, id)
    mealIDs[kind] = mealIDs[kind] or {}
    mealIDs[kind][id] = true
end

local function classify(aura, observation)
    local spell, name, id = aura.spellId, aura.name, aura.auraInstanceID
    local spellID = positiveInteger(spell) and spell
    local instanceID = positiveInteger(id) and id
    local hiddenSpell, hiddenName = not spellID and isSecret(spell), isSecret(name)
    local kind = mealSpells[spellID] or (not hiddenName and names[name])
    if kind then
        observation[kind] = true
        if instanceID then
            observation.ids[id] = spellID or observation.ids[id] or 0
        else
            observation.anonymous = true
            if spellID then
                observation.anonymousSpells = observation.anonymousSpells or {}
                observation.anonymousSpells[spell] = true
            end
        end
    elseif hiddenName or hiddenSpell or type(name) ~= "string" or name == "" or not spellID then
        observation.missingIdentity = true
    elseif instanceID then
        observation.otherBuffs = observation.otherBuffs or {}
        observation.otherBuffs[id] = true
    end
    if hiddenName or hiddenSpell or (not instanceID and isSecret(id)) or (not spellID and type(name) ~= "string")
        or (kind and not instanceID) then return end
    return kind or false, spellID, instanceID
end

local hiddenSlot = {}
local function unrestricted()
    return readableBoolean(C_Secrets.ShouldAurasBeSecret()) == false
end

local function readSlot(index)
    if readableBoolean(C_Secrets.ShouldUnitAuraIndexBeSecret("player", index, "HELPFUL")) ~= false then
        return hiddenSlot
    end
    local aura = C_UnitAuras.GetAuraDataByIndex("player", index, "HELPFUL")
    if isSecret(aura) then return hiddenSlot end
    return aura
end

-- An idle player only needs a detailed observation when a meal is possible. Keep the
-- prefix for that scan so each protected index is read once, even on the first Hold.
-- Each call reuses one table. The scan finishes with it before the next call.
local reusedPrefix = {}
local function mealPrefix()
    local prefix = reusedPrefix
    for index = #prefix, 1, -1 do prefix[index] = nil end
    if not unrestricted() then return end
    for index = 1, 255 do
        local aura = readSlot(index)
        if not aura then break end
        prefix[index] = aura
        if aura == hiddenSlot then return prefix end
        local spell, name = aura.spellId, aura.name
        if isSecret(spell) or isSecret(name) or mealSpells[spell] or names[name] then return prefix end
    end
end

local function observeDuration(observation, id, now)
    local ok, expired, expires = pcall(readDuration, id, now)
    expired = ok and expired
    if ok and expired ~= nil then
        observation.expires = observation.expires or {}
        -- Zero records a readable duration with no time remaining. A missing entry is unreadable.
        observation.expires[id] = expires or 0
    end
    if expired then observation.expired = true else observation.live = true end
    return expired, expires
end

local function scan(now, expiredDrinks, occupiedIDs, observedDrinkSpells, observation, prefix)
    local seen, slots, clearedDrinkSpells = {}, {}
    if not prefix and not unrestricted() then return seen, true, slots end
    observation.unrestricted = true
    local mealIDs = observation.mealIDs
    local function readAura(aura)
        local kind, spell, id = classify(aura, observation)
        if kind == nil then return true end
        if not id then return end
        local previous = observedDrinkSpells and observedDrinkSpells[id]
        if kind == "food" or (not kind and spell) then occupiedIDs[id] = true end
        if previous then
            local changed = spell and spell ~= previous
            if changed or occupiedIDs[id] then
                clearedDrinkSpells = clearedDrinkSpells or {}
                clearedDrinkSpells[id] = true
            end
        end
        if not kind then return end
        local expired, expires = observeDuration(observation, id, now)
        if kind == "drink" then
            local key = spell or 0
            if expired then
                expiredDrinks[id] = key
            else
                if not (mealIDs.drink and mealIDs.drink[id]) then
                    slots[#slots + 1] = { id = id, expires = expires, spell = key }
                    addMeal(mealIDs, kind, id)
                end
            end
        elseif not expired then
            observeAura(seen, kind, id, expires)
            addMeal(mealIDs, kind, id)
        end
    end
    for index = 1, 255 do
        local aura = prefix and prefix[index] or readSlot(index)
        if not aura then
            observation.reachedEnd = true
            return seen, slots.hidden ~= nil, slots, clearedDrinkSpells
        elseif aura == hiddenSlot or readAura(aura) then
            slots.hidden = (slots.hidden or 0) + 1
            observation.hidden = observation.hidden or {}
            observation.hidden[index] = true
        end
    end
    return seen, true, slots, clearedDrinkSpells
end

local function allVisible(ids, visible)
    if not ids or not visible then return false end
    for id in pairs(ids) do
        if not visible[id] then return false end
    end
    return true
end

local function readDelta(now, update, observation, occupiedIDs)
    if isSecret(update) then return end
    if not update then return true end
    if type(update) ~= "table" then return end
    local full = update.isFullUpdate
    if isSecret(full) then return end
    if full == true then
        observation.fullUpdate = true
        return true
    end
    if full ~= nil and full ~= false then return end
    local added = update.addedAuras
    local readable = not isSecret(added)
    if readable and added then
        for _, aura in ipairs(added) do
            if isSecret(aura) or type(aura) ~= "table" then
                readable = false
            else
                local ok, kind, _, id = pcall(classify, aura, observation)
                if ok and kind then
                    observation.changed = observation.changed or {}
                    observation.changed[id] = true
                    -- The scan already placed any meal it saw, whether timed, untimed, expired or unreadable.
                    local mealIDs = observation.mealIDs
                    local placed = (observation.expires and observation.expires[id] ~= nil)
                        or (mealIDs.drink and mealIDs.drink[id]) or (mealIDs.food and mealIDs.food[id])
                    if not placed then
                        local expired = observeDuration(observation, id, now)
                        if not expired then
                            addMeal(mealIDs, kind, id)
                            if kind == drink then observation.addedDrink = id end
                        end
                    end
                end
                if not ok or kind == nil then readable = false end
            end
        end
    end
    local updated, removed = update.updatedAuraInstanceIDs, update.removedAuraInstanceIDs
    if isSecret(updated) then return end
    local unseenUpdate = false
    for _, id in ipairs(updated or empty) do
        if positiveInteger(id) then
            observation.changed = observation.changed or {}
            observation.changed[id] = true
            if not occupiedIDs[id] and not observation.ids[id] then unseenUpdate = true end
        else
            readable = false
        end
    end
    if not readable or isSecret(removed) then return end
    -- An unseen update could be a replacement drink. Only the full scan can settle that case.
    if not unseenUpdate then
        local ids = removed and {} or empty
        for _, id in ipairs(removed or empty) do
            if not positiveInteger(id) then return end
            ids[id] = true
        end
        observation.removed = ids
    end
    observation.scopedUpdate = true
    return true
end

local function scanAuras(now, observedDrinkSpells, update, prefix)
    local expiredDrinks, occupiedIDs = {}, {}
    -- The scan and any added auras in the update both fill mealIDs.
    local observation = { ids = {}, mealIDs = {} }
    local ok, seen, unclear, slots, clearedDrinkSpells = pcall(scan, now, expiredDrinks, occupiedIDs,
        observedDrinkSpells, observation, prefix)
    if ok then
        if clearedDrinkSpells then
            for id in pairs(clearedDrinkSpells) do observedDrinkSpells[id] = nil end
        end
    else
        seen, unclear, slots = {}, true, nil
        expiredDrinks, occupiedIDs = {}, {}
        observation = { ids = {}, mealIDs = {}, unrestricted = observation.unrestricted }
    end
    if observation.unrestricted then
        local parsed, readable = pcall(readDelta, now, update, observation, occupiedIDs)
        observation.complete = not unclear and parsed and readable
    end
    return seen, unclear, slots, expiredDrinks, occupiedIDs, observation
end

local function spellReadable(spell)
    if spell == 0 then return true end
    local ok, restricted = pcall(C_Secrets.ShouldSpellAuraBeSecret, spell)
    return ok and readableBoolean(restricted) == false
end

local function observePendingUpdates(tracked, observation)
    local previous, changed = tracked.pendingUpdates, observation.changed
    if not (previous or changed) then return end
    local pending
    for id in pairs(tracked.ids) do
        if ((previous and previous[id]) or (changed and changed[id]))
            and not (observation.expires and observation.expires[id])
            and not (observation.otherBuffs and observation.otherBuffs[id])
            and not (observation.removed and observation.removed[id]) then
            pending = pending or {}
            pending[id] = true
        end
    end
    tracked.pendingUpdates = pending
end

local function observeEnd(tracked, observation, auraUpdate, expiryClockOffset)
    if auraUpdate and tracked.signalExpires then
        for id, before in pairs(tracked.signalExpires) do
            -- A later change can supersede the move before we learn the earlier renewal's expiry.
            local hidden = not (observation.expires and observation.expires[id])
            if before == false and ((observation.changed and observation.changed[id])
                or (hidden and not observation.scopedUpdate)) then tracked.signalExpires[id] = nil end
        end
    end
    if not observation.unrestricted then
        if auraUpdate and tracked.removed then
            tracked.anonymous, tracked.removed, tracked.hidden = true, nil, nil
        end
        return
    end
    local ids = tracked.ids
    local complete = observation.complete and not observation.missingIdentity
    local readable = true
    if observation.otherBuffs and tracked.signalExpires then
        for id in pairs(observation.otherBuffs) do
            if tracked.signalExpires[id] ~= nil then tracked.signalExpires[id] = nil end
        end
    end
    for _, spell in pairs(ids) do
        if not spellReadable(spell) then readable = false end
    end
    for id, spell in pairs(observation.ids) do
        if spell ~= ids[id] and not spellReadable(spell) then readable = false end
    end
    if observation.anonymousSpells then
        tracked.anonymousSpells = tracked.anonymousSpells or {}
        for spell in pairs(observation.anonymousSpells) do tracked.anonymousSpells[spell] = true end
    end
    if tracked.anonymousSpells then
        for spell in pairs(tracked.anonymousSpells) do
            if not spellReadable(spell) then readable = false end
        end
    end
    -- Unidentified auras require a scan. Keep the known spells for its secrecy checks.
    local removed = readable and observation.reachedEnd
        and not (tracked.anonymous or observation.anonymous or observation.missingIdentity)
        and observation.removed
    if observation.drink or observation.food then
        tracked.removed, tracked.hidden = nil, nil
        tracked.drink = tracked.drink or observation.drink
        tracked.food = tracked.food or observation.food
        local replace = complete and readable
        if replace then tracked.anonymousSpells = observation.anonymousSpells end
        tracked.anonymous = observation.anonymous == true or (not replace and tracked.anonymous == true)
        local count = 0
        for id in pairs(ids) do
            if not observation.ids[id] and (replace or (removed and removed[id])) then
                ids[id] = nil
                if tracked.signalExpires then tracked.signalExpires[id] = nil end
            else
                count = count + 1
            end
        end
        for id, spell in pairs(observation.ids) do
            if not ids[id] and count >= 255 then
                tracked.anonymous = true
            else
                if not ids[id] then count = count + 1 end
                if tracked.pendingUpdates and ids[id] and ids[id] > 0 and spell > 0 and ids[id] ~= spell then
                    tracked.pendingUpdates[id] = nil
                end
                local before = tracked.signalExpires and tracked.signalExpires[id]
                local expires = observation.expires and observation.expires[id]
                local shortened = before and expires and expires > 0 and expires < before
                if expiryClockOffset or before == false or shortened then
                    if expires then
                        tracked.signalExpires = tracked.signalExpires or {}
                        tracked.signalExpires[id] = expires
                        tracked.clockOffset = expiryClockOffset or tracked.clockOffset
                    elseif tracked.signalExpires and spell > 0 and ids[id] ~= spell then
                        tracked.signalExpires[id] = nil
                    end
                end
                ids[id] = spell > 0 and spell or ids[id] or 0
            end
        end
        observePendingUpdates(tracked, observation)
        return false, readable
    end
    -- A slot that became unreadable after the removal can conceal a new Food or Drink.
    local lostVisibility = tracked.removed and (not observation.reachedEnd
        or (observation.hidden and (observation.fullUpdate or not allVisible(observation.hidden, tracked.hidden))))
    local uncertainUpdate = auraUpdate and not (readable and (observation.fullUpdate or removed))
    if lostVisibility or observation.missingIdentity or uncertainUpdate then
        if tracked.removed then tracked.anonymous = true end
        tracked.removed = nil
    elseif removed and not tracked.removed then
        if next(ids) and allVisible(ids, removed) then
            tracked.removed = true
        else
            for id in pairs(removed) do
                ids[id] = nil
                if tracked.signalExpires then tracked.signalExpires[id] = nil end
            end
        end
    end
    tracked.hidden = tracked.removed and observation.reachedEnd and observation.hidden or nil
    observePendingUpdates(tracked, observation)
    return readable and (complete or tracked.removed), readable
end

local function mealExpired(tracked, observation, pastDeadline)
    if observation.live or observation.anonymous or observation.missingIdentity or not observation.reachedEnd then
        return false
    end
    if observation.complete then return observation.expired end
    if not observation.hidden or not next(tracked.ids) or tracked.pendingUpdates then return false end
    for id in pairs(tracked.ids) do
        if not (observation.expires and observation.expires[id] == 0) then
            -- The buff can leave the list before the timer runs. A deadline alone cannot prove it ended.
            if not pastDeadline then return false end
            local ok, hidden = pcall(C_Secrets.ShouldUnitAuraInstanceBeSecret, "player", id)
            if not ok or isSecret(hidden) or hidden ~= false then return false end
            local found, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", id)
            if not found or isSecret(aura) or aura ~= nil then return false end
        end
    end
    return true
end

local function observeDrinkSpells(previous, slots, expired, unclear)
    if not (slots and slots[1]) and not (unclear and previous) then return end
    local observed, count = {}, 0
    for _, slot in ipairs(slots or {}) do
        if slot.spell > 0 then
            observed[slot.id] = slot.spell
            count = count + 1
        end
    end
    if unclear then
        for id, spell in pairs(previous or {}) do
            if count == 255 then break end
            if not observed[id] and not expired[id] then
                observed[id], count = spell, count + 1
            end
        end
    end
    if count > 0 then return observed end
end

local function addDrinkSlots(seen, slots)
    if not slots then return end
    for _, slot in ipairs(slots) do observeAura(seen, "drink", slot.id, slot.expires, slot.spell) end
end

addon.auras = { mealPrefix = mealPrefix,
    allVisible = allVisible, mealExpired = mealExpired,
    scan = scanAuras, observeEnd = observeEnd, observeDrinkSpells = observeDrinkSpells, addDrinkSlots = addDrinkSlots }
