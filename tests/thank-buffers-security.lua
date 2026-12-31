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
    api.UnitGUID = mock("UnitGUID", function() return playerGUID end)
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

test("existing buffs stay silent through full updates and repeated additions", function()
    for _, entry in ipairs({ "login", "reload", "loading screen" }) do
        local attempts, buffs
        local w = world(nil, function(player)
            attempts = recordAttemptTimes(player)
            player.reloading = entry == "reload"
            buffs = { timedBuff(player, "target", 1243, 10), timedBuff(player, "focus", 19742, 20) }
            if entry ~= "loading screen" then player.auras = buffs end
        end)
        if entry == "loading screen" then
            w:event("LOADING_SCREEN_ENABLED")
            w.auras = buffs
            w:event("LOADING_SCREEN_DISABLED")
        end
        expect(attempts)
        w:event("UNIT_AURA", "player", { isFullUpdate = true, addedAuras = w.auras })
        expect(attempts)
        w:event("UNIT_AURA", "player", { isFullUpdate = false, addedAuras = w.auras })
        expect(attempts)
        combat(w, true)
        combat(w, false)
        w:advance(6)
        expect(attempts)

        applyBuff(w, "target", 30)
        expect(w.emotes, "THANK Lin Vale")
    end
end)

test("world entry records existing buffs when the first list becomes readable", function()
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "login", "restricted login", "login in combat" }) do
        local w = world(nil, function(player)
            player.aurasSecret = event == "restricted login"
            player.combat = event == "login in combat"
        end)
        local attempts = recordAttemptTimes(w)
        w.auras = { timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 19742, 20) }
        if event == "PLAYER_ENTERING_WORLD" then
            w:event(event, false, false)
        else
            if event ~= "login" then w:advance(6) end
            w.aurasSecret = false
            w:event("UNIT_AURA", "player", { isFullUpdate = true, addedAuras = w.auras })
            if event == "login in combat" then combat(w, false) end
        end
        w:advance(6)
        expect(attempts)
        updated(w, 10, 20)
        combat(w, true)
        combat(w, false)
        expect(attempts)
        applyBuff(w, "focus", 30)
        expect(w.emotes, "THANK Paz Other")
    end
end)

-- After a reload during a fight, Forever 1.60.1 can still report no lockdown at PLAYER_ENTERING_WORLD.
local function reloadBeforeLockdown(thankBuffers)
    local reads = 0
    local w = world({ thankBuffers = thankBuffers }, function(player)
        player.reloading, player.combat = true, true
        player.api.InCombatLockdown = function() return false end
        player.auras = { timedBuff(player, "target", 1243, 10) }
        local auras = player.api.C_UnitAuras
        local read = auras.GetAuraDataByIndex
        auras.GetAuraDataByIndex = function(...)
            reads = reads + 1
            return read(...)
        end
    end)
    return w, function() return reads end
end

test("a reload before lockdown reads true leaves buffs unread until the fight ends", function()
    local _, otherReads = reloadBeforeLockdown(false)
    local w, reads = reloadBeforeLockdown(true)
    assert(reads() == otherReads(), ("Thank Buffers added %d reads"):format(reads() - otherReads()))
    combat(w, false)
    expect(w.emotes)
    applyBuff(w, "focus", 20)
    expect(w.emotes, "THANK Paz Other")
end)

test("a restriction change after a reload before lockdown reads true sends no thanks mid-fight", function()
    local w = reloadBeforeLockdown(true)
    w.auras[2] = timedBuff(w, "focus", 1243, 20)
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(6)
    expect(w.emotes)
    combat(w, false)
    w:advance(6)
    expect(w.emotes)
    applyBuff(w, "focus", 30)
    expect(w.emotes, "THANK Paz Other")
    combat(w, true)
    applyBuff(w, "target", 40)
    expect(w.emotes, "THANK Paz Other")
    combat(w, false)
    w:advance(1)
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
end)

test("a buff present at login can earn thanks when the caster renews it during play", function()
    for _, full in ipairs({ false, true }) do
        local w = world(nil, function(player)
            player.auras = { timedBuff(player, "target", 1243, 10) }
        end)
        w:advance(12)
        w:buffs(w.auras[1])
        expect(w.emotes)
        w.auras[1].expirationTime = w.now + 120
        if full then w:buffs(w.auras[1]) else updated(w, 10) end
        expect(w.emotes, "THANK Lin Vale")
    end
end)

test("live full updates thank only new casters, including after combat", function()
    for _, fighting in ipairs({ false, true }) do
        local w = world(nil, function(player)
            player.auras = { timedBuff(player, "target", 1243, 10) }
        end)
        w:advance(6)
        local lin, paz = w.auras[1], timedBuff(w, "focus", 19742, 20)
        w:buffs(lin)
        expect(w.emotes)
        if fighting then combat(w, true) end
        w:buffs(lin, paz)
        if fighting then
            expect(w.emotes)
            combat(w, false)
        end
        expect(w.emotes, "THANK Paz Other")
        w:buffs(lin, paz)
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("live full updates preserve queued thanks and pending caster lookups", function()
    local w = world()
    local lin, paz = threeCasters(w)
    paz.sourceUnit = nil
    w.casting = "Heal"
    added(w, lin, paz)
    w:buffs(lin, paz)
    expect(w.emotes)
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes, "THANK Lin Vale")
    paz.sourceUnit = "focus"
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
end)

test("a full update drops a removed buff while another caster is unknown", function()
    local w = world()
    w.casting = "Heal"
    applyBuff(w, "target", 10)
    w:advance(1)
    local paz = timedBuff(w, nil, 19742, 20)
    w:buffs(paz)
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes)
    paz.sourceUnit = "focus"
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("a partial scan sends queued thanks only for buffs still seen", function()
    local w = world()
    local lin, paz, tao = threeCasters(w)
    w.casting = "Heal"
    added(w, lin, paz)
    w.secretIndex = 1
    w:buffs(tao, paz)
    expect(w.emotes)
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes, "THANK Paz Other")
    w:advance(6)
    expect(w.emotes, "THANK Paz Other")
end)

test("a queued thank waits for its hidden buff without delaying other casters", function()
    local w = world()
    local lin, paz, tao = threeCasters(w)
    added(w, lin, paz, tao)
    w.secretIndex = 2
    w:buffs(lin, paz, tao)
    w:advance(1)
    expect(w.emotes, "THANK Lin Vale", "THANK Tao East")

    w.secretIndex = nil
    w:advance(0.9)
    expect(w.emotes, "THANK Lin Vale", "THANK Tao East")
    w:advance(1.1)
    expect(w.emotes, "THANK Lin Vale", "THANK Tao East", "THANK Paz Other")
end)

test("a queued thank is dropped when its hidden buff disappears or expires", function()
    for _, outcome in ipairs({ "removed", "expired" }) do
        local w = world()
        local lin, paz = threeCasters(w)
        if outcome == "expired" then paz.expirationTime = w.now + 1 end
        added(w, lin, paz)
        w.secretIndex = 2
        w:buffs(lin, paz)
        w:advance(1)
        w.secretIndex = nil
        if outcome == "removed" then w:buffs(lin) else w:buffs(lin, paz) end
        w:advance(2)
        expect(w.emotes, "THANK Lin Vale")
    end
end)

test("Thank Buffers makes no emote attempt without a caster name", function()
    local w = world()
    local attempts = recordAttemptTimes(w)
    added(w, timedBuff(w, nil, 1243, 10), timedBuff(w, nil, 19742, 20))
    w:advance(6)
    expect(attempts)

    applyBuff(w, "target", 30)
    expect(w.emotes, "THANK Lin Vale")
end)

test("a missing source matches the caster GUID to focus or mouseover", function()
    for _, unit in ipairs({ "focus", "mouseover" }) do
        local w = world()
        w.roster.mouseover, w.playerUnits.mouseover = { "Tao", "East" }, true
        w.guids[unit] = casterGUID
        w.api.C_UnitAuras.GetAuraCasterGUID = function() return casterGUID end
        w.api.C_PlayerInfo.GUIDIsPlayer = function() return true end
        applyBuff(w, nil, 20)
        expect(w.emotes, "THANK " .. unit)
    end
end)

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

test("Thank Buffers strips the suffix from a live caster's full name", function()
    local w = world()
    w.roster.target = { "Lin Vale-TestRealm" }
    applyBuff(w, "target", 20)
    expect(w.emotes, "THANK Lin Vale")
end)

test("readable sources use the caster's full name and skip GUID lookups", function()
    local w = world()
    local calls = mockGUIDLookups(w)
    added(w, timedBuff(w, "focus", 1243, 20))
    expect(w.emotes, "THANK Paz Other")
    w.roster.target = nil
    applyBuff(w, "target", 21)
    w:advance(6)
    expect(w.emotes, "THANK Paz Other")
    expect(calls)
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
        { "GetAuraCasterGUID", { noResult, unpack(unavailableAPIs) } },
        { "GUIDIsPlayer", { noResult, function() return false end, function() return "true" end,
            unpack(unavailableAPIs) } },
        { "UnitGUID", { noResult, function() return "" end, function() return casterGUID end,
            unpack(unavailableAPIs) } },
    }
    local expected = {}
    for _, check in ipairs(checks) do
        local api, rejected = check[1], check[2]
        expected[#expected + 1] = api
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
    added(w, hidden)
    w.aurasSecret = true
    updated(w, 20)
    w:advance(31)
    assert(reads == 0)
    expect(calls)
    expect(w.emotes)

    w.aurasSecret = false
    w.auras = { timedBuff(w, "target", 1243, 20) }
    combat(w, false)
    expect(w.emotes, "THANK target")
    expect(calls)
end)

test("a failed player check still lets the drink break run", function()
    local w = world({ thankBuffers = true }, function(grouped)
        grouped.group = "PARTY"
    end)
    local unitIsPlayer = w.api.UnitIsPlayer
    w.api.UnitIsPlayer = function() error("simulated player check failure") end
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
    expect(w.emotes, "THANK target")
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
    expect(w.emotes, "THANK target")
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
    expect(w.emotes, "THANK target")
end)

test("Thank Buffers skips every player rank of Battle Shout", function()
    for _, spell in ipairs({ 6673, 5242, 6192, 11549, 11550, 11551, 25289 }) do
        local w = world()
        w.group = "PARTY"
        local shout = buff("target", spell, 1)
        shout.duration, shout.expirationTime = 180, w.now + 180
        added(w, shout)
        updated(w, 1)
        w:advance(5)
        expect(w.emotes)
        applyBuff(w, "focus", 2)
        expect(w.emotes, "THANK focus")
    end
end)

