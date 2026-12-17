local _, addon = ...
local auras, comms = addon.auras, addon.comms
local isSecret, channels = addon.isSecret, addon.channels
local positiveInteger = addon.isPositiveInteger
local thankBuffers = addon.thankBuffers

local restriction = "ADDON_RESTRICTION_STATE_CHANGED"
local expiryTolerance = 0.001
local holdTimeLimit = 1
local sampleProofWindow, sampleProofHorizon, sampleRetryInterval = 2.5, 5, 0.5
local maxDrinkIDs = 255
local unnamedHome = "departed"
local auraKinds = { "drink", "food" }
local routes = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local zones = { openWorld = true, dungeons = true, raids = true }
local manaEvents = { UNIT_POWER_UPDATE = true, UNIT_POWER_FREQUENT = true, UNIT_MAXPOWER = true }
local boundaries = { PLAYER_STARTED_MOVING = true, PLAYER_DEAD = true, PLAYER_REGEN_DISABLED = true }
local thankBufferEvents = { PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, [restriction] = true,
    LOADING_SCREEN_ENABLED = true, LOADING_SCREEN_DISABLED = true, PLAYER_LEAVING_WORLD = true,
    PLAYER_ENTERING_WORLD = true, PLAYER_DEAD = true }
local rosterEvents = { GROUP_ROSTER_UPDATE = true, GROUP_LEFT = true }
local groupEvents = { GROUP_JOINED = true, GROUP_FORMED = true, GROUP_LEFT = true, GROUP_ROSTER_UPDATE = true,
    PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_DISABLED = true }
local scanEvents = { UNIT_AURA = true, PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_DISABLED = true,
    PLAYER_REGEN_ENABLED = true, [restriction] = true, TIMER = true, SETTINGS = true }

local state, saved, leaving, loading, inCombat
local seen, unclear, observation = {}, false
local retiredDrink, partialDrinkIDs, ambiguousRetirement
local drinkSpellObservations, drinkSpellZone
local drinkDeadlines = {}
local unresolvedDrink = {}
local unidentifiedIDs = { [false] = true }
local wakeAt
local suspendedFinishes, savedHomeFinishes = {}, {}
local departedBreak
local refresh, announce, save
local rosterRoute, rosterMembers
local pendingOwnHold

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
    owner.proofRetryUntil = owner.proofRetryUntil
        or math.max(now + sampleProofWindow, holdUntil + (sampleProofHorizon - holdTimeLimit))
    if now < owner.proofRetryUntil then
        waitUntil(math.min(now + sampleRetryInterval, owner.proofRetryUntil))
    end
end

local function stop(rearm)
    comms.dropHold(state)
    state.phase = "finished"
    if rearm then state.rearm = "awaiting-clear" end
    state.samples, state.resumeKinds = nil, nil
    state.pendingSamples = nil
    state.watchWindow = nil
    state.qualifiedDrink, state.entryDrink = nil, nil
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
    delivery.zone, delivery.auraCleared = pending.zone, pending.auraCleared
    pending.phase = delivery.homeDone and "finished" or "holding"
    suspendedFinishes[key] = pending
    savedHomeFinishes[key] = delivery
end

local function finishEnabled(delivery, interruptChat)
    if delivery.laterHomes and delivery.laterHomes[""] and not (delivery.markerRoute and delivery.marker) then
        return false
    end
    local kind = delivery.interrupted and "Interrupted" or "Done"
    local zone = channels.zone()
    return interruptChat or (not delivery.interrupted and not delivery.bannerOnly and HoldThePullDB.ready)
        or delivery.marker or addon.banner.enabled("own", kind, zone) or addon.banner.enabled("share", kind, zone)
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

local function deadOrGhost()
    return UnitIsDead("player") or UnitIsGhost("player")
end

local function canSendDone()
    return not deadOrGhost()
end

