local client = dofile("tests/client.lua")
local markerFrames = dofile("tests/marker-frames.lua")(client)
local tankMarkers, healerMarker = { [6] = 8, [8] = 6 }, 4
local actions = { "click", "hide", "hide all", "restore", "combat", "roster", "role", "assign", "leave",
    "keep", "tank marker", "frame", "paused" }
assert(table.concat(actions, ",")
    == "click,hide,hide all,restore,combat,roster,role,assign,leave,keep,tank marker,frame,paused")

-- One party member seen through the rules players rely on. "clicked" is the marker they left-clicked,
-- "pending" is a role or roster change waiting for combat to end.
local fields = { "combat", "role", "tank", "clicked", "pending", "hidden", "hideAll", "keep", "frame", "paused" }

local function markerFor(s)
    if not s.frame or s.paused or s.hideAll then return false end
    return s.role == "TANK" and s.tank or s.role == "HEALER" and healerMarker
end

local function shown(s)
    return not s.hidden and (s.keep or not s.clicked) and markerFor(s)
end

-- A left click hides one marker. Choosing another one between fights replaces it.
local function settle(s)
    local marker = markerFor(s)
    if not s.combat and marker and s.clicked and s.clicked ~= marker then s.clicked = false end
end

local function forgetClick(s)
    if s.clicked then s.pending = true end
    if s.pending and not s.combat then s.clicked, s.pending = false, false end
end

local function step(before, action)
    local s = {}
    for _, field in ipairs(fields) do s[field] = before[field] end
    local clickable = not s.combat and shown(s)
    if action == "click" then
        if not clickable then return end
        if not s.keep then s.clicked = clickable end
    elseif action == "hide" then
        if not clickable then return end
        s.hidden = true
    elseif action == "hide all" then
        if not clickable then return end
        s.hideAll = true
    elseif action == "restore" then
        if not s.combat then s.hidden, s.hideAll, s.clicked = false, false, false end
    elseif action == "combat" then
        s.combat = not s.combat
        if s.pending and not s.combat then s.clicked, s.pending = false, false end
    elseif action == "roster" or action == "assign" then
        forgetClick(s)
    elseif action == "role" then
        s.role = s.role == "TANK" and "HEALER" or s.role == "HEALER" and "DAMAGER" or "TANK"
        forgetClick(s)
    elseif action == "leave" then
        s.hidden, s.hideAll = false, false
        forgetClick(s)
    elseif action == "tank marker" then
        s.tank = tankMarkers[s.tank]
    else
        s[action] = not s[action]
    end
    settle(s)
    return s
end

local w = markerFrames.markedParty()
local party = w.api.CompactPartyFrame
local restore
for _, row in ipairs(w.option.rows) do
    if row.name == w.addon.strings.enUS.restoreMarks then restore = row.buttonClick end
end

local function member() return party.memberUnitFrames[2] end

local function menu(label)
    w.menu = nil
    assert(member().button:Click("RightButton"))
    assert(w.menu and w.menu[label], label)()
end

local function apply(action, s)
    if action == "click" then assert(member().button:Click("LeftButton"))
    elseif action == "hide" then menu("Hide this marker")
    elseif action == "hide all" then menu("Hide all markers")
    elseif action == "restore" then restore()
    elseif action == "combat" then client.setCombat(w, s.combat)
    elseif action == "roster" then w:event("GROUP_ROSTER_UPDATE")
    elseif action == "assign" then w:event("PLAYER_ROLES_ASSIGNED")
    elseif action == "role" then
        w.roles.party1 = s.role
        w:event("PLAYER_ROLES_ASSIGNED")
    elseif action == "leave" then
        w.group = nil
        w:event("GROUP_LEFT", w.api.LE_PARTY_CATEGORY_HOME)
        assert(not w:marker(member()) and (s.combat or not member().button.shown), "leaving hides the marker")
        w.group = "PARTY"
        w:event("GROUP_ROSTER_UPDATE")
    elseif action == "keep" then w:set("keepMarkIcons", s.keep)
    elseif action == "tank marker" then w:set("tankMarker", s.tank)
    elseif action == "frame" then
        party.hidden = not s.frame
        if s.frame then party:OnShow() else party:OnHide() end
    elseif action == "paused" then w.addon.settings.set("enabled", not s.paused)
    end
end

local function key(s)
    local parts = {}
    for i, field in ipairs(fields) do parts[i] = tostring(s[field]) end
    return table.concat(parts, "/")
end

