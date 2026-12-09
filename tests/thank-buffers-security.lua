local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local expect = client.expect
local generator = dofile("tests/generator.lua")
local unavailableAPIs = { false, function() error("restricted") end, function() return client.secret end }

local function world(db, change)
    return client.new(db or { thankBuffers = true }, function(w)
        w.group = nil
        w.roster.target, w.roster.focus = { "Lin" }, { "Paz", "Other" }
        w.playerUnits.target, w.playerUnits.focus = true, true
        if change then change(w) end
    end)
end

local function buff(unit, spellId, id)
    return { isHelpful = true, sourceUnit = unit, spellId = spellId, auraInstanceID = id,
        isFromPlayerOrPlayerPet = true }
end

local function added(w, ...)
    w:event("UNIT_AURA", "player", { addedAuras = { ... } })
end

local combat = client.setCombat

local function restrictedUpdate(w, ...)
    local api = w.api.C_UnitAuras
    local lookup = api.GetAuraDataByAuraInstanceID
    api.GetAuraDataByAuraInstanceID = function() error("restricted") end
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { ... } })
    api.GetAuraDataByAuraInstanceID = lookup
end

local function expectRejectedPlayerCheck(checkPlayer)
    local w = world({ thankBuffers = true, chatTime = false, bannerCountdown = false }, function(grouped)
        grouped.group = "PARTY"
    end)
    local unitIsPlayer = w.api.UnitIsPlayer
    w.api.UnitIsPlayer = checkPlayer
    w.auras = { w:drink() }

    added(w, buff("target"))
    expect(w.emotes)
    expect(w.chat, "PARTY " .. client.hold)
    w:power(100)
    expect(w.chat, "PARTY " .. client.hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)

    w.api.UnitIsPlayer = unitIsPlayer
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin")
end

test("only a readable true player result permits a thank", function()
    expectRejectedPlayerCheck(function() return false end)
end)

test("a failed player check still lets the drink break run", function()
    expectRejectedPlayerCheck(function() error("simulated player check failure") end)
end)

test("an unavailable identity check cannot authorize a thank", function()
    for _, api in ipairs({ "UnitIsUnit", "UnitIsOwnerOrControllerOfUnit", "UnitIsPlayer", "UnitName" }) do
        for _, unavailable in ipairs(unavailableAPIs) do
            local w = world(nil, function(clientWorld) clientWorld.api[api] = unavailable or nil end)
            added(w, buff("target"))
            expect(w.emotes)
        end
    end
    local w = world()
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin")
end)

test("unavailable caster names skip the thank and still announce the drink", function()
    local w = world({ thankBuffers = true, chatTime = false }, function(grouped)
        grouped.group = "PARTY"
        grouped.api.UnitName = nil
    end)
    w.auras = { w:drink() }
    added(w, buff("target"))
    expect(w.emotes)
    expect(w.chat, "PARTY " .. client.hold)
end)

for _, delivery in ipairs({
    { "2b1486c caster ownership", "added", 1 },
    { "8abab25 full solo caster", "added", 5 },
    { "df9941d updated instances", "updated", 5 },
}) do
    test(delivery[1], function()
        local random = generator()
        for shape = 1, delivery[3] do
            local first = ({ "Lin", "Tao", "Paz" })[random(3)]
            local surname = ({ "Vale", "East", "Other" })[random(3)]
            local name = shape == 1 and first or first .. " " .. surname
            local fields = { { first }, { first, surname }, { name }, { name, "" }, { name .. "-TestRealm" } }
            local w = world({ thankBuffers = true, openWorld = false })
            w.roster.target = fields[shape]
            if delivery[3] > 1 then w.api.UnitFullName = function() return "Different", "Name" end end
            local aura = buff("target", 17, random(500))
            w.auras = { aura }
            if delivery[2] == "added" then added(w, aura)
            else w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { aura.auraInstanceID } }) end
            expect(w.emotes, "THANK " .. name)
            w:advance(2 + random(60))
            added(w, buff("target", 1243))
            expect(w.emotes, "THANK " .. name)
        end
    end)
end

