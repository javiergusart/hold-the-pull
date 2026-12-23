local client = dofile("tests/client.lua")
local secret = client.secret
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local actions = { "lose aura", "scan", "other unit", "leave", "join A", "join B", "cancel Done",
    "open", "chat", "zone", "route", "aura" }
local gates = { open = true, chat = true, zone = true, route = true, aura = true }

local function canFinish(gate)
    return gate == "open"
end

-- One drink, one ordinary-chat Hold, two named parties on the same channel. A change in
-- a client reading and the registered event that observes it are separate transitions.
-- Switching parties during the drink tells a party that hasn't heard yet. "told" is the
-- party that gets Done, and "owed" means its Hold still waits for chat. An owed Hold goes
-- out on a scan. "heard" is A, or AB once B has heard too.
local function step(s, action)
    local phase, home, gate, told, owed, heard = s.phase, s.home, s.gate, s.told, s.owed, s.heard
    local says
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
    if observe and phase == "gone" and gate ~= "aura" then
        if home ~= told or owed then phase = "expired"
        elseif canFinish(gate) then phase, says = "done", done end
    elseif observe and phase == "live" then
        local retry = not owed or action == "scan"
        local readable = gate == "open" or gate == "chat"
        if home ~= "solo" and home ~= told and readable then told, owed = home, not heard:find(home) end
        if owed and home == told and gate == "open" and retry then owed, says, heard = false, hold, "AB" end
    end
    return { phase = phase, home = home, gate = gate, told = told, owed = owed, heard = heard }, says
end

local function start()
    local w = client.new({ shareHold = false, shareDone = false })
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
    return table.concat({ s.phase, s.home, s.gate, s.told, s.owed and "owed" or s.heard }, "/")
end

local root = { phase = "live", home = "A", gate = "open", told = "A", owed = false, heard = "A",
    path = {}, edges = {}, says = {} }
local states, byKey = { root }, { [key(root)] = root }
local function extend(path, action)
    local result = { unpack(path) }
    result[#result + 1] = action
    return result
end

local transitions = 0
for _, s in ipairs(states) do
    for _, action in ipairs(actions) do
        local nextState, says = step(s, action)
        if nextState then
            local id = key(nextState)
            if not byKey[id] then
                nextState.path, nextState.edges, nextState.says = extend(s.path, action), {}, {}
                byKey[id], states[#states + 1] = nextState, nextState
            end
            s.edges[action], s.says[action] = byKey[id], says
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
    local w, s, expected = start(), root, { hold }
    for index, action in ipairs(path) do
        local nextState = assert(s.edges[action])
        local ok, reason = pcall(apply, w, s, action)
        expected[#expected + 1] = s.says[action]
        if not ok or table.concat(w.chat, "\n") ~= table.concat(expected, "\n")
            or #w.markers ~= 0 or w.blockedCalls ~= 0 or w.secretAuraRead or w.secretInstanceLookup or w.otherAuraRead
        then
            error(("B1-B4 Hold in A > %s [%s], got [%s], %s"):format(
                table.concat(path, " > ", 1, index), key(nextState), table.concat(w.chat, ", "), tostring(reason)), 0)
        end
        -- B6 covers a loss on the Hold frame. Returning to a told party starts the same guard.
        if s.says[action] == hold or nextState.told ~= s.told then w:nextFrame() end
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
        local elsewhere = s.home ~= "solo" and s.home ~= s.told
        if elsewhere then take("leave") end
        if cursor.home == "solo" then take("join " .. s.told) end
        if cursor.gate ~= "open" then take("open") end
        take("scan")
        local expected = (s.owed or (elsewhere and s.gate ~= "aura")) and "expired" or "done"
        assert(cursor.phase == expected, "B4 fair continuation from " .. key(s))
        take("scan")
        replay(path)
    end
    -- If loss, readable inputs and return to the told party persist, a fair scan discharges
    -- every outstanding obligation. Every edge preserves both terminal outcomes.
    if s.phase == "gone" and canFinish(s.gate) and s.home == s.told and not s.owed then
        assert(s.edges.scan.phase == "done")
        opportunities = opportunities + 1
    end
    for _, nextState in pairs(s.edges) do
        if s.phase == "done" or s.phase == "expired" then assert(nextState.phase == s.phase) end
        if nextState.phase == "done" and s.phase ~= "done" then
            assert(s.phase == "gone" and nextState.home == s.told and not s.owed and canFinish(nextState.gate))
        end
    end
end
assert(opportunities > 0 and byKey["expired/A/open/A/A"] and byKey["done/B/open/B/AB"])

local away = assert(byKey["gone/B/open/A/A"])
assert(away.edges.scan.phase == "expired")
replay(extend(extend(away.path, "scan"), "scan"))
for _, id in ipairs({ "gone/A/chat/A/A", "gone/A/aura/A/A", "gone/A/open/A/A" }) do
    local s = assert(byKey[id])
    local loop = s.gate == "open" and "other unit" or "scan"
    assert(s.edges[loop] == s)
    replay(extend(extend(s.path, loop), loop))
    print(("B4 unconditional progress counterexample: Hold in A > %s > (%s every second)*"):format(
        table.concat(s.path, " > "), loop))
end
assert(#states == 225 and transitions == 1722 and histories == 514, "B1-B4 search coverage changed")
assert(pathCount == 2243 and replayed == 12765 and depth == 14, "B1-B4 concrete replay coverage changed")
print(("B1-B4: %d reachable states, %d labelled transitions, %d depth-3 histories, " ..
    "%d concrete paths, %d steps, maximum depth %d"):format(
    #states, transitions, histories, pathCount, replayed, depth))

-- Which persisted receipts authorize one finish after a UI reload? A fresh login
-- expires even a valid receipt. A banner-only Hold never authorizes chat.
local formats = {
    { "current", "text", done, { route = "PARTY", finished = false } },
    { "current marker", "marker", "PARTY F1:cd",
        { route = "PARTY", marker = "cd", bannerOnly = true, finished = false } },
}
local function boot(db, reload, locked)
    return client.new(db, function(world)
        world.reloading, world.locked = reload, locked
    end)
end

local function migration(row, reload, first, second)
    local label, mode, receipt, current = unpack(row)
    local markerOnly = mode == "marker"
    local db = { resumeBreak = current, shareDone = markerOnly }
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
assert(migrated == 36, "B5 migration coverage changed")
print(("B5: %d save formats x 2 entry modes x 9 two-action histories = %d paths; final unlock on each"):format(
    #formats, migrated))

-- Only a loss on the Hold frame waits for a recheck. A replacement during that
-- frame continues the Hold. After Done it starts a fresh Hold.
local function deadline(natural, history)
    local w = client.new({ shareHold = false, shareDone = false })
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
local sender = client.new({ breaksEnabled = false })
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
    local expected = { banner, doneBanner }
    client.expectAudibleBanners(w, unpack(expected))
    w:advance(elapsed)
    local eligible, armed = elapsed >= 10, false
    for _, action in ipairs({ first, second }) do
        w:receive(action == "D3" and packet or finish, "Mira")
        if action == "D3" and eligible then
            expected[#expected + 1] = banner
            eligible, armed = false, true
        elseif action == "F1" and armed then
            expected[#expected + 1], armed = doneBanner, false
        end
        assert(table.concat(w.warnings, "\n") == table.concat(expected, "\n") and #w.sounds == #expected,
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
print("B7 eternal exactly-once counterexample: D3 > F1 > +10s > same D3 > same F1 = 4 banners, 4 sounds")
