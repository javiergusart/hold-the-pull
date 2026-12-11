local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local expect = client.expect
local generator = dofile("tests/generator.lua")
local unavailableAPIs = { false, function() error("restricted") end, function() return client.secret end }

local function world(db, change)
    return client.new(db or { thankBuffers = true }, function(w)
        w.group = nil
        w.roster.target, w.roster.focus = { "Lin", "Vale" }, { "Paz", "Other" }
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

local function deliverBuff(w, aura, isUpdate)
    w.auras = { aura }
    if isUpdate then updated(w, aura.auraInstanceID) else added(w, aura) end
end

local function recordAttemptTimes(w)
    local times = {}
    local performEmote = w.api.C_ChatInfo.PerformEmote
    w.api.C_ChatInfo.PerformEmote = function(emote, name)
        times[#times + 1] = w.now
        return performEmote(emote, name)
    end
    return times
end

local function threeCasters(w)
    w.roster.party1, w.playerUnits.party1 = { "Tao", "East" }, true
    return timedBuff("target", 1243, 10), timedBuff("focus", 1243, 20), timedBuff("party1", 1243, 30)
end

local combat = client.setCombat

local casterGUID, playerGUID = "Player-1-00000001", "Player-1-00000002"
local function playerInfo(name)
    return "Priest", "PRIEST", "Human", "Human", 2, name, "TestRealm"
end

local function mockGUIDLookups(w, overrides, auraID)
    local calls = {}
    local function mock(name, read)
        local override = overrides and overrides[name]
        if override == false then return end
        read = override or read
        return function(...)
            calls[#calls + 1] = name
            return read(...)
        end
    end
    local api = w.api
    api.C_UnitAuras.GetAuraCasterGUID = mock("GetAuraCasterGUID", function(unit, id)
        assert(unit == "player" and id == (auraID or 20))
        return casterGUID
    end)
    api.C_PlayerInfo.GUIDIsPlayer = mock("GUIDIsPlayer", function(guid)
        assert(guid == casterGUID)
        return true
    end)
    api.UnitGUID = mock("UnitGUID", function(unit)
        assert(unit == "player")
        return playerGUID
    end)
    api.GetPlayerInfoByGUID = mock("GetPlayerInfoByGUID", function(guid)
        assert(guid == casterGUID)
        return playerInfo("Lin Vale")
    end)
    api.UnitNameFromGUID = mock("UnitNameFromGUID", function(guid)
        assert(guid == casterGUID)
        return "Paz Other", client.secret
    end)
    return calls
end

test("a missing source shares the full-name cooldown with a readable unit", function()
    local w = world()
    local calls = mockGUIDLookups(w)
    added(w, timedBuff(nil, 1243, 20))
    expect(w.emotes, "THANK Lin Vale")
    expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID")

    added(w, timedBuff("target", 1243, 20))
    expect(w.emotes, "THANK Lin Vale")
    expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID")
end)

test("a secret source queues a full name from the GUID fallback in combat", function()
    local w = world()
    local calls = mockGUIDLookups(w, { GetPlayerInfoByGUID = function() return end })
    local aura = timedBuff(client.secret, 1243, 20)
    w.auras = { aura }
    combat(w, true)
    updated(w, 20)
    expect(w.emotes)
    expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID", "UnitNameFromGUID")

    w.auras = {}
    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
end)

test("readable sources use their unit names and skip GUID lookups even when their names are unavailable", function()
    local w = world()
    local calls = mockGUIDLookups(w)
    added(w, timedBuff("focus", 1243, 20))
    expect(w.emotes, "THANK Paz Other")
    w.roster.target = nil
    added(w, timedBuff("target", 1243, 20))
    w:nextFrame()
    expect(w.emotes, "THANK Paz Other")
    expect(calls)
end)

test("GUID resolution requires a readable aura ID and an eligible aura", function()
    local w = world()
    local calls = mockGUIDLookups(w)
    local harmful = timedBuff(nil, 1243, 20)
    harmful.isHelpful = false
    local passive = timedBuff(nil, 1243, 20)
    passive.expirationTime = 0
    added(w, timedBuff(nil, 1243), timedBuff(nil, 1243, client.secret), timedBuff(nil, 1243, 0),
        timedBuff(nil, 7294, 20), harmful, passive)
    w:nextFrame()
    expect(calls)
    expect(w.emotes)
end)

test("GUID resolution stops at the first unavailable or ineligible identity check", function()
    local function noResult() end
    local checks = {
        { "GetAuraCasterGUID", { noResult } },
        { "GUIDIsPlayer", { noResult, function() return false end, function() return "true" end } },
        { "UnitGUID", { noResult, function() return "" end, function() return casterGUID end } },
    }
    local expected = {}
    for _, check in ipairs(checks) do
        local api, rejected = check[1], check[2]
        expected[#expected + 1] = api
        for _, unavailable in ipairs(unavailableAPIs) do rejected[#rejected + 1] = unavailable end
        for _, replacement in ipairs(rejected) do
            local w = world()
            local calls = mockGUIDLookups(w, { [api] = replacement })
            added(w, timedBuff(nil, 1243, 20))
            w:nextFrame()
            local count = replacement == false and #expected - 1 or #expected
            expect(calls, unpack(expected, 1, count))
            expect(w.emotes)
        end
    end
end)

test("GUID name lookup falls back from invalid names and requires a valid name before thanking", function()
    local w = world()
    for _, invalid in ipairs({ false, "", client.secret, w.api.UNKNOWNOBJECT, "Lin\n" }) do
        local name = invalid or nil
        local calls = mockGUIDLookups(w, {
            GetPlayerInfoByGUID = function() return playerInfo(name) end,
            UnitNameFromGUID = function() return name, "TestRealm" end,
        })
        added(w, timedBuff(nil, 1243, 20))
        w:nextFrame()
        expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID", "UnitNameFromGUID")
        expect(w.emotes)
    end

    mockGUIDLookups(w, { GetPlayerInfoByGUID = false, UnitNameFromGUID = false })
    added(w, timedBuff(nil, 1243, 20))
    expect(w.emotes)
    mockGUIDLookups(w, { GetPlayerInfoByGUID = function() return playerInfo(client.secret) end })
    added(w, timedBuff(nil, 1243, 20))
    expect(w.emotes, "THANK Paz Other")
end)

test("caster property uses only full names from eligible identities", function()
    local random = generator()
    local cases = {
        { name = "player info wins", target = "Lin Vale", primary = "Lin Vale" },
        { name = "complete suffixed player info", target = "Lin Vale", primary = "Lin Vale-TestRealm" },
        { name = "malformed suffix falls back", target = "Paz Other", primary = "Lin-Bad Realm" },
        { name = "complete suffixed fallback", target = "Paz Other", fallback = "Paz Other-TestRealm" },
        { name = "secret player info falls back", target = "Paz Other", primary = client.secret },
        { name = "throwing player info falls back", target = "Paz Other", throw = true },
        { name = "first name falls back", target = "Paz Other", primary = "Lin" },
        { name = "first-name results cannot identify the caster", primary = "Lin", fallback = "Paz" },
        { name = "secret fallback name", fallback = client.secret },
        { name = "secret caster GUID", guid = client.secret },
        { name = "secret player GUID", player = client.secret },
        { name = "self GUID", guid = playerGUID },
        { name = "secret player status", isPlayer = client.secret },
        { name = "non-player GUID", isPlayer = false },
        { name = "readable unit wins", unit = "target", target = "Lin Vale" },
        { name = "split suffixes", unit = "target", first = "Lin-FirstRealm",
            surname = "Vale-SecondRealm", target = "Lin Vale" },
        { name = "secret unit first name", unit = "target", first = client.secret },
        { name = "secret unit surname", unit = "target", surname = client.secret },
        { name = "self unit", unit = "target", self = true },
        { name = "controlled unit", unit = "target", controlled = true },
    }
    for _, case in ipairs(cases) do
        for mode = 0, case.unit and 3 or 7 do
            local inCombat, isUpdate = mode % 4 >= 2, mode % 2 == 1
            local w = world()
            local id = random(10000)
            local source = case.unit or (mode >= 4 and client.secret or nil)
            w.roster.target = { case.first or "Lin", case.surname or "Vale" }
            w.selfUnits.target, w.controlledUnits.target = case.self, case.controlled
            mockGUIDLookups(w, {
                GetAuraCasterGUID = case.guid and function() return case.guid end,
                GUIDIsPlayer = function()
                    if case.isPlayer == nil then return true end
                    return case.isPlayer
                end,
                UnitGUID = case.player and function() return case.player end,
                GetPlayerInfoByGUID = function()
                    if case.throw then error("restricted player info") end
                    return playerInfo(case.primary)
                end,
                UnitNameFromGUID = function() return case.fallback or "Paz Other", client.secret end,
            }, id)
            if inCombat then combat(w, true) end
            local serverNow = w.serverNow
            deliverBuff(w, timedBuff(source, 1243, id), isUpdate)
            if inCombat then
                expect(w.emotes)
                combat(w, false)
            end
            w:nextFrame()
            assert(#w.emotes == (case.target and 1 or 0), case.name .. ", event mode " .. mode)
            local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
            if case.target then
                expect(w.emotes, "THANK " .. case.target)
                assert(saved and saved[case.target:lower()] == serverNow, case.name)
            else
                assert(saved == nil, case.name)
            end
        end
    end
end)

test("a failed GUID lookup creates no new combat recheck for a missing source", function()
    local w = world()
    local calls = mockGUIDLookups(w, { GetAuraCasterGUID = unavailableAPIs[2] })
    local aura = timedBuff(nil, 1243, 20)
    w.auras = { aura }
    combat(w, true)
    added(w, aura)
    expect(calls, "GetAuraCasterGUID")
    expect(w.emotes)

    aura.sourceUnit = "target"
    combat(w, false)
    w:nextFrame()
    expect(w.emotes)
    updated(w, 20)
    expect(w.emotes, "THANK Lin Vale")
end)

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
    expect(w.emotes, "THANK Lin Vale")
end

test("only a readable true player result permits a thank", function()
    expectRejectedPlayerCheck(function() return false end)
end)

test("a failed player check still lets the drink break run", function()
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
    expect(w.emotes, "THANK Lin Vale")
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
    expect(w.emotes, "THANK Lin Vale")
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
            expect(w.emotes, "THANK Lin Vale")
            w:advance(3)
            added(w, buff("target", 17))
            expect(w.emotes, "THANK Lin Vale")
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
        expect(w.emotes, "THANK Lin Vale")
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
    for _, field in ipairs({ "spellId", "duration", "expirationTime", "sourceUnit", "isHelpful" }) do
        for _, event in ipairs({ "added", "updated" }) do
            expectRecoverableField(field, false, event)
            expectRecoverableField(field, true, event)
        end
    end
end)

test("regen rechecks instance 77 when a known caster's identity was restricted", function()
    local restrictions = {
        { "UnitName", function() return client.secret end },
        { "UnitName", function() return "Lin", client.secret end },
        { "UnitName", function() error("restricted name") end },
        { "UnitIsUnit", unavailableAPIs[3] },
        { "UnitIsOwnerOrControllerOfUnit", unavailableAPIs[3] },
        { "UnitIsPlayer", unavailableAPIs[3] },
        { "UnitIsPlayer", unavailableAPIs[2] },
    }
    for _, restriction in ipairs(restrictions) do
        for _, outcome in ipairs({ "recovered", "removed", "missing", "unreadable", "passive" }) do
            local w = world()
            w.roster.party1 = { "Lin", "Vale" }
            w.playerUnits.party1 = true
            local api, unavailable = restriction[1], restriction[2]
            local readable = w.api[api]
            local aura = timedBuff("party1", 1243, 77)
            w.auras = { aura }
            combat(w, true)
            w.api[api] = unavailable
            added(w, aura)
            updated(w, 77)
            expect(w.emotes)

            if outcome ~= "unreadable" then w.api[api] = readable end
            if outcome == "removed" then w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 77 } }) end
            if outcome == "missing" then w.auras = {} end
            if outcome == "passive" then aura.duration = 0 end
            local reads = {}
            local lookup = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
            w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
                reads[#reads + 1] = id
                return lookup(unit, id)
            end
            combat(w, false)
            if outcome == "recovered" then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
            if outcome == "removed" then expect(reads) else expect(reads, 77) end
            w.api[api] = readable
            combat(w, false)
            if outcome == "recovered" then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
        end
    end
end)

test("definitely ineligible combat sources leave no instance to recheck", function()
    local w = world()
    local selfCheck = w.api.UnitIsUnit
    w.api.UnitIsUnit = function(player, source)
        if source == "pet" or source == "totem" then return client.secret end
        return selfCheck(player, source)
    end
    w.playerUnits.pet = true
    combat(w, true)
    local rejected = {}
    for id, source in ipairs({ "player", "pet", "npc", "totem", "" }) do
        rejected[id] = restrictField(timedBuff(source, 1243, id), "isHelpful", false)
    end
    rejected[6] = restrictField(timedBuff(nil, 1243, 6), "isHelpful", true)
    added(w, unpack(rejected))
    w.api.UnitIsUnit = selfCheck
    for id = 1, #rejected do w.auras[id] = timedBuff("target", 1243, id) end
    combat(w, false)
    expect(w.emotes)
    added(w, w.auras[1])
    expect(w.emotes, "THANK Lin Vale")
end)

for _, delivery in ipairs({
    { "2b1486c caster ownership", "added", 1 },
    { "8abab25 full solo caster", "added", 6 },
    { "df9941d updated instances", "updated", 6 },
}) do
    test(delivery[1], function()
        local random = generator()
        for shape = 1, delivery[3] do
            local first = ({ "Lin", "Tao", "Paz" })[random(3)]
            local surname = ({ "Vale", "East", "Other" })[random(3)]
            local name = first .. " " .. surname
            local fields = { { name }, { first, surname }, { name, "" }, { name, surname },
                { first }, { name .. "-TestRealm" } }
            local expected = shape == 5 and {} or { "THANK " .. name }
            local w = world({ thankBuffers = true, openWorld = false })
            w.roster.target = fields[shape]
            if delivery[3] > 1 then w.api.UnitFullName = function() return "Different", "Name" end end
            local aura = buff("target", 17, random(500))
            w.auras = { aura }
            if delivery[2] == "added" then added(w, aura)
            else w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { aura.auraInstanceID } }) end
            expect(w.emotes, unpack(expected))
            w:advance(2 + random(60))
            added(w, buff("target", 1243))
            expect(w.emotes, unpack(expected))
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

test("one mixed aura event thanks three casters in order before it returns", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    w.auras = { lin, paz, tao }
    w:advance(10)
    w:event("UNIT_AURA", "player", { addedAuras = { lin }, updatedAuraInstanceIDs = { 10, 20, 30 } })
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    expect(times, 10, 10, 10)
    w:event("UNIT_AURA", "player", { addedAuras = { paz }, updatedAuraInstanceIDs = { 10, 30 } })
    expect(times, 10, 10, 10)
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
    expect(w.emotes, "THANK Lin Vale")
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

test("the caster cooldown starts at the combat-end attempt even when the API returns false", function()
    local w = world()
    local times = recordAttemptTimes(w)
    w.emoteResult = false
    combat(w, true)
    added(w, buff("target"), buff("target"))
    w:advance(30)
    expect(w.emotes)
    combat(w, false)
    combat(w, false)
    expect(w.emotes, "THANK Lin Vale")
    added(w, buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    expect(times, 30, 30)
    w.serverNow = w.serverNow + 500
    w:advance(299)
    added(w, buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Lin Vale")
    expect(times, 30, 30, 330)
end)

test("emote property retries only after a throw and keeps nonthrowing cooldowns", function()
    local random = generator()
    for _, outcome in ipairs({ "throw", "false", "no return" }) do
        for mode = 0, 3 do
            local inCombat, isUpdate = mode >= 2, mode % 2 == 1
            local w = world()
            local times = {}
            local performEmote = w.api.C_ChatInfo.PerformEmote
            w.api.C_ChatInfo.PerformEmote = function(emote, name)
                times[#times + 1] = w.now
                performEmote(emote, name)
                if #times == 1 then
                    if outcome == "throw" then error("restricted emote") end
                    if outcome == "false" then return false end
                end
            end
            local id, start, delay = random(10000), random(100), random(29)
            w:advance(start)
            if inCombat then combat(w, true) end
            deliverBuff(w, buff("target", 1243, id), isUpdate)
            if inCombat then
                expect(times)
                w:advance(delay)
                combat(w, false)
            end
            local firstAt, firstServerAt = w.now, w.serverNow
            expect(times, firstAt)
            local db = w.api.HoldThePullDB
            local threw = outcome == "throw"
            if threw then
                assert(db.thankBufferServerCooldowns == nil)
            else
                assert(db.thankBufferServerCooldowns["lin vale"] == firstServerAt)
            end

            w:advance(delay)
            deliverBuff(w, buff("target", 1243, id + 1), not isUpdate)
            local cooldownAt = firstAt
            if threw then
                cooldownAt = w.now
                expect(times, firstAt, cooldownAt)
                assert(db.thankBufferServerCooldowns["lin vale"] == w.serverNow)
            else
                expect(times, firstAt)
                assert(db.thankBufferServerCooldowns["lin vale"] == firstServerAt)
            end

            local attempts = #times
            w:advance(cooldownAt + 299 - w.now)
            deliverBuff(w, buff("target", 1243, id + 2), isUpdate)
            assert(#times == attempts)
            w:advance(1)
            deliverBuff(w, buff("target", 1243, id + 3), not isUpdate)
            assert(#times == attempts + 1 and times[#times] == cooldownAt + 300)
            local expected = { "THANK Lin Vale", "THANK Lin Vale" }
            if threw then expected[3] = "THANK Lin Vale" end
            expect(w.emotes, unpack(expected))
        end
    end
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
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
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

test("combat end thanks a new caster even after a same-frame thank", function()
    local w = world()
    added(w, buff("target"))
    combat(w, true)
    added(w, buff("focus"))
    expect(w.emotes, "THANK Lin Vale")
    combat(w, false)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    combat(w, true)
    w.roster.focus = { "Tao", "East" }
    added(w, buff("focus"))
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    combat(w, false)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
end)

test("combat end immediately thanks confirmed and recovered casters in order", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    added(w, lin)
    combat(w, true)
    added(w, paz, buff(client.secret, 1243, 30))
    expect(w.emotes, "THANK Lin Vale")
    w.auras = { lin, paz, tao }
    combat(w, false)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    expect(times, 0, 0, 0)
    combat(w, true)
    updated(w, 10, 20, 30)
    combat(w, false)
    expect(times, 0, 0, 0)
end)

test("separate aura events thank three casters in the same frame", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    w.auras = { lin, paz, tao }
    w:advance(17)
    updated(w, 20)
    expect(w.emotes, "THANK Paz Other")
    added(w, tao)
    expect(w.emotes, "THANK Paz Other", "THANK Tao East")
    updated(w, 10)
    expect(w.emotes, "THANK Paz Other", "THANK Tao East", "THANK Lin Vale")
    expect(times, 17, 17, 17)
    updated(w, 10, 20, 30)
    expect(times, 17, 17, 17)
end)

test("Retribution Aura leaves the paladin eligible for a later Blessing of Wisdom refresh", function()
    for _, gaps in ipairs({ { 44.428 }, { 121.886, 68.653, 221.773, 25.327, 4.828 } }) do
        local w = world()
        local times = recordAttemptTimes(w)
        local retribution = buff("focus", 7294, 10)
        retribution.duration, retribution.expirationTime = 0, 0
        added(w, retribution)
        local mageAt
        if #gaps > 1 then
            for i = 1, #gaps - 2 do
                w:advance(gaps[i])
                added(w, retribution)
            end
            w:advance(gaps[#gaps - 1])
            mageAt = w.now
            local intellect = timedBuff("target", 1460, 20)
            intellect.duration, intellect.expirationTime = 3600, mageAt + 3600
            w.auras = { intellect }
            updated(w, 20)
            expect(w.emotes, "THANK Lin Vale")
        end
        w:advance(gaps[#gaps])
        local wisdom = timedBuff("focus", 19742, 30)
        wisdom.duration, wisdom.expirationTime = 3600, w.now + 3600
        w.auras = { wisdom }
        updated(w, 30)
        if #gaps > 1 then
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
            expect(times, mageAt, w.now)
        else
            expect(w.emotes, "THANK Paz Other")
            expect(times, w.now)
        end
    end
end)

test("an active Blessing can be thanked when its caster becomes readable on the next frame", function()
    for _, delivery in ipairs({ "added", "updated" }) do
        local unavailable = { "source", "secret source", "name", "placeholder", "first name", "secret surname" }
        for _, missing in ipairs(unavailable) do
            local w = world()
            local times = recordAttemptTimes(w)
            local intellect = timedBuff("target", 1460, 10)
            local wisdom = timedBuff("focus", 19742, 20)
            w.auras = { intellect, wisdom }
            added(w, intellect)
            if missing == "source" then wisdom.sourceUnit = nil end
            if missing == "secret source" then wisdom.sourceUnit = client.secret end
            if missing == "name" then w.roster.focus = nil end
            if missing == "placeholder" then w.roster.focus = { w.api.UNKNOWNOBJECT } end
            if missing == "first name" then w.roster.focus = { "Paz" } end
            if missing == "secret surname" then w.roster.focus = { "Paz", client.secret } end
            if delivery == "added" then added(w, wisdom) else updated(w, 20) end
            expect(w.emotes, "THANK Lin Vale")

            w.auras[2], w.roster.focus = timedBuff("focus", 19742, 20), { "Paz", "Other" }
            w:nextFrame()
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
            expect(times, 0, w.now)
            updated(w, 20)
            w:nextFrame()
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
        end
    end
end)

test("Bloodlust, Drums of War and Aura Mastery retry a briefly unreadable caster", function()
    for _, spell in ipairs({ 1325968, 1259907, 416863 }) do
        for _, expires in ipairs({ 120, 0, 0.01 }) do
            local w = world()
            local aura = timedBuff(nil, spell, 20)
            aura.expirationTime = expires
            w.auras = { aura }
            added(w, aura)
            expect(w.emotes)

            aura.sourceUnit = "focus"
            w:nextFrame()
            if expires == 0.01 then
                expect(w.emotes)
            else
                expect(w.emotes, "THANK Paz Other")
            end
        end
    end
end)

test("a caster recheck skips buffs removed or expired during the frame and stops after one try", function()
    local outcomes = { "removed", "missing", "expired", "replaced", "disabled", "combat", "unreadable", "late" }
    for _, outcome in ipairs(outcomes) do
        local w = world()
        if outcome == "late" then
            local after = w.api.C_Timer.After
            w.api.C_Timer.After = function(delay, callback) after(delay == 0 and 2 or delay, callback) end
        end
        local aura = timedBuff(nil, 19742, 20)
        w.auras = { aura }
        added(w, aura)
        expect(w.emotes)

        if outcome == "removed" then w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 20 } }) end
        if outcome == "missing" then w.auras = {} end
        if outcome == "expired" then aura.expirationTime = 0.01 end
        if outcome == "replaced" then aura.spellId = 20217 end
        if outcome == "disabled" then w:set("thankBuffers", false) end
        if outcome == "combat" then combat(w, true) end
        if outcome ~= "unreadable" then aura.sourceUnit = "focus" end
        w:nextFrame()
        expect(w.emotes)

        aura.sourceUnit = "focus"
        if outcome == "combat" then combat(w, false) end
        w:advance(2)
        expect(w.emotes)
    end
end)

test("immediate aura attempts recheck both switches and PvP eligibility", function()
    for _, blocked in ipairs({ "enabled", "thankBuffers", "arena", "pvp" }) do
        local w = world()
        added(w, buff("target"))
        local setting = w.option.settings[blocked]
        if setting then w:set(blocked, false) else w.zone = blocked end
        added(w, buff("focus"))
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale")
        if setting then w:set(blocked, true) else w.zone = "none" end
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale")
        added(w, buff("focus"))
        expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    end
end)

test("a same-frame burst thanks all distinct casters in their aura event or at combat end", function()
    for _, mode in ipairs({ "single event", "same-frame events", "combat" }) do
        local w = world()
        local buffs, expected = {}, {}
        if mode == "combat" then combat(w, true) end
        for index = 1, 40 do
            local unit, name = "raid" .. index, "Caster" .. index .. " Vale"
            w.roster[unit], w.playerUnits[unit] = { name }, true
            local aura = timedBuff(unit, 1243, index)
            buffs[#buffs + 1], buffs[#buffs + 2] = aura, aura
            expected[index] = "THANK " .. name
            if mode == "same-frame events" then
                added(w, aura, aura)
                expect(w.emotes, unpack(expected))
            end
        end
        if mode ~= "same-frame events" then added(w, unpack(buffs)) end
        if mode == "combat" then
            expect(w.emotes)
            w:advance(30)
            combat(w, false)
        end
        expect(w.emotes, unpack(expected))
        added(w, unpack(buffs))
        w:advance(30)
        expect(w.emotes, unpack(expected))
    end
end)

test("combat repeats retain their original age and the 30-second boundary", function()
    for _, age in ipairs({ 30, 31 }) do
        local w = world()
        combat(w, true)
        added(w, buff("target"))
        w:advance(29)
        added(w, buff("target"), buff("focus"))
        w.serverNow = w.serverNow + 500
        w:advance(age - 29)
        combat(w, false)
        if age == 30 then
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
        else
            expect(w.emotes, "THANK Paz Other")
            added(w, buff("target"))
            expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
        end
    end
end)

test("combat rechecks at most twelve unknown aura IDs without limiting confirmed casters", function()
    for _, restriction in ipairs({ "hidden source", "failed lookup" }) do
        local w = world()
        local times = recordAttemptTimes(w)
        local expected, expectedTimes = {}, {}
        combat(w, true)
        for index = 1, 27 do
            local unit, name = "raid" .. index, "Caster" .. index .. " Vale"
            w.roster[unit], w.playerUnits[unit] = { name }, true
            local aura = timedBuff(unit, 1243, index)
            if index <= 14 then
                added(w, aura, aura)
            elseif restriction == "hidden source" then
                local hidden = timedBuff(client.secret, 1243, index)
                added(w, hidden, hidden)
            else
                restrictedUpdate(w, index, index)
            end
            w.auras[index] = aura
            if index <= 26 then expected[index], expectedTimes[index] = "THANK " .. name, 30 end
        end
        expect(w.emotes)
        w:advance(30)
        combat(w, false)
        expect(w.emotes, unpack(expected))
        expect(times, unpack(expectedTimes))
        w:advance(30)
        expect(times, unpack(expectedTimes))
    end
end)

test("three refreshed casters stay on their original five-minute cooldowns", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    w.auras = { lin, paz, tao }
    updated(w, 30, 20, 10)
    expect(w.emotes, "THANK Tao East", "THANK Paz Other", "THANK Lin Vale")
    added(w, lin, paz, tao)
    updated(w, 30, 20, 10)
    expect(times, 0, 0, 0)
    w:advance(299)
    updated(w, 10, 20, 30)
    expect(times, 0, 0, 0)
    w:advance(1)
    updated(w, 10, 20, 30)
    expect(w.emotes, "THANK Tao East", "THANK Paz Other", "THANK Lin Vale",
        "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    expect(times, 0, 0, 0, 300, 300, 300)
end)

test("reload retains cooldowns after a false emote return and discards unattempted combat entries", function()
    local w = world(nil, function(clientWorld) clientWorld.now = 1000 end)
    w.roster.target = { "Lin", "Vale" }
    w.emoteResult = false
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin Vale")
    combat(w, true)
    added(w, buff("focus"))
    expect(w.emotes, "THANK Lin Vale")
    w:event("PLAYER_LOGOUT")

    local reloadServerNow = w.serverNow + 1
    w = world(w.api.HoldThePullDB, function(reloaded)
        reloaded.serverNow, reloaded.reloading = reloadServerNow, true
        reloaded.roster.party1, reloaded.playerUnits.party1 = { "Tao", "East" }, true
        reloaded.auras = { buff("target"), buff("focus") }
    end)
    w:event("UNIT_AURA", "player", { isFullUpdate = true, addedAuras = w.auras })
    combat(w, false)
    expect(w.emotes)
    w.roster.target = { "Lin Vale" }
    added(w, buff("target"), buff("party1"), buff("focus"))
    expect(w.emotes, "THANK Tao East", "THANK Paz Other")
    w:advance(298)
    added(w, buff("target"))
    expect(w.emotes, "THANK Tao East", "THANK Paz Other")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Tao East", "THANK Paz Other")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Tao East", "THANK Paz Other", "THANK Lin Vale")
end)

test("reload waits for a full five minutes across floored server ticks", function()
    local function floorServerTime(w)
        w.api.GetServerTime = function() return math.floor(w.serverNow) end
    end
    local first = world(nil, function(w)
        w.now, w.serverNow = 1000, 1000000.90
        floorServerTime(w)
    end)
    added(first, buff("target"))
    expect(first.emotes, "THANK Lin Vale")
    local db = first.api.HoldThePullDB
    assert(db.thankBufferServerCooldowns["lin vale"] == 1000000)

    for _, savedKey in ipairs({ "lin vale", "lin-vale" }) do
        for _, reloadAt in ipairs({ 1000001, 1000300.75 }) do
            local reloaded = world({ thankBuffers = true, thankBufferServerCooldowns = {
                [savedKey] = db.thankBufferServerCooldowns["lin vale"],
            } }, function(w)
                w.now, w.serverNow, w.reloading = 50000, reloadAt, true
                floorServerTime(w)
            end)
            reloaded:advance(math.max(0, 1000300 - reloadAt))
            added(reloaded, buff("target"))
            expect(reloaded.emotes)
            reloaded:advance(1000300.99 - reloaded.serverNow)
            added(reloaded, buff("target"))
            expect(reloaded.emotes)
            reloaded:advance(1000301 - reloaded.serverNow)
            added(reloaded, buff("target"))
            expect(reloaded.emotes, "THANK Lin Vale")
        end
    end
end)

test("reload discards malformed, expired, and future cooldowns", function()
    local w = world({
        thankBuffers = true,
        thankBufferServerCooldowns = {
            ["tao-east"] = 998, ["paz-other"] = 699, ["lin-moonguard"] = 1001,
            ["lin"] = 999, ["nan"] = 0 / 0, ["infinite"] = math.huge, ["negative"] = -1,
            ["string"] = "999", ["fractional"] = 999.5, ["hidden"] = client.secret, [client.secret] = 999,
            ["UPPERCASE"] = 999, ["placeholder"] = 999, ["name-re alm"] = 999,
            [string.rep("a", 129)] = 999,
        },
    }, function(reloaded)
        reloaded.now, reloaded.serverNow, reloaded.reloading = 50000, 1000, true
        reloaded.roster.party1, reloaded.playerUnits.party1 = { "Tao", "East" }, true
    end)
    local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
    assert(next(saved) == "tao-east" and saved["tao-east"] == 998 and not next(saved, "tao-east"))
    expect(w.emotes)
    added(w, buff("party1"), buff("target"), buff("focus"))
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
end)

test("untagged caster stamps cannot restore a cooldown even if they match server time", function()
    local db = { thankBuffers = true, thankBufferCooldowns = { ["lin-vale"] = 1000000 } }
    local w = world(db)
    assert(db.thankBufferCooldowns == nil)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin Vale")
end)

test("namesake caster identity requires a full name and survives combat and reload", function()
    local random = generator()
    for mode = 0, 7 do
        local first = ({ "Lin", "Ada", "Fern" })[random(3)]
        local names = { first .. " Vale", first .. " West" }
        local units = { "target", "focus" }
        local guids = { casterGUID, "Player-1-00000003" }
        local id = random(10000)
        local queue, isUpdate, reverse = mode % 2 == 1, mode % 4 >= 2, mode >= 4
        local guidCaster, primary, fallback
        local w = world()
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function() return guids[guidCaster] end,
            GUIDIsPlayer = function(guid) return guid == guids[guidCaster] end,
            GetPlayerInfoByGUID = function() return playerInfo(primary) end,
            UnitNameFromGUID = function() return fallback end,
        })
        local function nextBuff(source)
            id = id + 1
            deliverBuff(w, timedBuff(source, 1243, id), isUpdate)
        end
        if queue then combat(w, true) end
        for caster = 1, 2 do
            w.roster[units[caster]] = { first }
            guidCaster, primary, fallback = caster, first, first
            nextBuff(nil)
            nextBuff(units[caster])
        end
        w:advance(1)
        if queue then
            w.auras = {}
            combat(w, false)
        end
        expect(w.emotes)

        local order = reverse and { 2, 1 } or { 1, 2 }
        if queue then combat(w, true) end
        for _, caster in ipairs(order) do
            guidCaster, primary, fallback = caster, first, names[caster]
            w.roster[units[caster]] = { names[caster] }
            nextBuff(nil)
            nextBuff(units[caster])
        end
        if queue then
            expect(w.emotes)
            combat(w, false)
        end
        local earlier, later = "THANK " .. names[order[1]], "THANK " .. names[order[2]]
        expect(w.emotes, earlier, later)

        w = world(w.api.HoldThePullDB, function(reloaded)
            reloaded.serverNow, reloaded.reloading = w.serverNow + 1, true
            reloaded.roster.target, reloaded.roster.focus = { names[1] }, { names[2] }
        end)
        nextBuff("target")
        nextBuff("focus")
        expect(w.emotes)
        w:advance(300)
        nextBuff(units[order[2]])
        nextBuff(units[order[1]])
        expect(w.emotes, later, earlier)
    end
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
    expect(w.emotes, "THANK Lin West")
    w:advance(295)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin West")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin West")
    w:advance(1)
    added(w, buff("target"))
    expect(w.emotes, "THANK Lin West", "THANK Lin Vale")
end)

test("compound surnames retain their full target and cooldown across save formats", function()
    for _, key in ipairs({ "lin-devale", "lin de vale" }) do
        local w = world({ thankBuffers = true, thankBufferServerCooldowns = { [key] = 999998 } })
        w.roster.target, w.roster.focus = { "Lin", "De Vale" }, { "Lin De West" }
        added(w, buff("target"), buff("focus"))
        expect(w.emotes, "THANK Lin De West")
        w:advance(299)
        added(w, buff("target"))
        expect(w.emotes, "THANK Lin De West", "THANK Lin De Vale")
    end
end)

test("a crowd of 175 casters can be thanked at once and keeps all its cooldowns across reload", function()
    local w = world()
    local auras, names = {}, {}
    for index = 1, 175 do
        local unit, name = "raid" .. index, "Caster " .. index
        w.roster[unit], w.playerUnits[unit] = { name }, true
        auras[index], names[index] = timedBuff(unit, 1243, index), "THANK " .. name
    end
    added(w, unpack(auras))
    expect(w.emotes, unpack(names))
    local db = w.api.HoldThePullDB
    local function checkSaved(saved, now)
        for index = 1, 175 do
            assert(saved["caster " .. index] == now)
        end
    end
    checkSaved(db.thankBufferServerCooldowns, w.serverNow)

    local reloaded = world(db, function(nextWorld)
        nextWorld.serverNow, nextWorld.reloading = w.serverNow + 1, true
        nextWorld.roster, nextWorld.playerUnits = w.roster, w.playerUnits
    end)
    checkSaved(db.thankBufferServerCooldowns, w.serverNow)
    reloaded:advance(298)
    added(reloaded, unpack(auras))
    expect(reloaded.emotes)
    added(reloaded, buff("target"))
    expect(reloaded.emotes, "THANK Lin Vale")
    reloaded:advance(1)
    added(reloaded, auras[175])
    expect(reloaded.emotes, "THANK Lin Vale")
    reloaded:advance(1)
    added(reloaded, auras[175])
    expect(reloaded.emotes, "THANK Lin Vale", "THANK Caster 175")
    local saved = db.thankBufferServerCooldowns
    assert(saved["caster 1"] == nil and saved["caster 175"] == reloaded.serverNow)
end)

test("a sustained stream expires old cooldowns and reload restores more than 150 active casters", function()
    local w = world()
    for index = 1, 175 do
        w.roster.target = { "Caster" .. index, "Vale" }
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

    for index = 1, 175 do
        w.roster.target = { "Recent" .. index, "Vale" }
        added(w, buff("target"))
    end
    assert(#w.emotes == 350)
    assert(countActive(db.thankBufferServerCooldowns, w.serverNow) == 325)
    local reloaded = world(db, function(nextWorld)
        nextWorld.serverNow, nextWorld.reloading = w.serverNow, true
    end)
    assert(countActive(db.thankBufferServerCooldowns, reloaded.serverNow) == 325)
    for index = 1, 175 do
        reloaded.roster.target = { "Recent" .. index, "Vale" }
        added(reloaded, buff("target"))
    end
    expect(reloaded.emotes)
    reloaded:advance(300)
    added(reloaded, buff("target"))
    expect(reloaded.emotes)
    reloaded:advance(1)
    added(reloaded, buff("target"))
    expect(reloaded.emotes, "THANK Recent175 Vale")
    assert(countActive(db.thankBufferServerCooldowns, reloaded.serverNow) == 1)
end)

report("Thank Buffers security scenarios", 69)
