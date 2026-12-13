-- luacheck: read globals C_Timer.After UNKNOWNOBJECT
-- luacheck: read globals C_Secrets.ShouldUnitAuraSlotBeSecret C_UnitAuras.GetAuraSlots C_UnitAuras.GetAuraDataBySlot
local _, addon = ...
local isSecret, channels = addon.isSecret, addon.channels
local readableID = addon.isPositiveInteger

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
local cooldownUntil, serverAttempts = {}, {}
local nextCooldownExpiry, nextServerExpiry = math.huge, math.huge
local legacyServerExpiry = 0

local function enabled()
    local db = HoldThePullDB
    return db.enabled and db.thankBuffers and channels.zone() ~= nil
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
    if type(fn) ~= "function" then return end
    local value = fn(...)
    if not isSecret(value) and type(value) == "boolean" then return value end
end

local function protectedUnitCheck(fn, ...)
    local ok, value = pcall(unitCheck, fn, ...)
    if ok then return value end
end

local function caster(source)
    local self = unitCheck(UnitIsUnit, "player", source)
    if self then return end
    local controlled = unitCheck(UnitIsOwnerOrControllerOfUnit, "player", source)
    if controlled then return end
    local player = unitCheck(UnitIsPlayer, source)
    if player == false then return end
    if self == nil or controlled == nil or player == nil then return nil, true end

    local raw, surname = UnitName(source)
    if isSecret(raw) or isSecret(surname) then return nil, true end
    local name = nameWithoutRealm(raw)
    if not name then
        local placeholder = UNKNOWNOBJECT
        return nil, raw == nil or (not isSecret(placeholder) and raw == placeholder)
    end
    if name:find(" ", 1, true) then return name end
    if surname == nil or surname == "" then return nil, true end
    surname = nameWithoutRealm(surname)
    if surname then return channels.validName(name .. " " .. surname) end
end

local function readableGUID(guid)
    return not isSecret(guid) and type(guid) == "string" and guid ~= ""
end

local function liveCaster(unit)
    local ok, name, retry = pcall(caster, unit)
    if ok and name then return name, unit end
    return nil, nil, not ok or retry
end

local function unitForGUID(guid)
    local function matches(unit)
        local ok, value = pcall(UnitGUID, unit)
        return ok and readableGUID(value) and value == guid
    end
    if matches("target") then return "target" end
    if matches("focus") then return "focus" end
    if matches("mouseover") then return "mouseover" end
    local raid, count = IsInRaid(), GetNumGroupMembers()
    if isSecret(raid) or isSecret(count) or type(count) ~= "number" then return end
    local prefix = raid and "raid" or "party"
    for i = 1, math.min(count, raid and 40 or 4) do
        local unit = prefix .. i
        if matches(unit) then return unit end
    end
end

local function casterByGUID(id)
    if not readableID(id) then return end
    local ok, guid = pcall(C_UnitAuras and C_UnitAuras.GetAuraCasterGUID, "player", id)
    if not ok or not readableGUID(guid) then return end
    if protectedUnitCheck(C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer, guid) ~= true then return end

    local gotPlayer, playerGUID = pcall(UnitGUID, "player")
    if not gotPlayer or not readableGUID(playerGUID) or playerGUID == guid then return end

    local unit = unitForGUID(guid)
    if unit then
        local name, token, retry = liveCaster(unit)
        if name or not retry then return name, token end
    end
    local gotInfo, _, _, _, _, _, raw = pcall(GetPlayerInfoByGUID, guid)
    local name = gotInfo and fullCasterName(raw)
    if name then return name end
    local gotName, unitName = pcall(UnitNameFromGUID, guid)
    if gotName then return fullCasterName(unitName) end
end

local function ready(key, now)
    local expires = cooldownUntil[key]
    if expires then return now >= expires end
    local at = serverAttempts[key]
    return not at or GetServerTime() >= at + restoredCooldown
end

local function legacyReady(key)
    if legacyServerExpiry == 0 then return true end
    local serverNow = GetServerTime()
    if serverNow >= legacyServerExpiry then
        legacyServerExpiry = 0
        return true
    end
    local first, surname = key:match("^(%S+) (.+)$")
    local at = serverAttempts[first .. "-" .. surname:gsub(" ", "")]
    return not at or serverNow >= at + restoredCooldown
