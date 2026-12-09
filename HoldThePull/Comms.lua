local _, addon = ...
local isSecret, strings, group = addon.isSecret, addon.strings, addon.channels
local finishMessage = strings.enUS.finishMessage
local timedLineLimit = strings.chatVisibleBytes - #strings.enUS.timedChatSuffix:format(1)

local prefix = "HoldPull"
local warningGap = 5
local peerBannerGap = 10
local maxRecentPeerHolds = 16
local prefixRegistered, lastWarning
local sequence = 0
local holds = { PARTY = {}, RAID = {} }
local recentPeerHolds = {}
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
        return ("%se%s%08x%06x%03x"):format(flags, origin, millis, random, sequence % 4096)
    end
    return ("%s%.0f%06x%08x"):format(flags, now * 1000, random, sequence)
end

local function restrictionAllows(method)
    local check = C_ChatInfo and C_ChatInfo[method]
    if not check then return true end
    local restricted = check()
    if not isSecret(restricted) and type(restricted) == "boolean" then return not restricted end
end

local function markerAllowed(channel)
    if not prefixRegistered or isSecret(channel) or not holds[channel] then return false end
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and Enum and Enum.SendAddonMessageResult) then return false end
    return restrictionAllows("AreOutgoingAddonChatMessagesRestricted")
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
    local readyAt
    if warningAllowed(channel) then
        readyAt = warningReadyAt(now)
        if not readyAt then return "RAID_WARNING" end
    end
    local text = group.textEnabled(channel) and channel
    local banner = HoldThePullDB.sendBanner and not markerAttempted and markerAllowed(channel)
    return text, banner, readyAt
end

local function doneText()
    return HoldThePullDB.doneMessage or finishMessage
end

