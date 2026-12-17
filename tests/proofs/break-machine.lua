local client = dofile("tests/client.lua")
local secret = client.secret
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local actions = { "lose aura", "scan", "other unit", "leave", "join A", "join B", "cancel Done",
    "open", "chat", "zone", "route", "aura", "mana" }
local gates = { open = true, chat = true, zone = true, route = true, aura = true, mana = true }

local function canFinish(gate)
    return gate == "open" or gate == "mana"
end

-- One drink, one ordinary-chat Hold, two named parties on the same channel. A change in
-- a client reading and the registered event that observes it are separate transitions.
local function step(s, action)
    local phase, home, gate = s.phase, s.home, s.gate
    local observe = action == "scan"
    if gates[action] then
        if action == gate then return end
        gate = action
    elseif action == "lose aura" then
        if phase ~= "live" then return end
        phase = "gone"
    elseif action == "leave" then
        if home == "solo" then return end
        home, observe = "solo", true
    elseif action == "join A" or action == "join B" then
        if home ~= "solo" then return end
        home, observe = action:sub(-1), true
    elseif action == "cancel Done" then
        if phase ~= "gone" or gate ~= "chat" then return end
        phase = "expired"
    end
    if observe and phase == "gone" then
        if home ~= "A" and gate ~= "aura" then phase = "expired"
        elseif home == "A" and canFinish(gate) then phase = "done" end
    end
    return { phase = phase, home = home, gate = gate }
end

