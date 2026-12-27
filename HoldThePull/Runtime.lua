local _, addon = ...
local auras, comms = addon.auras, addon.comms
local isSecret, readableBoolean, channels = addon.isSecret, addon.readableBoolean, addon.channels
local positiveInteger = addon.isPositiveInteger
local thankBuffers = addon.thankBuffers

local restriction = "ADDON_RESTRICTION_STATE_CHANGED"
local expiryTolerance = 0.001
local holdTimeLimit = 1
local sampleProofWindow, sampleProofHorizon, sampleRetryInterval = 2.5, 5, 0.5
local maxDrinkIDs = 255
local unnamedHome = "departed"
local auraKinds = { "drink", "food" }
local routes = channels.routes
local zones = { openWorld = true, dungeons = true, raids = true }
local manaEvents = addon.power.manaEvents
local boundaries = { PLAYER_STARTED_MOVING = true, PLAYER_DEAD = true, PLAYER_REGEN_DISABLED = true }
local thankBufferEvents = { PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, [restriction] = true,
    LOADING_SCREEN_ENABLED = true, LOADING_SCREEN_DISABLED = true, PLAYER_LEAVING_WORLD = true,
    PLAYER_ENTERING_WORLD = true, PLAYER_DEAD = true }
local rosterEvents = { GROUP_ROSTER_UPDATE = true, GROUP_LEFT = true, PLAYER_ENTERING_WORLD = true }
local groupEvents = { GROUP_JOINED = true, GROUP_FORMED = true, GROUP_LEFT = true, GROUP_ROSTER_UPDATE = true,
    PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_DISABLED = true }
local scanEvents = { UNIT_AURA = true, PLAYER_ENTERING_WORLD = true, LOADING_SCREEN_DISABLED = true,
    PLAYER_REGEN_ENABLED = true, [restriction] = true, TIMER = true, SETTINGS = true, RESUMED = true }

local state, saved, savedBlockedHold, leaving, loading, inCombat
-- Set once a combat event confirms inCombat. Until then it holds the reading taken at load.
local combatChanged
local seen, unclear, observation = {}, false
local partialDrinkIDs
-- A Drink named in the added buffs while its slot is hidden.
local hiddenDrink
local drinkSpellObservations, drinkSpellZone
local drinkDeadlines = {}
local unresolvedDrink = {}
local unidentifiedIDs = { [false] = true }
local wakeAt, queuedWake, deferringWake
local suspendedFinishes, savedHomeFinishes = {}, {}
local departedBreak
-- Groups that already heard Hold during this meal, by "chat" or "banner".
-- Entry 1 records who heard Hold in an unnamed party (true) and who joined it afterward ("joined").
local toldHomes = {}
local savedGroups
local refresh, announce, save
local rosterRoute, rosterMembers
local pendingOwnHold

local function refreshRoster(channel, snapshot)
    if not channel then return end
    local previous = rosterRoute == channel and rosterMembers or nil
    local members, changed = channels.observeRoster(channel, previous, nil, snapshot)
    local routeChanged = rosterRoute and channel ~= rosterRoute
    rosterRoute, rosterMembers = channel, members
    return routeChanged or (previous and changed)
end


local function scheduleWake(at)
    if wakeAt and wakeAt <= at then return end
    wakeAt = at
    C_Timer.After(math.max(0, at - GetTime()), function()
        if wakeAt ~= at then return end
        wakeAt = nil
        refresh("TIMER")
    end)
end

local function waitUntil(at)
    if wakeAt and wakeAt <= at then return end
    if deferringWake then
        if not queuedWake or at < queuedWake then queuedWake = at end
        return
    end
    scheduleWake(at)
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
    toldHomes = {}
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

-- After you leave an unnamed party, the members of the next one show whether it heard Hold.
-- Nil when some heard it and some didn't, or a name is hidden.
-- The last party's names can outlast a join, so they get a second to change.
local function membersHeard(channel, before)
    local members = before and comms.groupMembers(channel)
    if not members or not next(members) then return end
    local last = before.lastRoster
    local heard, missed, overlap = false, false, false
    for member in pairs(members) do
        local status = before[member]
        if status == true then heard = true
        elseif status ~= "joined" then missed = true end
        if type(last) == "table" and last[member] then overlap = true end
    end
    if heard and missed then return end
    local deadline = before.rosterUntil
    if not heard and overlap and deadline and GetTime() < deadline then return waitUntil(deadline) end
    return heard
end

local function rememberMembers(channel, heard)
    local home = channels.homeHistory()
    local known = toldHomes[1] or (heard and not home and {})
    if not known then return end
    local members, roster = comms.groupMembers(channel)
    if not members then return end
    if home then
        known.lastRoster = members
    else
        for member in pairs(members) do known[member] = heard or known[member] or "joined" end
        toldHomes[1] = known
    end
    return roster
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
    return interruptChat or (not delivery.interrupted and not delivery.bannerOnly and addon.profile.ready)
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

local function hideOwnHolds(owner)
    for _, handle in ipairs(owner.ownHolds or {}) do addon.banner.hide(handle) end
    owner.ownHolds = nil
end

local function finishDelivery(owner, channel, zoneEnabled, interruptChat)
    local delivery = owner.delivery
    if not delivery then return end
    if delivery.interrupted then
        -- Only combat entry supplies a chat choice, including false for banners alone.
        owner.interruptedMeal, owner.delivery = delivery.tracked, nil
        owner.interruptedMeal.combatInterrupted = true
        if interruptChat == nil then return end
    end
    if not finishEnabled(delivery, interruptChat) then
        owner.delivery = nil
        return
    end
    if not owner.endConfirmed then return end
    local zone, readable = channels.zone()
    if not delivery.interrupted and channels.doneMuted(zone or owner.zone) then delivery.bannerOnly = true end
    local recheck = not delivery.interrupted and function() return not deadOrGhost() end
    local kind = delivery.interrupted and "Interrupted" or "Done"
    local canFinish = finishChannel(delivery, channel, zoneEnabled)
    local away = delivery.away and not delivery.needsName
    if away and owner == state and delivery.route ~= "INSTANCE_CHAT" then departedBreak = true end
    -- A fight during loading or a reload can end the break before we can see the meal again.
    if owner.quietAfterReloadCombat and not delivery.interrupted then
        owner.delivery = nil
        return
    end
    -- Your own finish doesn't need to identify the party you left.
    local regrouped = owner == state and delivery.laterHomes and (channel == "PARTY" or channel == "RAID")
    if (canFinish or regrouped) and not delivery.ownFinished and addon.banner.enabled("own", kind, zone) then
        addon.banner.show(kind, "player")
        delivery.ownFinished = true
    end
    if away then
        if not delivery.markerRoute then
            owner.delivery = nil
            return
        end
        -- A separate dungeon group can still receive its own finish.
        delivery.homeDone, delivery.ownFinished = true, true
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
    if inCombat and combatChanged then return true end
    local ok, combat = pcall(UnitAffectingCombat, "player")
    if ok and not isSecret(combat) and type(combat) == "boolean" then return combat end
end