end

local function validKey(key)
    if not channels.validName(key) or key ~= key:lower() then return false end
    if not key:find("-", 1, true) then return key:find(" ", 1, true) ~= nil end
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
                local expires = at + restoredCooldown
                serverAttempts[key] = at
                nextServerExpiry = math.min(nextServerExpiry, expires)
                if not key:find(" ", 1, true) then
                    legacyServerExpiry = math.max(legacyServerExpiry, expires)
                end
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

local function thank(key, target, now)
    local ok, sent = pcall(C_ChatInfo.PerformEmote, "THANK", target)
    if not ok or isSecret(sent) or sent ~= true then return end
    local serverNow = GetServerTime()
    if now >= nextCooldownExpiry or serverNow >= nextServerExpiry then pruneCooldowns(now, serverNow) end
    local expires = now + cooldown
    cooldownUntil[key], serverAttempts[key] = expires, serverNow
    nextCooldownExpiry = math.min(nextCooldownExpiry, expires)
    HoldThePullDB.thankBufferServerCooldowns = serverAttempts
end

local queue, queued = {}, {}
local nextAttempt, deliveryTimer = 0
local fighting, loading, leaving

local function available()
    return not loading and not leaving and enabled()
        and unitCheck(UnitIsDead, "player") == false and unitCheck(UnitIsGhost, "player") == false
end

local function drain()
    if not queue[1] or deliveryTimer or fighting or addon.access.inCombat() or not available() then return end
    if UnitCastingInfo("player") ~= nil or UnitChannelInfo("player") ~= nil then return end
    local now = GetTime()
    while queue[1] do
        if now < nextAttempt then
            local function resume()
                if deliveryTimer ~= resume then return end
                deliveryTimer = nil
                drain()
            end
            deliveryTimer = resume
            C_Timer.After(nextAttempt - now, resume)
            return
        end
        local entry = table.remove(queue, 1)
        queued[entry.key] = nil
        if (entry.expires == 0 or entry.expires > now) and ready(entry.key, now) then
            local unit = entry.unit
            if unit and liveCaster(unit) ~= entry.name then unit = nil end
            nextAttempt = now + 1
            thank(entry.key, unit or entry.name, now)
        end
    end
end

local function enqueue(name, unit, expires, now)
    local key = name:lower()
    if not ready(key, now) or not legacyReady(key) then return end
    local entry = queued[key]
    if not entry then
        entry = { key = key, name = name, expires = expires }
        queue[#queue + 1], queued[key] = entry, entry
    end
    entry.unit = unit or entry.unit
    entry.expires = math.max(entry.expires, expires)
end

local function auraField(aura, field)
    return aura[field]
end

local function readAuraField(aura, field)
    local ok, value = pcall(auraField, aura, field)
    if not ok or isSecret(value) then return nil, true, not ok end
    return value, false
end

-- Instance IDs associate events with slots only within the current scan.
local known, primed = {}, false
local retryTimer
local rescan

local function canRead()
    return not fighting and not addon.access.inCombat()
        and protectedUnitCheck(C_Secrets and C_Secrets.ShouldAurasBeSecret) == false
end

local function readSlot(slot)
    if isSecret(slot) or type(slot) ~= "number"
        or protectedUnitCheck(C_Secrets.ShouldUnitAuraSlotBeSecret, "player", slot) ~= false then return end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySlot, "player", slot)
    if ok and not isSecret(aura) and aura then return aura end
end

local function slotBatch(ok, token, ...)
    if not ok or isSecret(token) or (token ~= nil and type(token) ~= "number") then return end
    return { ... }, token
end

