local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local expect = client.expect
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

local function timedBuff(unit, spellId, id)
    local aura = buff(unit, spellId, id)
    aura.duration, aura.expirationTime = 120, 120
    return aura
end

local function added(w, ...)
    w:event("UNIT_AURA", "player", { addedAuras = { ... } })
end

local function updated(w, ...)
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { ... } })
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

test("only a readable true player result permits a thank and the drink break still runs", function()
    expectRejectedPlayerCheck(function() return false end)
    expectRejectedPlayerCheck(function() error("simulated player check failure") end)
end)

test("proximity auras skip before reading source or timing", function()
    local spells = {
        465, 643, 740, 1032, 5672, 5677, 6307, 6371, 6372,
        7294, 7804, 7805, 7966, 8072, 8076, 8148, 8156, 8157,
        8162, 8163, 8178, 8182, 8185, 8230, 8250, 8258, 8263,
        8515, 8836, 8918, 8990, 9862, 9863, 10290, 10291, 10292,
        10293, 10298, 10299, 10300, 10301, 10403, 10404, 10405, 10441,
        10460, 10461, 10476, 10477, 10491, 10493, 10494, 10521, 10534,
        10535, 10596, 10598, 10599, 10609, 10612, 10626, 11766, 11767,
        13008, 13159, 13589, 15036, 15108, 15109, 15110, 16191, 17232,
        17355, 17360, 19506, 19726, 19746, 19876, 19888, 19891, 19895,
        19896, 19897, 19898, 19899, 19900, 20043, 20190, 20218, 20905,
        20906, 21791, 23033, 23036, 23574, 23576, 23759, 23760, 23761,
        23762, 24529, 24853, 24907, 24932, 25228, 25360, 25362, 25801,
        25817, 25909, 77747, 407975, 414730, 414760, 420998, 426811, 427086,
        427087, 427088, 427089, 427090, 427091, 427116, 427117, 427118, 427119,
        427120, 427121, 439745, 443464, 449669, 1231903, 1233344, 1288548, 1292142,
        1299346, 1299348, 1302375, 1310725, 1310897, 1319260, 1324542, 1325257,
    }
    local w = world()
    local reads = 0
    local fields = { sourceUnit = "target", duration = 120, expirationTime = 120 }
    local fallback = { __index = function(_, field)
        local value = fields[field]
        if value ~= nil then reads = reads + 1 end
        return value
    end }
    for index, spell in ipairs(spells) do
        local aura = setmetatable(buff(nil, spell, index), fallback)
        w.auras = { aura }
        added(w, aura)
        assert(#w.emotes == 0, ("added proximity spell %d produced %s"):format(spell, w.emotes[1] or ""))
        updated(w, index)
        assert(#w.emotes == 0, ("updated proximity spell %d produced %s"):format(spell, w.emotes[1] or ""))
    end
    assert(reads == 0)

    local aura = buff("target", 1999999, 1)
    w.auras = { aura }
    aura.duration, aura.expirationTime = 0, 120
    added(w, aura)
    updated(w, 1)
    expect(w.emotes)
    aura.duration, aura.expirationTime = 120, 0
    added(w, aura)
    updated(w, 1)
    expect(w.emotes)
    aura.expirationTime = 120
    updated(w, 1)
    expect(w.emotes, "THANK Lin")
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

test("solo and grouped players thank eligible timed buff casters once", function()
    local spells = {
        1243, 1126, 19740, 19742, 20217, 6673, 469, -- Fortitude, Mark, Blessings, and Shouts
        1325968, 1259907, 416863, -- Bloodlust, Drums of War, and Aura Mastery
    }
    for _, spell in ipairs(spells) do
        for _, grouped in ipairs({ false, true }) do
            local w = world({ thankBuffers = true, openWorld = false }, function(clientWorld)
                if grouped then clientWorld.group = "PARTY" end
            end)
            local aura = timedBuff("target", spell, 1)
            aura.isFromPlayerOrPlayerPet = false
            w.auras = { aura }
            if grouped then updated(w, 1) else added(w, aura) end
            expect(w.emotes, "THANK Lin")
            w:advance(3)
            added(w, buff("target", 17))
            expect(w.emotes, "THANK Lin")
        end
    end

    for _, spell in ipairs({ 1325968, 1259907, 416863 }) do
        local w = world()
        w.roster.totem = { "Totem" }
        local aura = buff("target", spell, 1)
        aura.duration, aura.expirationTime = 0, 0
        w.auras = { aura }
        aura.isHelpful = false
        added(w, aura)
        updated(w, 1)
        expect(w.emotes)
        aura.isHelpful, aura.sourceUnit = true, "totem"
        added(w, aura)
        updated(w, 1)
        expect(w.emotes)
        aura.sourceUnit = "target"
        added(w, aura)
        expect(w.emotes, "THANK Lin")
    end
end)

local function restrictField(aura, field, throws)
    if not throws then
        aura[field] = client.secret
        return aura
    end
    aura[field] = nil
    return setmetatable(aura, { __index = function(_, key)
        if key == field then error("restricted aura field") end
    end })
end

local function expectRecoverableField(field, throws, event)
    local touchedSecret = false
    local w = world(nil, function(clientWorld)
        for _, name in ipairs({ "UnitIsUnit", "UnitIsOwnerOrControllerOfUnit", "UnitIsPlayer", "UnitName" }) do
            local read = clientWorld.api[name]
            clientWorld.api[name] = function(...)
                local first, second = ...
                if first == client.secret or second == client.secret then touchedSecret = true end
                return read(...)
            end
        end
    end)
    local function observe(id)
        local aura = restrictField(timedBuff("target", 1243, id), field, throws)
        if field == "sourceUnit" then aura.isHelpful = client.secret end
        w.auras = { aura }
        if event == "added" then added(w, aura) else updated(w, id) end
    end

    observe(91)
    expect(w.emotes)
    combat(w, true)
    observe(74)
    expect(w.emotes)
    w:advance(60)
    w.auras = { timedBuff("target", 1243, 91), timedBuff("focus", 1243, 74) }
    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
    updated(w, 74)
    added(w, w.auras[2])
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
    expect(w.printed)
    assert(not touchedSecret)
end

test("regen resolves secret or throwing fields of added and updated auras by instance ID", function()
    for _, field in ipairs({ "spellId", "duration", "expirationTime", "sourceUnit" }) do
        for _, event in ipairs({ "added", "updated" }) do
            expectRecoverableField(field, false, event)
            expectRecoverableField(field, true, event)
        end
    end
end)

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

test("regen checks deferred auras again for cast eligibility", function()
    for _, sample in ipairs({
        { spell = 1243, expected = "THANK Paz Other" },
        { spell = 1243, helpful = false },
        { spell = 1243, source = "totem" },
        { spell = 465 },
        { spell = 8258 },
        { spell = 1999999, duration = 0 },
        { spell = 1999999, expirationTime = 0 },
        { spell = client.secret },
        { spell = 416863, duration = 0, expirationTime = 0, expected = "THANK Paz Other" },
    }) do
        local w = world()
        w.roster.totem = { "Totem" }
        combat(w, true)
        added(w, buff(client.secret, 1243, 74))
        local aura = timedBuff("focus", 1243, 74)
        w.auras = { aura }
        updated(w, 74)
        w:advance(60)
        aura.spellId, aura.isHelpful, aura.sourceUnit = sample.spell, sample.helpful ~= false, sample.source or "focus"
        aura.duration, aura.expirationTime = sample.duration or 120, sample.expirationTime or 120
        combat(w, false)
        if sample.expected then expect(w.emotes, sample.expected) else expect(w.emotes) end
    end
end)

test("regen thanks the recovered caster once after a combat lookup throws", function()
    local w = world()
    w.roster.party1, w.playerUnits.party1 = { "Paz", "Other" }, true
    combat(w, true)
    restrictedUpdate(w, 74, 74)
    expect(w.emotes)
    w.auras = { buff("target", 1243, 91), buff("party1", 1243, 74) }
    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
    combat(w, false)
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 74 } })
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("regen skips removed, missing and player-controlled buffs after a combat lookup throws", function()
    local w = world()
    combat(w, true)
    restrictedUpdate(w, 71, 72, 73)
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 71 } })
    w.controlledUnits.focus = true
    w.auras = { buff("target", 1243, 71), buff("focus", 1243, 73) }
    combat(w, false)
    w:advance(2)
    expect(w.emotes)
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

test("UnitName targets preserve surnames and strip synthetic realm suffixes", function()
    for _, fields in ipairs({ { "Lin", "Vale" }, { "Lin Vale" }, { "Lin Vale", "" }, { "Lin Vale-TestRealm" } }) do
        local w = world()
        w.roster.target = fields
        w.api.UnitFullName = function() return "Different", "Name" end
        added(w, buff("target"))
        expect(w.emotes, "THANK Lin Vale")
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

report("Thank Buffers security scenarios", 26)
