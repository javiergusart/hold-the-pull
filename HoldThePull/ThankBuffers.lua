-- luacheck: read globals C_Timer.After UnitAffectingCombat
local _, addon = ...
local isSecret, readableBoolean, channels = addon.isSecret, addon.readableBoolean, addon.channels
local readableID = addon.isPositiveInteger

-- Buffs excluded from thanks in Forever 1.60.1.71619.
local ignoredBuffs = {
    [13159] = true, -- Aspect of the Pack
    [20043] = true, [20190] = true, -- Aspect of the Wild
    [1319260] = true, -- Aura of Zeal
    [6673] = true, [5242] = true, [6192] = true, [11549] = true, [11550] = true, -- Battle Shout
    [11551] = true, [25289] = true,
    [23033] = true, [23036] = true, [23574] = true, [23576] = true, -- Battle Standard
    [427086] = true, [427087] = true, [427088] = true, [427116] = true, [427117] = true, -- Battlefield Genius
    [427118] = true, [427119] = true, [427120] = true, [427121] = true,
    [426811] = true, -- Battlefield Inspiration
    [427089] = true, [427090] = true, [427091] = true, -- Battlemaster Supreme
    [1292142] = true, -- Benevolence
    [1302375] = true, -- Blessed
    [6307] = true, [7804] = true, [7805] = true, [11766] = true, [11767] = true, -- Blood Pact
    [19746] = true, -- Concentration Aura
    [414760] = true, -- Corrupted Lightning Shield Totem
    [414730] = true, -- Corrupted Windfury Totem
    [465] = true, [643] = true, [1032] = true, [8258] = true, [10290] = true, -- Devotion Aura
    [10291] = true, [10292] = true, [10293] = true, [17232] = true, [1233344] = true,
    [8263] = true, -- Elemental Protection Totem Aura
    [8185] = true, [10534] = true, [10535] = true, -- Fire Resistance
    [19891] = true, [19899] = true, [19900] = true, -- Fire Resistance Aura
    [8230] = true, [8250] = true, [10521] = true, [15036] = true, -- Flametongue Totem
    [25801] = true, -- Frenzy Aura
    [8182] = true, [10476] = true, [10477] = true, -- Frost Resistance
    [19888] = true, [19897] = true, [19898] = true, -- Frost Resistance Aura
    [8836] = true, [10626] = true, [25360] = true, -- Grace of Air
    [8178] = true, -- Grounding Totem
    [13589] = true, -- Haste Aura
    [443464] = true, -- Healing Blossom
    [5672] = true, [6371] = true, [6372] = true, [10460] = true, [10461] = true, -- Healing Stream
    [1231903] = true, -- Last Standard
    [24932] = true, -- Leader of the Pack
    [5677] = true, [10491] = true, [10493] = true, [10494] = true, [24853] = true, -- Mana Spring
    [16191] = true, [17355] = true, [17360] = true, [1325257] = true, -- Mana Tide
    [23759] = true, [23760] = true, [23761] = true, [23762] = true, -- Master Demonologist
    [24907] = true, -- Moonkin Aura
    [10596] = true, [10598] = true, [10599] = true, -- Nature Resistance
    [19726] = true, -- Resistance Aura
    [7294] = true, [8990] = true, [10298] = true, [10299] = true, [10300] = true, -- Retribution Aura
    [10301] = true, [13008] = true, [420998] = true, [449669] = true,
    [20218] = true, -- Sanctity Aura
    [19876] = true, [19895] = true, [19896] = true, -- Shadow Resistance Aura
    [25228] = true, -- Soul Link
    [24529] = true, [1310725] = true, -- Spirit Bond
    [8072] = true, [8156] = true, [8157] = true, [10403] = true, [10404] = true, -- Stoneskin
    [10405] = true,
    [8076] = true, [8162] = true, [8163] = true, [10441] = true, [25362] = true, -- Strength of Earth
    [7966] = true, [8148] = true, [1288548] = true, -- Thorns Aura
    [77747] = true, -- Totemic Wrath
    [25909] = true, -- Tranquil Air
    [740] = true, [8918] = true, [9862] = true, [9863] = true, [21791] = true, -- Tranquility
    [25817] = true, [1324542] = true,
    [439745] = true, -- Tree of Life
    [19506] = true, [20905] = true, [20906] = true, [1299346] = true, [1299348] = true, -- Trueshot Aura
    [1310897] = true, -- Voice of Truth
    [407975] = true, -- Wild Strikes
    [8515] = true, [10609] = true, [10612] = true, -- Windfury Totem
    [15108] = true, [15109] = true, [15110] = true, -- Windwall
}