local function finishDelivery(owner, channel, zoneEnabled, interruptChat)
    local delivery = owner.delivery
    if not delivery then return end
    if delivery.interrupted then
        -- Only combat entry supplies a chat choice, including false for banners alone.
        owner.delivery = nil
        if interruptChat == nil then return end
    end
    if not finishEnabled(delivery, interruptChat) then
        owner.delivery = nil
        return
    end
    if not owner.endConfirmed then return end
    local zone, readable = channels.zone()
    if not delivery.interrupted and channels.doneMuted(zone or owner.zone) then delivery.bannerOnly = true end
    local recheck = not delivery.interrupted and canSendDone
    local kind = delivery.interrupted and "Interrupted" or "Done"
    local canFinish = finishChannel(delivery, channel, zoneEnabled)
    if delivery.away and not delivery.needsName then
        if owner == state and delivery.route ~= "INSTANCE_CHAT" then departedBreak = true end
        if not delivery.markerRoute then
            owner.delivery = nil
            return
        end
        -- A separate dungeon group can still receive its own finish.
        delivery.homeDone, delivery.ownFinished = true, true
    end
    if canFinish and not delivery.ownFinished and addon.banner.enabled("own", kind, zone) then
        delivery.ownFinished = addon.banner.show(kind, "player")
    end
    if (not delivery.interrupted and readable and not zoneEnabled)
        or comms.finishLocked(delivery, canFinish and channel, interruptChat) then
        owner.delivery = nil
        return
    end
    if delivery.markerRoute then
        if delivery.marker and zoneEnabled then
            local sent, result, blocked = comms.finishSeparateBanner(delivery, recheck)
            if result == "stale" then
                owner.delivery = nil
                return
            end
            if sent then delivery.finishSent = true end
            if blocked then delivery.finishBlocked = true end
            if sent or result ~= nil then delivery.marker = nil end
        end
        if delivery.bannerOnly or delivery.homeDone or (delivery.interrupted and not interruptChat) then
            if delivery.finishBlocked and not delivery.finishSent then addon.strings.blockedMessage(kind) end
            if not delivery.marker then owner.delivery = nil end
            return
        end
    end
    if not canFinish then return end
    local sent, result, blocked = comms.done(delivery, channel, recheck, interruptChat)
    if (blocked or delivery.finishBlocked) and not delivery.finishSent then addon.strings.blockedMessage(kind) end
    if delivery.markerRoute and delivery.marker and sent then
        delivery.homeDone = true
    elseif sent or result ~= nil then
        owner.delivery = nil
    end
end

local function playerCombat()
    if inCombat then return true end
    local ok, combat = pcall(UnitAffectingCombat, "player")
    if ok and not isSecret(combat) and type(combat) == "boolean" then return combat end
end

local function unsafe(combat)
    if combat ~= false then return true end
    local dead = UnitIsDead("player")
    local ghost = UnitIsGhost("player")
    return isSecret(dead) or dead == true or isSecret(ghost) or ghost == true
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
    owner.entryDrink = forgetDrink(entry, id)
    owner.qualifiedDrink = expireDrink(owner.qualifiedDrink, id, spell, occupied)
end

local function scanAuras(now, update, prefix)
    local wasDrinking = observation and observation.mealIDs.drink
    local observedSlots, expiredDrinks, occupiedIDs, replacedIDs
    seen, unclear, observedSlots, expiredDrinks, occupiedIDs, replacedIDs, observation =
        auras.scan(now, drinkSpellObservations, update, prefix)
    if observation.mealIDs.drink and not wasDrinking then comms.rearmMana() end
    local auraGap = not unclear and not next(seen) and not (observedSlots and observedSlots[1])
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
    return auraGap
end

local function trackDrink(breakState, aura, now)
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
    if ids then
        candidates = includeDrinks(candidates, ids, true, aura.byID)
        local members = ids[false] and ambiguousRetirement
        if members and not members.ids[false] then
            -- Every member was either retired or eligible at admission. A disjoint ID cannot continue it.
            candidates = includeDrinks(candidates, members.ids, true, members.byID)
            candidates.slots = nil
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
    breakState.qualifiedDrink, breakState.entryDrink = candidates, entry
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

local function trackAuras(owner, kind, aura)
    local sample = owner.samples[kind]
    local entry = kind == "drink" and owner.entryDrink
    if not (sample and sample.histories) then sample = { histories = entry and entry.histories or {} } end
    local histories = sample.histories
    if entry then entry.histories = histories end
    local ids = kind == "drink" and sampledDrinkIDs(owner, histories, aura.ids) or aura.ids
    for id in pairs(histories) do
        local spell = observation.ids[id]
        local previous = histories[id].spell
        if not ids[id] or (previous and spell and spell > 0 and spell ~= previous) then histories[id] = nil end
    end
    local continuing = next(histories) ~= nil
    for id in pairs(ids) do
        local history = histories[id] or {}
        histories[id] = history
        local spell = observation.ids[id]
        if spell and spell > 0 then history.spell = spell end
    end
    return sample, continuing
end

local function hideOwnHolds(owner)
    for _, handle in ipairs(owner.ownHolds) do addon.banner.hide(handle) end
    owner.ownHolds, owner.ownMeal = nil, nil
end