test("solo and grouped players thank eligible timed buff casters once", function()
    local spells = {
        1243, 1126, 19740, 19742, 20217, 469, -- Fortitude, Mark, Blessings, and Commanding Shout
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
            expect(w.emotes, "THANK target")
            w:advance(3)
            applyBuff(w, "target", 2)
            expect(w.emotes, "THANK target")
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
        expect(w.emotes, "THANK target")
    end
end)

local function expectRecoverableField(field, event)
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
        local aura = timedBuff(w, "target", 1243, id)
        aura[field] = client.secret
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
    expect(w.emotes, "THANK focus")
    updated(w, 74)
    added(w, w.auras[1])
    w:advance(2)
    expect(w.emotes, "THANK focus")
    expect(w.printed)
    assert(not touchedSecret)
end

test("unreadable aura fields never reach unit APIs and regen handles the active buff", function()
    for _, field in ipairs({ "spellId", "duration", "expirationTime", "sourceUnit", "isHelpful" }) do
        for _, event in ipairs({ "added", "updated" }) do
            expectRecoverableField(field, event)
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
            if outcome == "recovered" then expect(w.emotes, "THANK party1") else expect(w.emotes) end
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
    expect(w.emotes, "THANK target")
end)

for _, delivery in ipairs({ "added", "updated" }) do
    test("a solo player thanks the full caster name for " .. delivery .. " buffs", function()
        local random = generator()
        for shape = 1, 6 do
            local first = ({ "Lin", "Tao", "Paz" })[random(3)]
            local surname = ({ "Vale", "East", "Other" })[random(3)]
            local name = first .. " " .. surname
            local fields = { { name }, { first, surname }, { name, "" }, { name, surname },
                { first }, { name .. "-TestRealm" } }
            local expected = shape == 5 and {} or { "THANK " .. name }
            local w = world({ thankBuffers = true, openWorld = false })
            w.roster.target = fields[shape]
            local aura = timedBuff(w, "target", 1243, random(500))
            deliverBuff(w, aura, delivery == "updated")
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
                expect(w.emotes, "THANK focus")
                updated(w, id)
                added(w, recovered)
            else expect(w.emotes) end
            w:advance(2)
            if eligible then expect(w.emotes, "THANK focus") else expect(w.emotes) end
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
    expect(w.emotes, "THANK target")
    w:event("UNIT_AURA", "player", { addedAuras = { paz }, updatedAuraInstanceIDs = { 10, 30 } })
    w:advance(4)
    expect(w.emotes, "THANK target", "THANK focus", "THANK party1")
    expect(times, 10, 11, 12)
end)

test("regen checks the current buff for cast eligibility", function()
    for _, sample in ipairs({
        { spell = 1243, expected = "THANK focus" },
        { spell = 1243, helpful = false },
        { spell = 1243, source = "totem" },
        { spell = 1243, duration = 29, expirationTime = 89 },
        { spell = 1243, duration = 30, expirationTime = 90, expected = "THANK focus" },
        { spell = 1243, expirationTime = 60 },
        { spell = 465 },
        { spell = 8258 },
        { spell = 1999999, duration = 0 },
        { spell = 1999999, expirationTime = 0 },
        { spell = client.secret },
        { spell = 416863, duration = 0, expirationTime = 0, expected = "THANK focus" },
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
        if delay == 4 then expect(w.emotes, "THANK focus") else expect(w.emotes) end
    end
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
    expect(w.emotes, "THANK focus")
end)

for gap = 2, 4 do
    test("caster lookups " .. gap .. " seconds apart expire independently", function()
        for _, delay in ipairs({ 0.5, 4, 6 }) do
            local w = world()
            local lin, paz, tao = threeCasters(w)
            w.roster.target, paz.sourceUnit = nil, nil
            added(w, lin)
            w:advance(gap)
            w.auras[2] = paz
            w:event("UNIT_AURA", "player", { addedAuras = { paz } })
            w:advance(delay)
            expect(w.emotes)
            w.roster.target, paz.sourceUnit = { "Lin", "Vale" }, "focus"
            w:advance(2)
            if delay + gap < 5 then
                expect(w.emotes, "THANK target", "THANK focus")
            elseif delay < 5 then
                expect(w.emotes, "THANK focus")
                tao.auraInstanceID = paz.auraInstanceID
                w:buffs(tao)
                expect(w.emotes, "THANK focus", "THANK party1")
            else
                expect(w.emotes)
            end
        end
    end)
end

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
    expect(w.emotes, "THANK target")
end)

test("an unavailable instance lookup cannot invent a caster or prevent a later add", function()
    for _, unavailable in ipairs(unavailableAPIs) do
        local w = world(nil, function(clientWorld)
            clientWorld.api.C_UnitAuras.GetAuraDataByAuraInstanceID = unavailable or nil
        end)
        updated(w, 74)
        expect(w.emotes)
        applyBuff(w, "focus", 75)
        expect(w.emotes, "THANK focus")
    end
end)

test("a failed combat-end attempt consumes the one-second gap but no caster cooldown", function()
    local w = world()
    local times = recordAttemptTimes(w)
    w.emoteError = true
    combat(w, true)
    applyBuff(w, "target", 10)
    w:advance(31)
    expect(w.emotes)
    combat(w, false)
    expect(times, 31)
    assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
    w.emoteError = false
    applyBuff(w, "target", 11)
    w:advance(0.5)
    expect(times, 31)
    w:advance(0.5)
    expect(times, 31, 32)
    expect(w.emotes, "THANK target", "THANK target")
    w.serverNow = w.serverNow + 500
    w:advance(299)
    applyBuff(w, "target", 12)
    expect(times, 31, 32)
    w:advance(1)
    applyBuff(w, "target", 13)
    expect(times, 31, 32, 332)
end)

test("emote property starts the five-minute cooldown unless the call throws", function()
    local random = generator()
    for _, success in ipairs({ false, true }) do
        for mode = 0, 3 do
            local inCombat, isUpdate = mode >= 2, mode % 2 == 1
            local w = world()
            local times = {}
            local performEmote = w.api.C_ChatInfo.PerformEmote
            w.api.C_ChatInfo.PerformEmote = function(emote, unit)
                times[#times + 1] = w.now
                performEmote(emote, unit)
                if #times == 1 and not success then error("restricted emote") end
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
            local expected = { "THANK target", "THANK target" }
            if failed then expected[3] = "THANK target" end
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
    expect(w.emotes, "THANK focus")
    w:advance(1)
    applyBuff(w, "target", 11)
    expect(w.emotes, "THANK focus", "THANK target")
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
        expect(w.emotes, "THANK focus")
    end
end)

test("ending combat in the same frame preserves the gap between attempts", function()
    local w = world()
    local times = recordAttemptTimes(w)
    applyBuff(w, "target", 10)
    combat(w, true)
    applyBuff(w, "focus", 20)
    combat(w, false)
    expect(w.emotes, "THANK target")
    w:advance(2)
    expect(w.emotes, "THANK target", "THANK focus")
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
    expect(w.emotes, "THANK target")
    combat(w, false)
    w:advance(3)
    expect(w.emotes, "THANK target", "THANK focus", "THANK party1")
    expect(times, 0, 301, 302)
    combat(w, true)
    lin.expirationTime = w.now + 3600
    updated(w, 10, 20, 30)
    combat(w, false)
    w:advance(2)
    expect(times, 0, 301, 302, 304)
    expect(w.emotes, "THANK target", "THANK focus", "THANK party1", "THANK target")
end)

test("death clears queued thanks and ghosts skip new buffs", function()
    local w = world()
    w.casting = "Heal"
    applyBuff(w, "target", 10)
    w.dead = true
    w:event("PLAYER_DEAD")
    w.dead, w.casting = false, nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    w:advance(3)
    expect(w.emotes)

    local ghost = world()
    ghost.ghost = true
    applyBuff(ghost, "target", 20)
    expect(ghost.emotes)
end)

test("a delayed thank requires a surviving buff from that caster", function()
    for _, index in ipairs({ 2, 3 }) do
        local w = world()
        w.casting = "Heal"
        added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 19742, 20), timedBuff(w, "focus", 416863, 21))
        w:advance(1)
        local removed = table.remove(w.auras, index)
        table.remove(w.auras, 1)
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 10, removed.auraInstanceID } })
        w:advance(1)
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes, "THANK focus")
        applyBuff(w, "target", 11)
        w:advance(1)
        expect(w.emotes, "THANK focus", "THANK target")
    end
end)

test("separate aura events share one queue while casting or channeling", function()
    for _, activity in ipairs({ "casting", "channeling" }) do
        local w = world()
        local times = recordAttemptTimes(w)
        local lin, paz, tao = threeCasters(w)
        w:advance(17)
        w.auras = { paz }
        updated(w, 20)
        expect(w.emotes, "THANK focus")
        w[activity] = "Heal"
        w.auras = { paz, tao, lin }
        w:event("UNIT_AURA", "player", { addedAuras = { tao } })
        updated(w, 10)
        w:advance(2)
        expect(times, 17)
        w[activity] = nil
        w:event(activity == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
        w:advance(4)
        expect(w.emotes, "THANK focus", "THANK party1", "THANK target")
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
            expect(w.emotes, "THANK target")
        end
        w:advance(gaps[#gaps])
        local wisdom = timedBuff(w, "focus", 19742, 30)
        wisdom.duration, wisdom.expirationTime = 3600, w.now + 3600
        w.auras = { wisdom }
        updated(w, 30)
        if #gaps > 1 then
            expect(w.emotes, "THANK target", "THANK focus")
            expect(times, mageAt, w.now)
        else
            expect(w.emotes, "THANK focus")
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
            expect(w.emotes, "THANK target")

            w.auras[1], w.roster.focus = timedBuff(w, "focus", 19742, 20), { "Paz", "Other" }
            w:advance(2)
            expect(w.emotes, "THANK target", "THANK focus")
            assert(times[1] == 0 and times[2] >= 1)
            updated(w, 20)
            w:nextFrame()
            expect(w.emotes, "THANK target", "THANK focus")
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
                expect(w.emotes, "THANK focus")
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

test("queued aura attempts recheck the addon, Thank Buffers and zone settings and PvP eligibility", function()
    for _, blocked in ipairs({ "enabled", "thankBuffers", "thankOpenWorld", "arena", "pvp" }) do
        local w = world()
        added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20))
        local setting = w.option.settings[blocked]
        if setting then w:set(blocked, false) else w.zone = blocked end
        w:advance(2)
        expect(w.emotes, "THANK target")
        if setting then w:set(blocked, true) else w.zone = "none" end
        w:advance(2)
        expect(w.emotes, "THANK target")
        applyBuff(w, "focus", 21)
        expect(w.emotes, "THANK target", "THANK focus")
    end
end)

test("changing a different Thank Buffers zone keeps queued thanks in the current zone", function()
    local w = world()
    added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20))
    w:set("thankDungeons", false)
    w:advance(2)
    expect(w.emotes, "THANK target", "THANK focus")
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
            expected[index] = "THANK " .. unit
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
        expect(w.emotes, "THANK target", "THANK party1")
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
    expect(w.emotes, "THANK target")
    w.aurasSecret = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(3)
    expect(w.emotes, "THANK target", "THANK focus", "THANK party1")
end)

test("unchanged updates after cooldown are silent until expiration increases", function()
    local w = world()
    local times = recordAttemptTimes(w)
    local lin, paz, tao = threeCasters(w)
    w.auras = { lin, paz, tao }
    for _, aura in ipairs(w.auras) do aura.duration, aura.expirationTime = 3600, 3600 end
    updated(w, 30, 20, 10)
    w:advance(3)
    expect(w.emotes, "THANK party1", "THANK focus", "THANK target")
    for _, aura in ipairs(w.auras) do aura.expirationTime = 3603 end
    updated(w, 30, 20, 10)
    w:advance(299)
    updated(w, 10, 20, 30)
    w:advance(3)
    expect(times, 0, 1, 2)
    for _, aura in ipairs(w.auras) do aura.expirationTime = 3905 end
    updated(w, 10, 20, 30)
    w:advance(3)
    expect(w.emotes, "THANK party1", "THANK focus", "THANK target",
        "THANK target", "THANK focus", "THANK party1")
    expect(times, 0, 1, 2, 305, 306, 307)
end)

