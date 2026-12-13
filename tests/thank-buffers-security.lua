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

local function timedBuff(w, unit, spellId, id)
    local aura = buff(unit, spellId, id)
    aura.duration, aura.expirationTime = 120, w.now + 120
    return aura
end

local function added(w, ...)
    w.auras = { ... }
    w:event("UNIT_AURA", "player", { addedAuras = w.auras })
end

local function applyBuff(w, unit, id)
    added(w, timedBuff(w, unit, 1243, id))
end

local function updated(w, ...)
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { ... } })
end

local function deliverBuff(w, aura, isUpdate)
    if not isUpdate then return added(w, aura) end
    w.auras = { aura }
    updated(w, aura.auraInstanceID)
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
    return timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20), timedBuff(w, "party1", 1243, 30)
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
            if name == "UnitGUID" and (...) ~= "player" then return end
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
    added(w, timedBuff(w, nil, 1243, 20))
    expect(w.emotes, "THANK Lin Vale")
    expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID")

    w:advance(2)
    applyBuff(w, "target", 21)
    expect(w.emotes, "THANK Lin Vale")
    expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID")
end)

test("a secret source uses the GUID fallback only after combat", function()
    local w = world()
    local calls = mockGUIDLookups(w, { GetPlayerInfoByGUID = function() return end })
    local aura = timedBuff(w, client.secret, 1243, 20)
    combat(w, true)
    w.auras = { aura }
    updated(w, 20)
    expect(w.emotes)
    expect(calls)

    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
    expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID", "UnitNameFromGUID")
end)

test("readable names skip GUID lookups and missing names only retry identity", function()
    local w = world()
    local calls = mockGUIDLookups(w, nil, 21)
    added(w, timedBuff(w, "focus", 1243, 20))
    expect(w.emotes, "THANK Paz Other")
    expect(calls)
    w.roster.target = nil
    applyBuff(w, "target", 21)
    w:advance(6)
    expect(w.emotes, "THANK Paz Other")
    assert(#calls > 0)
    for _, call in ipairs(calls) do assert(call == "GetAuraCasterGUID") end
end)

test("GUID resolution requires a readable aura ID and an eligible aura", function()
    local w = world()
    local calls = mockGUIDLookups(w)
    local harmful = timedBuff(w, nil, 1243, 20)
    harmful.isHelpful = false
    local passive = timedBuff(w, nil, 1243, 21)
    passive.expirationTime = 0
    added(w, timedBuff(w, nil, 1243), timedBuff(w, nil, 1243, client.secret), timedBuff(w, nil, 1243, 0),
        timedBuff(w, nil, 7294, 22), harmful, passive)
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
            added(w, timedBuff(w, nil, 1243, 20))
            local count = replacement == false and #expected - 1 or #expected
            expect(calls, unpack(expected, 1, count))
            w:advance(6)
            expect(w.emotes)
        end
    end
end)

test("GUID name lookup falls back from invalid names and requires a valid name before thanking", function()
    for _, invalid in ipairs({ false, "", client.secret, "Placeholder", "Lin\n" }) do
        local w = world()
        local name = invalid or nil
        local calls = mockGUIDLookups(w, {
            GetPlayerInfoByGUID = function() return playerInfo(name) end,
            UnitNameFromGUID = function() return name, "TestRealm" end,
        })
        added(w, timedBuff(w, nil, 1243, 20))
        expect(calls, "GetAuraCasterGUID", "GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID", "UnitNameFromGUID")
        w:advance(6)
        expect(w.emotes)
    end

    local w = world()
    mockGUIDLookups(w, { GetPlayerInfoByGUID = false, UnitNameFromGUID = false })
    added(w, timedBuff(w, nil, 1243, 20))
    w:advance(6)
    expect(w.emotes)
    mockGUIDLookups(w, { GetPlayerInfoByGUID = function() return playerInfo(client.secret) end }, 21)
    added(w, timedBuff(w, nil, 1243, 21))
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
            deliverBuff(w, timedBuff(w, source, 1243, id), isUpdate)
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

test("combat leaves the aura and its caster unread until the active buff can be checked", function()
    local w = world()
    local reads = 0
    local hidden = setmetatable({}, { __index = function()
        reads = reads + 1
        error("combat aura field")
    end })
    local calls = mockGUIDLookups(w)
    combat(w, true)
    w.aurasSecret = true
    added(w, hidden)
    updated(w, 20)
    w:advance(31)
    assert(reads == 0)
    expect(calls)
    expect(w.emotes)

    w.aurasSecret = false
    w.auras = { timedBuff(w, "target", 1243, 20) }
    combat(w, false)
    expect(w.emotes, "THANK Lin Vale")
    expect(calls)
end)

local function expectRejectedPlayerCheck(checkPlayer)
    local w = world({ thankBuffers = true, chatTime = false, bannerCountdown = false }, function(grouped)
        grouped.group = "PARTY"
    end)
    local unitIsPlayer = w.api.UnitIsPlayer
    w.api.UnitIsPlayer = checkPlayer
    added(w, w:drink(), timedBuff(w, "target", 1243, 20))
    expect(w.emotes)
    expect(w.chat, "PARTY " .. client.hold)
    w:power(100)
    expect(w.chat, "PARTY " .. client.hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)

    w.api.UnitIsPlayer = unitIsPlayer
    applyBuff(w, "target", 21)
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
        added(w, aura)
        assert(#w.emotes == 0, ("added proximity spell %d produced %s"):format(spell, w.emotes[1] or ""))
        updated(w, index)
        assert(#w.emotes == 0, ("updated proximity spell %d produced %s"):format(spell, w.emotes[1] or ""))
    end
    assert(reads == 0)

    local aura = buff("target", 1999999, #spells + 1)
    aura.duration, aura.expirationTime = 0, 120
    added(w, aura)
    updated(w, aura.auraInstanceID)
    expect(w.emotes)
    aura.duration, aura.expirationTime = 120, 0
    added(w, aura)
    updated(w, aura.auraInstanceID)
    expect(w.emotes)
    aura.expirationTime = 120
    updated(w, aura.auraInstanceID)
    expect(w.emotes, "THANK Lin Vale")
end)

test("an unavailable identity check cannot authorize a thank", function()
    for _, api in ipairs({ "UnitIsUnit", "UnitIsOwnerOrControllerOfUnit", "UnitIsPlayer", "UnitName" }) do
        for _, unavailable in ipairs(unavailableAPIs) do
            local w = world(nil, function(clientWorld) clientWorld.api[api] = unavailable or nil end)
            applyBuff(w, "target", 20)
            expect(w.emotes)
        end
    end
    local w = world()
    applyBuff(w, "target", 20)
    expect(w.emotes, "THANK Lin Vale")
end)

test("unavailable caster names skip the thank and still announce the drink", function()
    local w = world({ thankBuffers = true, chatTime = false }, function(grouped)
        grouped.group = "PARTY"
        grouped.api.UnitName = nil
    end)
    added(w, w:drink(), timedBuff(w, "target", 1243, 20))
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
            local aura = timedBuff(w, "target", spell, 1)
            aura.isFromPlayerOrPlayerPet = false
            deliverBuff(w, aura, grouped)
            expect(w.emotes, "THANK Lin Vale")
            w:advance(3)
            applyBuff(w, "target", 2)
            expect(w.emotes, "THANK Lin Vale")
        end
    end

    for _, spell in ipairs({ 1325968, 1259907, 416863 }) do
        local w = world()
        w.roster.totem = { "Totem" }
        local aura = buff("target", spell, 1)
        aura.duration, aura.expirationTime = 0, 0
        aura.isHelpful = false
        added(w, aura)
        updated(w, 1)
        expect(w.emotes)
        aura.isHelpful, aura.sourceUnit, aura.auraInstanceID = true, "totem", 2
        added(w, aura)
        updated(w, 2)
        expect(w.emotes)
        aura.sourceUnit, aura.auraInstanceID = "target", 3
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
        local aura = restrictField(timedBuff(w, "target", 1243, id), field, throws)
        deliverBuff(w, aura, event == "updated")
    end

    observe(91)
    expect(w.emotes)
    combat(w, true)
    observe(74)
    expect(w.emotes)
    w:advance(60)
    w.auras = { timedBuff(w, "focus", 1243, 74) }
    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
    updated(w, 74)
    added(w, w.auras[1])
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
    expect(w.printed)
    assert(not touchedSecret)
end

test("unreadable aura fields never reach unit APIs and regen handles the active buff", function()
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
            local aura = timedBuff(w, "party1", 1243, 77)
            combat(w, true)
            w.api[api] = unavailable
            added(w, aura)
            updated(w, 77)
            expect(w.emotes)

            if outcome ~= "unreadable" then w.api[api] = readable end
            if outcome == "removed" or outcome == "missing" then w.auras = {} end
            if outcome == "removed" then w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 77 } }) end
            if outcome == "passive" then aura.duration = 0 end
            combat(w, false)
            w:advance(6)
            if outcome == "recovered" then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
        end
    end
end)

test("regen rejects self, pets, controlled units and non-player sources", function()
    local w = world()
    w.roster.pet, w.playerUnits.pet = { "Pet", "Vale" }, true
    w.roster.player = { "Mira", "Vale" }
    w.roster.npc = { "Guard", "Vale" }
    w.controlledUnits.focus = true
    combat(w, true)
    local rejected = {}
    for id, source in ipairs({ "player", "pet", "npc", "focus", "" }) do
        rejected[id] = timedBuff(w, source, 1243, id)
    end
    added(w, unpack(rejected))
    combat(w, false)
    w:advance(6)
    expect(w.emotes)
    applyBuff(w, "target", 6)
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
            local aura = timedBuff(w, "target", 1243, random(500))
            deliverBuff(w, aura, delivery[2] == "updated")
            expect(w.emotes, unpack(expected))
            w:advance(2 + random(60))
            applyBuff(w, "target", 501)
            local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
            if shape ~= 5 then assert(saved[name:lower()]) end
            expect(w.emotes, unpack(expected))
        end
    end)
end

for _, source in ipairs({ "hidden added", "hidden updated", "restricted instance" }) do
    for _, result in ipairs({ "helpful", "became readable", "harmful", "removed", "missing", "controlled" }) do
        test(source .. " buff after combat: " .. result, function()
            local random = generator()
            local w = world()
            local id = random(10000)
            local hidden = timedBuff(w, client.secret, 1243, id)
            hidden.isHelpful = client.secret
            combat(w, true)
            w.auras = { hidden }
            if source == "restricted instance" then w.secretInstances[id] = true end
            if source == "hidden added" then added(w, hidden) else updated(w, id, id) end
            expect(w.emotes)
            local recovered = timedBuff(w, "focus", 1243, id)
            if result == "became readable" or result == "harmful" then
                w.auras = { recovered }
                updated(w, id)
            end
            w:advance(31 + random(60))
            recovered.isHelpful = result ~= "harmful"
            w.controlledUnits.focus = result == "controlled"
            w.auras = { recovered }
            if result == "removed" or result == "missing" then w.auras = {} end
            if result == "removed" then w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { id } }) end
            combat(w, false)
            if source == "restricted instance" then
                expect(w.emotes)
                w.secretInstances[id] = nil
            end
            w:advance(2)
            local eligible = result == "helpful" or result == "became readable"
            if eligible then
                expect(w.emotes, "THANK Paz Other")
                updated(w, id)
                added(w, recovered)
            else expect(w.emotes) end
            w:advance(2)
            if eligible then expect(w.emotes, "THANK Paz Other") else expect(w.emotes) end
        end)
    end