local function start()
    local w = client.new({ sendBanner = false })
    w:event("GROUP_JOINED", 1, "A")
    w:buffs(w:drink(1))
    w:nextFrame()
    assert(#w.chat == 1 and w.chat[1] == hold, "B1 expected one Hold in A")
    w.readRaid = w.api.IsInRaid
    local readAura = w.api.C_UnitAuras.GetAuraDataByIndex
    w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
        if w.aurasSecret then w.secretAuraRead = true end
        assert(not w.aurasSecret, "restricted aura read")
        return readAura(...)
    end
    return w
end

local function apply(w, before, action)
    if gates[action] then
        w.locked = action == "chat" and secret or false
        w.mana = action == "mana" and secret or 25
        w.zone = action == "zone" and secret or "none"
        w.aurasSecret = action == "aura"
        w.api.IsInRaid = action == "route" and function() return secret end or w.readRaid
    elseif action == "lose aura" then
        w.auras = {}
    elseif action == "scan" then
        w:advance(1)
        w:event("UNIT_AURA", "player", { isFullUpdate = true })
    elseif action == "other unit" then
        w:advance(1)
        w:event("UNIT_AURA", "party1", { isFullUpdate = true })
    elseif action == "leave" then
        w.group = nil
        w:event("GROUP_LEFT", 1, before.home)
    elseif action == "join A" or action == "join B" then
        w.group = "PARTY"
        w:event("GROUP_JOINED", 1, action:sub(-1))
    elseif action == "cancel Done" then
        w:set("ready", false)
        w:set("ready", true)
    end
end

local function key(s)
    return table.concat({ s.phase, s.home, s.gate }, "/")
end

local root = { phase = "live", home = "A", gate = "open", path = {}, edges = {} }
local states, byKey = { root }, { [key(root)] = root }
local function extend(path, action)
    local result = { unpack(path) }
    result[#result + 1] = action
    return result
end

local transitions = 0
for _, s in ipairs(states) do
    for _, action in ipairs(actions) do
        local nextState = step(s, action)
        if nextState then
            local id = key(nextState)
            if not byKey[id] then
                nextState.path, nextState.edges = extend(s.path, action), {}
                byKey[id], states[#states + 1] = nextState, nextState
            end
            s.edges[action] = byKey[id]
            transitions = transitions + 1
        end
    end
end

-- Breadth-first paths give the shortest model prefix to each transition. Also replay
-- every history through depth three: different paths can hide different addon state.
local paths, pathCount, replayed, depth = {}, 0, 0, 0
local function replay(path)
    local trace = table.concat(path, " > ")
    if paths[trace] then return end
    local w, s = start(), root
    for index, action in ipairs(path) do
        local nextState = assert(s.edges[action])
        local ok, reason = pcall(apply, w, s, action)
        local delivered = nextState.phase == "done"
        if not ok or #w.chat ~= (delivered and 2 or 1) or (delivered and w.chat[2] ~= done)
            or #w.markers ~= 0 or w.blockedCalls ~= 0 or w.secretAuraRead or w.secretInstanceLookup or w.otherAuraRead
        then
            error(("B1-B4 Hold in A > %s [%s], got [%s], %s"):format(
                table.concat(path, " > ", 1, index), key(nextState), table.concat(w.chat, ", "), tostring(reason)), 0)
        end
        s = nextState
        replayed = replayed + 1
    end
    paths[trace] = true
    pathCount = pathCount + 1
    depth = math.max(depth, #path)
end

local histories = 0
local function visit(s, path)
    if #path == 3 then
        replay(path)
        histories = histories + 1
        return
    end
    for _, action in ipairs(actions) do
        if s.edges[action] then visit(s.edges[action], extend(path, action)) end
    end
end
visit(root, {})
for _, s in ipairs(states) do
    for _, action in ipairs(actions) do
        if s.edges[action] then replay(extend(s.path, action)) end
    end
end

local opportunities = 0
for _, s in ipairs(states) do
    if s.phase == "live" or s.phase == "gone" then
        local path, cursor = s.path, s
        local function take(action)
            path, cursor = extend(path, action), assert(cursor.edges[action])
        end
        if cursor.phase == "live" then take("lose aura") end
        if cursor.home == "B" then take("leave") end
        if cursor.home == "solo" then take("join A") end
        if cursor.gate ~= "open" then take("open") end
        take("scan")
        local expected = s.home == "B" and s.gate ~= "aura" and "expired" or "done"
        assert(cursor.phase == expected, "B4 fair continuation from " .. key(s))
        take("scan")
        replay(path)
    end
    -- If loss, readable inputs and return to A persist, a fair scan discharges
    -- every outstanding obligation. Every edge preserves both terminal outcomes.
    if s.phase == "gone" and canFinish(s.gate) and s.home == "A" then
        assert(s.edges.scan.phase == "done")
        opportunities = opportunities + 1
    end
    for _, nextState in pairs(s.edges) do
        if s.phase == "done" or s.phase == "expired" then assert(nextState.phase == s.phase) end
        if nextState.phase == "done" and s.phase ~= "done" then
            assert(s.phase == "gone" and nextState.home == "A" and canFinish(nextState.gate))
        end
    end
end
assert(opportunities > 0 and byKey["expired/A/open"] and byKey["done/B/open"])

local away = assert(byKey["gone/B/open"])
assert(away.edges.scan.phase == "expired")
replay(extend(extend(away.path, "scan"), "scan"))
for _, id in ipairs({ "gone/A/chat", "gone/A/aura", "gone/A/open" }) do
    local s, loop = assert(byKey[id]), id == "gone/A/open" and "other unit" or "scan"
    assert(s.edges[loop] == s)
    replay(extend(extend(s.path, loop), loop))
    print(("B4 unconditional progress counterexample: Hold in A > %s > (%s every second)*"):format(
        table.concat(s.path, " > "), loop))
end
assert(#states == 72 and transitions == 621 and histories == 731, "B1-B4 search coverage changed")
assert(pathCount == 1261 and replayed == 4501 and depth == 9, "B1-B4 concrete replay coverage changed")
print(("B1-B4: %d reachable states, %d labelled transitions, %d depth-3 histories, " ..
    "%d concrete paths, %d steps, maximum depth %d"):format(
    #states, transitions, histories, pathCount, replayed, depth))

-- Which persisted receipts authorize one finish after a UI reload? A fresh login
-- expires even a valid receipt. Ordinary chat is disabled in the marker-only cases.
local formats = {
    { "legacy active", { phase = "active", channel = "PARTY" }, "text", done },
    { "legacy route change", { phase = "route-changed", channel = "PARTY" }, "text", done },
    { "legacy observing", { phase = "observing", channel = "PARTY" }, "text" },
    { "legacy foreign", { phase = "active", channel = "PARTY" }, "foreign" },
    { "legacy marker", { phase = "observing", channel = "PARTY", markerOnly = "ab" }, "marker", "PARTY F1:ab" },
    { "unmatched marker", { phase = "observing", channel = "PARTY", markerOnly = "cd" }, "marker" },
    { "current", nil, "text", done, { route = "PARTY", finished = false } },
    { "current marker", nil, "marker", "PARTY F1:cd", { route = "PARTY", marker = "cd", finished = false } },
    { "corrupt current before valid legacy", { phase = "active", channel = "PARTY" }, "text", nil, false },
}
local function boot(db, reload, locked)
    local lookedUpName = false
    local function recordLookup(spell)
        if type(spell) == "string" then lookedUpName = true end
    end
    local w = client.new(db, function(world)
        world.reloading, world.locked = reload, locked
        world.api.C_Spell.GetSpellInfo = recordLookup
        world.api.C_Spell.GetSpellName = recordLookup
    end)
    assert(not lookedUpName, "B5 looked up a saved spell by name")
    assert(db.watchedSpell == "Flash Heal" and db.heal == nil and db.announceOutOfMana == true)
    assert(db.food == nil and db.foodCounts == nil)
    assert(db.minimap.hide and db.minimap.minimapPos == 42 and db.minimap.showInCompartment == nil)
    assert(not db.midBreak and not db.midDrink and not db.midDrinkChannels and not db.midDrinkBannerChannels
        and not db.midDrinkWarning and not db.retiredAuraIDs and not db.exactAuraRetirements)
    return w
end

local function migration(row, reload, first, second)
    local label, legacy, mode, receipt, current = unpack(row, 1, 5)
    local markerOnly = mode == "marker"
    local db = { midBreak = legacy, midDrink = true, midDrinkWarning = "ab", resumeBreak = current,
        midDrinkChannels = { PARTY = mode == "text", RAID = mode == "foreign" },
        midDrinkBannerChannels = { PARTY = markerOnly }, partyChat = not markerOnly, shareDone = markerOnly,
        heal = " Flash Heal ", announceOutOfMana = true, food = 1, foodCounts = 2,
        minimap = { hide = true, minimapPos = 42, showInCompartment = false },
        retiredAuraIDs = { 1 }, exactAuraRetirements = { 1 } }
    local locked, pending = secret, reload and receipt
    local w = boot(db, reload, locked)
    assert(#w.chat == 0 and #w.markers == 0)
    local trace = { label, reload and "reload" or "login" }
    for _, action in ipairs({ first, second, "unlock" }) do
        local previous = #w.chat + #w.markers
        trace[#trace + 1] = action
        if action == "unlock" then
            locked, w.locked = false, false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        else
            w:event("PLAYER_LOGOUT")
            if action == "login" then pending = nil end
            w = boot(client.copySave(w.api.HoldThePullDB), action == "reload", locked)
            previous = 0
        end
        local output = not locked and pending
        local lines = markerOnly and w.markers or w.chat
        assert(#w.chat + #w.markers == previous + (output and 1 or 0)
            and (not output or lines[#lines] == output), "B5 " .. table.concat(trace, " > "))
        if output then pending = nil end
    end
    assert(not pending)
end

local sessions = { "unlock", "reload", "login" }
local migrated = 0
for _, row in ipairs(formats) do
    for _, reload in ipairs({ false, true }) do
        for _, first in ipairs(sessions) do
            for _, second in ipairs(sessions) do
                migration(row, reload, first, second)
                migrated = migrated + 1
            end
        end
    end
end
assert(migrated == 162, "B5 migration coverage changed")
print(("B5: %d save formats x 2 entry modes x 9 two-action histories = %d paths; final unlock on each"):format(
    #formats, migrated))

for _, interrupted in ipairs({ false, true }) do
    local w = client.new({ partyChat = true, midBreak = { phase = "observing", channel = "PARTY", markerOnly = "ab" },
        midDrinkWarning = "ab", midDrinkBannerChannels = { PARTY = true } }, function(world)
        world.reloading, world.auras = true, { world:drink() }
    end)
    if interrupted then client.setCombat(w, true) else w:buffs() end
    client.expect(w.chat)
    client.expect(w.markers, interrupted and "PARTY I1:ab" or "PARTY F1:ab")
end
print("B5: 2 legacy banner-only finishes with party chat enabled")

-- Only a loss on the Hold frame waits for a recheck. A replacement during that
-- frame continues the Hold. After Done it starts a fresh Hold.
local function deadline(natural, history)
    local w = client.new({ sendBanner = false })
    local expected, phase = { hold }, "guarded"
    local function matches(prefix)
        assert(table.concat(w.chat, "\n") == table.concat(expected, "\n"),
            ("B6 %s > %s: expected [%s], got [%s]"):format(natural and "natural loss" or "same-frame loss",
                prefix, table.concat(expected, ", "), table.concat(w.chat, ", ")))
    end
    w:buffs(w:drink(1, 2))
    matches("admission")
    if natural then
        w:advance(2)
        expected[2], phase = done, "finished"
        matches("expiry timer")
        assert(w.chatSentAt[2] == 2, "B6 Done must arrive at expiry")
    end
    w:buffs()
    matches("loss observed")
    for index, action in ipairs(history) do
        if action == "tick" then
            if natural then w:advance(0.5) else w:nextFrame() end
            if phase == "guarded" then
                expected[#expected + 1], phase = done, "finished"
            end
        elseif action == "replace" then
            w:buffs(w:drink(2, 20))
            if phase == "finished" then expected[#expected + 1] = hold end
            phase = "live"
        else
            w:event("UNIT_AURA", "player", { isFullUpdate = true })
        end
        matches(table.concat(history, " > ", 1, index))
    end
    w:nextFrame()
    if phase == "guarded" then expected[#expected + 1] = done end
    matches(table.concat(history, " > ") .. " > next frame")
    w:buffs()
    if phase == "live" then expected[#expected + 1] = done end
    matches(table.concat(history, " > ") .. " > clear")
    w:advance(2)
    matches(table.concat(history, " > ") .. " > clear and advance")
end

local timerActions = { "tick", "replace", "scan" }
local deadlines = 0
for _, natural in ipairs({ false, true }) do
    for _, first in ipairs(timerActions) do
        for _, second in ipairs(timerActions) do
            for _, third in ipairs(timerActions) do
                deadline(natural, { first, second, third })
                deadlines = deadlines + 1
            end
        end
    end
end
assert(deadlines == 54, "B6 timer coverage changed")
print(("B6: %d timer paths, all depth-3 histories for frame loss and natural expiry"):format(deadlines))

-- A Done consumes the open receipt. After ten seconds a replayed Hold can open
-- it again. Use the sender's actual marker ID and keep both players in home A.
local sender = client.new({ partyChat = false })
sender:event("GROUP_JOINED", 1, "A")
sender:buffs(sender:drink(1))
sender:nextFrame()
sender:buffs()
local packet = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
local finish = "F1:" .. assert(packet:match("^D3:(%x+):0$"))
assert(#sender.chat == 0 and #sender.markers == 2 and sender.markers[2] == "PARTY " .. finish)

local function receiver(elapsed, first, second)
    local w = client.new(nil, function(world)
        world.roster.player, world.roster.party1 = { "Lin" }, { "Mira" }
    end)
    w:event("GROUP_JOINED", 1, "A")
    w:receive(packet, "Mira")
    w:receive(finish, "Mira")
    local banner = "Hold the pull, Mira is eating/drinking."
    local doneBanner = "Mira is done eating/drinking, ready."
    local expected, sounds = { banner, doneBanner }, 1
    client.expect(w.warnings, unpack(expected))
    client.expect(w.sounds, 8959)
    w:advance(elapsed)
    local eligible, armed = elapsed >= 10, false
    for _, action in ipairs({ first, second }) do
        w:receive(action == "D3" and packet or finish, "Mira")
        if action == "D3" and eligible then
            expected[#expected + 1], sounds = banner, sounds + 1
            eligible, armed = false, true
        elseif action == "F1" and armed then
            expected[#expected + 1], armed = doneBanner, false
        end
        assert(table.concat(w.warnings, "\n") == table.concat(expected, "\n") and #w.sounds == sounds,
            ("B7 D3 > F1 > +%gs > %s > %s after %s"):format(elapsed, first, second, action))
    end
end

local replays, packets = 0, { "D3", "F1" }
for _, elapsed in ipairs({ 9.99, 10, 10.01 }) do
    for _, first in ipairs(packets) do
        for _, second in ipairs(packets) do
            receiver(elapsed, first, second)
            replays = replays + 1
        end
    end
end
assert(replays == 12, "B7 replay coverage changed")
print("B7: 12 two-packet paths at 9.99, 10 and 10.01s; F1 alone stays silent")
print("B7 eternal exactly-once counterexample: D3 > F1 > +10s > same D3 > same F1 = 4 banners, 2 sounds")