local function activeAuras()
    local byID, order, complete = {}, {}, true
    local token
    repeat
        local slots, more = slotBatch(pcall(C_UnitAuras and C_UnitAuras.GetAuraSlots, "player", "HELPFUL", 32, token))
        if not slots or (more and more == token) then return byID, order, false end
        token = more
        for _, slot in ipairs(slots) do
            local aura = readSlot(slot)
            local id = aura and readAuraField(aura, "auraInstanceID")
            if readableID(id) then
                byID[id], order[#order + 1] = aura, id
            else
                complete = false
            end
        end
    until token == nil
    return byID, order, complete
end

local function inspect(aura, id, snapshot, now, event)
    local spell, hiddenSpell = readAuraField(aura, "spellId")
    local helpful, hiddenHelpful = readAuraField(aura, "isHelpful")
    if hiddenSpell or hiddenHelpful then return false end
    if not helpful or not readableID(spell) or proximityAuras[spell] then return true end
    local expires = readAuraField(aura, "expirationTime")
    local duration = readAuraField(aura, "duration")
    if type(expires) ~= "number" or type(duration) ~= "number" then return false end
    if duration == 0 and expires == 0 then
        if not deliberateAreaCasts[spell] then return true end
    elseif duration < 30 or expires <= now then
        return true
    end
    local source, hiddenSource, failed = readAuraField(aura, "sourceUnit")
    local name, unit, retry
    if source == nil and not failed then
        name, unit = casterByGUID(id)
        retry = not name and (hiddenSource or event ~= "retry")
    elseif failed then
        retry = true
    elseif type(source) == "string" and source ~= "" then
        name, unit, retry = liveCaster(source)
    end
    if retry then return false end
    if name then
        local key = spell .. ":" .. name:lower()
        local previous = known[key]
        local full = duration > 0 and expires >= now + duration
        snapshot[key] = { observed = now, full = full }
        local refreshed = full and previous and (not previous.full or previous.observed < now)
        if event == "added" or (primed and (not previous or refreshed)) then
            enqueue(name, unit, expires, now)
        end
    end
    return true
end

local function retry(deadline)
    if retryTimer or fighting or addon.access.inCombat() then return end
    local now = GetTime()
    local delay = deadline and math.min(0.25, deadline - now) or 0
    deadline = deadline or now + 5
    if now >= deadline then return end
    local function check()
        if retryTimer ~= check then return end
        retryTimer = nil
        if GetTime() <= deadline then rescan(deadline) end
    end
    retryTimer = check
    C_Timer.After(delay, check)
end

function rescan(deadline)
    if not available() then return end
    if not canRead() then return retry(deadline) end
    local snapshot, now = {}, GetTime()
    local byID, order, complete = activeAuras()
    for _, id in ipairs(order) do
        if not inspect(byID[id], id, snapshot, now, deadline and "retry") then complete = false end
    end
    if complete then
        known, primed, retryTimer = snapshot, true, nil
    else
        for key, buff in pairs(snapshot) do known[key] = buff end
        retry(deadline)
    end
    drain()
end

local function onAura(info, inCombat)
    if not available() or inCombat or fighting then return end
    if not canRead() then return retry() end
    if isSecret(info) or type(info) ~= "table" or isSecret(info.isFullUpdate)
        or info.isFullUpdate then return rescan() end
    local added, updated, removed = info.addedAuras, info.updatedAuraInstanceIDs, info.removedAuraInstanceIDs
    if isSecret(added) or isSecret(updated) or isSecret(removed)
        or not ((added and #added > 0) or (updated and #updated > 0) or (removed and #removed > 0)) then
        return rescan()
    end
    local now = GetTime()
    local byID, _, complete = activeAuras()
    if added then
        for _, aura in ipairs(added) do
            local id = not isSecret(aura) and readAuraField(aura, "auraInstanceID")
            if not readableID(id) or not (byID[id] or complete)
                or not inspect(byID[id] or aura, id, known, now, "added") then retry() end
        end
    end
    if updated then
        for _, id in ipairs(updated) do
            if not readableID(id) or not byID[id] or not inspect(byID[id], id, known, now) then retry() end
        end
    end
    if not primed or (removed and #removed > 0) then return rescan() end
    drain()
end

local function reset()
    known, primed, retryTimer = {}, false, nil
    queue, queued, deliveryTimer = {}, {}, nil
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
    end
    if event == "SETTINGS" or event == "PLAYER_DEAD" or loading or leaving then reset() end
    retryTimer = nil
    rescan()
end

addon.thankBuffers = { loadCooldowns = loadCooldowns, onAura = onAura, onEvent = onEvent }
