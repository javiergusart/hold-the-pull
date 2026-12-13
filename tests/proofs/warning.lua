local client = dofile("tests/client.lua")
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done

local function new(db, configure, startup)
    db = db or {}
    db.chatTime, db.bannerCountdown = false, false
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
    for _, ending in ipairs({ "early loss", "natural loss", "full mana" }) do
        for _, gap in ipairs({ "visible", "hidden", "absent" }) do
            for _, delay in ipairs({ 0, 0.5, 1, 2 }) do
                if ending == "full mana" or gap == "visible" then
                    local label = table.concat({ ending, gap, delay }, ", ")
                    local w = new()
                    w.auras = { w:drink(1, 2) }
                    w:event("GROUP_ROSTER_UPDATE")
                    check("W01", label .. " unchanged roster cannot start Hold", #w.chat == 0)
                    w:buffs(w:drink(1, 2))
                    check("W01", label .. " first Hold", #w.chat == 1 and w.chat[1] == hold)
                    w:nextFrame()
                    if ending == "full mana" then
                        w:power(100)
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
                    w:buffs(w:drink(2))
                    local renewed = ending == "natural loss" and delay < 1
                    if renewed then
                        check("W03", label .. " renewed before Done deadline", w.chat[#w.chat] == hold)
                        w:advance(1 - delay)
                    end
                    if renewed then
                        check("W02", label .. " a new Hold replaces the pending Done",
                            #w.chat == 2 and w.chat[2] == hold)
                    elseif gap == "visible" then
                        check("W02", label .. " fresh Hold after delivered Done",
                            #w.chat == 3 and w.chat[2] == done and w.chat[3] == hold)
                    else
                        check("W02", label .. " refill closes the break until a readable gap",
                            #w.chat == 2 and w.chat[2] == done)
                    end
                    local expected = #w.chat
                    w:buffs(w:drink(3))
                    check("W01", label .. " continuous aura replacement", #w.chat == expected)
                    w:power(100)
                    w:power(100)
                    endBreak(w)
                    w:advance(10)
                    local finishCount = gap == "visible" and expected + 1 or expected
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
            w:power(25)
        else
            w:power(25)
            w:buffs(w:drink(1, 2))
        end
        check("W02", "either admission order", #w.chat == 1 and w.chat[1] == hold)
        w:advance(2)
        w.mana, w.auras = 100, {}
        if auraFirst then
            w:buffs()
            w:power(100)
        else
            w:power(100)
            w:buffs()
        end
        check("W03", "either expiry order preserves the deadline", #w.chat == 1)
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
            check("W03", "Food still needs health", #w.chat == 1 and w.chat[1] == hold)
            w:heal(100)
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
        loaded.group, loaded.leader, loaded.mana = w.group, w.leader, w.mana
        loaded.auras = client.copySave(w.auras)
        for _, aura in ipairs(loaded.auras) do
            if aura.expires then aura.expires = loaded.now + (aura.expires - w.now) end
        end
        if configure then configure(loaded) end
    end)
end

local function deferred()
    local cases = 0
    for _, reason in ipairs({ "full", "move", "dead", "combat", "early loss" }) do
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
                if reason == "full" then w:power(100) end
                if reason == "move" then w:event("PLAYER_STARTED_MOVING") end
                if reason == "dead" then w:event("PLAYER_DEAD") end
                if reason == "combat" then
                    w.combat = true
                    w:event("PLAYER_REGEN_DISABLED")
                end
                if reason == "early loss" then w:buffs() end
                local label = table.concat({ reason, gate, tostring(roundTrip) }, ", ")
                check("W04", label .. " closed route", #w.chat == 1 and w.blockedCalls == 0)
                if roundTrip then w = reload(w, close) end
                local before = roundTrip and 0 or 1
                w:advance(2)
                check("W04", label .. " still blocked", #w.chat == before and w.blockedCalls == 0)
                w.locked, w.combat, w.zone = false, false, "none"
                if gate == "route" then w.api.IsInRaid = function() return false end end
                w:event("PLAYER_REGEN_ENABLED")
                w:event("GROUP_ROSTER_UPDATE")
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                w:buffs()
                if gate == "ready" then w:set("ready", true) end
                w:advance(20)
                local expected = before + (gate == "ready" and 0 or 1)
                check("W04", label .. " terminal delivery", #w.chat == expected and w.blockedCalls == 0)
                check("W03", label .. " Done is last", gate == "ready" or w.chat[expected] == done)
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

local function finishDeadline()
    local cases = 0
    for _, order in ipairs({ "LWR", "LRW", "WLR", "WRL", "RLW", "RWL" }) do
        local w = new()
        w:buffs(w:drink(1, 2))
        w:advance(2)
        w:buffs()
        w:event("PLAYER_LOGOUT")
        w = new(client.copySave(w.api.HoldThePullDB), function(world)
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
        w:advance(0.875)
        check("W05", order .. " before the saved deadline", #w.chat == 0)
        w:advance(0.125)
        check("W05", order .. " after route recovery", #w.chat == 1 and w.chat[1] == done)
        cases = cases + 1
    end
    for _, mode in ipairs({ "same session", "reload", "enter first", "loading first" }) do
        for _, elapsed in ipairs({ 0, 0.25, 0.75, 1, 2 }) do
            local w = new()
            w:buffs(w:drink(1, 2))
            local observationLag = 0.125
            w:advance(2 + observationLag)
            w:buffs()
            check("W05", mode .. " loss observed during the grace period", #w.chat == 1)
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
            local remaining = 1 - observationLag - elapsed
            if remaining > 0 then
                w:advance(remaining - 0.125)
                check("W05", mode .. " before deadline", #w.chat == expected)
                w:advance(0.125)
            end
            check("W05", mode .. " Done by the deadline or first return",
                #w.chat == expected + 1 and w.chat[expected + 1] == done)
            w:event("LOADING_SCREEN_DISABLED")
            w:advance(2)
            check("W05", mode .. " repeated wake and return", #w.chat == expected + 1)
            cases = cases + 1
        end
    end
    return cases
end

local function raidWarnings()
    local cases = 0
    for _, external in ipairs({ "neither", "before Hold", "before Done", "both" }) do
        for _, reloadAt in ipairs({ "none", "before Done", "after Done" }) do
            for _, raidChat in ipairs({ false, true }) do
                local w = new({ raidWarning = true, raidChat = raidChat }, function(world)
                    world.group, world.leader = "RAID", true
                end)
                if external == "before Hold" or external == "both" then
                    w:raidWarning("Pulling.")
                end
                w:buffs(w:drink(81, 30))
                check("W06", "one native Hold on the first event",
                    #w.chat == 1 and w.chat[1] == "RAID_WARNING " .. client.hold and w.chatTimes[1] == w.now)
                if reloadAt == "before Done" then w = reload(w) end
                w:advance(0.125)
                if external == "before Done" or external == "both" then
                    w:raidWarning("Pulling.")
                end
                local before = reloadAt == "before Done" and 0 or 1
                local endedAt = w.now
                w:buffs()
                w:advance(1)
                local route = raidChat and "RAID " or "RAID_WARNING "
                check("W06", "one Done on the selected route",
                    #w.chat == before + 1 and w.chat[before + 1] == route .. client.done)
                check("W06", "confirmed loss to Done within one second", w.chatTimes[before + 1] - endedAt <= 1)
                local expected = #w.chat
                if reloadAt == "after Done" then w, expected = reload(w), 0 end
                w:event("GROUP_ROSTER_UPDATE")
                w:buffs()
                w:advance(10)
                check("W06", "no repeated finish after events, timers or reload", #w.chat == expected)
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
            local attempts, w = {}, new({ partyChat = false, sendBanner = true })
            local send = w.api.C_ChatInfo.SendAddonMessage
            w.api.C_ChatInfo.SendAddonMessage = function(prefix, payload, route)
                local kind = payload:sub(1, 2)
                attempts[#attempts + 1] = payload
                if (kind == "D3") == (reject == "Hold") then return result end
                return send(prefix, payload, route)
            end
            w:buffs(w:drink(1))
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:buffs(w:drink(1))
            w:advance(3)
            local rejectedHold = reject == "Hold"
            check("W07", reject .. " rejection gives only a throttled Hold one identical retry",
                attempts[1]:sub(1, 2) == "D3" and #attempts == (rejectedHold and 2 or 1)
                    and (not rejectedHold or attempts[1] == attempts[2]))
            w:power(100)
            w:buffs()
            w:event("GROUP_ROSTER_UPDATE")
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:advance(5)
            check("W07", reject .. " rejection leaves at most one Done attempt following a successful Hold",
                #attempts == 2 and (rejectedHold or attempts[2] == "F1:" .. attempts[1]:match("^D3:(%x+):")))
            cases = cases + 1
        end
    end
    return cases
end

local function banners()
    local cases = 0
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
            local marker = assert(w.markers[1]:match("^PARTY (.*)$"))
            peer:receive(marker, "Mira")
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
            check("W08", mode .. " finish marker kind", finish:sub(1, 2) == (textFinish and "C1" or "F1"))
            peer:receive(finish, "Mira")
            peer:receive(finish, "Mira")
            local expected = mode == "live" and not textFinish and 2 or 1
            check("W08", mode .. " finish before combat ends", #peer.warnings == expected and #peer.sounds == 1)
            peer.combat = false
            peer:event("PLAYER_REGEN_ENABLED")
            peer:event("PLAYER_REGEN_ENABLED")
            peer:set("showBanners", true)
            peer:receive(finish, "Mira")
            expected = mode ~= "disabled" and not textFinish and 2 or 1
            check("W08", mode .. " final silent Done", #peer.warnings == expected and #peer.sounds == 1
                and (expected == 1 or (peer.warnings[2] == client.done and durations[2] == 5)))
            cases = cases + 1
        end
    end
    return cases
end

local function estimates()
    local timing, cases = new().addon.timing, 0
    for _, initial in ipairs({ 0, 25, 60 }) do
        for _, gain in ipairs({ 5, 10 }) do
            for _, gap in ipairs({ 0.5, 1, 2 }) do
                for _, remaining in ipairs({ 0, 0.5, 1, 10, 30 }) do
                    local now = 1 + gap
                    local sample = { current = initial, maximum = 100, expires = now + remaining }
                    timing.observe(sample, 1, initial + gain, 100)
                    timing.observe(sample, 1.25, initial + gain, 100)
                    local _, _, waiting = timing.estimate({ drink = sample }, 1.25)
                    check("W09", "estimate needs two gains", waiting == true)
                    timing.observe(sample, now, initial + 2 * gain, 100)
                    local chatSeconds, bannerSeconds = timing.estimate({ drink = sample }, now)
                    local projected = (100 - initial - 2 * gain) * gap / gain
                    local rounded = math.floor(projected + 0.5)
                    local cap = math.min(rounded, math.floor(remaining))
                    check("W09", "chat estimates only when full is reachable",
                        chatSeconds == (rounded > 0 and projected <= remaining and rounded or nil))
                    check("W09", "round and cap the banner countdown", bannerSeconds == (cap > 0 and cap or nil))
                    timing.observe(sample, now + 0.125, initial, 100)
                    local afterDrop = timing.estimate({ drink = sample }, now + 0.125)
                    check("W09", "drop clears the observed rate", afterDrop == nil)
                    cases = cases + 1
                end
            end
        end
    end

    local samples = { drink = { current = 25, maximum = 100, expires = 20 } }
    timing.observe(samples.drink, 0.5, 30, 100)
    timing.observe(samples.drink, 0.75, 26, 100)
    timing.observe(samples.drink, 1, 31, 100)
    local seconds, _, waiting = timing.estimate(samples, 1)
    check("W09", "first gain after a loss still waits for a second gain", seconds == nil and waiting == true)
    timing.observe(samples.drink, 2, 36, 100)
    check("W09", "second gain after a loss gives a fresh estimate", timing.estimate(samples, 2) == 13)
    return cases + 1
end

local function sampling()
    local cases = 0
    for gains = 0, 2 do
        for _, replaced in ipairs({ false, true }) do
            local w = client.new({ sendBanner = false })
            w:buffs(w:drink(1, 20))
            if replaced then
                w:advance(0.125)
                w:power(30)
                w:advance(0.375)
                w:buffs()
                w:buffs(w:drink(2, 20))
            end
            local start = w.now
            check("W11", "sample does not send Hold on admission", #w.chat == 0)
            local current = w.mana
            local firstAt
            if gains > 0 then
                w:advance(0.25)
                firstAt = w.now
                w:power(current + 5)
                check("W11", "the first gain alone cannot time Hold", #w.chat == 0)
            end
            local expected, expectedAt = hold, start + 1
            if gains == 2 then
                w:advance(0.5)
                expectedAt = w.now
                local missing = 100 - current - 10
                local seconds = math.floor(missing * (expectedAt - firstAt) / 5 + 0.5)
                w:power(current + 10)
                expected = hold .. (" (ready in about %ds)"):format(seconds)
            else
                w:advance(expectedAt - 0.125 - w.now)
                check("W11", "no guessed ETA or early Hold at an obsolete deadline", #w.chat == 0)
                w:advance(0.125)
            end
            check("W11", "measured or timed-out Hold",
                #w.chat == 1 and w.chat[1] == expected and w.chatTimes[1] == expectedAt)
            if gains == 1 then
                w:advance(0.125)
                w:power(current + 10)
                check("W11", "a late second gain cannot revise Hold", #w.chat == 1)
            end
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
    { "deferred", deferred, 40 },
    { "home", homes, 13 },
    { "deadline", finishDeadline, 26 },
    { "raid warning", raidWarnings, 24 },
    { "marker", markers, 4 },
    { "banner", banners, 6 },
    { "estimate", estimates, 91 },
    { "sampling", sampling, 6 },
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
    W01 = 60, W02 = 26, W03 = 74, W04 = 121, W05 = 104, W06 = 96,
    W07 = 8, W08 = 24, W09 = 362, W10 = 49, W11 = 28,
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
