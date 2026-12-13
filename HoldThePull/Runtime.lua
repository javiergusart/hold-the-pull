local _, addon = ...
local auras, power, comms, timing = addon.auras, addon.power, addon.comms, addon.timing
local isSecret, channels, strings = addon.isSecret, addon.channels, addon.strings
local positiveInteger = addon.isPositiveInteger
local thankBuffers = addon.thankBuffers

local restriction = "ADDON_RESTRICTION_STATE_CHANGED"
local naturalFinishDelay = 1
local refillCheckInterval = 0.5
local expiryTolerance = 0.05
local holdTimeLimit = 1
local sampleProofWindow, sampleProofHorizon, sampleRetryInterval = 2.5, 5, 0.5
local maxDrinkIDs = 255
local unnamedHome = "departed"
local auraKinds = { "drink", "food" }
local routes = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local zones = { openWorld = true, dungeons = true, raids = true }
local gainEvents = { UNIT_POWER_UPDATE = "drink", UNIT_POWER_FREQUENT = "drink", UNIT_HEALTH = "food" }
local resourceEvents = { UNIT_MAXPOWER = "drink", UNIT_MAXHEALTH = "food" }
local drinkSettings = { manaPercent = true, needMana = true, heal = true }
local boundaries = { PLAYER_STARTED_MOVING = true, PLAYER_DEAD = true, PLAYER_REGEN_DISABLED = true }
local thankBufferEvents = { PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, [restriction] = true,
    LOADING_SCREEN_ENABLED = true, LOADING_SCREEN_DISABLED = true, PLAYER_LEAVING_WORLD = true,
    PLAYER_ENTERING_WORLD = true, PLAYER_DEAD = true }
local rosterEvents = { GROUP_ROSTER_UPDATE = true, GROUP_LEFT = true }
local groupEvents = { GROUP_JOINED = true, GROUP_FORMED = true, GROUP_LEFT = true, GROUP_ROSTER_UPDATE = true,
    PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_DISABLED = true }
local scanEvents = { UNIT_AURA = true, PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_DISABLED = true,
    PLAYER_REGEN_ENABLED = true, [restriction] = true, TIMER = true, SETTINGS = true }

local state, saved, leaving, loading, inCombat, rebuildMealIDs
local seen, unclear, observation = {}, false
local retiredDrink, partialDrinkIDs, ambiguousRetirement, lastOccupiedIDs
local drinkSpellObservations, drinkSpellZone
local drinkDeadlines = {}
local unresolvedDrink = {}
local unidentifiedIDs = { [false] = true }
local wakeAt, savedDoneAt
local suspendedFinishes, savedHomeFinishes = {}, {}
local refresh, announce, save, canSendDone
local rosterRoute, rosterMembers

local function refreshRoster(channel)
    if not channel then return end
    local previous = rosterRoute == channel and rosterMembers or nil
    local members, changed = channels.observeRoster(channel, previous)
    local routeChanged = rosterRoute and channel ~= rosterRoute
    rosterRoute, rosterMembers = channel, members
    return routeChanged or (previous and changed)
end


local function waitUntil(at)
    if wakeAt and wakeAt <= at then return end
    wakeAt = at
    C_Timer.After(math.max(0, at - GetTime()), function()
        if wakeAt ~= at then return end
        wakeAt = nil
        refresh("TIMER")
    end)
end


local function waitForSampleProof(owner, now, holdUntil)
    if now < holdUntil then
        waitUntil(holdUntil)
        return
    end
    owner.proofRetryUntil = owner.proofRetryUntil
        or math.max(now + sampleProofWindow, holdUntil + (sampleProofHorizon - holdTimeLimit))
    if now < owner.proofRetryUntil then
        waitUntil(math.min(now + sampleRetryInterval, owner.proofRetryUntil))
    end
end

local function stop(rearm, doneAt)
    state.phase, state.doneAt = "finished", doneAt
    if rearm then state.rearm = "awaiting-clear" end
    state.samples, state.resumeKinds = nil, nil
    state.pendingSamples = nil
    state.watchWindow = nil
    state.qualifiedDrink, state.entryDrink, state.admittedGroup = nil, nil, nil
end

local function audienceKey(delivery)
    if delivery.homeDone then return "banner:" .. delivery.marker end
    if delivery.route == "INSTANCE_CHAT" then return "instance:" .. (delivery.instance or "") end
    if delivery.home then return "home:" .. delivery.home end
    return delivery.laterHomes and unnamedHome or "home"
end

local function homeFinish(home)
    return home and suspendedFinishes["home:" .. home]
end

local function suspendFinish(pending)
    local delivery = pending.delivery
    local key = audienceKey(delivery)
    if not suspendedFinishes[key] then
        local count = 0
        for _ in pairs(suspendedFinishes) do
            count = count + 1
            if count == 40 then return end
        end
    end
    delivery.zone = pending.zone
    delivery.signalEnd, delivery.auraCleared = pending.signalEnd, pending.auraCleared
    pending.phase = "holding"
    suspendedFinishes[key] = pending
    savedHomeFinishes[key] = delivery
end

local function finishEnabled(delivery)
    if delivery.laterHomes and delivery.laterHomes[""] and not (delivery.markerRoute and delivery.marker) then
        return false
    end
    if delivery.interrupted then return delivery.marker ~= nil or delivery.interruptPending end
    return HoldThePullDB.ready
end

local function finishChannel(delivery, channel, zoneEnabled)
    if delivery.home and channel == "INSTANCE_CHAT" then
        if channels.route() == channel then delivery.away = true end
        return
    end
    local returning = channels.pendingReturnHome()
    if returning and (homeFinish(returning) or delivery.previousHome == returning) then return end
    if not channels.inDeliveryHome(delivery) then return end
    return zoneEnabled and channel and channel ~= "LOCAL"
end

local function finishDelivery(owner, channel, zoneEnabled, now)
    local delivery = owner.delivery
    if not delivery then return end
    if not finishEnabled(delivery) then
        owner.delivery = nil
        return
    end
    if delivery.route == "INSTANCE_CHAT" and delivery.away then
        if not delivery.instance then owner.delivery = nil end
        return
    end
    if not owner.endConfirmed then return end
    if owner.doneAt and now < owner.doneAt then
        waitUntil(owner.doneAt)
        return
    end
    local recheck = not delivery.interrupted and canSendDone
    if delivery.markerRoute then
        if delivery.marker and zoneEnabled then
            local sent, result = comms.finishSeparateBanner(delivery, recheck)
            if result == "stale" then
                owner.delivery = nil
                return
            end
            if sent or result ~= nil then delivery.marker = nil end
        end
        if delivery.bannerOnly or delivery.homeDone or (delivery.interrupted and not delivery.interruptPending) then
            if not delivery.marker then owner.delivery = nil end
            return
        end
    end
    if not finishChannel(delivery, channel, zoneEnabled) then return end
    local sent, result = comms.done(delivery, channel, recheck)
    if delivery.markerRoute and delivery.marker and sent then
        delivery.homeDone = true
    elseif sent or result ~= nil then
        owner.delivery = nil
    end
end

local function playerCombat()
    local ok, combat = pcall(UnitAffectingCombat, "player")
    if ok and not isSecret(combat) and type(combat) == "boolean" then return combat end
end

local function deadOrGhost()
    return UnitIsDead("player") or UnitIsGhost("player")
end

local function unsafe(combat)
    local dead = UnitIsDead("player")
    local ghost = UnitIsGhost("player")
    return combat ~= false or isSecret(dead) or dead == true or isSecret(ghost) or ghost == true
end

local function observeResource(sample, kind, now, event, current, maximum)
    if gainEvents[event] == kind then
        timing.observe(sample, now, current, maximum)
    elseif resourceEvents[event] == kind or (current and (current ~= sample.current or maximum ~= sample.maximum)) then
        sample.gainAt, sample.rate = nil, nil
        sample.current, sample.maximum = current, maximum
    end
end

local function rememberDrink(record, id)
    if record.ids[id] then return true end
    if record.count == maxDrinkIDs then return false end
    record.ids[id] = true
    record.count = record.count + 1
    return true
end

local function includeDrinks(record, ids, identifiedOnly, byID)
    record = record or { ids = {}, count = 0 }
    if not ids or (ids[false] and not identifiedOnly) then record.ids = nil end
    if record.ids then
        for id in pairs(ids) do
            if id and not rememberDrink(record, id) then
                record.ids = nil
                break
            end
            local spell = byID and byID[id]
            if spell and spell > 0 then
                record.byID = record.byID or {}
                record.byID[id] = spell
            end
        end
    end
    return record
end

local function forgetDrink(record, id)
    if record and record.ids and record.ids[id] then
        record.ids[id] = nil
        if record.histories then record.histories[id] = nil end
        if record.byID then record.byID[id] = nil end
        record.count = record.count - 1
        if record.count == 0 and not record.slots then return end
    end
    return record
end

local function retainVisibleDrinks(record, visible)
    if not record or not visible or not next(visible) then return end
    if not record.ids then
        -- These are the only possible survivors of the unidentified Drink.
        record.ids, record.count = {}, 0
        return includeDrinks(record, visible)
    end
    for id in pairs(record.ids) do
        if not visible[id] then forgetDrink(record, id) end
    end
    if record.count > 0 then return record end
end

local function retainDrinkIDs(record, aura, pending, histories)
    if not (record and record.ids) then
        if partialDrinkIDs then return record end
        return retainVisibleDrinks(record, aura and aura.ids)
    end
    local observed = ambiguousRetirement or aura
    local hidden = observed and observed.anonymous
    for id in pairs(record.ids) do
        local bound = record.byID and record.byID[id]
        local spell = observed and observed.byID and observed.byID[id]
        if spell and (not bound or spell == 0 or bound == spell) then
            if not bound and spell > 0 then
                record.byID = record.byID or {}
                record.byID[id] = spell
            end
        elseif spell or (not unclear and not (hidden and (not bound or hidden[0] or hidden[bound]))) then
            record = forgetDrink(record, id)
            if pending then pending[id] = nil end
            if histories then histories[id] = nil end
        end
    end
    return record
end

