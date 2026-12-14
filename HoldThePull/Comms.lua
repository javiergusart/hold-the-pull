local _, addon = ...
local isSecret, strings, group = addon.isSecret, addon.strings, addon.channels
local finishMessage = strings.enUS.finishMessage

local prefix = "HoldPull"
local addonChannels = { PARTY = true, RAID = true, INSTANCE_CHAT = true }
local peerBannerGap = 10
local maxRecentPeerHolds = 16
local prefixRegistered
local sequence = 0
local holds = { PARTY = {}, RAID = {}, INSTANCE_CHAT = {} }
local recentPeerHolds, recentInstanceHolds = {}, {}
local knownHome, knownInstance, savedPeers
local instanceJoinPending, instanceMember
local instanceGeneration = 0
local pendingRetry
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

local function channelGroup(channel)
    if channel == "INSTANCE_CHAT" then return knownInstance end
    return knownHome
end

local function channelHistory(channel)
    return channel == "INSTANCE_CHAT" and recentInstanceHolds or recentPeerHolds
end

local function channelOrigin(channel, id)
    return homeOrigin(channel == "INSTANCE_CHAT" and ("instance\0" .. id) or id)
end

local function markerOrigin(id)
    if #id == 32 and (id:sub(1, 3) == "dde" or id:sub(1, 3) == "cde") then return id:sub(4, 15) end
end

local function newMarkerID(now, channel, flags, audience)
    sequence = sequence + 1
    local random = math.random(0, 0xffffff)
    local origin = audience and channelOrigin(channel, audience)
    if origin then
        -- Keep the ID opaque to legacy peers and preserve the custom-text prefix.
        local millis = math.floor(now * 1000 + 0.5) % 4294967296
        return ("%se%s%08x%06x%03x"):format(flags, origin, millis, random, sequence % 4096)
    end
    return ("%s%.0f%06x%08x"):format(flags, now * 1000, random, sequence)
end

local function restrictionAllows(method)
    local check = C_ChatInfo and C_ChatInfo[method]
    if check then
        local ok, restricted = pcall(check)
        if not ok or isSecret(restricted) or restricted ~= false then return false end
    end
    local getState = C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState
    if not getState then return true end
    local chat = Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat
    if not chat then return false end
    local ok, state = pcall(getState, chat)
    return ok and not isSecret(state) and state == 0
end

local fight = {}
local lastMana

local function beginFight()
    if not fight.active then fight = { active = true } end
end

local function sendAlert(channel, mana)
    if not group.textEnabled(channel) or not group.zoneEnabled(group.zone()) then return end
    if not restrictionAllows("InChatMessagingLockdown") then return "locked" end
    local message = mana and HoldThePullDB.outOfManaMessage or HoldThePullDB.interruptedMessage
    if C_ChatInfo and C_ChatInfo.SendChatMessage and pcall(C_ChatInfo.SendChatMessage, message, channel) then
        if mana then lastMana = GetTime() end
        return "sent"
    end
end

local function fightAlert(channel, spell)
    if fight.sent then return end
    if fight.channel and (fight.channel ~= channel or fight.audience ~= channelGroup(channel)) then return end
    if fight.channel and not spell then
        -- A locked mana press and a lost meal share one decision at combat end.
        fight.interrupted = true
        return
    end
    local result = sendAlert(channel, spell ~= nil)
    if result == "sent" then
        fight.sent, fight.channel = true, nil
    elseif result == "locked" then
        fight.channel, fight.audience = channel, channelGroup(channel)
        if spell then fight.spell = spell else fight.interrupted = true end
    end
end

local function manaPress(combat)
    if combat == nil or (combat and (fight.sent or fight.spell)) then return end
    if not combat and lastMana and GetTime() - lastMana < 30 then return end
    local channel = group.route()
    if not channel or channel == "LOCAL" then return end
    local spell = addon.power.shortSpell()
    if not spell then return end
    if combat then fightAlert(channel, spell) else sendAlert(channel, true) end
end

local function afterCombat()
    fight.active = nil
    local channel = fight.channel
    if not channel then return end
    if group.route() == channel and channelGroup(channel) == fight.audience then
        if fight.spell and fight.spell ~= addon.power.shortSpell() then fight.spell = nil end
        if fight.spell or (fight.interrupted and HoldThePullDB.announceInterrupted) then
            local result = sendAlert(channel, fight.spell ~= nil)
            if result == "locked" then return end
            fight.sent = result == "sent"
        end
    end
    fight.channel = nil
