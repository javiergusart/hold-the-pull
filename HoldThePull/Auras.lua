local _, addon = ...
local isSecret = addon.isSecret
local positiveInteger = addon.isPositiveInteger

local drink, food = "drink", "food"
local mealSpells = {
    [430] = drink, [431] = drink, [432] = drink, [1133] = drink, [1135] = drink, [1137] = drink,
    [22734] = drink, [24355] = drink, [25696] = drink, [26261] = drink, [26475] = drink, [29007] = drink,
    [1226814] = drink, [23692] = drink, [25990] = drink, [468767] = drink, [1330734] = drink,
    [433] = food, [434] = food, [435] = food, [18233] = food,
    [1127] = food, [1129] = food, [1131] = food, [2639] = food, [5004] = food, [5007] = food,
    [6410] = food, [7737] = food, [10256] = food, [24005] = food, [24707] = food, [24869] = food,
    [25660] = food, [25695] = food, [26260] = food, [29008] = food, [29073] = food,
    [470362] = food, [470369] = food, [1225769] = food, [1225771] = food, [1225772] = food,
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

local function observeAura(seen, kind, id, expires, spell, count)
    local previous = seen[kind]
    if not previous then
        previous = { expires = expires, ids = {} }
        seen[kind] = previous
    elseif not expires or (previous.expires and expires > previous.expires) then
        previous.expires = expires
    end
    if kind == "drink" and (not id or not previous.ids[id]) then
        previous.size = (previous.size or 0) + count
        previous.spells = previous.spells or {}
        previous.spells[spell] = (previous.spells[spell] or 0) + count
        if id then
            previous.byID = previous.byID or {}
            previous.byID[id] = spell
        else
            previous.anonymous = previous.anonymous or {}
            previous.anonymous[spell] = (previous.anonymous[spell] or 0) + count
        end
    end
    previous.ids[id or false] = expires or true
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
        observation.otherBuffs[id] = spellID
    end
    if hiddenName or hiddenSpell or (not instanceID and isSecret(id)) or (not spellID and type(name) ~= "string")
        or (kind and not instanceID) then return end
    return kind or false, spellID, instanceID
end

local hiddenSlot = {}
local function unrestricted()
    if not C_Secrets or type(C_Secrets.ShouldAurasBeSecret) ~= "function" then return false end
    local restricted = C_Secrets.ShouldAurasBeSecret()
    return not isSecret(restricted) and restricted == false
end

local function readSlot(index, slots)
    if slots then
        local slot = slots[index + 1]
        if isSecret(slot) then return hiddenSlot end
        if slot == nil then return end
        local hidden = C_Secrets.ShouldUnitAuraSlotBeSecret("player", slot)
        if isSecret(hidden) or hidden ~= false then return hiddenSlot end
        local aura = C_UnitAuras.GetAuraDataBySlot("player", slot)
        if isSecret(aura) or not aura then return hiddenSlot end
        return aura
    end
    local hidden = C_Secrets.ShouldUnitAuraIndexBeSecret("player", index, "HELPFUL")
    if isSecret(hidden) or hidden ~= false then return hiddenSlot end
    local aura = C_UnitAuras.GetAuraDataByIndex("player", index, "HELPFUL")
    if isSecret(aura) then return hiddenSlot end
    return aura
end

-- An idle player only needs a detailed observation when a meal is possible. Keep the
-- prefix for that scan so each protected index is read once, even on the first Hold.
local function mealPrefix()
    if not unrestricted() then return end
    if type(C_Secrets.ShouldUnitAuraIndexBeSecret) ~= "function" then return {} end
    local prefix
    for index = 1, 255 do
        local aura = readSlot(index)
        if not aura then return end
        prefix = prefix or {}
        prefix[index] = aura
        if aura == hiddenSlot then return prefix end
        local spell, name = aura.spellId, aura.name
        if isSecret(spell) or isSecret(name) or mealSpells[spell] or names[name] then return prefix end
    end
end

local function scan(now, expiredDrinks, occupiedIDs, observedDrinkSpells, replacedIDs, observation, prefix)
    local seen, slots = {}, {}
    if not prefix and not unrestricted() then return seen, true, slots end
    local auraSlots
    if type(C_Secrets.ShouldUnitAuraIndexBeSecret) ~= "function" then
        if not C_UnitAuras.GetAuraSlots or not C_UnitAuras.GetAuraDataBySlot
            or type(C_Secrets.ShouldUnitAuraSlotBeSecret) ~= "function" then
            return seen, true, slots
        end
        auraSlots = { C_UnitAuras.GetAuraSlots("player", "HELPFUL", 255) }
        if isSecret(auraSlots[1]) or auraSlots[1] ~= nil then return seen, true, slots end
    end
    observation.unrestricted = true
    local drinkIDs
    local function readAura(aura)
        local kind, spell, id = classify(aura, observation)
        if kind == nil then return true end
        if not id then return end
        local previous = observedDrinkSpells and observedDrinkSpells[id]
        if kind == "food" or (not kind and spell) then occupiedIDs[id] = true end
        if previous then
            local changed = spell and spell ~= previous
            if changed then replacedIDs[id] = true end
            if changed or occupiedIDs[id] then observedDrinkSpells[id] = nil end
        end
        if not kind then return end
        local ok, expired, expires = pcall(readDuration, id, now)
        expired = ok and expired
        if ok and expired ~= nil then
            observation.expires = observation.expires or {}
            -- Zero records a readable duration with no time remaining. A missing entry is unreadable.
            observation.expires[id] = expires or 0
        end
        if expired then observation.expired = true else observation.live = true end
        if kind == "drink" then
            local key = spell or 0
            if expired then
                expiredDrinks[id] = key
            else
                drinkIDs = drinkIDs or {}
                if not drinkIDs[id] then
                    slots[#slots + 1] = { id = id, expires = expires, spell = key }
                    drinkIDs[id] = true
                end
            end
        elseif not expired then
            observeAura(seen, kind, id, expires)
        end
    end
    for index = 1, 255 do
        local aura = prefix and prefix[index] or readSlot(index, auraSlots)
        if not aura then
            observation.reachedEnd = true
            return seen, slots.hidden ~= nil, slots, drinkIDs
        elseif aura == hiddenSlot or readAura(aura) then
            slots.hidden = (slots.hidden or 0) + 1
        end
    end
    slots.truncated = true
    return seen, true, slots, drinkIDs
end

local function allVisible(ids, visible)
    if not ids or not visible then return false end
    for id in pairs(ids) do
        if not visible[id] then return false end
    end
    return true
end

local function addChoice(choices, id, spell)
    local old = choices[id]
    if not old then choices[id] = spell
    elseif type(old) == "table" then old[spell] = true
    else choices[id] = { [old] = true, [spell] = true } end
end

local function occupiedThrough(occupied, id)
    local age = occupied and occupied[id]
    return age == true and 1 or age or 0
end

local function allowsAnonymous(witness, occupied, id, spell)
    local ages = witness.ages and witness.ages[spell]
    local latest = witness.ages and (ages and ages[#ages] or 0) or 1
    return latest > occupiedThrough(occupied, id)
end

local function reserveAges(ages, pool, candidates, occupied)
    local ids = {}
    for id in pairs(candidates) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return occupiedThrough(occupied, a) > occupiedThrough(occupied, b) end)
    local reserved, used, count = {}, {}, 0
    for _, id in ipairs(ids) do
        for index = math.max(1, #ages - pool + 1), #ages do
            if not used[index] and ages[index] > occupiedThrough(occupied, id) then
                reserved[id], used[index], count = index, true, count + 1
                break
            end
        end
    end
    return reserved, count
end

local function groupBySpell(witness, ids, aura, fresh, excluded)
    local groups = {}
    for spell, size in pairs(witness.spells) do
        groups[spell] = { size = size, count = 0, ids = {}, visible = 0, named = {} }
    end
    local single = next(witness.spells)
    if next(witness.spells, single) then single = nil end
    local unbound, membersSeen = {}, 0
    for _, members in ipairs({ ids, witness.revealed and witness.revealed.ids }) do
        for id in pairs(members) do
            membersSeen = membersSeen + 1
            local spell = (witness.byID and witness.byID[id]) or single
            local group = groups[spell]
            if group then
                if group.ids[id] or group.count == group.size then return end
                group.ids[id], group.count = true, group.count + 1
            elseif not spell then
                unbound[id] = true
            else
                return
            end
        end
    end
    for id, choice in pairs(witness.possible or {}) do
        for spell in pairs(type(choice) == "table" and choice or { [choice] = true }) do
            local group = groups[spell]
            if group then
                group.possible = group.possible or {}
                group.possible[id] = true
            end
        end
    end
    if membersSeen == (witness.limit or witness.size) then
        for _, group in pairs(groups) do
            if group.size > group.count then group.possible = unbound end
        end
    end
    for spell, count in pairs(aura and aura.spells or {}) do
        if spell > 0 then
            groups[spell] = groups[spell] or { size = 0, count = 0, ids = {}, named = {} }
            groups[spell].visible = count
        end
    end
    for id, spell in pairs(aura and aura.byID or {}) do
        if spell > 0 then
            groups[spell].named[id] = true
        else
            local bound = witness.byID and witness.byID[id]
            if not bound and single and ids[id] then bound = single end
            if bound and groups[bound] then
                local group = groups[bound]
                group.named[id], group.visible = true, group.visible + 1
            else
                local origins = 0
                for candidate, group in pairs(groups) do
                    if group.size > group.count and not excluded(id, candidate)
                        and (not group.possible or group.possible[id]) then
                        group.conditional = group.conditional or {}
                        group.conditional[id], group.named[id] = true, true
                        group.visible, origins = group.visible + 1, origins + 1
                    end
                end
                if origins == 0 then
                    local reading = aura.ids[id]
                    observeAura(fresh, "drink", id, type(reading) == "number" and reading, 0, 1)
                end
            end
        end
    end
    local unnamed = aura and aura.anonymous and aura.anonymous[0]
    if unnamed then
        for _, group in pairs(groups) do
            if group.size > 0 then group.visible = group.visible + unnamed end
        end
    end
    return groups, unbound
end

local function scopedSeats(retired, expired)
    local witness = retired.slots
    local seats, anchored = {}, {}
    for _, ids in ipairs({ retired.ids, witness.revealed and witness.revealed.ids }) do
        for id in pairs(ids) do
            local spell = witness.byID and witness.byID[id] or 0
            if not expired[id] then seats[#seats + 1] = { id = id, spell = spell } end
            anchored[spell] = (anchored[spell] or 0) + 1
        end
    end
    for spell, capacity in pairs(witness.spells) do
        local size = witness.limits and witness.limits[spell] or capacity
        local pool = math.max(0, size - (anchored[spell] or 0))
        local ages = witness.ages and witness.ages[spell]
        local amount = ages and #ages or witness.ages and 0 or pool
        for index = amount, math.max(1, amount - pool + 1), -1 do
            seats[#seats + 1] = { spell = spell, age = ages and ages[index] or 1 }
        end
    end
    return seats
end

local function scopedMatches(retired, slots, expired, occupied)
    local seats, visible, matches = scopedSeats(retired, expired), {}, {}
    local excluded = retired.slots.expired
    for index, slot in ipairs(slots) do if slot.id then visible[slot.id] = index end end
    for index, slot in ipairs(slots) do
        local choices = {}
        for i, seat in ipairs(seats) do
            local sameSpell = seat.spell == 0 or slot.spell == 0 or slot.spell == seat.spell
            local sameID
            if seat.id then
                sameID = seat.id == slot.id or (not slot.id and not visible[seat.id])
            else
                sameID = seat.age > occupiedThrough(occupied, slot.id) and not (excluded and excluded.ids[slot.id])
            end
            if sameSpell and sameID then choices[#choices + 1] = i end
        end
        matches[index] = choices
    end
    return seats, matches
end

local function classifyScopedDrinks(seen, slots, retired, matches)
    local assigned = {}
    local function assign(position, visited)
        for _, index in ipairs(matches[position]) do
            if not assigned[index] then
                assigned[index] = position
                return true
            end
        end
        for _, index in ipairs(matches[position]) do
            if not visited[index] then
                visited[index] = true
                if assign(assigned[index], visited) then
                    assigned[index] = position
                    return true
                end
            end
        end
    end
    local possible, survivors = {}, 0
    local limit = retired.slots.limit or retired.slots.size
    for index, slot in ipairs(slots) do
        if survivors < limit and assign(index, {}) then survivors = survivors + 1 end
        if #matches[index] > 0 then
            possible[#possible + 1] = slot
        else
            observeAura(seen, "drink", slot.id, slot.expires, slot.spell, 1)
        end
    end
    local accounted = {}
    local excess = #possible - survivors
    if excess > 0 then
        observeAura(seen, "drink", nil, nil, 0, excess)
        accounted[false] = survivors > 0 or nil
    else
        for _, slot in ipairs(possible) do accounted[slot.id or false] = true end
    end
    return accounted, survivors
end

local function retainAnonymousAges(groups, agesBySpell, narrowed, kept)
    local bound, used = {}, {}
    narrowed.ages = {}
    for id, spell in pairs(kept.byID) do
        bound[spell] = (bound[spell] or 0) + 1
        local reserved = groups[spell].reserved
        if reserved and reserved[id] then
            used[spell] = used[spell] or {}
            used[spell][reserved[id]] = true
        end
    end
    for spell, ages in pairs(agesBySpell) do
        local remaining = (narrowed.spells[spell] or 0) - (bound[spell] or 0)
        local reserved, live, count = used[spell] or {}, {}, 0
        for index = #ages, 1, -1 do
            if remaining <= 0 then break end
            if not reserved[index] then
                live[index], count = ages[index], count + 1
                remaining = remaining - 1
            end
        end
        if count > 0 then
            local list = {}
            for index = 1, #ages do
                if live[index] then list[#list + 1] = live[index] end
            end
            narrowed.ages[spell] = list
        end
    end
end

local function classifyDrinks(seen, slots, retired, expired, occupied)
    if not retired then
        for _, slot in ipairs(slots) do observeAura(seen, "drink", slot.id, slot.expires, slot.spell, 1) end
        return
    end
    local accounted = {}
    local anonymous, distinct, known = 0, 0, 0
    local witnesses = retired.slots
    if witnesses and witnesses.ages then
        local _, matches = scopedMatches(retired, slots, expired, occupied)
        return classifyScopedDrinks(seen, slots, retired, matches)
    end
    local spellCounts = witnesses and {}
    local freshSlots = witnesses and {}
    local bound = {}
    for id, spell in pairs(witnesses and witnesses.byID or {}) do
        if retired.ids[id] then bound[spell] = (bound[spell] or 0) + 1 end
    end
    for _, slot in ipairs(slots) do
        local id = slot.id
        if not retired.ids or retired.ids[id] then
            accounted[id or false] = true
            known = known + 1
        elseif witnesses and ((occupied and occupied[id]) or (witnesses.expired and witnesses.expired.ids[id])
            or (slot.spell > 0 and not witnesses.spells[0] and (not witnesses.spells[slot.spell]
                or (id and witnesses.spells[slot.spell] == bound[slot.spell])))) then
            freshSlots[slot] = true
            observeAura(seen, "drink", id, slot.expires, slot.spell, 1)
        elseif not id then
            anonymous = anonymous + 1
        else
            distinct = distinct + 1
        end
        if spellCounts and not freshSlots[slot] then
            spellCounts[slot.spell] = (spellCounts[slot.spell] or 0) + 1
        end
    end
    local missing = 0
    for id in pairs(retired.ids or {}) do
        if not accounted[id] and not expired[id] then missing = missing + 1 end
    end
    local masked = math.min(missing, anonymous)
    local survivors
    if witnesses then
        -- Any of these slots could hold an unnamed retirement. Only the excess is certainly eligible.
        local possible = known + masked + witnesses.size - retired.count
        local total = known + distinct + anonymous
        local unmatched = 0
        for spell, count in pairs(spellCounts) do
            if spell > 0 then unmatched = unmatched + math.max(0, count - (witnesses.spells[spell] or 0)) end
        end
        local newSpells = math.max(0, unmatched - (witnesses.spells[0] or 0))
        survivors = math.min(total - newSpells, possible, witnesses.limit or witnesses.size)
        local excess = total - survivors
        if excess > 0 then
            observeAura(seen, "drink", nil, nil, 0, excess)
            accounted[false] = true
        else
            for _, slot in ipairs(slots) do
                if not freshSlots[slot] then accounted[slot.id or false] = true end
            end
        end
    else
        for _, slot in ipairs(slots) do
            if not accounted[slot.id or false] and (slot.id or masked == 0) then
                observeAura(seen, "drink", slot.id, slot.expires, slot.spell, 1)
            end
        end
        if masked > 0 then
            accounted[false] = true
            if anonymous > masked then observeAura(seen, "drink", nil, nil, 0, anonymous - masked) end
        end
    end
    return accounted, survivors
end

local function matchUnidentifiedGroup(record, aura, expired, unclear)
    if unclear then return true, record end
    if not aura then return true, nil end
    local slots, hidden = {}, {}
    for spell, amount in pairs(aura.spells) do hidden[spell] = amount end
    for id, spell in pairs(aura.byID or {}) do
        slots[#slots + 1] = { id = id, spell = spell }
        hidden[spell] = hidden[spell] - 1
    end
    for spell, amount in pairs(hidden) do
        for _ = 1, amount do slots[#slots + 1] = { spell = spell } end
    end
    local _, survivors = classifyDrinks({}, slots, record, expired)
    if survivors == 0 then return true end
    local witness = record.slots
    if survivors == aura.size and record.count == 0 and not witness.revealed then
        local kept = { ids = {}, count = 0, byID = {} }
        for id, spell in pairs(aura.byID or {}) do
            kept.ids[id], kept.count = true, kept.count + 1
            if spell > 0 then kept.byID[id] = spell end
        end
        if survivors > kept.count then
            kept.slots = { size = survivors, spells = aura.spells, byID = kept.byID, expired = witness.expired }
        end
        return true, kept
    end
    witness.limit = survivors
    return true, record
end

local function matchDrinkGroup(record, aura, expired, unclear, fresh, occupied)
    local witness = record.slots
    if witness.spells[0] then
        if not fresh then return matchUnidentifiedGroup(record, aura, expired, unclear) end
        return
    end
    local eligible = fresh or {}
    -- An ID with a different readable spell cannot also occupy an unidentified slot in this scan.
    local replaced = {}
    for id, spell in pairs(aura and aura.byID or {}) do
        local bound = witness.byID and witness.byID[id]
        local matches = bound == spell
        if bound and spell > 0 and not matches then replaced[id] = true end
    end
    local function excluded(id, spell)
        return not allowsAnonymous(witness, occupied, id, spell) or (witness.expired and witness.expired.ids[id])
    end
    local groups, unboundIDs = groupBySpell(witness, record.ids, aura, eligible, excluded)
    if not groups then return end
    local kept = { ids = {}, count = 0, byID = {}, zone = record.zone }
    local narrowed = { size = 0, spells = {}, byID = kept.byID, expired = witness.expired }
    local accounted = {}
    local possible, count, totalSurvivors, missingIDs = {}, 0, 0, 0
    local missingUnbound, spareMasks, maskedWithoutSpell = 0, 0, 0
    local anonymous = aura and aura.anonymous or {}
    for id in pairs(unboundIDs) do
        if not (aura and aura.ids[id]) then missingUnbound = missingUnbound + 1 end
    end
    for spell, group in pairs(groups) do
        local pool = group.size - group.count
        local ages = witness.ages and witness.ages[spell]
        if witness.ages then pool = math.min(pool, ages and #ages or 0) end
        if group.possible then
            local choices, size = {}, 0
            for id in pairs(group.possible) do
                if not expired[id] and not excluded(id, spell) and not group.ids[id]
                    and (not aura or not aura.ids[id] or group.named[id]) then
                    choices[id], size = true, size + 1
                end
            end
            group.possible = choices
            pool = math.min(pool, size)
        end
        local hidden, exact, distinct, missing = group.visible, 0, 0, 0
        local candidates = ages and {}
        local conditional = group.size > 0 and aura and aura.anonymous and aura.anonymous[0] or 0
        for id in pairs(group.named) do
            hidden = hidden - 1
            if group.conditional and group.conditional[id] then conditional = conditional + 1 end
            if group.ids[id] then
                exact = exact + 1
                accounted[id] = true
            elseif pool == 0 or excluded(id, spell) or (witness.byID and witness.byID[id])
                or (group.possible and not group.possible[id]) then
                local reading = aura.ids[id]
                observeAura(eligible, "drink", id, type(reading) == "number" and reading, spell, 1)
            else
                distinct = distinct + 1
                if candidates then candidates[id] = true end
            end
        end
        local keptIDs = 0
        for id in pairs(group.ids) do
            if not expired[id] and not replaced[id] then
                if not group.named[id] then missing = missing + 1 end
                if unclear or group.named[id] or hidden > 0 then
                    kept.ids[id], kept.byID[id], keptIDs = true, spell, keptIDs + 1
                end
            end
        end
        local masked = math.min(hidden, missing)
        local spellMasks = anonymous[spell] or 0
        local capacity = witness.limits and witness.limits[spell] or group.size
        -- A narrowed spell can have more candidate IDs than surviving slots.
        missingIDs = missingIDs + math.max(0, missing - masked - (group.size - capacity))
        maskedWithoutSpell = maskedWithoutSpell + math.max(0, masked - spellMasks)
        spareMasks = spareMasks + math.min(pool, math.max(0, spellMasks - missing))
        local matching = distinct
        if ages then group.reserved, matching = reserveAges(ages, pool, candidates, occupied) end
        local survivors = math.min(capacity, exact + masked + math.min(pool, matching + hidden - masked))
        local excess = exact + distinct + hidden - survivors
        totalSurvivors = totalSurvivors + survivors
        if excess > conditional then observeAura(eligible, "drink", nil, nil, spell, excess - conditional) end
        if (hidden > 0 or excess > 0) and survivors > exact then accounted[false] = true end
        local unbound = unclear and pool or math.min(pool, matching + hidden)
        if not unclear and excess == 0 then
            for id in pairs(group.named) do
                if not group.ids[id] and not (group.conditional and group.conditional[id])
                    and not (witness.byID and witness.byID[id]) and pool > 0 and not excluded(id, spell)
                    and (not group.possible or group.possible[id]) then
                    kept.ids[id], kept.byID[id], keptIDs = true, spell, keptIDs + 1
                    accounted[id], unbound = true, unbound - 1
                end
            end
        end
        if unbound > 0 and (group.possible or (not unclear and hidden == 0)) then
            local choices = 0
            for id in pairs(group.possible or group.named) do
                if not (witness.byID and witness.byID[id]) and not kept.ids[id] and not expired[id]
                    and not excluded(id, spell)
                    and (unclear or hidden > 0 or group.named[id]) then
                    choices = choices + 1
                    count = count + 1
                    if count <= 255 then addChoice(possible, id, spell) end
                end
            end
            unbound = math.min(unbound, choices)
        end
        local size = keptIDs + unbound
        if size > 0 then
            kept.count = kept.count + keptIDs
            narrowed.size, narrowed.spells[spell] = narrowed.size + size, size
            local limit = unclear and capacity or survivors
            if limit < size then
                narrowed.limits = narrowed.limits or {}
                narrowed.limits[spell] = limit
            end
        end
    end
    local limit = witness.limit or witness.size
    -- Count a missing ID once even when the matching spell is also unreadable.
    local unnamed = anonymous[0] or 0
    spareMasks = spareMasks + math.max(0, unnamed - maskedWithoutSpell)
    local visibleLimit = math.max(0, limit - missingIDs - math.max(0, missingUnbound - spareMasks))
    if totalSurvivors > visibleLimit then
        -- These IDs fit their spells separately, but compete for the same remaining slots.
        for id, spell in pairs(kept.byID) do
            if not record.ids[id] and not (witness.revealed and witness.revealed.ids[id]) then
                kept.ids[id], kept.byID[id], accounted[id] = nil, nil, nil
                kept.count, count = kept.count - 1, count + 1
                if count <= 255 then addChoice(possible, id, spell) end
            end
        end
    end
    if aura then
        -- A single unreadable spell may occur in several candidate groups, but occupies only one slot.
        local remaining = aura.size - (eligible.drink and eligible.drink.size or 0)
        local survivors = math.min(totalSurvivors, visibleLimit, remaining)
        if remaining > survivors then
            observeAura(eligible, "drink", nil, nil, 0, remaining - survivors)
            if survivors > 0 then accounted[false] = true end
        end
        if not unclear then limit = survivors end
    end
    if narrowed.size == 0 or limit == 0 then return true, nil, accounted end
    -- Losing a bound ID cannot discharge an unbound member of the same group.
    local retainedCapacity = math.min(limit, narrowed.size)
    if retainedCapacity + (unclear and 0 or missingIDs) == (witness.limit or witness.size) then
        for id in pairs(unboundIDs) do
            if not kept.ids[id] and not (eligible.drink and eligible.drink.ids[id]) then
                if record.ids[id] then
                    kept.ids[id], kept.count = true, kept.count + 1
                else
                    narrowed.revealed = narrowed.revealed or { ids = {}, count = 0 }
                    narrowed.revealed.ids[id] = true
                    narrowed.revealed.count = narrowed.revealed.count + 1
                end
            end
        end
    end
    if limit < narrowed.size then narrowed.limit = limit end
    if count > 0 and count <= 255 then narrowed.possible = possible end
    if witness.ages then retainAnonymousAges(groups, witness.ages, narrowed, kept) end
    if fresh or narrowed.revealed or narrowed.size > kept.count or narrowed.limits or narrowed.limit then
        kept.slots = narrowed
    end
    return true, kept, accounted
end

local function possibleSurvivors(accounted, slots)
    if accounted and accounted[false] then
        local observed = {}
        for _, slot in ipairs(slots) do
            if not (slot.id and accounted[slot.id]) then
                observeAura(observed, "drink", slot.id, slot.expires, slot.spell, 1)
            end
        end
        accounted[false] = observed.drink
    end
    return accounted
end

local function readDelta(update, observation, occupiedIDs)
    if isSecret(update) then return end
    if not update then return true end
    if type(update) ~= "table" then return end
    local full = update.isFullUpdate
    if isSecret(full) then return end
    if full == true then
        observation.fullUpdate = true
        return true
    end
    if not observation.unrestricted or (full ~= nil and full ~= false) then return end
    local added = update.addedAuras
    local readable = not isSecret(added)
    if readable and added then
        for _, aura in ipairs(added) do
            if isSecret(aura) or type(aura) ~= "table" then
                readable = false
            else
                local ok, kind, _, id = pcall(classify, aura, observation)
                if ok and kind then
                    observation.live = true
                    observation.added = observation.added or {}
                    observation.added[id] = true
                    observation.changed = observation.changed or {}
                    observation.changed[id] = true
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

local function knownOtherBuff(id, spell)
    local restricted = C_Secrets.ShouldUnitAuraInstanceBeSecret
    if type(restricted) ~= "function" then return false end
    local hidden = restricted("player", id)
    if isSecret(hidden) or hidden ~= false then return false end
    local aura = C_UnitAuras.GetAuraDataByAuraInstanceID("player", id)
    if isSecret(aura) or type(aura) ~= "table" or isSecret(aura.isHelpful) or aura.isHelpful == false then return end
    local kind, currentSpell, currentID = classify(aura, {})
    return kind == false and currentSpell == spell and currentID == id
end

local function accountForHiddenBuffs(observation, previous, unknown)
    -- Previous IDs are lookup hints. Only distinct, currently readable non-meals can account for hidden slots.
    local buffs = observation.otherBuffs or {}
    for id, spell in pairs(previous) do
        if not buffs[id] and not observation.ids[id] and not (observation.removed and observation.removed[id]) then
            local ok, present = pcall(knownOtherBuff, id, spell)
            if ok and present then
                buffs[id] = spell
                unknown = unknown - 1
            end
        end
    end
    observation.otherBuffs = buffs
    return unknown == 0
end

local function scanAuras(now, observedDrinkSpells, update, prefix, previousBuffs)
    local expiredDrinks, occupiedIDs, replacedIDs = {}, {}, {}
    local observation = { ids = {} }
    local ok, seen, unclear, slots, drinkIDs = pcall(scan, now, expiredDrinks, occupiedIDs, observedDrinkSpells,
        replacedIDs, observation, prefix)
    if not ok then seen, unclear, slots = {}, true, nil end
    local foodIDs = seen.food and seen.food.ids
    observation.refillIDs = (foodIDs or drinkIDs) and { food = foodIDs, drink = drinkIDs } or empty
    local parsed, readable = pcall(readDelta, update, observation, occupiedIDs)
    if observation.unrestricted then
        observation.complete = not unclear and parsed and readable
        if previousBuffs and slots and slots.hidden and observation.reachedEnd and parsed and readable then
            observation.knownHidden = accountForHiddenBuffs(observation, previousBuffs, slots.hidden)
        end
    end
    return seen, unclear, slots, expiredDrinks, occupiedIDs, replacedIDs, observation
end

local function spellReadable(spell)
    if spell == 0 then return true end
    if type(C_Secrets.ShouldSpellAuraBeSecret) ~= "function" then return false end
    local ok, restricted = pcall(C_Secrets.ShouldSpellAuraBeSecret, spell)
    return ok and not isSecret(restricted) and restricted == false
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
    if not observation.unrestricted then return end
    local ids = tracked.ids
    local complete = observation.complete and not observation.missingIdentity
    local readable = true
    if observation.otherBuffs and tracked.signalExpires then
        for id in pairs(observation.otherBuffs) do tracked.signalExpires[id] = nil end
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
    if observation.fullUpdate then
        -- A hidden spell is a constraint until the next readable scan. Only a fresh match can prove a refill.
        local current = {}
        for id, spell in pairs(ids) do
            local observed = observation.ids[id]
            local hidden = not complete and not observed and not (observation.otherBuffs and observation.otherBuffs[id])
            if spell > 0 and (observed == spell or observed == 0 or hidden) then
                current[id] = spell
            else
                if tracked.signalExpires then tracked.signalExpires[id] = nil end
                if tracked.pendingUpdates then tracked.pendingUpdates[id] = nil end
                if spell > 0 and not readable then
                    tracked.anonymousSpells = tracked.anonymousSpells or {}
                    tracked.anonymousSpells[spell] = true
                end
            end
        end
        ids, tracked.ids = current, current
    end
    -- Unidentified auras require a scan. Keep the known spells for its secrecy checks.
    local removed = readable and not (tracked.anonymous or observation.anonymous or observation.missingIdentity)
        and observation.removed
    if observation.drink or observation.food then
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
    observePendingUpdates(tracked, observation)
    return readable and (complete or (observation.knownHidden and not observation.missingIdentity)), readable
end

local function mealExpired(observation)
    return observation.expired and not observation.live and not observation.anonymous
        and not observation.missingIdentity and (observation.complete or observation.knownHidden)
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

local function retainObservation(previous, retained, observed, fresh)
    if not (retained and retained.slots) then return end
    local slots = retained.slots
    for id in pairs(retained.ids) do
        local spell = observed[id]
        if not spell or (spell == 0 and previous.slots.masked and previous.slots.masked[id]) then
            slots.masked = slots.masked or {}
            slots.masked[id] = true
        end
    end
    if slots.size <= retained.count then return end
    local excluded = slots.expired
    local function exclude(id)
        if id and not retained.ids[id] and not (excluded and excluded.ids[id]) then
            if not excluded or excluded.count < 255 then
                excluded = excluded or { ids = {}, count = 0 }
                excluded.ids[id], excluded.count = true, excluded.count + 1
            end
        end
    end
    for id in pairs(previous.ids) do exclude(id) end
    for id in pairs(fresh and fresh.ids or {}) do exclude(id) end
    slots.expired = excluded
end

local function copy(value)
    if type(value) == "table" then
        local result = {}
        for key, item in pairs(value) do result[key] = copy(item) end
        return result
    end
    return value
end

local function same(left, right)
    if left == right then return true end
    if not (type(left) == "table" and type(right) == "table") then return false end
    for key, value in pairs(left) do if not same(value, right[key]) then return false end end
    for key in pairs(right) do if left[key] == nil then return false end end
    return true
end

local function evidenceSize(record)
    local slots = record.slots
    if not slots then return 1 + record.count end
    local size = 1 + slots.size + (slots.expired and slots.expired.count or 0)
    for _, choice in pairs(slots.possible or {}) do
        if type(choice) == "table" then
            for _ in pairs(choice) do size = size + 1 end
        else size = size + 1 end
    end
    return size
end

local function alternatives(records, zone, fallback)
    local kept, total = {}, 0
    for _, record in ipairs(records) do
        if not record.ids then return { zone = zone } end
        local duplicate = false
        for _, previous in ipairs(kept) do
            if same(record, previous) then duplicate = true break end
        end
        if not duplicate then
            total = total + evidenceSize(record)
            if total > 255 and #kept > 0 then return fallback or { zone = zone } end
            kept[#kept + 1] = record
        end
    end
    local first = kept[1]
    if #kept == 1 then
        if first.slots or first.count > 0 then first.zone = zone return first end
    elseif first then
        return { variants = kept, zone = zone }
    end
end

-- Each assignment gives an ID one original spell and uses one slot per unreadable observation.
-- The per-spell matcher can then narrow all the interchangeable IDs of that spell together.
local function matchAssignments(record, slots, expired, unclear, visit, budget, occupied)
    local witness = record.slots
    local bindings, space, unknown = {}, {}, {}
    for spell, amount in pairs(witness.spells) do space[spell] = amount end
    for _, ids in ipairs({ record.ids, witness.revealed and witness.revealed.ids }) do
        for id in pairs(ids) do
            local spell = witness.byID and witness.byID[id]
            if spell then
                bindings[id] = spell
                space[spell] = (space[spell] or 0) - 1
            else
                unknown[#unknown + 1] = id
            end
        end
    end
    local masked, observedIDs = {}, {}
    for index, slot in ipairs(slots) do
        if slot.id then observedIDs[slot.id] = slot.spell end
        if slot.spell == 0 then masked[#masked + 1] = index end
    end
    for id, spell in pairs(bindings) do
        local reading = observedIDs[id] or 0
        local compatible = reading == 0 or spell == reading
        if not compatible and not (witness.masked and witness.masked[id]) then return end
    end
    local assigned = {}
    local function observe(index)
        budget.steps = budget.steps - 1
        if budget.steps <= 0 or budget.left == 0 then return end
        local position = masked[index]
        if position then
            local id = slots[position].id
            local bound = id and bindings[id]
            if bound then
                assigned[position] = bound
                observe(index + 1)
            else
                for spell in pairs(witness.spells) do
                    assigned[position] = spell
                    observe(index + 1)
                    if budget.steps <= 0 or budget.left == 0 then return end
                end
                -- This recognizable Drink can also be an unrelated spell.
                assigned[position] = math.huge
                observe(index + 1)
            end
        else
            budget.left = budget.left - 1
            local observed = {}
            for i, slot in ipairs(slots) do
                observeAura(observed, "drink", slot.id, slot.expires, assigned[i] or slot.spell, 1)
            end
            local branch = { ids = record.ids, count = record.count, slots = {} }
            for key, value in pairs(witness) do branch.slots[key] = value end
            branch.slots.byID = bindings
            local fresh = {}
            local matched, retained, accounted = matchDrinkGroup(branch, observed.drink, expired, unclear, fresh,
                occupied)
            if retained and retained.slots and retained.slots.expired then
                retained.slots.expired = copy(retained.slots.expired)
            end
            retainObservation(branch, retained, observedIDs, fresh.drink)
            if matched then visit(retained, fresh.drink, accounted) end
        end
    end
    local function bind(index)
        budget.steps = budget.steps - 1
        if budget.steps <= 0 or budget.left == 0 then return end
        local id = unknown[index]
        if not id then observe(1) return end
        local reading = observedIDs[id] or 0
        for spell, amount in pairs(space) do
            if amount > 0 and (reading == 0 or reading == spell) then
                bindings[id], space[spell] = spell, amount - 1
                bind(index + 1)
                bindings[id], space[spell] = nil, amount
                if budget.steps <= 0 or budget.left == 0 then return end
            end
        end
    end
    bind(1)
end

local function hasPhysicalSeats(record, slots)
    local witness = record.slots
    if not witness then return false end
    if witness.ages and witness.spells[0] then return true end
    if witness.possible or witness.limits or witness.revealed then return false end
    if witness.ages or (witness.spells[0] and (record.count == 0 or witness.spells[0] == witness.size)) then
        return true
    end
    if slots.hidden and not slots.truncated and record.count > 1 and record.count == witness.size then
        for id in pairs(record.ids) do
            if not (witness.byID and witness.byID[id]) then return false end
        end
        return true
    end
    return false
end

local function needsAssignments(record, slots)
    if record.variants then return true end
    local witness = record.slots
    if hasPhysicalSeats(record, slots) then return true end
    if not witness or witness.spells[0] then return false end
    if not next(witness.spells, next(witness.spells)) then return false end
    for _, ids in ipairs({ record.ids, witness.revealed and witness.revealed.ids }) do
        for id in pairs(ids) do if not (witness.byID and witness.byID[id]) then return true end end
    end
    for _, slot in ipairs(slots) do
        if slot.spell == 0 and not (slot.id and witness.byID and witness.byID[slot.id]) then return true end
    end
    return false
end

-- Intersect each physical retirement with one row. Keep alternative assignments when
-- different generations can explain the same row, including the loss of a retirement.
local function matchScopedHistory(branch, slots, expired, unclear, occupied, visit, budget)
    local rows = slots
    if slots.hidden then
        rows = { unpack(slots) }
        for _ = 1, slots.hidden do rows[#rows + 1] = { spell = 0 } end
    end
    local seats, matches = scopedMatches(branch, rows, expired, occupied)
    local fresh = {}
    local accounted, survivors = classifyScopedDrinks(fresh, slots, branch, matches)
    if slots.truncated or (unclear and not slots.hidden) then
        visit(branch, fresh.drink, accounted)
        return
    end
    if survivors == 0 and not slots.hidden then visit(nil, fresh.drink, accounted) return end
    local used, assigned, observed = {}, {}, {}
    for _, slot in ipairs(rows) do if slot.id then observed[slot.id] = slot.spell end end
    local limit = branch.slots.limit or branch.slots.size
    local function retain(count)
        if count < limit then
            for index, choices in ipairs(matches) do
                if not assigned[index] then
                    for _, i in ipairs(choices) do if not used[i] then return end end
                end
            end
        end
        if count == 0 then visit(nil, fresh.drink, accounted) return end
        local witness = { size = count, spells = {}, byID = {}, ages = {}, expired = copy(branch.slots.expired) }
        local record = { slots = witness, ids = {}, count = 0, byID = witness.byID }
        for index, i in pairs(assigned) do
            local slot, seat = rows[index], seats[i]
            local id = slot.id or seat.id
            local spell = slot.spell > 0 and slot.spell or seat.spell
            witness.spells[spell] = (witness.spells[spell] or 0) + 1
            if id then
                record.ids[id], record.count = true, record.count + 1
                if spell > 0 then witness.byID[id] = spell end
            else
                local ages = witness.ages[spell] or {}
                ages[#ages + 1], witness.ages[spell] = seat.age, ages
            end
        end
        for _, ages in pairs(witness.ages) do table.sort(ages) end
        retainObservation(branch, record, observed, { ids = observed })
        visit(record, fresh.drink, accounted)
        budget.left = budget.left - 1
    end
    local function place(position, count)
        budget.steps = budget.steps - 1
        if budget.steps <= 0 or budget.left == 0 then return end
        if not matches[position] or count == limit then retain(count) return end
        for _, i in ipairs(matches[position]) do
            if not used[i] then
                assigned[position], used[i] = i, true
                place(position + 1, count + 1)
                assigned[position], used[i] = nil, nil
                if budget.steps <= 0 or budget.left == 0 then return end
            end
        end
        place(position + 1, count)
    end
    place(1, 0)
end

local function filterAssignments(seen, unclear, slots, expired, retired, occupied)
    local records, budget = {}, { left = 256, steps = 2048 }
    local freshIDs, retiredIDs, minimum
    local function collect(record, fresh, accounted)
        local ids = fresh and fresh.ids or {}
        local amount = fresh and fresh.size or 0
        if not minimum then
            freshIDs, retiredIDs, minimum = {}, {}, amount
            for id in pairs(ids) do if id then freshIDs[id] = true end end
            for id in pairs(accounted or {}) do if id then retiredIDs[id] = true end end
        else
            minimum = math.min(minimum, amount)
            for id in pairs(freshIDs) do if not ids[id] then freshIDs[id] = nil end end
            for id in pairs(retiredIDs) do if not (accounted and accounted[id]) then retiredIDs[id] = nil end end
        end
        records[#records + 1] = record or { ids = {}, count = 0 }
    end
    for _, branch in ipairs(retired.variants or { retired }) do
        if hasPhysicalSeats(branch, slots) then
            matchScopedHistory(branch, slots, expired, unclear, occupied, collect, budget)
        elseif branch.slots and not branch.slots.spells[0] then
            matchAssignments(branch, slots, expired, unclear, collect, budget, occupied)
        else
            local fresh = {}
            local active = (branch.slots or branch.count > 0) and branch
            local accounted, survivors = classifyDrinks(fresh, slots, active, expired, occupied)
            if active and active.slots and not unclear then
                if survivors == 0 then active = nil else active.slots.limit = survivors end
            end
            collect(active, fresh.drink, accounted)
        end
    end
    if not minimum or budget.left == 0 or budget.steps <= 0 then
        -- A failed search cannot prove any particular assignment. Keep the previous alternatives.
        records, minimum = {}, nil
        for _, branch in ipairs(retired.variants or { retired }) do
            local fresh = {}
            local accounted = classifyDrinks(fresh, slots, branch, expired, occupied)
            collect(branch, fresh.drink, accounted)
        end
    end
    local uncertain = false
    for _, slot in ipairs(slots) do
        if slot.id and freshIDs[slot.id] then
            observeAura(seen, "drink", slot.id, slot.expires, slot.spell, 1)
            minimum = minimum - 1
        elseif not (slot.id and retiredIDs[slot.id]) then
            uncertain = true
        end
    end
    if minimum > 0 then observeAura(seen, "drink", nil, nil, 0, minimum) end
    retiredIDs[false] = uncertain or nil
    return possibleSurvivors(retiredIDs, slots), nil, true, alternatives(records, retired.zone, retired)
end

local function filterRetired(seen, unclear, slots, expiredDrinks, retired)
    if not slots or (not retired and not slots[1]) then return end
    if retired and not unclear and not slots[1] then return nil, nil, true end
    local occupied = retired and retired.occupied and retired.occupied.ids
    if retired and needsAssignments(retired, slots) then
        return filterAssignments(seen, unclear, slots, expiredDrinks, retired, occupied)
    end
    if retired and retired.slots then
        local observed = {}
        for _, slot in ipairs(slots) do observeAura(observed, "drink", slot.id, slot.expires, slot.spell, 1) end
        local matched, retained, accounted = matchDrinkGroup(retired, observed.drink, expiredDrinks, unclear, seen,
            occupied)
        if matched then
            retainObservation(retired, retained, observed.drink and observed.drink.byID or {}, seen.drink)
            return possibleSurvivors(accounted, slots), nil, true, retained
        end
    end
    local seenRetired, survivors = classifyDrinks(seen, slots, retired, expiredDrinks, occupied)
    return possibleSurvivors(seenRetired, slots), survivors
end

addon.auras = { mealPrefix = mealPrefix,
    allVisible = allVisible, mealExpired = mealExpired,
    matchDrinkGroup = matchDrinkGroup,
    alternatives = alternatives, copy = copy, evidenceSize = evidenceSize,
    scan = scanAuras, observeEnd = observeEnd, observeDrinkSpells = observeDrinkSpells, filterRetired = filterRetired }
