local _, addon = ...
local isSecret, strings, group = addon.isSecret, addon.strings, addon.channels

local prefix = "HoldPull"
local addonChannels = { PARTY = true, RAID = true }
local warningGap = 5
local peerBannerGap = 10
local maxRecentPeerHolds = 16
local prefixRegistered, lastWarning
local sequence = 0
local peerReceipts = { PARTY = {}, RAID = {} }
local knownHome, savedPeers
local originHome, originFingerprint

-- Older senders start their hex IDs with decimal time. They treat this prefix as part of the ID.
local function holdHasFinishText(id)
    return id:sub(1, 2) == "cd"
end

local function validId(id)
    return not isSecret(id) and type(id) == "string" and #id <= 32 and id:match("^%x+$") ~= nil
end

local function fingerprint(id)
    local first, second = 0, 0
    for index = 1, #id do
        local byte = id:byte(index)
        first = (first * 131 + byte) % 16777213
        second = (second * 257 + byte) % 16777199
    end
    return ("%06x%06x"):format(first, second)
end

local function homeOrigin(id)
    if id ~= originHome then originHome, originFingerprint = id, fingerprint(id) end
    return originFingerprint
end

local function markerOrigin(id)
    if #id == 32 and (id:sub(1, 3) == "dde" or id:sub(1, 3) == "cde") then return id:sub(4, 15) end
end

local function newMarkerID(now, channel, flags, home)
    sequence = sequence + 1
    local random = math.random(0, 0xffffff)
    local origin = home and group.homeRosterRoute() == channel and homeOrigin(home)
    if origin then
        -- Keep the ID opaque to legacy peers and preserve the custom-text prefix.
        local millis = math.floor(now * 1000 + 0.5) % 4294967296
        return ("%se%s%08x%06x%03x"):format(flags or "dd", origin, millis, random, sequence % 4096)
    end
    return (flags or "") .. ("%.0f%06x%08x"):format(now * 1000, random, sequence)
end

local function restrictionAllows(check)
    if not check then return true end
    local restricted = check()
    if not isSecret(restricted) and type(restricted) == "boolean" then return not restricted end
end

local function chatAllowed()
    return restrictionAllows(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown)
end

local function markerAllowed(channel)
    if not prefixRegistered or isSecret(channel) or not addonChannels[channel] then return false end
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and Enum and Enum.SendAddonMessageResult) then return false end
    return restrictionAllows(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
end

local function sendMarker(channel, payload)
    if isSecret(payload) or not markerAllowed(channel) then return end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, payload, channel)
    if not ok or isSecret(result) or type(result) ~= "number" then return false, false end
    -- For a Hold, Success lets the addon pair the marker with Done.
    return result == Enum.SendAddonMessageResult.Success, result
end

local function warningAllowed(channel)
    return channel == "RAID" and HoldThePullDB.raidWarning and group.raidOfficer()
end

local function sendWarning(message, now)
    C_ChatInfo.SendChatMessage(message, "RAID_WARNING")
    lastWarning = now
end

local function warningReadyAt(now)
    if lastWarning and now < lastWarning + warningGap then return lastWarning + warningGap end
end

local function holdOutputs(channel, markerAttempted, now)
    if channel == "LOCAL" then return channel end
    local readyAt
    if warningAllowed(channel) then
        readyAt = warningReadyAt(now)
        if not readyAt then return "RAID_WARNING" end
    end
    local text = group.textEnabled(channel) and channel
    local banner = HoldThePullDB.sendBanner and not markerAttempted and markerAllowed(channel)
    return text, banner, readyAt
end

local function hold(channel, seconds, markerAttempted, sampleUntil)
    local db, now = HoldThePullDB, GetTime()
    local text, banner, readyAt = holdOutputs(channel, markerAttempted, now)
    if not text and not banner then return nil, nil, readyAt end
    -- A one-digit estimate is the shortest suffix that can fit the configured line.
    if sampleUntil and ((text and strings.chatHold(1) ~= strings.chatHold()) or (banner and db.bannerCountdown)) then
        return nil, nil, math.min(sampleUntil, readyAt or sampleUntil)
    end
    local message = strings.chatHold(seconds)
    if text == "LOCAL" then
        strings.localMessage(message)
        return { route = channel }
    end
    if not chatAllowed() then return end
    local home = group.senderHome(channel)
    if text == "RAID_WARNING" then
        sendWarning(message, now)
        return { route = channel, native = true, home = home }
    end
    if text then C_ChatInfo.SendChatMessage(message, text) end
    local marker, result
    if banner then
        local id = newMarkerID(now, channel, text and message == strings.finishMessage and "cd" or "dd", home)
        local sent
        sent, result = sendMarker(channel, "D3:" .. id .. ":" .. (db.bannerCountdown and seconds or 0))
        if sent then marker = id end
    end
    if text or marker then return { route = channel, marker = marker, home = home }, result end
    return nil, result, readyAt