for _, source in ipairs({ "hidden added", "hidden updated", "failed lookup" }) do
    for _, result in ipairs({ "helpful", "became readable", "harmful", "removed", "missing", "controlled" }) do
        local interim = result == "became readable" or result == "harmful"
        local fix = source == "failed lookup" and "f6a5ca1" or (interim and "6db3f70" or "2bd6fd8")
        test(fix .. " " .. source .. " buff after combat: " .. result, function()
            local random = generator()
            local w = world()
            local touchedSecret = false
            for _, key in ipairs({ "UnitIsUnit", "UnitIsOwnerOrControllerOfUnit", "UnitIsPlayer", "UnitName" }) do
                local read = w.api[key]
                w.api[key] = function(...)
                    local first, second = ...
                    if first == client.secret or second == client.secret then touchedSecret = true end
                    return read(...)
                end
            end
            local id = random(10000)
            local hidden = buff(client.secret, 1243, id)
            hidden.isHelpful = client.secret
            w.auras = { hidden }
            combat(w, true)
            if source == "hidden added" then added(w, hidden)
            elseif source == "hidden updated" then
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { id } })
            else restrictedUpdate(w, id, id) end
            expect(w.emotes)
            assert(not touchedSecret)
            local recovered = buff("focus", 1243, id)
            if interim then
                w.auras = { recovered }
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { id } })
            end
            w:advance(31 + random(60))
            recovered.isHelpful = result ~= "harmful"
            w.controlledUnits.focus = result == "controlled"
            if result == "removed" then w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { id } }) end
            w.auras = { buff("target", 1243, id + 1), result ~= "missing" and recovered or nil }
            combat(w, false)
            combat(w, false)
            local eligible = result == "helpful" or result == "became readable"
            if eligible then
                expect(w.emotes, "THANK Paz Other")
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { id } })
                added(w, recovered)
            else expect(w.emotes) end
            w:advance(2)
            if eligible then expect(w.emotes, "THANK Paz Other") else expect(w.emotes) end
        end)
    end
end

test("a mixed aura update processes both casters and shares their cooldowns", function()
    local w = world()
    local lin, paz = buff("target", 1243, 10), buff("focus", 1243, 20)
    w.auras = { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { lin }, updatedAuraInstanceIDs = { 10, 20 } })
    assert(#w.emotes == 1)
    w:advance(2)
    local attempts = { unpack(w.emotes) }
    table.sort(attempts)
    expect(attempts, "THANK Lin", "THANK Paz Other")
    w:event("UNIT_AURA", "player", { addedAuras = { paz }, updatedAuraInstanceIDs = { 10 } })
    w:advance(2)
    assert(#w.emotes == 2)
end)

test("a failed out-of-combat lookup and an absent combat aura do not schedule a thank", function()
    local w = world()
    restrictedUpdate(w, 71)
    combat(w, true)
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 72, client.secret } })
    assert(not w.secretInstanceLookup)
    w.auras = { buff("target", 1243, 71), buff("focus", 1243, 72) }
    combat(w, false)
    w:advance(2)
    expect(w.emotes)
end)

test("regen skips nil sources, missing instances and sources that resolve to the player", function()
    local w = world()
    combat(w, true)
    added(w, buff(nil, 1243, 10), buff(client.secret, 1243, 11), buff(client.secret, 1243, 12),
        buff(client.secret, 1243, client.secret))
    w.selfUnits.focus = true
    w.auras = { buff("target", 1243, 10), buff("focus", 1243, 12) }
    combat(w, false)
    w:advance(2)
    expect(w.emotes)
    assert(not w.secretInstanceLookup)
    added(w, w.auras[1])
    expect(w.emotes, "THANK Lin")
end)

test("an unavailable instance lookup skips updated IDs and still handles added auras", function()
    for _, unavailable in ipairs(unavailableAPIs) do
        local w = world(nil, function(clientWorld)
            clientWorld.api.C_UnitAuras.GetAuraDataByAuraInstanceID = unavailable or nil
        end)
        w.auras = { buff("target", 1243, 74) }
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 74 } })
        expect(w.emotes)
        added(w, buff("focus"))
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("combat-queued thanks begin both cooldowns at the attempt even when the API returns false", function()
    local w = world()
    w.emoteResult = false
    combat(w, true)
    added(w, buff("target"), buff("target"))
    w:advance(30)
    expect(w.emotes)
    combat(w, false)
    combat(w, false)
    expect(w.emotes, "THANK Lin")
    added(w, buff("target"), buff("focus"))
    w.serverNow = w.serverNow + 500
    w:advance(1)
    expect(w.emotes, "THANK Lin")
    w:advance(1)
    expect(w.emotes, "THANK Lin", "THANK Paz Other")
    w:advance(297)
    added(w, buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin", "THANK Paz Other")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin", "THANK Paz Other", "THANK Lin")
end)

test("expired combat entries neither delay fresher casters nor start a cooldown", function()
    local w = world()
    w.combat = true
    added(w, buff("target"))
    w:advance(25)
    added(w, buff("target"), buff("focus"))
    expect(w.emotes)
    w:advance(6)
    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
    added(w, buff("target"))
    w:advance(2)
    expect(w.emotes, "THANK Paz Other", "THANK Lin")
end)