test("reload keeps the cooldown after a false emote return and discards unattempted combat buffs", function()
    local w = world(nil, function(clientWorld) clientWorld.now = 1000 end)
    w.emoteResult = false
    applyBuff(w, "target", 10)
    expect(w.emotes, "THANK target")
    combat(w, true)
    applyBuff(w, "focus", 20)
    expect(w.emotes, "THANK target")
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
    expect(w.emotes, "THANK focus")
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
    expect(first.emotes, "THANK target")
    local db = first.api.HoldThePullDB
    assert(db.thankBufferServerCooldowns["lin vale"] == 1000000)

    for _, reloadAt in ipairs({ 1000001, 1000300.75 }) do
        local reloaded = world({ thankBuffers = true, thankBufferServerCooldowns = {
            ["lin vale"] = db.thankBufferServerCooldowns["lin vale"],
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
        expect(reloaded.emotes, "THANK target")
    end
end)

test("reload discards malformed, expired, and future cooldowns", function()
    local w = world({
        thankBuffers = true,
        thankBufferServerCooldowns = {
            ["tao east"] = 998, ["paz other"] = 699, ["lin moonguard"] = 1001,
            ["lin"] = 999, ["nan east"] = 0 / 0, ["infinite east"] = math.huge, ["negative east"] = -1,
            ["string east"] = "999", ["fractional east"] = 999.5,
            ["UPPERCASE"] = 999, ["placeholder"] = 999, ["name-re alm"] = 999,
            [string.rep("a", 129)] = 999,
        },
    }, function(reloaded)
        reloaded.now, reloaded.serverNow, reloaded.reloading = 50000, 1000, true
        reloaded.roster.party1, reloaded.playerUnits.party1 = { "Tao", "East" }, true
    end)
    local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
    assert(next(saved) == "tao east" and saved["tao east"] == 998 and not next(saved, "tao east"))
    expect(w.emotes)
    local lin, paz, tao = threeCasters(w)
    added(w, tao, lin, paz)
    w:advance(2)
    expect(w.emotes, "THANK target", "THANK focus")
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
        expect(w.emotes, "THANK " .. units[order[2]], "THANK " .. units[order[1]])
    end
end)

test("namesake caster cooldowns use full names across added and updated buffs", function()
    local random = generator()
    for flags = 0, 7 do
        local same, saved, reverse = flags % 2 == 1, math.floor(flags / 2) % 2 == 1, flags >= 4
        local first = ({ "Lin", "Ada", "Fern" })[random(3)]
        local a, b = first .. " Vale", first .. (same and " Vale" or " West")
        local db = { thankBuffers = true }
        if saved then db.thankBufferServerCooldowns = { [a:lower()] = 999998 } end
        local w = world(db)
        w.roster.target, w.roster.focus = { first, "Vale" }, { b }
        local sources = reverse and { "focus", "target" } or { "target", "focus" }
        local expected, seen = {}, {}
        if saved then seen[a] = true end
        for _, source in ipairs(sources) do
            local name = source == "target" and a or b
            local aura = timedBuff(w, source, 1243, random(10000))
            added(w, aura)
            updated(w, aura.auraInstanceID)
            if not seen[name] then expected[#expected + 1], seen[name] = "THANK " .. source, true end
            w:advance(2)
            expect(w.emotes, unpack(expected))
        end
    end
end)

test("a saved cooldown applies only to the matching full name until expiry", function()
    local w = world({ thankBuffers = true, thankBufferServerCooldowns = { ["lin vale"] = 999998 } })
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

test("compound surnames retain their full target and cooldown across reload", function()
    local w = world({ thankBuffers = true, thankBufferServerCooldowns = { ["lin de vale"] = 999998 } })
    w.roster.target, w.roster.focus = { "Lin", "De Vale" }, { "Lin De West" }
    added(w, timedBuff(w, "target", 1243, 10), timedBuff(w, "focus", 1243, 20))
    expect(w.emotes, "THANK focus")
    w:advance(299)
    applyBuff(w, "target", 11)
    expect(w.emotes, "THANK focus", "THANK target")
    local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
    assert(saved["lin de west"] and saved["lin de vale"])
end)

test("175 paced casters keep independent cooldowns across reload", function()
    local w = world()
    local auras, expected = {}, {}
    local start = w.serverNow
    for index = 1, 175 do
        local unit, name = "raid" .. index, "Caster " .. index
        w.roster[unit], w.playerUnits[unit] = { name }, true
        auras[index], expected[index] = timedBuff(w, unit, 1243, index), "THANK " .. unit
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
    expect(reloaded.emotes, "THANK raid1")
    reloaded:advance(173)
    applyBuff(reloaded, "raid175", 178)
    expect(reloaded.emotes, "THANK raid1")
    reloaded:advance(1)
    applyBuff(reloaded, "raid175", 179)
    expect(reloaded.emotes, "THANK raid1", "THANK raid175")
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
    expect(reloaded.emotes, "THANK target")
    assert(countActive(db.thankBufferServerCooldowns, reloaded.serverNow) == 1)
end)

test("a Thank Buffers error leaves breaks and party markers running", function()
    local w = client.new({ thankBuffers = true }, nil, function(started, loaded)
        for _, name in ipairs({ "loadCooldowns", "onAura", "onEvent" }) do
            started.addon.thankBuffers[name] = function() error("simulated Thank Buffers failure") end
        end
        loaded()
        started:event("PLAYER_LOGIN")
        started:event("PLAYER_ENTERING_WORLD", true, false)
    end)
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. client.hold)
    w:event("UNIT_SPELLCAST_STOP", "player")
    w:event("UNIT_SPELLCAST_CHANNEL_STOP", "player")

    local updateMarks, updates = w.addon.partyMarks.update, 0
    w.addon.partyMarks.update = function(...)
        updates = updates + 1
        return updateMarks(...)
    end
    w.addon.settings.refresh("extras")
    assert(updates == 1)
    w:set("thankBuffers", false)

    w:power(100)
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
end)

test("a failed list read skips only that buff until it can be read again", function()
    local w = world()
    local lin, paz = threeCasters(w)
    local auras = w.api.C_UnitAuras
    local read, failing = auras.GetAuraDataByIndex, true
    auras.GetAuraDataByIndex = function(unit, index, filter)
        if failing and index == 1 then error("restricted aura") end
        return read(unit, index, filter)
    end
    w.casting = "Heal"
    added(w, lin, paz)
    w:buffs(lin, paz)
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes, "THANK Paz Other")
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
    failing = false
    w:advance(1)
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
end)

test("a failed aura field or secrecy check retries without losing the buff", function()
    for _, field in ipairs({ "auraInstanceID", "spellId", "isHelpful", "duration", "expirationTime" }) do
        for _, isUpdate in ipairs({ false, true }) do
            local w = world()
            local lin = timedBuff(w, "target", 1243, 10)
            local value = lin[field]
            lin[field] = nil
            setmetatable(lin, { __index = function(_, key)
                if key == field then error("restricted aura field") end
            end})
            w.auras = { lin }
            if isUpdate then updated(w, 10) else added(w, lin) end
            expect(w.emotes)
            setmetatable(lin, nil)[field] = value
            w:advance(1)
            expect(w.emotes, "THANK Lin Vale")
        end
    end
    for _, api in ipairs({ "ShouldAurasBeSecret", "ShouldUnitAuraIndexBeSecret", "ShouldUnitAuraInstanceBeSecret" }) do
        local w = world()
        w:advance(1)
        local read = w.api.C_Secrets[api]
        w.api.C_Secrets[api] = unavailableAPIs[2]
        w:buffs(timedBuff(w, "target", 1243, 10))
        expect(w.emotes)
        w.api.C_Secrets[api] = read
        w:advance(1)
        expect(w.emotes, "THANK Lin Vale")
    end
end)

test("queued thanks wait through an aura restriction and recheck the buff before sending", function()
    for _, notified in ipairs({ false, true }) do
        for _, outcome in ipairs({ "active", "removed" }) do
            local w = world()
            w.casting = "Heal"
            applyBuff(w, "target", 10)
            w.aurasSecret = true
            if notified then updated(w, 10) end
            w.casting = nil
            w:event("UNIT_SPELLCAST_STOP", "player")
            expect(w.emotes)

            w.aurasSecret = false
            if outcome == "removed" then w.auras = {} end
            w:event("UNIT_SPELLCAST_STOP", "player")
            if outcome == "active" then
                expect(w.emotes, "THANK Lin Vale")
            else
                expect(w.emotes)
                assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
                w:advance(1)
                applyBuff(w, "target", 11)
                expect(w.emotes, "THANK Lin Vale")
            end
        end
    end
end)

test("a hidden or failed update delays only that caster's queued thanks", function()
    for _, failure in ipairs({ "secret instance", "error", "secret", "missing" }) do
        local w = world()
        local lin, paz = threeCasters(w)
        w.casting = "Heal"
        added(w, lin, paz)
        if failure == "secret instance" then
            w.secretInstances[10] = true
        else
            w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function()
                if failure == "error" then error("restricted aura") end
                return failure == "secret" and client.secret or nil
            end
        end
        updated(w, 10)
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes, "THANK Paz Other")
        w.secretInstances[10] = nil
        w:advance(2)
        expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
    end
end)

test("an update with an unreadable buff ID rechecks queued buffs before sending", function()
    for _, change in ipairs({ "updatedAuraInstanceIDs", "removedAuraInstanceIDs" }) do
        local w = world()
        local lin, paz = threeCasters(w)
        w.casting = "Heal"
        added(w, lin, paz)
        w.casting, w.auras = nil, { paz }
        w:event("UNIT_AURA", "player", { [change] = { client.secret } })
        expect(w.emotes, "THANK Paz Other")
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
        assert(not w.secretInstanceLookup)
    end
end)

test("a buff slot hidden since login allows renewals but keeps unfamiliar buffs silent", function()
    local w = world(nil, function(player)
        local lin, paz = threeCasters(player)
        player.auras, player.secretIndex = { lin, paz }, 2
    end)
    local lin, paz, tao = w.auras[1], w.auras[2], select(3, threeCasters(w))
    lin.expirationTime = lin.expirationTime + 1
    w:buffs(lin, paz)
    w:advance(12)
    expect(w.emotes)
    w:buffs(lin, paz, tao)
    w:advance(1)
    expect(w.emotes)

    lin.expirationTime = w.now + 120
    updated(w, 10)
    expect(w.emotes, "THANK Lin Vale")
    w:advance(12)
    w.secretIndex = nil
    w:buffs(lin, paz, tao)
    w:advance(2)
    expect(w.emotes, "THANK Lin Vale")

    paz.expirationTime = w.now + 120
    updated(w, 20)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    w:advance(1)
    applyBuff(w, "party1", 40)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
end)

test("another restricted update extends the retry window but retries do not", function()
    for _, lifted in ipairs({ 8, 10 }) do
        local w = world()
        w.aurasSecret = true
        applyBuff(w, "target", 10)
        w:advance(4)
        updated(w, 10)
        w:advance(lifted - 4)
        w.aurasSecret = false
        w:advance(1)
        if lifted == 8 then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
    end
end)

test("an unknown caster does not extend the retry window for a hidden buff", function()
    local w = world()
    local lin, paz = threeCasters(w)
    w.secretInstances[10], paz.sourceUnit = true, nil
    added(w, lin)
    w:advance(3)
    w.auras = { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(0.5)
    paz.sourceUnit = "focus"
    w:advance(2.5)
    expect(w.emotes, "THANK Paz Other")
    w.secretInstances[10] = nil
    w:advance(2)
    expect(w.emotes, "THANK Paz Other")
end)

test("only confirmed self, controlled and non-player casters stop identity retries", function()
    local cases = {
        { name = "NPC", api = "GUIDIsPlayer", read = function() return false end },
        { name = "self", api = "UnitGUID", read = function() return casterGUID end },
        { name = "controlled unit", controlled = true },
        { name = "missing player check", api = "GUIDIsPlayer", read = false, retries = true },
        { name = "failed player check", api = "GUIDIsPlayer", read = unavailableAPIs[2], retries = true },
        { name = "secret player check", api = "GUIDIsPlayer", read = unavailableAPIs[3], retries = true },
        { name = "non-boolean player check", api = "GUIDIsPlayer", read = function() return 0 end, retries = true },
        { name = "missing caster GUID", api = "GetAuraCasterGUID", read = function() end, retries = true },
        { name = "empty caster GUID", api = "GetAuraCasterGUID", read = function() return "" end, retries = true },
        { name = "failed own GUID", api = "UnitGUID", read = unavailableAPIs[2], retries = true },
        { name = "unresolved name", unnamed = true, retries = true },
        { name = "failed group check", groupError = true, retries = true },
    }
    for _, case in ipairs(cases) do
        local w = world()
        mockGUIDLookups(w, case.api and { [case.api] = case.read })
        local api, lookups = w.api, 0
        local casterOf, unitGUID = api.C_UnitAuras.GetAuraCasterGUID, api.UnitGUID
        api.C_UnitAuras.GetAuraCasterGUID = function(...)
            lookups = lookups + 1
            return casterOf(...)
        end
        if case.controlled then
            w.controlledUnits.target = true
            api.UnitGUID = function(unit)
                if unit == "target" then return casterGUID end
                return unitGUID(unit)
            end
        end
        if case.unnamed then api.GetPlayerInfoByGUID, api.UnitNameFromGUID = nil, nil end
        if case.groupError then api.IsInRaid = unavailableAPIs[2] end
        added(w, timedBuff(w, nil, 1243, 20))
        w:advance(6)
        expect(w.emotes)
        assert((lookups > 1) == (case.retries == true), case.name .. " made " .. lookups .. " lookups")
    end
end)

test("Drums of War, Aura Mastery and Bloodlust earn thanks at their own durations", function()
    for _, sample in ipairs({
        { spell = 1259907, duration = 15, eligible = true },
        { spell = 416863, duration = 6, eligible = true },
        { spell = 1325968, duration = 30, eligible = true },
        { spell = 1259907, duration = 15, expires = 0 },
        { spell = 416863, duration = 6, expires = 0 },
        { spell = 1325968, duration = 30, expires = 0 },
        { spell = 1259907, duration = 0, expires = 25 },
        { spell = 1259907, duration = -1, expires = 25 },
        { spell = 1259907, duration = 15, source = "player" },
        { spell = 1259907, duration = 15, source = "pet" },
        { spell = 1259907, duration = 15, source = "totem" },
        { spell = 1259907, duration = 15, helpful = false },
        { spell = 1243, duration = 15 },
        { spell = 1243, duration = 29 },
    }) do
        for _, isUpdate in ipairs({ false, true }) do
            local w = world()
            w.roster.totem = { "Totem" }
            w:advance(10)
            local aura = buff(sample.source or "target", sample.spell, 10)
            aura.isHelpful = sample.helpful ~= false
            aura.duration, aura.expirationTime = sample.duration, sample.expires or w.now + sample.duration
            deliverBuff(w, aura, isUpdate)
            if sample.eligible then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
        end
    end

    local w = world()
    w.casting = "Heal"
    local mastery = timedBuff(w, "target", 416863, 10)
    mastery.duration, mastery.expirationTime = 6, w.now + 6
    added(w, mastery)
    w:advance(6)
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes)
end)

test("a secret cast or channel counts as still casting", function()
    for _, activity in ipairs({ "casting", "channeling" }) do
        local hidden, checked = {}, false
        local w = world(nil, function(player)
            player.api.issecretvalue = function(value)
                if value == hidden then checked = true end
                return value == client.secret or value == hidden
            end
        end)
        w[activity] = hidden
        applyBuff(w, "target", 10)
        expect(w.emotes)
        assert(checked, activity .. " was compared without a secrecy check")
        w[activity] = nil
        w:event(activity == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
        expect(w.emotes, "THANK Lin Vale")
    end
end)

test("an unusable live name keeps caster retries running until the full name loads", function()
    for _, fields in ipairs({ { "" }, { "Lin\n" }, { "Lin", "Va\nle" }, { "Lin", "-" } }) do
        for _, source in ipairs({ false, "target" }) do
            local w = world()
            mockGUIDLookups(w, { GetPlayerInfoByGUID = false, UnitNameFromGUID = false })
            local unitGUID = w.api.UnitGUID
            w.api.UnitGUID = function(unit)
                if unit == "target" then return casterGUID end
                return unitGUID(unit)
            end
            w.roster.target = fields
            added(w, timedBuff(w, source or nil, 1243, 20))
            w:advance(1)
            expect(w.emotes)
            w.roster.target = { "Lin", "Vale" }
            w:advance(1)
            expect(w.emotes, "THANK Lin Vale")
        end
    end
end)

test("a restriction noticed while casting rechecks queued buffs after the cast", function()
    for _, trigger in ipairs({ "cast stop", "delivery timer" }) do
        for _, outcome in ipairs({ "active", "removed" }) do
            local w = world()
            local lin, paz = threeCasters(w)
            if trigger == "cast stop" then w.casting = "Heal" end
            added(w, lin, paz)
            w.casting, w.aurasSecret = "Heal", true
            if trigger == "cast stop" then
                w:event("UNIT_SPELLCAST_STOP", "player")
            else
                w:advance(1)
            end
            if outcome == "removed" then w.auras = { lin } end
            w.aurasSecret, w.casting = false, nil
            w:event("UNIT_SPELLCAST_STOP", "player")
            w:advance(2)
            if outcome == "active" then
                expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
            else
                expect(w.emotes, "THANK Lin Vale")
                assert(w.api.HoldThePullDB.thankBufferServerCooldowns["paz other"] == nil)
                applyBuff(w, "focus", 21)
                expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
            end
        end
    end
end)

test("a queued buff hidden during its recheck gets a full retry window", function()
    for _, cause in ipairs({ "unreadable removal", "aura restriction" }) do
        for _, lifted in ipairs({ 4, 6 }) do
            local w = world()
            w.casting = "Heal"
            applyBuff(w, "target", 10)
            w:advance(1)
            if cause == "unreadable removal" then
                w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { client.secret } })
            else
                w.casting, w.aurasSecret = nil, true
                w:event("UNIT_SPELLCAST_STOP", "player")
            end
            w.casting, w.aurasSecret, w.secretIndex = nil, false, 1
            w:event("UNIT_SPELLCAST_STOP", "player")
            w:advance(lifted)
            expect(w.emotes)
            w.secretIndex = nil
            w:advance(1)
            if lifted == 4 then expect(w.emotes, "THANK Lin Vale") else expect(w.emotes) end
        end
    end
end)

test("rechecking queued buffs does not extend a retry window already open", function()
    local w = world()
    local lin, paz = threeCasters(w)
    w.secretInstances[10] = true
    added(w, lin)
    w:advance(3)
    w.casting, w.auras = "Heal", { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { client.secret } })
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes, "THANK Paz Other")
    w:advance(3)
    w.secretInstances[10] = nil
    w:advance(3)
    expect(w.emotes, "THANK Paz Other")