local function recovery(breakState, now)
    local samples = breakState.samples
    local continuing = false
    for _, kind in ipairs(auraKinds) do
        local aura = seen[kind]
        local obscured = kind == "drink" and (ambiguousRetirement or (unclear and breakState.qualifiedDrink))
        if kind == "drink" then trackDrink(breakState, aura, now) end
        if aura then
            local sample, sameAura = trackAuras(breakState, kind, aura)
            continuing = continuing or sameAura
            samples[kind] = sample
        elseif kind == "drink" and breakState.qualifiedDrink and (aura or obscured)
            and not (breakState.pendingSamples and breakState.pendingSamples.drink)
            and (breakState.phase == "holding" or seen.food) then
            -- This Drink can delay Done, but cannot start a Hold.
            samples.drink = unresolvedDrink
        else
            samples[kind] = nil
        end
    end
    local ambiguous = partialDrinkIDs and breakState.qualifiedDrink and
        (not samples.drink or samples.drink == unresolvedDrink)
    if next(samples) and not ambiguous and not continuing then
        if breakState.phase == "watching" then comms.dropHold(breakState) end
        if breakState.ownMeal then hideOwnHolds(breakState) end
        breakState.holdUntil, breakState.ownShown = nil, nil
    end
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

local function renewedDuration(before, expires, changed)
    if changed and (not before or before == 0) then return true end
    return before and expires and ((expires == 0 and before > 0) or expires > before + expiryTolerance)
end

local function observeMealExpiry(owner, tracked)
    if not observation.live then return end
    owner.sawLiveMeal = true
    local latest
    for id in pairs(observation.ids) do
        local expires = observation.expires and observation.expires[id]
        local live = (observation.mealIDs.drink and observation.mealIDs.drink[id])
            or (observation.mealIDs.food and observation.mealIDs.food[id])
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

local function observeMealChanges(tracked)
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
        local kind = observation.mealIDs.drink and observation.mealIDs.drink[id] and "drink"
            or observation.mealIDs.food and observation.mealIDs.food[id] and "food"
        local different = not original or (original > 0 and spell > 0 and spell ~= original)
        local renewal = kind and renewedDuration(before, expires, changed)
        newIdentity = newIdentity or different
        if renewal or (kind and expires and before == nil) then refreshed = true end
    end
    return newIdentity, refreshed, uncertain
end

local function checkEnd(owner, event, now, combat)
    local delivery = owner.delivery
    if delivery.interrupted then
        owner.endConfirmed = true
        return
    end
    if event == "PLAYER_REGEN_DISABLED" and owner.phase == "holding"
        and not (owner.auraCleared or owner.mealEnded or owner.signalEnd) then
        -- Combat can hide the meal. Only this event gets a chance to announce the interruption.
        delivery.interrupted, owner.endConfirmed = true, true
        return not delivery.bannerOnly and HoldThePullDB.announceInterrupted
    end
    local tracked = delivery.tracked
    local moved = event == "PLAYER_STARTED_MOVING" and not delivery.holdFrame and combat == false
    local newIdentity, refreshed, finishUncertain = observeMealChanges(tracked)
    if owner.signalEnd and (observation.drink or observation.food) and (newIdentity or refreshed) then
        owner.phase, owner.samples = "holding", {}
        owner.signalEnd, owner.rearm, owner.mealEnded = nil, nil, nil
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
        and auras.mealExpired(tracked, observation, owner.expiry and now >= owner.expiry)
    if combat == nil or (combat and not (owner.mealEnded or owner.signalEnd)) then return end
    if owner.signalEnd and observation.live
        and (tracked.anonymous or not auras.allVisible(tracked.ids, observation.ids)) then
        finishUncertain = true
    end
    local visible = spellsReadable and observation.live
    if owner.phase == "holding" and not owner.signalEnd then
        if (expired and not combat) or ended then
            owner.mealEnded = true
        elseif observation.live then
            owner.mealEnded = nil
        end
        if owner.expiry and now < owner.expiry then
            waitUntil(owner.expiry)
        elseif owner.expiry and tracked.pendingUpdates and now < owner.expiry + sampleProofHorizon then
            -- A hidden update can extend a meal past its last known expiry.
            waitUntil(now + sampleRetryInterval)
        end
    end
    delivery.recheck = delivery.holdFrame and ended or nil
    if ended and not delivery.holdFrame then owner.auraCleared = true end
    local observedMove = moved and (ended or (visible and auras.allVisible(tracked.ids, observation.ids)))
    -- A known meal can refresh before this move even when its companion still needs a recheck.
    local hiddenMove = moved and not clearScan and next(tracked.ids) and (visible or not newIdentity)
    if observedMove or hiddenMove then
        if tracked.pendingUpdates then
            tracked.signalExpires = tracked.signalExpires or {}
            tracked.clockOffset = tracked.clockOffset or GetServerTime() - now
            for id in pairs(tracked.pendingUpdates) do
                -- The first readable expiry belongs to the update that preceded this finish.
                tracked.signalExpires[id] = false
            end
            tracked.pendingUpdates = nil
        end
        owner.signalEnd, owner.mealEnded = true, nil
        if observedMove then finishUncertain = nil end
    end
    owner.endConfirmed = owner.signalEnd and ((visible and not finishUncertain) or ended)
        or (ended and owner.auraCleared) or (expired and owner.mealEnded)