local function hold(channel, seconds, markerAttempted, estimateDeadline)
    local db, now = HoldThePullDB, GetTime()
    local text, banner, readyAt = holdOutputs(channel, markerAttempted, now)
    if not text and not banner then return nil, nil, readyAt end
    if estimateDeadline and ((banner and db.bannerCountdown)
        or (text and db.chatTime and #strings.chatHold() <= timedLineLimit)) then
        return nil, nil, math.min(estimateDeadline, readyAt or estimateDeadline)
    end
    local message = strings.chatHold(seconds)
    if not restrictionAllows("InChatMessagingLockdown") then return end
    local home = group.senderHome(channel)
    if text == "RAID_WARNING" then
        sendWarning(message, now)
        return { route = channel, native = true, home = home }
    end
    if text then C_ChatInfo.SendChatMessage(message, text) end
    local marker, result
    if banner then
        local overlapsDone = text and (message == finishMessage or message == doneText())
        local id = newMarkerID(now, channel, overlapsDone and "cd" or "dd", home)
        local sent
        sent, result = sendMarker(channel, "D3:" .. id .. ":" .. (db.bannerCountdown and seconds or 0))
        if sent then marker = id end
    end
    if text or marker then return { route = channel, marker = marker, home = home }, result end
    return nil, result, readyAt
end

local function interrupt(delivery, channel, paired)
    if not delivery.chatSent and group.textEnabled(channel) then
        C_ChatInfo.SendChatMessage(HoldThePullDB.interruptedMessage or strings.enUS.interruptedMessage, channel)
        delivery.chatSent = true
    end
    if delivery.marker and (paired or (delivery.home and delivery.home == group.senderHome(channel))) then
        return sendMarker(channel, "I1:" .. delivery.marker)
    end
    return delivery.chatSent
end

local function done(delivery, channel)
    if not restrictionAllows("InChatMessagingLockdown") then return end
    if (channel == "INSTANCE_CHAT") ~= (delivery.route == "INSTANCE_CHAT") then return end
    local paired = delivery.route == channel
    if delivery.interrupted then return interrupt(delivery, channel, paired) end
    local marker = paired and HoldThePullDB.sendBanner and delivery.marker
    if group.textEnabled(channel) then
        C_ChatInfo.SendChatMessage(doneText(), channel)
        if marker and holdHasFinishText(marker) then sendMarker(channel, "C1:" .. marker) end
        return true
    end
    if paired and delivery.native and warningAllowed(channel) then
        local now = GetTime()
        local readyAt = warningReadyAt(now)
        if readyAt then return nil, nil, readyAt end
        sendWarning(doneText(), now)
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
    return fingerprint(home .. "\0" .. viewer .. "\0" .. sender)
end

local function peerRoster(route)
    local viewer = group.unitFullName("player")
    if viewer then return group.observeRoster(route, nil, viewer) end
end

-- Move live replay deadlines to server time for the save, then back to the new UI clock.
local function moveDeadline(at, from, to)
    if not isSecret(at) and type(at) == "number" and at > from and at <= from + peerBannerGap then
        return to + (at - from)
    end
end

local function restorePeerHistory(recent, home, route, from, to)
    if isSecret(recent) or type(recent) ~= "table" or isSecret(recent.ids) or type(recent.ids) ~= "table" then
        return
    end
    local expires = moveDeadline(recent.expires, from, to)
    if not expires then return end
    local function record(at)
        local untilTime = moveDeadline(at, from, to)
        if untilTime then return { expires = untilTime, home = home, route = route, restored = true } end
    end
    local history = { expires = expires, ready = record(recent.holdReadyAt), ids = {} }
    local count = 0
    for id, at in pairs(recent.ids) do
        count = count + 1
        if count > maxRecentPeerHolds + 1 then return end
        if validId(id) then history.ids[id] = record(at) end
    end
    if history.ready or next(history.ids) then return history end
end

local function peerServerTime(saved, now)
    local serverNow = GetServerTime()
    local savedAt, serverAt = saved.timeAtSave, saved.serverAtSave
    if not isSecret(savedAt) and type(savedAt) == "number"
        and not isSecret(serverAt) and type(serverAt) == "number" then
        local elapsed = now - savedAt
        -- On the same client clock, a UI reload can cross a whole-second server tick in a fraction of a second.
        if elapsed >= 0 and math.abs(elapsed - (serverNow - serverAt)) < 1 then return serverAt + elapsed end
    end
    return serverNow
end

local function matchSavedPeers(route, enabled, members)
    local saved = savedPeers
    if enabled == false or (route and route ~= saved.route) then
        savedPeers = nil
        return
    end
    if route ~= saved.route or not members then return end
    local now = GetTime()
    local serverNow = peerServerTime(saved, now)
    for _, sender in ipairs(members) do
        local key = peerKey(saved.home, members.viewer, sender)
        local entry = saved.peers[key]
        if not isSecret(entry) and type(entry) == "table" and not isSecret(entry.id)
            and (entry.id == nil or validId(entry.id)) then
            if entry.id then
                holds[route][sender] = { id = entry.id, home = saved.home,
                    showAfterCombat = not isSecret(entry.showAfterCombat) and entry.showAfterCombat == true }
            end
            recentPeerHolds[sender] = restorePeerHistory(entry.recent, saved.home, route, serverNow, now)
        end
        saved.peers[key] = nil
    end
    if not next(saved.peers) or #members == members.count - (route == "PARTY" and 1 or 0) then saved.peers = nil end
end

local function rememberPeerHold(sender, id, home, route, now)
    local recent = recentPeerHolds[sender] or { ids = {} }
    recent.expires = now + peerBannerGap
    recent.ids[id] = { expires = recent.expires, home = home, route = route }
    recentPeerHolds[sender] = recent
    return recent
end

local function finishPeerHold(route, sender, receivedRoute)
    local entry = holds[route][sender]
    rememberPeerHold(sender, entry.id, entry.home, receivedRoute or route, GetTime())
    holds[route][sender] = nil
end

local function matchesHold(entry, id)
    return entry and entry.id == id and (not entry.home or entry.home == knownHome)
end

local function stillRecent(record, now, route)
    return record and now < record.expires and (not record.restored or (savedPeers and savedPeers.route == route))
end

local function showPeerHold(route, sender, id, isBreakID, message)
    local now = GetTime()
    local recent = recentPeerHolds[sender]
    if recent then
        if not isBreakID and stillRecent(recent.ready, now, route) then return end
        local count = 0
        for seen, record in pairs(recent.ids) do
            if not stillRecent(record, now, route) then recent.ids[seen] = nil
            elseif seen == id then return
            else count = count + 1 end
        end
        if count >= maxRecentPeerHolds then return end
    end
    local previous = holds[route][sender]
    local shown, banner = addon.banner.show(message, false, true)
    if not shown then return end
    for key, history in pairs(recentPeerHolds) do
        if now >= history.expires then recentPeerHolds[key] = nil end
    end
    recent = rememberPeerHold(sender, id, knownHome, route, now)
    recent.ready = recent.ids[id]
    if previous and not previous.clearOnly then
        recent.ids[previous.id] = { expires = recent.expires, home = previous.home, route = route,
            restored = previous.home and previous.home ~= knownHome }
    end
    holds[route][sender] = { id = id, home = knownHome, banner = banner }
end

local function matchPacket(version, kind, id, route, sender)
    if not id then return end
    local entry = holds[route][sender]
    if version then
        if entry and not entry.clearOnly and entry.id == id then return end
        local recent = recentPeerHolds[sender]
        if not recent or not stillRecent(recent.ids[id], GetTime(), route) then return route end
    elseif matchesHold(entry, id) and (kind == "I" or not entry.clearOnly) then
        return route
    elseif kind == "I" then
        local other = route == "PARTY" and "RAID" or "PARTY"
        entry = holds[other][sender]
        if matchesHold(entry, id) and entry.home and entry.banner then return other end
    end
end

local function receive(tag, payload, channel, sender)
    if isSecret(tag) or tag ~= prefix or isSecret(channel) or not holds[channel] or isSecret(payload)
        or type(payload) ~= "string" or #payload > 40 then return end
    local version, id, digits = payload:match("^D([23]):(%x+):(%d%d?%d?%d?)$")
    local kind
    if not version then kind, id = payload:match("^([FCI])1:(%x+)$") end
    local seconds = tonumber(digits)
    id = id and #id <= 32 and (not seconds or seconds <= 3600) and id:lower()
    local pending = savedPeers and savedPeers.peers
    if not id and not pending then return end
    local canonical = group.senderKey(sender)
    if not canonical then return end
    local route = matchPacket(version, kind, id, channel, canonical)
    if not pending and not route then return end
    if group.homeRosterRoute() ~= channel then return end
    local unit, fullName = group.rosterMember(canonical, channel)
    if not unit then return end
    if pending then
        matchSavedPeers(channel, recipientBannersEnabled(), peerRoster(channel))
        route = matchPacket(version, kind, id, channel, canonical)
        if not route then return end
    end

    if version then
        if not recipientBannersEnabled() then return end
        local origin = version == "3" and markerOrigin(id)
        if origin and knownHome and origin ~= homeOrigin(knownHome) then return end
        if version == "2" or seconds == 0 or not HoldThePullDB.bannerCountdown then seconds = nil end
        local name = group.displayName(unit, fullName) or strings.enUS.fallbackPlayer
        -- newMarkerID writes a home tag or a decimal time followed by 14 hex digits.
        -- Keep opaque legacy IDs on their original per-sender interval.
        local isBreakID = origin or (version == "3" and id:sub(1, -15):match("^[cd]d%d+$"))
        showPeerHold(channel, canonical, id, isBreakID, strings.warningMessage(name, seconds))
        return
    end

    local entry = holds[route][canonical]
    if kind == "I" then
        addon.banner.hide(entry.banner)
        finishPeerHold(route, canonical, channel)
        return
    elseif kind == "C" then
        if holdHasFinishText(entry.id) then finishPeerHold(channel, canonical) end
        return
    end
    local enabled = recipientBannersEnabled()
    if enabled == nil or (enabled and addon.access.inCombat()) then
        entry.showAfterCombat = true
        return
    elseif enabled then
        addon.banner.show(finishMessage, true)
    end
    finishPeerHold(channel, canonical)
end

local function refreshRecipients()
    local route = group.homeRosterRoute()
    if savedPeers and route and route ~= savedPeers.route then savedPeers = nil end
    if route == "LOCAL" then knownHome = nil end
    local pending = savedPeers and savedPeers.peers
    if not pending and not next(holds.PARTY) and not next(holds.RAID) then return end
    local enabled = recipientBannersEnabled()
    local members = enabled ~= false and holds[route] and peerRoster(route)
    if pending then matchSavedPeers(route, enabled, members) end
    for channel, entries in pairs(holds) do
        local converted = route and route ~= channel
        for sender, entry in pairs(entries) do
            -- An ambiguous or self name is false. Only a missing name in a fully readable roster proves departure.
            local member = members and members.visible and members.visible[sender]
            local keepBanner = converted and holds[route] and entry.banner and entry.home == knownHome and knownHome
            if enabled == false or (converted and not keepBanner) or (members and members.complete and member == nil)
                or (entry.home and knownHome and entry.home ~= knownHome) then
                entries[sender] = nil
            elseif converted then
                -- A live native slot can still be cleared after conversion. Done stays on its original route.
                entry.clearOnly, entry.showAfterCombat = true, nil
            elseif entry.showAfterCombat and enabled and member and (not entry.home or entry.home == knownHome)
                and not addon.access.inCombat() then
                addon.banner.show(finishMessage, true)
                finishPeerHold(channel, sender)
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
    holds = { PARTY = {}, RAID = {} }
    savedPeers = nil
end

local function restoreEntry(entry)
    local saved = HoldThePullDB.peerHolds
    HoldThePullDB.peerHolds = nil
    if not isSecret(entry.reload) and entry.reload == true and not isSecret(saved) and type(saved) == "table"
        and group.validHomeID(saved.home) and not isSecret(saved.route) and holds[saved.route]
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

local function savePeerHistory(recent, route, now, serverNow)
    if not recent or now >= recent.expires then return end
    local function deadline(record)
        if stillRecent(record, now, route) and record.route == route and record.home == knownHome then
            return moveDeadline(record.expires, now, serverNow)
        end
    end
    local ready, ids = deadline(recent.ready), {}
    for id, record in pairs(recent.ids) do ids[id] = deadline(record) end
    if ready or next(ids) then
        return { ids = ids, expires = moveDeadline(recent.expires, now, serverNow), holdReadyAt = ready }
    end
end

local function save(enteringWorld)
    HoldThePullDB.peerHolds = nil
    if enteringWorld then return end
    HoldThePullDB.lastRaidWarningServerAt = lastWarning and (GetServerTime() - (GetTime() - lastWarning))
    local route = knownHome and group.homeRosterRoute()
    local entries = holds[route]
    if not entries or (not next(entries) and not next(recentPeerHolds)) or recipientBannersEnabled() == false then
        return
    end
    local members = peerRoster(route)
    if not members then return end
    local peers, now, serverNow = {}, GetTime(), GetServerTime()
    for _, sender in ipairs(members) do
        local entry = entries[sender]
        local id = entry and not entry.clearOnly and entry.home == knownHome and entry.id or nil
        local recent = savePeerHistory(recentPeerHolds[sender], route, now, serverNow)
        if (id or recent) and members.visible[sender] then
            peers[peerKey(knownHome, members.viewer, sender)] = {
                id = id, showAfterCombat = id and entry.showAfterCombat, recent = recent }
        end
    end
    if next(peers) then
        HoldThePullDB.peerHolds = { home = knownHome, route = route, peers = peers,
            timeAtSave = now, serverAtSave = serverNow }
    end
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