end

local function done(delivery, channel)
    if delivery.route == "LOCAL" then
        strings.localMessage(strings.finishMessage)
        return true
    end
    if not chatAllowed() then return end
    if (channel == "INSTANCE_CHAT") ~= (delivery.route == "INSTANCE_CHAT") then return end
    local paired = delivery.route == channel
    local marker = paired and HoldThePullDB.sendBanner and delivery.marker
    if group.textEnabled(channel) then
        C_ChatInfo.SendChatMessage(strings.finishMessage, channel)
        if marker and holdHasFinishText(marker) then sendMarker(channel, "C1:" .. marker) end
        return true
    end
    if paired and delivery.native and warningAllowed(channel) then
        local now = GetTime()
        local readyAt = warningReadyAt(now)
        if readyAt then return nil, nil, readyAt end
        sendWarning(strings.finishMessage, now)
        return true
    end
    if marker then return sendMarker(channel, "F1:" .. marker) end
end

local function recipientBannersEnabled()
    local db = HoldThePullDB
    if not db.enabled or not db.showBanners then return false end
    local zone, readable = group.zone()
    if readable then return group.zoneEnabled(zone) == true end
end

-- SavedVariables are account-wide. Bind receipts to the viewer without storing names.
local function peerKey(home, viewer, sender)
    return fingerprint(home .. "\0" .. viewer:lower() .. "\0" .. sender)
end

-- Move live replay deadlines to server time for the save, then back to the new UI clock.
local function copyPeerHistory(recent, from, to)
    if isSecret(recent) or type(recent) ~= "table" or isSecret(recent.ids) or type(recent.ids) ~= "table" then
        return
    end
    local function deadline(at)
        if not isSecret(at) and type(at) == "number" and at > from and at <= from + peerBannerGap then
            return to + (at - from)
        end
    end
    local expires = deadline(recent.expires)
    if not expires then return end
    local history = { expires = expires, holdReadyAt = deadline(recent.holdReadyAt), ids = {} }
    local count = 0
    for id, at in pairs(recent.ids) do
        count = count + 1
        if count > maxRecentPeerHolds + 1 then return end
        if validId(id) then history.ids[id] = deadline(at) end
    end
    return history
end

local function copyPeerReceipt(entry, from, to)
    if isSecret(entry) or type(entry) ~= "table" or isSecret(entry.id)
        or (entry.id ~= nil and not validId(entry.id)) then return end
    local recent = copyPeerHistory(entry.recent, from, to)
    if entry.id or recent then
        local queued = entry.id and not isSecret(entry.showAfterCombat) and entry.showAfterCombat == true
        return { id = entry.id, showAfterCombat = queued or nil, recent = recent }
    end
end

local function matchSavedPeers(route, enabled)
    local saved = savedPeers
    if enabled == false or (route and route ~= saved.route) then
        savedPeers = nil
        return
    end
    if route ~= saved.route then return end
    local viewer = group.unitFullName("player")
    if not viewer then return end
    local members = group.observeRoster(route)
    if not members then return end
    local serverNow, now = GetServerTime(), GetTime()
    for _, sender in ipairs(members) do
        local key = peerKey(saved.home, viewer, sender)
        local entry = copyPeerReceipt(saved.peers[key], serverNow, now)
        if entry then
            entry.home = saved.home
            peerReceipts[route][sender] = entry
        end
        saved.peers[key] = nil
    end
    if not next(saved.peers) or #members == members.count - (route == "PARTY" and 1 or 0) then savedPeers = nil end
end

local function rememberPeerHold(entry, id, now)
    local recent = entry.recent or { ids = {} }
    recent.expires = now + peerBannerGap
    recent.ids[id] = recent.expires
    entry.recent = recent
    return recent
end