end

local function mealReplaced(tracked)
    if tracked.anonymous or not observation.complete or observation.missingIdentity then return end
    for _, ids in pairs(observation.mealIDs) do
        for id in pairs(ids) do
            local before, current = tracked.ids[id], observation.ids[id]
            if before and (current == before or current == 0 or before == 0) then return false end
        end
    end
    return observation.live
end

local function watchedHoldEnded(tracked, event, combat, changingRoute)
    if event == "PLAYER_REGEN_DISABLED" then return true end
    if unsafe(combat) then return end
    -- observeEnd updates the tracked IDs to the current meal.
    local replaced = changingRoute and mealReplaced(tracked)
    local ended, readable = auras.observeEnd(tracked, observation, event == "UNIT_AURA")
    return readable and (ended or replaced or auras.mealExpired(tracked, observation)
        or (event == "PLAYER_STARTED_MOVING" and observation.live and auras.allVisible(tracked.ids, observation.ids)))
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

local function resumeSamples(owner, now, confirmedZone)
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
            queueSamples(owner, "drink", entry.ids, entry.histories)
        end
        owner.holdUntil = nil
    end
    for kind, candidates in pairs(owner.pendingSamples) do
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
        if next(candidates) == nil then owner.pendingSamples[kind] = nil end
    end
    if not next(owner.pendingSamples) then owner.pendingSamples = nil end
    return pendingUntil
end

local function resumeWatcher(owner, now, confirmedZone)
    owner.pendingSamples = owner.pendingSamples or {}
    local pendingUntil = resumeSamples(owner, now, confirmedZone)
    owner.resuming = not confirmedZone or nil
    if not owner.pendingSamples then
        owner.proofRetryUntil = nil
    elseif not next(owner.samples) then
        waitForSampleProof(owner, now, pendingUntil)
    end
    return owner
end

local function observeDeferred(pending, event, now, combat)
    local delivery = pending.delivery
    if delivery.homeDone then
        pending.endConfirmed = true
        return
    end
    if not delivery.interrupted and pending.auraCleared and (observation.drink or observation.food) then
        delivery.tracked = { ids = {} }
        pending.signalEnd, pending.auraCleared, pending.mealEnded = nil, nil, nil
        pending.expiry, pending.sawLiveMeal = nil, nil
    end
    local interruptChat = checkEnd(pending, event, now, combat)
    delivery.tracked.breakExpiry = pending.expiry or false
    delivery.signalEnd, delivery.auraCleared = pending.signalEnd, pending.auraCleared
    delivery.mealEnded = pending.mealEnded
    return interruptChat
end