end)

test("a late retry still looks up a caster added while it was waiting", function()
    local w = world()
    local lin, paz = threeCasters(w)
    paz.sourceUnit, w.secretInstances[10] = nil, true
    local lag, after = 0, w.api.C_Timer.After
    w.api.C_Timer.After = function(delay, fn) after(delay + lag, fn) end
    added(w, lin)
    w:advance(4.25)
    lag = 1
    w:advance(0.5)
    lag, w.auras = 0, { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    paz.sourceUnit = "focus"
    w:advance(0.25)
    expect(w.emotes)
    w:advance(1.5)
    expect(w.emotes, "THANK Paz Other")
end)

test("a caster lookup leaves another buff's expired retry window closed", function()
    for _, arrival in ipairs({ 3, 6 }) do
        for _, hiddenBy in ipairs({ "instance", "slot" }) do
            local w = world()
            local lin, paz = threeCasters(w)
            paz.sourceUnit = nil
            if hiddenBy == "instance" then w.secretInstances[10] = true else w.secretIndex = 1 end
            added(w)
            w.auras = { lin }
            w:event("UNIT_AURA", "player", {})
            w:advance(arrival)
            w.auras = { lin, paz }
            w:event("UNIT_AURA", "player", { addedAuras = { paz } })
            w:advance(6.5 - arrival)
            w.secretInstances[10], w.secretIndex = nil, nil
            w:advance(1)
            expect(w.emotes)
            paz.sourceUnit = "focus"
            w:advance(0.5)
            expect(w.emotes, "THANK Paz Other")
            w:advance(4)
            expect(w.emotes, "THANK Paz Other")
            w:buffs(lin, paz)
            expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
        end
    end
end)

test("a pending caster lookup survives a restriction after the shared retry window", function()
    local w = world()
    local lin, paz = threeCasters(w)
    paz.sourceUnit, w.secretInstances[10] = nil, true
    added(w, lin)
    w:advance(3)
    w.auras = { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(2.5)
    local read, restrictedReads = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID, 0
    w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(...)
        if w.aurasSecret then restrictedReads = restrictedReads + 1 end
        return read(...)
    end
    w.aurasSecret, paz.sourceUnit = true, "focus"
    w:advance(1)
    expect(w.emotes)
    assert(restrictedReads == 0)
    w.aurasSecret = false
    w:advance(0.5)
    expect(w.emotes, "THANK Paz Other")
end)

test("a restriction while the next thank is spaced out rechecks the queued buff", function()
    for _, outcome in ipairs({ "active", "removed" }) do
        local w = world()
        local lin, paz = threeCasters(w)
        added(w, lin, paz)
        w:advance(0.5)
        w.aurasSecret = true
        w:event("UNIT_SPELLCAST_STOP", "player")
        if outcome == "removed" then w.auras = { lin } end
        w.aurasSecret = false
        w:advance(2)
        if outcome == "active" then
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
        else
            expect(w.emotes, "THANK Lin Vale")
            assert(w.api.HoldThePullDB.thankBufferServerCooldowns["paz other"] == nil)
            applyBuff(w, "focus", 21)
            expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
        end
    end
end)

test("a queued buff recheck gets a full retry window after an earlier one expired", function()
    for _, cause in ipairs({ "unreadable removal", "aura restriction" }) do
        for _, lifted in ipairs({ 4, 6 }) do
            local w = world()
            local lin, paz = threeCasters(w)
            w.secretInstances[10] = true
            added(w, lin)
            w:advance(6)
            w.casting, w.auras = "Heal", { lin, paz }
            w:event("UNIT_AURA", "player", { addedAuras = { paz } })
            if cause == "unreadable removal" then
                w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { client.secret } })
            else
                w.aurasSecret = true
                w:event("UNIT_SPELLCAST_STOP", "player")
            end
            w.casting, w.aurasSecret, w.secretIndex = nil, false, 2
            w:event("UNIT_SPELLCAST_STOP", "player")
            w:advance(lifted)
            expect(w.emotes)
            w.secretIndex = nil
            w:advance(1)
            if lifted == 4 then expect(w.emotes, "THANK Paz Other") else expect(w.emotes) end
        end
    end
end)