end

local function markerAllowed(channel)
    if not prefixRegistered or isSecret(channel) or not addonChannels[channel] then return false end
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and Enum and Enum.SendAddonMessageResult) then return false end
    return restrictionAllows("AreOutgoingAddonChatMessagesRestricted")
end

local function sendMarker(channel, payload, recheck, tracked)
    if isSecret(payload) or not markerAllowed(channel) then return end
    if recheck and not recheck(tracked) then return false, "stale" end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, payload, channel)
    if not ok or isSecret(result) or type(result) ~= "number" then return false, false end
    -- For a Hold, Success lets the addon pair the marker with Done.
    return result == Enum.SendAddonMessageResult.Success, result
end

local function warningAllowed(channel)
    return channel == "RAID" and HoldThePullDB.raidWarning and group.raidOfficer()
end

local function holdOutputs(channel, markerAttempted)
    local text = warningAllowed(channel) and "RAID_WARNING" or (group.textEnabled(channel) and channel)
    local banner = HoldThePullDB.sendBanner and not markerAttempted and group.bannerRoute()
    if banner and not markerAllowed(banner) then banner = nil end
    return text, banner
end

local function doneText()
    return HoldThePullDB.doneMessage or finishMessage
end

local function peerRoster(route)
    local viewer = group.unitFullName("player")
    if viewer then return group.observeRoster(route, nil, viewer) end
end

