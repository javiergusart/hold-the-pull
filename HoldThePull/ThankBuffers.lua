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

local function nameForUnit(unit)
    local ok, name, retry = pcall(caster, unit)
    if ok then return name, retry end
    return nil, true
end

local function unitGUID(unit)
    if type(unit) ~= "string" or unit == "" then return end
    local ok, guid = pcall(UnitGUID, unit)
    if ok and readableGUID(guid) then return guid end
end

local function unitForGUID(guid)
    local function matches(unit)
        return unitGUID(unit) == guid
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

local function auraField(aura, field)
    return aura[field]
end

local function readAuraField(aura, field)
    local ok, value = pcall(auraField, aura, field)
    if not ok or isSecret(value) then return nil, true end
    return value, false
end

local function readCasterGUID(entry)
    if entry.guid == nil then
        local ok, guid = pcall(C_UnitAuras and C_UnitAuras.GetAuraCasterGUID, "player", entry.id)
        entry.unitGUID = unitGUID(readAuraField(entry.aura, "sourceUnit"))
        entry.guid = ok and readableGUID(guid) and guid or entry.unitGUID or false
    end
    return entry.guid
end

local function casterByGUID(entry)
    local guid = readCasterGUID(entry)
    if not guid then return nil, true end
    local player = protectedUnitCheck(C_PlayerInfo and C_PlayerInfo.GUIDIsPlayer, guid)
    if player ~= true then return nil, player == nil end

    local gotPlayer, playerGUID = pcall(UnitGUID, "player")
    if not gotPlayer or not readableGUID(playerGUID) then return nil, true end
    if playerGUID == guid then return end

    local unit = unitForGUID(guid)
    if unit then
        local name, retry = nameForUnit(unit)
        if name or not retry then return name end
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

local function thank(key, casterName, now)
    local ok, sent = pcall(C_ChatInfo.PerformEmote, "THANK", casterName)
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

local function casting()
    return UnitCastingInfo("player") ~= nil or UnitChannelInfo("player") ~= nil
end

local function enqueue(name, spell, now, aura, deadline)
    local key = name:lower()
    if not ready(key, now) or not legacyReady(key) then return end
    local entry = queued[key]
    if not entry then
        entry = { key = key, name = name, spells = {}, deadline = deadline }
        if queue[1] or now < nextAttempt or casting() then entry.guid = readCasterGUID(aura) end
        queue[#queue + 1], queued[key] = entry, entry
    elseif entry.retrying and (now > entry.deadline or not entry.spells[spell]) then
        entry.spells, entry.deadline, entry.retrying = {}, deadline, nil
        entry.guid = readCasterGUID(aura)
    end
    entry.spells[spell] = true
end

local known, primed = {}, false
local retrySeconds = 5
local pending, retryTimer, scanDeadline = {}
local rescan

local function withoutIDs(cache)
    local unbound = {}
    for _, record in pairs(cache) do
        record.slot = nil
        unbound[record] = record
    end
    return unbound
end

local function readSlot(slot)
    if protectedUnitCheck(C_Secrets.ShouldUnitAuraSlotBeSecret, "player", slot) ~= false then return end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySlot, "player", slot)
    if ok and not isSecret(aura) and aura then return aura end
end

local function slotBatch(ok, token, ...)
    if not ok or isSecret(token) or (token ~= nil and type(token) ~= "number") then return end
    return { ... }, token
end

