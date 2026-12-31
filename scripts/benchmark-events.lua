-- Compare checkouts with python3 scripts/benchmark-suites.py --events BASE HEAD.
local count = tonumber(arg[1] or 4000)
assert(count and count >= 2 and count % 2 == 0, "expected a positive even event count")
local only = arg[2]
local fixtures = os.getenv("HTP_BENCH_FIXTURES") or arg[0]:match("^(.*)/scripts/[^/]+$") or "."

-- Only fixtures come from this directory. The loader compiles the Lua files listed in the checkout's manifest.
local function loadClient()
    local env = setmetatable({}, { __index = _G })
    function env.dofile(path)
        return setfenv(assert(loadfile(fixtures .. "/" .. path)), env)()
    end
    return env.dofile("tests/client.lua")
end

local function heap()
    return collectgarbage("count") * 1024
end

local function collect()
    collectgarbage("collect")
    collectgarbage("collect")
end

local function row(name, n, seconds, allocated, retained, work)
    print(("%s\t%d\t%.4f\t%.2f\t%.2f\t%.2f\t%s"):format(name, n, seconds * 1e6 / n,
        allocated / n, (allocated - retained) / n, retained / n, work))
end

local vm = rawget(_G, "jit")
print("# " .. (vm and vm.version or _VERSION) .. " | fixtures=" .. fixtures)
print("# CPU uses os.clock with normal GC. Heap uses a separate pass with GC stopped.")
print("# Allocated is net Lua heap growth with GC stopped. Reclaimable is bytes freed by full GC.")
print("# Retained is signed heap growth after full GC with the client live. Includes stub API work.")
print("# Work totals include 64 warmup events, the CPU pass, the heap pass and setup unless noted.")
print("case\tevents\tus/event\tallocated_B/event\treclaimable_B/event\tretained_B/event\tverified_work")