local deliberateAreaCasts = {
    [1325968] = true, -- Bloodlust
    [1259907] = true, -- Drums of War
    [416863] = true, -- Aura Mastery
}

local cooldown = 300
-- A saved server tick may precede the actual attempt by nearly a second.
local restoredCooldown = cooldown + 1
local cooldownUntil, serverAttempts = {}, {}
local nextCooldownExpiry, nextServerExpiry = math.huge, math.huge

local zoneSettings = { dungeons = "thankDungeons", raids = "thankRaids", openWorld = "thankOpenWorld" }
local function zoneSetting()
    return zoneSettings[channels.zone()]
end

local function enabled()
    return addon.character.enabled and addon.profile.thankBuffers and addon.profile[zoneSetting()]
end

local function nameWithoutRealm(raw)
    if not channels.validName(raw) then return end
    if not raw:find("-", 1, true) then return raw end
    return channels.validName(raw:match("^([^%-]+)%-[^%s]+$"))
end

local function fullCasterName(raw)
    local name = nameWithoutRealm(raw)
    if name and name:find(" ", 1, true) then return name end
end

local function unitCheck(fn, ...)
    local ok, value = pcall(fn, ...)
    if ok then return readableBoolean(value) end
end

local function caster(source)
    local self = unitCheck(UnitIsUnit, "player", source)
    if self then return end
    local controlled = unitCheck(UnitIsOwnerOrControllerOfUnit, "player", source)
    if controlled then return end
    local player = unitCheck(UnitIsPlayer, source)
    if player == false then return end
    if self == nil or controlled == nil or player == nil then return nil, "identity" end

    local ok, raw, surname = pcall(UnitName, source)
    if not ok or isSecret(raw) or isSecret(surname) then return nil, "name" end
    local name = nameWithoutRealm(raw)
    if not name then return nil, "name" end
    if name:find(" ", 1, true) then return name end
    surname = nameWithoutRealm(surname)
    name = surname and channels.validName(name .. " " .. surname)
    return name, not name and "name" or nil
end

local function readableGUID(guid)
    return not isSecret(guid) and type(guid) == "string" and guid ~= ""
end

local function liveCaster(unit)
    local ok, name, retry = pcall(caster, unit)
    if ok then return name, retry end
    return nil, "identity"
end