local function unsafe(combat)
    return combat ~= false or deadOrGhost()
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
        if record.count == 0 then return end
    end
    return record
end

local function retainDrinkIDs(record, aura, pending, histories)
    if not (record and record.ids) then
        if partialDrinkIDs then return record end
        local visible = aura and aura.ids
        if not record or not visible or not next(visible) then return end
        -- These are the only possible survivors of the unidentified Drink.
        record.ids, record.count = {}, 0
        return includeDrinks(record, visible)
    end
    for id in pairs(record.ids) do
        local bound = record.byID and record.byID[id]
        local spell = aura and aura.byID and aura.byID[id]
        if spell and (not bound or spell == 0 or bound == spell) then
            if not bound and spell > 0 then
                record.byID = record.byID or {}
                record.byID[id] = spell
            end
        elseif spell or not unclear then
            record = forgetDrink(record, id)
            if pending then pending[id] = nil end
            if histories then histories[id] = nil end
        end
    end
    return record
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

local function removeQualifiedDrink(owner, pending, id)
    local entry = owner.entryDrink
    local sample = owner.samples and owner.samples.drink
    if entry and entry.histories then entry.histories[id] = nil end
    if sample and sample.histories then sample.histories[id] = nil end
    if pending then pending[id] = nil end
    owner.entryDrink = forgetDrink(entry, id)
    owner.qualifiedDrink = forgetDrink(owner.qualifiedDrink, id)
end

local function scanAuras(now, update, prefix)
    local wasDrinking = seen.drink
    local observedSlots, expiredDrinks, occupiedIDs
    seen, unclear, observedSlots, expiredDrinks, occupiedIDs, observation =
        auras.scan(now, drinkSpellObservations, update, prefix)
    local visibleDrink = observedSlots and observedSlots[1]
    if unclear and not visibleDrink and observation.addedDrink then
        -- Rearm Out of Mana now. hiddenDrink keeps it quiet until the Drink ends.
        comms.rearmMana(true)
        hiddenDrink = observation.addedDrink
    elseif visibleDrink or not unclear or expiredDrinks[hiddenDrink]
        or (observation.removed and observation.removed[hiddenDrink]) then
        if visibleDrink and not wasDrinking then comms.rearmMana(true) end
        hiddenDrink = nil
    end
    local auraGap = not unclear and not next(seen) and not visibleDrink
    drinkSpellObservations = auras.observeDrinkSpells(drinkSpellObservations, observedSlots, expiredDrinks, unclear)
    local owner = state
    local wasQualified = owner and owner.qualifiedDrink
    local pending = owner and owner.pendingSamples and owner.pendingSamples.drink
    if owner or next(drinkDeadlines) then
        for id in pairs(expiredDrinks) do
            if owner then removeQualifiedDrink(owner, pending, id) end
        end
        for id in pairs(occupiedIDs) do
            drinkDeadlines[id] = nil
            if owner then removeQualifiedDrink(owner, pending, id) end
        end
    end
    auras.addDrinkSlots(seen, observedSlots)
    local eligibleIDs = seen.drink and seen.drink.ids
    partialDrinkIDs = unclear
    updateDrinkDeadlines(eligibleIDs, expiredDrinks, now)
    if pending and pending[false] and owner.phase == "holding" and not partialDrinkIDs
        and seen.drink and seen.drink.size == 1 then
        -- Bind the pending sample to the only Drink in this complete scan.
        local id = next(eligibleIDs)
        pending[id], pending[false] = pending[id] or pending[false], nil
    end
    if not partialDrinkIDs and pending then
        for id in pairs(pending) do
            if not eligibleIDs or (id and not eligibleIDs[id]) then pending[id] = nil end
        end
    end
    if owner then
        local sample = owner.samples and owner.samples.drink
        local histories = sample and sample.histories
        owner.qualifiedDrink = retainDrinkIDs(owner.qualifiedDrink, seen.drink, pending, histories)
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
    if entry then
        for id, expiry in pairs(entry.ids) do
            if type(expiry) == "number" and now >= expiry then
                candidates = forgetDrink(candidates, id)
                entry = forgetDrink(entry, id)
            end
        end
    end
    local watching = breakState.phase == "watching"
    if ids then
        candidates = includeDrinks(candidates, ids, true, aura.byID)
        if watching then
            entry = includeDrinks(entry, ids, true, aura.byID)
            if not entry.ids then entry = includeDrinks(nil, ids, true, aura.byID) end
        end
    end
    if entry then
        for id in pairs(entry.ids) do
            if drinkDeadlines[id] then entry.ids[id] = drinkDeadlines[id] end
        end
    end
    breakState.qualifiedDrink, breakState.entryDrink = candidates, entry
end

local function sampledDrinkIDs(owner, previous, visible)
    local proof = owner.entryDrink or owner.qualifiedDrink
    if not proof.ids then return visible end
    if not partialDrinkIDs and auras.allVisible(visible, proof.ids) then return visible end
    local ids = {}
    for id in pairs(proof.ids) do
        if visible[id] or (partialDrinkIDs and previous and previous[id]) then ids[id] = true end
    end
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
        if owner.phase == "watching" and observation.expires and observation.expires[id] then
            history.expires = observation.expires[id]
        end
    end
    return sample, continuing
end

local function retireOwnMeal(owner)
    hideOwnHolds(owner)
    owner.ownMeal = nil
end

local function recovery(breakState, now)
    local samples = breakState.samples
    local continuing = false
    for _, kind in ipairs(auraKinds) do
        local aura = seen[kind]
        local obscured = kind == "drink" and unclear and breakState.qualifiedDrink
        if kind == "drink" then trackDrink(breakState, aura, now) end
        if aura then
            local sample, sameAura = trackAuras(breakState, kind, aura)
            continuing = continuing or sameAura
            samples[kind] = sample
        elseif breakState.qualifiedDrink and obscured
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
        breakState.holdUntil = nil
    end
end

local function watcher(zone, channel)
    return { phase = "watching", samples = {}, zone = zone, route = channel }
end

local function saveWatchWindow()
    if not state or state.phase ~= "watching" or not state.route or not state.zone then return end
    if state.watchWindow then return state.watchWindow end
    local meals, expires, deadline = {}, {}, state.holdUntil
    for _, kind in ipairs(auraKinds) do
        -- A hidden Drink leaves the samples but keeps its history here.
        local sample = state.samples[kind] or (kind == "drink" and state.entryDrink)
        local histories = sample and sample.histories
        local pending = state.pendingSamples and state.pendingSamples[kind]
        local ids = {}
        for id, history in pairs(histories or {}) do
            if id and history.spell then ids[id], expires[id] = history.spell, history.expires end
        end
        for id, history in pairs(pending or {}) do
            if id and history.spell then
                ids[id], expires[id] = history.spell, history.expires
                deadline = math.min(deadline or math.huge, history.holdUntil)
            end
        end
        if next(ids) then meals[kind] = ids end
    end
    if not deadline or not next(meals) then return end
    local now = GetTime()
    return { route = state.route, zone = state.zone, meals = meals,
        expires = expires, deadline = deadline, clock = now, offset = GetServerTime() - now }
