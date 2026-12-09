-- luacheck: read globals C_Timer.After
local _, addon = ...
local isSecret, channels = addon.isSecret, addon.channels

local cooldown, attemptInterval = 300, 2
local maxPending, maxPendingAge = 12, 30
local maxSavedCooldowns = cooldown / attemptInterval
local pending, nextAttemptAt = {}, 0
local lastAttempt, serverAttempts = {}, {}
local drainScheduled

local function enabled()
    local db = HoldThePullDB
    return db.enabled and db.thankBuffers and channels.zone() ~= nil
end

-- Version 1.0 uses hyphen-delimited keys for saved emote cooldowns.
local function casterNameKey(name)
    if channels.validName(name) and not name:find("[%s%-]") then return name:lower() end
end

local function unitCheck(fn, expected, ...)
    if type(fn) ~= "function" then return false end
    local ok, result = pcall(fn, ...)
    return ok and not isSecret(result) and result == expected
end

local function caster(aura)
    if isSecret(aura) or type(aura) ~= "table" then return end
    local helpful, source = aura.isHelpful, aura.sourceUnit
    if isSecret(helpful) or helpful ~= true or isSecret(source)
        or type(source) ~= "string" or source == "" then return end
    if not unitCheck(UnitIsUnit, false, "player", source)
        or not unitCheck(UnitIsOwnerOrControllerOfUnit, false, "player", source)
        or not unitCheck(UnitIsPlayer, true, source) then return end

    local getName = UnitFullName or UnitName
    if type(getName) ~= "function" then return end
    local name, realm = getName(source)
    local key = casterNameKey(name)
    if not key or isSecret(realm) then return end
    if realm == nil or realm == "" then
        local localRealm = GetNormalizedRealmName and GetNormalizedRealmName()
        if not isSecret(localRealm) and type(localRealm) == "string" and localRealm ~= "" then
            key = key .. "-" .. localRealm:lower()
        end
        return key, name
    end
    if type(realm) ~= "string" then return end
    realm = realm:gsub("%s", "")
    if realm ~= "" and not realm:find("%c") then
        return key .. "-" .. realm:lower(), name .. "-" .. realm
    end
end

local function ready(key, now)
    local at = lastAttempt[key]
    return not at or now - at >= cooldown
end

local function validKey(key)
    if isSecret(key) or type(key) ~= "string" or #key > 128 then return false end
    local name, realm = key:match("^([^%s%-%c]+)%-([^%s%c]+)$")
    if realm then return casterNameKey(name) == name and realm:lower() == realm end
    return casterNameKey(key) == key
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

local function onAura(updateInfo, inCombat)
    if isSecret(updateInfo) or type(updateInfo) ~= "table" or not enabled() then return end
    local now = GetTime()

    local full = updateInfo.isFullUpdate
    if isSecret(full) or full then return end
    local added = updateInfo.addedAuras
    if isSecret(added) or type(added) ~= "table" then return end

    prunePending(now)
    for _, aura in ipairs(added) do
        if #pending >= maxPending then break end
        local key, name = caster(aura)
        if key and validKey(key) and ready(key, now) and not alreadyPending(key) then
            pending[#pending + 1] = { key = key, name = name, receivedAt = now }
        end
    end
    if not inCombat then drain(now) end
end

local function afterCombat()
    drain(GetTime())
end

addon.thankBuffers = { loadCooldowns = loadCooldowns, onAura = onAura, afterCombat = afterCombat }