local function expireDrink(record, id, spell, occupied)
    if record and record.variants then
        local records = {}
        for _, branch in ipairs(record.variants) do
            local slots = branch.slots
            local bound = slots and slots.byID and slots.byID[id]
            if not bound or spell == 0 or spell == bound or (slots.masked and slots.masked[id]) then
                records[#records + 1] = expireDrink(branch, id, spell) or { ids = {}, count = 0 }
            end
        end
        return auras.alternatives(records, record.zone)
    end
    if record and record.slots then
        local slots = record.slots
        local member = record.ids[id] or (slots.revealed and slots.revealed.ids[id])
        -- A non-Drink ID can rule out a known candidate, but supplies no evidence about other slots.
        if occupied and not (member or (slots.possible and slots.possible[id])) then return record end
        if member then
            spell = slots.byID and slots.byID[id] or spell
            local key = slots.spells[spell] and spell or 0
            if spell == 0 then
                key = next(slots.spells)
                if next(slots.spells, key) then key = nil end
            end
            local limit = slots.limit or slots.size
            local spellLimit = slots.limits and slots.limits[key]
            local optional = spellLimit and spellLimit < slots.spells[key]
            local surviving = optional and limit or limit - 1
            if surviving == 0 then return end
            if slots.byID then slots.byID[id] = nil end
            slots.revealed = forgetDrink(slots.revealed, id)
            if key and slots.spells[key] then
                local remaining = {}
                for other, count in pairs(slots.spells) do
                    if other == key then count = count - 1 end
                    if count > 0 then remaining[other] = count end
                end
                slots.spells, slots.size = remaining, slots.size - 1
                if spellLimit and spellLimit >= (remaining[key] or 0) then slots.limits[key] = nil end
            end
            -- Unbound expiry spends one slot without choosing which spell disappeared.
            slots.limit = surviving < slots.size and surviving or nil
        end
        slots.expired = slots.expired or { ids = {}, count = 0 }
        rememberDrink(slots.expired, id)
    end
    return forgetDrink(record, id)
end

local function updateDrinkDeadlines(visible, expired, now)
    if not visible and not next(drinkDeadlines) then return end
    local deadlines, count = {}, 0
    for id, reading in pairs(visible or {}) do
        local expiry = type(reading) == "number" and reading or drinkDeadlines[id]
        if expiry and expiry > now then
            deadlines[id] = expiry
            count = count + 1
        end
    end
    if partialDrinkIDs then
        for id, expiry in pairs(drinkDeadlines) do
            if count == maxDrinkIDs then break end
            if not deadlines[id] and not expired[id] and expiry > now then
                deadlines[id] = expiry
                count = count + 1
            end
        end
    end
    drinkDeadlines = deadlines
end

local function matchDrinkSlots(record, aura)
    local slots = record.slots
    if not (aura and aura.size == slots.size) then return false end
    if slots.limit and aura.size > slots.limit then return false end
    local fresh = {}
    if auras.matchDrinkGroup(record, aura, {}, false, fresh) and fresh.drink then return false end
    for id in pairs(slots.expired and slots.expired.ids or {}) do
        if aura.ids[id] and not record.ids[id] then return false end
    end
    local unnamed = aura.spells[0] or 0
    for spell, count in pairs(slots.spells) do
        if spell > 0 then
            unnamed = unnamed - math.max(0, count - (aura.spells[spell] or 0))
            if unnamed < 0 then return false end
        end
    end
    -- IDs can return on separate scans. Their union still has to fit the admitted slots.
    local count = record.count + (slots.revealed and slots.revealed.count or 0)
    for id in pairs(aura.ids) do
        if id and aura.byID[id] == 0 and not slots.spells[0] and not (slots.byID and slots.byID[id]) then
            return false
        end
        if id and not record.ids[id] and not (slots.revealed and slots.revealed.ids[id]) then
            count = count + 1
        end
    end
    if count > slots.size then return false end
    for id in pairs(aura.ids) do
        if id and not record.ids[id] then
            slots.revealed = slots.revealed or { ids = {}, count = 0 }
            rememberDrink(slots.revealed, id)
            if aura.byID[id] > 0 then
                slots.byID = slots.byID or {}
                slots.byID[id] = aura.byID[id]
            end
        end
    end
    return true
end

local function reconcileDrinkSlots(breakState, aura, now)
    local ids = aura and aura.ids
    local candidates, entry = breakState.qualifiedDrink, breakState.entryDrink
    if not (candidates and candidates.slots) then return end
    if entry then
        for _, expiry in pairs(entry.ids) do
            if type(expiry) == "number" and now >= expiry then return end
        end
    end
    local watching = breakState.phase == "watching"
    local matches = matchDrinkSlots(candidates, aura)
    local resolved
    if matches and not ids[false] and auras.allVisible(candidates.ids, ids) then
        -- A first Hold needs a surviving admitted ID even when the whole group is recognizable.
        if watching and entry and not entry.groupChanged and entry.count > 0
            and auras.allVisible(candidates.ids, entry.ids) then
            entry = includeDrinks(entry, ids, true, aura.byID)
        end
        candidates = includeDrinks(candidates, ids, true, aura.byID)
        candidates.slots = nil
        resolved = true
    elseif not partialDrinkIDs or (not matches
        and (not unclear or candidates.slots.possible or (aura and aura.size >= candidates.slots.size))) then
        local matched, retained = auras.matchDrinkGroup(candidates, ambiguousRetirement or aura, {}, unclear)
        if matched then
            candidates = retained
            resolved = not (retained and retained.slots)
        else
            candidates.slots = nil
            if candidates.count == 0 then candidates = nil end
        end
        if entry then entry.groupChanged = true end
    end
    breakState.qualifiedDrink, breakState.entryDrink = candidates, entry
    return resolved
end

local function disjointDrinkSpells(slots, aura)
    if not aura or slots.spells[0] or aura.spells[0] then return false end
    for spell in pairs(aura.spells) do
        if slots.spells[spell] then return false end
    end
    return true
end

local function retainUncountedDrinks(record, aura)
    -- The counted slots are gone. An exact ID from an earlier restricted scan can still match.
    record.slots = nil
    for id in pairs(record.ids) do
        if not aura.ids[id] and not (record.byID and record.byID[id]) then
            record = forgetDrink(record, id)
        end
    end
    if record and record.count > 0 then return retainDrinkIDs(record, aura) end
end

local function releaseOccupiedRetirements(record, occupiedIDs)
    if not record then return end
    if record.variants then
        local survivors = {}
        for _, branch in ipairs(record.variants) do
            survivors[#survivors + 1] = releaseOccupiedRetirements(branch, occupiedIDs) or { ids = {}, count = 0 }
        end
        return auras.alternatives(survivors, record.zone)
    end
    local revealed = record.slots and record.slots.revealed
    for _, ids in ipairs({ record.ids, revealed and revealed.ids }) do
        for id in pairs(ids) do
            if occupiedIDs[id] then
                record = expireDrink(record, id, 0)
                if not record then return end
            end
        end
    end
    return record
end

local function rememberRetiredOccupancy(record, occupiedIDs, previous)
    if not (record and occupiedIDs and next(occupiedIDs)) then return previous end
    for _, branch in ipairs(record.variants or { record }) do
        local slots = branch.slots
        if slots and slots.size > branch.count + (slots.revealed and slots.revealed.count or 0) then
            local occupied = previous or { ids = {}, count = 0 }
            local age = occupied.generation or true
            for id in pairs(occupiedIDs) do
                if rememberDrink(occupied, id) then occupied.ids[id] = age end
            end
            return occupied
        end
    end
    return previous
end

local function removeQualifiedDrink(owner, pending, id, spell, occupied)
    local entry = owner.entryDrink
    local sample = owner.samples and owner.samples.drink
    if entry and entry.histories then entry.histories[id] = nil end
    if sample and sample.histories then sample.histories[id] = nil end
    if pending then pending[id] = nil end
    owner.admittedGroup = forgetDrink(owner.admittedGroup, id)
    owner.entryDrink = forgetDrink(entry, id)
    owner.qualifiedDrink = expireDrink(owner.qualifiedDrink, id, spell, occupied)
end

local function scanAuras(now, update, prefix)
    local observedSlots, expiredDrinks, occupiedIDs, replacedIDs
    seen, unclear, observedSlots, expiredDrinks, occupiedIDs, replacedIDs, observation =
        auras.scan(now, drinkSpellObservations, update, prefix, observation and observation.otherBuffs)
    if rebuildMealIDs or observation.fullUpdate then
        observation.fullUpdate, rebuildMealIDs = true, not observation.unrestricted
        drinkSpellObservations, drinkDeadlines = nil, {}
    end
    lastOccupiedIDs = occupiedIDs
    drinkSpellObservations = auras.observeDrinkSpells(drinkSpellObservations, observedSlots, expiredDrinks, unclear)
    local owner = state
    local wasQualified = owner and owner.qualifiedDrink
    local pending = owner and owner.pendingSamples and owner.pendingSamples.drink
    local retiredOccupancy = retiredDrink and retiredDrink.occupied
    if owner or retiredDrink or next(drinkDeadlines) then
        for id, spell in pairs(expiredDrinks) do
            retiredDrink = expireDrink(retiredDrink, id, spell)
            if owner then removeQualifiedDrink(owner, pending, id, spell) end
        end
        for id in pairs(occupiedIDs) do
            replacedIDs[id] = true
            drinkDeadlines[id] = nil
            expiredDrinks[id] = 0
            if owner then removeQualifiedDrink(owner, pending, id, 0, true) end
        end
    end
    if retiredDrink and next(replacedIDs) then
        retiredDrink = releaseOccupiedRetirements(retiredDrink, replacedIDs)
        -- A spell change can predate retirement. A visible non-Drink rules out every retired Drink at its ID.
        retiredOccupancy = rememberRetiredOccupancy(retiredDrink, occupiedIDs, retiredOccupancy)
    end
    if retiredDrink then retiredDrink.occupied = retiredOccupancy end
    local seenRetired, survivors, matched, retained = auras.filterRetired(seen, unclear, observedSlots, expiredDrinks,
        retiredDrink)
    if matched then
        retiredDrink = retained
        if retiredDrink then retiredDrink.occupied = retiredOccupancy end
    end
    local eligibleIDs = seen.drink and seen.drink.ids
    -- Keep a retired Drink as a possibility when an unreadable observation could match it.
    ambiguousRetirement = seenRetired and seenRetired[false]
    partialDrinkIDs = unclear or (eligibleIDs and eligibleIDs[false]) or ambiguousRetirement
    updateDrinkDeadlines(ambiguousRetirement and ambiguousRetirement.ids or eligibleIDs, expiredDrinks, now)
    local candidates = owner and owner.qualifiedDrink
    local slots = candidates and candidates.slots
    local observed = ambiguousRetirement or seen.drink
    local resolved
    if slots and (owner.resuming or pending) and disjointDrinkSpells(slots, observed) then
        if not unclear then
            owner.qualifiedDrink = retainUncountedDrinks(candidates, observed)
            if not owner.qualifiedDrink then owner.entryDrink = nil end
            if pending then
                for id in pairs(pending) do
                    if not (owner.qualifiedDrink and owner.qualifiedDrink.ids[id]) then pending[id] = nil end
                end
            end
            resolved = true
        end
    elseif owner then
        resolved = reconcileDrinkSlots(owner, seen.drink, now)
    end
    if resolved then
        if pending then pending[false] = nil end
        local sample = owner.samples.drink
        if sample and sample.histories then sample.histories[false] = nil end
    elseif pending and pending[false] and owner.phase == "holding" and not partialDrinkIDs
        and seen.drink and seen.drink.size == 1 then
        -- Bind the pending sample to the only Drink in this complete scan.
        local id = next(eligibleIDs)
        pending[id], pending[false] = pending[id] or pending[false], nil
    end
    if not matched and not unclear and retiredDrink and retiredDrink.slots then
        if survivors == 0 then retiredDrink = nil else retiredDrink.slots.limit = survivors end
    end
    if not partialDrinkIDs then
        if not matched then
            if retiredDrink and retiredDrink.slots then
                retiredDrink.slots = nil
                retiredDrink = includeDrinks(retiredDrink, seenRetired)
            end
            retiredDrink = retainVisibleDrinks(retiredDrink, seenRetired)
        end
        if pending then
            for id in pairs(pending) do
                if not eligibleIDs or (id and not eligibleIDs[id]) then pending[id] = nil end
            end
        end
    end
    if owner then
        local sample = owner.samples and owner.samples.drink
        local histories = sample and sample.histories
        if not (owner.qualifiedDrink and owner.qualifiedDrink.slots) then
            owner.qualifiedDrink = retainDrinkIDs(owner.qualifiedDrink, seen.drink, pending, histories)
        end
        owner.entryDrink = retainDrinkIDs(owner.entryDrink, seen.drink, pending, histories)
        owner.admittedGroup = retainDrinkIDs(owner.admittedGroup, seen.drink)
    end
    if wasQualified and not owner.qualifiedDrink then
        if owner.resumeKinds then owner.resumeKinds.drink = nil end
        owner.samples.drink = nil
    end
    if owner and owner.phase == "holding" and not unclear and not seen.food then
        if owner.resumeKinds then owner.resumeKinds.food = nil end
        owner.samples.food = nil
        if owner.pendingSamples then owner.pendingSamples.food = nil end
    end
    if pending and next(pending) == nil then owner.pendingSamples.drink = nil end
    if owner and owner.pendingSamples and not next(owner.pendingSamples) then owner.pendingSamples = nil end
    return (observation.complete or observation.knownHidden) and not observation.missingIdentity
        and not observation.live and not observation.anonymous
end

local function visibleAdmission(group, aura, now)
    if not (group and aura) then return end
    local observed = ambiguousRetirement or aura
    local visible, groupExpiry, timed, identified = 0, nil, true, false
    for id, expiry in pairs(group.ids) do
        local reading = observed.ids[id]
        if reading and (expiry == true or now < expiry) then
            visible = visible + 1
            identified = identified or aura.ids[id]
            timed = timed and type(reading) == "number" and (not groupExpiry or groupExpiry == reading)
            groupExpiry = reading
        end
    end
    if identified or visible > group.retired then return true, timed and groupExpiry or nil end
end

local function qualifiedDrinkExpiry(breakState, aura, admit, now)
    if not aura then return end
    local latest = admit and aura.expires
    if admit and not latest then return true end
    local record = breakState.qualifiedDrink
    local possible = record and (record.slots or (partialDrinkIDs and not record.ids)) and math.huge or 0
    if breakState.phase == "watching" then
        record = breakState.entryDrink
        local active, expiry = visibleAdmission(breakState.admittedGroup, aura, now)
        if active and not expiry then return true end
        if expiry then latest = math.max(latest or 0, expiry) end
    end
    if record and record.ids then
        for id in pairs(record.ids) do
            local reading = aura.ids[id]
            if reading == true then return true end
            if reading then
                latest = math.max(latest or 0, reading)
            elseif partialDrinkIDs then
                local bound = type(record.ids[id]) == "number" and record.ids[id]
                possible = math.max(possible, drinkDeadlines[id] or bound or math.huge)
            end
        end
    end
    if latest then return true, possible <= latest and latest or nil end
end

local function qualifiesDrink(breakState, aura, current, maximum, setting, now)
    local admit = (aura or drinkSettings[setting]) and power.allowsDrink(current, maximum)
    if not HoldThePullDB.drinks or HoldThePullDB.manaPercent == 0 or (drinkSettings[setting] and not admit) then
        breakState.qualifiedDrink, breakState.entryDrink, breakState.admittedGroup = nil, nil, nil
        return false
    end
    local ids = aura and aura.ids
    local candidates = breakState.qualifiedDrink
    local entry = breakState.entryDrink
    local expired
    if entry then
        for id, expiry in pairs(entry.ids) do
            if type(expiry) == "number" and now >= expiry then
                candidates = expireDrink(candidates, id, 0)
                entry.groupChanged = true
                entry = forgetDrink(entry, id)
                expired = true
            end
        end
    end
    if expired then
        breakState.qualifiedDrink, breakState.entryDrink = candidates, entry
        reconcileDrinkSlots(breakState, aura, now)
        candidates, entry = breakState.qualifiedDrink, breakState.entryDrink
    end
    local watching = breakState.phase == "watching"
    local group = breakState.admittedGroup
    if group then
        for id, expiry in pairs(group.ids) do
            if type(expiry) == "number" and now >= expiry then group = forgetDrink(group, id) end
        end
    end
    if admit and ids then
        candidates = includeDrinks(candidates, ids, true, aura.byID)
        local members = ids[false] and ambiguousRetirement
        if members and not members.ids[false] then
            -- Every member was either retired or eligible at admission. A disjoint ID cannot continue it.
            candidates = includeDrinks(candidates, members.ids, true, members.byID)
            candidates.slots = nil
            if watching then
                group = includeDrinks(nil, members.ids, true, members.byID)
                group.retired = members.size - aura.size
            end
        elseif candidates.ids and ids[false] and aura.size > candidates.count then
            local byID = {}
            for id in pairs(candidates.ids) do byID[id] = candidates.byID and candidates.byID[id] end
            candidates.slots = { spells = aura.spells, size = aura.size, byID = byID,
                expired = candidates.slots and candidates.slots.expired }
        elseif candidates.slots and candidates.count >= candidates.slots.size then
            candidates.slots = nil
        end
        if watching then
            entry = includeDrinks(entry, ids, true, aura.byID)
            if not entry.ids then entry = includeDrinks(nil, ids, true, aura.byID) end
            entry.groupChanged = nil
        end
    end
    if entry then
        for id in pairs(entry.ids) do
            if drinkDeadlines[id] then entry.ids[id] = drinkDeadlines[id] end
        end
    end
    if group then
        for id in pairs(group.ids) do
            if drinkDeadlines[id] then group.ids[id] = drinkDeadlines[id] end
        end
    end
    breakState.admittedGroup = group
    breakState.qualifiedDrink, breakState.entryDrink = candidates, entry
    return qualifiedDrinkExpiry(breakState, aura, admit, now)
end

local resourceIndex = { drink = 1, food = 4 }

local function resource(readings, kind)
    local index = resourceIndex[kind]
    local current = readings[index]
    if current == nil then
        local maximum, noPool
        current, maximum, noPool = power.resource(kind)
        readings[index], readings[index + 1], readings[index + 2] = current or false, maximum, noPool
        return current, maximum, noPool
    end
    return current or nil, readings[index + 1], readings[index + 2]
end

local function resourceFull(readings, kind)
    local current, maximum = resource(readings, kind)
    return current and current == maximum
end

local function retirementSlots(record)
    if record.slots then return record.slots end
    local spells = {}
    for id in pairs(record.ids) do
        local spell = record.byID and record.byID[id] or 0
        spells[spell] = (spells[spell] or 0) + 1
    end
    return { size = record.count, spells = spells, byID = record.byID }
end

local function addAnonymousAges(ages, record, slots, generation)
    if slots.ages then
        for spell, recorded in pairs(slots.ages) do
            local list = ages[spell] or {}
            for _, age in ipairs(recorded) do list[#list + 1] = age end
            ages[spell] = list
        end
        return
    end
    local space = {}
    for spell, size in pairs(slots.spells) do space[spell] = size end
    local single = next(space)
    if next(space, single) then single = nil end
    for _, ids in ipairs({ record.ids, slots.revealed and slots.revealed.ids }) do
        for id in pairs(ids) do
            local spell = (slots.byID and slots.byID[id]) or single or 0
            if space[spell] then space[spell] = space[spell] - 1 end
        end
    end
    for spell, size in pairs(space) do
        for _ = 1, size do
            local list = ages[spell] or {}
            list[#list + 1] = generation
            ages[spell] = list
        end
    end
end

local function mergeRetirement(previousRecord, qualified, generation)
    if previousRecord and previousRecord.variants then
        local records = {}
        for index, branch in ipairs(previousRecord.variants) do
            records[index] = mergeRetirement((branch.slots or branch.count > 0) and branch, auras.copy(qualified),
                generation)
        end
        return auras.alternatives(records, previousRecord.zone)
    end
    if not qualified.ids or (previousRecord and not previousRecord.ids) then return {} end
    local added = retirementSlots(qualified)
    if added.revealed then
        includeDrinks(qualified, added.revealed.ids, true, added.byID)
        added.revealed = nil
    end
    if not previousRecord then
        qualified.slots = added
        if generation then
            added.ages = {}
            addAnonymousAges(added.ages, qualified, added, generation)
        end
        return qualified
    end
    local previous = retirementSlots(previousRecord)
    local spells, limits, size = {}, {}, 0
    for _, slots in ipairs({ previous, added }) do
        for spell, amount in pairs(slots.spells) do
            size = size + amount
            spells[spell] = (spells[spell] or 0) + amount
            limits[spell] = (limits[spell] or 0) + (slots.limits and slots.limits[spell] or amount)
        end
    end
    for id in pairs(qualified.ids) do
        if previousRecord.ids[id] then
            local spell = added.byID and added.byID[id] or 0
            if not spells[spell] then return {} end
            spells[spell], limits[spell], size = spells[spell] - 1, limits[spell] - 1, size - 1
            if spells[spell] == 0 then spells[spell], limits[spell] = nil, nil end
        end
    end
    if size > maxDrinkIDs then return {} end
    local ages
    if generation or previous.ages then
        ages = {}
        addAnonymousAges(ages, previousRecord, previous, 1)
        addAnonymousAges(ages, qualified, added, generation or 1)
    end
    local record = includeDrinks(previousRecord, qualified.ids, true, qualified.byID)
    local witness
    if added.size == qualified.count then witness = previous
    elseif previous.size + qualified.count == size then witness = added end
    record.slots = { size = size, spells = spells, byID = record.byID, ages = ages,
        expired = witness and witness.expired, possible = witness and witness.possible,
        limits = (previous.limits or added.limits) and limits }
    if previous.limit or added.limit then
        record.slots.limit = math.min(size, (previous.limit or previous.size) + (added.limit or added.size))
    end
    return record
end

local function sampledDrinkIDs(owner, previous, visible)
    local proof = owner.entryDrink or owner.qualifiedDrink
    if not proof.ids then return visible end
    if not partialDrinkIDs and auras.allVisible(visible, proof.ids) then return visible end
    local ids = {}
    for id in pairs(proof.ids) do
        if visible[id] or (partialDrinkIDs and previous and previous[id]) then ids[id] = true end
    end
    if visible[false] and (not owner.qualifiedDrink.ids or owner.qualifiedDrink.slots) then ids[false] = true end
    return ids
end

local function sampleResources(sample, kind, aura, now, event, current, maximum, admission)
    local entry = admission and admission.entryDrink
    if not (sample and sample.histories) then sample = { histories = entry and entry.histories or {} } end
    local histories, best = sample.histories, nil
    if entry then entry.histories = histories end
    local ids = admission and sampledDrinkIDs(admission, histories, aura.ids) or aura.ids
    for id in pairs(histories) do
        local spell = observation.ids[id]
        local previous = histories[id].spell
        if not ids[id] or (previous and spell and spell > 0 and spell ~= previous) then histories[id] = nil end
    end
    local continuing = next(histories) ~= nil
    for id in pairs(ids) do
        local history = histories[id]
        if history then
            observeResource(history, kind, now, event, current, maximum)
        else
            history = { current = current, maximum = maximum }
            histories[id] = history
        end
        local spell = observation.ids[id]
        if spell and spell > 0 then history.spell = spell end
        if aura.ids[id] and (not best or (history.rate and not best.rate)) then best = history end
    end
    if best then current, maximum = best.current, best.maximum end
    sample.current, sample.maximum = current, maximum
    sample.rate, sample.gainAt = best and best.rate, best and best.gainAt
    return sample, continuing
end

local function retireDrink(qualified, zone)
    local occupied = retiredDrink and retiredDrink.occupied
    local generation
    if occupied and qualified.slots and qualified.slots.size > qualified.count then
        -- Occupation excludes the anonymous capacity already retired when the ID was seen.
        generation = (occupied.generation or 1) + 1
        occupied.generation = generation
    end
    retiredDrink = mergeRetirement(retiredDrink, qualified, generation)
    if retiredDrink then
        retiredDrink.occupied = rememberRetiredOccupancy(retiredDrink, lastOccupiedIDs, occupied)
        retiredDrink.zone = zone
    end
end

local function retireWatchedDrink(owner, zone)
    local qualified = owner.qualifiedDrink
    local pending = owner.pendingSamples
    if pending and pending.drink then
        local anonymous = qualified and qualified.slots and qualified.slots.size > qualified.count
        -- A pending anonymous sample can belong to a slot already counted in this break.
        qualified = includeDrinks(qualified, pending.drink, anonymous)
        pending.drink = nil
        if not pending.food then owner.pendingSamples = nil end
    end
    if qualified then retireDrink(qualified, zone) end
    owner.admittedGroup = nil
    owner.samples.drink, owner.entryDrink, owner.qualifiedDrink = nil, nil, nil
end

local function resourceEnabled(kind)
    return HoldThePullDB[kind .. "s"] and (kind ~= "drink" or HoldThePullDB.manaPercent > 0)
end

local function recovery(breakState, now, event, setting, readings)
    local db = HoldThePullDB
    local samples = breakState.samples
    local allFull, unknown, fresh = true, false, true
    local continuing = false
    for _, kind in ipairs(auraKinds) do
        local aura, sample = seen[kind], samples[kind]
        local obscured = kind == "drink" and (ambiguousRetirement or (unclear and breakState.qualifiedDrink))
        local current, maximum
        if aura or obscured or (kind == "drink" and drinkSettings[setting]) then
            current, maximum = resource(readings, kind)
        end
        local eligible, expires
        if kind == "drink" then
            eligible, expires = qualifiesDrink(breakState, aura, current, maximum, setting, now)
            local entry = breakState.entryDrink
            if not eligible and partialDrinkIDs and entry and entry.histories then
                local pending = breakState.pendingSamples and breakState.pendingSamples.drink
                for id, history in pairs(entry.histories) do
                    if not (pending and pending[id]) then
                        observeResource(history, kind, now, event, current, maximum)
                    end
                end
            end
        elseif aura then
            eligible, expires = true, aura.expires
        end
        if kind == "drink" and breakState.phase == "watching" and breakState.qualifiedDrink
            and current and current == maximum then
            retireWatchedDrink(breakState, breakState.zone)
            eligible = false
            if aura then scanAuras(now) end
        end
        if aura and db[kind .. "s"] and eligible then
            local sameAura
            sample, sameAura = sampleResources(sample, kind, aura, now, event, current, maximum,
                kind == "drink" and breakState)
            continuing = continuing or sameAura
            samples[kind] = sample
            allFull = allFull and current and current == maximum
            unknown = unknown or current == nil
            fresh = fresh and sample.current == current and sample.maximum == maximum
            sample.expires = expires
        elseif kind == "drink" and breakState.qualifiedDrink and (aura or obscured)
            and not (breakState.pendingSamples and breakState.pendingSamples.drink)
            and (breakState.phase == "holding" or (db.foods and seen.food)) then
            -- This Drink can delay Done, but cannot start a Hold or supply a time estimate.
            samples.drink = unresolvedDrink
            allFull = allFull and current and current == maximum
        else
            if sample and unclear and not aura then unknown = true end
            samples[kind] = nil
        end
    end
    local ambiguous = partialDrinkIDs and breakState.qualifiedDrink and
        (not samples.drink or samples.drink == unresolvedDrink)
    if next(samples) and not ambiguous and not continuing then breakState.holdUntil = nil end

    local extra = breakState.estimateOnly
    breakState.estimateOnly = nil
    if breakState.phase ~= "watching" or unknown or not (db.chatTime or db.bannerCountdown) then return end
    if allFull and not (samples.food and extra) then return end
    local missing = not samples.drink and "drink" or not samples.food and "food"
    if not missing or not observation[missing] or not resourceEnabled(missing) then return samples, fresh end
    local current, maximum, noPool = resource(readings, missing)
    if noPool or (current and current == maximum) then return samples, fresh end

    -- An above-threshold Drink can delay Done without qualifying to start a Hold.
    local aura = seen[missing]
    if not current or not aura then return end
    extra = sampleResources(extra, missing, aura, now, event, current, maximum)
    extra.expires = aura.expires
    breakState.estimateOnly = extra
    return { food = samples.food or extra, drink = samples.drink or extra }, fresh
end

local function watcher(zone, channel)
    return { phase = "watching", samples = {}, zone = zone, route = channel }
end

local function watcherGroup(route)
    if route == "INSTANCE_CHAT" then return channels.senderInstance() end
    return channels.senderHome(route)
end

local function watcherRoster(route)
    if route == "INSTANCE_CHAT" then return end
    local members = channels.observeRoster(route)
    if members and #members > 0 and #members == members.count - (route == "PARTY" and 1 or 0) then
        table.sort(members)
        return table.concat(members, "\n")
    end
end

local function matchesWatcherGroup(window, route)
    if route ~= window.route then return false end
    local group = watcherGroup(route)
    if group and window.group then return group == window.group end
    return window.roster and watcherRoster(route) == window.roster
end

local function matchesWatcherMeal(window, meals)
    for kind, ids in pairs(window.meals) do
        local live = meals[kind]
        if live then
            for id, spell in pairs(ids) do
                local seenSpell = observation.ids[id]
                if live[id] and (seenSpell == spell or seenSpell == 0) then return true end
            end
        end
    end
end

local refillRequirements = { food = "needsHealth", drink = "needsMana" }

local function needsResource(tracked, kind)
    if not tracked[kind] then return false end
    local field = refillRequirements[kind]
    if tracked[field] == nil then tracked[field] = resourceEnabled(kind) end
    return tracked[field]
end

canSendDone = function(tracked)
    if deadOrGhost() then return false end
    if not tracked.refillEnd then return true end
    for _, kind in ipairs(auraKinds) do
        if needsResource(tracked, kind) then
            local current, maximum, noPool = power.resource(kind)
            if noPool then
                if not (tracked.startedWithoutMana or tracked.drinkGoneAtRefill) then return false end
            elseif not current or current ~= maximum then
                return false
            end
        end
    end
    return true
end

local function timingUncertain(before, expires, changed, continuous)
    if changed and (not before or before == 0) then return true end
    if not before or not expires then return false end
    if expires == 0 then return before > 0 end
    -- A live meal's timer can shift in either direction without a new application.
    return not continuous and expires > before + expiryTolerance
end

local function refillSourceReplaced(samples, tracked, kind)
    local visible = observation.refillIDs[kind]
    local other = observation.refillIDs[kind == "drink" and "food" or "drink"]
    local current = visible and next(visible)
    local previous = next(samples)
    local single = previous and current and previous ~= current
        and not next(samples, previous) and not next(visible, current)
    if single and tracked.ids[previous] ~= observation.ids[current] then return true end
    -- A single continuously visible spell can change IDs. Never transfer a gain across a gap or removal.
    if single and samples[previous].visible and tracked.ids[previous] > 0 and not observation.ids[previous]
        and not (observation.removed and observation.removed[previous])
        and not (observation.added and observation.added[current])
        and not (observation.otherBuffs and observation.otherBuffs[previous]) then
        local expires = observation.expires and observation.expires[current]
        local continuous = not (tracked.pendingUpdates and tracked.pendingUpdates[previous])
        if not timingUncertain(samples[previous].expires, expires, observation.changed and observation.changed[current],
            continuous) then
            samples[current], samples[previous] = samples[previous], nil
            samples[current].expires = expires or samples[current].expires
            return false
        end
    end
    local lost = not previous
    for id, sample in pairs(samples) do
        local original, spell = tracked.ids[id], observation.ids[id]
        local expires = observation.expires and observation.expires[id]
        local changed = observation.changed and observation.changed[id]
        local continuous = sample.visible and visible and visible[id]
            and not (tracked.pendingUpdates and tracked.pendingUpdates[id])
        if other and other[id] then return true end
        if not original or (observation.fullUpdate and original == 0)
            or (observation.otherBuffs and observation.otherBuffs[id])
            or (observation.removed and observation.removed[id])
            or (observation.added and observation.added[id])
            or (observation.complete and not observation.missingIdentity and not (visible and visible[id]))
            or (original > 0 and spell and spell > 0 and spell ~= original)
            or timingUncertain(sample.expires, expires, changed, continuous) then
            samples[id], lost = nil, true
        else
            sample.expires = expires or sample.expires
        end
    end
    if visible and lost then
        for id in pairs(visible) do
            if not samples[id] then return true end
        end
    end
end

local function retainRefills(owner, tracked)
    if not owner.refill then return end
    for kind, sample in pairs(owner.refill) do
        if refillSourceReplaced(sample.auras, tracked, kind) then
            -- A replacement cannot finish the break with a gain from its former companion.
            owner.refill = nil
            return
        end
    end
end

local function refillReading(sample, current, maximum, visible)
    if not current or sample.below ~= maximum then sample.below = nil end
    if current and current < maximum then
        sample.initiallyFull = false
        if visible then sample.below = maximum end
    elseif current and sample.initiallyFull == nil then
        -- A bar first seen at full can accompany a refill. It cannot prove a gain of its own.
        sample.initiallyFull = maximum
    end
    local full = current and current == maximum
    return full and (sample.below == maximum or sample.initiallyFull == maximum), full and sample.below == maximum
end

local function refillObserved(owner, tracked, readings, visibleIDs, now, event)
    local baseline = owner.refill or {}
    owner.refill = baseline
    local allFull, allAtCap, gained, possibleGain, missingSource = true, true, false, false, false
    for _, kind in ipairs(auraKinds) do
        if needsResource(tracked, kind) then
            local current, maximum, noPool = resource(readings, kind)
            local sample = baseline[kind] or { auras = {} }
            baseline[kind] = sample
            if resourceEvents[event] == kind and maximum == sample.maximum then
                -- The max event can arrive while the API still returns the old maximum.
                sample.maxEventAt = now
            end
            if sample.maxEventAt == now then
                allFull, allAtCap = false, false
            else
                sample.maxEventAt = nil
                sample.current, sample.maximum, sample.noPool = current, maximum, noPool
                allAtCap = allAtCap and (noPool or (current and current == maximum))
                -- A resource whose aura has gone still needs to be full, but only a live aura can prove a gain.
                local ready = refillReading(sample, current, maximum, visibleIDs ~= nil)
                local ids = visibleIDs and visibleIDs[kind]
                if ids then
                    ready = false
                    for id in pairs(ids) do
                        if tracked.ids[id] and not sample.auras[id] then
                            local expires = observation.expires and observation.expires[id]
                            sample.auras[id] = { expires = expires }
                        end
                    end
                end
                local sawSource
                for id, aura in pairs(sample.auras) do
                    local visible = ids and ids[id] and observation.ids[id] == tracked.ids[id]
                    aura.visible = visible
                    local filled, refilled = refillReading(aura, current, maximum, visible)
                    possibleGain = possibleGain or refilled
                    if visible then
                        sawSource = true
                        local pending = tracked.pendingUpdates and tracked.pendingUpdates[id]
                        if current and current < maximum and pending then
                            -- This reading belongs to the updated meal, even if its new duration is still hidden.
                            aura.expires = nil
                        end
                        ready = ready or filled
                        local eligible = resourceEnabled(kind)
                            or not (pending or (tracked.disabledRefills and tracked.disabledRefills[id]))
                        gained = gained or (refilled and eligible and not (pending and aura.expires))
                    end
                end
                missingSource = missingSource or (current and current < maximum and not sawSource)
                allFull = allFull and (noPool or ready)
            end
        end
    end
    return allFull and gained, missingSource or (allAtCap and possibleGain)
end

local function activeRefill(owner)
    return state == owner and owner.phase == "holding" and owner.delivery and not owner.delivery.interrupted
        and not (saved or leaving or loading or owner.signalEnd or owner.doneAt) and HoldThePullDB.ready
end

local function watchRefill(owner, now)
    if owner.refillCheck or not activeRefill(owner) then return end
    -- An unreadable update to this meal can extend it past its last known expiry.
    local expiry = not owner.delivery.tracked.pendingUpdates and owner.expiry
    if expiry and now >= expiry then return end
    local at = math.min(now + refillCheckInterval, expiry or math.huge)
    owner.refillCheck = true
    C_Timer.After(at - now, function()
        owner.refillCheck = nil
        if not activeRefill(owner) then return end
        local checkedAt = GetTime()
        local combat = playerCombat()
        if unsafe(combat) then
            owner.refill, owner.refillUnconfirmed = nil, nil
            if combat == nil then watchRefill(owner, checkedAt) end
            return
        end
        local tracked, readings, changed = owner.delivery.tracked, {}, false
        for _, kind in ipairs(auraKinds) do
            if needsResource(tracked, kind) then
                local current, maximum, noPool = resource(readings, kind)
                local last = owner.refill and owner.refill[kind]
                changed = changed or not last or last.maxEventAt ~= nil
                    or current ~= last.current or maximum ~= last.maximum or noPool ~= last.noPool
            end
        end
        -- Unchanged bars only need another aura scan when evidence was hidden or the meal may have renewed.
        if changed or owner.refillUnconfirmed or (owner.expiry and checkedAt >= owner.expiry) then
            refresh("TIMER", nil, nil, readings)
        end
        watchRefill(owner, checkedAt)
    end)
end

local function observeMealExpiry(owner, tracked)
    if not observation.live then return end
    owner.sawLiveMeal = true
    local latest
    for id in pairs(observation.ids) do
        local expires = observation.expires and observation.expires[id]
        local live = (observation.refillIDs.drink and observation.refillIDs.drink[id])
            or (observation.refillIDs.food and observation.refillIDs.food[id])
        if not expires or (live and expires == 0) then
            owner.expiry = nil
            return
        end
        if expires > 0 then latest = math.max(latest or expires, expires) end
    end
    if observation.anonymous then
        owner.expiry = nil
    elseif auras.allVisible(tracked.ids, observation.ids) then
        owner.expiry = latest
    elseif latest and owner.expiry then
        owner.expiry = math.max(owner.expiry, latest)
    end
end

local function mealsVisible(tracked)
    return observation.reachedEnd and not observation.anonymous and not observation.missingIdentity
        and auras.allVisible(tracked.ids, observation.ids)
end

local function observeMealChanges(tracked)
    local disabled = tracked.disabledRefills
    if disabled then
        for id in pairs(disabled) do
            if not observation.ids[id] and (not tracked.ids[id]
                or (observation.complete and not observation.missingIdentity)
                or (observation.removed and observation.removed[id])
                or (observation.otherBuffs and observation.otherBuffs[id])) then disabled[id] = nil end
        end
    end
    local newIdentity = observation.anonymous and not tracked.anonymous
    local refreshed = false
    if observation.anonymousSpells then
        local knownSpells = {}
        for _, spell in pairs(tracked.ids) do knownSpells[spell] = true end
        for spell in pairs(tracked.anonymousSpells or {}) do knownSpells[spell] = true end
        if not knownSpells[0] and not auras.allVisible(observation.anonymousSpells, knownSpells) then
            newIdentity = true
        end
    end
    local uncertain = not observation.complete or observation.missingIdentity
    for id, spell in pairs(observation.ids) do
        local original = tracked.ids[id]
        local before = tracked.signalExpires and tracked.signalExpires[id]
        local expires = observation.expires and observation.expires[id]
        if not expires or (original and original > 0 and spell == 0) then uncertain = true end
        local changed = (observation.changed and observation.changed[id])
            or (tracked.pendingUpdates and tracked.pendingUpdates[id])
        local kind = observation.refillIDs.drink and observation.refillIDs.drink[id] and "drink"
            or observation.refillIDs.food and observation.refillIDs.food[id] and "food"
        local different = not original or (original > 0 and spell > 0 and spell ~= original)
            or (observation.added and observation.added[id])
        local renewal = kind and timingUncertain(before, expires, changed)
        newIdentity = newIdentity or different
        if renewal or (kind and expires and before == nil) then refreshed = true end
        if different or renewal then
            if kind and resourceEnabled(kind) then
                tracked[refillRequirements[kind]] = true
                if disabled then disabled[id] = nil end
            elseif kind then
                disabled = disabled or {}
                disabled[id] = true
            end
        end
    end
    tracked.disabledRefills = disabled and next(disabled) and disabled or nil
    return newIdentity, refreshed, uncertain
end

local function watchFirstRefill(owner, readings, event, now)
    if not observation.live then
        owner.refill, owner.refillTracked = nil, nil
        return
    end
    local tracked = owner.refillTracked or { ids = {} }
    retainRefills(owner, tracked)
    local _, readable = auras.observeEnd(tracked, observation, event == "UNIT_AURA", GetServerTime() - now)
    for id, spell in pairs(observation.ids) do
        if spell == 0 or not (observation.expires and observation.expires[id]) then readable = false end
    end
    if readable and mealsVisible(tracked) then
        owner.refillTracked = tracked
        refillObserved(owner, tracked, readings, observation.refillIDs, now, event)
    else
        owner.refill, owner.refillTracked = nil, nil
    end
end

local function deferFinish(delivery)
    delivery.waitingFrame = true
    C_Timer.After(0, function()
        delivery.waitingFrame = nil
        if delivery.recheck then refresh("TIMER") end
    end)
end

local function checkEnd(owner, readings, event, now, combat)
    local delivery = owner.delivery
    owner.endConfirmed = nil
    if delivery.interrupted then
        if observation.live or observation.anonymous then delivery.interruptPending = nil end
        if not delivery.interruptPending then
            owner.endConfirmed = true
            return
        end
        local ended, readable = auras.observeEnd(delivery.tracked, observation, event == "UNIT_AURA")
        owner.endConfirmed = ended or (readable and auras.mealExpired(observation))
        return
    end
    -- Start a new refill baseline after combat. A change across the fight proves no meal gain.
    if combat ~= false then owner.refill, owner.refillUnconfirmed = nil, nil end
    local tracked = delivery.tracked
    retainRefills(owner, tracked)
    local moved = event == "PLAYER_STARTED_MOVING" and not delivery.waitingFrame and combat == false
    local newIdentity, refreshed, finishUncertain = observeMealChanges(tracked)
    if owner.signalEnd and finishUncertain and not tracked.anonymous and not tracked.pendingUpdates then
        -- A new gap breaks continuity. Keep the queued finish until its source can be checked again.
        owner.refill = nil
    end
    if owner.signalEnd and (observation.drink or observation.food) and (newIdentity or refreshed) then
        owner.phase, owner.samples = "holding", {}
        tracked.refillEnd = nil
        owner.signalEnd, owner.rearm, owner.doneAt = nil, nil, nil
    end
    if (owner.signalEnd or moved or observation.live)
        and (observation.missingIdentity or (not observation.complete and not observation.removed)) then
        -- A partial scan can hide a second drink, including on the first scan after reload.
        tracked.anonymous = true
    end
    local expiryClockOffset = not owner.signalEnd and (tracked.clockOffset or GetServerTime() - now)
    local ended, spellsReadable = auras.observeEnd(tracked, observation, event == "UNIT_AURA", expiryClockOffset)
    if spellsReadable then observeMealExpiry(owner, tracked) end
    local clearScan = spellsReadable and observation.complete and not observation.missingIdentity
    -- A partial first scan after loading can hide a meal that started while we were away.
    local expired = spellsReadable and not ended and (clearScan or (owner.sawLiveMeal and not owner.pendingSamples))
        and auras.mealExpired(observation)
    -- A refresh can remove the last meal and add its replacement in separate events.
    if ended and observation.removed and not delivery.waitingFrame and not owner.auraCleared then
        for id in pairs(observation.removed) do
            if tracked.ids[id] then
                deferFinish(delivery)
                delivery.recheck = true
                break
            end
        end
    end
    if observation.live or observation.anonymous then owner.combatLoss = nil end
    if (combat == true or owner.combatLoss) and (ended or expired) and owner.phase == "holding"
        and not (owner.auraCleared or owner.doneAt or owner.signalEnd) then
        if delivery.waitingFrame then
            -- The loss was in combat. Recheck that the meal stays gone on the next frame.
            owner.combatLoss = true
            delivery.recheck = true
            return
        end
        delivery.interrupted = true
        delivery.interruptPending = not delivery.bannerOnly and HoldThePullDB.announceInterrupted or nil
        owner.endConfirmed, owner.auraCleared = true, true
        return
    end
    if combat and not (owner.doneAt or owner.signalEnd) then return end
    if owner.signalEnd and observation.live
        and (tracked.anonymous or not auras.allVisible(tracked.ids, observation.ids)) then
        finishUncertain = true
    end
    local visible = spellsReadable and observation.live
    local allKinds = (observation.drink or not needsResource(tracked, "drink"))
        and (observation.food or not needsResource(tracked, "food"))
    if (owner.phase == "holding" and not owner.signalEnd) or (expired and tracked.refillEnd) then
        if (expired and not combat) or ended then
            local natural = expired or (owner.expiry and now >= owner.expiry - expiryTolerance)
            local endedAt = math.min(now, owner.expiry or now)
            owner.doneAt = owner.doneAt or (natural and endedAt + naturalFinishDelay or 0)
        elseif observation.live then
            owner.doneAt = nil
        end
        local checkAt = owner.doneAt or (owner.expiry and owner.expiry + naturalFinishDelay)
        if checkAt and now < checkAt then waitUntil(checkAt) end
    end
    if combat == nil then return end
    local full, needsSource
    if not combat and (owner.phase == "holding" or owner.signalEnd) then
        local sources = visible and observation.refillIDs or nil
        full, needsSource = refillObserved(owner, tracked, readings, sources, now, event)
        full = full and (clearScan or (allKinds and not owner.pendingSamples))
    end
    owner.refillUnconfirmed = needsSource and (finishUncertain or not spellsReadable) and not full or nil
    delivery.recheck = delivery.waitingFrame and (ended or full) or nil
    if ended and delivery.waitingFrame then return end
    if ended then owner.auraCleared = true end
    local observedMove = moved and (ended or (visible and auras.allVisible(tracked.ids, observation.ids)))
    local confirmedSignal = not delivery.waitingFrame and (full or observedMove)
    -- A known meal can refresh before this move even when its companion still needs a recheck.
    local hiddenMove = moved and not clearScan and next(tracked.ids) and (visible or not newIdentity)
    if confirmedSignal or hiddenMove then
        -- Keep the original finish reason until the meal changes.
        if not owner.signalEnd or tracked.pendingUpdates then
            tracked.refillEnd = full and not moved or nil
            tracked.drinkGoneAtRefill = tracked.refillEnd and tracked.drink and clearScan
                and not observation.drink or nil
        end
        if tracked.pendingUpdates then
            tracked.signalExpires = tracked.signalExpires or {}
            tracked.clockOffset = tracked.clockOffset or GetServerTime() - now
            for id in pairs(tracked.pendingUpdates) do
                -- The first readable expiry belongs to the update that preceded this finish.
                tracked.signalExpires[id] = false
            end
            tracked.pendingUpdates = nil
        end
        owner.signalEnd, owner.doneAt = true, nil
        if confirmedSignal then
            if not full then owner.refill = nil end
            finishUncertain = nil
        end
    end
    local mana, _, noManaPool
    if tracked.drink then mana, _, noManaPool = resource(readings, "drink") end
    local expiredAfterGrace = expired and owner.doneAt and now >= owner.doneAt
    if expiredAfterGrace then owner.auraCleared = true end
    owner.endConfirmed = owner.signalEnd and ((visible and not finishUncertain) or ended)
        or ((ended and owner.auraCleared or expiredAfterGrace)
        and (not needsResource(tracked, "food") or resource(readings, "food") ~= nil)
        and (not needsResource(tracked, "drink") or mana ~= nil or noManaPool))
    if not combat and not owner.endConfirmed then watchRefill(owner, now) end
end

local function continuesAfterLoading(id, sample, after)
    if after then
        if sample.savedFood then return true end
        if id and after.ids[id] then
            local spell = observation.ids[id]
            return not (sample.spell and spell and spell > 0 and spell ~= sample.spell)
        end
        if not id or after.ids[false] then return nil end
    end
    if not unclear then return false end
end

local function queueSamples(owner, kind, ids, histories)
    local pending = owner.pendingSamples
    local entries = kind == "drink" and owner.entryDrink and owner.entryDrink.ids
    local candidates, count = pending[kind] or {}, 0
    for id in pairs(candidates) do
        if id then count = count + 1 end
    end
    for id in pairs(ids) do
        local key = count < maxDrinkIDs and id or false
        if not candidates[id] and not candidates[key] then
            local history = histories and histories[id] or {}
            history.holdUntil = owner.holdUntil
            history.expiry = entries and entries[id]
            -- A successor can replace the owed Done only if its Drink still qualified on return.
            history.refreshOnMatch = owner.resuming and not owner.predecessor
            candidates[key] = history
            if key then count = count + 1 end
        end
    end
    pending[kind] = candidates
end

local function resumeSamples(owner, now, event, setting, confirmedZone, readings)
    local db = HoldThePullDB
    local pendingUntil
    -- Keep the sample history across incomplete scans and additional loading screens.
    for kind, sample in pairs(owner.samples) do
        if sample.histories then
            queueSamples(owner, kind, sample.histories, sample.histories)
        end
        owner.samples[kind] = nil
    end
    if owner.phase == "watching" then
        local entry = owner.entryDrink
        if owner.resuming and owner.holdUntil and entry and entry.ids and next(entry.ids) then
            -- Keep qualified Drink candidates from entry even after the mana sample becomes unusable.
            queueSamples(owner, "drink", entry.ids, entry.histories)
        end
        owner.holdUntil = nil
    end
    for kind, candidates in pairs(owner.pendingSamples) do
        local enabled = db[kind .. "s"] and (kind == "food" or (db.manaPercent > 0
            and (not drinkSettings[setting] or power.allowsDrink(resource(readings, kind)))))
        if enabled then
            for id, sample in pairs(candidates) do
                local continues = continuesAfterLoading(id, sample, seen[kind])
                if type(sample.expiry) == "number" and now >= sample.expiry
                    and (not sample.refreshOnMatch or (continues and not drinkDeadlines[id])) then
                    continues = false
                elseif continues and not confirmedZone and kind == "drink" then
                    sample.expiry = drinkDeadlines[id] or sample.expiry
                end
                if continues == nil or (continues and not confirmedZone) then
                    if owner.phase == "watching" then
                        pendingUntil = math.min(pendingUntil or math.huge, sample.holdUntil)
                    end
                    observeResource(sample, kind, now, event, resource(readings, kind))
                else
                    if continues then
                        local active = owner.samples[kind] or { histories = {} }
                        sample.savedFood = nil
                        active.histories[id] = sample
                        owner.samples[kind] = active
                        if kind == "drink" then
                            local matched = { [id] = true }
                            local byID = seen.drink and seen.drink.byID
                            owner.qualifiedDrink = includeDrinks(owner.qualifiedDrink, matched, false, byID)
                            if owner.phase == "watching" then
                                owner.entryDrink = includeDrinks(owner.entryDrink, matched, false, byID)
                                if not owner.entryDrink.ids then
                                    owner.entryDrink = includeDrinks(nil, matched, false, byID)
                                end
                                owner.entryDrink.ids[id] = drinkDeadlines[id] or true
                            end
                        end
                        if owner.phase == "watching" then
                            owner.holdUntil = math.min(owner.holdUntil or math.huge, sample.holdUntil)
                        end
                    elseif kind == "drink" then
                        owner.entryDrink = forgetDrink(owner.entryDrink, id)
                        owner.qualifiedDrink = forgetDrink(owner.qualifiedDrink, id)
                    end
                    candidates[id] = nil
                end
            end
        end
        if not enabled or next(candidates) == nil then owner.pendingSamples[kind] = nil end
    end
    if not next(owner.pendingSamples) then owner.pendingSamples = nil end
    return pendingUntil
end

local function resumeWatcher(owner, now, event, setting, confirmedZone, readings)
    owner.pendingSamples = owner.pendingSamples or {}
    local pendingUntil = resumeSamples(owner, now, event, setting, confirmedZone, readings)
    local watchedDrink = owner.samples.drink or (owner.pendingSamples and owner.pendingSamples.drink)
    if (watchedDrink or owner.qualifiedDrink) and resourceFull(readings, "drink") then
        retireWatchedDrink(owner, owner.zone)
        if not owner.samples.food and not owner.pendingSamples then return end
    end
    owner.resuming = not confirmedZone or nil
    if not owner.pendingSamples then
        owner.proofRetryUntil = nil
    elseif not next(owner.samples) then
        waitForSampleProof(owner, now, pendingUntil)
    end
    return owner
end

local function waitingForRecovery(owner, readings)
    if owner.pendingSamples then
        for kind in pairs(owner.pendingSamples) do
            if not owner.samples[kind] and not resourceFull(readings, kind) then return true end
        end
    end
end

local function serverDeadline(at, now)
    if at then return at > now and GetServerTime() + (at - now) or 0 end
end

local function localDeadline(at, monotonicAt)
    if not isSecret(at) and type(at) == "number" then
        local now, serverNow = GetTime(), GetServerTime()
        local remaining = at - serverNow
        if remaining <= naturalFinishDelay then
            -- The server clock rounds to seconds. Retain the precise deadline on the same client clock.
            if at > 0 and not isSecret(monotonicAt) and type(monotonicAt) == "number"
                and monotonicAt <= now + naturalFinishDelay and math.abs((monotonicAt - now) - remaining) < 1 then
                return math.max(now, monotonicAt)
            end
            return now + math.max(0, remaining)
        end
    end
end

local function observeDeferred(pending, readings, event, now, combat)
    local delivery = pending.delivery
    local previousDeadline = pending.doneAt
    if not delivery.interrupted and pending.auraCleared and (observation.live or observation.anonymous) then
        delivery.tracked = { ids = {} }
        pending.signalEnd, pending.auraCleared, pending.refill, pending.doneAt = nil, nil, nil, nil
        pending.expiry, pending.sawLiveMeal = nil, nil
    end
    checkEnd(pending, readings, event, now, combat)
    delivery.tracked.breakExpiry = pending.expiry or false
    delivery.signalEnd, delivery.auraCleared = pending.signalEnd, pending.auraCleared
    if previousDeadline ~= pending.doneAt then
        delivery.doneAt, delivery.doneServerAt = pending.doneAt, serverDeadline(pending.doneAt, now)
    end
end

local function observe(event, setting, update, readings)
    local rosterCheck = rosterEvents[event]
    local idleDrinkUpdate = not state and seen.drink and (gainEvents[event] or resourceEvents[event]) == "drink"
    local scan = scanEvents[event] or rosterCheck or idleDrinkUpdate or next(suspendedFinishes)
        or (state and state.delivery)
    local boundary = boundaries[event]
    local db = HoldThePullDB
    local currentDelivery = state and state.delivery
    if not groupEvents[event] and (next(suspendedFinishes)
        or (currentDelivery and (currentDelivery.markerRoute or currentDelivery.route) == "INSTANCE_CHAT")) then
        channels.observeInstanceRoster(currentDelivery, channels.instanceMembership(), suspendedFinishes)
    end
    if not state and not scan and not (retiredDrink and boundary) then return end
    if not state and event == "SETTINGS" and not next(suspendedFinishes) then return end
    if state and state.phase == "finished" and not state.delivery and not state.rearm
        and not scan and not boundaries[event] then return end

    local prefix
    if event == "UNIT_AURA" and not state and not retiredDrink and not next(suspendedFinishes)
        and not next(seen) and not drinkSpellObservations and not next(drinkDeadlines) then
        local ok
        ok, prefix = pcall(auras.mealPrefix)
        if not ok or not prefix then return end
    end
    local channel = channels.route()
    local rosterChanged
    if rosterCheck or event == "PLAYER_ENTERING_WORLD" then rosterChanged = refreshRoster(channel) end
    local unchangedRoster = event == "GROUP_ROSTER_UPDATE" and not rosterChanged
    if unchangedRoster and not state and not next(suspendedFinishes) then return end
    local now, combat = GetTime(), playerCombat()
    readings = readings or {}
    local zone, zoneReadable = channels.zone()
    local zoneEnabled = channels.zoneEnabled(zone)
    if state and state.phase == "watching" and not state.watchWindow and channel and not boundary then
        if not state.route then state.route, unchangedRoster = channel, false end
        state = state.route == channel and state or nil
        if not state then scan = true end
    end
    local resourceScan = state and (gainEvents[event] or resourceEvents[event])
    local scanned = scan or boundary or resourceScan
    if zone then
        drinkSpellObservations = zone == drinkSpellZone and drinkSpellObservations or nil
        lastOccupiedIDs = zone == drinkSpellZone and lastOccupiedIDs or nil
        drinkSpellZone = zone
        if retiredDrink then retiredDrink = zone == retiredDrink.zone and retiredDrink or nil end
    end
    local auraGap = scanned and scanAuras(now, update, prefix)
    local previousHome
    if scanned then
        local active = observation.live or observation.anonymous
        local dead = (currentDelivery or next(suspendedFinishes)) and deadOrGhost()
        local completedHomes
        for key, pending in pairs(suspendedFinishes) do
            if (not dead or pending.delivery.interrupted) and finishEnabled(pending.delivery) then
                observeDeferred(pending, readings, event, now, combat)
                local home = pending.delivery.home
                if pending.endConfirmed and (pending.delivery.markerRoute or not home
                    or channels.senderHome(channel) == home)
                    and not (state and state.delivery and state.delivery.waitingFrame) then
                    finishDelivery(pending, channel, zoneEnabled, now)
                end
            else
                pending.delivery = nil
            end
            if not pending.delivery or (pending.delivery.homeDone and key ~= audienceKey(pending.delivery)) then
                suspendedFinishes[key], savedHomeFinishes[key] = nil, nil
                if pending.delivery then
                    completedHomes = completedHomes or {}
                    completedHomes[#completedHomes + 1] = pending
                end
            end
        end
        if completedHomes then
            for _, pending in ipairs(completedHomes) do suspendFinish(pending) end
        end
        if state and state.delivery then
            if dead and not state.delivery.interrupted and not (combat and state.phase == "holding") then
                state.delivery, state.signalEnd = nil, nil
                stop(true)
            elseif active and state.auraCleared then
                previousHome = state.delivery.home
                channels.inDeliveryHome(state.delivery)
                if finishEnabled(state.delivery) then
                    local pending = { delivery = state.delivery, zone = state.zone, auraCleared = true }
                    suspendFinish(pending)
                    observeDeferred(pending, readings, event, now, combat)
                end
                state = nil
            else
                checkEnd(state, readings, event, now, combat)
            end
        end
    end
    if not state and not next(seen) then return end
    local watchWindow = state and state.watchWindow
    if watchWindow and not boundary and db.enabled and not unsafe(combat) then
        if not zoneReadable then return end
        if state.zone == zone and matchesWatcherMeal(watchWindow, observation.refillIDs) then
            if not matchesWatcherGroup(watchWindow, channel) then return end
        elseif state.zone ~= zone or not unclear then
            state, watchWindow = watcher(zone, channel), nil
        else
            return
        end
    end
    if state and state.phase == "watching" and state.holdUntil then
        if not zoneReadable then state.resuming = true end
        local food = state.samples.food
        if food and unclear and not seen.food then
            state.pendingSamples = state.pendingSamples or {}
            queueSamples(state, "food", food.histories, food.histories)
            state.samples.food = nil
        end
    end
    local resuming = state and state.resuming
    local checkingSamples = state and state.pendingSamples
    local delivery = state and state.delivery
    local routeChanged = delivery and channel and channel ~= delivery.route
    local sameZone = state and state.zone == zone
    local zoneChanged = (resuming or checkingSamples) and state.zone and zone and not sameZone
    local homeChanged = delivery and not channels.inDeliveryHome(delivery)
        and not (delivery.home and delivery.needsName)
    local zoneBlocked = (zoneReadable or not (resuming or checkingSamples)) and not zoneEnabled
    local cleared = scanned and not partialDrinkIDs and not next(seen)
    local interrupted = boundary or not db.enabled or unsafe(combat)
        or zoneBlocked or channel == "LOCAL"
    if (resuming or checkingSamples) and state.phase == "watching" and not boundary then
        if interrupted or zoneChanged then
            state = nil
        elseif not scanned then
            return
        else
            state = resumeWatcher(state, now, event, setting, zoneReadable, readings)
            if not state then wakeAt = nil end
            if not zoneReadable then return end
        end
    end
    if state and state.phase == "holding" then
        if state.endConfirmed then
            stop(not state.auraCleared, state.doneAt)
            if state.auraCleared then state.rearm = "clear" end
        elseif interrupted or routeChanged or homeChanged or not zoneReadable then
            return
        else
            state.resuming = nil
        end
    elseif state and state.phase == "watching" and boundary then
        stop(true)
    end
    local rearmed
    if state and state.phase == "finished" then
        if state.auraCleared or auraGap
            or (not state.signalEnd and state.rearm == "awaiting-clear" and cleared) then state.rearm = "clear" end
        finishDelivery(state, channel, zoneEnabled, now)
        if state.delivery and state.delivery.homeDone then
            suspendFinish({ delivery = state.delivery, zone = state.zone, expiry = state.expiry,
                signalEnd = state.signalEnd, auraCleared = state.auraCleared })
            state.delivery = nil
        end
        if state.delivery or state.rearm ~= "clear" then return end
        state, rearmed = nil, true
    end
    if interrupted then
        state = nil
        return
    end
    if unchangedRoster and not (state and state.phase == "holding") then return end
    if not zoneEnabled then return end
    if not next(seen) and not state then return end

    if not state then
        state = watcher(zone, channel)
        state.previousHome = previousHome
    end
    if state.phase == "watching" and not state.route then return end
    if state.phase == "watching" and state.predecessor == nil and next(suspendedFinishes) and channel then
        local key = audienceKey({ route = channel, home = channels.senderHome(channel),
            instance = channels.senderInstance() })
        state.predecessor = suspendedFinishes[key] ~= nil
    end
    if state.phase == "holding" and state.pendingSamples then
        resumeSamples(state, now, event, setting, true, readings)
    end
    local estimates, fresh = recovery(state, now, event, setting, readings)
    state.resumeKinds = nil
    if state.phase == "holding" then return end
    if scanned then watchFirstRefill(state, readings, event, now) end
    if state.qualifiedDrink and not next(state.samples) then return end
    local pendingRecovery = waitingForRecovery(state, readings)
    if not next(state.samples) then
        if state.pendingSamples then
            state.holdUntil = nil
            return
        end
        if pendingRecovery then return end
        state, wakeAt = nil, nil
        return
    end

    if watchWindow and matchesWatcherMeal(watchWindow, {
        drink = state.samples.drink and state.samples.drink.histories,
        food = state.samples.food and state.samples.food.histories,
    }) then
        state.holdUntil = watchWindow.deadline
    end
    state.holdUntil = state.holdUntil or now + holdTimeLimit
    if event == "SETTINGS" and not rearmed then return end
    announce(state, channel, zone, now, estimates, fresh, pendingRecovery, readings)
end

local function showOwnBanner(delivery, seconds)
    local db = HoldThePullDB
    if db.sendBanner and delivery.route == "PARTY" then
        local name = channels.displayName("player") or strings.enUS.fallbackPlayer
        addon.banner.show(strings.warningMessage(name, db.bannerCountdown and seconds))
    end
end

local function commitHold(candidate, delivery, zone, now, readings)
    local channel = delivery.route
    channels.admitDelivery(delivery)
    local key = audienceKey(delivery)
    suspendedFinishes[key], savedHomeFinishes[key] = nil, nil
    if candidate.previousHome ~= delivery.home then delivery.previousHome = candidate.previousHome end
    -- Inferred members from before this Hold can turn a newly readable slot into a false departure.
    rosterRoute, rosterMembers = channel, channels.observeRoster(channel)
    state = candidate
    state.entryDrink = nil
    state.watchWindow = nil
    state.phase, state.delivery, state.zone = "holding", delivery, zone
    delivery.tracked = { ids = {} }
    local _, spellsReadable = auras.observeEnd(delivery.tracked, observation, false, GetServerTime() - now)
    if spellsReadable then observeMealExpiry(state, delivery.tracked) end
    if state.expiry then waitUntil(state.expiry + naturalFinishDelay) end
    state.refillTracked = nil
    local sources = spellsReadable and observation.refillIDs or nil
    delivery.recheck = refillObserved(state, delivery.tracked, readings, sources, now) or nil
    delivery.tracked.startedWithoutMana = state.refill.drink and state.refill.drink.noPool
    deferFinish(delivery)
    watchRefill(state, now)
end

announce = function(candidate, channel, zone, now, estimates, fresh, pendingRecovery, readings)
    local pending = suspendedFinishes[unnamedHome]
    local lostHome = pending and pending.delivery.laterHomes and pending.delivery.laterHomes[""]
    if pending and not lostHome and (channel == "PARTY" or channel == "RAID")
        and not channels.senderHome(channel) then return end
    local db = HoldThePullDB
    local chatSeconds, bannerSeconds, waiting
    if estimates then
        chatSeconds, bannerSeconds, waiting = timing.estimate(estimates, now, candidate.holdUntil)
        -- A Drink past its observed deadline still awaits a possible refresh, but has no current qualification.
        local unmeasured = pendingRecovery and (candidate.qualifiedDrink or candidate.pendingSamples.food)
        if not fresh or unmeasured then chatSeconds, bannerSeconds = nil, nil end
    end
    local waitForEstimate = waiting and now < candidate.holdUntil and candidate.holdUntil
    local delivery, result, readyAt = comms.hold(channel, chatSeconds, bannerSeconds, candidate.markerAttempted,
        waitForEstimate)
    if not delivery then
        if result ~= nil then candidate.markerAttempted = true end
        if readyAt then waitUntil(readyAt) end
        return
    end
    if delivery.retryOnly then
        candidate.markerAttempted = true
    else
        commitHold(candidate, delivery, zone, now, readings)
        showOwnBanner(delivery, bannerSeconds)
    end
    if delivery.retry then
        C_Timer.After(1, function()
            local retryReadings = {}
            refresh("TIMER", nil, nil, retryReadings)
            local currentZone = channels.zone()
            local sameHold = delivery.retryOnly and candidate.phase == "watching" and next(candidate.samples)
                or candidate.phase == "holding" and candidate.delivery == delivery
            local active = state == candidate and sameHold and channels.route() == channel
                and not (saved or leaving or loading or candidate.signalEnd or candidate.endConfirmed
                    or candidate.doneAt or delivery.interrupted or unsafe(playerCombat()))
                and db.enabled and currentZone == zone and channels.zoneEnabled(zone) and observation.live
            if comms.retryHold(delivery, active) then
                if delivery.retryOnly then
                    commitHold(candidate, delivery, zone, GetTime(), retryReadings)
                    showOwnBanner(delivery, bannerSeconds)
                end
                save()
            end
        end)
    end
end

local function pendingDrinkIDs(candidates)
    if candidates[false] then return true end
    local ids = {}
    for id in pairs(candidates) do ids[id] = true end
    return ids
end

local function saveWatchWindow()
    if not state or state.phase ~= "watching" or not state.route or not state.zone then return end
    if state.watchWindow then return state.watchWindow end
    local meals, deadline = {}, state.holdUntil
    for _, kind in ipairs(auraKinds) do
        local sample = state.samples[kind]
        local histories = sample and sample.histories
        local pending = state.pendingSamples and state.pendingSamples[kind]
        local ids = {}
        for id, history in pairs(histories or {}) do
            if id and history.spell then ids[id] = history.spell end
        end
        for id, history in pairs(pending or {}) do
            if id and history.spell then
                ids[id] = history.spell
                deadline = math.min(deadline or math.huge, history.holdUntil)
            end
        end
        if next(ids) then meals[kind] = ids end
    end
    if not deadline or not next(meals) then return end
    local route = state.route
    local group, roster = watcherGroup(route), watcherRoster(route)
    if not group and not roster then return end
    local now = GetTime()
    return { route = route, zone = state.zone, group = group, roster = roster, meals = meals,
        deadline = deadline, clock = now, offset = GetServerTime() - now }
end

save = function(watchWindow)
    if saved then return end
    local db = HoldThePullDB
    local previous = db.resumeBreak
    local watching = not state or state.phase == "watching"
    local homeFinishes = next(savedHomeFinishes) and savedHomeFinishes or nil
    if watching and not homeFinishes and not retiredDrink and not watchWindow then
        if previous then db.resumeBreak = nil end
        return
    end

    local delivery = not watching and state.delivery or nil
    if delivery then delivery.tracked.breakExpiry = state.expiry or false end
    local route = delivery and delivery.route
    local markerRoute, markerInstance = delivery and delivery.markerRoute, delivery and delivery.markerInstance
    local markerRoster = delivery and delivery.markerRoster
    local marker = delivery and delivery.marker
    if (markerRoute or route) == "INSTANCE_CHAT" and not (markerInstance or markerRoster) then marker = nil end
    local bannerOnly = delivery and delivery.bannerOnly
    local native = delivery and delivery.native
    local interrupted = delivery and delivery.interrupted
    local home, away = delivery and delivery.home, delivery and delivery.away
    local instance = delivery and delivery.instance
    local pendingInstanceJoin = instance and not away and channels.pendingInstanceJoin() or nil
    local currentHome, departedHome = channels.homeHistory()
    local afterHome, laterHomes = delivery and delivery.afterHome, delivery and delivery.laterHomes
    local zone = delivery and state.zone
    local doneAt, auraCleared = delivery and state.doneAt, delivery and state.auraCleared
    local finished = watching or state.phase == "finished"
    local rearm = watching and "clear" or state.rearm
    local kinds = not finished and (state.resumeKinds or state.samples) or nil
    local drink, food = kinds and kinds.drink and true, kinds and kinds.food and true
    local qualifiedIDs = not finished and state.qualifiedDrink and state.qualifiedDrink.ids or nil
    local qualifiedSlots = not finished and state.qualifiedDrink and state.qualifiedDrink.slots or nil
    local qualifiedSpells = not qualifiedSlots and not finished and state.qualifiedDrink and state.qualifiedDrink.byID
        or nil
    local previousKinds = previous and previous.kinds
    local pending = not finished and state.pendingSamples
    local retiredZone, retiredIDs = retiredDrink and retiredDrink.zone, retiredDrink and retiredDrink.ids
    local retiredSlots = retiredDrink and retiredDrink.slots
    local variants = retiredDrink and retiredDrink.variants
    local occupied = retiredDrink and retiredDrink.occupied and retiredDrink.occupied.ids
    local occupancyGeneration = retiredDrink and retiredDrink.occupied and retiredDrink.occupied.generation
    local observedSpells = retiredDrink and drinkSpellObservations
    if previous and previous.finished == finished and previous.route == route and previous.marker == marker
        and previous.markerRoute == markerRoute and previous.markerInstance == markerInstance
        and previous.markerRoster == markerRoster
        and previous.bannerOnly == bannerOnly
        and previous.native == native and previous.home == home and previous.away == away
        and previous.interrupted == interrupted
        and previous.instance == instance and previous.pendingInstanceJoin == pendingInstanceJoin
        and previous.previousHome == (delivery and delivery.previousHome)
        and previous.needsJoin == (delivery and delivery.needsJoin)
        and previous.currentHome == currentHome and previous.departedHome == departedHome
        and previous.deferredFinishes == homeFinishes and previous.afterHome == afterHome
        and previous.laterHomes == laterHomes
        and previous.zone == zone and previous.rearm == rearm
        and previous.watchWindow == watchWindow
        and previous.auraCleared == auraCleared and previous.signalEnd == (not watching and state.signalEnd or nil)
        and previous.tracked == (delivery and delivery.tracked)
        and previous.retiredDrinkZone == retiredZone and previous.retiredDrinkIDs == retiredIDs
        and previous.retiredDrinkSlots == retiredSlots and previous.retiredDrinkVariants == variants
        and previous.retiredDrinkOccupiedIDs == occupied
        and previous.retiredDrinkOccupancyGeneration == occupancyGeneration
        and previous.retiredDrinkObservedSpells == observedSpells
        and previous.qualifiedDrinkSlots == qualifiedSlots
        and previous.qualifiedDrinkIDs == qualifiedIDs and previous.qualifiedDrinkSpells == qualifiedSpells
        and savedDoneAt == doneAt
        and not pending and not previous.pendingDrinkIDs and not previous.pendingFood
        and (previousKinds and previousKinds.drink) == drink and (previousKinds and previousKinds.food) == food then
        return
    end

    local doneServerAt = previous and savedDoneAt == doneAt and previous.doneServerAt or nil
    if doneAt and not doneServerAt then doneServerAt = serverDeadline(doneAt, GetTime()) end
    db.resumeBreak = { route = route, marker = marker, markerRoute = markerRoute, markerInstance = markerInstance,
        markerRoster = markerRoster, bannerOnly = bannerOnly, native = native, home = home, away = away,
        interrupted = interrupted,
        instance = instance, pendingInstanceJoin = pendingInstanceJoin,
        previousHome = delivery and delivery.previousHome, needsJoin = delivery and delivery.needsJoin,
        currentHome = currentHome, departedHome = departedHome,
        finished = finished, zone = zone, deferredFinishes = homeFinishes,
        watchWindow = watchWindow,
        afterHome = afterHome, laterHomes = laterHomes,
        rearm = rearm, auraCleared = auraCleared, kinds = kinds and { drink = drink, food = food },
        tracked = delivery and delivery.tracked, signalEnd = not watching and state.signalEnd or nil,
        pendingDrinkIDs = pending and pending.drink and pendingDrinkIDs(pending.drink) or nil,
        pendingFood = pending and pending.food and true or nil,
        qualifiedDrinkIDs = qualifiedIDs, retiredDrinkZone = retiredZone, retiredDrinkIDs = retiredIDs,
        retiredDrinkVariants = variants, retiredDrinkObservedSpells = observedSpells,
        retiredDrinkOccupiedIDs = occupied, retiredDrinkOccupancyGeneration = occupancyGeneration,
        qualifiedDrinkSlots = qualifiedSlots, qualifiedDrinkSpells = qualifiedSpells, retiredDrinkSlots = retiredSlots,
        doneAt = doneAt, doneServerAt = doneServerAt }
    savedDoneAt = doneAt
end

refresh = function(event, setting, update, readings)
    if saved then return end
    if leaving or loading then
        if state and not state.delivery and boundaries[event] then
            stop(not state.rearm)
            save()
        end
        return
    end
    observe(event, setting, update, readings)
    save()
end

local function hasSavedRoute(record, route)
    return not isSecret(record) and type(record) == "table"
        and not isSecret(record[route]) and record[route] == true
end

local function importBreak(db)
    local old = db.midBreak
    if isSecret(old) or type(old) ~= "table" then return end
    local phase, route = old.phase, old.channel
    if isSecret(phase) or isSecret(route) or not routes[route]
        or (phase ~= "active" and phase ~= "route-changed" and phase ~= "observing") then return end
    local marker = (route == "PARTY" or route == "RAID") and hasSavedRoute(db.midDrinkBannerChannels, route)
        and comms.validId(db.midDrinkWarning) and db.midDrinkWarning or nil
    local text = phase ~= "observing" and hasSavedRoute(db.midDrinkChannels, route)
    local markerOnly = marker and not isSecret(old.markerOnly) and marker == old.markerOnly
    if text or markerOnly then
        local native = text and route == "RAID" and not isSecret(db.midDrinkWarning) and db.midDrinkWarning == "native"
        return { route = route, marker = marker, native = native, finished = phase == "route-changed" }
    end
end

local function validDelivery(route, marker, native, markerInstance, markerRoster)
    if isSecret(route) or isSecret(marker) or isSecret(native) or not routes[route]
        or not (native == nil or type(native) == "boolean") then return end
    if native then return route == "RAID" and marker == nil end
    return marker == nil or (comms.validId(marker) and
        (route ~= "INSTANCE_CHAT" or channels.validHomeID(markerInstance) or comms.validId(markerRoster)))
end

local function loadResume(db)
    local resume = db.resumeBreak
    if isSecret(resume) then return end
    if resume == nil then return importBreak(db) end
    if type(resume) ~= "table" then return end

    local finished, route, marker, native = resume.finished, resume.route, resume.marker, resume.native
    if isSecret(finished) or type(finished) ~= "boolean"
        or isSecret(route) or isSecret(marker) or isSecret(native) then return end
    if route == nil then
        if finished and marker == nil and native == nil then return resume end
        return
    end
    if route == "LOCAL" and marker == nil and not native then
        -- Drop the solo delivery while keeping independent deferred group finishes and aura retirement.
        resume.route, resume.native, resume.signalEnd = nil, nil, nil
        resume.finished, resume.rearm = true, "clear"
        return resume
    end
    if validDelivery(route, marker, native, resume.markerInstance, resume.markerRoster) then return resume end
end

local function initialize()
    local db = HoldThePullDB
    thankBuffers.loadCooldowns()
    saved = loadResume(db)
    if not saved then db.resumeBreak = nil end
    db.midBreak, db.midDrink, db.midDrinkChannels = nil, nil, nil
    db.midDrinkWarning, db.midDrinkBannerChannels = nil, nil
    db.retiredAuraIDs, db.exactAuraRetirements = nil, nil
end

local function readDrinkIDs(ids, allowEmpty, generation, excluded)
    if isSecret(ids) or not (type(ids) == "table" and (allowEmpty or next(ids))) then return end
    local count = 0
    for id, value in pairs(ids) do
        count = count + 1
        if count > maxDrinkIDs or isSecret(value) or not positiveInteger(id)
            or (excluded and excluded[id]) then return end
        if value ~= true and not (generation and positiveInteger(value) and value <= generation) then return end
    end
    return { ids = ids, count = count, generation = generation }
end

local function readSlotCount(slots, capacities)
    if isSecret(slots) or not (type(slots) == "table" and next(slots)) then return end
    local count = 0
    for spell, amount in pairs(slots) do
        if isSecret(spell) or not (spell == 0 or positiveInteger(spell))
            or not positiveInteger(amount) or (capacities and amount > (capacities[spell] or 0)) then return end
        count = count + amount
        if count > maxDrinkIDs then return end
    end
    return count
end

local function readRetiredGeneration(resume)
    local generation = resume.retiredDrinkOccupancyGeneration
    if positiveInteger(generation) and generation > 1 and generation < 2 ^ 52 then return generation end
end

local function readAnonymousAges(lists, spells, generation)
    local readable = not isSecret(lists) and type(lists) == "table"
    if not generation or not readable then return end
    local ages = {}
    for spell, list in pairs(lists) do
        if isSecret(spell) or not spells[spell] or isSecret(list)
            or not (type(list) == "table" and next(list)) then return end
        local count, latest = 0, 0
        for index, age in pairs(list) do
            count = count + 1
            if not positiveInteger(index) or index > spells[spell]
                or not positiveInteger(age) or age > generation then return end
        end
        for index = 1, count do
            local age = list[index]
            if not age or age < latest then return end
            latest = age
        end
        ages[spell] = list
    end
    return ages
end

local function readDrinkSpells(bindings, ids, revealed, size)
    if isSecret(bindings) or not (type(bindings) == "table" and next(bindings)) then return end
    local byID, count = {}, 0
    for id, spell in pairs(bindings) do
        count = count + 1
        if count > size or not positiveInteger(id) or not positiveInteger(spell)
            or (ids and not (ids[id] or (revealed and revealed.ids[id]))) then return end
        byID[id] = spell
    end
    return byID
end

local function readPossibleSpells(savedChoices, spells)
    if isSecret(savedChoices) or not (type(savedChoices) == "table" and next(savedChoices)) then return end
    local possible, count = {}, 0
    for id, choice in pairs(savedChoices) do
        if not positiveInteger(id) or isSecret(choice) then return end
        if type(choice) == "table" then
            if not next(choice) then return end
            local alternatives = {}
            for spell, included in pairs(choice) do
                count = count + 1
                if count > maxDrinkIDs or isSecret(included)
                    or not (included == true and positiveInteger(spell) and spells[spell]) then return end
                alternatives[spell] = true
            end
            possible[id] = alternatives
        else
            count = count + 1
            if count > maxDrinkIDs or not positiveInteger(choice) or not spells[choice] then return end
            possible[id] = choice
        end
    end
    return possible
end

local function readDrinkRecord(ids, slots, bindings, generation)
    local size = not isSecret(slots) and type(slots) == "table" and readSlotCount(slots.spells)
    local record = readDrinkIDs(ids, size)
    if not record then return end
    if not size or size < record.count then
        record.byID = readDrinkSpells(bindings, record.ids, nil, record.count)
        return record
    end

    local knownOnly = record.count > 0 and record or nil
    local witness = { spells = slots.spells, size = size,
        ages = readAnonymousAges(slots.ages, slots.spells, generation) }
    for _, key in ipairs({ "expired", "revealed" }) do
        local savedIDs = slots[key]
        if isSecret(savedIDs) then return knownOnly end
        if savedIDs ~= nil then
            if type(savedIDs) ~= "table" then return knownOnly end
            local revealed = key == "revealed"
            local known = readDrinkIDs(savedIDs.ids, nil, nil, revealed and record.ids)
            if not known or (revealed and known.count + record.count > size) then return knownOnly end
            witness[key] = known
        end
    end
    local byID = readDrinkSpells(slots.byID, record.ids, witness.revealed, size)
    local used, unnamed = {}, witness.spells[0] or 0
    for _, spell in pairs(byID or {}) do
        used[spell] = (used[spell] or 0) + 1
        if used[spell] > (witness.spells[spell] or 0) then unnamed = unnamed - 1 end
    end
    if unnamed < 0 then return knownOnly end

    local masked = readDrinkIDs(slots.masked)
    witness.masked = masked and auras.allVisible(masked.ids, record.ids) and masked.ids or nil
    witness.possible = readPossibleSpells(slots.possible, witness.spells)
    if readSlotCount(slots.limits, witness.spells) then witness.limits = auras.copy(slots.limits) end
    local limit = slots.limit
    if positiveInteger(limit) and limit < size then witness.limit = limit end
    record.byID, record.slots, witness.byID = byID, witness, byID
    return record
end

local function restoreRetirement(resume)
    local zone = resume.retiredDrinkZone
    if isSecret(zone) or not (type(zone) == "string" and zones[zone]) then return end
    local variants, generation = resume.retiredDrinkVariants, readRetiredGeneration(resume) or 1
    if not isSecret(variants) and type(variants) == "table" then
        local records, total = {}, 0
        for index, variant in pairs(variants) do
            if not positiveInteger(index) or index > maxDrinkIDs or isSecret(variant) then
                return { zone = zone }
            end
            local record
            if type(variant) == "table" then
                record = readDrinkRecord(variant.ids, variant.slots, variant.byID, generation)
                if not record and not isSecret(variant.slots) and variant.slots == nil then
                    record = readDrinkIDs(variant.ids, true)
                end
            end
            if not record then return { zone = zone } end
            total = total + auras.evidenceSize(record)
            if total > maxDrinkIDs then return { zone = zone } end
            records[#records + 1] = record
        end
        if #records > 0 then return auras.alternatives(records, zone) end
    end
    local ids = resume.retiredDrinkIDs
    local record = readDrinkRecord(ids, resume.retiredDrinkSlots, nil, generation)
    if record then
        record.zone = zone
        return record
    end
    if not isSecret(ids) and type(ids) == "table" and next(ids) then
        return { zone = zone }
    end
    local id = resume.retiredDrinkID
    if positiveInteger(id) then return { zone = zone, ids = { [id] = true }, count = 1 } end
    return { zone = zone }
end

local function savedFlag(value)
    return not isSecret(value) and value == true or nil
end

local function restoreTracked(record)
    local tracked, kinds = record.tracked, record.kinds
    if isSecret(tracked) or type(tracked) ~= "table" then
        local pending = record.pendingDrinkIDs
        local food = isSecret(record.pendingFood) or record.pendingFood == true
        local drink = isSecret(pending) or pending == true or readDrinkIDs(pending) ~= nil
        if not isSecret(kinds) and type(kinds) == "table" then
            food = food or isSecret(kinds.food) or kinds.food == true
            drink = drink or isSecret(kinds.drink) or kinds.drink == true
        end
        if food or drink then return { ids = {}, food = food, drink = drink } end
        return { ids = {}, food = true, drink = true, untyped = true }
    end
    local restored = { ids = {}, drink = isSecret(tracked.drink) or tracked.drink == true,
        food = isSecret(tracked.food) or tracked.food == true,
        refillEnd = savedFlag(tracked.refillEnd),
        startedWithoutMana = savedFlag(tracked.startedWithoutMana),
        drinkGoneAtRefill = savedFlag(tracked.drinkGoneAtRefill),
        anonymous = isSecret(tracked.anonymous) or tracked.anonymous == true,
        untyped = not isSecret(tracked.untyped) and tracked.untyped == true }
    for _, field in pairs(refillRequirements) do
        local value = tracked[field]
        if isSecret(value) then restored[field] = true
        elseif type(value) == "boolean" then restored[field] = value end
    end
    local anonymousSpells = readDrinkIDs(tracked.anonymousSpells)
    restored.anonymousSpells = anonymousSpells and anonymousSpells.ids
    if isSecret(tracked.ids) or type(tracked.ids) ~= "table" then return restored end
    local count = 0
    for id, spell in pairs(tracked.ids) do
        count = count + 1
        if count > maxDrinkIDs or not positiveInteger(id) or isSecret(spell)
            or (spell ~= 0 and not positiveInteger(spell)) then
            restored.ids, restored.anonymous = {}, true
            break
        end
        restored.ids[id] = spell
    end
    local expiry
    for _, field in ipairs({ "pendingUpdates", "disabledRefills" }) do
        local subset = readDrinkIDs(tracked[field])
        if subset and auras.allVisible(subset.ids, restored.ids) then
            restored[field] = subset.ids
        end
    end
    local offset, deadlines = tracked.clockOffset, tracked.signalExpires
    if not isSecret(offset) and type(offset) == "number" and math.abs(offset) < math.huge
        and not isSecret(deadlines) and type(deadlines) == "table" then
        local clockOffset = GetServerTime() - GetTime()
        -- Server time is rounded to seconds. Keep the original clock if only its rounding changed.
        if math.abs(clockOffset - offset) < 1 then clockOffset = offset end
        restored.signalExpires, restored.clockOffset = {}, clockOffset
        local allTimed = true
        for id in pairs(restored.ids) do
            local deadline = deadlines[id]
            if not isSecret(deadline) and deadline == false then
                restored.signalExpires[id], allTimed = false, false
            elseif isSecret(deadline) or type(deadline) ~= "number" or not (deadline >= 0 and deadline < math.huge) then
                allTimed = false
            elseif deadline == 0 then
                restored.signalExpires[id], allTimed = 0, false
            else
                local rebased = deadline + (offset - clockOffset)
                -- Even a deadline before this clock started must stay distinct from the saved untimed zero.
                restored.signalExpires[id] = rebased > 0 and rebased or expiryTolerance
                expiry = math.max(expiry or rebased, rebased)
            end
        end
        -- New saves keep the break's own timing. Per-aura deadlines also serve as refresh history.
        local savedExpiry = tracked.breakExpiry
        if isSecret(savedExpiry) then
            expiry = nil
        elseif type(savedExpiry) == "number" and math.abs(savedExpiry) < math.huge then
            expiry = savedExpiry + (offset - clockOffset)
        elseif savedExpiry ~= nil or not allTimed then
            expiry = nil
        end
    end
    return restored, expiry
end

local function restoreDelivery(resume)
    local route = resume.route
    local tracked, expiry = restoreTracked(resume)
    local delivery = { route = route, marker = resume.marker, native = resume.native, tracked = tracked }
    if not isSecret(resume.markerRoute) and resume.markerRoute == "INSTANCE_CHAT" and routes[route]
        and route ~= "INSTANCE_CHAT" then
        delivery.markerRoute = resume.markerRoute
        delivery.bannerOnly = savedFlag(resume.bannerOnly)
        delivery.homeDone = delivery.marker and savedFlag(resume.homeDone)
    end
    if (delivery.markerRoute or route) == "INSTANCE_CHAT" and channels.validHomeID(resume.markerInstance) then
        delivery.markerInstance = resume.markerInstance
    end
    delivery.interrupted = savedFlag(resume.interrupted)
    delivery.away = savedFlag(resume.away)
    if (delivery.markerRoute == "INSTANCE_CHAT" or (route == "INSTANCE_CHAT" and not delivery.away))
        and comms.validId(resume.markerRoster) then
        delivery.markerRoster, delivery.markerRestored = resume.markerRoster, true
    end
    if route == "INSTANCE_CHAT" then
        channels.restoreInstanceDelivery(delivery, resume.instance, resume.pendingInstanceJoin)
    end
    if route == "PARTY" or route == "RAID" then
        local afterHome = resume.afterHome
        if channels.validHomeID(resume.home) then
            delivery.home = resume.home
        elseif not isSecret(resume.laterHomes) and type(resume.laterHomes) == "table" then
            channels.restoreUnidentifiedDelivery(delivery, nil, resume.laterHomes)
        elseif not isSecret(afterHome) and (afterHome == true or channels.validHomeID(afterHome)) then
            channels.restoreUnidentifiedDelivery(delivery, afterHome)
        else
            channels.restoreUnidentifiedDelivery(delivery)
        end
        if channels.validHomeID(resume.previousHome) then
            delivery.previousHome = resume.previousHome
            if delivery.home then delivery.away, delivery.needsName = true, true end
        end
        if not delivery.home then delivery.needsJoin = savedFlag(resume.needsJoin) end
    end
    return delivery, expiry
end

local function restoreWatchWindow(savedWindow)
    if isSecret(savedWindow) or type(savedWindow) ~= "table" then return end
    local route, zone = savedWindow.route, savedWindow.zone
    if isSecret(route) or not routes[route] or isSecret(zone) or not zones[zone] then return end
    local group, roster, savedMeals = savedWindow.group, savedWindow.roster, savedWindow.meals
    if not channels.validHomeID(group) then group = nil end
    if isSecret(roster) or type(roster) ~= "string" or #roster == 0 or #roster > 40 * 129 then roster = nil end
    if (not group and not roster) or isSecret(savedMeals) or type(savedMeals) ~= "table" then return end
    local meals = {}
    for _, kind in ipairs(auraKinds) do
        local ids = readDrinkSpells(savedMeals[kind], nil, nil, maxDrinkIDs)
        if ids and next(ids) then meals[kind] = ids end
    end
    if not next(meals) then return end
    local now = GetTime()
    local deadline, clock, offset = savedWindow.deadline, savedWindow.clock, savedWindow.offset
    local currentOffset = GetServerTime() - now
    local sameClock = not isSecret(clock) and type(clock) == "number" and clock >= 0 and clock <= now
        and not isSecret(offset) and type(offset) == "number" and math.abs(currentOffset - offset) < 1
    if not sameClock or isSecret(deadline) or type(deadline) ~= "number"
        or not (deadline >= 0 and deadline <= clock + holdTimeLimit) then
        deadline = now
    end
    local owner = watcher(zone, route)
    owner.watchWindow = { route = route, zone = zone, group = group, roster = roster, meals = meals,
        deadline = deadline, clock = now, offset = currentOffset }
    return owner
end

local function restore(reloading)
    local resume = saved
    if not resume then return end
    saved = nil
    HoldThePullDB.resumeBreak = nil
    if isSecret(reloading) or reloading ~= true then return end
    channels.restoreHomeHistory(resume.currentHome, resume.departedHome)
    local remaining = 40
    local deferred = resume.deferredFinishes
    if not isSecret(deferred) and type(deferred) == "table" then
        for _, record in pairs(deferred) do
            if remaining == 0 then break end
            remaining = remaining - 1
            if not isSecret(record) and type(record) == "table"
                and validDelivery(record.route, record.marker, record.native,
                    record.markerInstance, record.markerRoster) then
                local zone = not isSecret(record.zone) and zones[record.zone] and record.zone or nil
                local pending, expiry = restoreDelivery(record)
                local doneAt = localDeadline(record.doneServerAt, record.doneAt)
                pending.doneAt, pending.doneServerAt = doneAt, doneAt and record.doneServerAt
                suspendFinish({ zone = zone, delivery = pending, doneAt = doneAt, expiry = expiry,
                    signalEnd = savedFlag(record.signalEnd), auraCleared = savedFlag(record.auraCleared) })
            end
        end
    end
    local route, stopped = resume.route, resume.finished
    local delivery, expiry
    if route then delivery, expiry = restoreDelivery(resume) end
    if delivery and not rosterRoute then rosterRoute = route end
    local homeFinishes = resume.homeFinishes
    if not isSecret(homeFinishes) and type(homeFinishes) == "table" then
        for home, finishRecord in pairs(homeFinishes) do
            if remaining == 0 then break end
            remaining = remaining - 1
            local unnamed = not isSecret(home) and home == ""
            if (unnamed or channels.validHomeID(home)) and not (delivery and home == delivery.home)
                and not isSecret(finishRecord) and type(finishRecord) == "table" then
                local homeRoute, marker, native = finishRecord.route, finishRecord.marker, finishRecord.native
                local laterHomes = finishRecord.laterHomes
                local rememberedHomes = not isSecret(laterHomes) and type(laterHomes) == "table"
                if (not unnamed or rememberedHomes) and validDelivery(homeRoute, marker, native)
                    and (homeRoute == "PARTY" or homeRoute == "RAID") then
                    local zone = finishRecord.zone
                    if isSecret(zone) or not zones[zone] then zone = nil end
                    local tracked, homeExpiry = restoreTracked(finishRecord)
                    local pending = { route = homeRoute, marker = marker, native = native, away = true,
                        tracked = tracked }
                    if unnamed then
                        channels.restoreUnidentifiedDelivery(pending, nil, laterHomes)
                    else
                        pending.home = home
                    end
                    suspendFinish({ phase = "finished", rearm = "clear", zone = zone, delivery = pending,
                        expiry = homeExpiry })
                end
            end
        end
    end
    if delivery and delivery.home then
        for _, pending in pairs(suspendedFinishes) do
            if not pending.delivery.homeDone then
                delivery.away, delivery.needsName = true, true
                break
            end
        end
    end
    local rearm = resume.rearm
    if isSecret(rearm) or (rearm ~= "clear" and rearm ~= "awaiting-clear") then rearm = nil end
    local gap = delivery and savedFlag(resume.auraCleared)
    -- Older saves could record the empty return scan before marking the Hold finished.
    if gap and not stopped then stopped, rearm = true, "clear" end
    local doneAt = delivery and localDeadline(resume.doneServerAt, resume.doneAt)
    state = { phase = stopped and "finished" or "holding", samples = {}, rearm = rearm, resuming = true,
        delivery = delivery, doneAt = doneAt, expiry = expiry,
        auraCleared = gap, signalEnd = savedFlag(resume.signalEnd) }
    local zone = resume.zone
    if delivery and not isSecret(zone) and type(zone) == "string" and zones[zone] then state.zone = zone end
    retiredDrink = restoreRetirement(resume)
    if retiredDrink then
        retiredDrink.occupied = readDrinkIDs(resume.retiredDrinkOccupiedIDs, false, readRetiredGeneration(resume))
    end
    drinkSpellZone = retiredDrink and retiredDrink.zone
    drinkSpellObservations = retiredDrink and readDrinkSpells(resume.retiredDrinkObservedSpells, nil, nil, maxDrinkIDs)
    if retiredDrink and retiredDrink.ids and not retiredDrink.slots then
        includeDrinks(retiredDrink, retiredDrink.ids, true, drinkSpellObservations)
        retiredDrink.slots = retirementSlots(retiredDrink)
        retiredDrink.slots.ages = {}
    end
    if stopped then
        if not delivery and rearm == "clear" then state = restoreWatchWindow(resume.watchWindow) or state end
        return
    end
    local kinds = resume.kinds
    if not isSecret(kinds) and type(kinds) == "table" then
        local resumeKinds = {}
        for _, kind in ipairs(auraKinds) do
            if not isSecret(kinds[kind]) and kinds[kind] == true then resumeKinds[kind] = true end
        end
        state.resumeKinds = resumeKinds
    end
    if state.zone then
        local ids = resume.pendingDrinkIDs
        local known = readDrinkIDs(ids)
        local drink = known and known.ids or (not isSecret(ids) and ids == true and unidentifiedIDs)
        local food = not isSecret(resume.pendingFood) and resume.pendingFood == true
        if drink or food then
            -- Resume the recorded Hold by matching its buffs. Gain times belong to the old session.
            state.pendingSamples = { food = food and { [false] = { savedFood = true } } or nil }
            if drink then
                local candidates = {}
                for id in pairs(drink) do candidates[id] = {} end
                state.pendingSamples.drink = candidates
            end
            state.resumeKinds = state.resumeKinds or {}
        end
    end
    if not state.resumeKinds then
        -- Treat either buff kind as a candidate when an older Hold record lacks that field.
        state.resumeKinds = { drink = true, food = true }
    end
    local pendingDrink = state.pendingSamples and state.pendingSamples.drink
    if state.resumeKinds.drink or pendingDrink then
        local ids = resume.qualifiedDrinkIDs
        state.qualifiedDrink = (state.resumeKinds.drink and not isSecret(ids) and ids == nil and {})
            or readDrinkRecord(ids, resume.qualifiedDrinkSlots, resume.qualifiedDrinkSpells)
        if not state.qualifiedDrink then state.resumeKinds.drink = nil end
    end
end

local runtimeOnlyEvents = {
    PLAYER_DEAD = true, PLAYER_STARTED_MOVING = true,
    UNIT_SPELLCAST_SENT = true, UNIT_SPELLCAST_START = true,
    UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_AURA = true, UNIT_POWER_FREQUENT = true, UNIT_POWER_UPDATE = true, UNIT_MAXPOWER = true,
    UNIT_HEALTH = true, UNIT_MAXHEALTH = true,
}

local function registerEvents(frame)
    for event in pairs(runtimeOnlyEvents) do
        frame:RegisterEvent(event)
    end
    addon.registerOptionalEvent(frame, restriction)
end

local function observeHome(event, unit, detail, observed)
    local delivery = state and state.delivery
    local changed = channels.observeSenderHome(event, unit, detail, homeFinish,
        delivery and delivery.home, observed)
    for _, key in ipairs({ unnamedHome, "home" }) do
        local pending = suspendedFinishes[key]
        if pending and audienceKey(pending.delivery) ~= key then
            suspendedFinishes[key], savedHomeFinishes[key] = nil, nil
            suspendFinish(pending)
        end
    end
    return changed
end

local function restoreEntry(entry)
    restore(entry.reload)
    for _, home in ipairs(entry.homes) do
        observeHome(home.event, home.category, home.id, home)
    end
    for _, instance in ipairs(entry.instances) do
        local delivery = state and state.delivery
        if instance.event then
            channels.observeSenderInstance(instance.event, instance.id, delivery, instance.member, suspendedFinishes)
        else
            channels.observeInstanceRoster(delivery, instance.member, suspendedFinishes)
        end
    end
    if state and state.delivery then channels.inDeliveryHome(state.delivery) end
end

local function onEvent(event, unit, detail)
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not isSecret(unit) and unit == "player" then thankBuffers.onEvent(event) end
        return
    end
    if thankBufferEvents[event] then thankBuffers.onEvent(event) end
    if event == "UNIT_SPELLCAST_SENT" or event == "UNIT_SPELLCAST_START" then
        if not (inCombat and state and state.delivery) or isSecret(unit) or unit ~= "player" then return end
    end
    local kind = gainEvents[event] or resourceEvents[event]
    if kind or event == "UNIT_AURA" then
        if isSecret(unit) or unit ~= "player" then return end
        if kind == "drink" and (isSecret(detail) or detail ~= "MANA") then return end
        if event == "UNIT_AURA" and not leaving and not loading then thankBuffers.onAura(detail, inCombat) end
    elseif groupEvents[event] then
        local changed = observeHome(event, unit, detail)
        local delivery = state and state.delivery
        if not isSecret(unit) and unit and unit == _G.LE_PARTY_CATEGORY_INSTANCE then
            changed = channels.observeSenderInstance(event, detail, delivery,
                channels.instanceMembership(), suspendedFinishes) or changed
        else
            channels.observeInstanceRoster(delivery, channels.instanceMembership(), suspendedFinishes)
        end
        if not changed and (event == "GROUP_JOINED" or event == "GROUP_FORMED") then return end
    end
    if event == "PLAYER_LEAVING_WORLD" or event == "LOADING_SCREEN_ENABLED" then
        if event == "PLAYER_LEAVING_WORLD" then leaving = true else loading = true end
        if state then
            state.resuming, state.proofRetryUntil, state.refill = true, nil, nil
            state.sawLiveMeal = nil
        end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        leaving, rebuildMealIDs = nil, true
        if loading then save() end
    elseif event == "LOADING_SCREEN_DISABLED" then
        loading = nil
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        inCombat = event == "PLAYER_REGEN_DISABLED"
    end
    refresh(event, nil, event == "UNIT_AURA" and detail)
end

addon.runtime = { initialize = initialize, registerEvents = registerEvents, onEvent = onEvent,
    runtimeOnlyEvents = runtimeOnlyEvents,
    save = function() save(saveWatchWindow()) end,
    restoreEntry = restoreEntry,
    savedRoute = function() return saved and saved.route end,
    update = function(setting)
        if setting == "enabled" or setting == "thankBuffers" then thankBuffers.onEvent("SETTINGS") end
        refresh("SETTINGS", setting)
    end }