local function unitForGUID(guid)
    local unreadable
    local function matches(unit)
        local ok, value = pcall(UnitGUID, unit)
        if not ok or isSecret(value) then
            unreadable = true
            return false
        end
        return type(value) == "string" and value ~= "" and value == guid
    end
    if matches("target") then return "target" end
    if matches("focus") then return "focus" end
    if matches("mouseover") then return "mouseover" end
    local raid = readableBoolean(IsInRaid())
    local count = GetNumGroupMembers()
    if raid == nil or isSecret(count) or type(count) ~= "number" then return nil, true end
    local units = raid and channels.raidUnits or channels.partyUnits
    for i = 1, math.min(count, #units) do
        local unit = units[i]
        if matches(unit) then return unit end
    end
    return nil, unreadable
end

local function casterByGUID(id)
    local ok, guid = pcall(C_UnitAuras and C_UnitAuras.GetAuraCasterGUID, "player", id)
    if not ok or not readableGUID(guid) then return nil, true end
    local player = unitCheck(C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer, guid)
    if not player then return nil, player == nil end

    local gotPlayer, playerGUID = pcall(UnitGUID, "player")
    if not gotPlayer or not readableGUID(playerGUID) then return nil, true end
    if playerGUID == guid then return end

    local gotUnit, unit, unreadable = pcall(unitForGUID, guid)
    if not gotUnit or unreadable then return nil, true end
    if unit then
        local name, retry = liveCaster(unit)
        if name or not retry then return name end
        if retry ~= "name" then return nil, true end
    end
    local gotInfo, _, _, _, _, _, raw = pcall(GetPlayerInfoByGUID, guid)
    local name = gotInfo and fullCasterName(raw)
    if name then return name end
    local gotName, unitName = pcall(UnitNameFromGUID, guid)
    name = gotName and fullCasterName(unitName)
    return name, not name
end

local function ready(key, now)
    local expires = cooldownUntil[key]
    if expires then return now >= expires end
    local at = serverAttempts[key]
    return not at or GetServerTime() >= at + restoredCooldown
end

local function validKey(key)
    if not channels.validName(key) or key ~= key:lower() then return false end
    return not key:find("-", 1, true) and key:find(" ", 1, true) ~= nil
end

local function loadCooldowns()
    local db = HoldThePullDB
    local saved = db.thankBufferServerCooldowns
    if type(saved) == "table" then
        local serverNow = GetServerTime()
        for key, at in pairs(saved) do
            if type(at) == "number" and at >= 0 and at <= serverNow
                and at % 1 == 0 and serverNow < at + restoredCooldown and validKey(key) then
                local expires = at + restoredCooldown
                serverAttempts[key] = at
                nextServerExpiry = math.min(nextServerExpiry, expires)
            end
        end
    end
    db.thankBufferServerCooldowns = next(serverAttempts) and serverAttempts or nil
end

local function pruneCooldowns(now, serverNow)
    nextCooldownExpiry, nextServerExpiry = math.huge, math.huge
    for key, at in pairs(serverAttempts) do
        local sessionExpiry = cooldownUntil[key]
        local expires = sessionExpiry or at + restoredCooldown
        if (sessionExpiry and now or serverNow) >= expires then
            cooldownUntil[key], serverAttempts[key] = nil, nil
        elseif sessionExpiry then
            nextCooldownExpiry = math.min(nextCooldownExpiry, expires)
        else
            nextServerExpiry = math.min(nextServerExpiry, expires)
        end
    end
end

local function thank(key, name, now)
    if not pcall(C_ChatInfo.PerformEmote, "THANK", name) then return end
    local serverNow = GetServerTime()
    if now >= nextCooldownExpiry or serverNow >= nextServerExpiry then pruneCooldowns(now, serverNow) end
    local expires = now + cooldown
    cooldownUntil[key], serverAttempts[key] = expires, serverNow
    nextCooldownExpiry = math.min(nextCooldownExpiry, expires)
    HoldThePullDB.thankBufferServerCooldowns = serverAttempts
end

local known = {}
local scan, lookupScan = 0, 0
local queue, queued = {}, {}
local nextAttempt, deliveryTimer, deliveryLookup = 0
local fighting, loading, leaving
local startedAt, stale
local retrySeconds = 5
local retryTimer, retryUntil
local rescan, lookupCasters, retry, drain

local function readable(fn, ...)
    return unitCheck(fn, ...) == false
end

local function canRead()
    return not fighting and not addon.access.inCombat() and readable(C_Secrets.ShouldAurasBeSecret)
end

local function available()
    return not loading and not leaving and enabled()
        and unitCheck(UnitIsDead, "player") == false and unitCheck(UnitIsGhost, "player") == false
end

local function isCasting()
    local okCast, casting = pcall(UnitCastingInfo, "player")
    if not okCast or isSecret(casting) or casting ~= nil then return true end
    local okChannel, channeling = pcall(UnitChannelInfo, "player")
    return not okChannel or isSecret(channeling) or channeling ~= nil
end

local function isQueued(buff, id)
    local entry = buff.name and queued[buff.name:lower()]
    return entry ~= nil and entry.ids[id] == true
end

local function queuedForLookup(buff, id, now)
    return buff.fromLookup == true and isQueued(buff, id)
        and (not buff.recheckDeadline or now <= buff.recheckDeadline)
end

local function hasNormalQueued()
    for _, entry in ipairs(queue) do
        local normal, fromLookup = false, false
        for id in pairs(entry.ids) do
            local buff = known[id]
            if buff then
                if buff.fromLookup then fromLookup = true else normal = true end
            end
        end
        if normal and not fromLookup then return true end
    end
    return false
end

local function hasLookupQueued()
    for _, entry in ipairs(queue) do
        for id in pairs(entry.ids) do
            local buff = known[id]
            if buff and buff.fromLookup then return true end
        end
    end
    return false
end

local function clearLookupState(entry)
    for id in pairs(entry.ids) do
        local buff = known[id]
        if buff then buff.fromLookup, buff.recheckDeadline = nil, nil end
    end
end

local function scheduleLookupRetry(now)
    local hasPending = false
    for _, entry in ipairs(queue) do
        for id in pairs(entry.ids) do
            local buff = known[id]
            if buff and buff.fromLookup then
                buff.recheckDeadline = buff.recheckDeadline or now + retrySeconds
                if now < buff.recheckDeadline then hasPending = true end
            end
        end
    end
    if hasPending then retry(true, false) end
end

local function buffStatus(entry, now, lookup, confirmed)
    local status = "missing"
    for id in pairs(entry.ids) do
        local buff = known[id]
        if buff and buff.name == entry.name and (buff.expires == 0 or buff.expires > now) then
            if buff.lastSeen == scan then
                if not stale and (confirmed or not buff.fromLookup) then return "active" end
                if lookup and buff.lookupConfirmed == lookup then
                    status = "activeLookup"
                elseif not stale and not lookup and queuedForLookup(buff, id, now) then
                    status = "needsLookup"
                elseif status == "missing" then
                    status = "unseen"
                end
            elseif status == "missing" then
                status = "unseen"
            end
        end
    end
    return status
end

local function runDelivery()
    if deliveryLookup then lookupCasters(GetTime()) else drain() end
end

local function scheduleDelivery(delay, isLookup)
    local function resume()
        if deliveryTimer ~= resume then return end
        deliveryTimer = nil
        pcall(runDelivery)
    end
    deliveryTimer, deliveryLookup = resume, isLookup
    if not pcall(C_Timer.After, delay, resume) then
        deliveryTimer = nil
    end
end

-- A late caster lookup never starts a rescan. When one is due, it sends only the thanks it just rechecked.
function drain(lookup, retryDeadline, confirmed)
    if not queue[1] or fighting or addon.access.inCombat() or not available() then return end
    if not canRead() then
        stale = true
        local now = GetTime()
        local lookupOnly = lookup ~= nil or (deliveryLookup and not hasNormalQueued())
        if lookupOnly then
            if not deliveryTimer then deliveryLookup = true end
            scheduleLookupRetry(now)
        else
            retry(retryDeadline or (retryUntil and now < retryUntil and retryUntil or nil), true)
        end
        return
    end
    if lookup then
        for _, entry in ipairs(queue) do
            for id in pairs(entry.ids) do
                local buff = known[id]
                if buff and buff.lookupConfirmed == lookup then
                    buff.recheckDeadline = nil
                end
            end
        end
    end
    if deliveryTimer then return end
    if isCasting() then
        if lookup then deliveryLookup = true end
        return
    end
    local now = GetTime()
    if not lookup and deliveryLookup and not hasNormalQueued() then
        return lookupCasters(now)
    end
    if stale and not lookup then return rescan(retryUntil and now < retryUntil and retryUntil or nil) end
    local index = 1
    while queue[index] do
        local entry = queue[index]
        local status = buffStatus(entry, now, lookup, confirmed)
        if status == "unseen" then
            index = index + 1
        elseif status == "missing" then
            table.remove(queue, index)
            queued[entry.key] = nil
            clearLookupState(entry)
        elseif status == "needsLookup" then
            if now < nextAttempt then
                scheduleDelivery(nextAttempt - now, not hasNormalQueued())
                return
            end
            return lookupCasters(now)
        elseif now < nextAttempt then
            scheduleDelivery(nextAttempt - now, status == "activeLookup")
            return
        else
            table.remove(queue, index)
            queued[entry.key] = nil
            clearLookupState(entry)
            local name = fullCasterName(entry.name)
            if name and ready(entry.key, now) then
                nextAttempt = now + 1
                thank(entry.key, name, now)
            end
        end
    end
    if not queue[1] or not hasLookupQueued() then deliveryLookup = nil end
end

local function enqueue(name, id, now)
    local key = name:lower()
    if not ready(key, now) then return end
    local entry = queued[key]
    if not entry then
        entry = { key = key, name = name, ids = {} }
        queue[#queue + 1], queued[key] = entry, entry
    end
    entry.ids[id] = true
end

local function getField(aura, field)
    return aura[field]
end

local function readAuraField(aura, field)
    local ok, value = pcall(getField, aura, field)
    if not ok or isSecret(value) then return nil, true end
    return value, false
end

local function instanceReadable(id)
    return readableID(id) and readable(C_Secrets.ShouldUnitAuraInstanceBeSecret, "player", id)
end

local function inspect(aura, id, snapshot, now, recheck, full)
    local spell, hiddenSpell = readAuraField(aura, "spellId")
    local helpful, hiddenHelpful = readAuraField(aura, "isHelpful")
    if hiddenSpell or hiddenHelpful then return false end
    if not helpful or not readableID(spell) or ignoredBuffs[spell] then
        if known[id] ~= nil then known[id] = nil end
        return true
    end
    local expires = readAuraField(aura, "expirationTime")
    local duration = readAuraField(aura, "duration")
    if type(expires) ~= "number" or type(duration) ~= "number" then return false end
    if duration == 0 and expires == 0 then
        if not deliberateAreaCasts[spell] then
            if known[id] ~= nil then known[id] = nil end
            return true
        end
    elseif duration <= 0 or expires <= now or (duration < 30 and not deliberateAreaCasts[spell]) then
        if known[id] ~= nil then known[id] = nil end
        return true
    end
    local source = readAuraField(aura, "sourceUnit")
    local buff = known[id]
    local fresh = not buff or buff.spell ~= spell or expires > buff.expires
        or (recheck and not buff.resolved and buff.source and source and buff.source ~= source)
    if fresh then
        -- Full lists can arrive alongside the first readable scan. Later renewals count as new buffs.
        local renewed = buff and buff.spell == spell
        local existing = (buff and buff.existing == now)
            or (not renewed and (not startedAt or (full and now == startedAt)))
        buff = { spell = spell, existing = existing and now }
    end
    buff.expires, buff.lastSeen, snapshot[id] = expires, scan, buff
    if buff.existing then return true end
    if not fresh then
        if buff.resolved then
            if not recheck or type(source) ~= "string" or source == "" or source == buff.source then
                return true
            end
        elseif not buff.deadline or now > buff.deadline then
            return true
        end
    end

    local name, casterRetry
    if source == nil then
        name, casterRetry = casterByGUID(id)
    elseif type(source) == "string" and source ~= "" then
        name, casterRetry = liveCaster(source)
    end
    if casterRetry then
        if buff.resolved then return true end
        buff.source = source
        buff.deadline = buff.deadline or now + retrySeconds
        return true, now < buff.deadline
    end
    if name and buff.name ~= name then enqueue(name, id, now) end
    if name or not buff.name then buff.name = name end
    buff.source, buff.deadline, buff.resolved = source, nil, true
    return true
end

local function runRetry()
    local firedAt = GetTime()
    if retryUntil and firedAt <= retryUntil then rescan(retryUntil) else lookupCasters(firedAt) end
end

function retry(paced, restricted)
    if fighting or addon.access.inCombat() then return end
    local now = GetTime()
    if restricted and not paced then retryUntil = now + retrySeconds end
    if retryUntil and now >= retryUntil then retryUntil = nil end
    if retryTimer then return end
    local earliest = retryUntil
    for _, buff in pairs(known) do
        local target = buff.deadline or buff.recheckDeadline
        if target and now < target and (not earliest or target < earliest) then
            earliest = target
        end
    end
    if not earliest then return end
    local delay = paced and math.min(0.25, earliest - now) or 0
    local function check()
        if retryTimer ~= check then return end
        retryTimer = nil
        pcall(runRetry)
    end
    retryTimer = check
    if not pcall(C_Timer.After, delay, check) then
        retryTimer = nil
    end
end

function rescan(deadline, full)
    if not available() then return end
    local now = GetTime()
    stale = not canRead()
    if stale then
        if full and now == startedAt then startedAt = nil end
        return retry(deadline, true)
    end
    scan = scan + 1
    local snapshot, complete = {}, true
    local pendingCaster
    for index = 1, 255 do
        if not readable(C_Secrets.ShouldUnitAuraIndexBeSecret, "player", index, "HELPFUL") then
            complete = false
        else
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
            if not ok or isSecret(aura) or (aura and type(aura) ~= "table") then
                complete = false
            elseif not aura then
                break
            else
                local id = readAuraField(aura, "auraInstanceID")
                local seen, pending
                if instanceReadable(id) then
                    seen, pending = inspect(aura, id, snapshot, now, not deadline, full)
                end
                complete = complete and seen
                pendingCaster = pendingCaster or pending
            end
        end
    end
    if complete then
        known, startedAt, deliveryLookup = snapshot, startedAt or now, nil
        for id, buff in pairs(snapshot) do
            buff.recheckDeadline = nil
            if buff.fromLookup and not isQueued(buff, id) then buff.fromLookup = nil end
        end
        if not deadline then retryUntil = nil end
        if not pendingCaster then
            retryTimer = nil
        else
            retry(deadline, false)
        end
        drain(nil, deadline, true)
        if not stale then retryUntil = nil end
    else
        for id, buff in pairs(snapshot) do known[id] = buff end
        if full and now == startedAt then startedAt = nil end
        retry(deadline, true)
        drain(nil, deadline)
    end
end

local function inspectChange(aura, id, now)
    local seen, pending
    if not isSecret(aura) and type(aura) == "table" then
        seen, pending = inspect(aura, id, known, now)
    end
    if not seen and readableID(id) and known[id] then known[id].lastSeen = nil end
    -- An unknown caster has its own deadline. Only an unread buff reopens the shared retry window.
    if not seen then
        retry(nil, true)
    elseif pending then
        retry(false, false)
    end
end

function lookupCasters(now)
    if not available() then return end
    local auraReadable = canRead()
    lookupScan = lookupScan + 1
    local ids = {}
    for id, buff in pairs(known) do
        if queuedForLookup(buff, id, now) or (buff.deadline and now <= buff.deadline) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    local pending
    for _, id in ipairs(ids) do
        local checkQueued = queuedForLookup(known[id], id, now)
        local ok, aura, seen, casterPending
        if auraReadable and instanceReadable(id) then
            ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", id)
            if ok and not isSecret(aura) and type(aura) == "table" then
                seen, casterPending = inspect(aura, id, known, now)
            end
        end
        local buff = known[id]
        if buff then
            if not seen then
                buff.lastSeen = nil
                if checkQueued then
                    buff.recheckDeadline = buff.recheckDeadline or now + retrySeconds
                    pending = pending or now < buff.recheckDeadline
                elseif buff.deadline and now < buff.deadline then
                    pending = true
                end
            elseif casterPending then
                pending = true
            elseif buff.name and not buff.deadline and buff.lastSeen == scan then
                buff.lookupConfirmed = lookupScan
                if isQueued(buff, id) then buff.fromLookup = true end
            end
        end
    end
    if pending then retry(true, false) end
    drain(lookupScan)
end

local function onAura(info, inCombat)
    if inCombat or fighting or not available() then return end
    local full
    if not isSecret(info) and type(info) == "table" then
        local value, hidden = readAuraField(info, "isFullUpdate")
        full = hidden or value and true
    end
    if full or not canRead() or not startedAt or isSecret(info) or type(info) ~= "table" then
        return rescan(nil, full)
    end
    local added, updated, removed = info.addedAuras, info.updatedAuraInstanceIDs, info.removedAuraInstanceIDs
    if isSecret(added) or isSecret(updated) or isSecret(removed)
        or not ((added and #added > 0) or (updated and #updated > 0) or (removed and #removed > 0)) then
        return rescan()
    end
    local now = GetTime()
    if removed then
        for _, id in ipairs(removed) do
            if not readableID(id) then
                stale, deliveryLookup = true, nil
            elseif known[id] ~= nil then
                known[id] = nil
            end
        end
    end
    if added then
        for _, aura in ipairs(added) do
            local id = not isSecret(aura) and type(aura) == "table" and readAuraField(aura, "auraInstanceID")
            inspectChange(instanceReadable(id) and aura, id, now)
        end
    end
    if updated then
        for _, id in ipairs(updated) do
            local ok, aura
            if instanceReadable(id) then
                ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", id)
            elseif not readableID(id) then
                stale, deliveryLookup = true, nil
            end
            inspectChange(ok and aura, id, now)
        end
    end
    drain()
end

local function onEvent(event)
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then return drain() end
    if event == "PLAYER_REGEN_DISABLED" then
        fighting = true
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        fighting = false
    elseif event == "LOADING_SCREEN_ENABLED" then
        loading = true
    elseif event == "LOADING_SCREEN_DISABLED" then
        loading = false
    elseif event == "PLAYER_LEAVING_WORLD" then
        leaving = true
    elseif event == "PLAYER_ENTERING_WORLD" then
        leaving = false
        -- A reload during a fight misses PLAYER_REGEN_DISABLED, and Forever 1.60.1 may not report lockdown yet.
        local ok, combat = pcall(UnitAffectingCombat, "player")
        if ok and readableBoolean(combat) then fighting = true end
    end
    if event == "SETTINGS" or event == "PLAYER_DEAD" or loading or leaving
        or event == "PLAYER_ENTERING_WORLD" or event == "LOADING_SCREEN_DISABLED" then
        if next(known) then known = {} end
        if queue[1] then queue, queued = {}, {} end
        startedAt, deliveryTimer, deliveryLookup = nil, nil, nil
    end
    retryTimer, retryUntil = nil, nil
    rescan()
end

addon.thankBuffers = { loadCooldowns = loadCooldowns, onAura = onAura, onEvent = onEvent, zoneSetting = zoneSetting }