end

local function watcherIDs(meals)
    local ids = {}
    for _, spells in pairs(meals) do
        for id, spell in pairs(spells) do ids[id] = spell end
    end
    return ids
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

local function canInterrupt(owner)
    return owner.phase == "holding" and not (owner.auraCleared or owner.mealEnded or owner.signalEnd)
end

local function checkEnd(owner, event, now, combat)
    local delivery = owner.delivery
    if delivery.interrupted then
        owner.endConfirmed = true
        return
    end
    if event == "PLAYER_REGEN_DISABLED" and canInterrupt(owner) then
        -- Combat can hide the meal. Only this event gets a chance to announce the interruption.
        delivery.interrupted, owner.endConfirmed = true, true
        return not delivery.bannerOnly and addon.profile.announceInterrupted
    end
    local tracked = delivery.tracked
    local moved = event == "PLAYER_STARTED_MOVING" and not delivery.holdFrame and combat == false
    local newIdentity, refreshed, finishUncertain = observeMealChanges(tracked)
    if owner.signalEnd and (observation.drink or observation.food) and (newIdentity or refreshed) then
        owner.phase, owner.samples = "holding", {}
        owner.signalEnd, owner.rearm, owner.mealEnded, owner.endConfirmed = nil, nil, nil, nil
    end
    if (owner.signalEnd or moved or observation.live)
        and (observation.missingIdentity
            or (not observation.complete and not (observation.removed and observation.reachedEnd))) then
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
    owner.endConfirmed = owner.signalEnd
        and ((visible and not finishUncertain) or ended or (hiddenMove and comms.finishLocked()))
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

local function resumedMeal(tracked)
    local replaced = mealReplaced(tracked)
    if replaced then return true end
    -- After a reset or switch, keep overlapping food and drink in the same retired break.
    if replaced == false and not tracked.combatInterrupted
        and observation.mealIDs.food and observation.mealIDs.drink then
        auras.observeEnd(tracked, observation, false, tracked.clockOffset)
        return
    end
    if not tracked.signalExpires or not observation.expires then return end
    for id, before in pairs(tracked.signalExpires) do
        local expires = observation.expires[id]
        if before and expires and expires > before + expiryTolerance then return true end
    end
end

-- Returns whether the break ended and which finish banner to show. Death ends it without one.
local function watchedHoldFinish(owner, event, now, combat, changingRoute)
    if event == "PLAYER_REGEN_DISABLED" then return true, "Interrupted" end
    if event == "PLAYER_DEAD" then return true end
    local tracked = owner.ownMeal
    if unsafe(combat) then
        local dead = (owner.blockedHold or owner.ownFinish) and UnitIsDead("player")
        return not isSecret(dead) and dead == true and auras.observeEnd(tracked, observation, event == "UNIT_AURA")
    end
    local moved = event == "PLAYER_STARTED_MOVING"
    if moved and (owner.blockedHold or owner.ownFinish) then return true, "Done" end
    -- observeEnd updates the tracked IDs to the current meal.
    local replaced = changingRoute and mealReplaced(tracked)
    local ended, readable = auras.observeEnd(tracked, observation, event == "UNIT_AURA")
    if readable then
        observeMealExpiry(owner, tracked)
        if ended or replaced or auras.mealExpired(tracked, observation, owner.expiry and now >= owner.expiry)
            or (moved and observation.live and auras.allVisible(tracked.ids, observation.ids)) then
            return true, "Done"
        end
        if owner.expiry and now < owner.expiry then
            waitUntil(owner.expiry)
        elseif owner.expiry and tracked.pendingUpdates and now < owner.expiry + sampleProofHorizon then
            waitUntil(now + sampleRetryInterval)
        end
    end
end

local function continuesAfterLoading(id, sample, after)
    if after then
        if sample.savedFood then return true end
        if id and after.ids[id] then
            local spell = observation.ids[id]
            return not (sample.spell and spell and spell > 0 and spell ~= sample.spell)
        end
        if not id then return nil end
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
        pending.signalEnd, pending.auraCleared, pending.mealEnded, pending.endConfirmed = nil, nil, nil, nil
        pending.expiry, pending.sawLiveMeal = nil, nil
    end
    local interruptChat = checkEnd(pending, event, now, combat)
    delivery.tracked.breakExpiry = pending.expiry or false
    delivery.signalEnd, delivery.auraCleared = pending.signalEnd, pending.auraCleared
    delivery.mealEnded = pending.mealEnded
    return interruptChat
end

