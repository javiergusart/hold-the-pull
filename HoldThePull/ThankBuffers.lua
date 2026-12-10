-- luacheck: read globals C_Timer.After UNKNOWNOBJECT
local _, addon = ...
local isSecret, channels = addon.isSecret, addon.channels
local readableID = addon.auras.validInstanceID

-- Proximity auras from Forever 1.60.1.71346.
local proximityAuras = {
    [13159] = true, -- Aspect of the Pack
    [20043] = true, [20190] = true, -- Aspect of the Wild
    [1319260] = true, -- Aura of Zeal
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
local maxDeferredIDs, maxPendingAge, maxRecheckAge = 12, 30, 1
local pending, pendingKeys = {}, {}
local deferredIDs = {}
local casterRechecks = {}
local cooldownUntil, serverAttempts = {}, {}
local nextExpiry, nextServerExpiry = math.huge, math.huge

local function enabled()
    local db = HoldThePullDB
    return db.enabled and db.thankBuffers and channels.zone() ~= nil
end

local function nameWithoutRealm(raw)
    if not channels.validName(raw) then return end
    local name = raw:match("^(.-)%-[^%s]+$") or raw
    if not name:find("-", 1, true) then return channels.validName(name) end
end

local function casterName(source, inCombat)
    local ok, raw, surname = pcall(UnitName, source)
    if not ok or isSecret(raw) or isSecret(surname) then return nil, true end
    local name = nameWithoutRealm(raw)
    if not name then
        local placeholder = UNKNOWNOBJECT
        return nil, not inCombat and (raw == nil or (not isSecret(placeholder) and raw == placeholder))
    end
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

local function unitCheck(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, result = pcall(fn, ...)
    if ok and not isSecret(result) and type(result) == "boolean" then return result end
end

local function caster(source, inCombat)
    local self = unitCheck(UnitIsUnit, "player", source)
    if self then return end
    local controlled = unitCheck(UnitIsOwnerOrControllerOfUnit, "player", source)
    if controlled then return end
    local player = unitCheck(UnitIsPlayer, source)
    if player == false then return end
    if self == nil or controlled == nil or player == nil then return nil, true end

    return casterName(source, inCombat)
end

local function ready(key, now)
    local expires = cooldownUntil[key]
    if expires then return now >= expires end
    local at = serverAttempts[key]
    return not at or GetServerTime() >= at + restoredCooldown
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
        local serverNow = GetServerTime()
        for key, at in pairs(saved) do
            if not isSecret(at) and type(at) == "number" and at >= 0 and at <= serverNow
                and at % 1 == 0 and serverNow < at + restoredCooldown and validKey(key) then
                serverAttempts[key] = at
                nextServerExpiry = math.min(nextServerExpiry, at + restoredCooldown)
            end
        end
    end
    db.thankBufferServerCooldowns = next(serverAttempts) and serverAttempts or nil
end

local function pruneCooldowns(now, serverNow)
    if now < nextExpiry and serverNow < nextServerExpiry then return end
    nextExpiry, nextServerExpiry = math.huge, math.huge
    for key, at in pairs(serverAttempts) do
        local expires = cooldownUntil[key]
        local serverExpiry = at + restoredCooldown
        if (expires and now >= expires) or (not expires and serverNow >= serverExpiry) then
            cooldownUntil[key], serverAttempts[key] = nil, nil
        elseif expires then
            nextExpiry = math.min(nextExpiry, expires)
        else
            nextServerExpiry = math.min(nextServerExpiry, serverExpiry)
        end
    end
end

local function attempt(key, name, now)
    local serverNow = GetServerTime()
    pruneCooldowns(now, serverNow)
    local expires = now + cooldown
    cooldownUntil[key], serverAttempts[key] = expires, serverNow
    nextExpiry = math.min(nextExpiry, expires)
    HoldThePullDB.thankBufferServerCooldowns = serverAttempts
    pcall(C_ChatInfo.PerformEmote, "THANK", name)
end

local function prunePending(now)
    while pending[1] and now - pending[1].receivedAt > maxPendingAge do
        local entry = table.remove(pending, 1)
        pendingKeys[entry.key] = nil
    end
end

local function deferredIndex(id)
    if not readableID(id) then return end
    for i, stored in ipairs(deferredIDs) do
        if stored == id then return i end
    end
end

local function defer(id)
    if #deferredIDs < maxDeferredIDs and readableID(id) and not deferredIndex(id) then
        deferredIDs[#deferredIDs + 1] = id
    end
end

local function auraField(aura, field)
    return aura[field]
end

local function readAuraField(aura, field)
    local ok, value = pcall(auraField, aura, field)
    if not ok or isSecret(value) then return nil, true end
    return value, false
end

local handleAuraByID

local function activeForRecheck(spell, expiration, now)
    return type(expiration) == "number" and (expiration > now or (expiration == 0 and deliberateAreaCasts[spell]))
end

local function recheckCaster(id, spell, receivedAt, expiration)
    if not readableID(id) or casterRechecks[id] or not readableID(spell)
        or not activeForRecheck(spell, expiration, receivedAt) then return end

    local function recheck()
        if casterRechecks[id] ~= recheck then return end
        casterRechecks[id] = nil
        local now = GetTime()
        if now - receivedAt <= maxRecheckAge and enabled() and not addon.access.inCombat() then
            handleAuraByID(id, now, false, spell)
        end
    end
    casterRechecks[id] = recheck
    C_Timer.After(0, recheck)
end

local function handleAura(aura, now, inCombat, id, retrySpell)
    if isSecret(aura) then
        if inCombat then defer(id) end
        return
    end
    if type(aura) ~= "table" then return end
    if id == nil then id = readAuraField(aura, "auraInstanceID") end
    -- Once deferred, only a removal or the post-combat lookup settles this instance.
    if deferredIndex(id) then return end

    local spell, hiddenSpell = readAuraField(aura, "spellId")
    if proximityAuras[spell] or (retrySpell and spell ~= retrySpell) then return end
    local expiration, hiddenExpiration = readAuraField(aura, "expirationTime")
    local hiddenTiming
    if not hiddenSpell and not deliberateAreaCasts[spell] then
        local duration, hiddenDuration = readAuraField(aura, "duration")
        if duration == 0 then return end
        if expiration == 0 then return end
        hiddenTiming = hiddenDuration or hiddenExpiration
    end
    if retrySpell and not activeForRecheck(spell, expiration, now) then return end

    local helpful, hiddenHelpful = readAuraField(aura, "isHelpful")
    if not hiddenHelpful and helpful ~= true then return end
    local source, hiddenSource = readAuraField(aura, "sourceUnit")
    local hiddenAura = hiddenHelpful or hiddenSpell or hiddenTiming
    if hiddenAura and not inCombat then return end
    if not hiddenSource and (type(source) ~= "string" or source == "") then
        if inCombat or source ~= nil then return end
        hiddenSource = true
    end

    local name, hiddenCaster
    if not hiddenSource then
        name, hiddenCaster = caster(source, inCombat)
        if not name and not hiddenCaster then return end
    end
    if hiddenAura or hiddenSource or hiddenCaster then
        if inCombat then
            defer(id)
        elseif not retrySpell then
            recheckCaster(id, spell, now, expiration)
        end
        return
    end
    local key = name:lower()
    if not ready(key, now) or not ready(legacyKey(key), now) then return end
    if not inCombat then
        attempt(key, name, now)
    elseif not pendingKeys[key] then
        pendingKeys[key] = true
        pending[#pending + 1] = { key = key, name = name, receivedAt = now }
    end
end

function handleAuraByID(id, now, inCombat, retrySpell)
    if not readableID(id) then return end
    local lookup = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    if type(lookup) ~= "function" then return end
    local ok, aura = pcall(lookup, "player", id)
    if ok then
        handleAura(aura, now, inCombat, id, retrySpell)
    elseif inCombat then
        defer(id)
    end
end

local function onAura(updateInfo, inCombat)
    if isSecret(updateInfo) or type(updateInfo) ~= "table" or not enabled() then return end
    local full = updateInfo.isFullUpdate
    if isSecret(full) or full then return end

    local now = GetTime()
    inCombat = inCombat or addon.access.inCombat()
    if inCombat then prunePending(now) end
    local removed = updateInfo.removedAuraInstanceIDs
    if not isSecret(removed) and type(removed) == "table" then
        for _, id in ipairs(removed) do
            local index = deferredIndex(id)
            if index then table.remove(deferredIDs, index) end
            if readableID(id) then casterRechecks[id] = nil end
        end
    end
    local added, updated = updateInfo.addedAuras, updateInfo.updatedAuraInstanceIDs
    if not isSecret(added) and type(added) == "table" then
        for _, aura in ipairs(added) do handleAura(aura, now, inCombat) end
    end
    if not isSecret(updated) and type(updated) == "table" then
        for _, id in ipairs(updated) do handleAuraByID(id, now, inCombat) end
    end
end

local function afterCombat()
    if addon.access.inCombat() then return end
    local now = GetTime()
    prunePending(now)
    local entries, ids = pending, deferredIDs
    pending, pendingKeys, deferredIDs = {}, {}, {}
    if not enabled() then return end
    for _, entry in ipairs(entries) do
        if ready(entry.key, now) then attempt(entry.key, entry.name, now) end
    end
    for _, id in ipairs(ids) do handleAuraByID(id, now, false) end
end

addon.thankBuffers = { loadCooldowns = loadCooldowns, onAura = onAura, afterCombat = afterCombat }