end

test("one mixed aura event spaces three distinct casters and skips duplicate IDs", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    w.auras = { lin, paz, tao }
    w:advance(10)
    w:event("UNIT_AURA", "player", { addedAuras = { lin }, updatedAuraInstanceIDs = { 10, 20, 30 } })
    expect(w.emotes, "THANK Lin Vale")
    w:event("UNIT_AURA", "player", { addedAuras = { paz }, updatedAuraInstanceIDs = { 10, 30 } })
    w:advance(4)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    expect(times, 10, 11, 12)
end)

test("regen checks the current buff for cast eligibility", function()
    for _, sample in ipairs({
        { spell = 1243, expected = "THANK Paz Other" },
        { spell = 1243, helpful = false },
        { spell = 1243, source = "totem" },
        { spell = 1243, duration = 29, expirationTime = 89 },
        { spell = 1243, duration = 30, expirationTime = 90, expected = "THANK Paz Other" },
        { spell = 1243, expirationTime = 60 },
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
        added(w, timedBuff(w, client.secret, 1243, 74))
        local aura = timedBuff(w, "focus", 1243, 74)
        w.auras = { aura }
        updated(w, 74)
        w:advance(60)
        aura.spellId, aura.isHelpful, aura.sourceUnit = sample.spell, sample.helpful ~= false, sample.source or "focus"
        aura.duration, aura.expirationTime = sample.duration or 120, sample.expirationTime or 120
        combat(w, false)
        if sample.expected then expect(w.emotes, sample.expected) else expect(w.emotes) end
    end
end)

test("a restricted snapshot recovers only while the post-combat retry is pending", function()
    for _, delay in ipairs({ 4, 6 }) do
        local w = world()
        combat(w, true)
        w.aurasSecret = true
        applyBuff(w, "focus", 72)
        combat(w, false)
        w:advance(delay)
        expect(w.emotes)
        w.aurasSecret = false
        w:advance(2)
        if delay == 4 then expect(w.emotes, "THANK Paz Other") else expect(w.emotes) end
    end
end)

test("only readable aura slots are queried without index or instance secrecy APIs", function()
    local w = world()
    local secrets, auras = w.api.C_Secrets, w.api.C_UnitAuras
    secrets.ShouldUnitAuraIndexBeSecret, secrets.ShouldUnitAuraInstanceBeSecret = nil, nil
    local lin, paz = threeCasters(w)
    local checked, reads = {}, {}
    auras.GetAuraSlots = function(unit, filter, _, token)
        assert(unit == "player" and filter == "HELPFUL")
        if not token then return 84, 42 end
        assert(token == 84)
        return nil, 7
    end
    local restricted = true
    secrets.ShouldUnitAuraSlotBeSecret = function(unit, slot)
        assert(unit == "player")
        checked[#checked + 1] = slot
        return slot == 42 and restricted
    end
    auras.GetAuraDataBySlot = function(unit, slot)
        assert(unit == "player")
        reads[#reads + 1] = slot
        if slot == 42 then return lin end
        if slot == 7 then return paz end
    end

    local buffers = w.addon.thankBuffers
    buffers.onAura({ addedAuras = { lin }, updatedAuraInstanceIDs = { 20 } })
    expect(checked, 42, 7)
    expect(reads, 7)
    expect(w.emotes, "THANK Paz Other")
    restricted = false
    buffers.onAura({ isFullUpdate = true })
    w:advance(2)
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
end)

test("missing or restricted slot functions cannot authorize a thank", function()
    for _, field in ipairs({ "GetAuraSlots", "ShouldUnitAuraSlotBeSecret", "GetAuraDataBySlot" }) do
        for _, unavailable in ipairs(unavailableAPIs) do
            local w = world()
            local api = field == "ShouldUnitAuraSlotBeSecret" and w.api.C_Secrets or w.api.C_UnitAuras
            local read = api[field]
            api[field] = unavailable or nil
            applyBuff(w, "target", 10)
            w:advance(1)
            expect(w.emotes)
            api[field] = read
            w:advance(1)
            expect(w.emotes, "THANK Lin Vale")
        end
    end
end)

test("the first explicit buff after death thanks its caster without replaying older buffs", function()
    local w = world()
    w.dead = true
    w:event("PLAYER_DEAD")
    local lin, paz = threeCasters(w)
    added(w, lin)
    expect(w.emotes)
    w.dead = false
    w.auras[2] = paz
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("an unreadable initial slot does not hide a later explicit addition", function()
    local w = world(nil, function(initial)
        initial.auras = { timedBuff(initial, "target", 1243, 10) }
        initial.secretInstances[10] = true
    end)
    w:advance(6)
    local paz = timedBuff(w, "focus", 19742, 20)
    w.auras[2] = paz
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    expect(w.emotes, "THANK Paz Other")
    w.secretInstances[10] = nil
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("an expired startup restriction cannot shorten an explicit addition's retry window", function()
    local w = world(nil, function(initial) initial.aurasSecret = true end)
    w:advance(6)
    w.aurasSecret = false
    w.roster.focus = nil
    applyBuff(w, "focus", 20)
    w:advance(4.8)
    expect(w.emotes)
    w.roster.focus = { "Paz", "Other" }
    w:advance(1)
    expect(w.emotes, "THANK Paz Other")
end)

test("a later restricted buff gets its own retry after the previous one expired", function()
    local w = world()
    w.secretInstances[10] = true
    applyBuff(w, "target", 10)
    w:advance(6)
    expect(w.emotes)
    w.secretInstances[20] = true
    applyBuff(w, "focus", 20)
    w.secretInstances[20] = nil
    w:advance(1)
    expect(w.emotes, "THANK Paz Other")
end)

for _, arrival in ipairs({ 4.8, 6 }) do
    test("a restricted addition at " .. arrival .. " seconds keeps its own retry window", function()
        local w = world()
        w.secretInstances[10] = true
        applyBuff(w, "target", 10)
        w:advance(arrival)
        local paz = timedBuff(w, "focus", 1243, 20)
        w.secretInstances[20] = true
        w.auras[2] = paz
        w:event("UNIT_AURA", "player", { addedAuras = { paz } })
        w:advance(0.7)
        expect(w.emotes)
        w.secretInstances[10], w.secretInstances[20] = nil, nil
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
        w:event("UNIT_AURA", "player", { isFullUpdate = true })
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
    end)
end

test("a different buff revealed in the same slot gets its own retry window", function()
    for _, spell in ipairs({ 1243, 19742 }) do
        local w = world()
        w.roster.target, w.roster.focus = nil, nil
        applyBuff(w, "target", 10)
        w:advance(4.8)
        w:buffs(timedBuff(w, "focus", spell, 20))
        w:advance(0.7)
        w.roster.focus = { "Paz", "Other" }
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("explicit additions keep separate deadlines while slot enumeration is unavailable", function()
    local w = world()
    local slots = w.api.C_UnitAuras.GetAuraSlots
    w.api.C_UnitAuras.GetAuraSlots = nil
    applyBuff(w, "target", 10)
    w:advance(4.8)
    local paz = timedBuff(w, "focus", 19742, 20)
    w.auras[2] = paz
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(0.7)
    expect(w.emotes)
    w.api.C_UnitAuras.GetAuraSlots = slots
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("an unresolved caster GUID gets the whole retry window with no source unit", function()
    for _, missing in ipairs({ "GUID", "name" }) do
        for _, delay in ipairs({ 4.8, 5.2 }) do
            local w = world()
            local visible = false
            mockGUIDLookups(w, {
                GetAuraCasterGUID = function()
                    if missing ~= "GUID" or visible then return casterGUID end
                end,
                GetPlayerInfoByGUID = function()
                    if missing ~= "name" or visible then return playerInfo("Lin Vale") end
                end,
                UnitNameFromGUID = false,
            })
            local aura = timedBuff(w, nil, 1243, 10)
            added(w, aura)
            w:advance(delay)
            expect(w.emotes)
            visible = true
            aura.auraInstanceID = 11
            w:advance(1)
            if delay < 5 then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
        end
    end
end)

test("an unrelated retry never revives a caster whose name was unavailable for five seconds", function()
    local w = world()
    w.roster.target = nil
    applyBuff(w, "target", 10)
    w:advance(6)
    w.roster.target, w.roster.focus = { "Lin", "Vale" }, nil
    local paz = timedBuff(w, "focus", 19742, 20)
    w.auras[2] = paz
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(1)
    expect(w.emotes)
    w.roster.focus = { "Paz", "Other" }
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("a later retry stops querying the earlier buff's unavailable caster GUID", function()
    local w = world()
    local lateReads = 0
    mockGUIDLookups(w, {
        GetAuraCasterGUID = function(_, id)
            if id == 10 and w.now > 5 then lateReads = lateReads + 1 end
            if id == 20 and w.now >= 5.5 then return casterGUID end
        end,
    })
    added(w, timedBuff(w, nil, 1243, 10))
    w:advance(4.8)
    local paz = timedBuff(w, nil, 19742, 20)
    w.auras[2] = paz
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale")
    assert(lateReads == 0)
end)

test("unrelated retries and updates skip a known caster after its name lookup expires", function()
    for _, hiddenLater in ipairs({ false, true }) do
        local w = world()
        local lateReads = 0
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function(_, id)
                if id == 20 then return "Player-1-3" end
                if w.now > 5 then lateReads = lateReads + 1 end
                if hiddenLater and w.now > 4 then return client.secret end
                return casterGUID
            end,
            GUIDIsPlayer = function() return true end,
            GetPlayerInfoByGUID = function(guid)
                if w.now >= 8.5 then return playerInfo(guid == casterGUID and "Lin Vale" or "Paz Other") end
            end,
            UnitNameFromGUID = false,
        })
        added(w, timedBuff(w, nil, 1243, 10))
        w:advance(4.8)
        local paz = timedBuff(w, nil, 19742, 20)
        w.auras[2] = paz
        w:event("UNIT_AURA", "player", { addedAuras = { paz } })
        w:advance(6)
        local duringRetries = lateReads
        for _ = 1, 5 do updated(w, 20) end
        expect(w.emotes, "THANK Paz Other")
        assert(lateReads == 0, ("expired GUID lookups: %d during retries, %d during updates")
            :format(duringRetries, lateReads - duringRetries))
    end
end)

test("distinct buffs keep their retry deadlines when the slot order changes", function()
    local w = world()
    w.roster.target, w.roster.focus = nil, nil
    local lin = timedBuff(w, "target", 1243, 10)
    added(w, lin)
    w:advance(4.8)
    local paz = timedBuff(w, "focus", 1243, 20)
    w.auras[2] = paz
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(0.7)
    w.auras = { paz, lin }
    lin.auraInstanceID, paz.auraInstanceID = 31, 32
    w.roster.target, w.roster.focus = { "Lin", "Vale" }, { "Paz", "Other" }
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("regen skips missing instances, unknown sources and sources that resolve to the player", function()
    local w = world()
    combat(w, true)
    added(w, timedBuff(w, nil, 1243, 10), timedBuff(w, client.secret, 1243, 11),
        timedBuff(w, client.secret, 1243, 12), timedBuff(w, client.secret, 1243, client.secret))
    updated(w, client.secret)
    w.selfUnits.focus = true
    w.auras = { timedBuff(w, nil, 1243, 10), timedBuff(w, "focus", 1243, 12) }
    combat(w, false)
    w:advance(6)
    expect(w.emotes)
    assert(not w.secretInstanceLookup)
    applyBuff(w, "target", 13)
    expect(w.emotes, "THANK Lin Vale")
end)

test("an unavailable instance lookup cannot invent a caster or prevent a later add", function()
    for _, unavailable in ipairs(unavailableAPIs) do
        local w = world(nil, function(clientWorld)
            clientWorld.api.C_UnitAuras.GetAuraDataByAuraInstanceID = unavailable or nil
        end)
        updated(w, 74)
        expect(w.emotes)
        applyBuff(w, "focus", 75)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("a failed combat-end attempt consumes the one-second gap but no caster cooldown", function()
    local w = world()
    local times = recordAttemptTimes(w)
    w.emoteResult = false
    combat(w, true)
    applyBuff(w, "target", 10)
    w:advance(31)
    expect(w.emotes)
    combat(w, false)
    expect(times, 31)
    assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
    w.emoteResult = true
    applyBuff(w, "target", 11)
    w:advance(0.5)
    expect(times, 31)
    w:advance(0.5)
    expect(times, 31, 32)
    expect(w.emotes, "THANK Lin Vale", "THANK Lin Vale")
    w.serverNow = w.serverNow + 500
    w:advance(299)
    applyBuff(w, "target", 12)
    expect(times, 31, 32)
    w:advance(1)
    applyBuff(w, "target", 13)
    expect(times, 31, 32, 332)
end)

test("emote property starts the five-minute cooldown only on a true result", function()
    local random = generator()
    for _, success in ipairs({ false, true }) do
        for mode = 0, 3 do
            local inCombat, isUpdate = mode >= 2, mode % 2 == 1
            local w = world()
            local times = {}
            local performEmote = w.api.C_ChatInfo.PerformEmote
            w.api.C_ChatInfo.PerformEmote = function(emote, name)
                times[#times + 1] = w.now
                performEmote(emote, name)
                return #times > 1 or success
            end
            local id, start, delay = random(10000), random(100), random(29)
            w:advance(start)
            if inCombat then combat(w, true) end
            deliverBuff(w, timedBuff(w, "target", 1243, id), isUpdate)
            if inCombat then
                expect(times)
                w:advance(delay)
                combat(w, false)
            end
            local firstAt, firstServerAt = w.now, w.serverNow
            expect(times, firstAt)
            local db = w.api.HoldThePullDB
            local failed = not success
            if failed then
                assert(db.thankBufferServerCooldowns == nil)
            else
                assert(db.thankBufferServerCooldowns["lin vale"] == firstServerAt)
            end

            w:advance(delay)
            deliverBuff(w, timedBuff(w, "target", 1243, id + 1), not isUpdate)
            local cooldownAt = firstAt
            if failed then
                cooldownAt = w.now
                expect(times, firstAt, cooldownAt)
                assert(db.thankBufferServerCooldowns["lin vale"] == w.serverNow)
            else
                expect(times, firstAt)
                assert(db.thankBufferServerCooldowns["lin vale"] == firstServerAt)
            end

            local attempts = #times
            w:advance(cooldownAt + 299 - w.now)
            deliverBuff(w, timedBuff(w, "target", 1243, id + 2), isUpdate)
            assert(#times == attempts)
            w:advance(1)
            deliverBuff(w, timedBuff(w, "target", 1243, id + 3), not isUpdate)
            assert(#times == attempts + 1 and times[#times] == cooldownAt + 300)
            local expected = { "THANK Lin Vale", "THANK Lin Vale" }
            if failed then expected[3] = "THANK Lin Vale" end
            expect(w.emotes, unpack(expected))
        end
    end
end)

test("expired combat buffs neither delay fresher casters nor start a cooldown", function()
    local w = world()
    combat(w, true)
    local lin = timedBuff(w, "target", 1243, 10)
    lin.duration, lin.expirationTime = 30, 30
    added(w, lin)
    w:advance(25)
    added(w, lin, timedBuff(w, "focus", 1243, 20))
    expect(w.emotes)
    w:advance(6)
    combat(w, false)
    expect(w.emotes, "THANK Paz Other")
    w:advance(1)
    applyBuff(w, "target", 11)
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
end)

test("Thank Buffers honors enable and PvP settings even outside groups and with break zones off", function()
    for _, blocked in ipairs({ "enabled", "thankBuffers", "arena", "pvp" }) do
        local w = world({ thankBuffers = true, dungeons = false, raids = false, openWorld = false })
        local setting = w.option.settings[blocked]
        combat(w, true)
        applyBuff(w, "target", 10)
        if setting then w:set(blocked, false) else w.zone = blocked end
        applyBuff(w, "focus", 20)
        combat(w, false)
        expect(w.emotes)
        if setting then w:set(blocked, true) else w.zone = "none" end
        applyBuff(w, "focus", 21)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("ending combat in the same frame preserves the gap between attempts", function()
    local w = world()
    local times = recordAttemptTimes(w)
    applyBuff(w, "target", 10)
    combat(w, true)
    applyBuff(w, "focus", 20)
    combat(w, false)
    expect(w.emotes, "THANK Lin Vale")
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    expect(times, 0, 1)
end)

test("regen compares active buffs with the snapshot even after the cooldown expires", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    lin.duration, lin.expirationTime = 3600, 3600
    added(w, lin)
    combat(w, true)
    w:advance(301)
    paz.expirationTime, tao.expirationTime = w.now + 120, w.now + 120
    w.auras = { lin, paz, tao }
    updated(w, 10, 20, 30)
    expect(w.emotes, "THANK Lin Vale")
    combat(w, false)
    w:advance(3)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    expect(times, 0, 301, 302)
    combat(w, true)
    lin.expirationTime = w.now + 3600
    updated(w, 10, 20, 30)
    combat(w, false)
    w:advance(2)
    expect(times, 0, 301, 302, 304)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East", "THANK Lin Vale")
end)

test("separate aura events share one queue while casting or channeling", function()
    for _, activity in ipairs({ "casting", "channeling" }) do
        local w = world()
        local times = recordAttemptTimes(w)
        local lin, paz, tao = threeCasters(w)
        w:advance(17)
        w.auras = { paz }
        updated(w, 20)
        expect(w.emotes, "THANK Paz Other")
        w[activity] = "Heal"
        w.auras = { paz, tao, lin }
        w:event("UNIT_AURA", "player", { addedAuras = { tao } })
        updated(w, 10)
        w:advance(2)
        expect(times, 17)
        w[activity] = nil
        w:event(activity == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
        w:advance(4)
        expect(w.emotes, "THANK Paz Other", "THANK Tao East", "THANK Lin Vale")
        assert(times[2] >= 19 and times[3] - times[2] >= 1)
    end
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
            local intellect = timedBuff(w, "target", 1460, 20)
            intellect.duration, intellect.expirationTime = 3600, mageAt + 3600
            w.auras = { intellect }
            updated(w, 20)
            expect(w.emotes, "THANK Lin Vale")
        end
        w:advance(gaps[#gaps])
        local wisdom = timedBuff(w, "focus", 19742, 30)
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

test("an active Blessing waits for a readable caster and the one-second gap", function()
    for _, delivery in ipairs({ "added", "updated" }) do
        local unavailable = { "source", "secret source", "name", "placeholder", "first name", "secret surname" }
        for _, missing in ipairs(unavailable) do
            local w = world()
            local times = recordAttemptTimes(w)
            local intellect = timedBuff(w, "target", 1460, 10)
            local wisdom = timedBuff(w, "focus", 19742, 20)
            added(w, intellect)
            if missing == "source" then wisdom.sourceUnit = nil end
            if missing == "secret source" then wisdom.sourceUnit = client.secret end
            if missing == "name" then w.roster.focus = nil end
            if missing == "placeholder" then w.roster.focus = { w.api.UNKNOWNOBJECT } end
            if missing == "first name" then w.roster.focus = { "Paz" } end
            if missing == "secret surname" then w.roster.focus = { "Paz", client.secret } end
            deliverBuff(w, wisdom, delivery == "updated")
            expect(w.emotes, "THANK Lin Vale")

            w.auras[1], w.roster.focus = timedBuff(w, "focus", 19742, 20), { "Paz", "Other" }
            w:advance(2)
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
            assert(times[1] == 0 and times[2] >= 1)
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
            local aura = timedBuff(w, nil, spell, 20)
            aura.expirationTime = expires
            if expires == 0 then aura.duration = 0 end
            added(w, aura)
            expect(w.emotes)

            aura.sourceUnit = "focus"
            w:advance(2)
            if expires == 0.01 then
                expect(w.emotes)
            else
                expect(w.emotes, "THANK Paz Other")
            end
        end
    end
end)

test("caster retries ignore absent, expired, disabled and persistently unreadable buffs", function()
    for _, outcome in ipairs({ "removed", "missing", "expired", "disabled", "unreadable" }) do
        local w = world()
        local aura = timedBuff(w, nil, 19742, 20)
        added(w, aura)
        expect(w.emotes)
        if outcome == "removed" or outcome == "missing" then w.auras = {} end
        if outcome == "removed" then w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 20 } }) end
        if outcome == "expired" then aura.expirationTime = 0.01 end
        if outcome == "disabled" then w:set("thankBuffers", false) end
        if outcome ~= "unreadable" then aura.sourceUnit = "focus" end
        w:advance(6)
        expect(w.emotes)
        aura.sourceUnit = "focus"
        w:advance(2)
        expect(w.emotes)
    end
end)

test("queued aura attempts recheck both switches and PvP eligibility", function()
    for _, blocked in ipairs({ "enabled", "thankBuffers", "arena", "pvp" }) do
        local w = world()
        added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20))
        local setting = w.option.settings[blocked]
        if setting then w:set(blocked, false) else w.zone = blocked end
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale")
        if setting then w:set(blocked, true) else w.zone = "none" end
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale")
        applyBuff(w, "focus", 21)
        expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    end
end)

test("same-frame bursts thank each distinct caster once at least a second apart", function()
    for _, mode in ipairs({ "single event", "same-frame events", "combat" }) do
        local w = world()
        local times = recordAttemptTimes(w)
        local buffs, expected = {}, {}
        if mode == "combat" then combat(w, true) end
        for index = 1, 40 do
            local unit, name = "raid" .. index, "Caster" .. index .. " Vale"
            w.roster[unit], w.playerUnits[unit] = { name }, true
            local aura = timedBuff(w, unit, 1243, index)
            w.auras[index] = aura
            buffs[#buffs + 1], buffs[#buffs + 2] = aura, aura
            expected[index] = "THANK " .. name
            if mode == "same-frame events" then
                w:event("UNIT_AURA", "player", { addedAuras = { aura, aura } })
            end
        end
        if mode ~= "same-frame events" then w:event("UNIT_AURA", "player", { addedAuras = buffs }) end
        if mode == "combat" then
            expect(w.emotes)
            w:advance(31)
            combat(w, false)
        end
        expect(times, w.now)
        w:advance(45)
        expect(w.emotes, unpack(expected))
        for i = 2, #times do assert(times[i] - times[i - 1] >= 1) end
        w:event("UNIT_AURA", "player", { addedAuras = buffs })
        w:advance(30)
        expect(w.emotes, unpack(expected))
    end
end)

test("a long combat keeps active buffs and discards removed ones", function()
    for _, age in ipairs({ 30, 31, 90 }) do
        local w = world()
        combat(w, true)
        local lin, paz, tao = threeCasters(w)
        added(w, lin, paz)
        w:advance(29)
        w.auras = { lin, tao }
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 20 }, addedAuras = { tao } })
        w.serverNow = w.serverNow + 500
        w:advance(age - 29)
        combat(w, false)
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale", "THANK Tao East")
    end
end)

test("restriction recovery compares active buffs with the last readable snapshot", function()
    local w = world()
    local lin, paz, tao = threeCasters(w)
    lin.duration, lin.expirationTime = 3600, 3600
    added(w, lin)
    w:advance(301)
    w.aurasSecret = true
    paz.expirationTime, tao.expirationTime = w.now + 120, w.now + 120
    w.auras = { lin, paz, tao }
    updated(w, 10, 20, 30)
    w:advance(1)
    expect(w.emotes, "THANK Lin Vale")
    w.aurasSecret = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(3)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
end)

for _, change in ipairs({ "a changed instance ID", "expiration drift", "both changes" }) do
    test("a continuous buff stays silent after cooldown despite " .. change, function()
        for _, event in ipairs({ "updated", "full", "combat" }) do
            local w = world()
            local aura = timedBuff(w, "target", 1243, 10)
            aura.duration, aura.expirationTime = 3600, 3600
            added(w, aura)
            if event == "combat" then combat(w, true) end
            w:advance(301)
            if change ~= "expiration drift" then aura.auraInstanceID = 11 end
            if change ~= "a changed instance ID" then aura.expirationTime = 3600.01 end
            if event == "updated" then
                updated(w, aura.auraInstanceID)
            elseif event == "full" then
                w:buffs(aura)
            else
                combat(w, false)
            end
            w:advance(2)
            expect(w.emotes, "THANK Lin Vale")
            w:buffs(aura, timedBuff(w, "focus", 1243, 20))
            w:advance(2)
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
        end
    end)
end

test("an observed removal rearms the same spell and caster", function()
    local w = world()
    local aura = timedBuff(w, "target", 1243, 10)
    aura.duration, aura.expirationTime = 3600, 3600
    added(w, aura)
    w:advance(301)
    w.auras = {}
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 11 } })
    local replacement = timedBuff(w, "target", 1243, 12)
    w:advance(1)
    w:buffs(replacement)
    expect(w.emotes, "THANK Lin Vale", "THANK Lin Vale")
end)

test("unchanged updates after cooldown are silent until the buffs refresh", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    w.auras = { lin, paz, tao }
    for _, aura in ipairs(w.auras) do aura.duration, aura.expirationTime = 3600, 3600 end
    updated(w, 30, 20, 10)
    w:advance(3)
    expect(w.emotes, "THANK Tao East", "THANK Paz Other", "THANK Lin Vale")
    for _, aura in ipairs(w.auras) do aura.expirationTime = 3603 end
    updated(w, 30, 20, 10)
    w:advance(299)
    updated(w, 10, 20, 30)
    w:advance(3)
    expect(times, 0, 1, 2)
    for _, aura in ipairs(w.auras) do aura.expirationTime = 3905 end
    updated(w, 10, 20, 30)
    w:advance(3)
    expect(w.emotes, "THANK Tao East", "THANK Paz Other", "THANK Lin Vale",
        "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    expect(times, 0, 1, 2, 305, 306, 307)
end)

test("reload discards unattempted combat buffs and never restores failed attempts", function()
    local w = world(nil, function(clientWorld) clientWorld.now = 1000 end)
    w.emoteResult = false
    applyBuff(w, "target", 10)
    expect(w.emotes, "THANK Lin Vale")
    combat(w, true)
    applyBuff(w, "focus", 20)
    expect(w.emotes, "THANK Lin Vale")
    w:event("PLAYER_LOGOUT")

    local reloadServerNow = w.serverNow + 1
    w = world(w.api.HoldThePullDB, function(reloaded)
        reloaded.serverNow, reloaded.reloading = reloadServerNow, true
        reloaded.auras = { timedBuff(reloaded, "target", 1243, 10), timedBuff(reloaded, "focus", 1243, 20) }
    end)
    w:event("UNIT_AURA", "player", { isFullUpdate = true, addedAuras = w.auras })
    combat(w, false)
    w:advance(2)
    expect(w.emotes)
    w.roster.target = { "Lin Vale" }
    added(w, timedBuff(w, "target", 1243, 11), timedBuff(w, "focus", 1243, 21))
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
end)

test("reload waits for a full five minutes across floored server ticks", function()
    local function floorServerTime(w)
        w.api.GetServerTime = function() return math.floor(w.serverNow) end
    end
    local first = world(nil, function(w)
        w.now, w.serverNow = 1000, 1000000.90
        floorServerTime(w)
    end)
    applyBuff(first, "target", 10)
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
            applyBuff(reloaded, "target", 11)
            expect(reloaded.emotes)
            reloaded:advance(1000300.99 - reloaded.serverNow)
            applyBuff(reloaded, "target", 12)
            expect(reloaded.emotes)
            reloaded:advance(1000301 - reloaded.serverNow)
            applyBuff(reloaded, "target", 13)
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
    local lin, paz, tao = threeCasters(w)
    added(w, tao, lin, paz)
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
end)

test("untagged caster stamps cannot restore a cooldown even if they match server time", function()
    local db = { thankBuffers = true, thankBufferCooldowns = { ["lin-vale"] = 1000000 } }
    local w = world(db)
    assert(db.thankBufferCooldowns == nil)
    applyBuff(w, "target", 10)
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
        local w = world()
        local function nextBuff(source)
            id = id + 1
            local aura = timedBuff(w, source, 1243, id)
            w.auras[#w.auras + 1] = aura
            if isUpdate then updated(w, id) else w:event("UNIT_AURA", "player", { addedAuras = { aura } }) end
        end
        local casters, fullNames = {}, false
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function(_, auraID) return guids[casters[auraID]] end,
            GUIDIsPlayer = function(guid) return guid == guids[1] or guid == guids[2] end,
            GetPlayerInfoByGUID = function() return playerInfo(first) end,
            UnitNameFromGUID = function(guid)
                if not fullNames then return first end
                return names[guid == guids[1] and 1 or 2]
            end,
        })
        if queue then combat(w, true) end
        for caster = 1, 2 do
            w.roster[units[caster]] = { first }
            casters[id + 1] = caster
            nextBuff(nil)
            nextBuff(units[caster])
        end
        if queue then combat(w, false) end
        w:advance(6)
        expect(w.emotes)

        w:buffs()
        fullNames = true
        local order = reverse and { 2, 1 } or { 1, 2 }
        if queue then combat(w, true) end
        for _, caster in ipairs(order) do
            w.roster[units[caster]] = { names[caster] }
            casters[id + 1] = caster
            nextBuff(nil)
        end
        if queue then
            expect(w.emotes)
            combat(w, false)
        end
        w:advance(2)
        nextBuff("target")
        nextBuff("focus")
        w:advance(2)
        expect(w.emotes, "THANK " .. names[order[1]], "THANK " .. names[order[2]])

        w = world(w.api.HoldThePullDB, function(reloaded)
            reloaded.serverNow, reloaded.reloading = w.serverNow + 1, true
            reloaded.roster.target, reloaded.roster.focus = { names[1] }, { names[2] }
        end)
        nextBuff("target")
        nextBuff("focus")
        w:advance(300)
        expect(w.emotes)
        nextBuff(units[order[2]])
        nextBuff(units[order[1]])
        w:advance(2)
        expect(w.emotes, "THANK " .. names[order[2]], "THANK " .. names[order[1]])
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
            local aura = timedBuff(w, source, 1243, random(10000))
            added(w, aura)
            updated(w, aura.auraInstanceID)
            if not seen[name] then expected[#expected + 1], seen[name] = "THANK " .. name, true end
            w:advance(2)
            expect(w.emotes, unpack(expected))
        end
    end
end)

test("a legacy surname cooldown applies only to the matching full name until expiry", function()
    local w = world({ thankBuffers = true, thankBufferServerCooldowns = { ["lin-vale"] = 999998 } })
    w.roster.target, w.roster.focus = { "Lin", "Vale" }, { "Lin", "West" }
    added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20))
    expect(w.emotes, "THANK Lin West")
    w:advance(2)
    w.roster.focus = { "Lin" }
    applyBuff(w, "focus", 21)
    expect(w.emotes, "THANK Lin West")
    w:advance(295)
    applyBuff(w, "target", 11)
    expect(w.emotes, "THANK Lin West")
    w:advance(1)
    applyBuff(w, "target", 12)
    expect(w.emotes, "THANK Lin West")
    w:advance(1)
    applyBuff(w, "target", 13)
    expect(w.emotes, "THANK Lin West", "THANK Lin Vale")
end)

test("compound surnames retain their full target and cooldown across save formats", function()
    for _, key in ipairs({ "lin-devale", "lin de vale" }) do
        local w = world({ thankBuffers = true, thankBufferServerCooldowns = { [key] = 999998 } })
        w.roster.target, w.roster.focus = { "Lin", "De Vale" }, { "Lin De West" }
        added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20))
        expect(w.emotes, "THANK Lin De West")
        w:advance(299)
        applyBuff(w, "target", 11)
        expect(w.emotes, "THANK Lin De West", "THANK Lin De Vale")
        local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
        assert(saved["lin de west"] and saved["lin de vale"])
    end
end)

test("175 paced casters keep independent cooldowns across reload", function()
    local w = world()
    local auras, expected = {}, {}
    local start = w.serverNow
    for index = 1, 175 do
        local unit, name = "raid" .. index, "Caster " .. index
        w.roster[unit], w.playerUnits[unit] = { name }, true
        auras[index], expected[index] = timedBuff(w, unit, 1243, index), "THANK " .. name
        auras[index].duration, auras[index].expirationTime = 3600, 3600
    end
    added(w, unpack(auras))
    w:advance(174)
    expect(w.emotes, unpack(expected))
    local db = w.api.HoldThePullDB
    local function checkSaved(saved)
        for index = 1, 175 do
            assert(saved["caster " .. index] == start + index - 1)
        end
    end
    checkSaved(db.thankBufferServerCooldowns)

    local reloaded = world(db, function(nextWorld)
        nextWorld.serverNow, nextWorld.reloading = w.serverNow + 1, true
        nextWorld.roster, nextWorld.playerUnits = w.roster, w.playerUnits
    end)
    checkSaved(db.thankBufferServerCooldowns)
    added(reloaded, unpack(auras))
    reloaded:advance(125)
    expect(reloaded.emotes)
    applyBuff(reloaded, "raid1", 176)
    expect(reloaded.emotes)
    reloaded:advance(1)
    applyBuff(reloaded, "raid1", 177)
    expect(reloaded.emotes, "THANK Caster 1")
    reloaded:advance(173)
    applyBuff(reloaded, "raid175", 178)
    expect(reloaded.emotes, "THANK Caster 1")
    reloaded:advance(1)
    applyBuff(reloaded, "raid175", 179)
    expect(reloaded.emotes, "THANK Caster 1", "THANK Caster 175")
    local saved = db.thankBufferServerCooldowns
    assert(saved["caster 2"] == nil and saved["caster 175"] == reloaded.serverNow)
end)

test("a sustained stream expires old cooldowns and reload restores more than 150 active casters", function()
    local w = world()
    for index = 1, 175 do
        w.roster.target = { "Caster" .. index, "Vale" }
        applyBuff(w, "target", index)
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
        w:advance(1)
        w.roster.target = { "Recent" .. index, "Vale" }
        applyBuff(w, "target", 175 + index)
    end
    assert(#w.emotes == 350)
    -- The last 125 seconds of the slower stream still overlap the 175 recent casters.
    local active = math.ceil(125 / 2) + 175
    assert(countActive(db.thankBufferServerCooldowns, w.serverNow) == active)
    local reloaded = world(db, function(nextWorld)
        nextWorld.serverNow, nextWorld.reloading = w.serverNow, true
    end)
    assert(countActive(db.thankBufferServerCooldowns, reloaded.serverNow) == active)
    for index = 1, 175 do
        reloaded.roster.target = { "Recent" .. index, "Vale" }
        applyBuff(reloaded, "target", index)
    end
    reloaded:advance(300)
    expect(reloaded.emotes)
    applyBuff(reloaded, "target", 176)
    expect(reloaded.emotes)
    reloaded:advance(1)
    applyBuff(reloaded, "target", 177)
    expect(reloaded.emotes, "THANK Recent175 Vale")
    assert(countActive(db.thankBufferServerCooldowns, reloaded.serverNow) == 1)
end)

test("same-spell buffs with no source get separate GUID deadlines even when slots move", function()
    for _, event in ipairs({ "add", "update", "full", "unavailable", "hidden slots", "hidden update" }) do
        for _, hidden in ipairs({ false, true }) do
            local w = world()
            local lateReads = 0
            mockGUIDLookups(w, {
                GetAuraCasterGUID = function(_, id)
                    if id == 10 and w.now > 5 then lateReads = lateReads + 1 end
                    if w.now >= 5.5 then return id == 10 and casterGUID or "Player-1-3" end
                    if hidden then return client.secret end
                end,
                GUIDIsPlayer = function() return true end,
                GetPlayerInfoByGUID = function(guid)
                    return playerInfo(guid == casterGUID and "Lin Vale" or "Paz Other")
                end,
            })
            local slots = w.api.C_UnitAuras.GetAuraSlots
            if event == "unavailable" then w.api.C_UnitAuras.GetAuraSlots = nil end
            if event == "hidden slots" or event == "hidden update" then
                w.secretInstances[10], w.secretInstances[20] = true, true
            end
            local lin = timedBuff(w, nil, 1243, 10)
            added(w, lin)
            w:advance(4.8)
            local paz = timedBuff(w, nil, 1243, 20)
            w.auras[2] = paz
            if event == "update" or event == "hidden update" then updated(w, 20)
            elseif event == "full" then w:buffs(lin, paz)
            else w:event("UNIT_AURA", "player", { addedAuras = { paz } }) end
            w:advance(0.6)
            w.auras, w.api.C_UnitAuras.GetAuraSlots = { paz, lin }, slots
            w.secretInstances[10], w.secretInstances[20] = nil, nil
            w:advance(5)
            expect(w.emotes, "THANK Paz Other")
            assert(lateReads == 0)
        end
    end
end)

test("a second active instance of the same buff is distinct from a changed ID", function()
    for _, event in ipairs({ "update", "full" }) do
        local w = world()
        local first = timedBuff(w, "target", 1243, 10)
        first.duration, first.expirationTime = 600, 600
        added(w, first)
        w:advance(301)
        local second = timedBuff(w, "target", 1243, 20)
        second.duration, second.expirationTime = 600, w.now + 599
        w.auras[2] = second
        if event == "update" then updated(w, 20) else w:buffs(first, second) end
        expect(w.emotes, "THANK Lin Vale", "THANK Lin Vale")
        w:advance(301)
        second.auraInstanceID, second.expirationTime = 21, second.expirationTime + 1
        w:buffs(second)
        expect(w.emotes, "THANK Lin Vale", "THANK Lin Vale")
    end
end)

test("two continuous copies from one caster stay silent when both IDs change", function()
    for _, event in ipairs({ "update", "full", "combat" }) do
        local w = world()
        local first = timedBuff(w, "target", 1243, 10)
        local second = timedBuff(w, "target", 1243, 20)
        first.duration, first.expirationTime = 600, 600
        second.duration, second.expirationTime = 600, 600
        added(w, first, second)
        expect(w.emotes, "THANK Lin Vale")
        if event == "combat" then combat(w, true) end
        w:advance(301)
        first.auraInstanceID, first.expirationTime = 31, 601
        second.auraInstanceID, second.expirationTime = 32, 599
        w.auras = { second, first }
        if event == "update" then updated(w, 32, 31)
        elseif event == "full" then w:buffs(second, first)
        else combat(w, false) end
        expect(w.emotes, "THANK Lin Vale")
        w.auras[3] = timedBuff(w, "target", 1243, 33)
        updated(w, 33)
        expect(w.emotes, "THANK Lin Vale", "THANK Lin Vale")
    end
end)

test("queued thanks retry a hidden caster GUID within the original five seconds", function()
    for _, stop in ipairs({ 1, 4.5, 4.75, 4.875, 6 }) do
        local w = world()
        local guid = stop > 4 and client.secret or casterGUID
        mockGUIDLookups(w, { GetAuraCasterGUID = function() return guid end })
        w.casting = "Heal"
        local aura = timedBuff(w, nil, 1243, 20)
        added(w, aura)
        if stop > 4 then
            w:advance(3)
            guid = casterGUID
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        w:advance(stop - w.now)
        w.casting, guid = nil, client.secret
        w:event("UNIT_SPELLCAST_STOP", "player")
        w:advance(0.25)
        expect(w.emotes)
        guid = casterGUID
        if stop == 4.5 then aura.auraInstanceID = 21 end
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        local expected = stop + 0.25 <= 5 and "THANK Lin Vale" or nil
        expect(w.emotes, expected)
        w:advance(2)
        expect(w.emotes, expected)
    end
end)

test("queued thanks skip a hidden caster and preserve spacing on recovery", function()
    for _, stop in ipairs({ 0, 4.5 }) do
        local w = world()
        local times = recordAttemptTimes(w)
        local guid = casterGUID
        mockGUIDLookups(w, { GetAuraCasterGUID = function(_, id) if id == 20 then return guid end end })
        w.casting = "Heal"
        added(w, timedBuff(w, nil, 1243, 20), timedBuff(w, "focus", 1243, 30))
        w:advance(stop)
        w.casting, guid = nil, client.secret
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes, "THANK Paz Other")
        w:advance(0.25)
        guid = casterGUID
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        updated(w, 20)
        w:advance(2)
        expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
        expect(times, stop, stop + 1)
    end
end)

test("queued thanks expire during another cast without blocking a new buff", function()
    for _, arrival in ipairs({ false, 1, 6 }) do
        local w = world()
        local guid = casterGUID
        mockGUIDLookups(w, { GetAuraCasterGUID = function() return guid end })
        w.casting = "Heal"
        applyBuff(w, nil, 20)
        w.casting, guid = nil, client.secret
        w:event("UNIT_SPELLCAST_STOP", "player")
        w.casting = "Heal"
        w:advance(arrival or 6)
        guid = casterGUID
        if arrival then added(w, timedBuff(w, nil, 1460, 21)) end
        w:advance(6)
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes, arrival and "THANK Lin Vale" or nil)
    end
end)

test("queued thanks recheck the spell and caster when the GUID returns", function()
    for _, change in ipairs({ "removed", "caster", "spell", "same caster", "long cast" }) do
        local w = world()
        local guid = casterGUID
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function() return guid end,
            GUIDIsPlayer = function() return true end,
            GetPlayerInfoByGUID = function() return playerInfo("Lin Vale") end,
        })
        w.casting = "Heal"
        local aura = timedBuff(w, nil, 1243, 20)
        added(w, aura)
        if change == "long cast" then w:advance(10) else guid = client.secret end
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes, change == "long cast" and "THANK Lin Vale" or nil)
        guid = casterGUID
        if change == "removed" then w.auras = {}
        elseif change == "caster" then guid = "Player-1-3"
        elseif change == "spell" then aura.spellId = 1460 end
        w:advance(0.5)
        w.auras, aura.spellId, guid = { aura }, 1243, casterGUID
        w:advance(2)
        local matches = change == "long cast" or change == "same caster"
        expect(w.emotes, matches and "THANK Lin Vale" or nil)
    end
end)