local function observe(event, update, roster)
    local prefix
    if event == "UNIT_AURA" and not state and not pendingOwnHold and not next(suspendedFinishes)
        and not next(seen) and not drinkSpellObservations and not next(drinkDeadlines) then
        -- Hold waits for the fight to end, and PLAYER_REGEN_ENABLED scans the buffs then.
        if inCombat then return end
        if not hiddenDrink then
            local ok
            ok, prefix = pcall(auras.mealPrefix)
            if not ok or not prefix then return end
        end
    end
    local rosterCheck = rosterEvents[event]
    -- A drink can still be listed at expiry. The next mana update may see its replacement.
    local idleDrinkUpdate = not state and manaEvents[event] and observation and observation.drink
    local scan = scanEvents[event] or rosterCheck or idleDrinkUpdate or next(suspendedFinishes)
        or (state and state.delivery)
    local boundary = boundaries[event]
    local enabled = addon.character.enabled
    local currentDelivery = state and state.delivery
    if pendingOwnHold and (event == "PLAYER_DEAD" or not enabled) then
        retireOwnMeal(pendingOwnHold)
        pendingOwnHold = nil
    end
    if not groupEvents[event] and (next(suspendedFinishes)
        or (currentDelivery and (currentDelivery.markerRoute or currentDelivery.route) == "INSTANCE_CHAT")) then
        channels.observeInstanceRoster(currentDelivery, channels.instanceMembership(), suspendedFinishes)
    end
    if not state and not scan and not (pendingOwnHold and boundary) then return end
    if not state and event == "SETTINGS" and not next(suspendedFinishes) then return end
    if state and state.phase == "finished" and not state.delivery and not state.rearm
        and not scan and not boundaries[event] then return end

    local channel = channels.route()
    local rosterChanged
    if rosterCheck then rosterChanged = refreshRoster(channel, roster) end
    local unchangedRoster = event == "GROUP_ROSTER_UPDATE" and not rosterChanged
    if unchangedRoster and not state and not next(suspendedFinishes) and not pendingOwnHold then return end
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
    end
    local auraGap = scanned and scanAuras(now, update, prefix)
    -- The same event can end the meal and identify the party that should hear its finish.
    local deliveryHomes = toldHomes
    if auraGap or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_DEAD" then toldHomes = {} end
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
            -- Only the fight already in progress at reload missed its combat entry event.
            local reloadedFight = state.quietAfterReloadCombat and not combatChanged
            if dead and not state.delivery.interrupted
                and (not combat or state.phase ~= "holding" or reloadedFight) then
                -- The next readable scan may already show another drink.
                state.interruptedMeal, state.delivery, state.signalEnd = state.delivery.tracked, nil, nil
                state.interruptedMeal.combatInterrupted = true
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
        if owner and (owner.ownHolds or owner.ownMeal) then
            local announced = currentDelivery and (not currentDelivery.bannerOnly or currentDelivery.marker)
            local ended, kind
            if owner.phase == "watching" then
                ended, kind = watchedHoldFinish(owner, event, now, combat, owner == prior)
            end
            if ended or owner.endConfirmed or event == "PLAYER_DEAD" or channel == "LOCAL"
                or (not enabled and not announced) then
                retireOwnMeal(owner)
                if kind and (owner.blockedHold or owner.ownFinish) and channel and channel ~= "LOCAL"
                    and addon.banner.enabled("own", kind, zone) then
                    addon.banner.show(kind, "player")
                end
                if owner == prior then owner.ownShown = nil end
                pendingOwnHold = nil
            end
        end
    end
    if not state and not next(seen) then
        if unclear and previousWatcher and channel ~= "LOCAL" then
            state, previousWatcher.route = previousWatcher, channel
        end
        return
    end
    local watchWindow = state and state.watchWindow
    if watchWindow and not boundary and enabled and not unsafe(combat) then
        if not zoneReadable then return end
        if state.zone == zone and matchesWatcherMeal(watchWindow, observation.mealIDs) then
            if not channel or channel == "LOCAL" then return end
            state.blockedHold, state.ownFinish = nil, nil
        elseif not unclear then
            comms.dropHold(state)
            local previous = next(seen) and state
            state, watchWindow = watcher(zone, channel), nil
            if previous then state.ownShown, state.instanceHold = previous.ownShown, previous.instanceHold end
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
    local home = homeChanged and channels.homeHistory()
    local heard
    if home and delivery.laterHomes and not delivery.home then
        local told = deliveryHomes[home]
        heard = told or membersHeard(channel, deliveryHomes[1])
        if heard then
            if told then
                channels.identifyDelivery(home)
                delivery.bannerOnly = told == "banner" or nil
            else
                -- Keep the roster match provisional until a leave can name the original party.
                delivery.home, delivery.away = home, nil
            end
            homeChanged = not channels.inDeliveryHome(delivery)
        elseif heard == false then
            unchangedRoster = false
        end
    end
    if rosterCheck and delivery and not homeChanged then
        rememberMembers(channel)
    end
    local zoneBlocked = (zoneReadable or not (resuming or checkingSamples)) and not zoneEnabled
    local cleared = scanned and not partialDrinkIDs and not next(seen)
    local pauseBlocks = not enabled
        and not (home and toldHomes[home] == "chat" and channels.senderHome(channel) == home)
    local interrupted = boundary or pauseBlocks or unsafe(combat) or zoneBlocked or channel == "LOCAL"
    if (resuming or checkingSamples) and state.phase == "watching" and not boundary then
        if interrupted or zoneChanged then
            state = nil
        elseif not scanned then
            return
        else
            state = resumeWatcher(state, now, zoneReadable)
            if not zoneReadable then return end
        end
    end
    if state and state.phase == "holding" then
        -- A meal that outlasted the fight still gets its real Done.
        if state.quietAfterReloadCombat and combat == false and observation.live then
            state.quietAfterReloadCombat = nil
        end
        if state.endConfirmed then
            if homeChanged and zone then
                local kind = delivery.interrupted and "Interrupted" or "Done"
                if not delivery.interrupted and channels.doneMuted(zone) then delivery.bannerOnly = true end
                if not addon.banner.enabled("own", kind, zone) then delivery.ownFinished = true end
                if not addon.banner.enabled("share", kind, zone) then delivery.skipSharedDone = true end
            end
            stop(not state.auraCleared)
        elseif homeChanged and home and (delivery.home or heard == false) and channel ~= "INSTANCE_CHAT"
            and next(seen) and zoneReadable and not interrupted and not unchangedRoster then
            -- A different group hasn't heard about this break. The old group's Done goes with the old group.
            if not delivery.bannerOnly or delivery.marker then
                local how = delivery.bannerOnly and "banner" or "chat"
                if delivery.home then toldHomes[delivery.home] = how else toldHomes[1].how = how end
            end
            prior, state = state, nil
        elseif interrupted or routeChanged or homeChanged or not zoneReadable then
            return
        else
            state.resuming = nil
            if delivery.waitForChat and (event == restriction or event == "PLAYER_REGEN_ENABLED") then
                comms.retryHold(state, delivery, observation.live)
            end
        end
    elseif state and state.phase == "watching" and (boundary or (interrupted and state.ownShown)) then
        local window = saveWatchWindow()
        stop(true)
        if window then
            state.interruptedMeal = { ids = watcherIDs(window.meals), combatInterrupted = true }
            if combat or event == "PLAYER_DEAD" then
                state.interruptedMeal.signalExpires, state.interruptedMeal.clockOffset = window.expires, window.offset
            end
        end
    end
    local rearmed
    if state and state.phase == "finished" then
        -- Combat can hide the gap between an interrupted meal and the next one.
        if state.auraCleared or (auraGap and observation.complete and not observation.missingIdentity)
            or (not state.signalEnd and state.rearm == "awaiting-clear" and cleared)
            or (state.interruptedMeal and scanned and combat == false and resumedMeal(state.interruptedMeal)) then
            state.rearm = "clear"
        end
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
        if previousWatcher and (previousWatcher.ownHolds or previousWatcher.ownMeal) then
            pendingOwnHold = previousWatcher
        end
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
    if prior and (prior.ownShown or prior.ownMeal or prior.delivery or prior.instanceHold) then
        -- Only the group announcement needs the new route.
        state.ownHolds = prior.ownHolds
        state.ownMeal = prior.ownMeal or (prior.ownHolds and prior.delivery and prior.delivery.tracked)
        state.ownShown = prior.ownShown
        state.ownFinish = prior.ownFinish
        if state.ownMeal and not state.expiry then state.expiry = prior.expiry end
        state.instanceHold = prior.delivery and prior.delivery.markerRoute and prior.delivery or prior.instanceHold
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
        if state.ownHolds or state.ownMeal then pendingOwnHold = state end
        state = nil
        if not next(suspendedFinishes) and not pendingOwnHold then wakeAt, queuedWake = nil, nil end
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
    local instance = candidate.instanceHold
    if instance then
        delivery.marker, delivery.markerRoute = instance.marker, instance.markerRoute
        delivery.markerInstance, delivery.markerRoster = instance.markerInstance, instance.markerRoster
        delivery.markerGeneration, delivery.markerRestored = instance.markerGeneration, instance.markerRestored
        candidate.instanceHold = nil
    end
    local channel = delivery.route
    channels.admitDelivery(delivery)
    local key = audienceKey(delivery)
    suspendedFinishes[key], savedHomeFinishes[key] = nil, nil
    -- Keep the previous group's identity for out-of-order joins after its Done expires.
    local _, departed = channels.homeHistory()
    local previousHome = candidate.previousHome or (departedBreak and departed)
    departedBreak = nil
    if previousHome ~= delivery.home then delivery.previousHome = previousHome end
    local roster = not delivery.laterHomes and channel ~= "INSTANCE_CHAT" and rememberMembers(channel, true)
    -- Inferred members from before this Hold can turn a newly readable slot into a false departure.
    rosterRoute, rosterMembers = channel, channels.observeRoster(channel, nil, nil, roster)
    state = candidate
    state.entryDrink = nil
    state.ownMeal, state.ownFinish = nil, nil
    state.watchWindow = nil
    state.phase, state.delivery, state.zone = "holding", delivery, zone
    delivery.tracked = { ids = {} }
    local _, spellsReadable = auras.observeEnd(delivery.tracked, observation, false, GetServerTime() - now)
    if spellsReadable then observeMealExpiry(state, delivery.tracked) end
    if state.expiry then waitUntil(state.expiry) end
    delivery.holdFrame = true
    C_Timer.After(0, function()
        delivery.holdFrame = nil
        if delivery.recheck and state == candidate then refresh("TIMER") end
    end)
