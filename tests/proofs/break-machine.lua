local client = dofile("tests/client.lua")
local secret = client.secret
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local actions = { "lose aura", "scan", "other unit", "leave", "join A", "join B", "cancel Done",
    "open", "chat", "zone", "route", "aura", "mana" }
local gates = { open = true, chat = true, zone = true, route = true, aura = true, mana = true }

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
    if observe and phase == "gone" and home == "A" and gate == "open" then phase = "done" end
    return { phase = phase, home = home, gate = gate }
end

local function start()
    local w = client.new({ chatTime = false, bannerCountdown = false, sendBanner = false })
    w:event("GROUP_JOINED", 1, "A")
    w:buffs(w:drink(1))
    w:nextFrame()
    assert(#w.chat == 1 and w.chat[1] == hold, "B1 expected one Hold in A")
    w.readRaid = w.api.IsInRaid
    local readAura = w.api.C_UnitAuras.GetAuraDataByIndex
    w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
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
        assert(cursor.phase == "done", "B4 fair continuation from " .. key(s))
        take("scan")
        replay(path)
    end
    -- If loss, readable inputs and return to A persist, a fair scan discharges
    -- every outstanding obligation. Every edge preserves both terminal outcomes.
    if s.phase == "gone" and s.gate == "open" and s.home == "A" then
        assert(s.edges.scan.phase == "done")
        opportunities = opportunities + 1
    end
    for _, nextState in pairs(s.edges) do
        if s.phase == "done" or s.phase == "expired" then assert(nextState.phase == s.phase) end
        if nextState.phase == "done" and s.phase ~= "done" then
            assert(s.phase == "gone" and nextState.home == "A" and nextState.gate == "open")
        end
    end
end
assert(opportunities > 0 and byKey["expired/A/open"] and byKey["done/B/open"])

for _, id in ipairs({ "gone/A/chat", "gone/A/aura", "gone/B/open" }) do
    local s = assert(byKey[id])
    assert(s.edges.scan == s)
    replay(extend(extend(s.path, "scan"), "scan"))
    print(("B4 unconditional progress counterexample: Hold in A > %s > (scan every second)*"):format(
        table.concat(s.path, " > ")))
end
assert(#states == 72 and transitions == 621 and histories == 731, "B1-B4 search coverage changed")
print(("B1-B4: %d reachable states, %d labelled transitions, %d depth-3 histories, " ..
    "%d concrete paths, %d steps, maximum depth %d"):format(
    #states, transitions, histories, pathCount, replayed, depth))