test("queued thanks use the current expiration when a cast finishes", function()
    for _, event in ipairs({ "update", "full", "cast stop", "changed ID before cast stop" }) do
        for _, extend in ipairs({ false, true }) do
            local w = world()
            w:advance(100)
            w.casting = "Heal"
            local aura = timedBuff(w, "focus", 1243, 10)
            aura.duration, aura.expirationTime = 30, extend and 102 or 104
            added(w, aura)
            w:advance(1)
            aura.expirationTime = extend and 104 or 102
            if event == "update" then updated(w, 10)
            elseif event == "full" then
                aura.auraInstanceID = 11
                w:buffs(aura)
            elseif event == "changed ID before cast stop" then
                aura.auraInstanceID = 11
            end
            w:advance(2)
            w.casting = nil
            w:event("UNIT_SPELLCAST_STOP", "player")
            expect(w.emotes, extend and "THANK Paz Other" or nil)
            assert((w.api.HoldThePullDB.thankBufferServerCooldowns ~= nil) == extend)
        end
    end
end)

test("a matching unit can supply the caster name when GUID name lookups are unavailable", function()
    for _, unit in ipairs({ "party2", "focus" }) do
        local w = world()
        w.group, w.playerUnits[unit] = "PARTY", true
        w.api.C_UnitAuras.GetAuraCasterGUID = function() return w.api.UnitGUID(unit) end
        w.api.C_PlayerInfo.GUIDIsPlayer = function() return true end
        w.api.GetPlayerInfoByGUID, w.api.UnitNameFromGUID = nil, nil
        added(w, timedBuff(w, nil, 1243, 20))
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("distinct caster GUIDs keep their own deadlines when both IDs change before names resolve", function()
    for _, change in ipairs({ "new IDs", "reordered slots", "timer" }) do
        for _, changeAt in ipairs({ 4.9, 5.4 }) do
            local w = world()
            local lin = timedBuff(w, nil, 1243, 10)
            local paz = timedBuff(w, nil, 1243, 20)
            local lateName = false
            mockGUIDLookups(w, {
                GetAuraCasterGUID = function(_, id)
                    if id == lin.auraInstanceID then return casterGUID end
                    if id == paz.auraInstanceID then return "Player-1-3" end
                end,
                GUIDIsPlayer = function() return true end,
                GetPlayerInfoByGUID = function(guid)
                    if guid == casterGUID and w.now > 5 then lateName = true end
                    if w.now >= 5.5 then return playerInfo(guid == casterGUID and "Lin Vale" or "Paz Other") end
                end,
                UnitNameFromGUID = false,
            })
            added(w, lin)
            w:advance(4.8)
            w.auras[2] = paz
            w:event("UNIT_AURA", "player", { addedAuras = { paz } })
            w:advance(changeAt - w.now)
            lin.auraInstanceID, paz.auraInstanceID = 31, 32
            if change == "reordered slots" then w.auras = { paz, lin } end
            if change ~= "timer" then updated(w, lin.auraInstanceID, paz.auraInstanceID) end
            expect(w.emotes)
            w:advance(6)
            expect(w.emotes, "THANK Paz Other")
            assert(not lateName)
        end
    end
end)

test("a distinct caster gets a full retry after two same-spell name retries expire", function()
    local function check(first, second, delay, expected)
        local w = world()
        local guids = { [10] = first, [20] = second, [30] = "Player-1-4" }
        local resolveAt
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function(_, id) return guids[id] end,
            GUIDIsPlayer = function() return true end,
            GetPlayerInfoByGUID = function(guid)
                if guid == guids[30] and resolveAt and w.now >= resolveAt then return playerInfo("Tao East") end
            end,
            UnitNameFromGUID = false,
        })
        added(w, timedBuff(w, nil, 1243, 10))
        w:advance(1)
        w:buffs(w.auras[1], timedBuff(w, nil, 1243, 20))
        w:advance(6)
        expect(w.emotes)
        resolveAt = w.now + delay
        w:buffs(timedBuff(w, nil, 1243, 30))
        if delay > 0 then expect(w.emotes) end
        w:advance(6)
        expect(w.emotes, expected)
    end
    check(casterGUID, "Player-1-3", 0, "THANK Tao East")
    check(casterGUID, "Player-1-3", 4.75, "THANK Tao East")
    check(casterGUID, "Player-1-3", 5.25)
    check(client.secret, "Player-1-3", 0)
    check(casterGUID, client.secret, 0)
    check(casterGUID, "Player-1-4", 0)