end

announce = function(candidate, channel, zone, now)
    local pending = suspendedFinishes[unnamedHome]
    local lostHome = pending and pending.delivery.laterHomes and pending.delivery.laterHomes[""]
    if pending and not lostHome and (channel == "PARTY" or channel == "RAID")
        and not channels.senderHome(channel) then return end
    -- When the leave comes first, the join can still name a group that already heard Hold.
    local home = channel ~= "INSTANCE_CHAT" and channels.homeHistory()
    local unnamed = next(toldHomes) and channel ~= "INSTANCE_CHAT" and not home
    candidate.nameUntil = unnamed and (candidate.nameUntil or now + holdTimeLimit) or nil
    if unnamed and now < candidate.nameUntil then return waitUntil(candidate.nameUntil) end
    if channel and not candidate.ownShown and addon.banner.enabled("own", "Hold", zone) then
        candidate.ownShown, candidate.ownHolds = true, { addon.banner.show("Hold", "player", nil, true) }
    end
    if candidate.instanceHold and (channels.bannerRoute() ~= "INSTANCE_CHAT"
        or comms.pairedMarkerRoute(candidate.instanceHold) == false) then candidate.instanceHold = nil end
    local told, mixed = home and toldHomes[home]
    local how = home and not told and toldHomes[1] and toldHomes[1].how
    if how then
        local heard = membersHeard(channel, toldHomes[1])
        if heard ~= false then told, mixed = how, heard == nil end
    end
    if told then
        -- We know how this party heard Hold but no longer have its marker.
        candidate.blockedHold, candidate.ownFinish = nil, nil
        local delivery = { route = channel, home = not mixed and home or nil, bannerOnly = told == "banner" or nil }
        -- This may be the unnamed party again. A roster update can still settle it.
        if mixed then channels.restoreUnidentifiedDelivery(delivery, nil, { [home] = true }) end
        commitHold(candidate, delivery, zone, now)
        return
    end
    local delivery, result, blocked = comms.hold(channel, candidate.markerAttempted or candidate.instanceHold)
    if delivery and (not delivery.bannerOnly or delivery.marker) then
        candidate.blockedHold, candidate.ownFinish = nil, nil
    elseif blocked then
        candidate.blockedHold, candidate.ownFinish = blocked, true
    end
    if (not delivery or delivery.retryOnly) and (candidate.ownHolds or blocked) then
        local spellsReadable
        if not candidate.ownMeal then
            -- A chat lock can delay Hold, but your own finish still follows the meal.
            candidate.ownMeal = { ids = {} }
            _, spellsReadable = auras.observeEnd(candidate.ownMeal, observation, false)
        end
        if spellsReadable then observeMealExpiry(candidate, candidate.ownMeal) end
        if candidate.expiry and now < candidate.expiry then waitUntil(candidate.expiry) end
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
            if state ~= candidate then return comms.dropRetry(delivery) end
            refresh("TIMER")
            local currentZone = channels.zone()
            local sameHold = delivery.retryOnly and candidate.phase == "watching" and next(candidate.samples)
                or candidate.phase == "holding" and candidate.delivery == delivery
            local active = state == candidate and sameHold and channels.route() == channel
                and not (saved or leaving or loading or candidate.signalEnd or candidate.endConfirmed
                    or candidate.mealEnded or delivery.interrupted or unsafe(playerCombat()))
                and addon.character.enabled and currentZone == zone
                and channels.bannersEnabled(zone) and observation.live
            if comms.retryHold(candidate, delivery, active) then
                if delivery.retryOnly then
                    delivery.retryOnly = nil
                    commitHold(candidate, delivery, zone, GetTime())
                end
                save()
            elseif delivery.retryOnly then
                if delivery.waitForChat then
                    delivery.retryOnly = nil
                    commitHold(candidate, delivery, zone, GetTime())
                    save()
                else
                    comms.dropRetry(delivery)
                end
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

save = function(watchWindow)
    if saved then return end
    local db = HoldThePullDB
    db.toldHomes = next(toldHomes) and toldHomes or nil
    db.currentHome, db.departedHome = channels.homeHistory()
    local previous = db.resumeBreak
    local watching = not state or state.phase == "watching"
    local homeFinishes = next(savedHomeFinishes) and savedHomeFinishes or nil
    if watching and not homeFinishes and not watchWindow then
        if previous then db.resumeBreak = nil end
        return
    end

    local delivery = not watching and state.delivery or nil
    local tracked = delivery and delivery.tracked or (state and state.interruptedMeal)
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
    local afterHome, laterHomes = delivery and delivery.afterHome, delivery and delivery.laterHomes
    local zone = delivery and state.zone
    local mealEnded, auraCleared = delivery and state.mealEnded, delivery and state.auraCleared
    local finished = watching or state.phase == "finished"
    local rearm = watching and "clear" or state.rearm
    local quiet = not finished and state.quietAfterReloadCombat or nil
    local kinds = not finished and (state.resumeKinds or state.samples) or nil
    local drink, food = kinds and kinds.drink and true, kinds and kinds.food and true
    local qualifiedIDs = not finished and state.qualifiedDrink and state.qualifiedDrink.ids or nil
    local qualifiedSpells = not finished and state.qualifiedDrink and state.qualifiedDrink.byID or nil
    local previousKinds = previous and previous.kinds
    local pending = not finished and state.pendingSamples
    if previous and previous.finished == finished and previous.route == route and previous.marker == marker
        and previous.markerRoute == markerRoute and previous.markerInstance == markerInstance
        and previous.markerRoster == markerRoster
        and previous.bannerOnly == bannerOnly
        and previous.home == home and previous.away == away
        and previous.interrupted == interrupted
        and previous.quietAfterReloadCombat == quiet
        and previous.ownFinished == (delivery and delivery.ownFinished)
        and previous.finishSent == (delivery and delivery.finishSent)
        and previous.skipSharedDone == (delivery and delivery.skipSharedDone)
        and previous.instance == instance and previous.pendingInstanceJoin == pendingInstanceJoin
        and previous.previousHome == (delivery and delivery.previousHome)
        and previous.needsJoin == (delivery and delivery.needsJoin)
        and previous.deferredFinishes == homeFinishes and previous.afterHome == afterHome
        and previous.laterHomes == laterHomes
        and previous.zone == zone and previous.rearm == rearm
        and previous.watchWindow == watchWindow
        and previous.auraCleared == auraCleared and previous.signalEnd == (not watching and state.signalEnd or nil)
        and previous.tracked == tracked
        and previous.qualifiedDrinkIDs == qualifiedIDs and previous.qualifiedDrinkSpells == qualifiedSpells
        and previous.mealEnded == mealEnded
        and not pending and not previous.pendingDrinkIDs and not previous.pendingFood
        and (previousKinds and previousKinds.drink) == drink and (previousKinds and previousKinds.food) == food then
        return
    end

    db.resumeBreak = { route = route, marker = marker, markerRoute = markerRoute, markerInstance = markerInstance,
        markerRoster = markerRoster, bannerOnly = bannerOnly, home = home, away = away,
        interrupted = interrupted, ownFinished = delivery and delivery.ownFinished,
        quietAfterReloadCombat = quiet,
        finishSent = delivery and delivery.finishSent,
        skipSharedDone = delivery and delivery.skipSharedDone,
        instance = instance, pendingInstanceJoin = pendingInstanceJoin,
        previousHome = delivery and delivery.previousHome, needsJoin = delivery and delivery.needsJoin,
        finished = finished, zone = zone, deferredFinishes = homeFinishes,
        watchWindow = watchWindow,
        afterHome = afterHome, laterHomes = laterHomes,
        rearm = rearm, auraCleared = auraCleared, kinds = kinds and { drink = drink, food = food },
        tracked = tracked, signalEnd = not watching and state.signalEnd or nil,
        pendingDrinkIDs = pending and pending.drink and pendingDrinkIDs(pending.drink) or nil,
        pendingFood = pending and pending.food and true or nil,
        qualifiedDrinkIDs = qualifiedIDs,
        qualifiedDrinkSpells = qualifiedSpells, mealEnded = mealEnded }
