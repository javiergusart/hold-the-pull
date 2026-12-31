local _, addon = ...
local isSecret, strings, group = addon.isSecret, addon.strings, addon.channels
local groupRoutes, otherHomeRoute = group.routes, { PARTY = "RAID", RAID = "PARTY" }
local finishMessage = strings.enUS.finishMessage

local prefix = "HoldPull"
local peerBannerGap = 10
local maxRecentPeerHolds = 16
local maxUntimedIDs = 4
local maxLegacyIDs = 256
local legacyDelayWindow = 60
local prefixRegistered, bannerErrorShown
local sequence = 0
local holds = { PARTY = {}, RAID = {}, INSTANCE_CHAT = {} }
local recentPeerHolds, recentInstanceHolds = {}, {}
local latestBreaks = {}
local recipient
local knownHome, knownInstance, savedPeers, savedInstance
local instanceJoinPending, instanceMember
local instanceGeneration = 0
local pendingRetry, sendBlocked
local originHome, originFingerprint

-- Older senders start their hex IDs with decimal time. They treat this prefix as part of the ID.
local function holdHasFinishText(id)
    return id:sub(1, 2):lower() == "cd"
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

-- A reload may not repeat the join, so an unknown group can't rule out a match.
local function maybeSameGroup(home, channel)
    local current = channelGroup(channel)
    return not home or not current or home == current
end

local function savedGroup(channel)
    if channel == "INSTANCE_CHAT" then return savedInstance end
    return savedPeers
end

local function channelHistory(channel)
    return channel == "INSTANCE_CHAT" and recentInstanceHolds or recentPeerHolds
end

local function channelOrigin(channel, id)
    return homeOrigin(channel == "INSTANCE_CHAT" and ("instance\0" .. id) or id)
end

local function markerOrigin(id)
    if #id == 32 and id:match("^[cd][dD]e") then return id:sub(4, 15) end
end

local function newMarkerID(channel, flags, audience)
    -- Capital D marks server seconds. Older clients lowercase the ID before reading the group tag.
    sequence = math.max(math.floor(GetServerTime()) * 4096, sequence + 1)
    local seconds, counter = math.floor(sequence / 4096), sequence % 4096
    local random = math.random(0, 0xffffff)
    local origin = audience and channelOrigin(channel, audience)
    if origin then
        return ("%se%s%08x%06x%03x"):format(flags, origin, seconds, random, counter)
    end
    return ("%s%d%06x%08x"):format(flags, seconds, random, counter)
end

local function sentAt(id)
    local clock = markerOrigin(id) and tonumber(id:sub(16, 23), 16)
        or tonumber(id:sub(1, -15):match("^[cd]?[dD]?(%d+)$"))
    return clock and clock + tonumber(id:sub(-3), 16) / 4096
end

local function isNewer(id, last)
    local other = last.id
    local at, before = sentAt(id), sentAt(other)
    if not at or not before then return end
    if id:sub(2, 2) == "D" then
        -- Server time also shows whether this break began after we heard a 1.2.2 one.
        if other:sub(2, 2) ~= "D" then before = last.at end
        if at ~= before then return at > before end
        return
    end
    -- After a downgrade the first unseen legacy packet can be Done if we missed its Hold.
    if other:sub(2, 2) == "D" or at >= before then return true end
    -- The counter orders breaks within a millisecond but adds no elapsed time.
    at, before = math.floor(at), math.floor(before)
    local elapsed = GetServerTime() - last.at
    if at <= elapsed * 1000 then return true end -- The computer had time to restart.
    -- Within a minute, favor a late packet over a second computer.
    if (before - at) / 1000 + elapsed <= legacyDelayWindow then return false end
end

local function chatAllowed()
    local ok, restricted = pcall(C_ChatInfo.InChatMessagingLockdown)
    if not ok or isSecret(restricted) then return end
    if restricted ~= false then return false, restricted == true end
    local chat = Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat
    if not chat then return end
    local read, state = pcall(C_RestrictedActions.GetAddOnRestrictionState, chat)
    if read and not isSecret(state) then return state == 0, state == 1 or state == 2 end
end

local manaSent, ownManaShown, pendingMana, savedBlockedMana

local function manaTextEnabled(channel, zone)
    return addon.profile.announceOutOfMana and group.breaksEnabled(zone) and group.chatRoute(channel)
end

local function markerAvailable(channel)
    return prefixRegistered and groupRoutes[channel]
end

local function blockedMana()
    local pending, character = pendingMana, addon.character
    if not pending or pending.delivery ~= "blocked" or not character.enabled
        or character.watchedSpell ~= pending.choice then return end
    if (pending.text and manaTextEnabled(pending.channel, pending.zone))
        or (pending.route and markerAvailable(pending.route)
            and addon.banner.enabled("share", "Mana", pending.zone)) then return true end
end

local function cancelPendingMana(notify)
    if notify and blockedMana() then strings.blockedMessage("Mana") end
    pendingMana = nil
end

local function cancelManaChat()
    if not pendingMana then return end
    pendingMana.text = false
    if not pendingMana.route then pendingMana = nil end
end

local function rearmMana(notify)
    cancelPendingMana(notify)
    manaSent, ownManaShown = nil, nil
end

local function profileChanged(resetMana)
    pendingRetry = nil
    savedBlockedMana = nil
    HoldThePullDB.blockedMana = nil
    if resetMana then
        HoldThePullDB.manaSent, HoldThePullDB.ownManaShown = nil, nil
        rearmMana(false)
    else
        cancelPendingMana(false)
    end
end

local function sendMarker(channel, payload, recheck)
    local kind = payload:sub(1, 1)
    local finish = kind == "F" or kind == "I"
    local allowed, blocked = chatAllowed()
    if allowed and not markerAvailable(channel) then allowed = false end
    if sendBlocked or not allowed then
        blocked = sendBlocked or blocked
        if finish and (sendBlocked or allowed == false) then return false, false, blocked end
        return nil, nil, blocked
    end
    if recheck and not recheck() then return false, "stale" end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, prefix, payload, channel)
    if not ok or isSecret(result) or type(result) ~= "number" then return false, false end
    -- A lock can start during the send. Done and Interrupted expire with the meal.
    if result == Enum.SendAddonMessageResult.AddOnMessageLockdown then
        sendBlocked = true
        if finish then return false, result, true end
        return nil, nil, true
    end
    -- For a Hold, Success lets the addon pair the marker with Done.
    return result == Enum.SendAddonMessageResult.Success, result
end

