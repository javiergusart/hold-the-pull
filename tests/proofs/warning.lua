local client = dofile("tests/client.lua")
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done

local function new(db, configure, startup)
    db = db or {}
    if db.sendBanner == nil then db.sendBanner = false end
    return client.new(db, configure, startup)
end

local checksByRule = {}
local function check(id, label, predicate)
    assert(predicate, id .. " " .. label)
    checksByRule[id] = (checksByRule[id] or 0) + 1
end

local function endBreak(w)
    w:nextFrame()
    w:buffs()
end

local function rearm()
    local cases = 0
    for _, ending in ipairs({ "early loss", "natural loss", "power update" }) do
        for _, gap in ipairs({ "visible", "hidden", "absent" }) do
            for _, delay in ipairs({ 0, 0.5, 1, 2 }) do
                if ending == "power update" or gap == "visible" then
                    local label = table.concat({ ending, gap, delay }, ", ")
                    local w = new()
                    w.auras = { w:drink(1, 2) }
                    w:event("GROUP_ROSTER_UPDATE")
                    check("W01", label .. " unchanged roster cannot start Hold", #w.chat == 0)
                    w:buffs(w:drink(1, 2))
                    check("W01", label .. " first Hold", #w.chat == 1 and w.chat[1] == hold)
                    w:nextFrame()
                    if ending == "power update" then
                        w:power(100)
                        check("W03", label .. " a power update cannot finish a live drink", #w.chat == 1)
                        w:power(25)
                        if gap == "hidden" then
                            w.secretIndex = 1
                            w:buffs()
                            w.secretIndex = nil
                        elseif gap == "visible" then
                            w:buffs()
                        end
                    else
                        if ending == "natural loss" then w:advance(2) end
                        w:buffs()
                    end
                    w:advance(delay)
                    local cleared = gap == "visible" or w.now >= 2
                    w:buffs(w:drink(2))
                    if cleared then
                        check("W02", label .. " fresh Hold after delivered Done",
                            #w.chat == 3 and w.chat[2] == done and w.chat[3] == hold and w.chatSentAt[3] == w.now)
                    else
                        check("W02", label .. " the break continues until a readable gap", #w.chat == 1)
                    end
                    local expected = #w.chat
                    w:buffs(w:drink(3))
                    check("W01", label .. " continuous aura replacement", #w.chat == expected)
                    w:power(100)
                    w:power(100)
                    endBreak(w)
                    w:advance(10)
                    local finishCount = expected + 1
                    check("W03", label .. " terminal Done", #w.chat == finishCount and w.chat[finishCount] == done)
                    cases = cases + 1
                end
            end
        end
    end
    for _, hidden in ipairs({ "membership", "raid" }) do
        local w = new()
        local query = hidden == "membership" and "IsInGroup" or "IsInRaid"
        local read = w.api[query]
        w:buffs(w:drink(1))
        w.api[query] = function() return client.secret end
        endBreak(w)
        check("W02", hidden .. " prevents delivery during the gap", #w.chat == 1 and w.chat[1] == hold)
        w.api[query] = read
        w:buffs(w:drink(2))
        check("W02", hidden .. " a new drink cancels the unsent Done",
            #w.chat == 2 and w.chat[1] == hold and w.chat[2] == hold)
        cases = cases + 1
    end
    for _, auraFirst in ipairs({ true, false }) do
        local w = new(nil, function(world) world.mana = 80 end)
        if auraFirst then
            w:buffs(w:drink(1, 2))
            w:power(85)
        else
            w:power(85)
            w:buffs(w:drink(1, 2))
        end
        check("W02", "high mana allows one Hold in either event order", #w.chat == 1 and w.chat[1] == hold)
        w:advance(2)
        check("W03", "the timer finishes at expiry", #w.chat == 2 and w.chat[2] == done and w.chatSentAt[2] == 2)
        w.mana, w.auras = 100, {}
        if auraFirst then
            w:buffs()
            w:power(100)
        else
            w:power(100)
            w:buffs()
        end
        check("W03", "neither event order repeats Done", #w.chat == 2)
        w:advance(1)
        check("W03", "either expiry order finishes once", #w.chat == 2 and w.chat[2] == done)
        cases = cases + 1
        for _, keepDrink in ipairs({ false, true }) do
            w = new()
            w:buffs(w:drink(1))
            w.auras = { w:food(2), keepDrink and w:drink(1) or nil }
            w.mana = 100
            if auraFirst then w:event("UNIT_AURA", "player") end
            w:power(100)
            if not auraFirst then w:event("UNIT_AURA", "player") end
            check("W03", "a power update cannot finish live Food", #w.chat == 1 and w.chat[1] == hold)
            endBreak(w)
            check("W03", "Food removal finished in either order", #w.chat == 2 and w.chat[2] == done)
            cases = cases + 1
        end
    end
    return cases
end

local function reload(w, configure)
    w:event("PLAYER_LOGOUT")
    return new(client.copySave(w.api.HoldThePullDB), function(loaded)
        loaded.reloading, loaded.serverNow, loaded.now = true, w.serverNow, 1000
        loaded.group, loaded.mana = w.group, w.mana
        loaded.leader, loaded.assist = w.leader, w.assist
        loaded.auras = client.copySave(w.auras)
        for _, aura in ipairs(loaded.auras) do
            if aura.expires then aura.expires = loaded.now + (aura.expires - w.now) end
        end
        if configure then configure(loaded) end
    end)
end

local function deferred()
    local cases = 0
    for _, reason in ipairs({ "power update", "move", "dead", "early loss" }) do
        for _, gate in ipairs({ "lock", "route", "zone", "ready" }) do
            for _, roundTrip in ipairs({ false, true }) do
                local w = new()
                w:buffs(w:drink(1, 20))
                local function close(world)
                    if gate == "lock" then world.locked = true end
                    if gate == "route" then world.api.IsInRaid = function() return client.secret end end
                    if gate == "zone" then world.zone = client.secret end
                end
                close(w)
                if gate == "ready" then w:set("ready", false) end
                if reason == "power update" then w:power(100) end
                if reason == "move" then w:event("PLAYER_STARTED_MOVING") end
                if reason == "dead" then w:event("PLAYER_DEAD") end
                if reason == "early loss" then w:buffs() end
                local label = table.concat({ reason, gate, tostring(roundTrip) }, ", ")
                check("W04", label .. " closed route", #w.chat == 1 and w.blockedCalls == 0)
                if roundTrip then w = reload(w, close) end
                local before = roundTrip and 0 or 1
                w:advance(2)
                check("W04", label .. " still blocked", #w.chat == before and w.blockedCalls == 0)
                w.locked, w.zone = false, "none"
                if gate == "route" then w.api.IsInRaid = function() return false end end
                w:event("GROUP_ROSTER_UPDATE")
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                w:buffs()
                if gate == "ready" then w:set("ready", true) end
                w:advance(20)
                local dropped = gate == "ready" or (gate == "lock" and reason == "early loss")
                local expected = before + (dropped and 0 or 1)
                check("W04", label .. " terminal delivery", #w.chat == expected and w.blockedCalls == 0)
                check("W03", label .. " Done is last", dropped or w.chat[expected] == done)
                cases = cases + 1
            end
        end
    end
    return cases
end

local function homes()
    local cases = 0
    for _, origin in ipairs({ "PARTY", "RAID" }) do
        for _, visitor in ipairs({ "PARTY", "RAID" }) do
            for _, roundTrip in ipairs({ false, true }) do
                local w = new(nil, function(world) world.group = origin end)
                w:event("GROUP_JOINED", 1, "Group-A")
                w:buffs(w:drink(1))
                w.group = nil
                w:event("GROUP_LEFT", 1, "Group-A")
                w:buffs()
                w.group = visitor
                w:event("GROUP_JOINED", 1, "Group-B")
                w:event("GROUP_ROSTER_UPDATE")
                check("W10", "foreign home cannot receive Done",
                    #w.chat == 1 and w.chat[1] == origin .. " " .. client.hold)
                if roundTrip then
                    w = reload(w)
                    w:event("GROUP_JOINED", 1, "Group-B")
                end
                local before = roundTrip and 0 or 1
                w:advance(5)
                check("W10", "Done stays pending in the foreign home", #w.chat == before)
                w.group = nil
                w:event("GROUP_LEFT", 1, "Group-B")
                w.group = origin
                w:event("GROUP_JOINED", 1, "Group-A")
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(5)
                check("W10", "return to the original home completes once",
                    #w.chat == before + 1 and w.chat[before + 1] == origin .. " " .. client.done)
                cases = cases + 1
            end
        end
        for _, recovery in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE" }) do
            local w = new(nil, function(world) world.group = origin end)
            w:event("GROUP_JOINED", 1, "Group-A")
            w:buffs(w:drink(1))
            check("W10", "the origin heard Hold", #w.chat == 1 and w.chat[1] == origin .. " " .. client.hold)
            w.group = nil
            w:event("GROUP_ROSTER_UPDATE")
            endBreak(w)
            w.group, w.mana = "INSTANCE_CHAT", client.secret
            local readGroup = w.api.IsInGroup
            w.api.IsInGroup = function(category)
                if category == w.api.LE_PARTY_CATEGORY_HOME then return client.secret end
                return readGroup(category)
            end
            w:buffs(w:drink(2))
            check("W10", "unreadable home membership leaves the instance quiet", #w.chat == 1)
            w.api.IsInGroup = readGroup
            if recovery == "PLAYER_ENTERING_WORLD" then
                w:event(recovery, false, false)
            else
                w:event(recovery)
            end
            check("W10", recovery .. " admits a fresh instance Hold",
                #w.chat == 2 and w.chat[2] == "INSTANCE_CHAT " .. client.hold)

            w.mana = 25
            w = reload(w)
            check("W10", "reload keeps the active instance Hold quiet", #w.chat == 0)
            w:power(100)
            endBreak(w)
            check("W10", "only the instance finishes while in the instance",
                #w.chat == 1 and w.chat[1] == "INSTANCE_CHAT " .. client.done)
            w.group = origin
            w:event("GROUP_JOINED", 1, "Group-A")
            w:event("GROUP_ROSTER_UPDATE")
            w:advance(5)
            check("W10", "returning home delivers its own Done",
                #w.chat == 2 and w.chat[2] == origin .. " " .. client.done)
            cases = cases + 1
        end
    end

    local w = new()
    w:event("GROUP_JOINED", 1, "Group-A")
    w:buffs(w:drink(1, 30))
    w.group = nil
    w:event("GROUP_LEFT", 1, "Group-A")
    endBreak(w)
    w.group = "INSTANCE_CHAT"
    w:event("GROUP_ROSTER_UPDATE")
    w:buffs(w:drink(2, 30))
    w:power(100)
    endBreak(w)
    check("W10", "the instance finishes while the party Done waits",
        #w.chat == 3 and w.chat[1] == hold and w.chat[2] == "INSTANCE_CHAT " .. client.hold
        and w.chat[3] == "INSTANCE_CHAT " .. client.done)
    w:set("ready", false)
    w:set("ready", true)
    w.group = "PARTY"
    w:event("GROUP_JOINED", 1, "Group-A")
    w:event("GROUP_ROSTER_UPDATE")
    w:advance(5)
    check("W04", "return to Group-A after canceling Done should leave three chat lines, got " .. #w.chat, #w.chat == 3)
    return cases + 1
end

local function finishAtExpiry()
    local cases = 0
    for _, order in ipairs({ "LWR", "LRW", "WLR", "WRL", "RLW", "RWL" }) do
        local w = new()
        w:buffs(w:drink(1, 2))
        w.locked = client.secret
        w:advance(2)
        w:buffs()
        w:event("PLAYER_LOGOUT")
        local db = client.copySave(w.api.HoldThePullDB)
        local receipt = db.resumeBreak
        receipt.mealEnded, receipt.doneAt, receipt.doneServerAt = nil, 1, w.serverNow + 1
        w = new(db, function(world)
            world.serverNow = w.serverNow
        end, function(world, loaded)
            for event in order:gmatch(".") do
                world.group = "PARTY"
                if event == "L" then loaded()
                elseif event == "W" then
                    world.group = nil
                    world:event("PLAYER_ENTERING_WORLD", false, true)
                else world:event("GROUP_ROSTER_UPDATE") end
            end
        end)
        w.group = "PARTY"
        w:nextFrame()
        check("W05", order .. " ignores the legacy deadline on recovery",
            #w.chat == 1 and w.chat[1] == done and w.chatSentAt[1] == w.now)
        w:advance(1)
        check("W05", order .. " legacy deadline cannot repeat Done", #w.chat == 1)
        cases = cases + 1
    end
    for _, mode in ipairs({ "same session", "reload", "enter first", "loading first" }) do
        for _, elapsed in ipairs({ 0, 0.25, 0.75, 1, 2 }) do
            local w = new()
            w:buffs(w:drink(1, 2))
            w:advance(1.125)
            check("W05", mode .. " active before expiry", #w.chat == 1 and w.chat[1] == hold)
            local remaining = 2 - w.now - elapsed
            if mode == "reload" then
                if elapsed > 0 then
                    w.now, w.serverNow = w.now + elapsed, w.serverNow + elapsed
                end
                w = reload(w)
            elseif mode ~= "same session" then
                w:event("PLAYER_LEAVING_WORLD")
                w:event("LOADING_SCREEN_ENABLED")
                w:advance(elapsed)
                check("W05", mode .. " suspended timer sends nothing", #w.chat == 1)
                local events = { "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_DISABLED" }
                if mode == "loading first" then events[1], events[2] = events[2], events[1] end
                w:event(events[1], false, false)
                check("W05", mode .. " still suspended", #w.chat == 1)
                w:event(events[2], false, false)
            else
                w:advance(elapsed)
            end
            local expected = mode == "reload" and 0 or 1
            local due = mode == "same session" and 2 or w.now + math.max(0, remaining)
            if remaining > 0 then
                w:advance(remaining - 0.125)
                check("W05", mode .. " still active before expiry", #w.chat == expected)
                w:advance(0.125)
            end
            check("W05", mode .. " Done at expiry or first return",
                #w.chat == expected + 1 and w.chat[expected + 1] == done and w.chatSentAt[expected + 1] == due)
            w:event("LOADING_SCREEN_DISABLED")
            w:advance(2)
            check("W05", mode .. " repeated wake and return", #w.chat == expected + 1)
            cases = cases + 1
        end
    end
    return cases
end

local function raidDelivery(sendBanner)
    local cases = 0
    for _, rank in ipairs({ "leader", "assist" }) do
        for _, reloadAt in ipairs({ "none", "before Done", "after Done" }) do
            for _, chat in ipairs({ { true, true }, { true, false }, { false, true }, { false, false } }) do
                local atHold, atDone = unpack(chat)
                local w = new({ breaksEnabled = atHold, sendBanner = sendBanner }, function(world)
                    world.group, world[rank] = "RAID", true
                end)
                w:buffs(w:drink(81, 30))
                check("W06", "only Breaks sends the Hold line",
                    #w.chat == (atHold and 1 or 0) and (not atHold or w.chat[1] == "RAID " .. client.hold
                        and w.chatSentAt[1] == w.now))
                local id = w.markers[1] and w.markers[1]:match("^RAID D3:(%x+):0$")
                check("W06", "only Send Banner adds a raid D3", #w.markers == (sendBanner and 1 or 0)
                    and (not sendBanner or id))
                if reloadAt == "before Done" then w = reload(w) end
                w:advance(0.125)
                w:set("breaksEnabled", atDone)
                local before = atHold and reloadAt ~= "before Done" and 1 or 0
                local markers = sendBanner and reloadAt ~= "before Done" and 1 or 0
                local text = atHold and atDone
                local endedAt = w.now
                w:buffs()
                local expected = before + (text and 1 or 0)
                check("W06", "Done chat requires a Hold line and Breaks still on", #w.chat == expected
                    and (not text or w.chat[expected] == "RAID " .. client.done))
                check("W06", "Done on confirmed loss", w.chatSentAt[before + 1] == (text and endedAt or nil))
                if sendBanner then markers = markers + 1 end
                check("W06", "a shared Hold gets its paired finish with or without Done chat", #w.markers == markers
                    and (not sendBanner or w.markers[markers] == "RAID F1:" .. id))
                if reloadAt == "after Done" then w, expected, markers = reload(w), 0, 0 end
                w:event("GROUP_ROSTER_UPDATE")
                w:buffs()
                w:advance(10)
                check("W06", "no repeated finish after events, timers or reload",
                    #w.chat == expected and #w.markers == markers)
                cases = cases + 1
            end
        end
    end
    return cases
end

local function markers()
    local cases = 0
    for _, result in ipairs({ 3, 8 }) do
        for _, reject in ipairs({ "Hold", "Done" }) do
            local w = new({ partyChat = false, sendBanner = true })
            local rejectedHold = reject == "Hold"
            local attempts = client.captureSends(w, rejectedHold and { result, result } or { 0, result })
            w:buffs(w:drink(1))
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:buffs(w:drink(1))
            w:nextFrame()
            local id = attempts[1]:match("^PARTY D3:(%x+):0$")
            check("W07", reject .. " only a throttled Hold retries next frame",
                id and attempts.times[1] == 0 and #attempts == (rejectedHold and 2 or 1)
                    and (not rejectedHold or (attempts[1] == attempts[2] and attempts.times[2] == w.now)))
            w:advance(3)
            local endedAt = w.now
            w:power(100)
            w:buffs()
            w:event("GROUP_ROSTER_UPDATE")
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:advance(5)
            check("W07", reject .. " rejection leaves one Done attempt paired only with a successful Hold",
                (rejectedHold and #attempts == 3 and attempts[3]:match("^PARTY F2:%x+$"))
                    or (not rejectedHold and #attempts == 2 and attempts[2] == "PARTY F1:" .. id
                        and attempts.times[2] == endedAt))
            cases = cases + 1
        end
    end
    return cases
end

local function banners()
    local cases = 0
    local doneBanner = "Mira is done eating/drinking, ready."
    for _, mode in ipairs({ "live", "combat", "disabled" }) do
        for _, textFinish in ipairs({ false, true }) do
            local w = new({ partyChat = textFinish, sendBanner = true, doneMessage = client.hold })
            local durations = {}
            local peer = new(nil, function(world)
                world.roster.player, world.roster.party1 = { "Lin" }, { "Mira" }
                world.api.RaidWarningUtil.AddMessage = function(message, _, seconds)
                    durations[#durations + 1] = seconds
                    world.warnings[#world.warnings + 1] = message
                end
            end)
            w:buffs(w:drink(1))
            local marker, id = w.markers[1]:match("^PARTY (D3:(%x+):0)$")
            peer:receive(assert(marker), "Mira")
            check("W08", mode .. " visible Hold", #peer.warnings == 1 and #peer.sounds == 1 and durations[1] == 5)
            peer:advance(10)
            if mode == "combat" then
                peer.combat = true
                peer:event("PLAYER_REGEN_DISABLED")
            elseif mode == "disabled" then
                peer:set("showBanners", false)
            end
            endBreak(w)
            local finish = assert(w.markers[2]:match("^PARTY (.*)$"))
            check("W08", mode .. " paired finish regardless of chat",
                finish == "F1:" .. id and #w.chat == (textFinish and 2 or 0)
                    and (not textFinish or w.chat[2] == hold))
            peer:receive(finish, "Mira")
            peer:receive(finish, "Mira")
            local expected = mode ~= "disabled" and 2 or 1
            check("W08", mode .. " finish before combat ends", #peer.warnings == expected and #peer.sounds == 1)
            peer.combat = false
            peer:event("PLAYER_REGEN_ENABLED")
            peer:event("PLAYER_REGEN_ENABLED")
            peer:set("showBanners", true)
            peer:receive(finish, "Mira")
            check("W08", mode .. " final silent Done", #peer.warnings == expected and #peer.sounds == 1
                and (expected == 1 or (peer.warnings[2] == doneBanner and durations[2] == 5)))
            cases = cases + 1
        end
    end
    return cases
end

local function holdDelivery()
    local cases = 0
    for gains = 0, 2 do
        for _, replaced in ipairs({ false, true }) do
            local w = client.new()
            w.locked = replaced or gains > 0
            w:buffs(w:drink(1, 20))
            local localHolds = replaced and 2 or 1
            if replaced then
                w:advance(0.125)
                w:power(30)
                w:advance(0.375)
                w:buffs()
                w.locked = gains > 0
                w:buffs(w:drink(2, 20))
            end
            if gains > 0 then
                for gain = 1, gains do
                    w:advance(gain == 1 and 0.25 or 0.5)
                    w:power(w.mana + 5)
                end
                check("W11", "chat lock leaves local banners visible",
                    #w.chat == 0 and #w.markers == 0 and #w.warnings == localHolds)
                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
            end
            check("W11", "first eligible event sends plain Hold",
                #w.chat == 1 and w.chat[1] == hold and w.chatSentAt[1] == w.now)
            check("W11", "group delivery does not replay local banners",
                #w.warnings == localHolds and w.warnings[localHolds] == "Hold the pull, Mira is eating/drinking."
                    and #w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
            w:advance(1.125)
            w:power(w.mana + 5)
            check("W11", "a late gain cannot revise Hold",
                #w.chat == 1 and #w.warnings == localHolds and #w.markers == 1)
            w:power(100)
            endBreak(w)
            w:advance(5)
            check("W11", "stale wake cannot repeat Hold or Done", #w.chat == 2 and w.chat[2] == done)
            cases = cases + 1
        end
    end
    return cases
end

local families = {
    { "rearm", rearm, 28 },
    { "deferred", deferred, 32 },
    { "home", homes, 13 },
    { "expiry", finishAtExpiry, 26 },
    { "raid delivery", function() return raidDelivery(false) + raidDelivery(true) end, 48 },
    { "marker", markers, 4 },
    { "banner", banners, 6 },
    { "Hold delivery", holdDelivery, 6 },
}
local traces = {}
for i, family in ipairs(families) do
    local name, run, expected = unpack(family)
    local count = run()
    assert(count == expected, ("warning model %s expected %d traces, ran %d"):format(name, expected, count))
    traces[i] = ("%d %s"):format(count, name)
end

local checks = 0
local expectedChecks = {
    W01 = 60, W02 = 26, W03 = 78, W04 = 97, W05 = 104, W06 = 288,
    W07 = 8, W08 = 24, W10 = 49, W11 = 28,
}
for id, expected in pairs(expectedChecks) do
    local count = checksByRule[id] or 0
    assert(count == expected, ("%s expected %d assertions, ran %d"):format(id, expected, count))
    checksByRule[id] = nil
    checks = checks + count
end
local unexpected = next(checksByRule)
assert(not unexpected, "unexpected warning rule " .. tostring(unexpected))
print("Warning model: " .. table.concat(traces, ", ") .. " traces")
print(("Warning model: %d assertions passed"):format(checks))