-- Lin's buff outlasts the shared retry window. The other casters are still pending when a removal goes unread.
local function staleLookup(...)
    local w = world()
    local lin = threeCasters(w)
    w.secretInstances[10] = true
    added(w, lin)
    w:advance(3)
    local pending = {}
    for i = 1, select("#", ...) do
        pending[i] = timedBuff(w, nil, 1243, 10 + i * 10)
        w.auras[i + 1] = pending[i]
    end
    w:event("UNIT_AURA", "player", { addedAuras = pending })
    w:advance(2.5)
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { client.secret } })
    w.secretInstances[10] = nil
    for i, unit in ipairs({ ... }) do pending[i].sourceUnit = unit end
    return w, lin, pending
end

test("a late caster lookup leaves unrelated buffs for the next aura event", function()
    local w = staleLookup("focus")
    w:advance(4)
    expect(w.emotes, "THANK Paz Other")
    w:event("UNIT_AURA", "player", {})
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
end)

test("a late caster lookup leaves another queued thank waiting for its recheck", function()
    for _, outcome in ipairs({ "active", "removed" }) do
        local w, lin, pending = staleLookup("focus")
        local tao = timedBuff(w, "party1", 1243, 30)
        w.casting, w.auras = "Heal", { lin, pending[1], tao }
        w:event("UNIT_AURA", "player", { addedAuras = { tao } })
        if outcome == "removed" then w.auras = { lin, pending[1] } end
        w.casting = nil
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
        w:event("UNIT_SPELLCAST_STOP", "player")
        w:advance(2)
        if outcome == "active" then
            expect(w.emotes, "THANK Paz Other", "THANK Tao East", "THANK Lin Vale")
        else
            expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
            assert(w.api.HoldThePullDB.thankBufferServerCooldowns["tao east"] == nil)
        end
    end
end)

test("spaced thanks from a late caster lookup recheck only their own buffs", function()
    for _, outcome in ipairs({ "active", "removed", "aura event" }) do
        local w, lin, pending = staleLookup("focus", "party1")
        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local second = pazFirst and "THANK Tao East" or "THANK Paz Other"
        if outcome == "removed" then
            w.auras = { lin, pending[pazFirst and 1 or 2] }
        elseif outcome == "aura event" then
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { client.secret } })
        end
        w:advance(4)
        if outcome == "active" then
            expect(w.emotes, first, second)
        elseif outcome == "removed" then
            expect(w.emotes, first)
        else
            expect(w.emotes, first, second, "THANK Lin Vale")
        end
    end
end)

