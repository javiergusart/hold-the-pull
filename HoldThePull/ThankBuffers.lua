-- luacheck: read globals C_Timer.After
local _, addon = ...
local isSecret, channels = addon.isSecret, addon.channels

local cooldown, attemptInterval = 300, 2
local maxPending, maxPendingAge = 12, 30
local maxSavedCooldowns = cooldown / attemptInterval
local pending, nextAttemptAt = {}, 0
local deferredIDs = {}
local lastAttempt, serverAttempts = {}, {}
local drainScheduled

local function enabled()
    local db = HoldThePullDB
    return db.enabled and db.thankBuffers and channels.zone() ~= nil
end

local function nameWithoutRealm(raw)
    if not channels.validName(raw) then return end
    local name = raw:match("^(.-)%-[^%s]+$") or raw
    if not name:find("-", 1, true) then return channels.validName(name) end
end

local function casterName(source)
    local ok, raw, surname = pcall(UnitName, source)
    if not ok or isSecret(surname) then return end
    local name = nameWithoutRealm(raw)
    if not name then return end
    if surname ~= nil and surname ~= "" then
        surname = nameWithoutRealm(surname)
        if not surname then return end
        name = channels.validName(name .. " " .. surname)
    end
    return name
end

-- Version 1.0 stored first-surname, or first-localrealm for a single name.
local function legacyKey(key)
    local first, surname = key:match("^(%S+) (.+)$")
    if first then return first .. "-" .. surname:gsub(" ", "") end
    local ok, realm = pcall(GetNormalizedRealmName)
    if ok and not isSecret(realm) and type(realm) == "string" and realm ~= "" then
        return key .. "-" .. realm:lower()
    end
end

local function unitCheck(fn, expected, ...)
    if type(fn) ~= "function" then return false end
    local ok, result = pcall(fn, ...)
    return ok and not isSecret(result) and result == expected
end

local function caster(source)
    if type(source) ~= "string" or source == "" then return end
    if not unitCheck(UnitIsUnit, false, "player", source)
        or not unitCheck(UnitIsOwnerOrControllerOfUnit, false, "player", source)
        or not unitCheck(UnitIsPlayer, true, source) then return end

    return casterName(source)
end

local function ready(key, now)
    local at = lastAttempt[key]
    return not at or now - at >= cooldown
end

local function validKey(key)
    if not channels.validName(key) or key ~= key:lower() then return false end
    if not key:find("-", 1, true) then return true end
    local first = key:match("^([^%s%-]+)%-[^%s]+$")
    return channels.validName(first)
end

local function loadCooldowns()
    local db = HoldThePullDB
    local saved = db.thankBufferServerCooldowns
    db.thankBufferCooldowns = nil
    if not isSecret(saved) and type(saved) == "table" then
        local now, serverNow = GetTime(), GetServerTime()
        local inspected = 0
        for key, at in pairs(saved) do
            if not isSecret(at) and type(at) == "number" and at >= 0 and at <= serverNow
                and serverNow - at < cooldown and validKey(key) then
                lastAttempt[key] = now - (serverNow - at)
                serverAttempts[key] = at
            end
            inspected = inspected + 1
            if inspected >= maxSavedCooldowns then break end
        end
    end
    db.thankBufferServerCooldowns = next(serverAttempts) and serverAttempts or nil
end

local function pruneCooldowns(now)
    local count = 0
    for key in pairs(lastAttempt) do
        if ready(key, now) then
            lastAttempt[key] = nil
            serverAttempts[key] = nil
        else
            count = count + 1
        end
    end
    return count
end

local function attempt(key, name, now)
    nextAttemptAt = now + attemptInterval
    lastAttempt[key] = now
    serverAttempts[key] = GetServerTime()
    HoldThePullDB.thankBufferServerCooldowns = serverAttempts
    pcall(C_ChatInfo.PerformEmote, "THANK", name)
end

local function prunePending(now)
    while pending[1] and now - pending[1].receivedAt > maxPendingAge do
        table.remove(pending, 1)
    end
end

local function alreadyPending(key)
    for _, entry in ipairs(pending) do
        if entry.key == key then return true end
    end
    return false
end

local function drain(now)
    prunePending(now)
    if #pending == 0 then return end
    if not enabled() then
        pending = {}
        return
    end
    if addon.access.inCombat() then return end

    if now >= nextAttemptAt then
        if pruneCooldowns(now) >= maxSavedCooldowns then
            pending = {}
            return
        end
        local entry = table.remove(pending, 1)
        attempt(entry.key, entry.name, now)
    end
    if #pending > 0 and not drainScheduled then
        drainScheduled = true
        C_Timer.After(nextAttemptAt - now, function()
            drainScheduled = nil
            drain(GetTime())
        end)
    end
end

local function readableID(id)
    return not isSecret(id) and type(id) == "number" and id > 0 and id % 1 == 0
end

local function deferredIndex(id)
    if not readableID(id) then return end
    for i, stored in ipairs(deferredIDs) do
        if stored == id then return i end
    end
end

local function defer(id)
    if #deferredIDs < maxPending and readableID(id) and not deferredIndex(id) then
        deferredIDs[#deferredIDs + 1] = id
    end
end

local function queueAura(aura, now, id)
    if isSecret(aura) then
        defer(id)
        return
    end
    if type(aura) ~= "table" then return end
    if id == nil then id = aura.auraInstanceID end
    -- Once deferred, only a removal or the post-combat lookup settles this instance.
    if deferredIndex(id) then return end
    local source, helpful = aura.sourceUnit, aura.isHelpful
    if isSecret(source) then
        if isSecret(helpful) or helpful == true then defer(id) end
        return
    end
    if isSecret(helpful) or helpful ~= true or #pending >= maxPending then return end
    local name = caster(source)
    local key = name and name:lower()
    if key and ready(key, now) and ready(legacyKey(key), now) and not alreadyPending(key) then
        pending[#pending + 1] = { key = key, name = name, receivedAt = now }
    end
end

local function queueAuraByID(id, now, inCombat)
    if not readableID(id) then return end
    local lookup = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    if type(lookup) ~= "function" then return end
    local ok, aura = pcall(lookup, "player", id)
    if ok then
        queueAura(aura, now, id)
    elseif inCombat then
        defer(id)
    end
end

local function onAura(updateInfo, inCombat)
    if isSecret(updateInfo) or type(updateInfo) ~= "table" or not enabled() then return end
    local full = updateInfo.isFullUpdate
    if isSecret(full) or full then return end

    local now = GetTime()
    prunePending(now)
    local removed = updateInfo.removedAuraInstanceIDs
    if not isSecret(removed) and type(removed) == "table" then
        for _, id in ipairs(removed) do
            local index = deferredIndex(id)
            if index then table.remove(deferredIDs, index) end
        end
    end
    local added, updated = updateInfo.addedAuras, updateInfo.updatedAuraInstanceIDs
    if not isSecret(added) and type(added) == "table" then
        for _, aura in ipairs(added) do queueAura(aura, now) end
    end
    if not isSecret(updated) and type(updated) == "table" then
        for _, id in ipairs(updated) do queueAuraByID(id, now, inCombat) end
    end
    if not inCombat then drain(now) end
end

local function afterCombat()
    if addon.access.inCombat() then return end
    local now = GetTime()
    prunePending(now)
    local ids = deferredIDs
    deferredIDs = {}
    if enabled() then
        for _, id in ipairs(ids) do queueAuraByID(id, now, false) end
    end
    drain(now)
end

addon.thankBuffers = { loadCooldowns = loadCooldowns, onAura = onAura, afterCombat = afterCombat }