end)

test("a changed ID never borrows an indistinguishable buff's later GUID deadline", function()
    for _, changeBoth in ipairs({ false, true }) do
        local w = world()
        local lin = timedBuff(w, nil, 1243, 10)
        local paz = timedBuff(w, nil, 1243, 20)
        local late = false
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function(_, id)
                if w.now < 5.5 then return client.secret end
                if id == lin.auraInstanceID then late = true end
                return casterGUID
            end,
            GetPlayerInfoByGUID = function() return playerInfo("Paz Other") end,
        })
        added(w, lin)
        w:advance(4.8)
        w.auras[2] = paz
        w:event("UNIT_AURA", "player", { addedAuras = { paz } })
        w:advance(0.6)
        w.auras = { paz, lin }
        paz.auraInstanceID = 32
        if changeBoth then lin.auraInstanceID = 31 end
        w:advance(5)
        assert(not late)
        expect(w.emotes, not changeBoth and "THANK Paz Other" or nil)
    end
end)

test("removing a buff drops its history before a replacement is read", function()
    for _, hidden in ipairs({ false, true }) do
        local w = world()
        local old = timedBuff(w, "target", 1243, 10)
        old.duration, old.expirationTime = 3600, 3600
        added(w, old)
        w:advance(301)
        local replacement = timedBuff(w, "target", 1243, 11)
        replacement.expirationTime = replacement.expirationTime - 1
        local slots = w.api.C_UnitAuras.GetAuraSlots
        if hidden then w.api.C_UnitAuras.GetAuraSlots = nil end
        w.auras = { replacement }
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 10 }, updatedAuraInstanceIDs = { 11 } })
        w.api.C_UnitAuras.GetAuraSlots = slots
        w:advance(1)
        expect(w.emotes, "THANK Lin Vale", "THANK Lin Vale")
    end