test("a spaced thank from a late caster lookup leaves the buff already thanked unread", function()
    local w = staleLookup("focus", "party1")
    w:advance(0.5)
    assert(#w.emotes == 1)
    local waiting = w.emotes[1] == "THANK Paz Other" and 30 or 20
    local auras, reads = w.api.C_UnitAuras, {}
    local read = auras.GetAuraDataByAuraInstanceID
    auras.GetAuraDataByAuraInstanceID = function(unit, id)
        reads[#reads + 1] = id
        return read(unit, id)
    end
    w:advance(4)
    assert(#w.emotes == 2)
    expect(reads, waiting)
end)

test("rejected updates and partial scans clear stale known buffs while unreadable fields still retry", function()
    local rejections = {
        { name = "expired", mutate = function(aura, w) aura.expirationTime = w.now end },
        { name = "harmful", mutate = function(aura) aura.isHelpful = false end },
        { name = "ignored", mutate = function(aura) aura.spellId = 465 end },
        { name = "short", mutate = function(aura) aura.duration = 20 end },
    }
    for _, mode in ipairs({ "updated", "partial rescan" }) do
        for _, rejection in ipairs(rejections) do
            local w = world()
            w:nextFrame()
            local lin, paz = threeCasters(w)
            w.casting = "Heal"
            added(w, lin, paz)
            rejection.mutate(lin, w)
            if mode == "updated" then
                updated(w, 10)
            else
                w.secretIndex = 2
                w:buffs(lin, paz)
            end
            w.casting = nil
            w:event("UNIT_SPELLCAST_STOP", "player")
            if mode == "updated" then
                expect(w.emotes, "THANK Paz Other")
            else
                expect(w.emotes)
            end
            w.secretIndex = nil
            w.auras = { timedBuff(w, "target", 1243, 10) }
            w:advance(1)
            updated(w, 10)
            if mode == "updated" then
                expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
            else
                expect(w.emotes, "THANK Lin Vale")
            end
        end
    end

    local w = world()
    local lin = timedBuff(w, "target", 1243, 10)
    w.casting = "Heal"
    added(w, lin)
    lin.spellId = client.secret
    updated(w, 10)
    w.casting = nil
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes)
    lin.spellId = 1243
    w:advance(1)
    expect(w.emotes, "THANK Lin Vale")
end)

test("caster lookups safely clear buffs that become ineligible or expired mid-retry", function()
    for _, kind in ipairs({ "expired", "harmful", "ignored", "short" }) do
        local w = world()
        local _, paz, tao = threeCasters(w)
        paz.sourceUnit, tao.sourceUnit = nil, nil
        added(w, paz, tao)
        if kind == "expired" then paz.expirationTime = w.now
        elseif kind == "harmful" then paz.isHelpful = false
        elseif kind == "ignored" then paz.spellId = 465
        else paz.duration = 15 end
        tao.sourceUnit = "party1"
        local pazReads = 0
        local read = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
        w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
            if id == 20 then pazReads = pazReads + 1 end
            return read(unit, id)
        end
        w:advance(6)
        expect(w.emotes, "THANK Tao East")
        assert(pazReads == 1, kind .. " kept polling after rejection (" .. pazReads .. " reads)")
    end

    for _, kind in ipairs({ "expired", "harmful", "ignored", "short" }) do
        local w, _, pending = staleLookup("focus", "party1")
        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local waiting = pending[pazFirst and 2 or 1]
        if kind == "expired" then waiting.expirationTime = w.now
        elseif kind == "harmful" then waiting.isHelpful = false
        elseif kind == "ignored" then waiting.spellId = 465
        else waiting.duration = 15 end
        w:advance(4)
        expect(w.emotes, first)
    end
end)

test("full rescans do not re-lookup already-resolved player, self, or NPC buffs", function()
    local w = world()
    local guidCalls = mockGUIDLookups(w, {
        GetAuraCasterGUID = function(_, id)
            return id == 20 and casterGUID or "Creature-0-1-1-1-100-00000001"
        end,
        GUIDIsPlayer = function(guid) return guid == casterGUID end,
    })
    w.roster.npc = { "Guard", "Vale" }
    local liveBuff = timedBuff(w, "focus", 1243, 10)
    local guidBuff = timedBuff(w, nil, 19742, 20)
    local selfBuff = timedBuff(w, "player", 20217, 30)
    local npcLive = timedBuff(w, "npc", 1126, 40)
    local npcGuid = timedBuff(w, nil, 469, 50)
    added(w, liveBuff, guidBuff, selfBuff, npcLive, npcGuid)
    w:advance(2)
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")

    local unitChecks, timers = 0, 0
    for _, name in ipairs({ "UnitIsUnit", "UnitIsOwnerOrControllerOfUnit", "UnitIsPlayer", "UnitName" }) do
        local original = w.api[name]
        w.api[name] = function(...)
            unitChecks = unitChecks + 1
            return original(...)
        end
    end
    local after = w.api.C_Timer.After
    w.api.C_Timer.After = function(...)
        timers = timers + 1
        return after(...)
    end
    local guidBefore = #guidCalls
    w.roster.focus = { client.secret }
    w:buffs(liveBuff, guidBuff, selfBuff, npcLive, npcGuid)
    combat(w, true)
    combat(w, false)
    w:advance(6)
    assert(unitChecks == 0, "rescan re-checked live units (" .. unitChecks .. " calls)")
    assert(#guidCalls == guidBefore, "rescan re-ran GUID lookups")
    assert(timers == 0, "rescan opened retry timers on resolved buffs (" .. timers .. ")")
    expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
end)

test("a failed or nil recheck on a resolved buff keeps its caster name without opening a polling loop", function()
    for _, failure in ipairs({ "secret name", "npc", "self" }) do
        local w = world()
        w:nextFrame()
        local _, paz = threeCasters(w)
        w.casting = "Heal"
        added(w, paz)
        local replacement = timedBuff(w, "party1", 1243, 20)
        replacement.expirationTime = paz.expirationTime
        if failure == "secret name" then
            w.roster.party1 = { client.secret }
        elseif failure == "npc" then
            w.playerUnits.party1 = false
        else
            w.selfUnits.party1 = true
        end
        local timers, after = 0, w.api.C_Timer.After
        w.api.C_Timer.After = function(...)
            timers = timers + 1
            return after(...)
        end
        w:buffs(replacement)
        assert(timers == 0, failure .. " opened a polling loop")
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes, "THANK Paz Other")

        local other = timedBuff(w, "target", 1243, 20)
        other.expirationTime = paz.expirationTime
        w:buffs(other)
        w:advance(1)
        expect(w.emotes, "THANK Paz Other", "THANK Lin Vale")
    end
end)

test("retry schedules the earliest active deadline and never skips the final rescan", function()
    local w = world()
    local lin, paz = threeCasters(w)
    w.secretInstances[10], paz.sourceUnit = true, nil
    local minDelay, after = math.huge, w.api.C_Timer.After
    w.api.C_Timer.After = function(delay, fn)
        minDelay = math.min(minDelay, delay)
        return after(delay, fn)
    end
    added(w, lin)
    w:advance(3.1)
    w.auras = { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(1.8)
    assert(w.now < 5)
    w.secretInstances[10] = nil
    w:advance(0.15)
    expect(w.emotes, "THANK Lin Vale")
    w:advance(1)
    paz.sourceUnit = "focus"
    w:advance(1)
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    assert(minDelay >= 0, "negative timer delay: " .. tostring(minDelay))
end)

test("an unknown caster alone uses targeted lookups without opening shared full rescans", function()
    local w = world()
    local paz = timedBuff(w, nil, 1243, 20)
    local indexReads, instanceReads = 0, 0
    local byIndex, byID = w.api.C_UnitAuras.GetAuraDataByIndex, w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
    w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
        indexReads = indexReads + 1
        return byIndex(...)
    end
    w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(...)
        instanceReads = instanceReads + 1
        return byID(...)
    end
    added(w, paz)
    indexReads, instanceReads = 0, 0
    w:advance(2)
    assert(indexReads == 0, "unknown caster triggered " .. indexReads .. " full-scan index reads")
    assert(instanceReads > 0, "unknown caster did not run targeted instance lookups")
    paz.sourceUnit = "focus"
    w:advance(1)
    expect(w.emotes, "THANK Paz Other")
    assert(indexReads == 0, "unknown caster resolution triggered a full rescan")
end)

test("a restricted spaced late-lookup thank keeps ownership, retries boundedly, and never starts a rescan", function()
    for _, outcome in ipairs({ "recovers", "expires" }) do
        local w, _, pending = staleLookup("focus", "party1")
        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local second = pazFirst and "THANK Tao East" or "THANK Paz Other"
        local waitingID = pending[pazFirst and 2 or 1].auraInstanceID

        local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
        w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
            indexReads = indexReads + 1
            return byIndex(...)
        end
        w.secretInstances[waitingID] = true
        w:advance(outcome == "recovers" and 2 or 6.5)
        expect(w.emotes, first)
        w.secretInstances[waitingID] = nil
        w:advance(1)
        if outcome == "recovers" then
            expect(w.emotes, first, second)
        else
            expect(w.emotes, first)
        end
        assert(indexReads == 0, outcome .. " escalated to " .. indexReads .. " full-scan reads")
    end
end)

test("casting errors and timer callback errors stay isolated and clear timer handles", function()
    for _, api in ipairs({ "UnitCastingInfo", "UnitChannelInfo" }) do
        local w = world()
        local original = w.api[api]
        w.api[api] = unavailableAPIs[2]
        applyBuff(w, "target", 10)
        expect(w.emotes)
        w.api[api] = original
        w:event(api == "UnitCastingInfo" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
        expect(w.emotes, "THANK Lin Vale")

        local lookupWorld = staleLookup("focus")
        local indexReads, byIndex = 0, lookupWorld.api.C_UnitAuras.GetAuraDataByIndex
        lookupWorld.api.C_UnitAuras.GetAuraDataByIndex = function(...)
            indexReads = indexReads + 1
            return byIndex(...)
        end
        local origCast = lookupWorld.api[api]
        lookupWorld.api[api] = unavailableAPIs[2]
        lookupWorld:advance(1)
        expect(lookupWorld.emotes)
        lookupWorld.api[api] = origCast
        lookupWorld:event(api == "UnitCastingInfo" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
        expect(lookupWorld.emotes, "THANK Paz Other")
        assert(indexReads == 0, api .. " error skipped lookup ownership (" .. indexReads .. " full-scan reads)")
    end

    local w = world()
    local lin, paz = threeCasters(w)
    added(w, lin, paz)
    expect(w.emotes, "THANK Lin Vale")
    local getTime, failOnce = w.api.GetTime, true
    w.api.GetTime = function()
        if failOnce then
            failOnce = false
            error("simulated delivery timer error")
        end
        return getTime()
    end
    w:advance(1.5)
    expect(w.emotes, "THANK Lin Vale")
    w:event("UNIT_SPELLCAST_STOP", "player")
    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")

    local retryWorld = world()
    retryWorld.secretInstances[10] = true
    applyBuff(retryWorld, "target", 10)
    local retryTime, failRetry = retryWorld.api.GetTime, true
    retryWorld.api.GetTime = function()
        if failRetry then
            failRetry = false
            error("simulated retry timer error")
        end
        return retryTime()
    end
    retryWorld:advance(0.5)
    updated(retryWorld, 10)
    retryWorld.secretInstances[10] = nil
    retryWorld:advance(1)
    expect(retryWorld.emotes, "THANK Lin Vale")

    local retrySchedWorld = world()
    retrySchedWorld.secretInstances[10] = true
    local retryAfter, failRetrySched = retrySchedWorld.api.C_Timer.After, true
    retrySchedWorld.api.C_Timer.After = function(delay, fn)
        if failRetrySched then
            failRetrySched = false
            error("simulated retry schedule error")
        end
        return retryAfter(delay, fn)
    end
    applyBuff(retrySchedWorld, "target", 10)
    updated(retrySchedWorld, 10)
    retrySchedWorld.secretInstances[10] = nil
    retrySchedWorld:advance(1)
    expect(retrySchedWorld.emotes, "THANK Lin Vale")

    local schedWorld = world()
    local lin2, paz2 = threeCasters(schedWorld)
    local after, failSchedule = schedWorld.api.C_Timer.After, true
    schedWorld.api.C_Timer.After = function(delay, fn)
        if failSchedule then
            failSchedule = false
            error("simulated schedule error")
        end
        return after(delay, fn)
    end
    added(schedWorld, lin2, paz2)
    expect(schedWorld.emotes, "THANK Lin Vale")
    schedWorld:advance(1)
    schedWorld:event("UNIT_SPELLCAST_STOP", "player")
    expect(schedWorld.emotes, "THANK Lin Vale", "THANK Paz Other")
end)

test("GUID lookup fails closed on unreadable identity or ownership checks and falls back only on live name failure",
function()
    for _, checkAPI in ipairs({ "UnitIsUnit", "UnitIsOwnerOrControllerOfUnit", "UnitIsPlayer" }) do
        for _, bad in ipairs({ unavailableAPIs[2], unavailableAPIs[3] }) do
            for _, controlled in ipairs({ false, true }) do
                local w = world()
                local calls = mockGUIDLookups(w)
                local unitGUID = w.api.UnitGUID
                w.api.UnitGUID = function(unit)
                    if unit == "target" then return casterGUID end
                    return unitGUID(unit)
                end
                w.controlledUnits.target = controlled
                local original = w.api[checkAPI]
                w.api[checkAPI] = bad
                added(w, timedBuff(w, nil, 1243, 20))
                expect(w.emotes)
                for _, called in ipairs(calls) do
                    assert(called ~= "GetPlayerInfoByGUID" and called ~= "UnitNameFromGUID",
                        checkAPI .. " fell through to GUID name API")
                end
                w.api[checkAPI] = original
                w:advance(1)
                if controlled then expect(w.emotes) else expect(w.emotes, "THANK Lin Vale") end
            end
        end
    end

    for _, groupFailure in ipairs({ "IsInRaid error", "IsInRaid secret", "GetNumGroupMembers secret",
        "party UnitGUID error", "party UnitGUID secret" }) do
        local w = world()
        local calls = mockGUIDLookups(w)
        local origRaid, origCount, origGUID = w.api.IsInRaid, w.api.GetNumGroupMembers, w.api.UnitGUID
        if groupFailure == "IsInRaid error" then w.api.IsInRaid = unavailableAPIs[2]
        elseif groupFailure == "IsInRaid secret" then w.api.IsInRaid = unavailableAPIs[3]
        elseif groupFailure == "GetNumGroupMembers secret" then w.api.GetNumGroupMembers = unavailableAPIs[3]
        else
            w.api.UnitGUID = function(unit)
                if unit == "party1" then
                    if groupFailure == "party UnitGUID error" then error("restricted guid") end
                    return client.secret
                end
                return origGUID(unit)
            end
        end
        added(w, timedBuff(w, nil, 1243, 20))
        expect(w.emotes)
        for _, called in ipairs(calls) do
            assert(called ~= "GetPlayerInfoByGUID" and called ~= "UnitNameFromGUID",
                groupFailure .. " fell through to GUID name API")
        end
        w.api.IsInRaid, w.api.GetNumGroupMembers, w.api.UnitGUID = origRaid, origCount, origGUID
        w:advance(1)
        expect(w.emotes, "THANK Lin Vale")
    end

    for _, nameFailure in ipairs({ "secret", "error", "first name" }) do
        local w = world()
        mockGUIDLookups(w)
        local unitGUID = w.api.UnitGUID
        w.api.UnitGUID = function(unit)
            if unit == "target" then return casterGUID end
            return unitGUID(unit)
        end
        if nameFailure == "secret" then
            w.roster.target = { client.secret }
        elseif nameFailure == "error" then
            w.api.UnitName = unavailableAPIs[2]
        else
            w.roster.target = { "Lin" }
        end
        added(w, timedBuff(w, nil, 1243, 20))
        expect(w.emotes, "THANK Lin Vale")
    end
end)

test("an incomplete initial same-frame full scan keeps baseline classification across retries", function()
    for _, hidden in ipairs({ "index", "instance", "field" }) do
        local w = world()
        local lin, paz, tao = threeCasters(w)
        if hidden == "index" then w.secretIndex = 2
        elseif hidden == "instance" then w.secretInstances[20] = true
        else paz.spellId = client.secret end
        w:buffs(lin, paz)
        w:advance(0.5)
        w.secretIndex, w.secretInstances[20], paz.spellId = nil, nil, 1243
        w:advance(1)
        expect(w.emotes)

        paz.expirationTime = w.now + 120
        updated(w, 20)
        expect(w.emotes, "THANK Paz Other")
        w:advance(1)
        w.auras = { lin, paz, tao }
        w:event("UNIT_AURA", "player", { addedAuras = { tao } })
        expect(w.emotes, "THANK Paz Other", "THANK Tao East")
    end
end)

test("drain schedules recovery when ShouldAurasBeSecret fails without any further event", function()
    for _, failure in ipairs({ "true", "secret", "error" }) do
        for _, outcome in ipairs({ "active", "removed" }) do
            local w = world()
            local lin, paz = threeCasters(w)
            added(w, lin, paz)
            expect(w.emotes, "THANK Lin Vale")
            local original = w.api.C_Secrets.ShouldAurasBeSecret
            w.api.C_Secrets.ShouldAurasBeSecret = function()
                if failure == "true" then return true end
                if failure == "secret" then return client.secret end
                error("restricted secret check")
            end
            w:advance(1.5)
            expect(w.emotes, "THANK Lin Vale")
            if outcome == "removed" then w.auras = { lin } end
            w.api.C_Secrets.ShouldAurasBeSecret = original
            w:advance(1)
            if outcome == "active" then
                expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
            else
                expect(w.emotes, "THANK Lin Vale")
            end
        end
    end
end)

test("late-lookup drain schedules bounded recovery on ShouldAurasBeSecret failure without starting a rescan", function()
    for _, outcome in ipairs({ "recovers", "expires" }) do
        local w = staleLookup("focus", "party1")
        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local second = pazFirst and "THANK Tao East" or "THANK Paz Other"

        local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
        w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
            indexReads = indexReads + 1
            return byIndex(...)
        end
        local original, secretCalls = w.api.C_Secrets.ShouldAurasBeSecret, 0
        w.api.C_Secrets.ShouldAurasBeSecret = function()
            secretCalls = secretCalls + 1
            if secretCalls >= 2 then return true end
            return original()
        end
        w:advance(outcome == "recovers" and 1.5 or 6.5)
        expect(w.emotes, first)
        w.api.C_Secrets.ShouldAurasBeSecret = original
        w:advance(1)
        if outcome == "recovers" then
            expect(w.emotes, first, second)
        else
            expect(w.emotes, first)
        end
        assert(indexReads == 0, outcome .. " triggered " .. indexReads .. " full-scan reads")
    end
end)

test("unrelated aura deltas and cast stops preserve targeted late-lookup delivery", function()
    local interruptions = {
        { name = "cast stop", run = function(w) w:event("UNIT_SPELLCAST_STOP", "player") end },
        { name = "channel stop", run = function(w) w:event("UNIT_SPELLCAST_CHANNEL_STOP", "player") end },
        { name = "unrelated removal", run = function(w)
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 999 } })
        end },
        { name = "ignored add", run = function(w)
            w:event("UNIT_AURA", "player", { addedAuras = { timedBuff(w, "target", 465, 99) } })
        end },
        { name = "self add", run = function(w)
            w:event("UNIT_AURA", "player", { addedAuras = { timedBuff(w, "player", 1243, 98) } })
        end },
    }
    for _, interruption in ipairs(interruptions) do
        local w = staleLookup("focus", "party1")
        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local second = pazFirst and "THANK Tao East" or "THANK Paz Other"
        interruption.run(w)
        w:advance(4)
        expect(w.emotes, first, second)
    end

    for _, activity in ipairs({ "casting", "channeling" }) do
        for _, outcome in ipairs({ "active", "removed" }) do
            local w, lin, pending = staleLookup("focus", "party1")
            w:advance(0.5)
            assert(#w.emotes == 1)
            local pazFirst = w.emotes[1] == "THANK Paz Other"
            local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
            local second = pazFirst and "THANK Tao East" or "THANK Paz Other"
            w[activity] = "Heal"
            w:advance(1.5)
            expect(w.emotes, first)
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 999 } })
            w:event(activity == "casting" and "UNIT_SPELLCAST_CHANNEL_STOP" or "UNIT_SPELLCAST_STOP", "player")
            if outcome == "removed" then w.auras = { lin, pending[pazFirst and 1 or 2] } end
            w[activity] = nil
            w:event(activity == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
            w:advance(2)
            if outcome == "active" then
                expect(w.emotes, first, second)
            else
                expect(w.emotes, first)
            end
        end
    end

    for _, activity in ipairs({ "casting", "channeling" }) do
        for _, outcome in ipairs({ "active", "removed" }) do
            local w, lin = staleLookup("focus")
            local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
            w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
                indexReads = indexReads + 1
                return byIndex(...)
            end
            w[activity] = "Heal"
            w:advance(1)
            expect(w.emotes)
            if outcome == "removed" then w.auras = { lin } end
            w[activity] = nil
            w:event(activity == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP", "player")
            w:advance(2)
            if outcome == "active" then
                expect(w.emotes, "THANK Paz Other")
            else
                expect(w.emotes)
            end
            assert(indexReads == 0, activity .. " stop escalated to " .. indexReads .. " full-scan reads")
        end
    end
end)

test("a complete rescan clears retryUntil even while a caster lookup remains pending", function()
    local w = world()
    local lin, paz, tao = threeCasters(w)
    w.secretInstances[10], paz.sourceUnit = true, nil
    added(w, lin)
    w.auras = { lin, paz }
    w:event("UNIT_AURA", "player", { addedAuras = { paz } })
    w:advance(1)
    w.secretInstances[10] = nil
    w:advance(0.3)
    expect(w.emotes, "THANK Lin Vale")

    local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
    w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
        indexReads = indexReads + 1
        return byIndex(...)
    end
    w:advance(1)
    assert(indexReads == 0, "complete rescan left " .. indexReads .. " full-scan reads running")

    -- A later stale buff gets its own full 5s window rather than inheriting the cleared one.
    w.casting, w.auras = "Heal", { lin, paz, tao }
    w:event("UNIT_AURA", "player", { addedAuras = { tao } })
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { client.secret } })
    w.casting, w.secretIndex = nil, 3
    w:event("UNIT_SPELLCAST_STOP", "player")
    w:advance(4)
    expect(w.emotes, "THANK Lin Vale")
    w.secretIndex = nil
    w:advance(1)
    expect(w.emotes, "THANK Lin Vale", "THANK Tao East")
end)