end

refresh = function(event, update, roster)
    if saved then return end
    if leaving or loading then
        if event == "PLAYER_REGEN_DISABLED" and state and canInterrupt(state) then
            state.quietAfterReloadCombat = true
            save()
        elseif state and not state.delivery and boundaries[event] then
            stop(not state.rearm)
            save()
        end
        return
    end
    local previous = state
    local delivery = previous and previous.delivery
    local wasDeferring, previousWake = deferringWake, queuedWake
    deferringWake, queuedWake = true, nil
    local ok, err = pcall(observe, event, update, roster)
    local pending = queuedWake
    deferringWake, queuedWake = wasDeferring, previousWake
    if not ok then error(err, 0) end
    if pending and (state or pendingOwnHold or next(suspendedFinishes)) then waitUntil(pending) end
    if previous and not state then comms.dropHold(previous) end
    if delivery and not (state and state.phase == "holding" and state.delivery == delivery) then
        comms.dropRetry(delivery)
    end
    save()
end

local function validDelivery(route, marker, markerInstance, markerRoster)
    if not routes[route] then return end
    return marker == nil or (comms.validId(marker) and
        (route ~= "INSTANCE_CHAT" or channels.validHomeID(markerInstance) or comms.validId(markerRoster)))
end

local function loadResume(db)
    local resume = db.resumeBreak
    if type(resume) ~= "table" then return end

    local finished, route, marker = resume.finished, resume.route, resume.marker
    if type(finished) ~= "boolean" then return end
    if route == nil then
        if finished and marker == nil then return resume end
        return
    end
    if validDelivery(route, marker, resume.markerInstance, resume.markerRoster) then return resume end
end

local function initialize()
    local db = HoldThePullDB
    pcall(thankBuffers.loadCooldowns)
    -- Login can save again before the reload is restored.
    saved = loadResume(db)
    savedGroups = { told = db.toldHomes, current = db.currentHome, departed = db.departedHome }
    if not saved then db.resumeBreak = nil end
end

local function readDrinkIDs(ids)
    if not (type(ids) == "table" and next(ids)) then return end
    local count = 0
    for id, value in pairs(ids) do
        count = count + 1
        if count > maxDrinkIDs or value ~= true or not positiveInteger(id) then return end
    end
    return { ids = ids, count = count }
end

local function readDrinkSpells(bindings, ids, size)
    if not (type(bindings) == "table" and next(bindings)) then return end
    local byID, count = {}, 0
    for id, spell in pairs(bindings) do
        count = count + 1
        if count > size or not positiveInteger(id) or not positiveInteger(spell)
            or (ids and not ids[id]) then return end
        byID[id] = spell
    end
    return byID
end

local function readDrinkRecord(ids, bindings)
    local record = readDrinkIDs(ids)
    if not record then return end
    record.byID = readDrinkSpells(bindings, record.ids, record.count)
    return record
end

local function savedFlag(value)
    return value == true or nil
end

local function restoreTracked(record)
    local tracked, kinds = record.tracked, record.kinds
    if type(tracked) ~= "table" then
        local pending = record.pendingDrinkIDs
        local food = record.pendingFood == true
        local drink = pending == true or readDrinkIDs(pending) ~= nil
        if type(kinds) == "table" then
            food = food or kinds.food == true
            drink = drink or kinds.drink == true
        end
        if food or drink then return { ids = {}, food = food, drink = drink } end
        return { ids = {}, food = true, drink = true }
    end
    local restored = { ids = {}, drink = tracked.drink == true, food = tracked.food == true,
        anonymous = tracked.anonymous == true,
        combatInterrupted = savedFlag(tracked.combatInterrupted) }
    local anonymousSpells = readDrinkIDs(tracked.anonymousSpells)
    restored.anonymousSpells = anonymousSpells and anonymousSpells.ids
    if type(tracked.ids) ~= "table" then return restored end
    local count = 0
    for id, spell in pairs(tracked.ids) do
        count = count + 1
        if count > maxDrinkIDs or not positiveInteger(id) or (spell ~= 0 and not positiveInteger(spell)) then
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
    if type(offset) == "number" and math.abs(offset) < math.huge and type(deadlines) == "table" then
        local clockOffset = GetServerTime() - GetTime()
        -- Server time is rounded to seconds. Keep the original clock if only its rounding changed.
        if math.abs(clockOffset - offset) < 1 then clockOffset = offset end
        restored.signalExpires, restored.clockOffset = {}, clockOffset
        local allTimed = true
        for id in pairs(restored.ids) do
            local deadline = deadlines[id]
            if deadline == false then
                restored.signalExpires[id], allTimed = false, false
            elseif type(deadline) ~= "number" or not (deadline >= 0 and deadline < math.huge) then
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
        if type(savedExpiry) == "number" and math.abs(savedExpiry) < math.huge then
            expiry = savedExpiry + (offset - clockOffset)
        elseif savedExpiry ~= nil or not allTimed then
            expiry = nil
        end
    end
    if tracked.removed == true and not restored.anonymous and next(restored.ids)
        and (restored.drink or restored.food) then
        restored.removed = true
        local hidden = readDrinkIDs(tracked.hidden)
        restored.hidden = hidden and hidden.ids
    end
    return restored, expiry