end)

test("queued thanks recheck the live spell and caster even in the same frame", function()
    for _, change in ipairs({ "removed", "caster", "spell", "cast stop" }) do
        local w = world()
        w.casting = "Heal"
        applyBuff(w, "target", 10)
        w.casting = nil
        if change == "removed" then
            w.auras = {}
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 10 } })
        elseif change == "cast stop" then
            w.auras = { timedBuff(w, "focus", 1243, 10) }
            w:event("UNIT_SPELLCAST_STOP", "player")
        else
            w:buffs(timedBuff(w, "focus", change == "spell" and 465 or 1243, 10))
        end
        w:advance(2)
        expect(w.emotes, change == "caster" and "THANK Paz Other" or nil)
    end
end)

local function rebuild(w, event, ...)
    w.auras = { ... }
    if event == "world" then w:event("PLAYER_ENTERING_WORLD", false, false)
    else w:event("UNIT_AURA", "player", { isFullUpdate = true }) end
end

test("a full update or world entry can give a continuing buff's ID to another caster", function()
    for _, event in ipairs({ "full", "world", "combat" }) do
        local w = world()
        local lin = timedBuff(w, "target", 1243, 10)
        lin.duration, lin.expirationTime = 3600, 3600
        added(w, lin)
        w:advance(301)
        if event == "combat" then combat(w, true) end
        lin.auraInstanceID = 31
        rebuild(w, event, timedBuff(w, "focus", 1243, 10), lin)
        if event == "combat" then combat(w, false) end
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    end
end)