test("a late caster joining a normal delivery timer still requires a fresh read before thanking", function()
    for _, mode in ipairs({ "after normal", "normal removed", "before normal" }) do
        for _, outcome in ipairs({ "active", "removed" }) do
            local w = world()
            local lin, paz, tao = threeCasters(w)
            w.roster.raid1, w.playerUnits.raid1 = { "Cora", "West" }, true
            local cora = timedBuff(w, "raid1", 1243, 40)
            tao.sourceUnit = nil
            added(w, lin, paz, tao)
            expect(w.emotes, "THANK Lin Vale")

            tao.sourceUnit = "party1"
            w:advance(0.25)
            expect(w.emotes, "THANK Lin Vale")

            local taoReads, byID = 0, w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
            w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
                if id == 30 then taoReads = taoReads + 1 end
                return byID(unit, id)
            end

            if mode == "normal removed" then
                w.auras = outcome == "removed" and { lin } or { lin, tao }
                w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 20 } })
            elseif mode == "before normal" then
                w.auras = { lin, paz, tao, cora }
                w:event("UNIT_AURA", "player", { addedAuras = { cora } })
                if outcome == "removed" then w.auras = { lin, paz, cora } end
            elseif outcome == "removed" then
                w.auras = { lin, paz }
            end

            w:advance(3.5)
            assert(taoReads > 0, mode .. "/" .. outcome .. " skipped fresh lookup read")
            if mode == "after normal" then
                if outcome == "active" then
                    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
                else
                    expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
                end
            elseif mode == "normal removed" then
                if outcome == "active" then
                    expect(w.emotes, "THANK Lin Vale", "THANK Tao East")
                else
                    expect(w.emotes, "THANK Lin Vale")
                end
            elseif outcome == "active" then
                expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East", "THANK Cora West")
            else
                expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Cora West")
            end
        end
    end
end)

test("a queued normal thank alongside spaced late lookups keeps delivery targeted without rescanning", function()
    for _, outcome in ipairs({ "active", "removed" }) do
        local w, lin, pending = staleLookup("focus", "party1")
        w.roster.raid1, w.playerUnits.raid1 = { "Cora", "West" }, true
        local cora = timedBuff(w, "raid1", 1243, 40)
        w.casting, w.auras = "Heal", { lin, pending[1], pending[2], cora }
        w:event("UNIT_AURA", "player", { addedAuras = { cora } })
        w.casting = nil

        local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
        w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
            indexReads = indexReads + 1
            return byIndex(...)
        end

        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local second = pazFirst and "THANK Tao East" or "THANK Paz Other"
        if outcome == "removed" then
            w.auras = { lin, pending[pazFirst and 1 or 2], cora }
        end

        w:advance(2)
        if outcome == "active" then
            expect(w.emotes, first, second)
        else
            expect(w.emotes, first)
        end
        assert(indexReads == 0, outcome .. " escalated to " .. indexReads .. " full-scan reads")

        w:event("UNIT_SPELLCAST_STOP", "player")
        w:advance(2)
        if outcome == "active" then
            expect(w.emotes, first, second, "THANK Cora West", "THANK Lin Vale")
        else
            expect(w.emotes, first, "THANK Cora West", "THANK Lin Vale")
        end
    end
end)

test("a failed secrecy check during a late lookup with a normal thank queued never reopens retryUntil", function()
    for _, outcome in ipairs({ "recovers", "expires" }) do
        local w, lin, pending = staleLookup("focus")
        local tao = timedBuff(w, "party1", 1243, 30)
        w.casting, w.auras = "Heal", { lin, pending[1], tao }
        w:event("UNIT_AURA", "player", { addedAuras = { tao } })
        w.casting = nil

        local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
        w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
            indexReads = indexReads + 1
            return byIndex(...)
        end
        local original, secretCalls = w.api.C_Secrets.ShouldAurasBeSecret, 0
        w.api.C_Secrets.ShouldAurasBeSecret = function()
            secretCalls = secretCalls + 1
            if secretCalls >= 2 then return true end
            return original()
        end

        w:advance(outcome == "recovers" and 1.5 or 6.5)
        expect(w.emotes)
        w.api.C_Secrets.ShouldAurasBeSecret = original
        w:advance(1.5)
        if outcome == "recovers" then
            expect(w.emotes, "THANK Paz Other")
        else
            expect(w.emotes)
        end
        assert(indexReads == 0, outcome .. " reopened full-scan retries (" .. indexReads .. " reads)")
    end
end)

test("oscillating readable scan and restricted drain stays bounded by the five-second retry cap", function()
    for _, outcome in ipairs({ "recovers", "expires" }) do
        local w = staleLookup("focus", "party1")
        w:advance(0.5)
        assert(#w.emotes == 1)
        local pazFirst = w.emotes[1] == "THANK Paz Other"
        local first = pazFirst and "THANK Paz Other" or "THANK Tao East"
        local second = pazFirst and "THANK Tao East" or "THANK Paz Other"

        local indexReads, byIndex = 0, w.api.C_UnitAuras.GetAuraDataByIndex
        w.api.C_UnitAuras.GetAuraDataByIndex = function(...)
            indexReads = indexReads + 1
            return byIndex(...)
        end
        local original, calls = w.api.C_Secrets.ShouldAurasBeSecret, 0
        w.api.C_Secrets.ShouldAurasBeSecret = function()
            calls = calls + 1
            if calls % 2 == 0 then return true end
            return original()
        end

        w:advance(outcome == "recovers" and 3 or 6.5)
        expect(w.emotes, first)
        w.api.C_Secrets.ShouldAurasBeSecret = original
        w:advance(1)
        if outcome == "recovers" then
            expect(w.emotes, first, second)
        else
            expect(w.emotes, first)
        end
        assert(indexReads == 0, "lookup oscillation triggered " .. indexReads .. " full-scan reads")
    end

    for _, outcome in ipairs({ "recovers", "expires" }) do
        local w = world()
        w:nextFrame()
        local lin = timedBuff(w, "target", 1243, 10)
        local original, calls = w.api.C_Secrets.ShouldAurasBeSecret, 0
        w.api.C_Secrets.ShouldAurasBeSecret = function()
            calls = calls + 1
            if calls % 2 == 0 then return true end
            return original()
        end

        added(w, lin)
        w:advance(outcome == "recovers" and 3 or 6.5)
        expect(w.emotes)
        w.api.C_Secrets.ShouldAurasBeSecret = original
        w:advance(1)
        if outcome == "recovers" then
            expect(w.emotes, "THANK Lin Vale")
        else
            expect(w.emotes)
        end
    end
end)

test("a failing ShouldAurasBeSecret on the initial same-frame full update keeps pre-existing buffs silent", function()
    for _, failure in ipairs({ "true", "secret", "error" }) do
        local w = world()
        local lin, paz, tao = threeCasters(w)
        local original = w.api.C_Secrets.ShouldAurasBeSecret
        w.api.C_Secrets.ShouldAurasBeSecret = function()
            if failure == "true" then return true end
            if failure == "secret" then return client.secret end
            error("restricted secret check")
        end

        w:buffs(lin, paz)
        w:advance(0.5)
        expect(w.emotes)
        w.api.C_Secrets.ShouldAurasBeSecret = original
        w:advance(1)
        expect(w.emotes)

        paz.expirationTime = w.now + 120
        updated(w, 20)
        expect(w.emotes, "THANK Paz Other")
        w:advance(1)
        w.auras = { lin, paz, tao }
        w:event("UNIT_AURA", "player", { addedAuras = { tao } })
        expect(w.emotes, "THANK Paz Other", "THANK Tao East")
    end
end)

test("a partial rescan before delivery still requires a fresh lookup read for a late caster", function()
    for _, outcome in ipairs({ "removed", "active" }) do
        local w = world()
        local lin, paz, tao = threeCasters(w)
        tao.sourceUnit = nil
        added(w, lin, paz, tao)
        expect(w.emotes, "THANK Lin Vale")

        tao.sourceUnit = "party1"
        w:advance(0.25)
        expect(w.emotes, "THANK Lin Vale")

        w.auras = { lin, tao }
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 20 } })
        w.secretIndex = 1
        w:buffs(lin, tao)
        w:advance(0.55)
        if outcome == "removed" then w.auras = { lin } end
        w:advance(2)

        local saved = w.api.HoldThePullDB.thankBufferServerCooldowns
        if outcome == "removed" then
            expect(w.emotes, "THANK Lin Vale")
            assert(saved["tao east"] == nil)
        else
            expect(w.emotes, "THANK Lin Vale", "THANK Tao East")
            assert(saved["tao east"] ~= nil)
        end
    end