local function throttled(result)
    local results = Enum.SendAddonMessageResult
    return result == results.AddonMessageThrottle or result == results.ChannelThrottle
end

local function peerRoster(route)
    local viewer = group.unitFullName("player")
    if viewer then
        recipient = recipient or viewer
        return group.observeRoster(route, nil, viewer)
    end
end

local function rosterFingerprint(route)
    local members = peerRoster(route)
    if not members or not members.complete then return end
    members[#members + 1] = members.viewer
    table.sort(members)
    return fingerprint(table.concat(members, "\0"))
end

-- Everyone else in the group, hashed. Nil while any name is hidden.
local function groupMembers(route)
    local members = peerRoster(route)
    if not members or not members.complete then return end
    local hashed = {}
    for _, name in ipairs(members) do
        if name ~= members.viewer then hashed[fingerprint(name)] = true end
    end
    return hashed, members
end

local function manaAudience(channel)
    return channelGroup(channel) or rosterFingerprint(channel)
end

local function sendMana(pending)
    if UnitIsDeadOrGhost("player") then return end
    local channel, zone = group.route(), group.zone()
    if not channel or channel == "LOCAL" then return end
    local text = manaTextEnabled(channel, zone)
    local own = not pending and not ownManaShown and addon.banner.enabled("own", "Mana", zone)
    local route = addon.banner.enabled("share", "Mana", zone) and group.bannerRoute()
    if route and not markerAvailable(route) then route = nil end
    local spell = addon.power.shortSpell()
    if not spell then return end
    if pending then
        -- Keep the private notice, but never retry without knowing the original group.
        if not pending.audience then return end
        if channel ~= pending.channel or spell ~= pending.spell or manaAudience(channel) ~= pending.audience then
            return
        end
        if spell == true and not addon.spellBook.lowMana() then return end
        text = text and pending.text
        if not pending.bannerAudience or route ~= pending.route or manaAudience(route) ~= pending.bannerAudience then
            route = nil
        end
    end
    if own then
        addon.banner.show("Mana", "player")
        ownManaShown, manaSent = true, true
    end
    if not text and not route then return end
    local delivery = pending and pending.delivery
    local allowed, blocked = chatAllowed()
    if allowed then
        if text then
            if pcall(C_ChatInfo.SendChatMessage, addon.profile.outOfManaMessage, channel) then
                manaSent, delivery = true, "sent"
            end
            text = false
        end
        if route then
            local id = newMarkerID(route, "dD", channelGroup(route))
            local sent, result, restricted = sendMarker(route, "M1:" .. id)
            if sent then
                manaSent, delivery = true, "sent"
            elseif delivery ~= "sent" and throttled(result) then
                manaSent = nil -- Let the next failed cast try the group again.
            end
            blocked = restricted
            if sent ~= nil then route = nil end
        end
    end
    if text or route then
        if blocked and not delivery then delivery = "blocked" end
        local audience = manaAudience(channel)
        if not audience and delivery ~= "blocked" then return delivery == "sent" end
        local bannerAudience = route and audience
        if route and route ~= channel then bannerAudience = manaAudience(route) end
        pendingMana = { channel = channel, audience = audience, spell = spell,
            zone = zone, choice = addon.character.watchedSpell, delivery = delivery,
            text = text, route = route, bannerAudience = bannerAudience }
    end
    return delivery == "sent"
end

local function manaPress()
    if not pendingMana and not manaSent then sendMana() end
end

local function chatChanged()
    if not chatAllowed() then return end
    sendBlocked = nil
    if pendingMana then
        local pending, missed = pendingMana, blockedMana()
        pendingMana = nil
        local sent = sendMana(pending)
        if missed and not sent and not pendingMana then strings.blockedMessage("Mana") end
    end
end

local function holdOutputs(channel, markerAttempted, zone)
    local text = addon.profile.meals and group.breaksEnabled(zone) and group.chatRoute(channel) and channel
    local banner = addon.banner.enabled("share", "Hold", zone)
        and not markerAttempted and group.bannerRoute()
    return text, banner
end

local function holdBlocked(owner)
    local blocked = owner.blockedHold
    if not blocked then return end
    local zone = owner.zone
    local text = blocked.text and addon.profile.meals and group.breaksEnabled(zone) and group.chatRoute(blocked.text)
    return addon.character.enabled and (text or (blocked.banner and addon.banner.enabled("share", "Hold", zone)))
end

local function dropHold(owner)
    local blocked = holdBlocked(owner)
    owner.blockedHold = nil
    if blocked then strings.blockedMessage("Hold") end
end

local function sameRetryAudience(retry)
    return group.bannerRoute() == retry.route and channelGroup(retry.route) == retry.audience
        and rosterFingerprint(retry.route) == retry.roster
end

-- Compare the delivery so an old break can't cancel a newer break's retry.
local function dropRetry(delivery)
    if pendingRetry and pendingRetry.delivery == delivery then pendingRetry = nil end
end

local function recordMarker(delivery, route, id, audience)
    delivery.marker = id
    if route ~= delivery.route then delivery.markerRoute = route end
    if route == "INSTANCE_CHAT" then
        delivery.markerInstance = audience
        delivery.markerRoster = rosterFingerprint(route)
        if not audience then delivery.markerGeneration = instanceGeneration end
    end
end

local function hold(channel, markerAttempted)
    local zone = group.zone()
    local text, banner = holdOutputs(channel, markerAttempted, zone)
    if not channel then return end
    if not prefixRegistered then banner = nil end
    local track = addon.banner.enabled("own", "Done", zone) or addon.banner.enabled("own", "Interrupted", zone)
        or addon.banner.enabled("share", "Done", zone) or addon.banner.enabled("share", "Interrupted", zone)
    if not text and not banner and not track then return end
    local allowed, blocked = chatAllowed()
    if not allowed then
        return nil, nil, blocked and { text = text, banner = banner }
    end
    local home = group.senderHome(channel)
    local message
    if text then
        message = strings.chatHold()
        pcall(C_ChatInfo.SendChatMessage, message, text)
    end
    local delivery = { route = channel, home = home, bannerOnly = not text or nil }
    local result
    if banner then
        local overlapsDone = text == banner and (message == finishMessage or message == addon.profile.doneMessage)
        local audience = banner == "INSTANCE_CHAT" and knownInstance or group.senderHome(banner)
        local id = newMarkerID(banner, overlapsDone and "cD" or "dD", audience)
        -- 1.2.2 requires a seconds field. Zero means no countdown.
        local payload = "D3:" .. id .. ":0"
        local sent
        sent, result, blocked = sendMarker(banner, payload)
        if sent then
            recordMarker(delivery, banner, id, audience)
        elseif sent == nil or throttled(result) then
            local roster = rosterFingerprint(banner)
            if roster then
                pendingRetry = { delivery = delivery, route = banner, id = id, payload = payload, roster = roster,
                    audience = channelGroup(banner) }
                if sent == nil then
                    delivery.waitForChat = true
                else
                    delivery.retry, delivery.retryOnly = true, not (text or track) or nil
                end
            end
        end
    end
    local missed = blocked and not text and { banner = banner }
    if text or delivery.marker or delivery.retry or delivery.waitForChat or track then
        return delivery, result, missed
    end
    return nil, result, missed
end

local function retryHold(owner, delivery, active)
    delivery.retry = nil
    local retry = pendingRetry
    if not retry or retry.delivery ~= delivery then return end
    if delivery.waitForChat and not chatAllowed() then return end
    pendingRetry = nil
    if not active or not addon.banner.enabled("share", "Hold", group.zone()) then return end
    local allowed, blocked = chatAllowed()
    if not sameRetryAudience(retry) then return end
    local sent, _
    if allowed then sent, _, blocked = sendMarker(retry.route, retry.payload) end
    if blocked and delivery.bannerOnly then owner.blockedHold = { banner = retry.route } end
    if (allowed and sent == nil) or (not allowed and blocked) then
        pendingRetry, delivery.waitForChat = retry, true
    elseif sent then
        owner.blockedHold = nil
        delivery.waitForChat = nil
        recordMarker(delivery, retry.route, retry.id, retry.audience)
        return true
    end
end

local function pairedMarkerRoute(delivery)
    local route = delivery.markerRoute or delivery.route
    if not delivery.marker or route ~= "INSTANCE_CHAT" then return false end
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

local function sharesFinish(delivery)
    if delivery.skipSharedDone then return false end
    local kind = delivery.interrupted and "Interrupted" or "Done"
    return addon.banner.enabled("share", kind, group.zone())
end

local function finishText(delivery, channel, interruptChat)
    local text = not delivery.bannerOnly and group.breaksEnabled(group.zone()) and group.chatRoute(channel)
    return text and (interruptChat or (not delivery.interrupted and addon.profile.ready)), text
end

local function finishRoute(delivery, channel)
    if not delivery.marker then return group.bannerRoute() end
    -- Runtime has matched this break to the current regular group, which can switch between party and raid.
    if delivery.route ~= "INSTANCE_CHAT" then return group.homeRosterRoute() == channel and channel end
    return pairedMarkerRoute(delivery)
end

local function finishLocked(delivery, channel, interruptChat)
    local allowed, blocked = chatAllowed()
    if delivery == nil then return blocked == true end
    if not blocked or delivery.finishSent then return allowed == false end
    local home = channel and (channel == "INSTANCE_CHAT") == (delivery.route == "INSTANCE_CHAT")
    local text = home and finishText(delivery, channel, interruptChat)
    local banner = sharesFinish(delivery) and (delivery.markerRoute and delivery.marker and pairedMarkerRoute(delivery)
        or (home and not delivery.markerRoute and finishRoute(delivery, channel)))
    if text or (banner and markerAvailable(banner)) then
        strings.blockedMessage(delivery.interrupted and "Interrupted" or "Done")
    end
    return true
end

local function finishSeparateBanner(delivery, recheck)
    if not sharesFinish(delivery) then return false, false end
    local allowed, blocked = chatAllowed()
    if blocked then return false, false, true end
    if not allowed then return end
    local route = pairedMarkerRoute(delivery)
    if route then
        local payload = (delivery.interrupted and "I1:" or "F1:") .. delivery.marker
        return sendMarker(route, payload, recheck)
    end
    if route == false then return false, false end
end

local function done(delivery, channel, recheck, interruptChat)
    if (channel == "INSTANCE_CHAT") ~= (delivery.route == "INSTANCE_CHAT") then return end
    local allowed, blocked = chatAllowed()
    if blocked then return false, false, true end
    if not allowed then return end
    local sendText, text = finishText(delivery, channel, interruptChat)
    if sendText then
        if recheck and not recheck() then return false, "stale" end
        local message = delivery.interrupted and addon.profile.interruptedMessage or addon.profile.doneMessage
        pcall(C_ChatInfo.SendChatMessage, message, channel)
        delivery.bannerOnly, delivery.finishSent = true, true
    end
    if delivery.markerRoute or not sharesFinish(delivery) then
        if delivery.interrupted or delivery.bannerOnly or not addon.profile.ready then return true end
        return
    end

    local kind = delivery.interrupted and "I" or "F"
    local route = finishRoute(delivery, channel)
    if delivery.marker then
        if route then return sendMarker(route, kind .. "1:" .. delivery.marker, recheck) end
        if route == false and (delivery.route == "INSTANCE_CHAT" or text) then return false, false end
    else
        -- The player can share a finish without sharing the start of the break.
        if not route or not prefixRegistered then return true end
        local id = newMarkerID(route, "dD", channelGroup(route))
        return sendMarker(route, kind .. "2:" .. id, recheck)
    end
end

local function recipientBannersEnabled()
    if not addon.character.enabled then return false end
    local zone, readable = group.zone()
    if readable then return group.bannersEnabled(zone) == true end
end

-- SavedVariables are account-wide. Bind receipts to the viewer without storing names.
local function peerKey(home, viewer, sender)
    return fingerprint(home .. "\0" .. viewer .. "\0" .. sender)
end

-- Move live replay deadlines to server time for the save, then back to the new UI clock.
local function moveDeadline(at, from, to)
    if type(at) == "number" and at > from and at <= from + peerBannerGap then
        return to + (at - from)
    end
end

local function restorePeerHistory(recent, home, route, from, to)
    if type(recent) ~= "table" or type(recent.ids) ~= "table" then return end
    local expires = moveDeadline(recent.expires, from, to)
    if not expires then return end
    local function record(at)
        local untilTime = moveDeadline(at, from, to)
        if untilTime then return { expires = untilTime, home = home, route = route, restored = true } end
    end
    local history = { expires = expires, ready = record(recent.holdReadyAt), ids = {}, shown = {} }
    for _, at in ipairs(type(recent.shown) == "table" and recent.shown or {}) do
        if #history.shown == maxRecentPeerHolds then break end
        history.shown[#history.shown + 1] = moveDeadline(at, from, to)
    end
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
    if type(savedAt) == "number" and type(serverAt) == "number" then
        local elapsed = now - savedAt
        -- On the same client clock, a UI reload can cross a whole-second server tick in a fraction of a second.
        if elapsed >= 0 and math.abs(elapsed - (serverNow - serverAt)) < 1 then return serverAt + elapsed end
    end
    return serverNow
end

local function dropSaved(saved)
    if saved == savedInstance then savedInstance = nil else savedPeers = nil end
end

local function matchSavedPeers(saved, route, enabled, members)
    if enabled == false or (route and route ~= saved.route) then return dropSaved(saved) end
    if route ~= saved.route or not members then return end
    local now = GetTime()
    local serverNow = peerServerTime(saved, now)
    local history = channelHistory(route)
    for _, sender in ipairs(members) do
        local key = peerKey(saved.scope, members.viewer, sender)
        local entry = saved.peers[key]
        if type(entry) == "table" and (entry.id == nil or validId(entry.id)) then
            if entry.id then
                holds[route][sender] = { id = entry.id, home = saved.home, key = key,
                    showAfterCombat = entry.showAfterCombat == true }
            end
            history[sender] = restorePeerHistory(entry.recent, saved.home, route, serverNow, now)
            saved.matched = true
        end
        saved.peers[key] = nil
    end
    if not next(saved.peers) or members.complete then saved.peers = nil end
end

local function rememberPeerHold(sender, id, home, route, now)
    local history = channelHistory(route)
    for key, prior in pairs(history) do
        if now >= prior.expires then history[key] = nil end
    end
    local recent = history[sender] or { ids = {}, shown = {} }
    recent.expires = now + peerBannerGap
    recent.ids[id] = { expires = recent.expires, home = home, route = route }
    history[sender] = recent
    return recent
end

-- A Hold and its finish share an ID, so counting IDs alone would miss half the banners.
local function bannersFull(recent, now)
    local shown = recent.shown
    while shown[1] and now >= shown[1] do table.remove(shown, 1) end
    return #shown >= maxRecentPeerHolds
end

local function showFromPeer(recent, kind, unit, fullName, dismissible)
    local now = GetTime()
    if bannersFull(recent, now) then return end
    recent.shown[#recent.shown + 1] = now + peerBannerGap
    return addon.banner.show(kind, unit, fullName, dismissible)
end

local function breakKey(route, sender)
    recipient = recipient or group.unitFullName("player")
    if not recipient then return end
    local scope, viewer = route == "INSTANCE_CHAT" and "instance" or "home", recipient:lower()
    local key = peerKey(scope, viewer, sender)
    if not latestBreaks[key] and recipient ~= viewer then
        -- Earlier 1.3.0 builds hashed the viewer's name with its capitals. Move their record to the new key.
        local earlier = peerKey(scope, recipient, sender)
        latestBreaks[key], latestBreaks[earlier] = latestBreaks[earlier], nil
    end
    return key
end

-- The latest break and the one it replaced must survive, or a repeated Done could end a newer Hold.
local function trimLegacy(legacy, limit, latest, previous)
    local count = (legacy[latest] ~= nil and 1 or 0) + (legacy[previous] ~= nil and 1 or 0)
    for id in pairs(legacy) do
        if id ~= latest and id ~= previous then
            count = count + 1
            if count > limit then legacy[id] = nil end
        end
    end
end

local function rememberLegacy(legacy, id, latest, previous)
    if legacy[id] == nil then trimLegacy(legacy, maxLegacyIDs - 1, latest, previous) end
    legacy[id] = true
end

local function rememberBreak(route, sender, id, open)
    local key = breakKey(route, sender)
    if not key then
        -- We can't read our own name, but the ID and channel still find a break that ended.
        if not open then
            for _, last in pairs(latestBreaks) do
                if last.id == id and (route == "INSTANCE_CHAT") == (last.instance == true) then last.open = nil end
            end
        end
        return
    end
    local last = latestBreaks[key]
    local known = last and last.id == id
    local previous = last and last.id
    if known then previous = last.previous end
    local legacy = last and last.legacy
    if id:sub(2, 2) ~= "D" and sentAt(id) then
        legacy = legacy or {}
        if last and last.id:sub(2, 2) == "D" then rememberLegacy(legacy, last.id) end
        rememberLegacy(legacy, id, id, previous)
    end
    latestBreaks[key] = { id = id, previous = previous, at = known and last.at or GetServerTime(), open = open,
        home = open and channelGroup(route), legacy = legacy, instance = route == "INSTANCE_CHAT" or nil }
end

local function openHold(route, sender)
    if route == "INSTANCE_CHAT" or holds[route][sender] then return holds[route][sender], route end
    local other = otherHomeRoute[route]
    return holds[other][sender], other
end

local function isNewBreak(route, sender, id, kind)
    local entry = openHold(route, sender)
    local last = latestBreaks[breakKey(route, sender)]
    if not last then return true end
    -- A reload or a hidden zone can discard the banner while its Done is still due.
    local pending = last.open and maybeSameGroup(last.home, route)
    if last.id == id then return kind == "F" and pending and not entry end
    if last.legacy and last.legacy[id] ~= nil then return false end
    local newer = isNewer(id, last)
    if newer or (newer == nil and not (kind and (entry or pending))) then return true end
    if last.legacy and recipientBannersEnabled() ~= false and group.rosterMember(sender, route) then
        rememberLegacy(last.legacy, id, last.id, last.previous)
    end
    return false
end

-- A tagged ID already names its group. An untagged one can't follow us into another group.
-- A reload can lose the instance's name, so leaving one ends its tagged breaks too.
-- A Hold can arrive before the join it belongs to, so keep the ones tagged for the new instance.
local function forgetHolds(route, kept)
    local entries = holds[route]
    for sender, entry in pairs(entries) do
        local origin = markerOrigin(entry.id)
        if not kept or origin ~= kept then
            addon.banner.hide(entry.banner)
            if route == "INSTANCE_CHAT" or not origin then rememberBreak(route, sender, entry.id) end
            entries[sender] = nil
        end
    end
end

local function finishPeerHold(route, sender, receivedRoute)
    local entry = holds[route][sender]
    rememberBreak(route, sender, entry.id)
    holds[route][sender] = nil
    return rememberPeerHold(sender, entry.id, entry.home, receivedRoute or route, GetTime())
end

local function clearConvertedHold(route, sender)
    if route == "INSTANCE_CHAT" then return end
    local other = holds[otherHomeRoute[route]]
    local entry = other[sender]
    if entry then
        addon.banner.hide(entry.banner)
        other[sender] = nil
    end
end

local function matchesHold(entry, id, route)
    return entry and entry.id == id and maybeSameGroup(entry.home, route)
end

local function stillRecent(record, now, route)
    if not record or now >= record.expires then return false end
    if not record.restored then return true end
    local saved = savedGroup(route)
    return saved ~= nil and saved.route == route
end

local function showPeerBanner(route, sender, id, isBreakID, unit, fullName, standalone)
    local now = GetTime()
    local audience = channelGroup(route)
    local recent = channelHistory(route)[sender]
    if recent then
        if not isBreakID and stillRecent(recent.ready, now, route) then return end
        for seen, record in pairs(recent.ids) do
            if not stillRecent(record, now, route) then recent.ids[seen] = nil end
        end
    end
    if standalone then
        local finished, holdRoute
        if standalone ~= "Mana" then
            finished, holdRoute = openHold(route, sender)
            if finished then
                addon.banner.hide(finished.banner)
                finishPeerHold(holdRoute, sender, route)
            end
            rememberBreak(route, sender, id)
        end
        local enabled = addon.banner.enabled("group", standalone, group.zone())
        if enabled or finished then recent = rememberPeerHold(sender, id, audience, route, now) end
        if enabled then showFromPeer(recent, standalone, unit, fullName) end
        return
    end
    local previous, banner = holds[route][sender]
    recent = rememberPeerHold(sender, id, audience, route, now)
    -- Free the old Hold's slot first so its replacement doesn't go to private chat.
    if previous then addon.banner.hide(previous.banner) end
    clearConvertedHold(route, sender)
    if addon.profile.groupHold then
        banner = showFromPeer(recent, "Hold", unit, fullName, true)
    end
    recent.ready = recent.ids[id]
    if previous and not previous.clearOnly then
        recent.ids[previous.id] = { expires = recent.expires, home = previous.home, route = route,
            restored = previous.home and previous.home ~= audience }
    end
    rememberBreak(route, sender, id, true)
    holds[route][sender] = { id = id, home = audience, banner = banner }
end

-- Returns the route of the Hold, or the receiving route. The second value marks a Done whose Hold we missed.
local function matchPacket(version, kind, id, route, sender)
    if not id then return end
    local entry = holds[route][sender]
    if not version then
        if matchesHold(entry, id, route) and (kind == "I" or not entry.clearOnly) then return route end
        if route ~= "INSTANCE_CHAT" then
            local other = otherHomeRoute[route]
            entry = holds[other][sender]
            if matchesHold(entry, id, other) and entry.home then return other end
        end
        if kind ~= "F" then return end
    elseif entry and not entry.clearOnly and entry.id == id then
        return
    end
    if kind ~= "M" and not isNewBreak(route, sender, id, kind) then return end
    local recent = channelHistory(route)[sender]
    if not recent then return route, not version end
    local now, count = GetTime(), 0
    if (not kind or kind == "M") and stillRecent(recent.ids[id], now, route) then return end
    -- Shipped clients timestamp their IDs. Allow one screen of untimed IDs per sender.
    -- Finishes for open Holds matched above, so they can still clear the banner.
    local untimed, untimedCount = not sentAt(id), 0
    for seen, record in pairs(recent.ids) do
        if stillRecent(record, now, route) then
            count = count + 1
            if untimed and not sentAt(seen) then
                untimedCount = untimedCount + 1
                if untimedCount >= maxUntimedIDs then return end
            end
        end
    end
    if count < maxRecentPeerHolds and not bannersFull(recent, now) then return route, not version end
end

local standaloneKinds = { I2 = "Interrupted", F2 = "Done", M1 = "Mana" }

local function receive(tag, payload, channel, sender)
    if isSecret(tag) or tag ~= prefix or isSecret(channel) or not holds[channel] or isSecret(payload)
        or type(payload) ~= "string" or #payload > 40 then return end
    local version, id = payload:match("^D(3):(%x+)$")
    if not version then
        -- Validate the seconds field without displaying a countdown.
        local digits
        version, id, digits = payload:match("^D([23]):(%x+):(%d%d?%d?%d?)$")
        if digits and tonumber(digits) > 3600 then return end
    end
    local kind, standalone
    if not version then
        local code
        code, id = payload:match("^([FICM][12]):(%x+)$")
        standalone = standaloneKinds[code]
        if standalone then
            version = "3"
        elseif code ~= "F1" and code ~= "I1" and code ~= "C1" then
            return
        end
        kind = code:sub(1, 1)
    end
    id = id and #id <= 32 and (id:match("^[cd]D") and id or id:lower())
    local saved = savedGroup(channel)
    local pending = saved and saved.peers
    if not id and not pending then return end
    local canonical = group.senderKey(sender)
    if not canonical then return end
    local needsBanners = not kind or kind == "M"
    local route, missed
    if not pending then
        route, missed = matchPacket(version, kind, id, channel, canonical)
        if not route or (needsBanners and not recipientBannersEnabled()) then return end
    end
    local fullName, unit = group.rosterMember(canonical, channel)
    if not fullName then return end
    if pending then
        matchSavedPeers(saved, channel, recipientBannersEnabled(), peerRoster(channel))
        route, missed = matchPacket(version, kind, id, channel, canonical)
        if not route then return end
    elseif saved and saved.route ~= channel then
        dropSaved(saved) -- The group changed between party and raid before the roster update.
    end
    if missed then version, standalone = "3", "Done" end

    if version then
        if pending and needsBanners and not recipientBannersEnabled() then return end
        local origin = version == "3" and markerOrigin(id)
        local audience = channelGroup(channel)
        if origin and audience and origin ~= channelOrigin(channel, audience) then return end
        -- Without a group tag, the 14 hex digits follow server seconds in 1.3.0 or uptime in milliseconds in 1.2.2.
        -- Keep opaque legacy IDs on their original per-sender interval.
        local isBreakID = origin or (version == "3" and id:sub(1, -15):match("^[cd][dD]%d+$"))
        showPeerBanner(channel, canonical, id, standalone or isBreakID, unit, fullName, standalone)
        return
    end

    local entry = holds[route][canonical]
    if kind == "I" then
        addon.banner.hide(entry.banner)
        local recent = finishPeerHold(route, canonical, channel)
        if addon.banner.enabled("group", "Interrupted", group.zone()) then
            showFromPeer(recent, "Interrupted", unit, fullName)
        end
        return
    elseif kind == "C" then
        if holdHasFinishText(entry.id) then
            addon.banner.hide(entry.banner)
            finishPeerHold(route, canonical, channel)
        end
        return
    end
    addon.banner.hide(entry.banner)
    clearConvertedHold(route, canonical)
    local enabled = recipientBannersEnabled()
    if enabled == nil then
        entry.showAfterCombat = true
        entry.clearOnly, entry.banner = nil, nil
        if route ~= channel then
            holds[channel][canonical], holds[route][canonical] = entry, nil
        end
        rememberBreak(channel, canonical, id)
        return
    end
    local recent = finishPeerHold(route, canonical, channel)
    if enabled and addon.profile.groupDone then showFromPeer(recent, "Done", unit, fullName) end
end

local function refreshRecipients()
    local activeHome = next(holds.PARTY) or next(holds.RAID)
    local activeInstance = next(holds.INSTANCE_CHAT)
    local route = (knownHome or savedPeers or activeHome) and group.homeRosterRoute()
    if savedPeers and route and route ~= savedPeers.route then savedPeers = nil end
    if route == "LOCAL" then
        knownHome = nil
        forgetHolds("PARTY")
        forgetHolds("RAID")
    end
    local pending = savedPeers and savedPeers.peers
    local pendingInstance = savedInstance and savedInstance.peers
    if not activeInstance and not pendingInstance and not pending and not activeHome then return end
    local enabled = recipientBannersEnabled()
    local members = (activeHome or pending) and holds[route] and peerRoster(route)
    local instance = (activeInstance or pendingInstance) and group.instanceMembership()
    local instanceMembers = instance and peerRoster("INSTANCE_CHAT")
    if pending then matchSavedPeers(savedPeers, route, enabled, members) end
    if pendingInstance then matchSavedPeers(savedInstance, "INSTANCE_CHAT", enabled, instanceMembers) end
    for channel, entries in pairs(holds) do
        local instanceChannel = channel == "INSTANCE_CHAT"
        local converted = not instanceChannel and route and route ~= channel
        local roster = members
        if instanceChannel then roster = instanceMembers end
        local audience = channelGroup(channel)
        for sender, entry in pairs(entries) do
            -- An ambiguous or self name is false. Only a missing name in a fully readable roster proves departure.
            local member = roster and roster.visible and roster.visible[sender]
            local departed = roster and roster.complete and member == nil
            local sameHome = converted and holds[route] and knownHome and entry.home == knownHome
            if departed and not instanceChannel and not converted and not entry.showAfterCombat
                and entry.id:sub(2, 2) == "D" then
                -- 1.3.0 sends no second Hold on return. Keep the ID until our party changes.
                addon.banner.hide(entry.banner)
                entry.banner = nil
            elseif (enabled == false and entry.showAfterCombat) or (converted and not sameHome) or departed
                or (instanceChannel and instance == false and not instanceJoinPending)
                or (entry.home and audience and entry.home ~= audience) then
                if departed and not markerOrigin(entry.id) then rememberBreak(channel, sender, entry.id) end
                if departed or instanceChannel or (converted and holds[route]) then addon.banner.hide(entry.banner) end
                entries[sender] = nil
            elseif entry.showAfterCombat and enabled and member and maybeSameGroup(entry.home, channel) then
                local active = converted and route or channel
                local fullName, unit
                if addon.profile.groupDone then fullName, unit = group.rosterMember(sender, active) end
                local recent = finishPeerHold(channel, sender, active)
                if fullName then showFromPeer(recent, "Done", unit, fullName) end
            elseif converted then
                if entry.showAfterCombat then
                    entry.clearOnly = nil
                    holds[route][sender], entries[sender] = entry, nil
                else
                    -- Keep the receipt for a matching finish even when the player muted Hold.
                    entry.clearOnly = true
                end
            elseif entry.clearOnly and route == channel then
                entry.clearOnly = nil
            end
        end
    end
    return members
end

local function observeHome(event, category, id)
    local home = _G.LE_PARTY_CATEGORY_HOME
    if not home or isSecret(category) or category ~= home then return end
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
    forgetHolds("PARTY")
    forgetHolds("RAID")
    savedPeers = nil
end

-- A Hold can arrive, and be saved, before the join it belongs to. Keep the ones tagged for the new instance.
-- When we join without knowing the old name, the ten-second gaps stay because they could belong to either.
local function forgetInstance(left, joined)
    local kept = joined and channelOrigin("INSTANCE_CHAT", joined)
    local unnamed = joined and not left
    forgetHolds("INSTANCE_CHAT", kept)
    for _, entry in pairs(holds.INSTANCE_CHAT) do entry.home = joined end
    if not unnamed then
        for sender in pairs(recentInstanceHolds) do recentInstanceHolds[sender] = nil end
    end
    local peers = savedInstance and savedInstance.peers or {}
    for key, entry in pairs(peers) do
        local id = type(entry) == "table" and validId(entry.id) and entry.id
        local keep = id and kept and markerOrigin(id) == kept
        local last = latestBreaks[key]
        if id and not keep and last and last.id == id then last.open = nil end
        local recent = unnamed and type(entry) == "table" and entry.recent or nil
        peers[key] = (keep or recent) and { id = keep and id or nil,
            showAfterCombat = keep and entry.showAfterCombat, recent = recent } or nil
    end
    -- A sender who left first has no receipt, but the tag still names this instance.
    local origin = left and channelOrigin("INSTANCE_CHAT", left)
    for _, last in pairs(origin and latestBreaks or {}) do
        if markerOrigin(last.id) == origin then last.open = nil end
    end
    if savedInstance and (unnamed or next(peers)) then savedInstance.home = joined else savedInstance = nil end
end

-- An untagged break could be from the instance we joined, unless we know we left another one.
local function closeInstanceBreaks(joined, left)
    local kept = joined and channelOrigin("INSTANCE_CHAT", joined)
    for _, last in pairs(latestBreaks) do
        if last.open and last.instance then
            local origin = markerOrigin(last.id)
            if not kept or ((origin or left) and origin ~= kept) then last.open = nil end
        end
    end
end

local function observeInstance(event, id, member)
    if member ~= nil then
        if instanceMember and not member then instanceGeneration = instanceGeneration + 1 end
        instanceMember = member
    end
    if event == "GROUP_LEFT" then
        if not group.validHomeID(id) or (knownInstance and knownInstance ~= id) then return end
        knownInstance, instanceJoinPending = nil, nil
        forgetInstance(id)
        closeInstanceBreaks()
        instanceGeneration = instanceGeneration + 1
    elseif event and group.validHomeID(id) then
        local last = knownInstance or (savedInstance and savedInstance.home)
        if last ~= id then forgetInstance(last, id) end
        closeInstanceBreaks(id, last ~= id and last)
        if knownInstance ~= id then instanceGeneration = instanceGeneration + 1 end
        knownInstance, instanceJoinPending = id, member ~= true
    elseif member == true then
        instanceJoinPending = nil
    elseif member == false and not instanceJoinPending then
        local last = knownInstance or (savedInstance and savedInstance.home)
        knownInstance = nil
        forgetInstance(last)
        closeInstanceBreaks()
    end
end

-- Instance receipts can lack a group ID, so their keys use a fixed scope like the break history does.
local function readSaved(saved, scope)
    if type(saved) == "table" and type(saved.peers) == "table" then
        return { scope = scope, home = saved.home, route = saved.route, peers = saved.peers,
            timeAtSave = saved.timeAtSave, serverAtSave = saved.serverAtSave }
    end
end

local function restoreEntry(entry, saving)
    local reload = not isSecret(entry.reload) and entry.reload == true
    local last = HoldThePullDB.markerSequence
    HoldThePullDB.markerSequence = nil
    if type(last) == "number" and last > 0 and last % 1 == 0
        and last < (GetServerTime() + 1) * 4096 then sequence = last end
    local sent, shown = HoldThePullDB.manaSent, HoldThePullDB.ownManaShown
    HoldThePullDB.manaSent, HoldThePullDB.ownManaShown = nil, nil
    if reload then manaSent, ownManaShown = sent == true or nil, shown == true or nil end
    local mana = HoldThePullDB.blockedMana
    HoldThePullDB.blockedMana = nil
    if reload and mana == true then
        if saving then
            savedBlockedMana = true
        else
            strings.blockedMessage("Mana")
        end
    end
    local saved = HoldThePullDB.peerHolds
    local savedInstanceHolds = HoldThePullDB.instancePeerHolds
    HoldThePullDB.peerHolds, HoldThePullDB.instancePeerHolds = nil, nil
    local breaks = HoldThePullDB.peerBreaks
    HoldThePullDB.peerBreaks = nil
    if type(breaks) == "table" then
        for key, record in pairs(breaks) do
            if validId(key) and type(record) == "table" and validId(record.id) and type(record.at) == "number" then
                -- Keep only this login and the preceding one. Reloads stay in the same login.
                local prior = record.prior == true
                if reload or not prior then
                    local previous = record.previous
                    if not validId(previous) or previous == record.id then previous = nil end
                    local legacy
                    if type(record.legacy) == "table" then
                        legacy = {}
                        for id, current in pairs(record.legacy) do
                            if validId(id) and type(current) == "boolean" and (reload or current) then
                                legacy[id] = reload and current
                            end
                        end
                        trimLegacy(legacy, maxLegacyIDs, record.id, previous)
                    end
                    latestBreaks[key] = { id = record.id, previous = previous, prior = prior or not reload,
                        at = record.at, legacy = legacy, open = record.open == true,
                        home = group.validHomeID(record.home) and record.home or nil,
                        instance = record.instance == true or nil }
                end
            end
        end
    end
    if reload then
        saved, savedInstance = readSaved(saved), readSaved(savedInstanceHolds, "instance")
        if saved and group.validHomeID(saved.home) and (saved.route == "PARTY" or saved.route == "RAID") then
            saved.scope, savedPeers = saved.home, saved
        end
        if savedInstance then
            savedInstance.route = "INSTANCE_CHAT"
            if not group.validHomeID(savedInstance.home) then savedInstance.home = nil end
        end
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
    local results = Enum.RegisterAddonMessagePrefixResult
    local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix)
    if not ok or isSecret(result) or type(result) ~= "number" then return end
    if result == results.Success or result == results.DuplicatePrefix then
        prefixRegistered = true
        frame:RegisterEvent("CHAT_MSG_ADDON")
    elseif result == results.InvalidPrefix or result == results.MaxPrefixes then
        prefixRegistered = false
    end
end

local function usesGroupBanners()
    local profile = addon.profile
    return addon.character.enabled and profile.bannersEnabled
        and (profile.bannerDungeons or profile.bannerRaids or profile.bannerOpenWorld)
        and (profile.groupHold or profile.groupDone or profile.groupInterrupted or profile.groupMana
            or profile.shareHold or profile.shareDone or profile.shareInterrupted
            or profile.shareMana and addon.power.canWatch())
end

local function notifyBannerFailure()
    if prefixRegistered == false and not bannerErrorShown and usesGroupBanners() then
        bannerErrorShown = true
        print("|cffFF9C85" .. strings.enUS.groupBannerError .. "|r")
    end
end

local function savePeerHistory(recent, route, now, serverNow, belongs)
    if not recent or now >= recent.expires then return end
    local function deadline(record)
        if stillRecent(record, now, route) and record.route == route and belongs(record) then
            return moveDeadline(record.expires, now, serverNow)
        end
    end
    local ready, ids, shown = deadline(recent.ready), {}, {}
    for id, record in pairs(recent.ids) do ids[id] = deadline(record) end
    for _, at in ipairs(recent.shown) do shown[#shown + 1] = moveDeadline(at, now, serverNow) end
    if ready or next(ids) then
        return { ids = ids, shown = shown, expires = moveDeadline(recent.expires, now, serverNow), holdReadyAt = ready }
    end
end

-- A reload may not repeat the join. Receipts matched after the last reload still name the group for the next one,
-- but only here. Nothing else may treat that name as the current group.
local function savePeers(route)
    local saved, known = savedGroup(route), channelGroup(route)
    if saved and saved.route ~= route then saved = nil end
    local instance = route == "INSTANCE_CHAT"
    local pending = saved and saved.peers
    -- Another instance's join drops these receipts, so new ones can join them before any name matches.
    local home = known or (saved and (saved.matched or (instance and pending)) and saved.home) or nil
    if pending and not home and not instance then
        local members = peerRoster(route)
        if not (members and members.complete) then return saved end
        local visibleKeys, peers = {}, {}
        for _, sender in ipairs(members) do
            if members.visible[sender] then visibleKeys[peerKey(saved.home, members.viewer, sender)] = true end
        end
        for key, entry in pairs(pending) do
            if visibleKeys[key] then peers[key] = entry end
        end
        if next(peers) then
            return { home = saved.home, route = route, peers = peers,
                timeAtSave = saved.timeAtSave, serverAtSave = saved.serverAtSave }
        end
        return
    end
    if not home and not instance then return end
    local members = peerRoster(route)
    local function belongs(record)
        return record.home == home or record.home == known or (instance and not record.home)
    end
    local entries, history, peers = holds[route], channelHistory(route), {}
    local otherEntries = not instance and known and holds[otherHomeRoute[route]]
    local function savedEntry(sender)
        local entry = entries[sender]
        if entry then return not entry.clearOnly and belongs(entry) and entry or nil end
        local converted = otherEntries and otherEntries[sender]
        if converted and converted.showAfterCombat and converted.home == known then return converted end
    end
    local now = GetTime()
    -- Unmatched deadlines already use the last save's server clock, so keep counting on it.
    local serverNow = pending and peerServerTime(saved, now) or GetServerTime()
    local viewer = members and members.viewer or (recipient and recipient:lower())
    local function receiptKey(sender)
        local entry = instance and entries[sender] or savedEntry(sender)
        if instance then return entry and entry.key or breakKey(route, sender) end
        if entry and entry.key and entry.home == home then return entry.key end
        return viewer and peerKey(home, viewer, sender)
    end
    local complete = members and members.complete
    local senders, visibleKeys = {}, {}
    for _, sender in ipairs(members or {}) do
        if members.visible[sender] then
            senders[sender] = true
            local key = receiptKey(sender)
            if key then visibleKeys[key] = true end
        end
    end
    -- Only a fully readable roster proves that a sender left.
    for key, entry in pairs(pending or {}) do
        if not complete or visibleKeys[key] then peers[key] = entry end
    end
    if not complete then
        for sender in pairs(entries) do senders[sender] = true end
        for sender in pairs(history) do senders[sender] = true end
        if otherEntries then
            for sender, entry in pairs(otherEntries) do
                if entry.showAfterCombat and entry.home == known then senders[sender] = true end
            end
        end
    end
    for sender in pairs(senders) do
        local entry = savedEntry(sender)
        local id = entry and entry.id or nil
        local recent = savePeerHistory(history[sender], route, now, serverNow, belongs)
        if id or recent then
            local key = receiptKey(sender)
            if key then
                peers[key] = { id = id, showAfterCombat = id and entry.showAfterCombat, recent = recent }
            end
        end
    end
    if next(peers) then
        return { home = home, route = route, peers = peers, timeAtSave = now, serverAtSave = serverNow }
    end
end

local function activeHomeRoute()
    if savedPeers and (savedPeers.peers or savedPeers.matched) and savedPeers.route then
        return savedPeers.route
    end
    for _, candidate in ipairs({ "PARTY", "RAID" }) do
        for _, entry in pairs(holds[candidate]) do
            if not entry.clearOnly and maybeSameGroup(entry.home, candidate) then return candidate end
        end
    end
    local now, bestRoute, bestExpires = GetTime()
    local function consider(record)
        if record and otherHomeRoute[record.route] and stillRecent(record, now, record.route)
            and maybeSameGroup(record.home, record.route)
            and (not bestExpires or record.expires > bestExpires) then
            bestRoute, bestExpires = record.route, record.expires
        end
    end
    for _, recent in pairs(recentPeerHolds) do
        if now < recent.expires then
            consider(recent.ready)
            for _, record in pairs(recent.ids) do consider(record) end
        end
    end
    return bestRoute
end

local function save(enteringWorld)
    HoldThePullDB.markerSequence = sequence > 0 and sequence or nil
    HoldThePullDB.manaSent, HoldThePullDB.ownManaShown = manaSent, ownManaShown
    HoldThePullDB.blockedMana = blockedMana() or savedBlockedMana
    savedBlockedMana = nil
    HoldThePullDB.peerHolds, HoldThePullDB.instancePeerHolds, HoldThePullDB.peerBreaks = nil, nil, nil
    if enteringWorld then return end
    local instance = group.instanceMembership()
    if instance == false and not instanceJoinPending then observeInstance(nil, nil, false) end
    if next(latestBreaks) then HoldThePullDB.peerBreaks = latestBreaks end
    if recipientBannersEnabled() == false then return end
    -- Another reload can come before the group is readable. Keep the Holds not matched yet.
    local route = group.homeRosterRoute() or activeHomeRoute()
    if holds[route] then HoldThePullDB.peerHolds = savePeers(route) end
    if instance ~= false or instanceJoinPending then
        HoldThePullDB.instancePeerHolds = savePeers("INSTANCE_CHAT")
    end
end

local function onEvent(event, ...)
    if event == "CHAT_MSG_ADDON" then
        receive(...)
        return true
    elseif event == "PLAYER_LOGIN" then
        notifyBannerFailure()
        return false
    elseif event == "GROUP_JOINED" or event == "GROUP_FORMED" or event == "GROUP_LEFT" then
        local category, id = ...
        if event == "GROUP_LEFT" and pendingMana and not isSecret(category) and category ~= nil then
            local leftInstance = category == LE_PARTY_CATEGORY_INSTANCE
            local leftHome = category == _G.LE_PARTY_CATEGORY_HOME
            if (pendingMana.channel == "INSTANCE_CHAT" and leftInstance)
                or (pendingMana.channel ~= "INSTANCE_CHAT" and leftHome) then
                cancelPendingMana(true)
            elseif leftInstance and pendingMana.route == "INSTANCE_CHAT" then
                if pendingMana.text then
                    pendingMana.route = nil
                else
                    cancelPendingMana(true)
                end
            end
        end
        if not isSecret(category) and category == LE_PARTY_CATEGORY_INSTANCE then
            observeInstance(event, id, group.instanceMembership())
        else
            observeHome(event, ...)
            observeInstance(nil, nil, group.instanceMembership())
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
    local members = refreshRecipients()
    return false, event == "GROUP_ROSTER_UPDATE" and members
end

addon.comms = { hold = hold, retryHold = retryHold, dropRetry = dropRetry,
    dropHold = dropHold, done = done,
    holdBlocked = holdBlocked, finishLocked = finishLocked,
    manaPress = manaPress, rearmMana = rearmMana, chatChanged = chatChanged,
    cancelPendingMana = cancelPendingMana, cancelManaChat = cancelManaChat, profileChanged = profileChanged,
    notifyBannerFailure = notifyBannerFailure,
    finishSeparateBanner = finishSeparateBanner, pairedMarkerRoute = pairedMarkerRoute,
    registerEvents = registerEvents, onEvent = onEvent, validId = validId, save = save,
    groupMembers = groupMembers, restoreEntry = restoreEntry }