test("rebuilding buff IDs keeps retry deadlines with the spell and caster", function()
    for _, event in ipairs({ "full", "world" }) do
        for _, change in ipairs({ "caster", "spell", "continuing", "restricted" }) do
            local w = world()
            local ids = { [10] = casterGUID, [31] = casterGUID }
            mockGUIDLookups(w, {
                GetAuraCasterGUID = function(_, id) return ids[id] end,
                GUIDIsPlayer = function() return true end,
                GetPlayerInfoByGUID = function(guid)
                    if w.now >= 9.5 then return playerInfo(guid == casterGUID and "Lin Vale" or "Paz Other") end
                end,
                UnitNameFromGUID = false,
            })
            local lin = timedBuff(w, nil, 1243, 10)
            added(w, lin)
            w:advance(4.8)
            lin.auraInstanceID = 31
            local slots = w.api.C_UnitAuras.GetAuraSlots
            if change == "restricted" then w.api.C_UnitAuras.GetAuraSlots = nil end
            if change == "continuing" then rebuild(w, event, lin)
            elseif change == "spell" then rebuild(w, event, timedBuff(w, nil, 19742, 10))
            else
                ids[10] = "Player-1-3"
                rebuild(w, event, timedBuff(w, nil, 1243, 10), lin)
            end
            w.api.C_UnitAuras.GetAuraSlots = slots
            w:advance(6)
            if change == "continuing" then expect(w.emotes)
            else expect(w.emotes, change == "spell" and "THANK Lin Vale" or "THANK Paz Other") end
        end
    end
end)