end)

test("a temporarily hidden late buff keeps retrying during a normal delivery timer", function()
    for _, delay in ipairs({ 0.1, 0.35 }) do
        local w = world()
        local lin, paz, tao = threeCasters(w)
        paz.sourceUnit = nil
        w.casting = "Heal"
        added(w, paz)
        paz.sourceUnit = "focus"
        w:advance(0.25)
        expect(w.emotes)

        w.secretInstances[20] = true
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes)

        w.auras = { paz, lin, tao }
        w:event("UNIT_AURA", "player", { addedAuras = { lin, tao } })
        expect(w.emotes, "THANK Lin Vale")

        w:advance(delay)
        w.secretInstances[20] = nil
        w:advance(3)
        expect(w.emotes, "THANK Lin Vale", "THANK Paz Other", "THANK Tao East")
    end
end)

test("an expired lookup deadline still thanks an active buff on the first complete post-combat scan", function()
    for _, outcome in ipairs({ "active", "removed" }) do
        local w = world()
        w:nextFrame()
        local paz = timedBuff(w, nil, 1243, 20)
        w.casting = "Heal"
        added(w, paz)
        paz.sourceUnit = "focus"
        w:advance(0.25)
        expect(w.emotes)

        w.secretInstances[20] = true
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        w:advance(6)
        expect(w.emotes)

        combat(w, true)
        w.secretInstances[20] = nil
        if outcome == "removed" then w.auras = {} end
        combat(w, false)
        if outcome == "active" then
            expect(w.emotes, "THANK Paz Other")
        else
            expect(w.emotes)
            assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
            applyBuff(w, "focus", 21)
            expect(w.emotes, "THANK Paz Other")
        end
    end
end)

test("a retry still thanks after a targeted lookup fails or a restriction interrupts a complete scan", function()
    for _, failure in ipairs({ "instance lookup", "drain secret" }) do
        local w = world()
        w:nextFrame()
        local paz = timedBuff(w, nil, 1243, 20)
        w.casting = "Heal"
        added(w, paz)
        paz.sourceUnit = "focus"
        w:advance(0.25)
        expect(w.emotes)

        local failing, faults = failure == "instance lookup", 0
        local byID = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
        w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
            if failing and id == 20 then
                faults = faults + 1
                error("transient lookup failure")
            end
            return byID(unit, id)
        end
        local armSecret, failSecret = failure == "drain secret", false
        local isSecretInst = w.api.C_Secrets.ShouldUnitAuraInstanceBeSecret
        local isSecretAura = w.api.C_Secrets.ShouldAurasBeSecret
        w.api.C_Secrets.ShouldUnitAuraInstanceBeSecret = function(unit, id)
            if armSecret and id == 20 then armSecret, failSecret = false, true end
            return isSecretInst(unit, id)
        end
        w.api.C_Secrets.ShouldAurasBeSecret = function()
            if failSecret then
                failSecret = false
                return true
            end
            return isSecretAura()
        end

        w.casting = nil
        if failing then updated(w, 20) else w:buffs(paz) end
        assert(not failing or faults > 0)
        expect(w.emotes)
        failing = false
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
    end
end)

test("repeated partial scans keep recheckDeadline and stop failed lookups at five seconds", function()
    for _, outcome in ipairs({ "recovers", "expires" }) do
        local w = world()
        w:nextFrame()
        local lin, paz = threeCasters(w)
        paz.sourceUnit = nil
        w.casting = "Heal"
        added(w, paz)
        paz.sourceUnit = "focus"
        w:advance(0.25)
        expect(w.emotes)

        local failing, lateReads, countLate = true, 0, false
        local byID = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
        w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
            if countLate and id == 20 then lateReads = lateReads + 1 end
            if failing and id == 20 then error("transient lookup failure") end
            return byID(unit, id)
        end

        w.secretIndex = 1
        w.casting = nil
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes)

        w:advance(2)
        w:buffs(lin, paz)
        if outcome == "recovers" then
            w:advance(1)
            w:buffs(lin, paz)
            expect(w.emotes)
            failing = false
            w:advance(1)
            expect(w.emotes, "THANK Paz Other")
        else
            w:advance(2)
            w:buffs(lin, paz)
            w:advance(2)
            expect(w.emotes)
            countLate, failing = true, false
            w:advance(2)
            w:buffs(lin, paz)
            expect(w.emotes)
            assert(lateReads == 0, "partial scans extended failed lookups past 5s (" .. lateReads .. " reads)")
        end
    end
end)

test("a complete scan while casting still rechecks a lookup buff at cast stop", function()
    for _, activity in ipairs({ "casting", "channeling" }) do
        local stopEvent = activity == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP"
        for _, expired in ipairs({ false, true }) do
            for _, outcome in ipairs({ "hidden recovers", "hidden expires", "removed", "active" }) do
                local w = world()
                w:nextFrame()
                local paz = timedBuff(w, nil, 1243, 20)
                w[activity] = "Heal"
                added(w, paz)
                paz.sourceUnit = "focus"
                w:advance(0.25)
                expect(w.emotes)

                if expired then
                    w.secretInstances[20] = true
                    w[activity] = nil
                    w:event(stopEvent, "player")
                    w:advance(6)
                    expect(w.emotes)
                    combat(w, true)
                    w.secretInstances[20], w[activity] = nil, "Heal"
                    combat(w, false)
                else
                    w:buffs(paz)
                end
                expect(w.emotes)

                if outcome == "hidden recovers" or outcome == "hidden expires" then
                    w.secretInstances[20] = true
                elseif outcome == "removed" then
                    w.auras = {}
                end

                w[activity] = nil
                w:event(stopEvent, "player")
                if outcome == "active" then
                    expect(w.emotes, "THANK Paz Other")
                else
                    expect(w.emotes)
                    assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
                    if outcome == "hidden recovers" then
                        w:advance(1)
                        expect(w.emotes)
                        w.secretInstances[20] = nil
                        w:advance(1)
                        expect(w.emotes, "THANK Paz Other")
                    elseif outcome == "hidden expires" then
                        w:advance(6)
                        expect(w.emotes)
                        w.secretInstances[20] = nil
                        w:advance(1)
                        expect(w.emotes)
                        assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
                    else
                        w:advance(6)
                        expect(w.emotes)
                        assert(w.api.HoldThePullDB.thankBufferServerCooldowns == nil)
                        applyBuff(w, "focus", 21)
                        expect(w.emotes, "THANK Paz Other")
                    end
                end
            end
        end
    end
end)

test("a complete scan blocked by delivery pacing still rechecks a lookup buff when delivery fires", function()
    for _, mode in ipairs({ "delivery timer", "pacing gap", "second lookup" }) do
        for _, outcome in ipairs({ "hidden recovers", "removed", "active" }) do
            local w = world()
            w:nextFrame()
            local lin, paz, tao = threeCasters(w)
            local targetID, targetUnit, targetKey, targetEmote, base, remaining
            if mode == "delivery timer" then
                tao.sourceUnit = nil
                added(w, lin, paz, tao)
                expect(w.emotes, "THANK Lin Vale")
                tao.sourceUnit = "party1"
                w:advance(0.25)
                w:buffs(lin, paz, tao)
                expect(w.emotes, "THANK Lin Vale")
                targetID, targetUnit, targetKey, targetEmote = 30, "party1", "tao east", "THANK Tao East"
                base, remaining = { "THANK Lin Vale", "THANK Paz Other" }, { lin, paz }
            elseif mode == "pacing gap" then
                added(w, lin)
                expect(w.emotes, "THANK Lin Vale")
                paz.sourceUnit, w.casting, w.auras = nil, "Heal", { lin, paz }
                w:event("UNIT_AURA", "player", { addedAuras = { paz } })
                paz.sourceUnit = "focus"
                w:advance(0.25)
                w.casting = nil
                w:buffs(lin, paz)
                expect(w.emotes, "THANK Lin Vale")
                targetID, targetUnit, targetKey, targetEmote = 20, "focus", "paz other", "THANK Paz Other"
                base, remaining = { "THANK Lin Vale" }, { lin }
            else
                paz.sourceUnit, tao.sourceUnit, w.casting = nil, nil, "Heal"
                added(w, paz, tao)
                paz.sourceUnit, tao.sourceUnit = "focus", "party1"
                w:advance(0.25)
                expect(w.emotes)
                w.casting = nil
                w:buffs(paz, tao)
                expect(w.emotes, "THANK Paz Other")
                targetID, targetUnit, targetKey, targetEmote = 30, "party1", "tao east", "THANK Tao East"
                base, remaining = { "THANK Paz Other" }, { paz }
            end

            if outcome == "hidden recovers" then
                w.secretInstances[targetID] = true
            elseif outcome == "removed" then
                w.auras = remaining
            end

            if outcome == "active" then
                w:advance(3)
                base[#base + 1] = targetEmote
                expect(w.emotes, unpack(base))
            elseif outcome == "hidden recovers" then
                w:advance(2.5)
                expect(w.emotes, unpack(base))
                assert(w.api.HoldThePullDB.thankBufferServerCooldowns[targetKey] == nil)
                w.secretInstances[targetID] = nil
                w:advance(1)
                base[#base + 1] = targetEmote
                expect(w.emotes, unpack(base))
            else
                w:advance(7)
                expect(w.emotes, unpack(base))
                assert(w.api.HoldThePullDB.thankBufferServerCooldowns[targetKey] == nil)
                applyBuff(w, targetUnit, targetID + 1)
                base[#base + 1] = targetEmote
                expect(w.emotes, unpack(base))
            end
        end
    end
end)

report("Thank Buffers security scenarios", 138)