end

-- A break still going in the party we saved needs no join. A finish already owed still waits for one.
local function stillInHome(resume, home)
    return resume.finished == false and home == channels.homeHistory()
end

local function restoreDelivery(resume)
    local route = resume.route
    local tracked, expiry = restoreTracked(resume)
    local delivery = { route = route, marker = resume.marker, tracked = tracked }
    delivery.bannerOnly = savedFlag(resume.bannerOnly)
    if resume.markerRoute == "INSTANCE_CHAT" and routes[route] and route ~= "INSTANCE_CHAT" then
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
        if type(resume.laterHomes) == "table" then
            channels.restoreUnidentifiedDelivery(delivery, nil, resume.laterHomes)
        end
        if channels.validHomeID(resume.home) then
            delivery.home, delivery.away = resume.home, savedFlag(resume.away)
        elseif not delivery.laterHomes then
            local valid = afterHome == true or channels.validHomeID(afterHome)
            channels.restoreUnidentifiedDelivery(delivery, valid and afterHome)
        end
        if channels.validHomeID(resume.previousHome) then
            delivery.previousHome = resume.previousHome
            if delivery.home and not stillInHome(resume, delivery.home) then
                delivery.away, delivery.needsName = true, true
            end
        end
        if not delivery.home then delivery.needsJoin = savedFlag(resume.needsJoin) end
    end
    return delivery, expiry
end

local function restoreWatchWindow(savedWindow)
    if type(savedWindow) ~= "table" then return end
    local route, zone = savedWindow.route, savedWindow.zone
    if not routes[route] or not zones[zone] then return end
    local savedMeals = savedWindow.meals
    if type(savedMeals) ~= "table" then return end
    local meals = {}
    for _, kind in ipairs(auraKinds) do
        local ids = readDrinkSpells(savedMeals[kind], nil, maxDrinkIDs)
        if ids and next(ids) then meals[kind] = ids end
    end
    if not next(meals) then return end
    local now = GetTime()
    local deadline, clock, offset = savedWindow.deadline, savedWindow.clock, savedWindow.offset
    local currentOffset = GetServerTime() - now
    local sameClock = type(clock) == "number" and clock >= 0 and clock <= now
        and type(offset) == "number" and math.abs(currentOffset - offset) < 1
    if not sameClock or type(deadline) ~= "number"
        or not (deadline >= 0 and deadline <= clock + holdTimeLimit) then
        deadline = now
    end
    local owner = watcher(zone, route)
    if savedFlag(savedWindow.blockedHold) then
        owner.blockedHold, owner.ownFinish = { text = route, banner = route }, true
    end
    owner.ownShown = savedFlag(savedWindow.ownShown)
    if comms.validId(savedWindow.marker) then
        local instance = channels.validHomeID(savedWindow.markerInstance) and savedWindow.markerInstance
        local members = comms.validId(savedWindow.markerRoster) and savedWindow.markerRoster
        if instance or members then
            owner.instanceHold = { markerRoute = "INSTANCE_CHAT", marker = savedWindow.marker,
                markerInstance = instance, markerRoster = members, markerRestored = true }
        end
    end
    local tracked = restoreTracked({ tracked = { ids = watcherIDs(meals),
        signalExpires = savedWindow.expires, clockOffset = offset } })
    owner.watchWindow = { route = route, zone = zone, meals = meals,
        expires = tracked.signalExpires, deadline = deadline, clock = now,
        offset = tracked.clockOffset or currentOffset }
    return owner
end

local function restore(reloading, saving)
    local groups = savedGroups
    savedGroups = nil
    if not isSecret(reloading) and reloading == true then
        channels.restoreHomeHistory(groups.current, groups.departed)
        for home, how in pairs(type(groups.told) == "table" and groups.told or {}) do
            if channels.validHomeID(home) and (how == "chat" or how == "banner") then
                toldHomes[home] = how
            elseif home == 1 and type(how) == "table" then
                local deadline = how.rosterUntil
                if type(deadline) ~= "number" or deadline > GetTime() + holdTimeLimit then
                    how.rosterUntil = nil
                end
                toldHomes[1] = how
            end
        end
    end
    local resume = saved
    if not resume then return end
    saved = nil
    HoldThePullDB.resumeBreak = nil
    if isSecret(reloading) or reloading ~= true then return end
    if savedFlag(resume.blockedHold) then
        if saving then
            savedBlockedHold = true
        else
            addon.strings.blockedMessage("Hold")
        end
    end
    local remaining = 40
    local deferred = resume.deferredFinishes
    if type(deferred) == "table" then
        for _, record in pairs(deferred) do
            if remaining == 0 then break end
            remaining = remaining - 1
            if type(record) == "table"
                and validDelivery(record.route, record.marker, record.markerInstance, record.markerRoster) then
                local zone = zones[record.zone] and record.zone or nil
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
    if delivery and delivery.home and not stillInHome(resume, delivery.home) then
        for _, pending in pairs(suspendedFinishes) do
            if not pending.delivery.homeDone then
                delivery.away, delivery.needsName = true, true
                break
            end
        end
    end
    local rearm = resume.rearm
    if rearm ~= "clear" and rearm ~= "awaiting-clear" then rearm = nil end
    local gap = delivery and savedFlag(resume.auraCleared)
    -- Older saves could record the empty return scan before marking the Hold finished.
    if gap and not stopped then stopped, rearm = true, "clear" end
    state = { phase = stopped and "finished" or "holding", samples = {}, rearm = rearm, resuming = true,
        delivery = delivery, ownShown = not stopped or nil,
        mealEnded = gap or savedFlag(resume.mealEnded), expiry = expiry,
        auraCleared = gap, signalEnd = savedFlag(resume.signalEnd),
        quietAfterReloadCombat = delivery and not stopped
            and (savedFlag(resume.quietAfterReloadCombat) or playerCombat() == true) or nil }
    local zone = resume.zone
    if delivery and type(zone) == "string" and zones[zone] then state.zone = zone end
    if stopped then
        if not delivery and rearm == "clear" then state = restoreWatchWindow(resume.watchWindow) or state end
        if not delivery and rearm == "awaiting-clear" then
            local tracked = restoreTracked(resume)
            if next(tracked.ids) then state.interruptedMeal = tracked end
        end
        return
    end
    local kinds = resume.kinds
    if type(kinds) == "table" then
        local resumeKinds = {}
        for _, kind in ipairs(auraKinds) do
            if kinds[kind] == true then resumeKinds[kind] = true end
        end
        state.resumeKinds = resumeKinds
    end
    if state.zone then
        local ids = resume.pendingDrinkIDs
        local known = readDrinkIDs(ids)
        local drink = known and known.ids or (ids == true and unidentifiedIDs)
        local food = resume.pendingFood == true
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
        -- Without a saved list of buff kinds, treat both as candidates.
        state.resumeKinds = { drink = true, food = true }
    end
    local pendingDrink = state.pendingSamples and state.pendingSamples.drink
    if state.resumeKinds.drink or pendingDrink then
        local ids = resume.qualifiedDrinkIDs
        state.qualifiedDrink = (state.resumeKinds.drink and ids == nil and {})
            or readDrinkRecord(ids, resume.qualifiedDrinkSpells)
        if not state.qualifiedDrink then state.resumeKinds.drink = nil end
    end