test("rebuilding IDs cannot restart a completely hidden buff's five-second retry", function()
    for _, event in ipairs({ "full", "world" }) do
        for _, delay in ipairs({ 4.75, 5.25 }) do
            for _, identified in ipairs({ false, true }) do
                local w = world()
                w.secretIndex, w.roster.target = 1, nil
                w.auras = { timedBuff(w, "target", 1243, 10) }
                if identified then updated(w, 10) else w:buffs(w.auras[1]) end
                w:advance(4.5)
                if identified then w.secretIndex = nil end
                rebuild(w, event, w.auras[1])
                w:advance(delay - w.now)
                w.secretIndex, w.roster.target = nil, { "Lin", "Vale" }
                w:advance(6)
                expect(w.emotes, delay < 5 and "THANK Lin Vale" or nil)
            end
        end
    end
end)

test("a hidden addition has one retry and cannot shorten a different caster's window", function()
    for _, event in ipairs({ "full", "world" }) do
        local w = world()
        w.secretIndex = 1
        applyBuff(w, "target", 10)
        w:advance(4.8)
        w.secretIndex, w.roster.focus = nil, nil
        rebuild(w, event, timedBuff(w, "focus", 1243, 10))
        w:advance(4.5)
        w.roster.focus = { "Paz", "Other" }
        w:advance(1)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("combat keeps each caster's original five-second retry deadline", function()
    local function check(finish, withSecond, expected)
        local w = world()
        mockGUIDLookups(w, {
            GetAuraCasterGUID = function()
                if w.now >= finish then return casterGUID end
            end,
        })
        local lin = timedBuff(w, nil, 1243, 10)
        added(w, lin)
        w:advance(6)
        if withSecond then
            w.roster.focus = nil
            local paz = timedBuff(w, "focus", 19742, 20)
            w.auras[2] = paz
            w:event("UNIT_AURA", "player", { addedAuras = { paz } })
        end
        combat(w, true)
        w:advance(finish - w.now)
        expect(w.emotes)
        if withSecond then
            lin.auraInstanceID, w.auras[2].auraInstanceID = 31, 32
            w.roster.focus = { "Paz", "Other" }
        end
        combat(w, false)
        w:advance(2)
        expect(w.emotes, expected)
    end
    check(16)
    check(7, true, "THANK Paz Other")
    check(12, true)
end)

test("a readable combat removal rearms a later application by the same caster", function()
    for _, event in ipairs({ "removed", "secret", "full", "world" }) do
        local w = world()
        local lin = timedBuff(w, "target", 1243, 10)
        lin.duration, lin.expirationTime = 3600, 3600
        added(w, lin)
        w:advance(301)
        combat(w, true)
        if event == "full" or event == "world" then
            lin.auraInstanceID = 20
            rebuild(w, event, lin)
        elseif event == "removed" then
            w.auras = {}
        end
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { event == "secret" and client.secret or 10 } })
        w:advance(5)
        if event == "removed" then applyBuff(w, "target", 20) end
        w:advance(1)
        expect(w.emotes, "THANK Lin Vale")
        combat(w, false)
        expect(w.emotes, "THANK Lin Vale", event == "removed" and "THANK Lin Vale" or nil)
    end