test("Thank Buffers honors enable and PvP settings even outside groups and with break zones off", function()
    for _, blocked in ipairs({ "enabled", "thankBuffers", "arena", "pvp" }) do
        local w = world({ thankBuffers = true, dungeons = false, raids = false, openWorld = false })
        local setting = w.option.settings[blocked]
        w.combat = true
        added(w, buff("target"))
        if setting then w:set(blocked, false) else w.zone = blocked end
        added(w, buff("focus"))
        combat(w, false)
        expect(w.emotes)
        if setting then w:set(blocked, true) else w.zone = "none" end
        added(w, buff("focus"))
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("combat end shares the immediate window and the timer pauses for renewed combat", function()
    local w = world()
    added(w, buff("target"))
    combat(w, true)
    added(w, buff("focus"))
    combat(w, false)
    expect(w.emotes, "THANK Lin")
    w:advance(1)
    combat(w, true)
    w:advance(1)
    expect(w.emotes, "THANK Lin")
    combat(w, false)
    expect(w.emotes, "THANK Lin", "THANK Paz Other")
    w:advance(2)
    expect(w.emotes, "THANK Lin", "THANK Paz Other")
end)

test("paced attempts recheck both switches and PvP eligibility", function()
    for _, blocked in ipairs({ "enabled", "thankBuffers", "arena", "pvp" }) do
        local w = world()
        added(w, buff("target"), buff("focus"))
        local setting = w.option.settings[blocked]
        if setting then w:set(blocked, false) else w.zone = blocked end
        w:advance(2)
        expect(w.emotes, "THANK Lin")
        if setting then w:set(blocked, true) else w.zone = "none" end
        w:advance(2)
        expect(w.emotes, "THANK Lin")
        added(w, buff("focus"))
        expect(w.emotes, "THANK Lin", "THANK Paz Other")
    end
end)

test("the queue paces twelve distinct casters with one drain timer at a time", function()
    local w = world()
    local attemptTimes = {}
    local performEmote = w.api.C_ChatInfo.PerformEmote
    w.api.C_ChatInfo.PerformEmote = function(emote, name)
        attemptTimes[#attemptTimes + 1] = w.now
        return performEmote(emote, name)
    end
    local after = w.api.C_Timer.After
    local scheduled = 0
    w.api.C_Timer.After = function(delay, callback)
        scheduled = scheduled + 1
        assert(scheduled == 1)
        after(delay, function()
            scheduled = scheduled - 1
            callback()
        end)
    end
    local expected = {}
    combat(w, true)
    for index = 1, 14 do
        local unit = "raid" .. index
        local name = "Caster" .. string.char(64 + index)
        w.roster[unit], w.playerUnits[unit] = { name }, true
        added(w, buff(unit), buff(unit))
        if index <= 12 then expected[index] = "THANK " .. name end
    end
    expect(w.emotes)
    combat(w, false)
    expect(attemptTimes, w.now)
    w:advance(30)
    expect(w.emotes, unpack(expected))
    for index = 2, #expected do
        local gap = attemptTimes[index] - attemptTimes[index - 1]
        assert(gap >= 2, ("attempts %d and %d were %g seconds apart"):format(index - 1, index, gap))
    end
    assert(scheduled == 0)
end)

test("queued buffs age out while pacing and repeats keep their original arrival time", function()
    local w = world()
    combat(w, true)
    added(w, buff("target"), buff("focus"))
    w:advance(29)
    added(w, buff("focus"))
    w.serverNow = w.serverNow + 500
    combat(w, false)
    expect(w.emotes, "THANK Lin")
    w.serverNow = w.serverNow - 500
    w:advance(2)
    expect(w.emotes, "THANK Lin")
    added(w, buff("focus"))
    expect(w.emotes, "THANK Lin", "THANK Paz Other")
end)

test("reload retains failed caster attempts but starts with an empty queue and pacing window", function()
    local w = world(nil, function(clientWorld) clientWorld.now = 1000 end)
    w.roster.target = { "Lin", "Vale" }
    w.emoteResult = false
    added(w, buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin Vale")
    w:event("PLAYER_LOGOUT")

    local reloadServerNow = w.serverNow + 1
    w = world(w.api.HoldThePullDB, function(reloaded)
        reloaded.serverNow, reloaded.reloading = reloadServerNow, true
        reloaded.roster.party1, reloaded.playerUnits.party1 = { "Tao" }, true
        reloaded.auras = { buff("target"), buff("focus") }
    end)
    w:event("UNIT_AURA", "player", { isFullUpdate = true, addedAuras = w.auras })
    expect(w.emotes)
    w.roster.target = { "Lin Vale" }
    added(w, buff("target"), buff("party1"))
    expect(w.emotes, "THANK Tao")
    w:advance(298)
    added(w, buff("target"))
    expect(w.emotes, "THANK Tao")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Tao", "THANK Lin Vale")
end)

test("reload discards malformed, expired, and future cooldowns", function()
    local w = world({
        thankBuffers = true,
        thankBufferServerCooldowns = {
            ["tao-moonguard"] = 998, ["paz-other"] = 700, ["lin-moonguard"] = 1001,
            ["nan"] = 0 / 0, ["infinite"] = math.huge, ["negative"] = -1,
            ["string"] = "999", ["hidden"] = client.secret, [client.secret] = 999,
            ["UPPERCASE"] = 999, ["placeholder"] = 999, ["name-re alm"] = 999,
            [string.rep("a", 129)] = 999,
        },
    }, function(reloaded)
        reloaded.now, reloaded.serverNow, reloaded.reloading = 50000, 1000, true
        reloaded.roster.party1, reloaded.playerUnits.party1 = { "Tao" }, true
    end)
    local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
    assert(next(saved) == "tao-moonguard" and saved["tao-moonguard"] == 998 and not next(saved, "tao-moonguard"))
    expect(w.emotes)
    added(w, buff("party1"), buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin")
    w:advance(2)
    expect(w.emotes, "THANK Lin", "THANK Paz Other")
end)

test("untagged caster stamps cannot restore a cooldown even if they match server time", function()
    local db = { thankBuffers = true, thankBufferCooldowns = { ["lin-moonguard"] = 1000000 } }
    local w = world(db)
    assert(db.thankBufferCooldowns == nil)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin")
end)

test("8abab25 namesake caster cooldowns use full names across added and updated buffs", function()
    local random = generator()
    for flags = 0, 7 do
        local same, legacy, reverse = flags % 2 == 1, math.floor(flags / 2) % 2 == 1, flags >= 4
        local first = ({ "Lin", "Ada", "Fern" })[random(3)]
        local a, b = first .. " Vale", first .. (same and " Vale" or " West")
        local db = { thankBuffers = true }
        if legacy then db.thankBufferServerCooldowns = { [first:lower() .. "-vale"] = 999998 } end
        local w = world(db)
        w.roster.target, w.roster.focus = { first, "Vale" }, { b }
        local sources = reverse and { "focus", "target" } or { "target", "focus" }
        local expected, seen = {}, {}
        if legacy then seen[a] = true end
        for _, source in ipairs(sources) do
            local name = source == "target" and a or b
            local aura = buff(source, 1243, random(10000))
            w.auras = { aura }
            added(w, aura)
            w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { aura.auraInstanceID } })
            w:advance(2)
            if not seen[name] then expected[#expected + 1], seen[name] = "THANK " .. name, true end
            expect(w.emotes, unpack(expected))
        end
    end
end)

test("a legacy surname cooldown applies only to the matching full name until expiry", function()
    local w = world({ thankBuffers = true, thankBufferServerCooldowns = { ["lin-vale"] = 999998 } })
    w.roster.target, w.roster.focus = { "Lin", "Vale" }, { "Lin", "West" }
    added(w, buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin West")
    w:advance(2)
    w.roster.focus = { "Lin" }
    added(w, buff("focus"))
    expect(w.emotes, "THANK Lin West", "THANK Lin")
    w:advance(295)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin West", "THANK Lin")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin West", "THANK Lin", "THANK Lin Vale")
end)

test("the saved cooldown map stays bounded through a sustained stream and an oversized reload", function()
    local w = world()
    for index = 1, 175 do
        w.roster.target = { "Caster" .. index }
        added(w, buff("target"))
        if index < 175 then w:advance(2) end
    end
    assert(#w.emotes == 175)
    local db = w.api.HoldThePullDB
    local function countActive(saved, now)
        local count = 0
        for _, at in pairs(saved) do
            assert(at <= now and now - at < 300)
            count = count + 1
        end
        return count
    end
    assert(countActive(db.thankBufferServerCooldowns, w.serverNow) == 150)

    for index = 1, 175 do db.thankBufferServerCooldowns["excess" .. index] = w.serverNow end
    local reloaded = world(db, function(nextWorld)
        nextWorld.serverNow, nextWorld.reloading = w.serverNow, true
    end)
    assert(countActive(db.thankBufferServerCooldowns, reloaded.serverNow) == 150)
    expect(reloaded.emotes)
end)

report("Thank Buffers security scenarios", 42)