local function rosterFingerprint(route)
    local members = peerRoster(route)
    if not members or not members.complete then return end
    members[#members + 1] = members.viewer
    table.sort(members)
    return fingerprint(table.concat(members, "\0"))
end

local function sameRetryAudience(retry)
    return group.bannerRoute() == retry.route and channelGroup(retry.route) == retry.audience
        and rosterFingerprint(retry.route) == retry.roster
end

local function recordMarker(delivery, route, id, audience, text)
    delivery.marker = id
    if route ~= delivery.route then
        delivery.markerRoute = route
        delivery.bannerOnly = not text or nil
    end
    if route == "INSTANCE_CHAT" then
        delivery.markerInstance = audience
        delivery.markerRoster = rosterFingerprint(route)
        if not audience then delivery.markerGeneration = instanceGeneration end
    end
end

local function hold(channel, markerAttempted)
    local text, banner = holdOutputs(channel, markerAttempted)
    if not text and not banner then return end
    local message = strings.chatHold()
    if not restrictionAllows("InChatMessagingLockdown") then return end
    local home = group.senderHome(channel)
    if text then pcall(C_ChatInfo.SendChatMessage, message, text) end
    local delivery = { route = channel, home = home, native = text == "RAID_WARNING" or nil }
    local result
    if banner then
        local overlapsDone = text == banner and (message == finishMessage or message == doneText())
        local audience = banner == "INSTANCE_CHAT" and knownInstance or group.senderHome(banner)
        local id = newMarkerID(GetTime(), banner, overlapsDone and "cd" or "dd", audience)
        local payload = "D3:" .. id
        local sent
        sent, result = sendMarker(banner, payload)
        if sent then
            recordMarker(delivery, banner, id, audience, text)
        elseif result == 3 or result == 8 then
            local roster = rosterFingerprint(banner)
            if roster then
                pendingRetry = { delivery = delivery, route = banner, id = id, payload = payload, roster = roster,
                    audience = channelGroup(banner), text = text }
                delivery.retry, delivery.retryOnly = true, not text or nil
            end
        end
    end
    if text or delivery.marker or delivery.retry then return delivery, result end
    return nil, result
end

local function retryHold(delivery, active)
    delivery.retry = nil
    local retry = pendingRetry
    if not retry or retry.delivery ~= delivery then return end
    pendingRetry = nil
    if not active or not HoldThePullDB.sendBanner or not restrictionAllows("InChatMessagingLockdown")
        or not sameRetryAudience(retry) then return end
    if sendMarker(retry.route, retry.payload) then
        recordMarker(delivery, retry.route, retry.id, retry.audience, retry.text)
        return true
    end
end

local function pairedMarkerRoute(delivery, channel)
    if not delivery.marker or (not delivery.interrupted and not HoldThePullDB.sendBanner) then return false end
    local route = delivery.markerRoute or delivery.route
    if route ~= "INSTANCE_CHAT" then
        if route == channel and group.homeRosterRoute() == route then return route end
        return false
    end
    local member = group.instanceMembership()
    if member == nil or instanceJoinPending then return end
    if not member then return false end
    if knownInstance and delivery.markerInstance then
        if delivery.markerInstance == knownInstance then return route end
        return false
    end
    -- A reload can lack a join event. Use the original roster until an instance change is observed.
    local needsRoster = not delivery.markerInstance and delivery.markerGeneration == instanceGeneration
        or (delivery.markerRestored and not knownInstance and instanceGeneration == 0)
    if needsRoster and delivery.markerRoster then
        local roster = rosterFingerprint(route)
        if not roster then return end
        if roster == delivery.markerRoster then return route end
        return false
    end
    if delivery.markerInstance and not knownInstance and instanceGeneration == 0 then return end
    return false
end

local function finishSeparateBanner(delivery, recheck)
    if not delivery.markerRoute or not restrictionAllows("InChatMessagingLockdown") then return end
    local route = pairedMarkerRoute(delivery)
    if route then
        local payload = (delivery.interrupted and "I1:" or "F1:") .. delivery.marker
        return sendMarker(route, payload, recheck, delivery.tracked)
    end
    if route == false then return false, false end
end

local function clearInterrupted(delivery, channel)
    local markerRoute = pairedMarkerRoute(delivery, channel)
    if not markerRoute and delivery.marker and not delivery.markerRoute
        and delivery.home and delivery.home == group.senderHome(channel) then
        markerRoute = channel
    end
    if markerRoute then
        return sendMarker(markerRoute, "I1:" .. delivery.marker)
    end
    if delivery.route == "INSTANCE_CHAT" and markerRoute == false then return false, false end
end

local function done(delivery, channel, recheck, interruptChat)
    if (channel == "INSTANCE_CHAT") ~= (delivery.route == "INSTANCE_CHAT") then return end
    if delivery.interrupted and interruptChat and C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        fightAlert(channel)
    end
    if not restrictionAllows("InChatMessagingLockdown") then return end
    if delivery.interrupted then
        if delivery.markerRoute or not delivery.marker then return true end
        return clearInterrupted(delivery, channel)
    end
    local target = group.textEnabled(channel) and channel
        or (delivery.route == channel and delivery.native and warningAllowed(channel) and "RAID_WARNING")
    -- A paired banner must not consume a pending native Done while officer status is unavailable.
    if delivery.native and not target then return end
    local marker = delivery.marker
    local needsMarker = not target or (target == channel and marker and holdHasFinishText(marker))
    local markerRoute = needsMarker and not delivery.markerRoute and pairedMarkerRoute(delivery, channel)
    if target then
        if recheck and not recheck(delivery.tracked) then return false, "stale" end
        pcall(C_ChatInfo.SendChatMessage, doneText(), target)
        if markerRoute then sendMarker(markerRoute, "C1:" .. marker, recheck, delivery.tracked) end
        return true
    end
    if markerRoute then return sendMarker(markerRoute, "F1:" .. marker, recheck, delivery.tracked) end
    if delivery.route == "INSTANCE_CHAT" and markerRoute == false then return false, false end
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
    local history = channelHistory(route)
    local recent = history[sender] or { ids = {} }
    recent.expires = now + peerBannerGap
    recent.ids[id] = { expires = recent.expires, home = home, route = route }
    history[sender] = recent
    return recent
end

local function finishPeerHold(route, sender, receivedRoute)
    local entry = holds[route][sender]
    rememberPeerHold(sender, entry.id, entry.home, receivedRoute or route, GetTime())
    holds[route][sender] = nil
end

local function matchesHold(entry, id, route)
    return entry and entry.id == id and (not entry.home or entry.home == channelGroup(route))
end

local function stillRecent(record, now, route)
    return record and now < record.expires and (not record.restored or (savedPeers and savedPeers.route == route))
end

local function showPeerHold(route, sender, id, isBreakID, message)
    local now = GetTime()
    local history = channelHistory(route)
    local audience = channelGroup(route)
    local recent = history[sender]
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
    if not shown then
        -- Combat can hide the next break. Its sender's previous Done is already stale.
        if isBreakID and previous then finishPeerHold(route, sender) end
        return
    end
    for key, prior in pairs(history) do
        if now >= prior.expires then history[key] = nil end
    end
    recent = rememberPeerHold(sender, id, audience, route, now)
    recent.ready = recent.ids[id]
    if previous and not previous.clearOnly then
        recent.ids[previous.id] = { expires = recent.expires, home = previous.home, route = route,
            restored = previous.home and previous.home ~= audience }
    end
    holds[route][sender] = { id = id, home = audience, banner = banner }
end

local function matchPacket(version, kind, id, route, sender)
    if not id then return end
    local entry = holds[route][sender]
    if version then
        if entry and not entry.clearOnly and entry.id == id then return end
        local recent = channelHistory(route)[sender]
        if not recent or not stillRecent(recent.ids[id], GetTime(), route) then return route end
    elseif matchesHold(entry, id, route) and (kind == "I" or not entry.clearOnly) then
        return route
    elseif kind == "I" and route ~= "INSTANCE_CHAT" then
        local other = route == "PARTY" and "RAID" or "PARTY"
        entry = holds[other][sender]
        if matchesHold(entry, id, other) and entry.home and entry.banner then return other end
    end
end

local function receive(tag, payload, channel, sender)
    if isSecret(tag) or tag ~= prefix or isSecret(channel) or not holds[channel] or isSecret(payload)
        or type(payload) ~= "string" or #payload > 40 then return end
    local version, id = payload:match("^D(3):(%x+)$")
    if not version then
        -- Older senders append seconds. Validate the field and discard it.
        local digits
        version, id, digits = payload:match("^D([23]):(%x+):(%d%d?%d?%d?)$")
        if digits and tonumber(digits) > 3600 then return end
    end
    local kind
    if not version then kind, id = payload:match("^([FCI])1:(%x+)$") end
    id = id and #id <= 32 and id:lower()
    local pending = channel ~= "INSTANCE_CHAT" and savedPeers and savedPeers.peers
    if not id and not pending then return end
    local canonical = group.senderKey(sender)
    if not canonical then return end
    local route = matchPacket(version, kind, id, channel, canonical)
    if not pending and not route then return end
    if not pending and version and not recipientBannersEnabled() then return end
    local fullName, unit = group.rosterMember(canonical, channel)
    if not fullName then return end
    if pending then
        matchSavedPeers(channel, recipientBannersEnabled(), peerRoster(channel))
        route = matchPacket(version, kind, id, channel, canonical)
        if not route then return end
    end

    if version then
        if pending and not recipientBannersEnabled() then return end
        local origin = version == "3" and markerOrigin(id)
        local audience = channelGroup(channel)
        if origin and audience and origin ~= channelOrigin(channel, audience) then return end
        local name = group.displayName(unit, fullName) or strings.enUS.fallbackPlayer
        -- newMarkerID writes a home tag or a decimal time followed by 14 hex digits.
        -- Keep opaque legacy IDs on their original per-sender interval.
        local isBreakID = origin or (version == "3" and id:sub(1, -15):match("^[cd]d%d+$"))
        showPeerHold(channel, canonical, id, isBreakID, strings.warningMessage(name))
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
    local activeHome = next(holds.PARTY) or next(holds.RAID)
    local activeInstance = next(holds.INSTANCE_CHAT)
    local route = (knownHome or savedPeers or activeHome) and group.homeRosterRoute()
    if savedPeers and route and route ~= savedPeers.route then savedPeers = nil end
    if route == "LOCAL" then knownHome = nil end
    local pending = savedPeers and savedPeers.peers
    if not activeInstance and not pending and not activeHome then return end
    local enabled = recipientBannersEnabled()
    local members = (activeHome or pending) and enabled ~= false and holds[route] and peerRoster(route)
    local instance = activeInstance and group.instanceMembership()
    local instanceMembers = instance and enabled ~= false and peerRoster("INSTANCE_CHAT")
    if pending then matchSavedPeers(route, enabled, members) end
    for channel, entries in pairs(holds) do
        local instanceChannel = channel == "INSTANCE_CHAT"
        local converted = not instanceChannel and route and route ~= channel
        local roster = members
        if instanceChannel then roster = instanceMembers end
        local audience = channelGroup(channel)
        for sender, entry in pairs(entries) do
            -- An ambiguous or self name is false. Only a missing name in a fully readable roster proves departure.
            local member = roster and roster.visible and roster.visible[sender]
            local keepBanner = converted and holds[route] and entry.banner and entry.home == knownHome and knownHome
            if enabled == false or (converted and not keepBanner) or (roster and roster.complete and member == nil)
                or (instanceChannel and instance == false and not instanceJoinPending)
                or (entry.home and audience and entry.home ~= audience) then
                entries[sender] = nil
            elseif converted then
                -- A live native slot can still be cleared after conversion. Done stays on its original route.
                entry.clearOnly, entry.showAfterCombat = true, nil
            elseif entry.showAfterCombat and enabled and member and (not entry.home or entry.home == audience)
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
    holds.PARTY, holds.RAID = {}, {}
    savedPeers = nil
end

local function observeInstance(event, id, member)
    if member ~= nil then
        if instanceMember and not member then instanceGeneration = instanceGeneration + 1 end
        instanceMember = member
    end
    if event == "GROUP_LEFT" then
        if not group.validHomeID(id) or (knownInstance and knownInstance ~= id) then return end
        knownInstance, instanceJoinPending = nil, nil
        holds.INSTANCE_CHAT = {}
        instanceGeneration = instanceGeneration + 1
    elseif event and group.validHomeID(id) then
        if knownInstance and knownInstance ~= id then holds.INSTANCE_CHAT = {} end
        if knownInstance ~= id then instanceGeneration = instanceGeneration + 1 end
        knownInstance, instanceJoinPending = id, member ~= true
    elseif member == true then
        instanceJoinPending = nil
    elseif member == false and not instanceJoinPending then
        knownInstance = nil
        if next(holds.INSTANCE_CHAT) then holds.INSTANCE_CHAT = {} end
    end
end

local function restoreEntry(entry)
    local saved = HoldThePullDB.peerHolds
    HoldThePullDB.peerHolds = nil
    if not isSecret(entry.reload) and entry.reload == true and not isSecret(saved) and type(saved) == "table"
        and group.validHomeID(saved.home) and not isSecret(saved.route)
        and (saved.route == "PARTY" or saved.route == "RAID")
        and not isSecret(saved.peers) and type(saved.peers) == "table" then
        savedPeers = saved
    end
    for _, home in ipairs(entry.homes) do
        if savedPeers and home.route and home.route ~= savedPeers.route then savedPeers = nil end
        observeHome(home.event, home.category, home.id)
    end
    for _, instance in ipairs(entry.instances) do
        observeInstance(instance.event, instance.id, instance.member)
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
    elseif event == "GROUP_JOINED" or event == "GROUP_FORMED" or event == "GROUP_LEFT" then
        local category, id = ...
        if event == "GROUP_LEFT" and fight.channel and not isSecret(category)
            and (fight.channel == "INSTANCE_CHAT") == (category == LE_PARTY_CATEGORY_INSTANCE) then
            fight.channel = nil
        end
        if not isSecret(category) and category == LE_PARTY_CATEGORY_INSTANCE then
            observeInstance(event, id, group.instanceMembership())
        else
            observeHome(event, ...)
        end
        if pendingRetry and event == "GROUP_LEFT" and not isSecret(category)
            and ((pendingRetry.route == "INSTANCE_CHAT" and category == LE_PARTY_CATEGORY_INSTANCE)
                or (pendingRetry.route ~= "INSTANCE_CHAT" and category == _G.LE_PARTY_CATEGORY_HOME)) then
            pendingRetry = nil
        end
    elseif event == "PLAYER_LEAVING_WORLD" or event == "LOADING_SCREEN_ENABLED" then
        pendingRetry = nil
        return false
    elseif event ~= "PLAYER_ENTERING_WORLD" and event ~= "PLAYER_REGEN_ENABLED" and event ~= "GROUP_ROSTER_UPDATE"
        and event ~= "LOADING_SCREEN_DISABLED" then
        return false
    else
        observeInstance(nil, nil, group.instanceMembership())
    end
    if pendingRetry and not sameRetryAudience(pendingRetry) then pendingRetry = nil end
    refreshRecipients()
    return false
end

addon.comms = { hold = hold, retryHold = retryHold, done = done,
    manaPress = manaPress, beginFight = beginFight, afterCombat = afterCombat,
    finishSeparateBanner = finishSeparateBanner,
    registerEvents = registerEvents, onEvent = onEvent, validId = validId, save = save,
    restoreEntry = restoreEntry }