end)

test("an unresolved login caster cannot hide a new combat buff", function()
    for _, removed in ipairs({ true, false }) do
        local w = world(nil, function(initial)
            initial.roster.target = nil
            initial.auras = { timedBuff(initial, "target", 1243, 10) }
        end)
        combat(w, true)
        if removed then
            w.auras = {}
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 10 } })
        end
        local paz = timedBuff(w, "focus", 1243, 20)
        w.auras[#w.auras + 1] = paz
        w:event("UNIT_AURA", "player", { addedAuras = { paz } })
        w:advance(1)
        w.roster.target = { "Lin", "Vale" }
        expect(w.emotes)
        combat(w, false)
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("a visible Shield cannot take a hidden buff's retry on a full update or world entry", function()
    for _, event in ipairs({ "full", "world" }) do
        for _, mode in ipairs({ "hidden", "visible", "eligible Shield", "both visible", "slot only" }) do
            for _, delay in ipairs({ 4.75, 5.25 }) do
                local w = world()
                local shield = timedBuff(w, "focus", 17, 9)
                local eligible = mode == "eligible Shield" or mode == "both visible"
                if not eligible then shield.duration, shield.expirationTime = 15, 15 end
                local lin = timedBuff(w, "target", 1243, 10)
                w.auras, w.secretIndex, w.roster.target = { lin }, 1, nil
                if mode == "slot only" then w:buffs(lin) else updated(w, 10) end
                w:advance(4.5)
                w.secretIndex = (mode ~= "visible" and mode ~= "both visible") and 2 or nil
                rebuild(w, event, shield, lin)
                w:advance(delay - w.now)
                w.secretIndex, w.roster.target = nil, { "Lin", "Vale" }
                updated(w, 10)
                w:advance(6)
                local linThanks = delay < 5 and "THANK Lin Vale" or nil
                if eligible then expect(w.emotes, "THANK Paz Other", linThanks)
                else expect(w.emotes, linThanks) end
            end
        end
    end
end)

local function targetIdentity(w, provider)
    local original = w.api.UnitGUID
    w.targetGUID = casterGUID
    w.api.UnitGUID = function(unit)
        if unit ~= "target" then return original(unit) end
        if provider ~= "aura" then return w.targetGUID end
    end
    if provider == "aura" then
        w.api.C_UnitAuras.GetAuraCasterGUID = function() return w.targetGUID end
    elseif provider == "both" then
        w.api.C_UnitAuras.GetAuraCasterGUID = function() return casterGUID end
    end
end

test("a queued thank needs the same caster when the full name is unavailable", function()
    for _, provider in ipairs({ "unit", "aura", "both" }) do
        for _, guid in ipairs({ casterGUID, "Player-1-3", client.secret, false }) do
            local w = world()
            targetIdentity(w, provider)
            w.casting = "Heal"
            applyBuff(w, "target", 10)
            expect(w.emotes)
            w.casting, w.roster.target, w.targetGUID = nil, { "Lin" }, guid or nil
            w:event("UNIT_SPELLCAST_STOP", "player")
            local matches = guid == casterGUID or (provider == "both" and guid ~= "Player-1-3")
            expect(w.emotes, matches and "THANK Lin Vale" or nil)
            assert((w.api.HoldThePullDB.thankBufferServerCooldowns ~= nil) == matches)
        end
    end
end)

test("reusing target for another caster gives the new buff its own retry deadline", function()
    for _, provider in ipairs({ "unit", "aura" }) do
        for _, event in ipairs({ "world", "full" }) do
            for _, changed in ipairs({ true, false }) do
                local w = world()
                targetIdentity(w, provider)
                w.roster.target = { "Lin" }
                applyBuff(w, "target", 10)
                w:advance(6)
                if changed then w.targetGUID = "Player-1-3" end
                rebuild(w, event, timedBuff(w, "target", 1243, 20))
                w:advance(4.75)
                w.roster.target = { "Lin", changed and "East" or "Vale" }
                w:advance(1)
                expect(w.emotes, changed and "THANK Lin East" or nil)
            end
        end
    end
end)

test("a readable caster GUID survives a different token and a gap in scans", function()
    for _, gap in ipairs({ "hidden slot", "missing API" }) do
        for _, changed in ipairs({ true, false }) do
            local w = world()
            targetIdentity(w, "unit")
            local slots = w.api.C_UnitAuras.GetAuraSlots
            if gap == "hidden slot" then w.secretIndex = 1 else w.api.C_UnitAuras.GetAuraSlots = nil end
            applyBuff(w, "target", 10)
            w:advance(6)
            w.secretIndex, w.api.C_UnitAuras.GetAuraSlots = nil, slots
            if changed then w.targetGUID = "Player-1-3" end
            w.api.UnitGUID = function(unit)
                if unit == "focus" then return w.targetGUID end
                if unit == "player" then return playerGUID end
            end
            w.roster.focus = { "Lin" }
            rebuild(w, "full", timedBuff(w, "focus", 1243, 20))
            w:advance(4.75)
            w.roster.focus = { "Lin", "East" }
            w:advance(1)
            expect(w.emotes, changed and "THANK Lin East" or nil)
        end
    end
end)

report("Thank Buffers security scenarios", 113)