local function observe(event, update)
    local prefix
    if event == "UNIT_AURA" and not state and not retiredDrink and not next(suspendedFinishes)
        and not next(seen) and not drinkSpellObservations and not next(drinkDeadlines) then
        local ok
        ok, prefix = pcall(auras.mealPrefix)
        if not ok or not prefix then return end
    end
    local rosterCheck = rosterEvents[event]
    local idleDrinkUpdate = not state and seen.drink and manaEvents[event]
    local scan = scanEvents[event] or rosterCheck or idleDrinkUpdate or next(suspendedFinishes)
        or (state and state.delivery)
    local boundary = boundaries[event]
    local db = HoldThePullDB
    local currentDelivery = state and state.delivery
    if pendingOwnHold and (event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" or not db.enabled) then
        hideOwnHolds(pendingOwnHold)
        pendingOwnHold = nil
    end
    if not groupEvents[event] and (next(suspendedFinishes)
        or (currentDelivery and (currentDelivery.markerRoute or currentDelivery.route) == "INSTANCE_CHAT")) then
        channels.observeInstanceRoster(currentDelivery, channels.instanceMembership(), suspendedFinishes)
    end
    if not state and not scan and not (retiredDrink and boundary) then return end
    if not state and event == "SETTINGS" and not next(suspendedFinishes) then return end
    if state and state.phase == "finished" and not state.delivery and not state.rearm
        and not scan and not boundaries[event] then return end

    local channel = channels.route()
    local rosterChanged
    if rosterCheck or event == "PLAYER_ENTERING_WORLD" then rosterChanged = refreshRoster(channel) end
    local unchangedRoster = event == "GROUP_ROSTER_UPDATE" and not rosterChanged
    if unchangedRoster and not state and not next(suspendedFinishes) then return end
    local now, combat = GetTime(), playerCombat()
    local zone, zoneReadable = channels.zone()
    local zoneEnabled = channels.breaksEnabled(zone) or channels.bannersEnabled(zone)
    local previousWatcher
    if state and state.phase == "watching" and not state.watchWindow and channel and not boundary then
        if not state.route then state.route, unchangedRoster = channel, false end
        if state.route ~= channel then previousWatcher, state, scan = state, nil, true end
    end
    local prior = previousWatcher or pendingOwnHold
    local scanned = scan or boundary or (state and manaEvents[event])
    if zone then
        drinkSpellObservations = zone == drinkSpellZone and drinkSpellObservations or nil
        drinkSpellZone = zone
        if retiredDrink then retiredDrink = zone == retiredDrink.zone and retiredDrink or nil end
    end
    local auraGap = scanned and scanAuras(now, update, prefix)
    local previousHome, interruptChat
    if scanned then
        local active = observation.drink or observation.food
        local dead = (currentDelivery or next(suspendedFinishes)) and deadOrGhost()
        local completedHomes
        for key, pending in pairs(suspendedFinishes) do
            local delivery, stale = pending.delivery
            if delivery.homeDone and not delivery.interrupted and (observation.live or observation.anonymous) then
                local newIdentity, refreshed = observeMealChanges(delivery.tracked)
                stale = pending.auraCleared or newIdentity or refreshed
            end
            if not stale and (not dead or delivery.interrupted) and finishEnabled(delivery) then
                local pendingChat = observeDeferred(pending, event, now, combat)
                local home = pending.delivery.home
                if pending.endConfirmed and (delivery.markerRoute or not home or not channels.inDeliveryHome(delivery)
                    or channels.senderHome(channel) == home)
                    and not (state and state.delivery and state.delivery.holdFrame) then
                    finishDelivery(pending, channel, zoneEnabled, pendingChat)
                elseif delivery.interrupted then
                    pending.delivery = nil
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
                    observeDeferred(pending, event, now, combat)
                end
                state = nil
            else
                interruptChat = checkEnd(state, event, now, combat)
            end
        end
        local owner = state or prior
        if owner and owner.ownHolds then
            local announced = currentDelivery and (not currentDelivery.bannerOnly or currentDelivery.marker)
            if owner.endConfirmed or event == "PLAYER_DEAD" or channel == "LOCAL" or (not db.enabled and not announced)
                or (owner.phase == "watching" and watchedHoldEnded(owner.ownMeal, event, combat, owner == prior)) then
                hideOwnHolds(owner)
                pendingOwnHold = nil
            end
        end
    end
    if not state and not next(seen) then return end
    local watchWindow = state and state.watchWindow
    if watchWindow and not boundary and db.enabled and not unsafe(combat) then
        if not zoneReadable then return end
        if state.zone == zone and matchesWatcherMeal(watchWindow, observation.mealIDs) then
            if not matchesWatcherGroup(watchWindow, channel) then return end
            watchWindow.blockedHold = nil
        elseif state.zone ~= zone or not unclear then
            if watchWindow.blockedHold and auraGap then addon.strings.blockedMessage("Hold") end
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
            state = resumeWatcher(state, now, zoneReadable)
            if not state and not next(suspendedFinishes) then wakeAt = nil end
            if not zoneReadable then return end
        end
    end
    if state and state.phase == "holding" then
        if state.endConfirmed then
            if homeChanged and zone then
                local kind = delivery.interrupted and "Interrupted" or "Done"
                if not delivery.interrupted and channels.doneMuted(zone) then delivery.bannerOnly = true end
                if not addon.banner.enabled("own", kind, zone) then delivery.ownFinished = true end
                if not addon.banner.enabled("share", kind, zone) then delivery.skipSharedDone = true end
            end
            stop(not state.auraCleared)
        elseif interrupted or routeChanged or homeChanged or not zoneReadable then
            return
        else
            state.resuming = nil
            if delivery.waitForChat and (event == restriction or event == "PLAYER_REGEN_ENABLED") then
                comms.retryHold(state, delivery, observation.live)
            end
        end
    elseif state and state.phase == "watching" and (boundary or (interrupted and state.ownShown)) then
        stop(true)
    end
    local rearmed
    if state and state.phase == "finished" then
        if state.auraCleared or (auraGap and observation.complete and not observation.missingIdentity)
            or (not state.signalEnd and state.rearm == "awaiting-clear" and cleared) then state.rearm = "clear" end
        finishDelivery(state, channel, zoneEnabled, interruptChat)
        if state.delivery and state.delivery.homeDone then
            suspendFinish({ delivery = state.delivery, zone = state.zone, auraCleared = state.auraCleared })
            state.delivery = nil
        end
        if state.delivery or state.rearm ~= "clear" then return end
        state, rearmed = nil, true
    end
    if interrupted then
        state = nil
        return
    end
    if unchangedRoster and not (state and state.phase == "holding") then
        -- A route change can precede its first roster update. Keep only the local warning alive.
        if previousWatcher and previousWatcher.ownHolds then pendingOwnHold = previousWatcher end
        return
    end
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
        resumeSamples(state, now, true)
    end
    recovery(state, now)
    if prior then
        -- The new route can announce again while the same meal is still active.
        state.ownHolds, state.ownMeal = prior.ownHolds, prior.ownMeal
        pendingOwnHold = nil
    end
    if previousWatcher then state.blockedHold = previousWatcher.blockedHold end
    state.resumeKinds = nil
    if state.phase == "holding" then return end
    if not next(state.samples) then
        if state.qualifiedDrink then return end
        if state.pendingSamples then
            state.holdUntil = nil
            return
        end
        state = nil
        if not next(suspendedFinishes) then wakeAt = nil end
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
    announce(state, channel, zone, now)
end

local function commitHold(candidate, delivery, zone, now)
    local channel = delivery.route
    channels.admitDelivery(delivery)
    local key = audienceKey(delivery)
    suspendedFinishes[key], savedHomeFinishes[key] = nil, nil
    -- Keep the previous group's identity for out-of-order joins after its Done expires.
    local _, departed = channels.homeHistory()
    local previousHome = candidate.previousHome or (departedBreak and departed)
    departedBreak = nil
    if previousHome ~= delivery.home then delivery.previousHome = previousHome end
    -- Inferred members from before this Hold can turn a newly readable slot into a false departure.
    rosterRoute, rosterMembers = channel, channels.observeRoster(channel)
    state = candidate
    state.entryDrink = nil
    state.ownMeal = nil
    state.watchWindow = nil
    state.phase, state.delivery, state.zone = "holding", delivery, zone
    delivery.tracked = { ids = {} }
    local _, spellsReadable = auras.observeEnd(delivery.tracked, observation, false, GetServerTime() - now)
    if spellsReadable then observeMealExpiry(state, delivery.tracked) end
    if state.expiry then waitUntil(state.expiry) end
    delivery.holdFrame = true
    C_Timer.After(0, function()
        delivery.holdFrame = nil
        if delivery.recheck then refresh("TIMER") end
    end)
end

announce = function(candidate, channel, zone, now)
    local pending = suspendedFinishes[unnamedHome]
    local lostHome = pending and pending.delivery.laterHomes and pending.delivery.laterHomes[""]
    if pending and not lostHome and (channel == "PARTY" or channel == "RAID")
        and not channels.senderHome(channel) then return end
    local db = HoldThePullDB
    if channel and not candidate.ownShown and addon.banner.enabled("own", "Hold", zone) then
        local handle
        candidate.ownShown, handle = addon.banner.show("Hold", "player", nil, true)
        if handle then
            candidate.ownHolds = candidate.ownHolds or {}
            candidate.ownHolds[#candidate.ownHolds + 1] = handle
        end
    end
    local delivery, result, blocked = comms.hold(channel, candidate.markerAttempted)
    if delivery and (not delivery.bannerOnly or delivery.marker) then
        candidate.blockedHold = nil
    elseif blocked then
        candidate.blockedHold = blocked
    end
    if (not delivery or delivery.retryOnly) and candidate.ownHolds and not candidate.ownMeal then
        -- A blocked or local-only Hold can be visible before there is a delivery to track its end.
        candidate.ownMeal = { ids = {} }
        auras.observeEnd(candidate.ownMeal, observation, false)
    end
    if not delivery then
        if result ~= nil then candidate.markerAttempted = true end
        return
    end
    if delivery.retryOnly then
        candidate.markerAttempted = true
    else
        commitHold(candidate, delivery, zone, now)
    end
    if delivery.retry then
        C_Timer.After(0, function()
            refresh("TIMER")
            local currentZone = channels.zone()
            local sameHold = delivery.retryOnly and candidate.phase == "watching" and next(candidate.samples)
                or candidate.phase == "holding" and candidate.delivery == delivery
            local active = state == candidate and sameHold and channels.route() == channel
                and not (saved or leaving or loading or candidate.signalEnd or candidate.endConfirmed
                    or candidate.mealEnded or delivery.interrupted or unsafe(playerCombat()))
                and db.enabled and currentZone == zone and channels.bannersEnabled(zone) and observation.live
            if comms.retryHold(candidate, delivery, active) then
                if delivery.retryOnly then
                    commitHold(candidate, delivery, zone, GetTime())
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
    local interrupted = delivery and delivery.interrupted
    local home, away = delivery and delivery.home, delivery and delivery.away
    local instance = delivery and delivery.instance
    local pendingInstanceJoin = instance and not away and channels.pendingInstanceJoin() or nil
    local currentHome, departedHome = channels.homeHistory()
    local afterHome, laterHomes = delivery and delivery.afterHome, delivery and delivery.laterHomes
    local zone = delivery and state.zone
    local mealEnded, auraCleared = delivery and state.mealEnded, delivery and state.auraCleared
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
        and previous.home == home and previous.away == away
        and previous.interrupted == interrupted
        and previous.ownFinished == (delivery and delivery.ownFinished)
        and previous.finishSent == (delivery and delivery.finishSent)
        and previous.skipSharedDone == (delivery and delivery.skipSharedDone)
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
        and previous.mealEnded == mealEnded
        and not pending and not previous.pendingDrinkIDs and not previous.pendingFood
        and (previousKinds and previousKinds.drink) == drink and (previousKinds and previousKinds.food) == food then
        return
    end

    db.resumeBreak = { route = route, marker = marker, markerRoute = markerRoute, markerInstance = markerInstance,
        markerRoster = markerRoster, bannerOnly = bannerOnly, home = home, away = away,
        interrupted = interrupted, ownFinished = delivery and delivery.ownFinished,
        finishSent = delivery and delivery.finishSent,
        skipSharedDone = delivery and delivery.skipSharedDone,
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
        mealEnded = mealEnded }
end

refresh = function(event, update)
    if saved then return end
    if leaving or loading then
        if state and not state.delivery and boundaries[event] then
            stop(not state.rearm)
            save()
        end
        return
    end
    local previous = state
    observe(event, update)
    if previous and not state then comms.dropHold(previous) end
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
        return { route = route, marker = marker, bannerOnly = not text, finished = phase == "route-changed" }
    end
end

local function validDelivery(route, marker, markerInstance, markerRoster)
    if isSecret(route) or isSecret(marker) or not routes[route] then return end
    return marker == nil or (comms.validId(marker) and
        (route ~= "INSTANCE_CHAT" or channels.validHomeID(markerInstance) or comms.validId(markerRoster)))
end

local function loadResume(db)
    local resume = db.resumeBreak
    if isSecret(resume) then return end
    if resume == nil then return importBreak(db) end
    if type(resume) ~= "table" then return end

    local finished, route, marker = resume.finished, resume.route, resume.marker
    if isSecret(finished) or type(finished) ~= "boolean"
        or isSecret(route) or isSecret(marker) then return end
    if route == nil then
        if finished and marker == nil then return resume end
        return
    end
    if route == "LOCAL" and marker == nil then
        -- Drop the solo delivery while keeping independent deferred group finishes and aura retirement.
        resume.route, resume.signalEnd = nil, nil
        resume.finished, resume.rearm = true, "clear"
        return resume
    end
    if validDelivery(route, marker, resume.markerInstance, resume.markerRoster) then return resume end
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
        anonymous = isSecret(tracked.anonymous) or tracked.anonymous == true,
        untyped = not isSecret(tracked.untyped) and tracked.untyped == true }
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
    local updates = readDrinkIDs(tracked.pendingUpdates)
    if updates and auras.allVisible(updates.ids, restored.ids) then
        restored.pendingUpdates = updates.ids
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
    if not restored.anonymous and next(restored.ids) and (restored.drink or restored.food)
        and not isSecret(tracked.removed) and tracked.removed == true then
        restored.removed = true
        local hidden = readDrinkIDs(tracked.hidden)
        restored.hidden = hidden and hidden.ids
    end
    return restored, expiry
end

local function restoreDelivery(resume)
    local route = resume.route
    local tracked, expiry = restoreTracked(resume)
    local delivery = { route = route, marker = resume.marker, tracked = tracked }
    delivery.bannerOnly = savedFlag(resume.bannerOnly)
    if not isSecret(resume.markerRoute) and resume.markerRoute == "INSTANCE_CHAT" and routes[route]
        and route ~= "INSTANCE_CHAT" then
        delivery.markerRoute = resume.markerRoute
        delivery.homeDone = delivery.marker and savedFlag(resume.homeDone)
    end
    if (delivery.markerRoute or route) == "INSTANCE_CHAT" and channels.validHomeID(resume.markerInstance) then
        delivery.markerInstance = resume.markerInstance
    end
    delivery.interrupted = savedFlag(resume.interrupted)
    delivery.ownFinished = savedFlag(resume.ownFinished)
    delivery.finishSent = savedFlag(resume.finishSent)
    delivery.skipSharedDone = savedFlag(resume.skipSharedDone)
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
        blockedHold = savedFlag(savedWindow.blockedHold),
        deadline = deadline, clock = now, offset = currentOffset }
    return owner
end

local function restore(reloading)
    local resume = saved
    if not resume then return end
    saved = nil
    HoldThePullDB.resumeBreak = nil
    if isSecret(reloading) or reloading ~= true then return end
    if savedFlag(resume.blockedHold) then addon.strings.blockedMessage("Hold") end
    channels.restoreHomeHistory(resume.currentHome, resume.departedHome)
    local remaining = 40
    local deferred = resume.deferredFinishes
    if not isSecret(deferred) and type(deferred) == "table" then
        for _, record in pairs(deferred) do
            if remaining == 0 then break end
            remaining = remaining - 1
            if not isSecret(record) and type(record) == "table"
                and validDelivery(record.route, record.marker, record.markerInstance, record.markerRoster) then
                local zone = not isSecret(record.zone) and zones[record.zone] and record.zone or nil
                local pending, expiry = restoreDelivery(record)
                pending.mealEnded = savedFlag(record.mealEnded) or savedFlag(record.auraCleared)
                suspendFinish({ zone = zone, delivery = pending, mealEnded = pending.mealEnded, expiry = expiry,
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
                local homeRoute, marker = finishRecord.route, finishRecord.marker
                local laterHomes = finishRecord.laterHomes
                local rememberedHomes = not isSecret(laterHomes) and type(laterHomes) == "table"
                if (not unnamed or rememberedHomes) and validDelivery(homeRoute, marker)
                    and (homeRoute == "PARTY" or homeRoute == "RAID") then
                    local zone = finishRecord.zone
                    if isSecret(zone) or not zones[zone] then zone = nil end
                    local tracked, homeExpiry = restoreTracked(finishRecord)
                    local pending = { route = homeRoute, marker = marker, away = true, tracked = tracked }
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
    state = { phase = stopped and "finished" or "holding", samples = {}, rearm = rearm, resuming = true,
        delivery = delivery, mealEnded = gap or savedFlag(resume.mealEnded), expiry = expiry,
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
            -- Resume the recorded Hold by matching its buffs.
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
    UI_ERROR_MESSAGE = true,
    PLAYER_DEAD = true, PLAYER_STARTED_MOVING = true,
    UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_AURA = true, UNIT_POWER_FREQUENT = true, UNIT_POWER_UPDATE = true, UNIT_MAXPOWER = true,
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
    if event == "UI_ERROR_MESSAGE" then
        if unit == LE_GAME_ERR_OUT_OF_MANA then
            comms.manaPress()
        end
        return
    end
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not isSecret(unit) and unit == "player" then thankBuffers.onEvent(event) end
        return
    end
    if thankBufferEvents[event] then thankBuffers.onEvent(event) end
    if manaEvents[event] or event == "UNIT_AURA" then
        if isSecret(unit) or unit ~= "player" then return end
        if manaEvents[event] and (isSecret(detail) or detail ~= "MANA") then return end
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
            state.resuming, state.proofRetryUntil = true, nil
            state.sawLiveMeal = nil
        end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        leaving = nil
        if loading then save() end
    elseif event == "LOADING_SCREEN_DISABLED" then
        loading = nil
    elseif event == "PLAYER_DEAD" then
        comms.cancelPendingMana(true)
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        inCombat = event == "PLAYER_REGEN_DISABLED"
        if inCombat then comms.rearmMana() end
    end
    if event == "PLAYER_REGEN_ENABLED" or event == restriction then
        comms.chatChanged()
    end
    refresh(event, event == "UNIT_AURA" and detail)
end

addon.runtime = { initialize = initialize, registerEvents = registerEvents, onEvent = onEvent,
    runtimeOnlyEvents = runtimeOnlyEvents,
    save = function()
        local window = saveWatchWindow()
        save(window)
        -- An unsent banner retry is lost on reload. A watching meal can still announce.
        if state and comms.holdBlocked(state) then
            if window then window.blockedHold = true
            elseif state.delivery then HoldThePullDB.resumeBreak.blockedHold = true end
        end
    end,
    restoreEntry = restoreEntry,
    savedRoute = function() return saved and saved.route end,
    update = function(setting)
        if setting == "ready" and not HoldThePullDB.ready then
            for _, pending in pairs(suspendedFinishes) do pending.delivery.bannerOnly = true end
        end
        if setting == "reset" then
            comms.cancelPendingMana()
            if state then state.blockedHold = nil end
            if next(seen) and (not state or state.phase == "watching") then
                state = state or {}
                stop(true)
            end
            thankBuffers.onEvent("SETTINGS")
            return
        end
        if setting == "enabled" or setting == "thankBuffers" or setting == thankBuffers.zoneSetting() then
            thankBuffers.onEvent("SETTINGS")
        end
        refresh("SETTINGS")
    end }