local function activeAuras()
    if protectedUnitCheck(C_Secrets and C_Secrets.ShouldAurasBeSecret) ~= false
        or type(C_Secrets.ShouldUnitAuraSlotBeSecret) ~= "function"
        or type(C_UnitAuras and C_UnitAuras.GetAuraDataBySlot) ~= "function" then return end
    local byID, order, complete = {}, {}, true
    local token
    repeat
        local slots, more = slotBatch(pcall(C_UnitAuras.GetAuraSlots, "player", "HELPFUL", 32, token))
        if not slots or (more and more == token) then return end
        token = more
        for _, slot in ipairs(slots) do
            if isSecret(slot) or type(slot) ~= "number" then return end
            local aura = readSlot(slot)
            local id = aura and readAuraField(aura, "auraInstanceID")
            local entry = { slot = slot }
            order[#order + 1] = entry
            if readableID(id) then
                entry.aura, entry.id = aura, id
                byID[id] = entry
            else
                complete = false
            end
        end
    until token == nil
    return byID, order, complete
end

local function eligibleTiming(aura, spell, now)
    local expires = readAuraField(aura, "expirationTime")
    local duration = readAuraField(aura, "duration")
    if type(expires) ~= "number" or type(duration) ~= "number" then return end
    if duration == 0 and expires == 0 then return deliberateAreaCasts[spell] == true end
    return duration >= 30 and expires > now, expires >= now + duration
end

local function casterName(entry)
    local source = readAuraField(entry.aura, "sourceUnit")
    if source == nil then return casterByGUID(entry) end
    if type(source) ~= "string" or source == "" then return end
    return nameForUnit(source)
end

-- A restricted lookup returns nil. A different caster returns false.
local function sameCaster(entry, current)
    local name, retry = current.name
    if not name then name, retry = casterName(current) end
    if not retry and (not name or name:lower() ~= entry.key) then return false end
    if entry.guid then
        local guid = readCasterGUID(current)
        if current.unitGUID and current.unitGUID ~= entry.guid then return false end
        if guid then return guid == entry.guid end
    end
    if name then return true end
end

local function stillActive(entry, now, byID, readable)
    if entry.retrying and now > entry.deadline then return false end
    if not byID then return end
    local uncertain = not readable
    for id, current in pairs(byID) do
        local spell = readAuraField(current.aura, "spellId")
        if entry.spells[spell] and (not pending[id] or now <= pending[id].deadline)
            and readAuraField(current.aura, "isHelpful")
            and eligibleTiming(current.aura, spell, now) then
            local matches = sameCaster(entry, current)
            if matches then return true end
            if matches == nil then uncertain = true end
        end
    end
    if not uncertain then return false end
end

local function drain(byID, readable)
    if not queue[1] or fighting or addon.access.inCombat() or not available() then return end
    if casting() then return end
    local now, index, delay = GetTime(), 1, math.huge
    if not byID then
        local _
        byID, _, readable = activeAuras()
    end
    while queue[index] do
        local entry = queue[index]
        local active = true
        if now >= nextAttempt or entry.retrying then
            active = ready(entry.key, now) and stillActive(entry, now, byID, readable)
        end
        if active == nil and now <= entry.deadline then
            entry.retrying = true
            delay = math.min(delay, 0.25, entry.deadline - now)
            index = index + 1
        elseif active and now < nextAttempt then
            entry.retrying = nil
            index = index + 1
        else
            table.remove(queue, index)
            queued[entry.key] = nil
            if active then
                nextAttempt = now + 1
                thank(entry.key, entry.name, now)
                break
            end
        end
    end
    if not queue[1] or deliveryTimer then return end
    local function resume()
        if deliveryTimer ~= resume then return end
        deliveryTimer = nil
        drain()
    end
    deliveryTimer = resume
    if now < nextAttempt then delay = math.min(delay, nextAttempt - now) end
    C_Timer.After(delay, resume)
end

local function inspect(entry, snapshot, displaced, now, deadline, added)
    local aura = entry.aura
    if not aura then return false end
    local spell, hiddenSpell = readAuraField(aura, "spellId")
    local helpful, hiddenHelpful = readAuraField(aura, "isHelpful")
    if hiddenSpell or hiddenHelpful then return false end
    if not helpful or not readableID(spell) or proximityAuras[spell] then return true end
    local active, full = eligibleTiming(aura, spell, now)
    if not active then return active == false end
    local name, retry = casterName(entry)
    if retry then
        readCasterGUID(entry)
        return false
    end
    if name then
        entry.name = name
        local key = spell .. ":" .. name:lower()
        local previous = known[entry.id]
        if not previous or previous.key ~= key then
            local copies = not added and displaced[key]
            local index = copies and table.remove(copies)
            previous = known[index]
            if index then known[index] = nil end
        end
        local refreshed = full and previous and (not previous.full or previous.observed < now)
        local buff = previous or { key = key }
        buff.observed, buff.full = now, full
        snapshot[entry.id] = buff
        if deadline and (added or not previous or refreshed) then enqueue(name, spell, now, entry, deadline) end
    end
    return true
end

local function retry(now, deadline, retrying)
    if retryTimer or now >= deadline then return end
    local function check()
        if retryTimer ~= check then return end
        retryTimer = nil
        rescan(nil, true)
    end
    retryTimer = check
    C_Timer.After(retrying and math.min(0.25, deadline - now) or 0, check)
end

local function auraDelta(info)
    if isSecret(info) or type(info) ~= "table" or isSecret(info.isFullUpdate) then return end
    if info.isFullUpdate then return nil, true end
    local added, updated, removed = info.addedAuras, info.updatedAuraInstanceIDs, info.removedAuraInstanceIDs
    if isSecret(added) or isSecret(updated) or isSecret(removed) then return end
    if (added and #added > 0) or (updated and #updated > 0) or (removed and #removed > 0) then return info end
end

local function retryIdentity(aura)
    if isSecret(aura) or not aura then return end
    local spell = readAuraField(aura, "spellId")
    if not readableID(spell) or proximityAuras[spell] then return end
    local source = readAuraField(aura, "sourceUnit")
    if type(source) ~= "string" or source == "" then source = nil end
    return spell .. ":" .. (source or ""), spell, source
end

local function retryWindow(aura, deadline, added, guid)
    local key, spell, source = retryIdentity(aura)
    return { key = key, spell = spell, source = source, guid = guid or unitGUID(source),
        deadline = deadline, added = added }
end

local function retryCaster(entry, spell, now)
    local aura = entry.aura
    if readAuraField(aura, "spellId") == spell and readAuraField(aura, "isHelpful")
        and eligibleTiming(aura, spell, now) then
        return readCasterGUID(entry)
    end
end

local function matchRetries(byID, order, now, readable)
    if not next(pending) then return end
    local missing = {}
    for id, window in pairs(pending) do
        if byID[id] then byID[id].window = window else missing[id] = window end
    end
    if not next(missing) then return end
    for _, entry in ipairs(order) do
        if not entry.window then
            local key, spell = retryIdentity(entry.aura)
            -- An unidentified retry belongs to a hidden slot while any slots are unreadable.
            local candidate = not entry.aura or (readable and key and readAuraField(entry.aura, "isHelpful")
                and eligibleTiming(entry.aura, spell, now))
            local match, fallback, ambiguous, distinct
            for id, window in pairs(missing) do
                if spell and spell == window.spell then
                    local guid = window.guid and retryCaster(entry, spell, now)
                    if guid and guid == window.guid then
                        match, ambiguous = id, false
                        break
                    elseif guid then
                        distinct = true
                    elseif key == window.key then
                        if match then ambiguous = true end
                        if not match or window.deadline < missing[match].deadline then match = id end
                    end
                elseif (entry.slot == window.slot and not (key and window.key)
                    and (entry.id or type(id) == "string")) or (id == window and not window.key and candidate) then
                    if not fallback or window.deadline < missing[fallback].deadline then fallback = id end
                end
            end
            local id = match or fallback
            local window = missing[id]
            if ambiguous or (window and id == window and not window.key and entry.aura) then
                -- An ambiguous deadline limits possible matches. Scan order cannot decide which buff owns it.
                entry.window = retryWindow(entry.aura, window.deadline, window.added)
                entry.window.initial = window.initial
            elseif window then
                entry.window, missing[id], pending[id] = window, nil, nil
            elseif distinct and scanDeadline then
                entry.window = retryWindow(entry.aura, now + retrySeconds, nil, entry.guid)
            end
        end
    end
end

function rescan(info, retrying)
    if fighting or not available() or addon.access.inCombat() then return end
    local now = GetTime()
    local byID, order, readable = activeAuras()
    local removed = info and info.removedAuraInstanceIDs
    if byID and removed then
        for _, id in ipairs(removed) do
            if readableID(id) and byID[id] then byID[id].seen, byID[id] = true, nil end
        end
    end
    if info and not readable then
        -- Deltas can identify a buff before its slot is safe to read.
        for _, aura in ipairs(info.addedAuras or {}) do
            local id = not isSecret(aura) and readAuraField(aura, "auraInstanceID")
            if readableID(id) and not (byID and byID[id]) then
                pending[id] = retryWindow(aura, now + retrySeconds, true)
            end
        end
        for _, id in ipairs(info.updatedAuraInstanceIDs or {}) do
            if readableID(id) and not (byID and byID[id]) and not pending[id] then
                pending[id] = retryWindow(nil, now + retrySeconds)
            end
        end
    end
    if not byID then
        scanDeadline = scanDeadline or now + retrySeconds
        local deadline = scanDeadline
        for _, window in pairs(pending) do
            if window.deadline > now and (deadline <= now or window.deadline < deadline) then
                deadline = window.deadline
            end
        end
        return retry(now, deadline, retrying)
    end

    local full = not primed or scanDeadline ~= nil or (not retrying and not info) or (removed and #removed > 0)
    local displaced = {}
    for id, buff in pairs(known) do
        if not byID[id] then
            local copies = displaced[buff.key] or {}
            copies[#copies + 1] = id
            displaced[buff.key] = copies
        end
    end
    local snapshot = full and {} or known
    local waiting, nextDeadline, complete = {}, nil, readable
    local function waitFor(id, slot, window)
        window.slot = slot
        waiting[id or ("slot" .. slot)] = window
        complete = false
        local deadline = window.deadline
        if now < deadline then nextDeadline = math.min(nextDeadline or deadline, deadline) end
    end
    local function observe(entry, added, updated)
        if entry.seen then return end
        entry.seen = true
        local slot = entry.slot
        local window = not added and entry.window
        if window and window.spell then
            local _, spell, source = retryIdentity(entry.aura)
            local guid = window.guid and (entry.guid or now <= window.deadline or updated)
                and retryCaster(entry, window.spell, now)
            if (spell and spell ~= window.spell) or (not guid and source and window.source and source ~= window.source)
                or (guid and guid ~= window.guid) then window = nil end
        end
        if window and now > window.deadline then return waitFor(entry.id, slot, window) end
        local deadline = window and window.deadline or (not added and scanDeadline) or now + retrySeconds
        local explicit = added or (window and window.added)
        local initial = not explicit and (not primed or (window and window.initial))
        local eligible = not initial and now <= deadline
        if inspect(entry, snapshot, displaced, now, eligible and deadline, explicit) then return end
        if not slot then return end
        if not window or not window.key then window = retryWindow(entry.aura, deadline, explicit, entry.guid)
        elseif entry.guid then window.guid = entry.guid end
        window.initial = initial
        waitFor(entry.id, slot, window)
    end

    matchRetries(byID, order, now, readable)
    local hiddenRetries = 0
    if not readable then
        for id, window in pairs(pending) do
            if type(id) ~= "string" and not byID[id] then
                waitFor(id, nil, window)
                hiddenRetries = hiddenRetries + 1
            end
        end
    end
    local hiddenAddition
    if info and info.addedAuras then
        for _, aura in ipairs(info.addedAuras) do
            local id = not isSecret(aura) and readAuraField(aura, "auraInstanceID")
            if readableID(id) and byID[id] then
                observe(byID[id], true)
            elseif readableID(id) and readable then
                byID[id] = { aura = aura, id = id }
                observe(byID[id], true)
            else
                hiddenAddition = true
            end
        end
    end
    if info and info.updatedAuraInstanceIDs then
        for _, id in ipairs(info.updatedAuraInstanceIDs) do
            if readableID(id) and byID[id] then observe(byID[id], false, true) end
        end
    end
    for _, entry in ipairs(order) do
        if not entry.aura and not entry.window and hiddenRetries > 0 then
            -- A delta already started a retry for a buff missing from the readable slots.
            hiddenRetries = hiddenRetries - 1
        elseif full or entry.window or not entry.aura then
            local added = hiddenAddition and not entry.aura and (#order == 1 or not entry.window)
            observe(entry, added)
        end
    end
    pending, scanDeadline = waiting, nil
    if readable then primed = true end
    if full and complete then
        known = snapshot
    elseif full then
        for id, buff in pairs(snapshot) do known[id] = buff end
    end
    if nextDeadline then retry(now, nextDeadline, retrying) else retryTimer = nil end
    drain(byID, readable)
end

local function onAura(info, inCombat)
    local delta, full, removed
    if inCombat then
        if not next(known) and not next(pending) then return end
        if isSecret(info) or type(info) ~= "table" then return end
        local hidden
        full, hidden = readAuraField(info, "isFullUpdate")
        if hidden then return end
        if not full then removed = readAuraField(info, "removedAuraInstanceIDs") end
    else
        delta, full = auraDelta(info)
        removed = delta and delta.removedAuraInstanceIDs
    end
    if full then
        known, pending = withoutIDs(known), withoutIDs(pending)
    elseif type(removed) == "table" then
        for _, id in ipairs(removed) do
            if readableID(id) then known[id], pending[id] = nil, nil end
        end
    end
    if not inCombat then rescan(delta) end
end

local function reset()
    known, primed, retryTimer = {}, false, nil
    pending, scanDeadline = {}, nil
    queue, queued, deliveryTimer = {}, {}, nil
end

local function onEvent(event)
    if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then return drain() end
    if event == "PLAYER_REGEN_DISABLED" then
        fighting = true
        retryTimer, scanDeadline = nil, nil
        -- A hidden slot without a spell cannot identify a caster's buff after combat.
        for id, window in pairs(pending) do
            if not window.spell then pending[id] = nil end
        end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if fighting then known, pending = withoutIDs(known), withoutIDs(pending) end
        fighting = false
    elseif event == "LOADING_SCREEN_ENABLED" then
        loading = true
    elseif event == "LOADING_SCREEN_DISABLED" then
        loading = false
    elseif event == "PLAYER_LEAVING_WORLD" then
        leaving = true
    elseif event == "PLAYER_ENTERING_WORLD" then
        leaving = false
        known, pending = withoutIDs(known), withoutIDs(pending)
    end
    if event == "SETTINGS" or event == "PLAYER_DEAD" or loading or leaving then reset() end
    retryTimer = nil
    rescan()
end

addon.thankBuffers = { loadCooldowns = loadCooldowns, onAura = onAura, onEvent = onEvent }