-- Fresh fixture loader and addon state on each pass. Start after the mock client APIs exist.
-- Measures TOC file I/O, compilation, initialization, login and entering world with warm OS files.
local matched = false
if not only or only == "cold-load-start" then
    local function cold(memory)
        local client = loadClient()
        local start
        local w = client.new(nil, function()
            collect()
            if memory then collectgarbage("stop") end
            start = memory and heap() or os.clock()
        end)
        local elapsed = (memory and heap() or os.clock()) - start
        local retained
        if memory then
            collectgarbage("restart")
            collect()
            retained = heap() - start
        end
        assert(w.frame.events.UNIT_AURA and w.frame.events.CHAT_MSG_ADDON and w.frame.events.GROUP_ROSTER_UPDATE)
        assert(w.option.settings.breaksEnabled:GetValue() and w.api.SlashCmdList.HTP and #w.registeredCategories == 1)
        return elapsed, retained
    end
    local seconds = cold(false)
    local allocated, retained = cold(true)
    row("cold-load-start", 1, seconds, allocated, retained, "1 ready client")
    matched = true
end

local client = loadClient()
local warmup = 64
local function bench(name, setup, events)
    if only and only ~= name then return end
    matched = true
    events = events or count
    local step, verify = setup()
    local function run(n)
        for i = 1, n do step(i) end
    end
    run(warmup)
    collect()
    local start = os.clock()
    run(events)
    local seconds = os.clock() - start
    verify(warmup + events, false)
    collect()
    collectgarbage("stop")
    local before = heap()
    run(events)
    local allocated = heap() - before
    collectgarbage("restart")
    collect()
    local retained = heap() - before
    local work = verify(warmup + 2 * events, true)
    row(name, events, seconds, allocated, retained, work)
end

local full = { isFullUpdate = true }
local function idleAuras(size, delta)
    local w = client.new()
    for i = 1, size do
        w.auras[i] = { spellId = 1000 + i, name = "Party buff", auraInstanceID = i }
    end
    local reads = 0
    local api = w.api.C_UnitAuras
    local read = api.GetAuraDataByIndex
    function api.GetAuraDataByIndex(...)
        reads = reads + 1
        return read(...)
    end
    local update = { updatedAuraInstanceIDs = { 16 } }
    w:event("UNIT_AURA", "player", full)
    return function(i)
        if delta then w.auras[size].applications = 1 + i % 2 end
        w:event("UNIT_AURA", "player", delta and update or full)
    end, function(n)
        assert(reads == (n + 1) * (size + 1) and #w.chat == 0 and #w.markers == 0)
        return reads .. " indexed reads total"
    end
end
bench("aura-empty", function() return idleAuras(0, false) end)
bench("aura-full-16", function() return idleAuras(16, false) end)
bench("aura-delta-16", function() return idleAuras(16, true) end)

bench("aura-biscuit", function()
    local w = client.new({ shareHold = false, shareDone = false })
    local biscuit = {
        { spellId = 26260, name = "Essen", auraInstanceID = 101 },
        { spellId = 26261, name = "Trinken", auraInstanceID = 102 },
    }
    local empty, added = {}, { addedAuras = biscuit }
    local removed = { removedAuraInstanceIDs = { 101, 102 } }
    local startMessage = w.addon.strings.warningMessage("Mira", "Hold")
    local finishMessage = w.addon.strings.warningMessage("Mira", "Done")
    local messages, banners, sounds = 0, 0, 0
    function w.api.C_ChatInfo.SendChatMessage(message, channel)
        assert(channel == "PARTY" and message == (messages % 2 == 0 and client.hold or client.done))
        messages = messages + 1
    end
    -- Check banners and sounds without storing them, so fixture logs don't count as addon memory.
    w.banners = setmetatable({}, { __newindex = function() end })
    w.warnings = setmetatable({}, { __newindex = function(_, _, message)
        assert(message == (banners % 2 == 0 and startMessage or finishMessage))
        banners = banners + 1
    end })
    setmetatable(w.sounds, { __newindex = function(_, _, sound)
        assert(sound == w.api.SOUNDKIT.RAID_WARNING)
        sounds = sounds + 1
    end })
    return function(i)
        w:advance(12)
        local eating = i % 2 == 1
        w.auras = eating and biscuit or empty
        w:event("UNIT_AURA", "player", eating and added or removed)
    end, function(n)
        assert(messages == n and banners == n and sounds == n and w.blockedCalls == 0
            and #w.banners == 0 and #w.warnings == 0 and #w.sounds == 0)
        return messages .. " Hold/Done lines total"
    end
end)

local function packets(accepted)
    local w = client.new({ holdSound = false, doneSound = false })
    local prefix = accepted and "HoldPull" or "Other"
    local startMessage = w.addon.strings.warningMessage("Lin", "Hold")
    local finishMessage = w.addon.strings.warningMessage("Lin", "Done")
    local payloads, index = {}, 0
    for i = 1, warmup + 2 * count, 2 do
        local id = ("dD%d00000000000000"):format(i)
        payloads[i], payloads[i + 1] = "D3:" .. id .. ":0", "F1:" .. id
    end
    local banners = 0
    -- Check each banner without storing it, so the log doesn't count as addon memory.
    w.banners = setmetatable({}, { __newindex = function() end })
    w.warnings = setmetatable({}, { __newindex = function(_, _, message)
        assert(message == (banners % 2 == 0 and startMessage or finishMessage))
        banners = banners + 1
    end })
    return function()
        w.now = w.now + 12
        index = index + 1
        w:receive(payloads[index], "Lin", "PARTY", prefix)
    end, function(n)
        assert(banners == (accepted and n or 0))
        return banners .. " banners total"
    end
end
bench("packet-hold-done", function() return packets(true) end)
bench("packet-foreign-prefix", function() return packets(false) end)

local function groupClient(raid)
    local slots = raid and 40 or 5
    local w = client.new({ doneSound = false }, function(world)
        world.group = raid and "RAID" or "PARTY"
        world.api.GetNumGroupMembers = function() return slots end
        for i = 2, slots do world.roster[raid and "raid" .. i or "party" .. (i - 1)] = { "Member" .. i } end
    end)
    return w, slots, raid and "raid40" or "party4"
end

bench("packet-duplicate-raid", function()
    local w = groupClient(true)
    w:receive("D3:a1:0", "Member40")
    return function()
        w:receive("D3:a1:0", "Member40")
    end, function(n, finished)
        assert(#w.warnings == 1 and #w.sounds == 1)
        if finished then
            w:receive("F1:a1", "Member40")
            assert(w.warnings[2] == w.addon.strings.warningMessage("Member40", "Done") and #w.sounds == 1)
        end
        return n .. " repeats, 1 paired Hold"
    end
end)

local function roster(raid, changing, busy)
    local w, slots, lastUnit = groupClient(raid)
    local original, substitute = w.roster[lastUnit], { "Substitute" }
    local read, lastSlotReads = w.api.GetUnitName, 0
    function w.api.GetUnitName(unit, ...)
        if unit == lastUnit then lastSlotReads = lastSlotReads + 1 end
        return read(unit, ...)
    end
    local first = busy and 2 or slots
    local peers = slots - first + 1
    for i = first, slots do w:receive("D3:a1:0", "Member" .. i) end
    -- Four Holds fit on screen. The rest go to private chat.
    assert(#w.warnings + #w.printed == peers and #w.sounds == peers)
    return function(i)
        w.roster[lastUnit] = changing and i % 2 == 1 and substitute or original
        w:event("GROUP_ROSTER_UPDATE")
    end, function(_, finished)
        assert(w.roster[lastUnit] == original and #w.warnings + #w.printed == peers)
        -- Finish outside both measured passes so stable rosters keep every receipt open.
        if finished then
            local shown = #w.warnings
            for i = first, slots do
                w:advance(6)
                w:receive("F1:a1", "Member" .. i)
            end
            assert(#w.warnings - shown == peers - (changing and 1 or 0) and #w.sounds == peers)
            for i = 1, #w.warnings - shown do
                assert(w.warnings[shown + i] == w.addon.strings.warningMessage("Member" .. (first + i - 1), "Done"))
            end
        end
        return peers .. " Holds, " .. lastSlotReads .. " last-slot reads total"
    end
end
bench("roster-stable-party", function() return roster(false, false, false) end)
bench("roster-stable-40", function() return roster(true, false, false) end)
bench("roster-churn-40", function() return roster(true, true, false) end)
bench("roster-39-holds", function() return roster(true, false, true) end, math.min(count, 256))
assert(matched, "unknown case: " .. tostring(only))