local function finishPeerHold(entry)
    rememberPeerHold(entry, entry.id, GetTime())
    entry.id, entry.showAfterCombat = nil, nil
end

local function showPeerHold(entries, sender, id, isBreakID, message)
    local now = GetTime()
    local entry = entries[sender]
    local recent = entry and entry.recent
    if recent then
        if not isBreakID and recent.holdReadyAt and now < recent.holdReadyAt then return end
        local count = 0
        for seen, expires in pairs(recent.ids) do
            if now >= expires then recent.ids[seen] = nil
            elseif seen == id then return
            else count = count + 1 end
        end
        if count >= maxRecentPeerHolds then return end
    end
    if not addon.banner.show(message) then return end
    for key, peer in pairs(entries) do
        if not peer.id and now >= peer.recent.expires then entries[key] = nil end
    end
    if not entry or entry.home ~= knownHome then entry = { home = knownHome } end
    recent = rememberPeerHold(entry, id, now)
    recent.holdReadyAt = recent.expires
    if entry.id then recent.ids[entry.id] = recent.expires end
    entry.id, entry.showAfterCombat = id, nil
    entries[sender] = entry
end

local function receive(tag, payload, channel, sender)
    if isSecret(tag) or isSecret(payload) or isSecret(channel) or isSecret(sender) then return end
    if tag ~= prefix or not addonChannels[channel] or type(payload) ~= "string" or #payload > 40 then return end
    if group.homeRosterRoute() ~= channel then return end
    local canonical = group.senderKey(sender)
    if not canonical then return end
    local unit, fullName = group.rosterMember(canonical, channel)
    if not unit then return end
    if savedPeers then matchSavedPeers(channel, recipientBannersEnabled()) end

    local version, id, digits = payload:match("^D([23]):(%x+):(%d%d?%d?%d?)$")
    local entries = peerReceipts[channel]
    if version then
        local seconds = tonumber(digits)
        if #id > 32 or seconds > 3600 or not recipientBannersEnabled() then return end
        id = id:lower()
        if entries[canonical] and entries[canonical].id == id then return end
        local origin = version == "3" and markerOrigin(id)
        if origin and knownHome and origin ~= homeOrigin(knownHome) then return end
        if version == "2" or seconds == 0 or not HoldThePullDB.bannerCountdown then seconds = nil end
        local name = group.displayName(unit, fullName) or strings.enUS.fallbackPlayer
        -- newMarkerID writes a home tag or a decimal time followed by 14 hex digits.
        -- Keep opaque legacy IDs on their original per-sender interval.
        local isBreakID = origin or (version == "3" and id:sub(1, -15):match("^[cd]d%d+$"))
        showPeerHold(entries, canonical, id, isBreakID, strings.warningMessage(name, seconds))
        return
    end

    local kind, finishID = payload:match("^([FC])1:(%x+)$")
    local entry = entries[canonical]
    if not entry or not finishID or finishID:lower() ~= entry.id or (entry.home and entry.home ~= knownHome) then
        return
    end
    if kind == "C" then
        if holdHasFinishText(entry.id) then finishPeerHold(entry) end
        return
    end
    local enabled = recipientBannersEnabled()
    if enabled == nil or (enabled and addon.access.inCombat()) then
        entry.showAfterCombat = true
        return
    elseif enabled then
        addon.banner.show(strings.finishMessage, true)
    end
    finishPeerHold(entry)
end

local function refreshRecipients()
    local route = group.homeRosterRoute()
    if route == "LOCAL" then knownHome = nil end
    if not savedPeers and not next(peerReceipts.PARTY) and not next(peerReceipts.RAID) then return end
    local enabled = recipientBannersEnabled()
    if savedPeers then matchSavedPeers(route, enabled) end
    for channel, entries in pairs(peerReceipts) do
        for sender, entry in pairs(entries) do
            local member
            if route == channel then member = group.rosterMember(sender, channel) end
            if enabled == false then entry.id, entry.showAfterCombat = nil, nil end
            if (not entry.id and (not entry.recent or GetTime() >= entry.recent.expires))
                or (route and route ~= channel) or member == false
                or (entry.home and knownHome and entry.home ~= knownHome) then
                entries[sender] = nil
            elseif entry.showAfterCombat and enabled and member and (not entry.home or entry.home == knownHome)
                and not addon.access.inCombat() then
                addon.banner.show(strings.finishMessage, true)
                finishPeerHold(entry)
            end
        end
    end