local root = { combat = false, role = "TANK", tank = 6, clicked = false, pending = false, hidden = false,
    hideAll = false, keep = false, frame = true, paused = false, edges = {} }
local states, byKey, transitions = { root }, { [key(root)] = root }, 0
for _, s in ipairs(states) do
    for _, action in ipairs(actions) do
        local after = step(s, action)
        if after then
            local id = key(after)
            if not byKey[id] then
                after.edges = {}
                byKey[id], states[#states + 1] = after, after
            end
            s.edges[action] = byKey[id]
            transitions = transitions + 1
        end
    end
end
assert(#states == 1000 and transitions == 10036, ("%d states, %d transitions"):format(#states, transitions))

-- Rules stated apart from the transition function above.
for _, s in ipairs(states) do
    if s.combat then
        assert(not s.edges.click and not s.edges.hide and not s.edges["hide all"], "P1 combat blocks clicks " .. key(s))
        assert(s.edges.restore == s, "P1 combat blocks Show " .. key(s))
        for _, action in ipairs({ "roster", "assign", "role", "tank marker", "frame", "paused" }) do
            local after = s.edges[action]
            assert(after.clicked == s.clicked, "P2 a click lasts until combat ends " .. key(s) .. " > " .. action)
        end
    end
    for action, after in pairs(s.edges) do
        if s.hidden and action ~= "restore" and action ~= "leave" then
            assert(not shown(after), "P3 a manual hide stays " .. key(s) .. " > " .. action)
        end
        if action == "click" then assert(shown(after) == (s.keep and shown(s)), "P4 keep decides " .. key(s)) end
    end
end

local steps, recent = 0, {}
local function check(s)
    local marker, tank = shown(s), member()
    local trace = "P5 " .. table.concat(recent, " > ") .. " expects " .. tostring(marker) .. " in " .. key(s)
    assert((w:marker(tank) or false) == marker, trace)
    if s.combat then
        w.menu = nil
        assert(not tank.button:Click("LeftButton") and not tank.button:Click("RightButton") and not w.menu, trace)
    else
        assert((tank.button.shown or false) == (marker and true), trace)
    end
    if marker and not s.combat then
        assert(tank.button:GetAttribute("marker") == marker and tank.button:GetAttribute("unit") == "party1", trace)
    end
    local others = s.frame and not s.paused and not s.hideAll and healerMarker
    assert((w:marker(3) or false) == others, "another player's marker / " .. trace)
end

local function take(s, action)
    local after = s.edges[action]
    recent[#recent + 1] = action
    if #recent > 12 then table.remove(recent, 1) end
    apply(action, after)
    check(after)
    steps = steps + 1
    return after
end

local function untested(s)
    for _, action in ipairs(actions) do
        if s.edges[action] and not (s.tested and s.tested[action]) then return action end
    end
end

-- Walk one live client through every transition, taking the shortest path to the next untested one.
local function route(from)
    local queue, back = { from }, { [from] = {} }
    for _, s in ipairs(queue) do
        if untested(s) then
            local path = {}
            while back[s].from do
                table.insert(path, 1, back[s].action)
                s = back[s].from
            end
            return path
        end
        for _, action in ipairs(actions) do
            local after = s.edges[action]
            if after and not back[after] then
                back[after] = { from = s, action = action }
                queue[#queue + 1] = after
            end
        end
    end
end

-- A click that Keep ignored or a new marker replaced must leave nothing behind for a later change to reveal.
local function followClick(s, kept)
    if kept then return take(s, "keep") end
    return take(take(s, "tank marker"), "tank marker")
end

local covered, taken, current = 0, {}, root
check(root)
while true do
    local path = route(current)
    if not path then break end
    for _, action in ipairs(path) do current = take(current, action) end
    local action = untested(current)
    current.tested = current.tested or {}
    current.tested[action] = true
    covered, taken[action] = covered + 1, (taken[action] or 0) + 1
    local kept = current.keep
    current = take(current, action)
    if action == "click" then current = followClick(current, kept) end
end
assert(covered == transitions, ("covered %d of %d party marker transitions"):format(covered, transitions))
for _, action in ipairs(actions) do
    local expected = (action == "click" or action == "hide" or action == "hide all") and 12 or 1000
    assert(taken[action] == expected, ("%s covered from %s states"):format(action, tostring(taken[action])))
end
assert(steps == 24184, ("expected 24184 live steps, took %d"):format(steps))
print(("P1-P5: %d party marker states, all %d transitions, %d live steps"):format(#states, transitions, steps))