end

local runtimeOnlyEvents = {
    UI_ERROR_MESSAGE = true,
    PLAYER_DEAD = true, PLAYER_STARTED_MOVING = true,
    UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_AURA = true,
}

local function registerEvents(frame)
    for event in pairs(runtimeOnlyEvents) do
        if event:sub(1, 5) == "UNIT_" then
            frame:RegisterUnitEvent(event, "player")
        else
            frame:RegisterEvent(event)
        end
    end
    addon.registerOptionalEvent(frame, restriction)
end

local function observeHome(event, unit, detail, observed)
    local delivery = state and state.delivery
    local previous = channels.homeHistory()
    local changed = channels.observeSenderHome(event, unit, detail, homeFinish, delivery, observed, toldHomes)
    if changed and toldHomes[1] and (event == "GROUP_JOINED" or event == "GROUP_FORMED") and detail ~= previous then
        toldHomes[1].rosterUntil = GetTime() + holdTimeLimit
    end
    if not next(suspendedFinishes) then return changed end
    for _, key in ipairs({ unnamedHome, "home" }) do
        local pending = suspendedFinishes[key]
        if pending and audienceKey(pending.delivery) ~= key then
            suspendedFinishes[key], savedHomeFinishes[key] = nil, nil
            suspendFinish(pending)
        end
    end
    return changed
end

local function restoreEntry(entry, saving)
    -- A reload during a fight misses its PLAYER_REGEN_DISABLED.
    -- InCombatLockdown can still be false here in Forever 1.60.1 while UnitAffectingCombat is already true.
    inCombat = InCombatLockdown and readableBoolean(InCombatLockdown()) or playerCombat() == true
    local drink, sameFight = HoldThePullDB.hiddenDrink, HoldThePullDB.inCombat
    HoldThePullDB.hiddenDrink, HoldThePullDB.inCombat = nil, nil
    if inCombat and sameFight ~= true then comms.rearmMana() end
    if readableBoolean(entry.reload) and not inCombat and positiveInteger(drink) then hiddenDrink = drink end
    restore(entry.reload, saving)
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

local function onEvent(event, unit, detail, roster)
    if event == "UI_ERROR_MESSAGE" then
        -- Between fights, someone already eating or drinking doesn't need to ask for a break.
        if unit == LE_GAME_ERR_OUT_OF_MANA and ((not next(seen) and not hiddenDrink) or playerCombat() ~= false) then
            comms.manaPress()
        end
        return
    end
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not isSecret(unit) and unit == "player" then pcall(thankBuffers.onEvent, event) end
        return
    end
    if thankBufferEvents[event] then pcall(thankBuffers.onEvent, event) end
    if manaEvents[event] or event == "UNIT_AURA" then
        if isSecret(unit) or unit ~= "player" then return end
        if manaEvents[event] and (isSecret(detail) or detail ~= "MANA") then return end
        if event == "UNIT_AURA" and not leaving and not loading then pcall(thankBuffers.onAura, detail, inCombat) end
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
        inCombat, combatChanged = event == "PLAYER_REGEN_DISABLED", true
        if inCombat then
            hiddenDrink = nil
            comms.rearmMana(true)
        end
    end
    if event == "PLAYER_REGEN_ENABLED" or event == restriction then
        comms.chatChanged()
    end
    refresh(event, event == "UNIT_AURA" and detail, roster)
end

local function profileChanged(resetMana)
    comms.profileChanged(resetMana)
    suspendedFinishes, savedHomeFinishes = {}, {}
    saved, savedBlockedHold, wakeAt, queuedWake, HoldThePullDB.resumeBreak = nil, nil, nil, nil, nil
    toldHomes = {}

    local tracked = state and (state.delivery and state.delivery.tracked or state.interruptedMeal or state.ownMeal)
    if pendingOwnHold then
        tracked = tracked or pendingOwnHold.ownMeal
        hideOwnHolds(pendingOwnHold)
        pendingOwnHold = nil
    end
    if state and state.ownHolds then hideOwnHolds(state) end

    -- Keep only the meal identity so a reload or retry cannot announce it again.
    if (next(seen) and (addon.character.enabled or tracked))
        or (state and not state.auraCleared and state.rearm ~= "clear") then
        if not tracked and observation then
            tracked = { ids = {} }
            auras.observeEnd(tracked, observation, false, GetServerTime() - GetTime())
        end
        state = { phase = "finished", rearm = "awaiting-clear", interruptedMeal = tracked }
    else
        state = nil
    end
    save()
end

addon.runtime = { initialize = initialize, registerEvents = registerEvents, onEvent = onEvent,
    runtimeOnlyEvents = runtimeOnlyEvents, profileChanged = profileChanged,
    save = function()
        HoldThePullDB.hiddenDrink, HoldThePullDB.inCombat = hiddenDrink, inCombat or nil
        local window = saveWatchWindow()
        save(window)
        if window then
            window.ownShown = state.ownShown or false
            local instance = state.instanceHold
            if instance then
                window.marker, window.markerInstance, window.markerRoster =
                    instance.marker, instance.markerInstance, instance.markerRoster
            end
        end
        local blockedHold = savedBlockedHold
        savedBlockedHold = nil
        -- An unsent banner retry is lost on reload. A watching meal can still announce.
        if state and comms.holdBlocked(state) then
            if window then window.blockedHold = true
            elseif state.delivery then HoldThePullDB.resumeBreak.blockedHold = true end
        end
        if blockedHold and HoldThePullDB.resumeBreak then HoldThePullDB.resumeBreak.blockedHold = true end
    end,
    restoreEntry = restoreEntry,
    savedRoute = function() return saved and saved.route end,
    update = function(setting)
        local owner = pendingOwnHold or state
        if owner and owner.ownHolds and (not addon.profile.ownHold or not channels.bannersEnabled(owner.zone)) then
            hideOwnHolds(owner)
            if not (owner.ownFinish and channels.bannersEnabled(owner.zone)) then pendingOwnHold = nil end
        end
        if setting == "ready" and not addon.profile.ready then
            for _, pending in pairs(suspendedFinishes) do pending.delivery.bannerOnly = true end
        end
        if setting == "enabled" and not addon.character.enabled then comms.cancelPendingMana(false) end
        pcall(function()
            if setting == "enabled" or setting == "thankBuffers" or setting == thankBuffers.zoneSetting() then
                thankBuffers.onEvent("SETTINGS")
            end
        end)
        -- Resuming announces a meal already in progress. Other settings wait for the next buff update.
        refresh(setting == "enabled" and addon.character.enabled and "RESUMED" or "SETTINGS")
    end }