end

local function observeHome(event, category, id)
    local home = _G.LE_PARTY_CATEGORY_HOME
    if isSecret(home) or not home or isSecret(category) or category ~= home then return end
    if event == "GROUP_LEFT" then
        if knownHome and group.validHomeID(id) and knownHome ~= id then return end
        knownHome = nil
    elseif group.validHomeID(id) then
        if savedPeers and savedPeers.home ~= id then savedPeers = nil end
        local changed = knownHome and knownHome ~= id
        knownHome = id
        if not changed then return end
    else
        return
    end
    peerReceipts = { PARTY = {}, RAID = {} }
    savedPeers = nil
end

local function restoreEntry(entry)
    local saved = HoldThePullDB.peerHolds
    HoldThePullDB.peerHolds = nil
    if not isSecret(entry.reload) and entry.reload == true and not isSecret(saved) and type(saved) == "table"
        and group.validHomeID(saved.home) and not isSecret(saved.route) and addonChannels[saved.route]
        and not isSecret(saved.peers) and type(saved.peers) == "table" then
        savedPeers = saved
    end
    for _, home in ipairs(entry.homes) do
        if savedPeers and home.route and home.route ~= savedPeers.route then savedPeers = nil end
        observeHome(home.event, home.category, home.id)
    end
end

local function registerEvents(frame)
    local register = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
    local results = Enum and Enum.RegisterAddonMessagePrefixResult
    if register and results then
        local ok, result = pcall(register, prefix)
        prefixRegistered = ok and not isSecret(result) and type(result) == "number"
            and (result == results.Success or result == results.DuplicatePrefix)
    end
    if prefixRegistered then
        frame:RegisterEvent("CHAT_MSG_ADDON")
    end
    frame:RegisterEvent("CHAT_MSG_RAID_WARNING")
end

local function restoreWarning(reloading)
    local db = HoldThePullDB
    local at = db.lastRaidWarningServerAt
    db.lastRaidWarningServerAt, db.lastRaidWarningAt, db.alertDedup = nil, nil, nil
    if isSecret(reloading) or reloading ~= true then return end
    local serverNow = GetServerTime()
    if not isSecret(at) and type(at) == "number" and at >= 0 and at <= serverNow and serverNow - at < warningGap then
        local restoredAt = GetTime() - (serverNow - at)
        if not lastWarning or restoredAt > lastWarning then lastWarning = restoredAt end
    end
end

local function save(enteringWorld)
    HoldThePullDB.peerHolds = nil
    if enteringWorld then return end
    HoldThePullDB.lastRaidWarningServerAt = lastWarning and (GetServerTime() - (GetTime() - lastWarning))
    local route = knownHome and group.homeRosterRoute()
    local entries = peerReceipts[route]
    if not entries or not next(entries) or recipientBannersEnabled() == false then return end
    local viewer = group.unitFullName("player")
    if not viewer then return end
    local peers, now, serverNow = {}, GetTime(), GetServerTime()
    for sender, entry in pairs(entries) do
        if entry.home == knownHome and group.rosterMember(sender, route) then
            peers[peerKey(knownHome, viewer, sender)] = copyPeerReceipt(entry, now, serverNow)
        end
    end
    if next(peers) then HoldThePullDB.peerHolds = { home = knownHome, route = route, peers = peers } end
end

local function onEvent(event, ...)
    if event == "CHAT_MSG_ADDON" then
        receive(...)
        return true
    elseif event == "CHAT_MSG_RAID_WARNING" then
        lastWarning = GetTime()
        return true
    elseif event == "GROUP_JOINED" or event == "GROUP_FORMED" or event == "GROUP_LEFT" then
        observeHome(event, ...)
    elseif event == "PLAYER_ENTERING_WORLD" then
        local _, reloading = ...
        restoreWarning(reloading)
    elseif event ~= "PLAYER_REGEN_ENABLED" and event ~= "GROUP_ROSTER_UPDATE"
        and event ~= "LOADING_SCREEN_DISABLED" then
        return false
    end
    refreshRecipients()
    return false
end

addon.comms = { hold = hold, done = done,
    registerEvents = registerEvents, onEvent = onEvent, validId = validId, save = save,
    restoreEntry = restoreEntry }
