local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local new, expect, hold, done, secret = client.new, client.expect, client.hold, client.done, client.secret
local copySave = client.copySave
local partyHold, partyDone = "PARTY " .. hold, "PARTY " .. done
local generator = dofile("tests/generator.lua")
local seed = os.getenv("HTP_TEST_SEED") or 1729
local nextSeed = generator(seed)

local function property(name, run)
    local caseSeed = nextSeed(2147483646)
    test(("%s [seed %s, case %d]"):format(name, seed, caseSeed), function() run(generator(caseSeed)) end)
end

local function expectQuiet(w)
    expect(w.chat)
    expect(w.markers)
end

local function manaAfter(w, seconds, amount, event)
    w:advance(seconds)
    w:power(amount, event)
end

local function healthAfter(w, seconds, amount)
    w:advance(seconds)
    w:heal(amount)
end

local function immediate(settings, configure)
    settings = settings or {}
    settings.chatTime, settings.bannerCountdown = false, false
    return new(settings, configure)
end

local function clearAurasNextFrame(w)
    w:nextFrame()
    w:buffs()
end

test("solo meals stay quiet with default settings or an old Only When Grouped value", function()
    local solo = function(w) w.group = nil end
    for _, db in ipairs({ {}, { onlyGrouped = true }, { onlyGrouped = false } }) do
        local w = immediate(db, solo)
        w:buffs(w:drink(), w:food())
        w:nextFrame()
        w:power(100)
        w:heal(100)
        w:buffs()
        expect(w.printed)
        expect(w.chat)
        expect(w.markers)
        expect(w.warnings)
        expect(w.sounds)
        assert(db.onlyGrouped == nil and w.option.settings.onlyGrouped == nil)
    end
end)

test("a drink below the mana threshold finishes once when mana fills", function()
    local w = immediate()
    w:buffs(w:drink())
    expect(w.chat, partyHold)
    assert(w.markers[1]:match("^PARTY D3:%x+:0$") and #w.markers == 1)
    w:nextFrame()
    w:power(60)
    expect(w.chat, partyHold)
    w:power(100)
    expect(w.chat, partyHold, partyDone)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    expect(w.chat, partyHold, partyDone)
    w:advance(6)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

test("above and exactly at the mana threshold is quiet", function()
    for _, amount in ipairs({ 60, 80 }) do
        local w = immediate(nil, function(clientWorld) clientWorld.mana = amount end)
        w:buffs(w:drink())
        w:advance(3)
        expectQuiet(w)
    end
end)

test("chat unlocking at full mana retires the drink before its first Hold", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(1, 20))
    expectQuiet(w)

    w.mana, w.locked = 100, false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(2.5)
    expectQuiet(w)

    w:buffs()
    w:power(25)
    w:buffs(w:drink(2))
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
end)

test("a throttled banner retries next frame only if the Drink is still eligible", function()
    local w = immediate({ partyChat = false })
    local attempts = 0
    w.markerFailure = function()
        attempts = attempts + 1
        return 3
    end
    local drink = w:drink(1)
    w:buffs(drink)
    assert(attempts == 1)

    w:power(100)
    w:power(25)
    w:nextFrame()
    expect(w.markers)
    assert(attempts == 1, "the retired drink retried its Hold")

    w.markerFailure = nil
    w:event("UNIT_AURA", "player")
    expect(w.markers)
    w.secretIndex = 1
    w:buffs()
    w.secretIndex = nil
    w:buffs(drink)
    expect(w.markers)
    w:buffs()
    local retry = client.captureSends(w, { 3 })
    w:buffs(w:drink(2))
    local payload = assert(retry[1])
    assert(payload:match("^PARTY D3:%x+:0$"))
    expect(retry, payload)
    expect(w.markers)
    local sentAt = w.now
    w:nextFrame()
    expect(retry, payload, payload)
    expect(retry.times, sentAt, w.now)
    expect(w.markers, payload)
    w:advance(1)
    expect(retry, payload, payload)
end)

test("a known-full unannounced Drink stays retired with newly unreadable mana", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(1, 30))
    w:power(100)
    w:advance(3)
    w.mana, w.locked = secret, false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:event("UNIT_AURA", "player")
    expectQuiet(w)

    w:buffs()
    w:buffs(w:drink(2))
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
end)

test("a same-zone reload keeps a known-full Drink retired", function()
    for _, mana in ipairs({ 25, secret }) do
        local w = immediate({ partyChat = false })
        w.markerFailure = function() return 3 end
        w:buffs(w:drink(1, 30))
        w:power(100)
        w:power(25)
        w:advance(1)
        w.markerFailure = nil
        w:event("UNIT_AURA", "player")
        expect(w.markers)

        w = immediate(w.api.HoldThePullDB, function(world)
            world.reloading, world.serverNow, world.mana = true, w.serverNow, mana
            world.auras = { world:drink(1, 30) }
        end)
        expect(w.markers)
        w:buffs()
        w.mana = 25
        w:buffs(w:drink(2, 30))
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
    end
end)

test("a retired Drink cannot prevent an eligible Food break", function()
    local w = immediate()
    w.locked = true
    local drink = w:drink()
    w:buffs(drink)
    w:power(100)
    w.mana, w.locked = secret, false
    w:buffs(drink, w:food())
    expect(w.chat, partyHold)
    w:power(secret)
    expect(w.chat, partyHold)
    w:heal(100)
    expect(w.chat, partyHold)
    w:power(100)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

for _, scan in ipairs({ "with a hidden slot", "in one clear scan", "after a clear gap" }) do
    test("a replacement Drink and Food wait for both refills " .. scan, function()
        local w = new()
        w.locked = true
        w:buffs(w:drink(81, 30))
        manaAfter(w, 0.5, 100)
        w.locked = false
        w:advance(3.5)
        w:event("PLAYER_STARTED_MOVING")
        if scan == "after a clear gap" then w:buffs() end
        w:advance(4.2 - w.now)
        w.mana, w.health = 25, 55
        if scan == "with a hidden slot" then w.secretIndex = 3 end
        w:buffs(w:drink(82, 30), w:food(83, 30), { spellId = 1243, name = "Stamina" })
        expect(w.chat, partyHold)
        expect(w.chatTimes, 4.2)
        w:advance(6.7 - w.now)
        expect(w.chat, partyHold)
        healthAfter(w, 7.2 - w.now, 100)
        expect(w.chat, partyHold)
        manaAfter(w, 10.2 - w.now, 100)
        expect(w.chat, partyHold, partyDone)
        assert(#w.markers == 1 and not w.secretAuraRead)
    end)
end

test("movement proves a gap before a distinct readable Drink", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(81, 30))
    manaAfter(w, 0.5, 100)
    w.locked = false
    w:advance(11.5)
    w.auras = {}
    w:event("PLAYER_STARTED_MOVING")
    manaAfter(w, 2, 25)
    w:buffs(w:drink(82, 40))
    expect(w.chat, partyHold)
    w:advance(2.5)
    expect(w.chat, partyHold)
    manaAfter(w, 34 - w.now, 100)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

test("a same-zone reload distinguishes a replacement Drink from the retired ID", function()
    local w = immediate()
    w.locked = true
    w:buffs(w:drink(81, 30))
    w:power(100)
    expectQuiet(w)
    w:event("PLAYER_LOGOUT")
    w = immediate(w.api.HoldThePullDB, function(world)
        world.reloading, world.serverNow = true, w.serverNow
        world.auras = { world:drink(82, 30) }
    end)
    expect(w.chat, partyHold)
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

test("a retired Drink stays quiet after another Drink and Food leave", function()
    for _, oldSlot in ipairs({ "visible", "hidden" }) do
        local w = new()
        w.locked = true
        local old = w:drink(81, 30)
        w:buffs(old)
        manaAfter(w, 0.5, 100)
        w.locked = false
        w.mana, w.health = 25, 55
        local fresh, food = w:drink(82, 30), w:food(83, 30)
        if oldSlot == "hidden" then w.secretIndex = 3 end
        w:buffs(fresh, food, old)
        expect(w.chat, partyHold)
        w:nextFrame()
        expect(w.chat, partyHold)
        w:heal(100)
        expect(w.chat, partyHold)
        w.secretIndex = nil
        w:buffs(old)
        expect(w.chat, partyHold)
        clearAurasNextFrame(w)
        expect(w.chat, partyHold, partyDone)
        assert(#w.markers == 1 and not w.secretAuraRead)
    end
end)

for _, reload in ipairs({ true, false }) do
    local action = reload and "across reload" or "on a rescan"
    test("a Drink hidden just before full mana stays retired " .. action, function()
        local w = immediate()
        w.locked = true
        w:buffs(w:drink(81, 30), w:drink(82, 30))
        w.secretIndex = 1
        w:event("UNIT_AURA", "player")
        w:power(100)
        if reload then
            w:event("PLAYER_LOGOUT")
            w = immediate(w.api.HoldThePullDB, function(r)
                r.reloading, r.serverNow, r.mana = true, w.serverNow, 25
                r.auras = { r:drink(81, 30), r:drink(82, 30) }
            end)
        else
            w.mana, w.secretIndex, w.locked = 25, nil, false
            w:event("UNIT_AURA", "player")
        end
        w:buffs(w:drink(82, 30))
        expectQuiet(w)
        w:buffs(w:drink(83, 30))
        expect(w.chat, partyHold)
    end)
end

test("mana can fill while the only watched Drink is hidden", function()
    local w = immediate()
    w.locked = true
    w:buffs(w:drink(81, 30))
    w.secretIndex = 1
    w:event("UNIT_AURA", "player")
    w:power(100)
    w:power(25)
    w.locked, w.secretIndex = false, nil
    w:event("UNIT_AURA", "player")
    expectQuiet(w)
    w:buffs(w:drink(82, 30))
    expect(w.chat, partyHold)
end)

for _, outcome in ipairs({ "same", "different", "overlap", "gap", "movement", "disabled", "full" }) do
    test("a watched Drink returns before its first Hold: " .. outcome, function()
        local w = new()
        w.locked = true
        local watched, other = w:drink(81, 40), w:drink(82, 40)
        w:buffs(watched)
        w:advance(0.2)
        w.secretIndex = 1
        w:event("UNIT_AURA", "player")
        manaAfter(w, 0.1, outcome == "full" and 100 or 80)
        if outcome == "movement" then w:event("PLAYER_STARTED_MOVING") end
        if outcome == "disabled" then w:set("manaPercent", 0) end
        w:advance(0.1)
        w.secretIndex = nil
        if outcome == "gap" then w:buffs() end
        if outcome == "overlap" then w:buffs(watched, other) end
        w.locked = false
        w:buffs((outcome == "different" or outcome == "overlap") and other or watched)
        w:advance(5 - w.now)
        if outcome == "same" then
            expect(w.chat, partyHold)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
            w:power(100)
            expect(w.chat, partyHold, partyDone)
        else
            w:power(100)
            expectQuiet(w)
        end
        assert(not w.secretAuraRead)
    end)
end

test("a distinct visible Drink above threshold cannot announce for a hidden watched Drink", function()
    local w = new()
    w.locked = true
    local watched, other = w:drink(81, 40), w:drink(82, 40)
    w:buffs(watched)
    w.secretIndex = 1
    w:event("UNIT_AURA", "player")
    w:power(80)
    w.locked = false
    w:buffs(watched, other)
    w:advance(5)
    expectQuiet(w)
    w.secretIndex = nil
    w:buffs(watched, other)
    expect(w.chat, partyHold)
    w:buffs(other)
    expect(w.chat, partyHold)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1 and not w.secretAuraRead)
end)

for _, reload in ipairs({ false, true }) do
    local observation = reload and "after a copied reload" or "on an ordinary scan"

    for _, resolution in ipairs({ "full mana", "original returns", "original absent" }) do
        local name = "a restricted qualified Drink beside a distinct Drink " .. observation
        test(name .. " waits for " .. resolution, function()
            local w = immediate()
            w.health = 100
            local original, food, other = w:drink(81, 40), w:food(82, 40), w:drink(83, 40)
            w:buffs(original, food)
            expect(w.chat, partyHold)
            assert(#w.markers == 1)
            w:power(80)
            if reload then
                w:event("PLAYER_LOGOUT")
                w = immediate(copySave(w.api.HoldThePullDB), function(world)
                    world.reloading, world.health, world.mana = true, 100, 80
                    world.secretIndex, world.auras = 3, { food, other, original }
                end)
            else
                w.secretIndex = 3
                w:buffs(food, other, original)
            end
            local expected = reload and {} or { partyHold }
            expect(w.chat, unpack(expected))
            w:nextFrame()
            if resolution == "original absent" then
                w.secretIndex = nil
                w:buffs(food, other)
                expect(w.chat, unpack(expected))
                w:buffs()
            else
                if resolution == "original returns" then
                    w.secretIndex = nil
                    w:event("UNIT_AURA", "player")
                    expect(w.chat, unpack(expected))
                end
                w:power(100)
            end
            w:event("UNIT_AURA", "player")
            expected[#expected + 1] = partyDone
            expect(w.chat, unpack(expected))
            assert(#w.markers == #expected - 1 and not w.secretAuraRead)
        end)
    end
end

for _, remaining in ipairs({ "retired Drink", "Food only" }) do
    test("a copied mixed Hold resolves its restricted Drink alongside " .. remaining, function()
        local w = immediate()
        local retired, active, food = w:drink(80, 40), w:drink(81, 40), w:food(82, 40)
        w.locked = true
        w:buffs(retired)
        w:power(100)
        w.locked, w.mana, w.health = false, 25, 100
        w:buffs(retired, active, food)
        w:power(80)
        expect(w.chat, partyHold)
        w:event("PLAYER_LOGOUT")
        w = immediate(copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.health, world.mana = true, 100, 80
            world.secretIndex = 2
            world.auras = { food, active, world:drink(83, 40), retired }
        end)
        expect(w.chat)
        w:buffs(food, active, remaining == "retired Drink" and retired or nil)
        expect(w.chat)
        w:nextFrame()
        w:power(100)
        w:event("UNIT_AURA", "player")
        if remaining == "Food only" then
            expect(w.chat)
            w.secretIndex = nil
            w:buffs()
        end
        expect(w.chat, partyDone)
        assert(not w.secretAuraRead)
        expect(w.markers)
    end)
end

for _, case in ipairs({
    { name = "a copied Drink Hold waits for a readable aura before confirming refill" },
    { name = "full mana and health preserve a copied mixed Hold while Food stays restricted", mixed = true },
}) do
    test(case.name, function()
        local w = immediate()
        w:buffs(w:drink(81, 40), case.mixed and w:food(82, 40) or nil)
        if case.mixed then
            w:heal(100)
            w:power(80)
        end
        expect(w.chat, partyHold)
        w:event("PLAYER_LOGOUT")
        w = immediate(copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.secretIndex = true, case.mixed and 2 or 1
            world.auras = { world:drink(81, 40), case.mixed and world:food(82, 40) or nil }
            if case.mixed then world.health, world.mana = 100, 80 end
        end)
        expect(w.chat)
        if not case.mixed then
            w:nextFrame()
            w:power(40)
            expect(w.chat)
        else
            w:power(100)
        end
        w:power(100)
        expect(w.chat)
        w.secretIndex = nil
        if case.mixed then
            clearAurasNextFrame(w)
        else
            w:power(40)
            expect(w.chat)
            w:power(100)
        end
        expect(w.chat, partyDone)
        assert(not w.secretAuraRead)
        expect(w.markers)
    end)
end

local function revealDrinks(w, reload, ...)
    local visible = { ... }
    if reload then
        w:event("PLAYER_LOGOUT")
        return immediate(w.api.HoldThePullDB, function(world)
            world.reloading, world.serverNow, world.auras = true, w.serverNow, visible
        end)
    end
    w:power(25)
    w.locked, w.secretIndex = false, nil
    w:buffs(unpack(visible))
    return w
end

for _, reload in ipairs({ false, true }) do
    local action = reload and "across reload" or "on rescan"

    for _, mana in ipairs({ 80, 100 }) do
        test(("a watched Drink revealed at %d%% stays retired %s"):format(mana, action), function()
            local w = immediate()
            w.locked = true
            local watched = w:drink(81, 40)
            w:buffs(watched)
            w.secretIndex = 1
            w:event("UNIT_AURA", "player")
            if mana == 80 then w:power(80) end
            w.mana, w.secretIndex = mana, nil
            w:event("UNIT_AURA", "player")
            w:power(100)

            w = revealDrinks(w, reload, watched)
            w:advance(3)
            w:buffs()
            expectQuiet(w)
            w:buffs(w:drink(83, 40))
            expect(w.chat, partyHold)
            w:nextFrame()
            w:power(100)
            expect(w.chat, partyHold, partyDone)
            assert(#w.markers == 1 and not w.secretAuraRead)
        end)
    end
end

test("a complete scan releases a previously hidden watched Drink before retirement", function()
    local w = immediate()
    w.locked = true
    local gone, continuing = w:drink(81, 40), w:drink(82, 40)
    w:buffs(gone, continuing)
    w.secretIndex = 1
    w:event("UNIT_AURA", "player")
    w.secretIndex = nil
    w:buffs(continuing)
    w:power(100)
    w = revealDrinks(w, true, gone, continuing)
    expect(w.chat, partyHold)
    w:buffs(continuing)
    expect(w.chat, partyHold)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

test("repeated retirements during partial scans keep a bounded save", function()
    local w = immediate()
    w.locked, w.secretIndex = true, 2
    for id = 1, 256 do
        w:power(25)
        w:buffs(w:drink(id, 40))
        w:power(100)
    end
    local record = w.api.HoldThePullDB.resumeBreak
    assert(record and record.retiredDrinkZone == "openWorld")
    local count = 0
    for _ in pairs(record.retiredDrinkIDs or {}) do count = count + 1 end
    assert(count <= 255, "saved " .. count .. " retired IDs")
    w = revealDrinks(w, true, w:drink(256, 40))
    expect(w.chat)
    w:buffs()
    w:buffs(w:drink(257, 40))
    expect(w.chat, partyHold)
end)

test("a second retirement and reload keep the first hidden Drink retired", function()
    local w = immediate()
    w.locked = true
    local old, fresh = w:drink(81, 30), w:drink(82, 30)
    w:buffs(old)
    w:power(100)
    w.mana, w.secretIndex = 25, 2
    w:buffs(fresh, old)
    w:power(100)
    w:event("PLAYER_LOGOUT")
    w = immediate(w.api.HoldThePullDB, function(world)
        world.reloading, world.auras = true, { old, fresh }
    end)
    w:buffs(old)
    expectQuiet(w)
    w:buffs(w:drink(84, 30), old)
    expect(w.chat, partyHold)
    w:buffs(old)
    expect(w.chat, partyHold)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
end)

test("a historical zone-only retirement waits for a readable Drink gap", function()
    local db = { resumeBreak = { finished = true, rearm = "clear", retiredDrinkZone = "openWorld" } }
    local w = immediate(db, function(world)
        world.reloading, world.auras, world.secretIndex = true, { world:drink(81, 30) }, 1
    end)
    w:event("PLAYER_STARTED_MOVING")
    w.secretIndex = nil
    w:buffs(w:drink(81, 30))
    expectQuiet(w)
    w:buffs()
    w:buffs(w:drink(82, 30))
    expect(w.chat, partyHold)
end)

test("a single-ID historical save admits a distinct Drink beside a hidden retired Drink", function()
    local db = { resumeBreak = { finished = true, rearm = "clear",
        retiredDrinkZone = "openWorld", retiredDrinkID = 81 } }
    local w = immediate(db, function(world)
        world.reloading, world.secretIndex = true, 2
        world.auras = { world:drink(82, 30), world:drink(81, 30) }
    end)
    expect(w.chat, partyHold)
    w.secretIndex = nil
    w:buffs(w:drink(81, 30))
    expect(w.chat, partyHold)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1 and not w.secretAuraRead)
end)

test("a known Food ID and the Drink name share one break without a legacy scan", function()
    local w = immediate(nil, function(clientWorld)
        clientWorld.api.UnitBuff = function() clientWorld.legacyAuraRead = true end
    end)
    w:buffs({ name = "Stamina", spellId = 1243 })
    expect(w.chat)
    local drink = { name = "Drink", auraInstanceID = 1 }
    w:buffs(drink)
    expect(w.chat, partyHold)
    w:buffs(drink, { spellId = 18233, auraInstanceID = 2 })
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold)
    w:heal(100)
    expect(w.chat, partyHold, partyDone)
    assert(not w.legacyAuraRead)
end)

test("only a readable aura with a valid instance ID starts the break", function()
    local w = immediate()
    local durationReads = 0
    w.api.C_UnitAuras.GetAuraDuration = function(unit, id)
        assert(unit == "player" and id == 81)
        durationReads = durationReads + 1
        return nil
    end
    local drink = w:drink(81)
    w.secretIndex = 1
    w:buffs(drink)
    w.secretIndex = nil
    w:buffs({ name = "Drink", spellId = 430, auraInstanceID = 0 })
    expect(w.chat)
    assert(durationReads == 0 and not w.secretAuraRead)
    w:buffs(drink)
    expect(w.chat, partyHold)
    assert(durationReads > 0)
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
end)

for _, hasSecretValues in ipairs({ true, false }) do
    local state = hasSecretValues and "secret" or "unreadable"
    test("a visible Drink stays eligible with a " .. state .. " duration", function()
        local w = immediate()
        local reads = 0
        local function readDurationValue()
            reads = reads + 1
            error("duration value unavailable")
        end
        w.api.C_UnitAuras.GetAuraDuration = function()
            return {
                HasSecretValues = function() return hasSecretValues end,
                HasExpired = readDurationValue,
                GetRemainingDuration = readDurationValue,
            }
        end
        w:buffs(w:drink())
        expect(w.chat, partyHold)
        if hasSecretValues then assert(reads == 0) end
        w:nextFrame()
        w:power(100)
        expect(w.chat, partyHold, partyDone)
    end)
end

test("food and drink obey their own announcement toggles", function()
    local w = immediate({ drinks = false })
    w:buffs(w:drink())
    expectQuiet(w)
    w.mana = 100
    w:buffs(w:food())
    w:nextFrame()
    w:heal(100)
    expect(w.chat, partyHold, partyDone)

    w = immediate({ foods = false })
    w:buffs(w:food())
    expectQuiet(w)
    w:buffs(w:drink())
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
end)

test("food announces when the player has enough mana for the selected heal", function()
    local w = immediate({ needMana = true, heal = 2061 })
    w.insufficient = false
    w:buffs(w:food())
    expect(w.chat, partyHold)
    w:nextFrame()
    w:heal(100)
    expect(w.chat, partyHold, partyDone)
end)

test("refresh, a second water, and another after full share one seated break", function()
    local w = immediate()
    w:buffs(w:drink(1, 10))
    w:advance(4)
    w:buffs(w:drink(1, 14))
    w:buffs(w:drink(2, 14))
    expect(w.chat, partyHold)
    w:power(100)
    expect(w.chat, partyHold, partyDone)
    w:power(25)
    w:buffs(w:drink(3, 15))
    w:advance(4)
    expect(w.chat, partyHold, partyDone)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    expect(w.chat, partyHold, partyDone)
    w:buffs(w:drink(4, 20))
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone, partyHold, partyDone)
end)

test("an empty aura update completes the Hold once and rearms the next break", function()
    local w = immediate()
    w:buffs(w:drink(1, 10))
    w:advance(4)
    w:buffs()
    expect(w.chat, partyHold, partyDone)
    w:buffs(w:drink(2, 15))
    w:advance(4)
    expect(w.chat, partyHold, partyDone, partyHold)
end)


test("natural expiry and early loss finish immediately, but remaining Food keeps the break open", function()
    local w = immediate()
    w:buffs(w:drink(1, 5))
    w:advance(4.99)
    expect(w.chat, partyHold)
    w:advance(5 - w.now)
    expect(w.chat, partyHold, partyDone)
    expect(w.chatTimes, 0, 5)
    w:buffs()
    w.serverNow = w.serverNow + 500
    w:advance(1)
    expect(w.chat, partyHold, partyDone)

    w = immediate({ foods = false })
    w:buffs(w:drink(1, 5), w:food(2, 20))
    w:advance(5)
    w:buffs(w:food(2, 20))
    expect(w.chat, partyHold)
    w:advance(1)
    expect(w.chat, partyHold)
    w:buffs()
    expect(w.chat, partyHold, partyDone)
    expect(w.chatTimes, 0, 6)
    w:advance(1)
    expect(w.chat, partyHold, partyDone)

    w = immediate()
    w:buffs(w:drink(1, 5))
    w:advance(2)
    w:buffs()
    expect(w.chat, partyHold, partyDone)
    expect(w.chatTimes, 0, 2)

    w = new()
    w:buffs(w:drink(1, 5))
    w:buffs()
    expect(w.chat, partyHold)
    w:nextFrame()
    expect(w.chat, partyHold, partyDone)
    expect(w.chatTimes, 0, w.now)
end)

test("reload sends an owed natural finish immediately and never repeats a delivered one", function()
    for _, case in ipairs({ "blocked", "world transition", "expires during reload", "already sent" }) do
        local w = new()
        w:buffs(w:drink(1, 5))
        w.locked = case == "blocked" or case == "world transition"
        w:advance(case == "expires during reload" and 4.75 or 5.25)
        if case == "world transition" then w:event("PLAYER_LEAVING_WORLD") end
        if case == "already sent" then
            expect(w.chat, partyHold, partyDone)
            expect(w.chatTimes, 0, 5)
        else
            expect(w.chat, partyHold)
        end
        w:event("PLAYER_LOGOUT")
        local reloaded = new(copySave(w.api.HoldThePullDB), function(world)
            world.now = case == "world transition" and 50000 or 5.5
            world.serverNow, world.reloading = 1000005.5, true
        end)
        if case == "already sent" then
            expectQuiet(reloaded)
        else
            expect(reloaded.chat, partyDone)
            expect(reloaded.chatTimes, reloaded.now)
        end
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        reloaded:event("PLAYER_STARTED_MOVING")
        reloaded:advance(1)
        if case == "already sent" then expectQuiet(reloaded) else expect(reloaded.chat, partyDone) end
    end
end)

test("an invalid saved natural deadline cannot strand Done", function()
    for _, at in ipairs({ secret, "1001", math.huge, 0 / 0, 999, 1000, 1001.25 }) do
        local w = immediate({ resumeBreak = { route = "PARTY", finished = true, doneServerAt = at } },
            function(reloaded) reloaded.now, reloaded.serverNow, reloaded.reloading = 50000, 1000, true end)
        expect(w.chat, partyDone)
    end
end)

test("a legacy natural deadline one second ahead cannot delay Done on reload", function()
    local w = immediate({ resumeBreak = { route = "PARTY", finished = true, doneAt = 51, doneServerAt = 1001 } },
        function(reloaded) reloaded.now, reloaded.serverNow, reloaded.reloading = 50, 1000, true end)
    expect(w.chat, partyDone)
    expect(w.chatTimes, 50)
    w:advance(1)
    expect(w.chat, partyDone)
end)

test("untagged break clocks are ignored while saved Done delivery still resumes", function()
    local w = immediate({ resumeBreak = { route = "PARTY", finished = true, rearm = "clear",
        holdAt = 999, doneAt = 1001 } }, function(reloaded)
        reloaded.now, reloaded.serverNow, reloaded.reloading = 1000, 1000, true
    end)
    expect(w.chat, partyDone)
    w:buffs(w:drink())
    expect(w.chat, partyDone, partyHold)
end)

test("a saved route alone cannot finish a break on reload", function()
    local w = immediate({ resumeBreak = { route = "PARTY" } }, function(reloaded) reloaded.reloading = true end)
    expectQuiet(w)
    expect(w.printed)
    assert(w.api.HoldThePullDB.resumeBreak == nil)
    w:buffs(w:drink())
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
end)

test("invalid saved break phases are discarded silently", function()
    for _, phase in ipairs({ "finished", 0, {}, secret }) do
        local w = immediate({ resumeBreak = { route = "PARTY", marker = "abcd", finished = phase } },
            function(reloaded) reloaded.reloading = true end)
        expectQuiet(w)
        expect(w.printed)
        assert(w.api.HoldThePullDB.resumeBreak == nil)
    end
end)

test("incomplete or contradictory saved delivery is discarded silently", function()
    for _, resume in ipairs({
        { finished = false },
        { finished = true, route = "UNKNOWN" },
        { finished = true, route = secret },
        { finished = true, marker = "abcd" },
        { finished = true, native = false },
        { finished = true, route = "PARTY", marker = "bad marker" },
        { finished = true, route = "PARTY", marker = secret },
        { finished = true, route = "PARTY", native = "true" },
        { finished = true, route = "PARTY", native = secret },
        { finished = true, route = "PARTY", native = true },
        { finished = true, route = "RAID", native = true, marker = "abcd" },
        { finished = true, route = "INSTANCE_CHAT", marker = "abcd" },
        { finished = true, route = "LOCAL", marker = "abcd" },
    }) do
        local w = immediate({ resumeBreak = resume }, function(reloaded)
            reloaded.group, reloaded.reloading = resume.route == "RAID" and "RAID" or "PARTY", true
        end)
        expectQuiet(w)
        expect(w.printed)
        w:buffs(w:drink())
        expect(w.chat, w.group .. " " .. hold)
    end
end)

test("combat, unreadable resources, and an obscured Food sample preserve the Hold", function()
    for _, breakRead in ipairs({
        function(w) w.combat = true w:event("PLAYER_REGEN_DISABLED") end,
        function(w) w.combat = secret w:event("UNIT_AURA", "player") end,
        function(w) w:power(secret) end,
        function(w) w.secretIndex = 2 w:event("UNIT_AURA", "player") end,
        function(w) w:heal(secret) end,
    }) do
        local w = immediate()
        w:buffs(w:drink(), w:food())
        w:nextFrame()
        breakRead(w)
        assert(not w.secretAuraRead)
        expect(w.chat, partyHold)
        w:advance(5)
        expect(w.chat, partyHold)
        w.combat, w.mana, w.health, w.secretIndex = false, 25, 80, nil
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.chat, partyHold)
        w:buffs()
        expect(w.chat, partyHold, partyDone)
    end
end)

test("unknown mana allows Hold and Done when the drink ends", function()
    local w = new(nil, function(clientWorld) clientWorld.mana = secret end)
    w:buffs(w:drink(1, 20))
    expect(w.chat, partyHold)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    w:power(40)
    expect(w.chat, partyHold, partyDone)
end)

test("explicit combat plus aura loss rearms a later drink without requiring movement", function()
    local w = immediate()
    w:buffs(w:drink())
    w:power(100)
    clearAurasNextFrame(w)
    w.combat = true
    w:event("PLAYER_REGEN_DISABLED")
    w:advance(4)
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    w.mana = 25
    w:buffs(w:drink(5))
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone, partyHold, partyDone)
end)

test("a home conversion completes on the current home route without a readable roster", function()
    local w = immediate()
    w:buffs(w:drink())
    w:nextFrame()
    w.group, w.roster = "RAID", {}
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, partyHold)
    w:buffs(w:drink(6))
    expect(w.chat, partyHold)
    w:buffs()
    expect(w.chat, partyHold, "RAID " .. done)
    w:event("GROUP_ROSTER_UPDATE")
    w:event("UNIT_AURA", "player")
    expect(w.chat, partyHold, "RAID " .. done)
end)

test("unreadable or contradictory membership defers Done until the next confirmed group", function()
    for _, unavailable in ipairs({
        function(w) w.api.IsInRaid = function() return secret end end,
        function(w) w.api.IsInGroup = function(category) if category then return false end end end,
        function(w)
            w.api.IsInRaid = function() return true end
            w.api.IsInGroup = function() return false end
        end,
        function(w) w.api.IsInGroup = function() return secret end end,
    }) do
        local w = immediate()
        local grouped, raid = w.api.IsInGroup, w.api.IsInRaid
        w:buffs(w:drink())
        unavailable(w)
        w:event("GROUP_ROSTER_UPDATE")
        w:power(100)
        clearAurasNextFrame(w)
        w:advance(2)
        expect(w.chat, partyHold)
        assert(#w.markers == 1 and w.blockedCalls == 0)

        w.api.IsInGroup, w.api.IsInRaid = grouped, raid
        w.group = "RAID"
        w:event("GROUP_LEFT", 1, "previous-group")
        w:event("GROUP_ROSTER_UPDATE")
        w:advance(6)
        expect(w.chat, partyHold, "RAID " .. done)
        assert(#w.markers == 1 and w.blockedCalls == 0)
    end
end)

for _, origin in ipairs({ "PARTY", "RAID" }) do
    test(origin .. " conversion with text off leaves room for a fresh break", function()
        local w = immediate({ partyChat = false, raidChat = false }, function(world) world.group = origin end)
        w:buffs(w:drink(1))
        local first = w.markers[1]
        local firstId = assert(first:match("^" .. origin .. " D3:(%x+):0$"))
        local destination = origin == "PARTY" and "RAID" or "PARTY"
        w.group = destination
        w:event("GROUP_ROSTER_UPDATE")
        w:advance(4)
        w:buffs(w:drink(2))
        w.secretIndex = 1
        w:buffs()
        w.secretIndex = nil
        w:buffs(w:drink(3))
        expect(w.chat)
        expect(w.markers, first)

        w:buffs()
        w:buffs(w:drink(4))
        assert(#w.markers == 2, "fresh break did not send its Hold")
        local second = w.markers[2]
        local secondId = assert(second:match("^" .. destination .. " D3:(%x+):0$"))
        assert(secondId ~= firstId)
        w:power(100)
        clearAurasNextFrame(w)
        w:set(destination == "RAID" and "raidChat" or "partyChat", true)
        w:advance(6)
        expect(w.chat)
        expect(w.markers, first, second, destination .. " F1:" .. secondId)
        assert(w.blockedCalls == 0)
    end)

    for _, trigger in ipairs({ "aura", "mana" }) do
        test(origin .. " conversion admits a visible successor on " .. trigger .. " after a clear gap", function()
            local w = immediate({ partyChat = false, raidChat = false }, function(world) world.group = origin end)
            local raid = w.api.IsInRaid
            w:buffs(w:drink(1))
            local first = w.markers[1]
            local firstId = assert(first:match("^" .. origin .. " D3:(%x+):0$"))
            local destination = origin == "PARTY" and "RAID" or "PARTY"
            w.group = destination
            if trigger == "mana" then w.api.IsInRaid = function() return secret end end
            w:event("GROUP_ROSTER_UPDATE")
            clearAurasNextFrame(w)
            w:advance(4)
            expect(w.markers, first)

            w.api.IsInRaid, w.secretIndex = raid, 2
            w.auras = { w:drink(2), { spellId = 17, name = "Shield" } }
            if trigger == "aura" then
                w:event("UNIT_AURA", "player")
            else
                w:power(30)
                w:power(45)
                w:power(55)
            end
            assert(#w.markers == 2, "the visible successor did not send its Hold")
            local second = w.markers[2]
            local secondId = assert(second:match("^" .. destination .. " D3:(%x+):0$"))
            assert(secondId ~= firstId)
            w:power(100)
            w.secretIndex = nil
            clearAurasNextFrame(w)
            w:advance(6)
            expect(w.markers, first, second, destination .. " F1:" .. secondId)
            expect(w.chat)
            assert(w.blockedCalls == 0 and not w.secretAuraRead)
        end)
    end
end

test("an aura gap rearms after membership is readable again", function()
    for _, route in ipairs({ "PARTY", "RAID" }) do
        local w = immediate({ partyChat = false, raidChat = false })
        w:buffs(w:drink(1))
        local first = w.markers[1]
        local id = assert(first:match("^PARTY D3:(%x+):0$"))
        local raid = w.api.IsInRaid
        w.group = route
        w.api.IsInRaid = function() return secret end
        w:event("GROUP_ROSTER_UPDATE")
        clearAurasNextFrame(w)
        w:advance(4)
        expect(w.markers, first)

        w.api.IsInRaid = raid
        w:buffs(w:drink(2))
        if route == "RAID" then
            assert(#w.markers == 2, "fresh break did not send its Hold")
            local second = w.markers[2]
            local secondId = assert(second:match("^RAID D3:(%x+):0$"))
            w:power(100)
            clearAurasNextFrame(w)
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.markers, first, second, "RAID F1:" .. secondId)
        else
            local second = assert(w.markers[2])
            local secondId = assert(second:match("^PARTY D3:(%x+):0$"))
            assert(secondId ~= id)
            expect(w.markers, first, second)
            w:power(100)
            clearAurasNextFrame(w)
            expect(w.markers, first, second, "PARTY F1:" .. secondId)
        end
        expect(w.chat)
        assert(w.blockedCalls == 0)
    end
end)

test("reload retains the observed aura gap until the converted route is readable", function()
    local w = immediate({ partyChat = false, raidChat = false })
    w:buffs(w:drink(1))
    w:advance(1)
    w.group = "RAID"
    w.api.IsInRaid = function() return secret end
    w:event("GROUP_ROSTER_UPDATE")
    w:buffs()
    w:advance(3)
    w:buffs(w:drink(2))

    local raid = secret
    local reloaded = immediate(w.api.HoldThePullDB, function(world)
        world.group, world.reloading = "RAID", true
        world.serverNow, world.auras = w.serverNow, { world:drink(2) }
        world.api.IsInRaid = function() return raid end
    end)
    expect(reloaded.markers)
    raid = true
    reloaded:event("GROUP_ROSTER_UPDATE")
    reloaded:advance(8)
    assert(#reloaded.markers == 1, "reload lost the successor Hold")
    local first = reloaded.markers[1]
    local id = assert(first:match("^RAID D3:(%x+):0$"))
    reloaded:power(100)
    expect(reloaded.markers, first, "RAID F1:" .. id)
    expect(reloaded.chat)
    assert(reloaded.blockedCalls == 0)
end)

test("an ineligible replacement after conversion defers the owed Done until the buff leaves", function()
    for _, kind in ipairs({ "food", "drink" }) do
        local w = immediate({ partyChat = false, raidChat = false, foods = false })
        w:buffs(w:drink(1))
        local first = w.markers[1]
        w.group = "RAID"
        w:event("GROUP_ROSTER_UPDATE")
        clearAurasNextFrame(w)
        w:advance(4)
        w.mana = 75
        w:buffs(w[kind](w, 2))
        expect(w.chat)
        expect(w.markers, first)

        w:set("raidChat", true)
        w:event("GROUP_ROSTER_UPDATE")
        w:advance(6)
        expect(w.chat)
        expect(w.markers, first)
        w:buffs()
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, "RAID " .. done)
        expect(w.markers, first)
        assert(w.blockedCalls == 0)
    end
end)

test("conversion retains late text after aura loss and reload before a fresh break", function()
    local w = immediate({ partyChat = false, raidChat = false })
    w:buffs(w:drink())
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    clearAurasNextFrame(w)
    w:event("PLAYER_LOGOUT")
    expect(w.chat)
    assert(#w.markers == 1)

    local reloaded = immediate(w.api.HoldThePullDB, function(world)
        world.group, world.reloading = "RAID", true
    end)
    expect(reloaded.chat)
    reloaded:set("raidChat", true)
    reloaded:event("GROUP_ROSTER_UPDATE")
    reloaded:advance(6)
    expect(reloaded.chat, "RAID " .. done)
    expect(reloaded.markers)
    assert(reloaded.blockedCalls == 0)
end)

property("MEAL-DUE leaving group retains Done across reload until the departed home is known", function(draw)
    local w = immediate()
    w:buffs(w:drink())
    w.group = nil
    w:event("GROUP_ROSTER_UPDATE")
    clearAurasNextFrame(w)
    w:event("PLAYER_LOGOUT")
    expect(w.chat, partyHold)
    expect(w.printed)
    assert(w.blockedCalls == 0)

    local reloaded = immediate(w.api.HoldThePullDB, function(clientWorld)
        clientWorld.group, clientWorld.reloading = nil, true
    end)
    expect(reloaded.chat)
    expect(reloaded.printed)
    local original, other = "Original-" .. draw(10000), "Replacement-" .. draw(10000)
    reloaded.group = draw(2) == 1 and "RAID" or "PARTY"
    reloaded:event("GROUP_ROSTER_UPDATE")
    reloaded:event("GROUP_JOINED", 1, other)
    reloaded:event("GROUP_LEFT", 1, original)
    expect(reloaded.chat)
    reloaded.group = nil
    reloaded:event("GROUP_LEFT", 1, other)
    reloaded.group = "RAID"
    reloaded:event("GROUP_JOINED", 1, original)
    expect(reloaded.chat, "RAID " .. done)
end)

for _, order in ipairs({ "loading before logout", "logout before loading", "no logout" }) do
    for _, mana in ipairs({ 25, 75, 60 }) do
        test(("reload at %d%% mana with %s keeps one Hold and Done"):format(mana, order), function()
            local w = new()
            w:buffs(w:drink(1, 30))
            w:advance(2.5)
            expect(w.chat, partyHold)
            manaAfter(w, 0.5, mana)
            expect(w.chat, partyHold)
            if order == "logout before loading" then w:event("PLAYER_LOGOUT") end
            w:event("LOADING_SCREEN_ENABLED")
            w:event("PLAYER_LEAVING_WORLD")
            if order == "loading before logout" then w:event("PLAYER_LOGOUT") end

            local serverNow = w.serverNow + 1
            local reloaded = new(w.api.HoldThePullDB, function(world)
                world.serverNow, world.mana = serverNow, mana
                world.reloading, world.auras = true, { world:drink(1, 26) }
            end)
            expect(reloaded.chat)
            expect(reloaded.markers)
            reloaded:advance(4)
            expect(reloaded.chat)
            reloaded:power(100)
            expect(reloaded.chat, partyDone)
            expect(reloaded.markers)

            serverNow = reloaded.serverNow
            reloaded = new(reloaded.api.HoldThePullDB, function(world)
                world.serverNow, world.mana = serverNow, 100
                world.reloading, world.auras = true, { world:drink(1, 22) }
            end)
            reloaded:buffs(reloaded:drink(7, 22))
            reloaded:advance(4)
            expect(reloaded.chat)
            expect(reloaded.markers)
        end)
    end
end

for _, case in ipairs({
    { name = "reload without logout keeps food added after the initial drink Hold", mana = 75 },
    { name = "reload at full mana waits for the newly visible Food's health refill", mana = 100, health = 55 },
}) do
    test(case.name, function()
        local w = immediate()
        w:buffs(w:drink())
        local addedBeforeReload = case.mana < 100
        if addedBeforeReload then
            w:power(case.mana)
            w:buffs(w:drink(), w:food())
        end
        expect(w.chat, partyHold)
        w = immediate(w.api.HoldThePullDB, function(reloaded)
            reloaded.mana, reloaded.reloading = case.mana, true
            if case.health then reloaded.health = case.health end
            reloaded.auras = { reloaded:drink(), reloaded:food() }
        end)
        if not addedBeforeReload then expectQuiet(w) end
        w:nextFrame()
        if addedBeforeReload then w:power(100) else w:heal(99) end
        expect(w.chat)
        w:heal(100)
        expect(w.chat, partyDone)
    end)
end

for _, mana in ipairs({ 25, 75 }) do
    test(("a prior active text save without kinds resumes at %d%% mana"):format(mana), function()
        local w = immediate({ resumeBreak = { route = "PARTY", finished = false, native = false } }, function(reloaded)
            reloaded.mana, reloaded.reloading = mana, true
            reloaded.auras = { reloaded:drink(1, 30) }
        end)
        expectQuiet(w)
        w:power(100)
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
    end)
end

for _, format in ipairs({ "legacy", "current" }) do
    test(("a %s Food save at a 0%% Drink threshold finishes when health refills"):format(format), function()
        local db = { manaPercent = 0 }
        if format == "legacy" then
            db.resumeBreak = { route = "PARTY", finished = false, marker = "100092611700000001", holdAt = 1 }
        else
            local w = immediate(db, function(world) world.mana, world.health = 75, 55 end)
            w:buffs(w:drink(81, 30), w:food(83, 30))
            expect(w.chat, partyHold)
            w:event("PLAYER_LOGOUT")
            db = w.api.HoldThePullDB
        end
        local w = immediate(db, function(reloaded)
            reloaded.reloading, reloaded.now, reloaded.mana, reloaded.health = true, 2, 75, 55
            reloaded.auras = { reloaded:drink(81, 30), reloaded:food(83, 30) }
        end)
        expect(w.chat)
        w:heal(100)
        expect(w.chat, partyDone)
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
        w:advance(20)
        expect(w.chat, partyDone)
        w:power(100)
        expect(w.chat, partyDone)
        expect(w.markers)
    end)
end

test("an instance Hold saved by the addon resumes without repeating", function()
    local w = immediate(nil, function(world) world.group = "INSTANCE_CHAT" end)
    w:buffs(w:drink(1, 30))
    expect(w.chat, "INSTANCE_CHAT " .. hold)
    w:event("PLAYER_LOGOUT")

    w = immediate(w.api.HoldThePullDB, function(world)
        world.group, world.reloading, world.auras = "INSTANCE_CHAT", true, { world:drink(1, 30) }
    end)
    expect(w.chat)
    w:nextFrame()
    w:power(100)
    expect(w.chat, "INSTANCE_CHAT " .. done)
    expect(w.markers)
end)

test("reload retires active, finished, deferred and imported solo deliveries", function()
    local records = {
        { resumeBreak = { route = "LOCAL", finished = false, zone = "openWorld", kinds = { drink = true } } },
        { resumeBreak = { route = "LOCAL", finished = true, auraCleared = true, doneAt = 1 } },
        { resumeBreak = { finished = true, rearm = "clear",
            deferredFinishes = { ["local"] = { route = "LOCAL", zone = "openWorld", auraCleared = true } } } },
        { midBreak = { phase = "active", channel = "LOCAL" }, midDrinkChannels = { LOCAL = true } },
    }
    for _, db in ipairs(records) do
        db.onlyGrouped = false
        local w = immediate(db, function(world)
            world.group, world.reloading = nil, true
            if db.resumeBreak and db.resumeBreak.finished == false then world.auras = { world:drink() } end
        end)
        w:nextFrame()
        w:power(100)
        w:buffs()
        w:advance(10)
        w:event("PLAYER_LOGOUT")
        expect(w.printed)
        expect(w.chat)
        expect(w.markers)
        assert(db.onlyGrouped == nil and db.resumeBreak == nil and db.midBreak == nil)
        w.group, w.mana = "PARTY", 25
        w:event("GROUP_JOINED", 1, "original")
        w:buffs(w:drink(12))
        expect(w.chat, partyHold)
    end
end)

test("removing a saved solo delivery keeps the original party's pending finish", function()
    local db = { onlyGrouped = false, partyChat = false, resumeBreak = {
        route = "LOCAL", finished = false, zone = "openWorld", currentHome = "original",
        deferredFinishes = { ["home:original"] = {
            route = "PARTY", home = "original", marker = "abcd", zone = "openWorld", auraCleared = true,
        } },
    } }
    local w = immediate(db, function(world) world.group, world.reloading = nil, true end)
    w:advance(10)
    expect(w.printed)
    w.group = "PARTY"
    w:event("GROUP_JOINED", 1, "visiting")
    expect(w.markers)
    w:event("GROUP_LEFT", 1, "visiting")
    w:event("GROUP_JOINED", 1, "original")
    expect(w.markers, "PARTY F1:abcd")
    expect(w.chat)
    expect(w.printed)
end)

test("at most forty pending group finishes survive repeated reloads", function()
    for _, groups in ipairs({ 1, 39, 40, 41, 64 }) do
        local deferred = {}
        for n = 1, groups do
            local home = "group-" .. n
            deferred["home:" .. home] = { route = "PARTY", home = home, marker = ("%x"):format(n),
                zone = "openWorld", away = true, auraCleared = true }
        end
        local db = { resumeBreak = { finished = true, deferredFinishes = deferred } }
        for _ = 1, 2 do
            local w = immediate(db, function(world) world.group, world.reloading = nil, true end)
            w:event("PLAYER_LOGOUT")
            db = copySave(w.api.HoldThePullDB)
            local count = 0
            for key, delivery in pairs(db.resumeBreak.deferredFinishes) do
                assert(deferred[key].marker == delivery.marker)
                count = count + 1
            end
            assert(count == math.min(groups, 40), "unexpected number of remembered finishes: " .. count)
            expectQuiet(w)
        end
    end
end)

test("a marker-only Hold saved by the addon resumes with its original ID", function()
    local w = immediate({ raidChat = false }, function(clientWorld) clientWorld.group = "RAID" end)
    w:buffs(w:drink(1, 30))
    expect(w.chat)
    local id = assert(w.markers[1]:match("^RAID D3:(%x+):0$"))
    w:event("PLAYER_LOGOUT")

    w = immediate(w.api.HoldThePullDB, function(reloaded)
        reloaded.group, reloaded.reloading, reloaded.auras = "RAID", true, { reloaded:drink(1, 30) }
    end)
    expect(w.markers)
    w:power(100)
    clearAurasNextFrame(w)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.markers, "RAID F1:" .. id)
    expect(w.chat)
end)

local function reloadWithHiddenDrink(db, kinds)
    db.resumeBreak = { route = "PARTY", finished = false, kinds = kinds }
    return immediate(db, function(w)
        w.reloading, w.secretIndex = true, 2
        w.health, w.mana = 100, 25
        w.auras = { w:food(), w:drink() }
    end)
end

for _, format in ipairs({ "legacy", "saved Drink" }) do
    test(format .. " Hold waits for the hidden Drink beside full-health Food", function()
        local kinds = format == "saved Drink" and { drink = true } or nil
        local w = reloadWithHiddenDrink({}, kinds)
        expect(w.chat)
        w:heal(100)
        expect(w.chat)
        w.secretIndex = nil
        w:event("UNIT_AURA", "player")
        expect(w.chat)
        w:power(100)
        w:power(100)
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
        expect(w.markers)
    end)
end

test("a legacy Hold waits for Food after a clear scan rules out the hidden Drink", function()
    local w = reloadWithHiddenDrink({})
    expect(w.chat)
    w.secretIndex = nil
    w:buffs(w:food())
    expect(w.chat)
    clearAurasNextFrame(w)
    expect(w.chat, partyDone)
end)

for _, initiallyFull in ipairs({ true, false }) do
    local timing = initiallyFull and "at reload" or "after reload"
    test("a legacy Hold waits with a hidden slot when both resources are full " .. timing, function()
        local w = immediate({ resumeBreak = { route = "PARTY", finished = false } }, function(reloaded)
            reloaded.reloading, reloaded.secretIndex = true, 2
            reloaded.health, reloaded.mana = 100, initiallyFull and 100 or 25
            reloaded.auras = { reloaded:food(), reloaded:drink() }
        end)
        if not initiallyFull then
            expect(w.chat)
            w:power(100)
        end
        expect(w.chat)
        w:advance(20)
        w.secretIndex = nil
        w:event("UNIT_AURA", "player")
        expect(w.chat)
        w:buffs()
        expect(w.chat, partyDone)
    end)
end

test("full-health Food keeps its Hold with Drink disabled or untracked", function()
    for _, w in ipairs({ reloadWithHiddenDrink({ drinks = false }),
        reloadWithHiddenDrink({ manaPercent = 0 }), reloadWithHiddenDrink({}, { food = true }) }) do
        expect(w.chat)
        w.secretIndex = nil
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
    end
end)

test("a legacy Drink at full mana accepts a health refill only with Food enabled", function()
    for _, foods in ipairs({ true, false }) do
        local db = { foods = foods, resumeBreak = { route = "PARTY", finished = false } }
        local w = immediate(db, function(reloaded)
            reloaded.reloading, reloaded.secretIndex = true, 2
            reloaded.mana, reloaded.health = 100, 55
            reloaded.auras = { reloaded:drink(), reloaded:food() }
        end)
        expect(w.chat)
        w.secretIndex = nil
        w:event("UNIT_AURA", "player")
        expect(w.chat)
        w:nextFrame()
        w:heal(100)
        if not foods then
            expect(w.chat)
            w:buffs()
        end
        expect(w.chat, partyDone)
    end
end)

test("a proven Hold from the previous SavedVariables format completes on reload", function()
    local w = immediate({ midBreak = { phase = "active", channel = "PARTY" },
        midDrinkChannels = { PARTY = true } }, function(clientWorld) clientWorld.reloading = true end)
    expect(w.chat, partyDone)
    assert(w.api.HoldThePullDB.midBreak == nil and w.api.HoldThePullDB.midDrinkChannels == nil)

    w = immediate({ midBreak = { phase = "route-changed", channel = "PARTY" },
        midDrinkChannels = { PARTY = true } }, function(reloaded)
        reloaded.reloading, reloaded.auras = true, { reloaded:drink(1, 30) }
    end)
    expect(w.chat)
    clearAurasNextFrame(w)
    expect(w.chat, partyDone)

    w = immediate({ midBreak = { phase = "ended", channel = "PARTY" },
        midDrinkChannels = { PARTY = true } }, function(clientWorld) clientWorld.reloading = true end)
    expect(w.chat)

    w = immediate({ midBreak = { phase = "active", channel = "PARTY" } },
        function(clientWorld) clientWorld.reloading = true end)
    expect(w.chat)

    w = immediate({ partyChat = false, midBreak = { phase = "observing", channel = "PARTY", markerOnly = "abcd" },
        midDrinkWarning = "abcd", midDrinkBannerChannels = { PARTY = true } },
        function(clientWorld) clientWorld.reloading = true end)
    expect(w.chat)
    expect(w.markers, "PARTY F1:abcd")
end)

test("a malformed current save cannot fall back to stale legacy delivery", function()
    for _, resume in ipairs({ false, "invalid", secret, { route = "PARTY" } }) do
        local w = immediate({ resumeBreak = resume, midBreak = { phase = "active", channel = "PARTY" },
            midDrinkChannels = { PARTY = true } }, function(reloaded) reloaded.reloading = true end)
        expectQuiet(w)
        expect(w.printed)
    end
end)

test("Announce When Done off suppresses Done even when a Hold was delivered", function()
    local w = immediate()
    w:buffs(w:drink())
    w:set("ready", false)
    w:power(100)
    clearAurasNextFrame(w)
    w:set("ready", true)
    w:buffs()
    expect(w.chat, partyHold)
end)

test("changing announcement settings while drinking cannot finish an outstanding Hold", function()
    for _, setting in ipairs({
        { "enabled", false }, { "drinks", false }, { "openWorld", false },
        { "manaPercent", 15 }, { "needMana", true },
    }) do
        local w = immediate()
        w:buffs(w:drink())
        w:nextFrame()
        w:set(unpack(setting))
        expect(w.chat, partyHold)
        w:buffs()
        if setting[1] == "openWorld" then
            expect(w.chat, partyHold)
            w:set("openWorld", true)
        end
        expect(w.chat, partyHold, partyDone)
    end
end)

test("lockdown and PvP defer Done until permitted", function()
    for _, lockedOut in ipairs({ "lockdown", "pvp", "secret" }) do
        local w = immediate()
        w:buffs(w:drink())
        w:nextFrame()
        if lockedOut == "pvp" then w.zone = "pvp" else w.locked = lockedOut == "secret" and secret or true end
        w:event("PLAYER_STARTED_MOVING")
        w:advance(8)
        expect(w.chat, partyHold)
        assert(#w.markers == 1 and w.blockedCalls == 0)
        w.locked, w.zone = false, "none"
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, partyHold, partyDone)
    end
end)

test("unlock skips a full drink and still announces a drink with unreadable mana", function()
    for _, mana in ipairs({ 100, secret }) do
        local w = immediate(nil, function(world) world.locked = true end)
        w:buffs(w:drink())
        expectQuiet(w)

        w.mana, w.locked = mana, false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(1)
        if mana == 100 then
            expectQuiet(w)
        else
            expect(w.chat, partyHold)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
            w:buffs()
            expect(w.chat, partyHold, partyDone)
            w:power(40)
            expect(w.chat, partyHold, partyDone)
        end
    end
end)

test("a delayed food Hold still announces with or without a full drink", function()
    for _, withDrink in ipairs({ false, true }) do
        for _, fullHealth in ipairs({ false, true }) do
            local w = immediate(nil, function(world) world.locked = true end)
            if withDrink then w:buffs(w:food(), w:drink()) else w:buffs(w:food()) end
            w:power(100)
            if fullHealth then w:heal(100) end
            expectQuiet(w)

            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
            expect(w.chat, partyHold)
            if not fullHealth then w:heal(100) end
            expect(w.chat, partyHold)
            clearAurasNextFrame(w)
            expect(w.chat, partyHold, partyDone)
        end
    end
end)

local function pendingTextOnlyDone(route)
    local w = immediate(nil, function(world) world.group, world.addonRestricted = route, true end)
    w:buffs(w:drink(1))
    expect(w.chat, w.group .. " " .. hold)
    expect(w.markers)
    w:advance(4)
    w.addonRestricted = false
    w:set(route == "PARTY" and "partyChat" or "raidChat", false)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    w:advance(4)
    return w
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, outcome in ipairs({ "same Drink", "distinct Drink", "full while hidden", "past observed expiry" }) do
        test(route .. " rechecks a restricted Drink after a restricted slot: " .. outcome, function()
            local w = pendingTextOnlyDone(route)
            local chat = route == "PARTY" and "partyChat" or "raidChat"
            w.addonRestricted = true
            w:buffs(w:drink(81, w.now + 10))
            w.secretIndex = 1
            w:event("UNIT_AURA", "player")
            w:power(80)
            if outcome == "full while hidden" then
                w:power(100)
                w:power(25)
            elseif outcome == "past observed expiry" then
                w:advance(11)
            end
            w.addonRestricted, w.secretIndex = false, nil
            w:buffs(w:drink(outcome == "distinct Drink" and 82 or 81, w.now + 40))
            w:advance(6)
            expect(w.chat, route .. " " .. hold)
            if outcome == "same Drink" then
                local id = assert(w.markers[1] and w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
                assert(#w.markers == 1)
                w:power(100)
                expect(w.markers, route .. " D3:" .. id .. ":0", route .. " F1:" .. id)
            else
                w:set(chat, true)
                w:advance(6)
                expect(w.chat, route .. " " .. hold)
                expect(w.markers)
            end
            assert(not w.secretAuraRead and w.blockedCalls == 0)
        end)
    end
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, outage in ipairs({ "restriction", "setting" }) do
        test("a full successor stays retired across " .. route .. " banner " .. outage, function()
            local w = pendingTextOnlyDone(route)
            local chat = route == "PARTY" and "partyChat" or "raidChat"
            w.addonRestricted = true
            w:buffs(w:drink(2))
            if outage == "restriction" then
                w.addonRestricted = true
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
            else
                w:set("sendBanner", false)
            end
            w:power(100)
            w:power(25)
            w.addonRestricted = false
            w:set("sendBanner", true)
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:set(chat, true)
            w:advance(8)
            expect(w.markers)
            expect(w.chat, route .. " " .. hold)
        end)
    end
end

for _, change in ipairs({ "raid warning setting", "sender's raid role" }) do
    test("a native Hold permits a successor after a change to the " .. change, function()
        local w = immediate({ raidWarning = true, raidChat = false }, function(world)
            world.group, world.leader = "RAID", true
        end)
        w:buffs(w:drink(1))
        expect(w.chat, "RAID_WARNING " .. hold)
        w:advance(4)
        if change == "raid warning setting" then w:set("raidWarning", false) else w.leader = false end
        w:event("PLAYER_STARTED_MOVING")
        w:buffs()
        w:advance(4)
        w:buffs(w:drink(2))
        local marker = assert(w.markers[1], "missing successor after native warning became unavailable")
        local id = assert(marker:match("^RAID D3:(%x+):0$"))
        w:nextFrame()
        w:power(100)
        w:advance(6)
        expect(w.markers, marker, "RAID F1:" .. id)
        expect(w.chat, "RAID_WARNING " .. hold)
    end)
end

test("unlock announces the drink already underway and cancels the old Done", function()
    local w = immediate()
    w:buffs(w:drink())
    w.locked = true
    w:event("PLAYER_STARTED_MOVING")
    clearAurasNextFrame(w)
    w:advance(4)
    w:buffs(w:drink(7, 40))
    expect(w.chat, partyHold)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, partyHold, partyHold)
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyHold, partyDone)
end)

test("a successor that refills before its Hold delivers the old Done on unlock", function()
    local w = immediate()
    w:buffs(w:drink())
    local marker = w.markers[1]
    w.locked = true
    w:event("PLAYER_STARTED_MOVING")
    clearAurasNextFrame(w)
    w:advance(4)
    w:buffs(w:drink(7, 40))
    w:power(100)
    expect(w.chat, partyHold)

    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(4)
    expect(w.chat, partyHold, partyDone)
    w:buffs()
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, partyHold, partyDone)
    expect(w.markers, marker)
end)

test("reload retains the new drink after it supersedes a pending Done", function()
    local w = immediate(nil, function(first) first.serverNow = first.serverNow + 0.25 end)
    w:buffs(w:drink())
    w.locked = true
    w:event("PLAYER_STARTED_MOVING")
    clearAurasNextFrame(w)
    w:advance(1)
    w:buffs(w:drink(7, 40))
    w:event("PLAYER_LEAVING_WORLD")
    w:event("PLAYER_LOGOUT")
    expect(w.chat, partyHold)

    local reloadServerNow = w.serverNow + 1
    w = immediate(w.api.HoldThePullDB, function(clientWorld)
        clientWorld.reloading, clientWorld.serverNow = true, reloadServerNow
        clientWorld.auras = { clientWorld:drink(7, 40) }
    end)
    expect(w.chat, partyHold)
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
end)

for _, boundary in ipairs({ "none", "zone change", "movement" }) do
    test("an active break after loading handles " .. boundary, function()
        local w = immediate()
        w:buffs(w:drink(1, 30))
        w:event("LOADING_SCREEN_ENABLED")
        w:event("PLAYER_LEAVING_WORLD")
        if boundary == "zone change" then
            w.zone = "party"
        elseif boundary == "movement" then
            w:event("PLAYER_STARTED_MOVING")
        end
        w:event("PLAYER_ENTERING_WORLD", false, false)
        expect(w.chat, partyHold)
        w:event("LOADING_SCREEN_DISABLED")
        expect(w.chat, partyHold)
        w:power(100)
        clearAurasNextFrame(w)
        w:advance(4)
        expect(w.chat, partyHold, partyDone)
        assert(#w.markers == 1 and w.blockedCalls == 0)
    end)
end

test("a watching open-world Drink cannot qualify an 80% dungeon Drink at 0.25s", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(1, 30))
    w:advance(0.25)
    w:event("LOADING_SCREEN_ENABLED")
    w:event("PLAYER_LEAVING_WORLD")
    w.zone, w.mana, w.auras = "party", 80, { w:drink(2, 30) }
    w.locked = false
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("LOADING_SCREEN_DISABLED")
    manaAfter(w, 4, 100)
    expectQuiet(w)
end)

for _, clearScan in ipairs({ false, true }) do
    local condition = clearScan and "after a clear return scan" or "on the first return scan"
    test("an 80% dungeon Drink stays quiet " .. condition, function()
        local w = new()
        w.locked = true
        w:buffs(w:drink(1, 1))
        w:advance(0.4)
        w:event("LOADING_SCREEN_ENABLED")
        w:event("PLAYER_LEAVING_WORLD")
        w:advance(4)
        w.zone, w.mana = "party", 80
        w.auras = clearScan and {} or { w:drink(2, 34.4) }
        w.locked = false
        w:event("PLAYER_ENTERING_WORLD", false, false)
        w:event("LOADING_SCREEN_DISABLED")
        if clearScan then w:buffs(w:drink(2, 34.4)) end
        w:advance(4)
        expectQuiet(w)
    end)
end

test("a low-mana dungeon Drink cannot inherit the open-world mana gain", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(1, 60))
    manaAfter(w, 0.2, 30)
    w:event("PLAYER_LEAVING_WORLD")
    w:advance(2)
    w.zone, w.auras = "party", { w:drink(7, 60) }
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w.locked = false
    w:power(35)
    expect(w.chatTimes, 2.2)
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
end)

local function returnFromLoading(w, elapsed, mana, ...)
    w:event("LOADING_SCREEN_ENABLED")
    w:event("PLAYER_LEAVING_WORLD")
    w:advance(elapsed)
    w.mana, w.auras = mana, { ... }
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("LOADING_SCREEN_DISABLED")
end

for _, id in ipairs({ 11, 12 }) do
    test("Drink " .. id .. " returns after a restricted pre-loading index", function()
        local w = immediate()
        w.locked = true
        w:buffs(w:drink(11, 35))
        w:buffs(secret)
        w.locked = false
        returnFromLoading(w, 1, 80, w:drink(id, 35))
        if id == 11 then
            expect(w.chat, partyHold)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
            w:nextFrame()
            w:power(100)
            w:advance(4)
            expect(w.chat, partyHold, partyDone)
            assert(#w.markers == 1)
        else
            w:power(100)
            w:advance(4)
            expectQuiet(w)
        end
    end)
end

test("a visible but unqualified overlapping Drink cannot inherit a loading match", function()
    local w = immediate()
    w.locked = true
    w:buffs(w:drink(11, 35))
    w:power(80)
    w:buffs(w:drink(11, 35), w:drink(12, 35))
    w.locked = false
    returnFromLoading(w, 1, 80, w:drink(12, 35))
    w:power(100)
    expectQuiet(w)
end)

for _, id in ipairs({ 11, 12 }) do
    test("Drink " .. id .. " returns with its own gains after overlapping before loading", function()
        local w = new()
        w.locked = true
        local first, second = w:drink(11, 35), w:drink(12, 35)
        w:buffs(first)
        manaAfter(w, 0.25, 30)
        w:advance(0.25)
        w:buffs(first, second)
        returnFromLoading(w, 0.125, 30, w:drink(id, 35))
        w.locked = id ~= 11
        manaAfter(w, 0.125, 35)
        if id == 11 then
            expect(w.chat, partyHold .. " (ready in about 7s)")
        else
            expect(w.chat)
            w.locked = false
            manaAfter(w, 0.1875, 40)
            expect(w.chat, partyHold .. " (ready in about 2s)")
        end
        assert(#w.markers == 1)
    end)
end

test("retiring Drink 11 after its index was restricted leaves Drink 12 eligible", function()
    local w = immediate()
    w.locked = true
    w:buffs(w:drink(11, 35))
    w:buffs(secret)
    returnFromLoading(w, 1, 80, secret)
    w:power(100)
    w:power(25)
    w.locked = false
    w:buffs(w:drink(11, 35), w:drink(12, 35))
    expect(w.chat, partyHold)
    w:buffs(w:drink(11, 35))
    expect(w.chat, partyHold)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

test("repeated power updates with a restricted Drink index sample mana once per observation", function()
    local reads = 0
    local w = immediate(nil, function(world)
        local readPower = world.api.UnitPower
        world.api.UnitPower = function(...)
            reads = reads + 1
            return readPower(...)
        end
    end)
    w.locked = true
    w:buffs(w:drink(11, 35))
    returnFromLoading(w, 1, 25, secret)
    local first, peak = nil, 0
    for _ = 1, 30 do
        reads = 0
        w:power(25)
        first, peak = first or reads, math.max(peak, reads)
    end
    assert(first == 1 and peak == 1, ("first update read mana %d times, peak %d"):format(first, peak))
    w:power(80)
    w.locked = false
    w:advance(1)
    expectQuiet(w)
    w:buffs(w:drink(11, 35))
    expect(w.chat, partyHold)
    w:nextFrame()
    w:power(100)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
end)

test("repeated partial scans keep bounded gain histories for the same Drink identities", function()
    local w = immediate()
    w.locked = true
    w:buffs(w:drink(11, 35))
    returnFromLoading(w, 1, 25, secret)
    local updates, peak = 0, 0
    local observe = w.addon.timing.observe
    w.addon.timing.observe = function(...)
        updates = updates + 1
        return observe(...)
    end
    for _ = 1, 30 do
        updates = 0
        w:power(25)
        peak = math.max(peak, updates)
    end
    assert(peak <= 2, ("one known Drink and one hidden ID updated %d gain histories"):format(peak))
end)

for _, id in ipairs({ 11, 12 }) do
    test("Food's Hold preserves the last Drink before its index was restricted on return with Drink " .. id, function()
        local w = immediate()
        w.locked = true
        w:buffs(w:drink(11, 35))
        w:power(80)
        w:buffs(secret)
        w.locked, w.health, w.secretIndex = false, 100, 1
        returnFromLoading(w, 1, 80, w:drink(id, 35), w:food(21, 35))
        expect(w.chat, partyHold)
        local record = copySave(w.api.HoldThePullDB)
        assert(record.resumeBreak.pendingDrinkIDs[11])
        w = immediate(record, function(world)
            world.reloading, world.health, world.mana, world.serverNow = true, 100, 80, w.serverNow
            world.auras = { world:drink(id, 35), world:food(21, 35) }
        end)
        expect(w.chat)
        w:power(100)
        clearAurasNextFrame(w)
        w:advance(4)
        expect(w.chat, partyDone)
        expect(w.markers)
    end)
end

for _, oldExpiry in ipairs({ 1, 35 }) do
    for _, above in ipairs({ false, true }) do
        property(("MEAL-LOADING replacement, old expiry %d, high mana %s"):format(oldExpiry, tostring(above)),
            function(draw)
                local w = new()
                w.locked = true
                local id = draw(100000)
                local mana = above and 60 + draw(25) or 20 + draw(18)
                w:buffs(w:drink(id, oldExpiry))
                manaAfter(w, 0.25, 30)
                w:advance(0.25)
                returnFromLoading(w, 1, mana, w:drink(id + 1, 35))
                manaAfter(w, 0.25, mana + 5)
                expectQuiet(w)
                local firstGainAt = w.now
                w:advance(0.5)
                expectQuiet(w)
                local secondGainAt = w.now
                w.locked = false
                w:power(mana + 10)
                w:advance(2)
                if above then expectQuiet(w) else
                    local seconds = math.floor((90 - mana) * (secondGainAt - firstGainAt) / 5 + 0.5)
                    expect(w.chat, partyHold .. (" (ready in about %ds)"):format(seconds))
                    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:" .. seconds .. "$"))
                end
            end)
    end
end

for _, scan in ipairs({
    "same", "overlap", "replacement", "overlap replacement", "hidden same", "hidden overlap", "hidden replacement",
}) do
    property("MEAL-LOADING high mana on return with " .. scan, function(draw)
        for _, oldExpiry in ipairs({ 1, 35 }) do
            local w = new()
            w.locked = true
            local id = draw(100000)
            local hidden = scan:find("hidden", 1, true)
            local overlap = scan:find("overlap", 1, true)
            local same = not scan:find("replacement", 1, true)
            local second = overlap and w:drink(id + 1, 2) or nil
            w:buffs(w:drink(id, oldExpiry), second)
            w:advance(0.4)
            local survivor = w:drink(same and (overlap and id + 1 or id) or id + 2, 35)
            local other = overlap and w:drink(id + 3, 40) or nil
            if hidden then w.secretIndex = 1 end
            w.locked = false
            returnFromLoading(w, hidden and 1.1 or 4, 60 + draw(39), survivor, other)
            if hidden then
                w:advance(2)
                expectQuiet(w)
                w.secretIndex = 2
                w:buffs(survivor, other)
            end
            w:advance(3)
            if same then
                expect(w.chat, partyHold)
                assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
                w.secretIndex = nil
                w:buffs(survivor, other)
                w:power(100)
                expect(w.chat, partyHold, partyDone)
            else
                expectQuiet(w)
            end
        end
    end)
end

for _, locked in ipairs({ false, true }) do
    local when = locked and "before chat unlocks" or "with chat available"
    test("an unidentified 80% replacement stays quiet " .. when, function()
        local w = new()
        w.locked = true
        w:buffs(w:drink(1, 1))
        w:advance(0.4)
        w.locked = locked
        returnFromLoading(w, 1.1, 80, secret)
        w:advance(0.1)
        expectQuiet(w)
        w:buffs(w:drink(2, 35))
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(4)
        expectQuiet(w)
    end)
end

for _, scan in ipairs({ "readable", "hidden Drink", "alternating" }) do
    property("MEAL-LOADING keeps Food gains through " .. scan .. " slots", function(draw)
        local w = new()
        w.locked = true
        local id, gain = draw(100000), 2 + draw(5)
        local food, other = w:food(id + 1, 35), w:drink(id + 2, 35)
        w:buffs(w:drink(id, 0.5), food)
        healthAfter(w, 0.125, 82)
        local firstGainAt = w.now
        w:advance(0.125)
        if scan == "alternating" then w.secretIndex = 1 end
        returnFromLoading(w, 0.5, 80, scan == "hidden Drink" and secret or other, food)
        if scan == "alternating" then
            w.secretIndex = 2
            w:event("UNIT_AURA", "player")
        end
        expectQuiet(w)
        w.locked = false
        healthAfter(w, 0.125, 82 + gain)
        local secondGainAt = w.now
        if scan == "alternating" then
            expectQuiet(w)
            w.secretIndex = nil
            w:event("UNIT_AURA", "player")
        end
        local seconds = math.floor((18 - gain) * (secondGainAt - firstGainAt) / gain + 0.5)
        local timed = partyHold .. (" (ready in about %ds)"):format(seconds)
        expect(w.chat, timed)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:" .. seconds .. "$"))
        w:buffs(other, food)
        w:heal(100)
        clearAurasNextFrame(w)
        expect(w.chat, timed, partyDone)
    end)
end

property("MEAL-LOADING a refreshed hidden Drink waits for both bars", function(draw)
    for _, health in ipairs({ 100, draw(99) }) do
        local w = immediate()
        w.locked = true
        local id = draw(100000)
        w:buffs(w:drink(id, 1))
        w:advance(0.4)
        expectQuiet(w)
        w.health, w.locked, w.secretIndex = health, false, 1
        local refreshed, food = w:drink(id, 35), w:food(id + 1, 35)
        returnFromLoading(w, 1.1, 80, refreshed, food)
        expect(w.chat, partyHold)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        w.secretIndex = nil
        w:buffs(refreshed, food)
        w:nextFrame()
        w:heal(100)
        expect(w.chat, partyHold)
        w:power(100)
        w:power(100)
        w:advance(4)
        expect(w.chat, partyHold, partyDone)
        assert(#w.markers == 1)
    end
end)

for _, scenario in ipairs({
    { name = "full mana", peak = 100 },
    { name = "partial mana", peak = 90 },
    { name = "unreadable mana", peak = secret },
    { name = "full mana with the zone absent", peak = 100, missingZone = true },
    { name = "partial mana with the zone restricted", peak = 90, missingZone = true, zone = secret },
    { name = "full mana with Food during zone recovery", peak = 100, food = true, zone = secret },
    { name = "partial mana with Food during zone recovery", peak = 90, food = true, zone = secret },
    { name = "partial mana with Food and a replacement Drink", peak = 90, food = true, replacement = true },
}) do
    test("a hidden unannounced Drink observes " .. scenario.name, function()
        local w = immediate()
        w.locked = true
        local food = scenario.food and w:food(21, 35) or nil
        w:buffs(w:drink(11, 1), food)
        w:advance(0.4)
        if scenario.food then w.zone = scenario.zone end
        returnFromLoading(w, 1.1, 80, secret, food)
        if scenario.missingZone then w.zone = scenario.zone end
        w:power(scenario.peak)
        w.zone, w.auras = "none", { secret }
        w:power(80)
        w:buffs(w:drink(scenario.replacement and 12 or 11, 35))
        expectQuiet(w)
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(4)
        if scenario.peak == 100 or scenario.replacement then
            expectQuiet(w)
        else
            expect(w.chat, partyHold)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        end
    end)
end

local function returnWithFoodAndPendingDrink(firstGain)
    local w = new()
    w.locked = true
    local food = w:food(21, 35)
    w:buffs(w:drink(11, 0.5), food)
    w:advance(0.125)
    if firstGain then w:heal(82) end
    w:advance(0.125)
    returnFromLoading(w, 0.375, 80, secret, food)
    w:advance(0.125)
    expectQuiet(w)
    return w
end

for _, outcome in ipairs({ "continues", "expires", "movement" }) do
    test("Food sampling after silent zone recovery when Food " .. outcome, function()
        local w = returnWithFoodAndPendingDrink(false)
        w.zone, w.locked = secret, false
        w:power(100)
        local frame = 1 / 64
        if outcome == "expires" then w.auras[2].expires = 1 + frame end
        w:advance(1 + frame - w.now)
        expectQuiet(w)
        if outcome == "movement" then w:event("PLAYER_STARTED_MOVING") end
        w.zone = "none"
        w:advance(1.25 - frame - w.now)
        expectQuiet(w)
        w:advance(frame)
        if outcome == "continues" then expect(w.chat, partyHold) else expect(w.chat) end
        w:nextFrame()
        w:event("PLAYER_STARTED_MOVING")
        w:advance(6)
        if outcome == "continues" then
            expect(w.chat, partyHold, partyDone)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        else
            expectQuiet(w)
        end
    end)
end

test("a persistently unreadable zone stops scheduling Food sample checks", function()
    local w = returnWithFoodAndPendingDrink(false)
    w.zone, w.locked = secret, false
    w:power(100)
    local after, scheduled = w.api.C_Timer.After, 0
    w.api.C_Timer.After = function(delay, callback)
        assert(delay >= 0.25, "unpaced zone check")
        scheduled = scheduled + 1
        assert(scheduled <= 10, "unbounded zone checks")
        after(delay, callback)
    end
    w:advance(10)
    assert(scheduled > 0, "missing zone check")
    local stopped = scheduled
    w:event("UNIT_AURA", "player")
    w:heal(85)
    w:advance(60)
    assert(scheduled == stopped)
    expectQuiet(w)
end)

test("a missed zone sample can confirm Food when its slot becomes readable one check later", function()
    local w = returnWithFoodAndPendingDrink(false)
    w.zone, w.secretIndex, w.locked = secret, 2, false
    w:power(100)
    local frame = 1 / 64
    w:advance(1 + frame - w.now)
    w.zone = "none"
    w:advance(1.25 + frame - w.now)
    expectQuiet(w)
    w.secretIndex = nil
    w:advance(1.75 - frame - w.now)
    expectQuiet(w)
    w:advance(frame)
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, partyHold, partyDone)
end)

test("a new loading return can recover after the previous zone checks ended", function()
    local w = returnWithFoodAndPendingDrink(false)
    w.zone, w.locked = secret, false
    w:power(100)
    w:advance(10)
    expect(w.chat)
    returnFromLoading(w, 1, 80, w:drink(11, 35), w:food(21, 35))
    w:advance(0.01)
    w.zone = "none"
    w:advance(1)
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
    w:heal(100)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
end)

for _, proof in ipairs({ "same Food", "replacement", "new zone", "absent", "movement" }) do
    test("tentative Food gain followed by " .. proof, function()
        local w = returnWithFoodAndPendingDrink(true)
        w.zone, w.locked = secret, false
        w:power(100)
        healthAfter(w, 0.125, 85)
        expectQuiet(w)
        w:advance(0.0625)
        if proof == "movement" then w:event("PLAYER_STARTED_MOVING") end
        w.zone = proof == "new zone" and "party" or "none"
        if proof == "replacement" then w.auras[2] = w:food(22, 35) end
        if proof == "absent" then w.auras = {} end
        w:event("UNIT_AURA", "player")
        local message
        if proof == "same Food" then message = partyHold .. " (ready in about 4s)"
        elseif proof == "replacement" or proof == "new zone" then message = partyHold end
        if message then expect(w.chat, message) else expectQuiet(w) end
        w:advance(0.1)
        w:event("PLAYER_STARTED_MOVING")
        w:advance(4)
        if message then
            expect(w.chat, message, partyDone)
            local seconds = proof == "same Food" and 4 or 0
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:" .. seconds .. "$"))
        else
            expectQuiet(w)
        end
    end)
end

local function expectFoodEstimateAndFinish(w, seconds)
    local timed = ("%s (ready in about %ds)"):format(partyHold, seconds)
    expect(w.chat, timed)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:" .. seconds .. "$"))
    w:heal(100)
    clearAurasNextFrame(w)
    expect(w.chat, timed, partyDone)
end

for _, id in ipairs({ 21, 22 }) do
    test("Food " .. id .. " starts fresh after a clear scan in an unreadable zone", function()
        local w = returnWithFoodAndPendingDrink(true)
        w.zone = secret
        w:power(100)
        healthAfter(w, 0.125, 85)
        w:buffs()
        w:advance(0.0625)
        w.zone = "none"
        w:buffs(w:food(id, 35))
        healthAfter(w, 0.125, 90)
        w:advance(0.5)
        expectQuiet(w)
        w.locked = false
        w:heal(92)
        expectFoodEstimateAndFinish(w, 2)
    end)
end

for _, reading in ipairs({ { "absent" }, { "restricted", secret }, { "readable", "none" } }) do
    test("Food announces at the first readable zone check after full mana with the zone " .. reading[1], function()
        local w = returnWithFoodAndPendingDrink(false)
        w.zone, w.locked = reading[2], false
        w:power(100)
        if reading[2] ~= "none" then
            expectQuiet(w)
            w.zone = "none"
            w:advance(0.49)
            expectQuiet(w)
            w:advance(0.01)
        end
        expect(w.chatTimes, w.now)
        expect(w.chat, partyHold)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        w:power(80)
        w:buffs(w:drink(11, 35), w:food(21, 35))
        w:heal(100)
        clearAurasNextFrame(w)
        w:advance(4)
        expect(w.chat, partyHold, partyDone)
        assert(#w.markers == 1)
    end)
end

test("a health gain before the first dungeon aura event cannot announce departed Food", function()
    local w = returnWithFoodAndPendingDrink(true)
    w.zone = secret
    w:power(100)
    w.locked = false
    w.zone, w.auras = "party", {}
    healthAfter(w, 0.125, 85)
    expectQuiet(w)
    w:event("UNIT_AURA", "player")
    w:advance(4)
    expectQuiet(w)
end)

test("fresh dungeon Food estimates from two dungeon gains after Drink retires", function()
    local w = returnWithFoodAndPendingDrink(true)
    w.zone = nil
    w:power(100)
    w.zone = "party"
    w:buffs(w:food(22, 35))
    healthAfter(w, 0.125, 85)
    w:advance(0.5)
    expectQuiet(w)
    w.locked = false
    w:heal(90)
    expectFoodEstimateAndFinish(w, 1)
end)

test("same-zone Food retains its first gain through Drink retirement and a hidden Food slot", function()
    local w = returnWithFoodAndPendingDrink(true)
    w.zone = secret
    w:power(100)
    w.zone, w.secretIndex = "none", 2
    healthAfter(w, 0.125, 85)
    expectQuiet(w)
    w.locked = false
    w.secretIndex = nil
    w:event("UNIT_AURA", "player")
    expectFoodEstimateAndFinish(w, 4)
end)

local function startFoodWithPendingDrink()
    local w = immediate()
    w.locked = true
    w:buffs(w:drink(11, 1))
    w:advance(0.4)
    w.locked = false
    returnFromLoading(w, 1.1, 80, secret, w:food(21, 35))
    expect(w.chat, partyHold)
    return w
end

for _, id in ipairs({ 11, 12 }) do
    for _, restricted in ipairs({ false, true }) do
        local when = restricted and "after an unreadable reload scan" or "on the first reload scan"
        test(("Food's Hold resolves Drink %d %s"):format(id, when), function()
            local w = startFoodWithPendingDrink()
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
            w:advance(0.1)
            w = immediate(w.api.HoldThePullDB, function(world)
                world.reloading, world.now, world.serverNow, world.mana = true, w.now, w.serverNow, 80
                world.auras = { restricted and secret or world:drink(id, 35), world:food(21, 35) }
            end)
            expect(w.chat)
            w:heal(100)
            if restricted then
                expect(w.chat)
                w:buffs(w:drink(id, 35), w:food(21, 35))
            end
            expect(w.chat)
            w:power(100)
            clearAurasNextFrame(w)
            w:advance(4)
            expect(w.chat, partyDone)
            expect(w.markers)
        end)
    end
end

test("a second UI reload retains the only pending Drink after Food leaves", function()
    local w = startFoodWithPendingDrink()
    w = immediate(w.api.HoldThePullDB, function(world)
        world.reloading, world.mana = true, 80
        world.auras = { secret }
    end)
    expect(w.chat)
    w = immediate(w.api.HoldThePullDB, function(world)
        world.reloading, world.mana, world.health = true, 80, 100
        world.auras = { world:drink(12, 35) }
    end)
    expect(w.chat)
    w:power(100)
    clearAurasNextFrame(w)
    expect(w.chat, partyDone)
    expect(w.markers)
end)

test("an unresolved Food survives a Drink Hold and reload until health recovers", function()
    local w = immediate()
    w.locked = true
    w:buffs(w:food(21, 1))
    w:advance(0.4)
    w.locked, w.secretIndex = false, 1
    returnFromLoading(w, 1.1, 25, w:food(21, 35), w:drink(11, 35))
    expect(w.chat, partyHold)
    w = immediate(w.api.HoldThePullDB, function(world)
        world.reloading, world.secretIndex, world.mana = true, 1, 100
        world.auras = { world:food(21, 35), world:drink(11, 35) }
    end)
    expect(w.chat)
    w.secretIndex = nil
    w:event("UNIT_AURA", "player")
    expect(w.chat)
    w:heal(100)
    clearAurasNextFrame(w)
    expect(w.chat, partyDone)
    expect(w.markers)
end)

local function restoreFoodWithDrinkEvidence(ids, manaPercent)
    local resume = { route = "PARTY", zone = "openWorld", finished = false, kinds = { food = true },
        pendingDrinkIDs = ids }
    return immediate({ resumeBreak = resume, manaPercent = manaPercent }, function(world)
        world.reloading, world.health, world.mana = true, 100, 80
        world.auras = { world:drink(11, 35), world:food(21, 35) }
    end)
end

test("malformed saved Drink identities preserve a Food Hold until the auras end", function()
    local oversized = {}
    for id = 1, 256 do oversized[id] = true end
    for _, ids in ipairs({ {}, secret, "11", { [11] = secret }, { [secret] = true }, { [false] = true },
        { [11] = true, [0] = true }, { [1.5] = true }, { [math.huge] = true }, oversized }) do
        local w = restoreFoodWithDrinkEvidence(ids)
        expect(w.chat)
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
        expect(w.markers)
    end
end)

test("a disabled mana threshold cannot end an already announced Food break", function()
    local w = restoreFoodWithDrinkEvidence({ [11] = true }, 0)
    expect(w.chat)
    clearAurasNextFrame(w)
    expect(w.chat, partyDone)
end)

test("pending Drink evidence keeps 255 identities and stays unknown on overflow", function()
    for _, count in ipairs({ 254, 255 }) do
        local w = immediate()
        w.locked = true
        local drinks = {}
        for id = 1, count do drinks[id] = w:drink(id, 1) end
        w:buffs(unpack(drinks))
        w:advance(0.4)
        w.secretIndex = 1
        returnFromLoading(w, 1.1, 25, w:drink(1, 35), w:drink(256, 2))
        w.locked = false
        returnFromLoading(w, 1.1, 80, w:drink(1, 35), w:food(300, 35))
        expect(w.chat, partyHold)
        local ids = w.api.HoldThePullDB.resumeBreak.pendingDrinkIDs
        if count == 255 then
            assert(ids == true)
        else
            assert(type(ids) == "table" and ids[1] and ids[count] and ids[256])
        end
        w = immediate(w.api.HoldThePullDB, function(world)
            world.reloading, world.health, world.mana = true, 100, 80
            world.auras = { world:drink(500, 35), world:food(300, 35) }
        end)
        if count == 255 then
            expect(w.chat)
            w:buffs(w:food(300, 35))
        end
        expect(w.chat)
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
        expect(w.markers)
    end
end)

test("movement discards a pending Drink before its refreshed ID becomes readable", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(1, 1))
    w:advance(0.4)
    w.secretIndex = 1
    local refreshed = w:drink(1, 35)
    w.locked = false
    returnFromLoading(w, 1.1, 80, refreshed)
    w:event("PLAYER_STARTED_MOVING")
    w.secretIndex = nil
    w:buffs(refreshed)
    w:advance(4)
    expectQuiet(w)
    w:buffs()
    w.mana = 25
    w:buffs(w:drink(2))
    expect(w.chat, partyHold)
end)

test("a gain during a partial return uses the history of the Drink that survives", function()
    for _, refreshed in ipairs({ false, true }) do
        local w = new()
        w.locked = true
        w:buffs(w:drink(1, 0.5))
        manaAfter(w, 0.125, 30)
        w:advance(0.125)
        w.secretIndex = 1
        local first, second = w:drink(1, 35), w:drink(2, 35)
        returnFromLoading(w, 0.5, 30, first, second)
        manaAfter(w, 0.125, 35)
        expectQuiet(w)
        w.secretIndex = nil
        if refreshed then
            w.locked = false
            w:buffs(first, second)
            expect(w.chat, partyHold .. " (ready in about 10s)")
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:10$"))
        else
            w:buffs(second)
            expect(w.chat)
            w.locked = false
            manaAfter(w, 0.125, 40)
            expect(w.chat, partyHold .. " (ready in about 2s)")
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:2$"))
        end
    end
end)

test("either qualified Drink can survive a second loading screen after a partial return", function()
    for _, id in ipairs({ 1, 2, 3 }) do
        local w = immediate()
        w.locked = true
        w:buffs(w:drink(1, 1))
        w:advance(0.4)
        w.secretIndex = 1
        returnFromLoading(w, 1.1, 30, w:drink(1, 35), w:drink(2, 3))
        w.secretIndex, w.locked = nil, false
        returnFromLoading(w, 3, 80, w:drink(id, 35))
        w:advance(3)
        if id == 3 then
            expectQuiet(w)
        else
            expect(w.chat, partyHold)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        end
    end
end)

for _, logout in ipairs({ false, true }) do
    local order = logout and "after logout save" or "without a logout callback"
    test("reload from open world into the same PARTY dungeon preserves the Hold " .. order, function()
        local w = immediate()
        w:buffs(w:drink(1, 30))
        expect(w.chat, partyHold)
        w:event("LOADING_SCREEN_ENABLED")
        w:event("PLAYER_LEAVING_WORLD")
        if logout then w:event("PLAYER_LOGOUT") end

        w = immediate(w.api.HoldThePullDB, function(reloaded)
            reloaded.zone, reloaded.reloading = "party", true
            reloaded.auras = { reloaded:drink(1, 30) }
        end)
        expect(w.chat)
        manaAfter(w, 20, 100)
        expect(w.chat, partyDone)
        expect(w.markers)
    end)
end

test("a reloaded break waits for the first readable destination before comparing zones", function()
    local w = immediate()
    w:buffs(w:drink())
    expect(w.chat, partyHold)
    w:event("PLAYER_LEAVING_WORLD")
    w = immediate(w.api.HoldThePullDB, function(reloaded)
        reloaded.zone, reloaded.reloading = secret, true
        reloaded.auras = { reloaded:drink() }
    end)
    expect(w.chat)
    w.zone = "party"
    w:power(35)
    expect(w.chat)
    w:power(100)
    clearAurasNextFrame(w)
    expect(w.chat, partyDone)
    expect(w.markers)
end)

test("a same-zone reload and records without a valid zone wait for observed mana refill", function()
    for _, savedZone in ipairs({ "openWorld", false, "pvp", 42, secret }) do
        local sameZone = savedZone == "openWorld"
        local resume = { route = "PARTY", finished = false, kinds = { drink = true } }
        if savedZone ~= false then resume.zone = savedZone end
        local w = immediate({ resumeBreak = resume }, function(reloaded)
            reloaded.zone, reloaded.reloading = sameZone and "none" or "party", true
            reloaded.auras = { reloaded:drink() }
        end)
        w:advance(20)
        expect(w.chat)
        w:power(100)
        expect(w.chat, partyDone)
        expect(w.markers)
    end
end)

test("a clear same-route transfer after Done rearms the next eligible Hold", function()
    local w = immediate()
    w:buffs(w:drink(1, 30))
    w:power(100)
    clearAurasNextFrame(w)
    w:event("PLAYER_LEAVING_WORLD")
    w:event("LOADING_SCREEN_ENABLED")
    w.zone, w.auras = "party", {}
    w:event("LOADING_SCREEN_DISABLED")
    expect(w.chat, partyHold, partyDone)
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(4)
    w.mana = 25
    w:buffs(w:drink(2, 30))
    expect(w.chat, partyHold, partyDone, partyHold)
    assert(#w.markers == 2 and w.blockedCalls == 0)
end)

test("a continuing drink waits for a readable zone after loading or reload", function()
    for _, reload in ipairs({ false, true }) do
        local w, zone = immediate(), secret
        w:buffs(w:drink(1, 30))
        w:power(reload and 75 or 25)
        w:event("PLAYER_LEAVING_WORLD")
        local function readZone() return true, zone end
        local expected = { partyHold }
        if reload then
            local serverNow = w.serverNow
            w = immediate(w.api.HoldThePullDB, function(world)
                world.reloading, world.mana, world.serverNow = true, 75, serverNow
                world.auras = { world:drink(1, 30) }
                world.api.IsInInstance = readZone
            end)
            expected = {}
        else
            w.api.IsInInstance = readZone
            w:event("PLAYER_ENTERING_WORLD", false, false)
        end
        expect(w.chat, unpack(expected))
        zone = "none"
        w:buffs(w:drink(1, 30))
        expect(w.chat, unpack(expected))
        w:power(100)
        clearAurasNextFrame(w)
        expected[#expected + 1] = partyDone
        expect(w.chat, unpack(expected))
        assert(#w.markers == (reload and 0 or 1))
    end
end)

test("a restored natural finish sends Done as soon as the zone becomes readable", function()
    local w, zone = immediate(), secret
    w:buffs(w:drink(1, 5))
    w.locked = true
    w:advance(5)
    w:buffs()
    expect(w.chat, partyHold)
    w:advance(0.25)
    local serverNow = w.serverNow
    w = immediate(w.api.HoldThePullDB, function(world)
        world.reloading, world.serverNow = true, serverNow
        world.api.IsInInstance = function() return true, zone end
    end)
    expect(w.chat)
    zone = "none"
    w:buffs()
    expect(w.chat, partyDone)
    expect(w.chatTimes, 0)
    w:advance(1)
    expect(w.chat, partyDone)
end)

test("unreadable zone preserves rearm evidence for a later clear transfer", function()
    for _, owed in ipairs({ false, true }) do
        local w = immediate()
        w:buffs(w:drink(1, 30))
        w.locked = owed
        w:power(100)
        local instance = w.api.IsInInstance
        w:event("PLAYER_LEAVING_WORLD")
        w.zone = "party"
        w.api.IsInInstance = function() return true, secret end
        w:event("PLAYER_ENTERING_WORLD", false, false)
        w.api.IsInInstance = instance
        w.locked = false
        w:buffs(w:drink(1, 30))
        clearAurasNextFrame(w)
        w:advance(4)
        expect(w.chat, partyHold, partyDone)
        w.mana = 25
        w:buffs(w:drink(2, 30))
        expect(w.chat, partyHold, partyDone, partyHold)
        assert(#w.markers == 2)
    end
end)

test("canceling Done cannot start a new Hold before the zone is known and enabled", function()
    for _, destination in ipairs({ "party", "pvp", "none" }) do
        local w = immediate({ dungeons = false })
        w:buffs(w:drink(1, 30))
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        clearAurasNextFrame(w)
        w:advance(4)
        local instance = w.api.IsInInstance
        w:event("PLAYER_LEAVING_WORLD")
        w.zone, w.auras = destination, { w:drink(2, 30) }
        w.api.IsInInstance = function() return true, secret end
        w:event("PLAYER_ENTERING_WORLD", false, false)
        w.locked = false
        w:set("ready", false)
        expect(w.chat, partyHold)
        assert(#w.markers == 1 and w.blockedCalls == 0)

        w.api.IsInInstance = instance
        w:event("UNIT_AURA", "player")
        if destination == "none" then
            expect(w.chat, partyHold, partyHold)
            assert(#w.markers == 2)
        else
            expect(w.chat, partyHold)
            assert(#w.markers == 1)
        end
        assert(w.blockedCalls == 0)
    end
end)

test("the next mana update rechecks an unclear return scan", function()
    local w = immediate()
    w:buffs(w:drink(1, 30))
    w:event("PLAYER_LEAVING_WORLD")
    w.secretIndex = 1
    w:event("PLAYER_ENTERING_WORLD", false, false)
    expect(w.chat, partyHold)
    w.secretIndex = nil
    w:power(100)
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1)
end)

for _, flag in ipairs({ "dead", "ghost" }) do
    test("PLAYER_DEAD cancels Done with the " .. flag .. " flag set", function()
        local w = immediate()
        w:buffs(w:drink())
        expect(w.chat, partyHold)
        w[flag] = true
        w:event("PLAYER_DEAD")
        clearAurasNextFrame(w)
        expect(w.chat, partyHold)
        assert(#w.markers == 1)
        w[flag] = false
        w:advance(6)
        expect(w.chat, partyHold)
        assert(#w.markers == 1)
    end)

    test("the " .. flag .. " flag after instance F1 cancels home Done", function()
        local w = immediate(nil, function(world)
            world.zone = "party"
            world.api.IsInGroup = function() return true end
        end)
        w:event("GROUP_JOINED", 1, "Home")
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:buffs(w:drink())
        expect(w.chat, partyHold)
        local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
        w:nextFrame()
        local send = w.api.C_ChatInfo.SendAddonMessage
        w.api.C_ChatInfo.SendAddonMessage = function(...)
            local result = send(...)
            w[flag] = true
            return result
        end
        w:buffs()
        local start, finish = "INSTANCE_CHAT D3:" .. id .. ":0", "INSTANCE_CHAT F1:" .. id
        expect(w.markers, start, finish)
        expect(w.chat, partyHold)
        w[flag] = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(6)
        expect(w.chat, partyHold)
        expect(w.markers, start, finish)
    end)
end

test("identical instance chat lines recheck player status before C1", function()
    for _, status in ipairs({ "alive", "dead", "ghost" }) do
        local w = immediate({ doneMessage = hold }, function(world)
            world.group, world.zone = "INSTANCE_CHAT", "party"
        end)
        w:buffs(w:drink())
        expect(w.chat, "INSTANCE_CHAT " .. hold)
        w:nextFrame()
        local start = assert(w.markers[1])
        local id = assert(start:match("^INSTANCE_CHAT D3:(%x+):0$"))
        local send = w.api.C_ChatInfo.SendChatMessage
        w.api.C_ChatInfo.SendChatMessage = function(...)
            send(...)
            w.dead, w.ghost = status == "dead", status == "ghost"
        end
        w:buffs()
        expect(w.chat, "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. hold)
        expect(w.markers, start, status == "alive" and "INSTANCE_CHAT C1:" .. id or nil)
    end
end)

test("mana falling after a full refill cancels Done before chat unlocks", function()
    local w = immediate()
    w:buffs(w:drink())
    expect(w.chat, partyHold)
    w:nextFrame()
    w.locked = true
    w:power(100)
    w:power(20)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, partyHold)
    w:advance(6)
    expect(w.chat, partyHold)
    assert(#w.markers == 1)
end)

test("overlapping loading events finish through the current route", function()
    local w = immediate()
    w:buffs(w:drink())
    w:event("LOADING_SCREEN_ENABLED")
    w:event("PLAYER_LEAVING_WORLD")
    w:nextFrame()
    w.group, w.auras = "RAID", {}
    w:event("PLAYER_ENTERING_WORLD", false, false)
    expect(w.chat, partyHold)
    w:event("LOADING_SCREEN_DISABLED")
    expect(w.chat, partyHold, "RAID " .. done)
    w:event("LOADING_SCREEN_DISABLED")
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(6)
    expect(w.chat, partyHold, "RAID " .. done)
    assert(#w.markers == 1)
end)

test("return waits for a readable aura scan before resuming the same drink", function()
    local w = immediate()
    w:buffs(w:drink())
    w:power(75)
    w:event("PLAYER_LEAVING_WORLD")
    w:event("LOADING_SCREEN_ENABLED")
    w.secretIndex = 1
    w:event("LOADING_SCREEN_DISABLED")
    expect(w.chat, partyHold)
    w:event("PLAYER_ENTERING_WORLD", false, false)
    expect(w.chat, partyHold)
    w.secretIndex = 2
    w:buffs(w:drink())
    expect(w.chat, partyHold)
    w:power(100)
    expect(w.chat, partyHold)
    w.secretIndex = nil
    clearAurasNextFrame(w)
    expect(w.chat, partyHold, partyDone)
    assert(#w.markers == 1 and not w.secretAuraRead)
end)

local function twoPlayers(w)
    w.roster.party2, w.roster.raid3 = nil, nil
    w.api.GetNumGroupMembers = function() return 2 end
end

local function markerRecipient(channel)
    return new({ partyChat = false, raidChat = false }, function(w)
        twoPlayers(w)
        w.group = channel or "PARTY"
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
        w.roster.raid1, w.roster.raid2 = { "Lin" }, { "Mira" }
    end)
end

local function relayMarkers(sender, peer, at, relayed)
    -- Keep received banners eligible while preserving the sender's event timing.
    for index = relayed + 1, #sender.markers do
        peer:advance(math.max(at - peer.now, 10))
        local route, payload = sender.markers[index]:match("^(%S+) (.+)$")
        peer:receive(payload, "Mira", route)
    end
    return #sender.markers
end

local peerHold = "Hold the pull, Mira is eating/drinking."

local function expectPeerFinish(peer)
    expect(peer.warnings, peerHold, done)
    expect(peer.sounds, 8959)
end

local function markerOnly(route)
    return immediate({ partyChat = false, raidChat = false }, function(w) w.group = route end)
end

local function pendingDrink(route, owed)
    if owed then
        local w = pendingTextOnlyDone(route)
        w.addonRestricted = true
        return w
    end
    return immediate({ partyChat = false, raidChat = false }, function(w)
        w.group, w.locked = route, true
    end)
end

local function afterZoneReading(w, reload, auras, mana, health)
    if reload then
        return immediate(copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.group, world.now, world.serverNow = true, w.group, w.now, w.serverNow
            world.auras, world.mana, world.health = auras, mana, health
        end)
    end
    w.zone, w.secretIndex, w.mana, w.health = "none", nil, mana, health
    w:buffs(unpack(auras))
    return w
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, anonymous in ipairs({ false, true }) do
        test(route .. " restores the possible survivor from an older unbound Drink pair " .. tostring(anonymous),
            function()
                local peer = markerRecipient(route)
                local id = "123abc"
                peer:receive("D3:" .. id .. ":0", "Mira", route)
                local w = immediate({ partyChat = false, raidChat = false, resumeBreak = {
                    route = route, zone = "openWorld", marker = id, finished = false, kinds = { food = true },
                    pendingDrinkIDs = anonymous or { [81] = true }, qualifiedDrinkIDs = { [81] = true },
                    qualifiedDrinkSlots = { size = 2, spells = { [430] = 1, [431] = 1 } },
                } }, function(world)
                    world.reloading, world.group, world.health, world.mana = true, route, 100, 80
                    local other, surviving = world:drink(83, 60), world:drink(82, 60)
                    other.spellId, surviving.spellId = 432, 431
                    world.auras = { world:food(21, 60), other, surviving }
                end)
                local relayed = relayMarkers(w, peer, w.now, 0)
                expect(peer.warnings, peerHold)
                w:buffs(w.auras[1], w.auras[2])
                expect(w.markers)
                clearAurasNextFrame(w)
                relayed = relayMarkers(w, peer, w.now, relayed)
                expect(peer.warnings, peerHold, done)
                w:power(100)
                relayMarkers(w, peer, w.now, relayed)
                expect(peer.sounds, 8959)
                expect(w.markers, route .. " F1:" .. id)
            end)
    end
    test(route .. " restores the empty scan recorded by an older unfinished Hold", function()
        local id = "123abc"
        local peer = markerRecipient(route)
        peer:receive("D3:" .. id .. ":0", "Mira", route)
        local w = immediate({ partyChat = false, raidChat = false, resumeBreak = {
            route = route, zone = "openWorld", marker = id, finished = false, auraCleared = true, kinds = {} }
        }, function(world)
            world.group, world.reloading, world.now = route, true, 4
            world.auras = { world:drink(32, 60) }
        end)
        local relayed = relayMarkers(w, peer, w.now, 0)
        expect(peer.warnings, peerHold, peerHold)
        local nextID = assert(w.markers[1]:match(" D3:(%x+):0$"))
        assert(nextID ~= id)
        w:nextFrame()
        w:power(100)
        relayMarkers(w, peer, w.now, relayed)
        expect(peer.warnings, peerHold, peerHold, done)
        expect(w.markers, route .. " D3:" .. nextID .. ":0", route .. " F1:" .. nextID)
        expect(peer.sounds, 8959, 8959)
    end)

    for _, first in ipairs({ "PLAYER_ENTERING_WORLD", "LOADING_SCREEN_DISABLED" }) do
        test(route .. " confirms a gap after full mana with " .. first .. " first", function()
            local w = markerOnly(route)
            w:buffs(w:drink(31, 60))
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            w:event("LOADING_SCREEN_ENABLED")
            w:event("PLAYER_LEAVING_WORLD")
            w:advance(4)
            w.zone = secret
            w:event(first, false, false)
            w:power(100)
            local last = first == "PLAYER_ENTERING_WORLD" and "LOADING_SCREEN_DISABLED" or "PLAYER_ENTERING_WORLD"
            w:event(last, false, false)
            w:power(80)
            w:buffs()
            w:advance(0.25)
            assert(#w.markers == relayed)
            w.zone, w.mana = "none", 25
            w:buffs(w:drink(32, 60))
            relayed = relayMarkers(w, peer, w.now, relayed)
            expect(peer.warnings, peerHold, peerHold)
            w:nextFrame()
            w:power(100)
            relayMarkers(w, peer, w.now, relayed)
            expect(peer.warnings, peerHold, peerHold, done)
            expect(peer.sounds, 8959, 8959)
        end)
    end

    for _, scenario in ipairs({
        { name = "a visible new Drink after a clear gap", gap = true },
        { name = "a new Food after a saved gap", gap = true, reload = true, food = true },
        { name = "visible Food while the Drink slot is restricted", food = true, reload = true },
    }) do
        test(route .. " finishes a loading Hold with " .. scenario.name, function()
            local w = markerOnly(route)
            w:buffs(w:drink(31, 60))
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
            w.zone, w.secretIndex = secret, not scenario.gap and 1 or nil
            returnFromLoading(w, 4, 80)
            assert(#w.markers == relayed)

            w:advance(0.25)
            local aura = scenario.food and w:food(22, 60) or w:drink(32, 60)
            w = afterZoneReading(w, scenario.reload, { aura }, 25, 80)
            if scenario.reload then relayed = 0 end
            w:advance(5)
            relayed = relayMarkers(w, peer, w.now, relayed)
            if scenario.gap then
                expect(peer.warnings, peerHold, peerHold)
                local nextID = assert(w.markers[relayed]:match(" D3:(%x+):0$"))
                assert(nextID ~= id)
                id = nextID
            else
                expect(peer.warnings, peerHold)
            end
            if scenario.food then w:heal(100) else w:power(100) end
            clearAurasNextFrame(w)
            relayMarkers(w, peer, w.now, relayed)
            assert(w.markers[#w.markers] == route .. " F1:" .. id)
            if scenario.gap then
                expect(peer.warnings, peerHold, peerHold, done)
                expect(peer.sounds, 8959, 8959)
            else
                expectPeerFinish(peer)
            end
        end)
    end

    for _, reload in ipairs({ false, true }) do
        local name = route .. (reload and " copied Hold" or " delivered Hold")
        for _, kind in ipairs({ "drink", "food", "mixed" }) do
            for _, peak in ipairs({ 100, 90, secret }) do
                local reading = peak == secret and "unknown" or tostring(peak)
                test(name .. " rechecks " .. kind .. " after " .. reading .. " on zone recovery", function()
                    local w = markerOnly(route)
                    local both = kind == "mixed"
                    local active = { kind == "food" and w:food(21, 60) or w:drink(31, 60),
                        both and w:food(21, 60) or nil }
                    w:buffs(unpack(active))
                    local peer = markerRecipient(route)
                    local relayed = relayMarkers(w, peer, w.now, 0)
                    local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
                    if both then w:heal(100) end
                    w.zone = secret
                    returnFromLoading(w, 4, 80, unpack(active))
                    if kind == "food" then w:heal(peak) else w:power(peak) end
                    assert(#w.markers == relayed)
                    w:advance(0.25)
                    w = afterZoneReading(w, reload, active, 80, both and 100 or 80)
                    if reload then relayed = 0 end
                    w:advance(5)
                    relayed = relayMarkers(w, peer, w.now, relayed)
                    expect(peer.warnings, peerHold)
                    if kind == "food" then w:heal(100) else w:power(100) end
                    relayMarkers(w, peer, w.now, relayed)
                    if peak == 100 then
                        expect(peer.warnings, peerHold)
                        assert(#w.markers == relayed)
                    else
                        expectPeerFinish(peer)
                        assert(w.markers[#w.markers] == route .. " F1:" .. id)
                    end
                end)
            end
        end
    end

    test(route .. " conversion with a hidden Drink does not rearm a new Hold", function()
        local destination = route == "PARTY" and "RAID" or "PARTY"
        local w = markerOnly(route)
        w:buffs(w:drink(31, 60))
        local first = assert(w.markers[1])
        w:advance(4)
        w.group, w.mana, w.secretIndex = destination, 80, 1
        w:power(80)
        w.secretIndex, w.mana = nil, 25
        w:buffs(w:drink(32, 60))
        manaAfter(w, 5, 100)
        expect(w.markers, first)
        expect(w.chat)
    end)

    for _, scenario in ipairs({
        { name = "both returning Drinks", survivor = true },
        { name = "a returning Drink after the other expires", survivor = true, expired = true,
            reload = true, owed = true },
        { name = "only replacements after the hidden slot clears", reload = true, partial = true },
    }) do
        test(route .. " Food Hold resolves " .. scenario.name, function()
            local w = pendingDrink(route, scenario.owed)
            local first, second, food = w:drink(81, 60), w:drink(82, 60), w:food(21, 60)
            second.spellId = 431
            w:buffs(first, second)
            w.locked, w.addonRestricted, w.health = false, nil, 100
            returnFromLoading(w, 1, 80, food, secret, secret)

            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            expect(peer.warnings, peerHold)
            local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
            if not scenario.survivor then
                first, second = w:drink(83, 60), w:drink(84, 60)
                first.spellId, second.spellId = 432, 432
            end
            local visible = { food, first, scenario.partial and secret or second }
            w = afterZoneReading(w, scenario.reload, visible, 80, 100)
            if scenario.reload then relayed = 0 end
            relayed = relayMarkers(w, peer, w.now, relayed)
            expect(peer.warnings, peerHold)

            if scenario.expired then first.expires = w.now end
            w:buffs(food, first, second)
            relayed = relayMarkers(w, peer, w.now, relayed)
            expect(peer.warnings, peerHold)
            w:power(100)
            clearAurasNextFrame(w)
            relayMarkers(w, peer, w.now, relayed)
            expectPeerFinish(peer)
            if scenario.reload then expect(w.markers, route .. " F1:" .. id)
            else expect(w.markers, route .. " D3:" .. id .. ":0", route .. " F1:" .. id) end
        end)
    end

    for _, owed in ipairs({ false, true }) do
        for _, evidence in ipairs({ "hidden Drink", "both visible", "Food only" }) do
            test(route .. (owed and " successor" or " first Hold") .. " countdown with " .. evidence, function()
                local w = pendingDrink(route, owed)
                w:set("bannerCountdown", true)
                w.health = 60
                local drink, food = w:drink(11, w.now + 70), w:food(21, w.now + 70)
                w:buffs(drink, food)
                manaAfter(w, 0.25, 60)
                w:heal(70)
                manaAfter(w, 0.75, 61)
                w:heal(80)
                expect(w.markers)
                w.locked, w.addonRestricted = false, nil
                if evidence == "hidden Drink" then w.secretIndex = 1 end
                if evidence == "Food only" then returnFromLoading(w, 1, 61, food)
                else returnFromLoading(w, 1, 61, drink, food) end
                w:advance(3)
                local peer = markerRecipient(route)
                local relayed = relayMarkers(w, peer, w.now, 0)
                local seconds = evidence == "both visible" and 29 or 2
                local label = evidence == "hidden Drink" and peerHold
                    or ("Hold the pull, Mira is eating/drinking, ready in about %ds."):format(seconds)
                expect(peer.warnings, label)
                w:heal(100)
                if evidence == "Food only" then clearAurasNextFrame(w) end
                relayed = relayMarkers(w, peer, w.now, relayed)
                if evidence == "Food only" then expect(peer.warnings, label, done)
                else
                    expect(peer.warnings, label)
                    w.secretIndex = nil
                    w:buffs(drink, food)
                    w:power(100)
                    clearAurasNextFrame(w)
                    relayMarkers(w, peer, w.now, relayed)
                    expect(peer.warnings, label, done)
                end
                expect(peer.sounds, 8959)
            end)
        end
    end
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, owed in ipairs({ false, true }) do
        local watcher = route .. (owed and " successor" or " first Hold")

        for _, intervening in ipairs({ "same", "conversion", "movement" }) do
            test(watcher .. " sees " .. intervening .. " on the roster before zone recovery", function()
                local w = pendingDrink(route, owed)
                local drink = w:drink(31, 60)
                w:buffs(drink)
                w:power(80)
                local raid = w.api.IsInRaid
                w.api.IsInRaid = function() return secret end
                w.zone, w.locked, w.addonRestricted = secret, false, nil
                returnFromLoading(w, 2, 80, drink)
                expect(w.markers)
                if intervening == "movement" then w:event("PLAYER_STARTED_MOVING") end
                w.api.IsInRaid = raid
                if intervening == "conversion" then w.group = route == "PARTY" and "RAID" or "PARTY" end
                w:event("GROUP_ROSTER_UPDATE")
                expect(w.markers)
                w.group, w.zone = route, "none"
                w:buffs(drink)
                w:advance(3)
                local peer = markerRecipient(route)
                local relayed = relayMarkers(w, peer, w.now, 0)
                w:power(100)
                relayMarkers(w, peer, w.now, relayed)
                if intervening == "same" then
                    expectPeerFinish(peer)
                else
                    expect(peer.warnings)
                    expect(peer.sounds)
                end
            end)
        end
    end

    for _, present in ipairs({ false, true }) do
        test(route .. " mana update observes a conversion with Drink present " .. tostring(present), function()
            local w = pendingDrink(route, false)
            local drink = w:drink(31, 60)
            w:buffs(drink)
            w.group = route == "PARTY" and "RAID" or "PARTY"
            w.auras, w.locked = present and { drink } or {}, false
            w:power(25)
            manaAfter(w, 3, 100)
            local peer = markerRecipient(w.group)
            relayMarkers(w, peer, w.now, 0)
            if present then
                expectPeerFinish(peer)
            else
                expect(peer.warnings)
                expect(peer.sounds)
            end
        end)
    end

    for _, hiddenFood in ipairs({ false, true }) do
        local evidence = hiddenFood and "hidden Food" or "a clear Drink replacement"
        test(route .. " remembers " .. evidence .. " across zone recovery and reload", function()
            local w = markerOnly(route)
            local food = hiddenFood and w:food(21, 60) or nil
            local other = w:drink(32, 60)
            local stamina = { name = "Stamina", spellId = 1243 }
            w:buffs(w:drink(31, 60), food)
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            expect(peer.warnings, peerHold)
            local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))

            w.zone, w.secretIndex = secret, hiddenFood and 2 or nil
            returnFromLoading(w, 1, 80, other, food)
            assert(#w.markers == relayed)
            w = immediate(copySave(w.api.HoldThePullDB), function(world)
                world.reloading, world.group, world.now, world.serverNow = true, route, w.now, w.serverNow
                world.auras, world.secretIndex, world.mana = { other, stamina }, 2, 80
            end)
            relayed = relayMarkers(w, peer, w.now, 0)
            if hiddenFood then
                expect(peer.warnings, peerHold)
                w.secretIndex = nil
                w:event("UNIT_AURA", "player")
            end
            expect(peer.warnings, peerHold)
            w.secretIndex = nil
            clearAurasNextFrame(w)
            relayMarkers(w, peer, w.now, relayed)
            expectPeerFinish(peer)
            w:power(100)
            expect(w.markers, route .. " F1:" .. id)
            assert(not w.secretAuraRead)
        end)
    end
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, owed in ipairs({ false, true }) do
        local watcher = owed and " behind an owed Done" or " before the first Hold"
        test(route .. watcher .. " forgets a Drink cleared before the zone returns", function()
            local w = pendingDrink(route, owed)
            local drink = w:drink(31, 60)
            w:buffs(drink)
            w:power(80)
            w.zone = secret
            returnFromLoading(w, 2, 80)
            w:buffs()
            w.zone, w.locked, w.addonRestricted = "none", false, nil
            w:buffs(drink)
            w:advance(6)
            expect(w.markers)
        end)

        for _, outcome in ipairs({ "same", "full", "absent", "replacement", "movement", "converted" }) do
            test(route .. watcher .. " learns the route after loading with " .. outcome, function()
                local w = pendingDrink(route, owed)
                local expires = w.now + 40
                w:buffs(w:drink(31, expires))
                w:power(80)
                local raid = w.api.IsInRaid
                w.api.IsInRaid = function() return secret end
                w.locked, w.addonRestricted = false, nil
                returnFromLoading(w, 2, 80, w:drink(31, expires))
                if outcome == "full" then w:power(100) end
                if outcome == "absent" then w:buffs() end
                if outcome == "replacement" then w:buffs(w:drink(32, expires)) end
                if outcome == "movement" then w:event("PLAYER_STARTED_MOVING") end
                expect(w.markers)
                w:advance(0.1)
                w.api.IsInRaid = raid
                if outcome == "converted" then w.group = route == "RAID" and "PARTY" or "RAID" end
                w.mana = 80
                w:buffs(w:drink(31, expires))
                w:advance(3)
                local peer = markerRecipient(route)
                local relayed = relayMarkers(w, peer, w.now, 0)
                w:power(100)
                relayMarkers(w, peer, w.now, relayed)
                if outcome == "same" then
                    expectPeerFinish(peer)
                else
                    expect(w.markers)
                    expect(peer.warnings)
                    expect(peer.sounds)
                end
            end)
        end
    end
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, time in ipairs({ 2.99, 3, 3.01 }) do
        test(route .. " matched Drink with another loading slot pending at " .. time, function()
            local w = immediate({ partyChat = false, raidChat = false }, function(world)
                world.group, world.locked = route, true
            end)
            w:buffs(w:drink(11, 3), w:drink(12, 3))
            w:power(80)
            w.secretIndex = 2
            returnFromLoading(w, 1, 80, w:drink(11, 3), w:drink(12, 3))
            w:advance(time - w.now)
            w.secretIndex, w.locked = nil, false
            w:buffs(w:drink(11, 35))
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, time, 0)
            w:nextFrame()
            w:power(100)
            relayMarkers(w, peer, time, relayed)
            if time < 3 then
                expectPeerFinish(peer)
            else
                expect(peer.warnings)
                expect(peer.sounds)
            end
        end)

    end

    for _, outcome in ipairs({ "same", "never timed", "expired", "replacement",
        "restricted index", "full", "changed zone", "index becomes readable", "delayed zone" }) do
        test(route .. " successor while group text is off after loading with " .. outcome, function()
            local w = pendingTextOnlyDone(route)
            local chat = route == "PARTY" and "partyChat" or "raidChat"
            w.addonRestricted = true
            local expires = outcome == "expired" and 10 or 60
            if outcome == "never timed" then expires = nil end
            w:buffs(w:drink(11, expires))
            w:power(80)
            w.addonRestricted = nil
            if outcome == "changed zone" then w.zone = "party" end
            if outcome == "delayed zone" then w.zone = secret end
            local id = outcome == "replacement" and 12 or 11
            local restricted = outcome == "restricted index" or outcome == "index becomes readable"
            returnFromLoading(w, 2, outcome == "full" and 100 or 80, restricted and secret or w:drink(id, expires))
            if outcome == "index becomes readable" or outcome == "delayed zone" then
                expect(w.markers)
                w.zone = "none"
                w:buffs(w:drink(11, expires))
            end
            w:advance(3)
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            w:power(100)
            clearAurasNextFrame(w)
            relayMarkers(w, peer, w.now, relayed)
            w:set(chat, true)
            w:advance(6)
            local admitted = outcome == "same" or outcome == "never timed"
                or outcome == "index becomes readable" or outcome == "delayed zone"
            if admitted then
                expectPeerFinish(peer)
                expect(w.chat, route .. " " .. hold)
            else
                expect(peer.warnings)
                expect(peer.sounds)
                expect(w.chat, route .. " " .. hold, route .. " " .. done)
            end
        end)
    end

    for _, hiddenFirst in ipairs({ false, true }) do
        test(route .. " loading sample observes zero with another slot restricted, hidden first "
            .. tostring(hiddenFirst), function()
            local w = immediate({ partyChat = false, raidChat = false }, function(world)
                world.group, world.locked = route, true
            end)
            w:buffs(w:drink(11, 30))
            w:power(80)
            w.secretIndex = hiddenFirst and 1 or 2
            local drink, other = w:drink(11, 1), { name = "Stamina", spellId = 123 }
            returnFromLoading(w, 1, 80, drink, other)
            w.secretIndex = 2
            w:buffs(drink, other)
            w.locked, w.secretIndex = false, nil
            w:buffs(w:drink(11, 35))
            w:power(100)
            expect(w.markers)
        end)
    end

    test(route .. " successor countdown keeps the gain of the matching hidden Drink across loading", function()
        local w = pendingTextOnlyDone(route)
        w:set("bannerCountdown", true)
        w.locked = true
        w:buffs(w:drink(11, 43))
        manaAfter(w, 0.125, 60)
        w:advance(0.125)
        w:buffs(secret)
        returnFromLoading(w, 0.5, 60, w:drink(11, 43))
        expect(w.markers)
        w.locked = false
        manaAfter(w, 0.125, 62)
        local peer = markerRecipient(route)
        local relayed = relayMarkers(w, peer, w.now, 0)
        w:power(100)
        clearAurasNextFrame(w)
        relayMarkers(w, peer, w.now, relayed)
        expect(peer.warnings, "Hold the pull, Mira is eating/drinking, ready in about 14s.", done)
        expect(peer.sounds, 8959)
    end)

    for _, owed in ipairs({ false, true }) do
        for _, id in ipairs({ 11, 12 }) do
            local watcher = owed and "successor" or "first Hold"
            test(route .. " " .. watcher .. " gains mana while hidden before Drink " .. id .. " returns", function()
                local w
                if owed then
                    w = pendingTextOnlyDone(route)
                    w:set("bannerCountdown", true)
                else
                    w = new({ partyChat = false, raidChat = false }, function(world) world.group = route end)
                end
                w.locked = true
                w:buffs(w:drink(11, 60))
                manaAfter(w, 0.25, 60)
                w.secretIndex = 1
                w:event("UNIT_AURA", "player")
                manaAfter(w, 0.25, 62)
                expect(w.markers)
                w.secretIndex = nil
                w.locked = false
                returnFromLoading(w, 0.3, 62, w:drink(id, 60))
                local peer = markerRecipient(route)
                relayMarkers(w, peer, w.now, 0)
                if id == 11 then
                    expect(peer.warnings, "Hold the pull, Mira is eating/drinking, ready in about 5s.")
                    expect(peer.sounds, 8959)
                else
                    expect(peer.warnings)
                    expect(peer.sounds)
                end
            end)
        end
    end
end

local function blockedDrinkWatcher(route, owed)
    local chat = route == "PARTY" and "partyChat" or "raidChat"
    local w
    if owed then
        w = pendingTextOnlyDone(route)
        w.addonRestricted = true
    else
        w = immediate({ [chat] = false }, function(world) world.group, world.locked = route, true end)
        w:advance(8)
    end
    return w, chat
end

local function checkDrinkDelivery(w, chat, owed, admitted)
    local route = w.group
    local peer = markerRecipient(route)
    local relayed = relayMarkers(w, peer, w.now, 0)
    if admitted then
        expect(peer.warnings, peerHold)
        expect(peer.sounds, 8959)
        w:power(100)
        clearAurasNextFrame(w)
        w:advance(1)
        relayMarkers(w, peer, w.now, relayed)
        expectPeerFinish(peer)
        local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
        expect(w.markers, route .. " D3:" .. id .. ":0", route .. " F1:" .. id)
    else
        expect(w.markers)
        expect(peer.warnings)
        expect(peer.sounds)
        w:power(100)
    end
    w:set(chat, true)
    w:advance(6)
    if owed and not admitted then
        if #w.auras > 0 then
            expect(w.chat, route .. " " .. hold, route .. " " .. done)
            w:buffs()
        end
        expect(w.chat, route .. " " .. hold, route .. " " .. done)
    elseif owed then
        expect(w.chat, route .. " " .. hold)
    else
        expect(w.chat)
    end
    if not admitted then expect(w.markers) end
    assert(not w.secretAuraRead and w.blockedCalls == 0)
end

local function drinkOfSpell(w, id, spell)
    local aura = w:drink(id, 48)
    aura.spellId = spell
    return aura
end

local function reloadDrinkObservation(previous)
    local w = immediate(copySave(previous.api.HoldThePullDB), function(world)
        world.reloading, world.group, world.auras = true, previous.group, previous.auras
        world.now, world.serverNow = previous.now, previous.serverNow
        world.mana, world.health, world.locked = previous.mana, previous.health, previous.locked
        world.roster, world.api.GetNumGroupMembers = previous.roster, previous.api.GetNumGroupMembers
        world.addonRestricted = previous.addonRestricted
    end)
    for _, key in ipairs({ "markers", "chat" }) do
        for _, message in ipairs(w[key]) do table.insert(previous[key], message) end
        w[key] = previous[key]
    end
    return w
end

for _, scenario in ipairs({
    { name = "occupied Drink ID", route = "PARTY", transition = "scan" },
    { name = "ID reused at 80%", route = "RAID", transition = "copied reload", mana = 80 },
    { name = "ID reused at 25%", route = "PARTY", transition = "loading", mana = 25, waits = true },
    { name = "different occupied ID", route = "RAID", transition = "scan", otherID = true, waits = true },
    { name = "restricted occupation", route = "PARTY", transition = "copied reload", masked = true, waits = true },
    { name = "surviving Drink", route = "PARTY", transition = "loading", deadline = 48, waits = true },
    { name = "expired survivor", route = "RAID", transition = "copied reload", deadline = 4 },
}) do
    test("a mixed Hold resolves " .. scenario.name .. " on " .. scenario.transition, function()
        local route = scenario.route
        local w = immediate({ partyChat = false, raidChat = false }, function(world)
            world.group, world.health = route, 55
        end)
        local food, drink = w:food(90, 60), w:drink(83, 48)
        local second = scenario.deadline and w:drink(84, scenario.deadline) or nil
        local stamina = { auraInstanceID = scenario.otherID and 85 or 83, name = "Stamina", spellId = 1243 }
        local hidden = second or (scenario.otherID and drink) or { name = "Stamina", spellId = 1243 }
        local occupied = scenario.masked and secret or stamina
        w:buffs(food, drink, second)
        local peer = markerRecipient(route)
        local relayed = relayMarkers(w, peer, w.now, 0)
        expect(peer.warnings, peerHold)
        local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))

        w:power(80)
        w:advance(4)
        w.secretIndex = 3
        if scenario.transition == "copied reload" then
            local saved = copySave(w.api.HoldThePullDB)
            w = immediate(saved, function(world)
                world.group, world.health, world.mana, world.reloading = route, 55, 80, true
                world.now, world.serverNow = w.now, w.serverNow
                world.auras, world.secretIndex = { food, occupied, hidden }, 3
            end)
            relayed = 0
        elseif scenario.transition == "loading" then
            returnFromLoading(w, 1.5, 80, food, occupied, hidden)
        else
            w:buffs(food, occupied, hidden)
        end
        if second and second.expires <= w.now then
            w.secretIndex = 4
            w:buffs(food, occupied, second, {})
        elseif scenario.mana then
            w.secretIndex = nil
            w:power(scenario.mana)
            w:buffs(food, drinkOfSpell(w, 83, 430))
        end

        relayed = relayMarkers(w, peer, w.now, relayed)
        expect(peer.warnings, peerHold)
        w:heal(100)
        if scenario.waits then
            assert(#w.markers == relayed)
            w:power(100)
        end
        if w.secretIndex or not scenario.waits then
            assert(#w.markers == relayed)
            w.secretIndex = nil
            clearAurasNextFrame(w)
        end
        assert(#w.markers == relayed + 1 and w.markers[relayed + 1] == route .. " F1:" .. id)
        relayMarkers(w, peer, w.now, relayed)
        expectPeerFinish(peer)
    end)
end

local function checkRetiredDrinkDelivery(w, food, fresh)
    local peer = markerRecipient(w.group)
    local relayed = relayMarkers(w, peer, w.now, 0)
    if fresh or food then expect(peer.warnings, peerHold) else expect(peer.warnings) end
    w:heal(100)
    relayed = relayMarkers(w, peer, w.now, relayed)
    if fresh or food then expect(peer.warnings, peerHold)
    else expect(peer.warnings) end
    w:power(100)
    w.secretIndex = nil
    clearAurasNextFrame(w)
    relayMarkers(w, peer, w.now, relayed)
    if fresh or food then
        local id = assert(w.markers[1]:match("^" .. w.group .. " D3:(%x+):0$"))
        expect(w.markers, w.group .. " D3:" .. id .. ":0", w.group .. " F1:" .. id)
        expectPeerFinish(peer)
    else
        expect(w.markers)
        expect(peer.warnings)
        expect(peer.sounds)
    end
end

for _, scenario in ipairs({
    { name = "a fresh Drink after reload", fresh = true, reload = true },
    { name = "a fresh Drink with Food", fresh = true, food = true },
    { name = "the surviving retired Drink", reload = true },
}) do
    test("occupation of a retired ID leaves room for " .. scenario.name, function()
        local w = immediate({ partyChat = false }, function(world)
            world.locked, world.health = true, 55
        end)
        local survivor = not scenario.fresh and w:drink(84, 60) or nil
        w:buffs(w:drink(83, 60), survivor)
        w:power(100)
        expect(w.markers)
        w.secretIndex = 2
        w:buffs({ auraInstanceID = 83, spellId = 1243, name = "Stamina" }, survivor or {})
        if scenario.reload then
            w:event("PLAYER_LOGOUT")
            w = immediate(copySave(w.api.HoldThePullDB), function(world)
                world.reloading, world.mana, world.health = true, 100, 55
                world.auras, world.secretIndex = w.auras, 2
            end)
        end
        w.mana, w.locked = 25, false
        w:buffs(survivor or w:drink(83, 60), {}, scenario.food and w:food(90, 60) or nil)
        checkRetiredDrinkDelivery(w, scenario.food, scenario.fresh)
    end)
end

for _, scenario in ipairs({
    { name = "one restricted row", fresh = true },
    { name = "two restricted rows", twoRows = true, sameSpell = true },
    { name = "a single visible return", single = true },
    { name = "a truncated scan before reload", truncated = true, reload = true },
    { name = "a failed aura read", failed = true },
    { name = "one restricted index before reload", restrictedIndex = true, reload = true, fresh = true },
    { name = "two simultaneous retirements in one row", simultaneous = true, sameSpell = true, fresh = true },
}) do
    test("retired Drink capacity accounts for " .. scenario.name, function()
        local w = immediate({ partyChat = false }, function(world)
            twoPlayers(world)
            world.locked, world.health = true, 55
        end)
        local first = w:drink(81, 48)
        local second = drinkOfSpell(w, 83, scenario.sameSpell and 430 or 431)
        if not scenario.simultaneous then
            w:buffs(first)
            w:power(100)
            w.mana = 25
        end
        w:buffs(first, second)
        w:power(100)

        local rows = { { auraInstanceID = 89, spellId = 1243, name = "Stamina" }, secret }
        if scenario.twoRows then rows[3] = secret end
        if scenario.restrictedIndex then
            rows[2], w.secretIndex = {}, 2
        elseif scenario.truncated then
            for i = 3, 255 do rows[i] = { auraInstanceID = 1000 + i, spellId = 1243 } end
        end
        local read = w.api.C_UnitAuras.GetAuraDataByIndex
        if scenario.failed then
            w.api.C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
                if index == 3 then error("aura access unavailable") end
                return read(unit, index, filter)
            end
        end
        w:buffs(unpack(rows))
        assert(not w.secretAuraRead)
        w.api.C_UnitAuras.GetAuraDataByIndex, w.secretIndex = read, nil
        local returning = { first, not scenario.single and second or nil }
        if scenario.reload then
            w:event("PLAYER_LOGOUT")
            w.auras = returning
            w = reloadDrinkObservation(w)
        end
        w.mana, w.locked = 25, false
        returning[#returning + 1] = w:food(90, 48)
        w:buffs(unpack(returning))
        checkRetiredDrinkDelivery(w, true, scenario.fresh)
    end)
end

-- This save format could not distinguish which anonymous spell expired.
for _, outcome in ipairs({ "direct change", "same ID and spell", "indistinguishable save" }) do
    test("a saved Drink retirement on the first world scan, " .. outcome, function()
        local exact = outcome ~= "indistinguishable save"
        local resume = { finished = true, rearm = "clear", retiredDrinkZone = "openWorld",
            retiredDrinkOccupancyGeneration = 2, retiredDrinkOccupiedIDs = { [83] = true, [84] = true },
            retiredDrinkIDs = exact and { [81] = true, [83] = true } or {} }
        if exact then
            resume.retiredDrinkObservedSpells = { [81] = 430, [83] = 431 }
        else
            resume.retiredDrinkSlots = { size = 2, limit = 1, spells = { [0] = 2 }, ages = { [0] = { 1, 2 } },
                expired = { count = 1, ids = { [83] = true } } }
        end
        local w = immediate({ partyChat = false, resumeBreak = resume }, function(world)
            world.reloading, world.health = true, 55
            local spell = outcome == "direct change" and 432 or 431
            world.auras = { drinkOfSpell(world, exact and 83 or 84, spell),
                exact and world:drink(81, 48) or secret, world:food(90, 48) }
        end)
        checkRetiredDrinkDelivery(w, true, outcome == "direct change")
    end)
end

-- The older format saved ID 82 before it could be matched to either spell.
local function unboundRetirementSave()
    return { partyChat = false, resumeBreak = {
        finished = true, rearm = "clear", retiredDrinkZone = "openWorld", retiredDrinkIDs = { [82] = true },
        retiredDrinkSlots = { size = 2, limit = 2, spells = { [430] = 1, [431] = 1 }, byID = {} },
    } }
end

for _, outcome in ipairs({ "only a possible survivor", "an original ID", "two replacements", "known expiry" }) do
    test("an older unbound retirement resolves " .. outcome, function()
        local single = outcome == "only a possible survivor"
        local w = immediate(unboundRetirementSave(), function(world)
            world.reloading, world.now, world.serverNow = true, 1, 1000001
            world.auras = { world:drink(81, 48), not single and secret or nil }
        end)
        expect(w.markers)
        w:event("UNIT_AURA", "player")
        w:event("PLAYER_LOGOUT")
        w = reloadDrinkObservation(w)
        expect(w.markers)
        local hasOriginal = outcome == "an original ID"
        local second = drinkOfSpell(w, hasOriginal and 82 or 83, 431)
        if single then
            w:buffs(w.auras[1])
        elseif outcome == "known expiry" then
            local expired = drinkOfSpell(w, 82, 431)
            expired.expires = w.now
            w:buffs(w.auras[1], second, expired)
        else
            w:buffs(w.auras[1], second)
        end
        local fresh = outcome == "two replacements" or outcome == "known expiry"
        checkRetiredDrinkDelivery(w, false, fresh)
    end)
end

test("a fresh Drink beside an unbound retirement stays eligible when chat unlocks", function()
    local w = immediate(unboundRetirementSave(), function(world)
        world.reloading, world.locked, world.now, world.serverNow = true, true, 1, 1000001
        world.auras = { world:drink(81, 48), drinkOfSpell(world, 83, 431) }
    end)
    expect(w.markers)
    w:power(80)
    w.locked = false
    w:event("UNIT_AURA", "player")
    local peer = markerRecipient("PARTY")
    local relayed = relayMarkers(w, peer, w.now, 0)
    expect(peer.warnings, peerHold)
    local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
    w = reloadDrinkObservation(w)
    expect(w.markers, "PARTY D3:" .. id .. ":0")
    w:power(100)
    clearAurasNextFrame(w)
    relayMarkers(w, peer, w.now, relayed)
    expectPeerFinish(peer)
    expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
end)

-- Both spells qualified, but the save could not identify which one owned the instance ID.
for _, scenario in ipairs({
    { spell = 430, zero = true },
    { spell = 431 },
    { spell = 431, zero = true },
    { spell = 432 },
}) do
    local expiry = scenario.zero and " after the known 431 expires" or " with the known ID absent"
    test("an older Hold resolves spell " .. scenario.spell .. expiry, function()
        local id = "0d7168a00000001"
        local peer = markerRecipient("PARTY")
        peer:receive("D3:" .. id .. ":0", "Mira", "PARTY")
        local w = immediate({ partyChat = false, resumeBreak = {
            route = "PARTY", marker = id, zone = "openWorld", finished = false,
            kinds = { drink = true }, qualifiedDrinkIDs = {},
            qualifiedDrinkSlots = {
                size = 2, spells = { [430] = 1, [431] = 1 }, byID = {},
                revealed = { ids = { [82] = true }, count = 1 },
            },
        } }, function(world)
            world.reloading, world.mana, world.now, world.serverNow = true, 80, 1, 1000001
            world.auras = { drinkOfSpell(world, 81, scenario.spell) }
            if scenario.zero then
                world.auras[2] = drinkOfSpell(world, 82, 431)
                world.auras[2].expires = world.now
            end
        end)
        local relayed = relayMarkers(w, peer, w.now, 0)
        expect(peer.warnings, peerHold)
        w:event("PLAYER_LOGOUT")
        w = reloadDrinkObservation(w)
        w:power(100)
        clearAurasNextFrame(w)
        relayMarkers(w, peer, w.now, relayed)
        expect(w.markers, "PARTY F1:" .. id)
        expectPeerFinish(peer)
    end)
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, case in ipairs({
        { name = " keeps an observed zero across a second reload before the zone is readable", zoneHidden = true },
        { name = " resolves the held Drink on copied UI reload: expired" },
        { name = " resolves the held Drink on copied UI reload: absent", absent = true },
        { name = " resolves the held Drink on copied UI reload: separately qualified", overlap = true },
        { name = " resolves the held Drink on copied UI reload: fresh at 25", lowMana = true },
        { name = " resolves the held Drink on copied UI reload: partial reload", hiddenSlot = true },
    }) do
        test(route .. case.name, function()
            local w = markerOnly(route)
            local first, second = w:drink(81, 8), w:drink(82, 48)
            w:buffs(first, case.overlap and second or nil)
            local peer = markerRecipient(route)
            relayMarkers(w, peer, w.now, 0)
            if not case.zoneHidden then expect(peer.warnings, peerHold) end
            local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
            if not case.zoneHidden then w:power(80) end
            w = immediate(copySave(w.api.HoldThePullDB), function(world)
                world.group, world.reloading, world.now, world.serverNow = route, true, 8, 1000008
                world.mana = case.lowMana and 25 or 80
                world.auras = case.absent and { second } or { first, second }
                if case.hiddenSlot then world.secretIndex = 2 end
                if case.zoneHidden then world.zone = secret end
            end)
            local relayed
            if not case.zoneHidden then relayed = relayMarkers(w, peer, w.now, 0) end
            expect(w.markers)
            if not case.zoneHidden then
                expect(peer.warnings, peerHold)
                if case.overlap or case.lowMana then assert(w.api.HoldThePullDB.resumeBreak.qualifiedDrinkIDs[82]) end
                w:advance(3)
                assert(#w.markers == relayed)
            end
            local reloadAt = case.zoneHidden and 9 or 11
            w = immediate(copySave(w.api.HoldThePullDB), function(world)
                world.group, world.reloading, world.now, world.serverNow = route, true, reloadAt, 1000000 + reloadAt
                world.mana, world.auras = 80, { second }
            end)
            expect(w.markers)
            w:power(100)
            clearAurasNextFrame(w)
            if not case.zoneHidden then relayMarkers(w, peer, w.now, 0) end
            expect(w.markers, route .. " F1:" .. id)
            if case.zoneHidden then relayMarkers(w, peer, w.now, 0) end
            expectPeerFinish(peer)
        end)
    end

    for _, owed in ipairs({ false, true }) do
        local watcher = route .. (owed and " successor" or " ordinary watcher")
        for _, present in ipairs({ false, true }) do
            local outcome = present and "a surviving qualified ID" or "a cleared aura list"
            test(watcher .. " rechecks " .. outcome .. " on a mana event", function()
                local w, chat = blockedDrinkWatcher(route, owed)
                local first, second = w:drink(81, 48), w:drink(82, 18)
                w:buffs(first)
                w:power(80)
                w.secretIndex = 1
                w:buffs(first, second)
                w:advance(17.99 - w.now)
                w.locked, w.addonRestricted, w.secretIndex = false, nil, nil
                w.auras = present and { second } or {}
                w:power(present and 25 or 80)
                assert(#w.markers == (present and 1 or 0), "wrong Hold on the mana event")
                w:event("UNIT_AURA", "player")
                checkDrinkDelivery(w, chat, owed, present)
            end)
        end

        for _, scenario in ipairs({
            { name = "an unqualified longer Drink", long = true, seconds = 3 },
            { name = "a hidden unqualified longer Drink", long = true, hidden = true, seconds = 3 },
            { name = "a visible qualified longer Drink", long = true, qualified = true,
                continues = true, seconds = 14 },
            { name = "a hidden qualified longer Drink", long = true, hidden = true, qualified = true,
                continues = true, seconds = 0 },
            { name = "a removed qualified longer Drink", long = true, removed = true, qualified = true, seconds = 3 },
            { name = "a hidden qualified shorter Drink", hidden = true, qualified = true, continues = true,
                seconds = 14 },
        }) do
            test(watcher .. " estimates with " .. scenario.name, function()
                local w = blockedDrinkWatcher(route, owed)
                w:set("bannerCountdown", true)
                local first = w:drink(81, scenario.long and 12 or 48)
                local second = w:drink(82, scenario.long and 48 or 12)
                w:buffs(first, scenario.qualified and second or nil)
                manaAfter(w, 0.125, 60)
                w:buffs(first, second)
                w:advance(0.375)
                w.secretIndex = scenario.hidden and 2 or nil
                w:buffs(first, not scenario.removed and second or nil)
                w.locked, w.addonRestricted = false, nil
                manaAfter(w, 0.375, 62)

                local seconds = scenario.seconds
                local warning = seconds == 0 and peerHold
                    or ("Hold the pull, Mira is eating/drinking, ready in about %ds."):format(seconds)
                local peer = markerRecipient(route)
                local relayed = relayMarkers(w, peer, w.now, 0)
                expect(peer.warnings, warning)
                local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):" .. seconds .. "$"))
                w:advance(11.99 - w.now)
                expect(w.markers, route .. " D3:" .. id .. ":" .. seconds)
                w.secretIndex = nil
                w:advance(12 - w.now)
                if scenario.removed then
                    expect(w.markers, route .. " D3:" .. id .. ":" .. seconds, route .. " F1:" .. id)
                    w:buffs()
                else
                    w:buffs(scenario.long and second or first)
                    expect(w.markers, route .. " D3:" .. id .. ":" .. seconds)
                end
                if scenario.continues then
                    w:advance(17)
                    expect(w.markers, route .. " D3:" .. id .. ":" .. seconds)
                    w:power(100)
                else
                    w:advance(1)
                end
                if not scenario.continues and not scenario.removed then
                    expect(w.markers, route .. " D3:" .. id .. ":" .. seconds)
                    w:buffs()
                    w:advance(1)
                end
                relayMarkers(w, peer, w.now, relayed)
                expect(peer.warnings, warning, done)
                expect(peer.sounds, 8959)
                expect(w.markers, route .. " D3:" .. id .. ":" .. seconds, route .. " F1:" .. id)
            end)
        end
    end
end

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, owed in ipairs({ false, true }) do
        local watcher = route .. (owed and " behind an owed Done" or " before the first Hold")
        for _, outcome in ipairs({ "expired ID at 80", "fresh admission at 25", "other qualified ID" }) do
            test(watcher .. " observes an expired Drink during a partial scan: " .. outcome, function()
                local w, chat = blockedDrinkWatcher(route, owed)
                local drink, other = w:drink(81), w:drink(82, 48)
                if outcome == "other qualified ID" then w:buffs(drink, other) else w:buffs(drink) end
                w:power(80)
                w:advance(12 - w.now)
                drink.expires, w.secretIndex = 12, 2
                w:buffs(drink, outcome == "other qualified ID" and other or { name = "Stamina" })
                w:advance(13 - w.now)
                w.secretIndex, w.locked, w.addonRestricted = nil, false, nil
                if outcome == "fresh admission at 25" then w.mana = 25 end
                w:buffs(outcome == "other qualified ID" and other or w:drink(81, 48))
                checkDrinkDelivery(w, chat, owed, outcome == "other qualified ID" or w.mana == 25)
            end)
        end

        test(watcher .. " retires Drink at full mana while Food is present", function()
            local w, chat = blockedDrinkWatcher(route, owed)
            w.health = 100
            local drink = w:drink(81, 18)
            w:buffs(drink)
            w:buffs(drink, w:food(83, 48))
            w:power(100)
            w:power(80)
            w.secretIndex = 1
            w:buffs(drink)
            w:advance(13 - w.now)
            w.locked, w.addonRestricted, w.secretIndex = false, nil, nil
            w:buffs(drink)
            checkDrinkDelivery(w, chat, owed, false)
        end)

        for _, time in ipairs({ 17.99, 18, 18.01 }) do
            test(watcher .. " reveals Drink 81 at " .. time .. " after observing a later Drink", function()
                local w, chat = blockedDrinkWatcher(route, owed)
                local drink = w:drink(81, 18)
                w:buffs(drink)
                w:power(80)
                w:buffs(drink, w:drink(82, 48))
                w.secretIndex = 1
                w:buffs(drink)
                w:advance(time - w.now)
                w.locked, w.addonRestricted, w.secretIndex = false, nil, nil
                w:buffs(w:drink(81, 60))
                checkDrinkDelivery(w, chat, owed, time < 18)
            end)
        end
    end

    for _, resolution in ipairs({ "full mana", "confirmed absence" }) do
        test(route .. " mixed Hold keeps a restricted index until " .. resolution, function()
            local w = new({ partyChat = false, raidChat = false }, function(world)
                world.group, world.health = route, 100
            end)
            local drink, food = w:drink(81, 40), w:food(82, 40)
            w:buffs(drink, food)
            manaAfter(w, 0.2, 80)
            w.secretIndex = 1
            w:buffs(drink, food)
            w:advance(2.5)
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            expect(peer.warnings, peerHold)
            expect(peer.sounds, 8959)
            if resolution == "full mana" then
                w:power(100)
            else
                w.secretIndex = nil
                w:buffs(food)
            end
            w:event("UNIT_AURA", "player")
            assert(#w.markers == relayed)
            w.secretIndex = nil
            clearAurasNextFrame(w)
            relayMarkers(w, peer, w.now, relayed)
            expectPeerFinish(peer)
            local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
            expect(w.markers, route .. " D3:" .. id .. ":0", route .. " F1:" .. id)
            assert(not w.secretAuraRead)
        end)
    end
end

for _, owed in ipairs({ false, true }) do
    local watcher = owed and "successor" or "ordinary watcher"
    test(watcher .. " discards expired Drink evidence before Food starts its own Hold", function()
        local w = blockedDrinkWatcher("PARTY", owed)
        w.health = 100
        w:buffs(w:drink(81, 18))
        w:power(80)
        w.secretIndex = 1
        w:event("UNIT_AURA", "player")
        w:advance(18 - w.now)
        w.secretIndex, w.locked, w.addonRestricted = nil, false, nil
        w:buffs(w:drink(81, 60), w:food(82, 60))
        local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
        expect(w.markers, "PARTY D3:" .. id .. ":0")
        clearAurasNextFrame(w)
        expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
    end)

    for _, observation in ipairs({ "refresh before expiry", "no duration",
        "shorter duration", "longer admitted Drink hidden" }) do
        test(watcher .. " respects each Drink deadline with " .. observation, function()
            local w, chat = blockedDrinkWatcher("PARTY", owed)
            local drink = w:drink(81, 18)
            if observation == "no duration" then drink.expires = nil end
            if observation == "longer admitted Drink hidden" then
                drink.expires = 30
                w:buffs(drink, w:drink(82, 16))
            else
                w:buffs(drink)
            end
            w:power(80)
            w:advance(14 - w.now)
            if observation == "refresh before expiry" then drink.expires = 30 end
            if observation == "shorter duration" then drink.expires = 16 end
            if observation == "longer admitted Drink hidden" then w.secretIndex = 1 end
            w:buffs(drink, w:drink(82, 16))
            w.secretIndex = 1
            w:buffs(drink)
            local reveal = observation == "shorter duration" and 16 or 20
            w:advance(reveal - w.now)
            w.secretIndex, w.locked, w.addonRestricted = nil, false, nil
            w:buffs(w:drink(81, 60))
            checkDrinkDelivery(w, chat, owed, observation == "refresh before expiry"
                or observation == "no duration" or observation == "longer admitted Drink hidden")
        end)
    end
end

test("a mana event cannot start a first Hold from an expired cached Drink", function()
    local w = immediate(nil, function(world) world.locked = true end)
    w:buffs(w:drink(81, 10))
    w:advance(10)
    w.auras, w.locked = {}, false
    w:power(25)
    expectQuiet(w)
    w:buffs(w:drink(81, 40))
    expect(w.chat, partyHold)
end)

for _, owed in ipairs({ false, true }) do
    local watcher = owed and "a successor" or "a first Hold"
    for _, at in ipairs({ 17.99, 18 }) do
        test(watcher .. " rechecks a cleared Drink at low mana at " .. at, function()
            local w, chat = blockedDrinkWatcher("PARTY", owed)
            w:buffs(w:drink(81, 18))
            w:power(80)
            w:advance(at - w.now)
            w.auras, w.locked, w.addonRestricted = {}, false, nil
            w:power(25)
            checkDrinkDelivery(w, chat, owed, false)
        end)
    end
end

local function namedHome(w)
    twoPlayers(w)
    w.api.GetNumGroupMembers = function() return w.group and 2 or 0 end
    w.api.LE_PARTY_CATEGORY_HOME = 1
    w.api.IsInGroup = function(category) return not (category == 2 or w.group == nil) end
    w.api.IsInRaid = function(category) return (category == 1 or category == nil) and w.group == "RAID" end
end

local function moveHome(w, channel, leaving, joining, solo)
    if solo then w.group = nil end
    w:event("GROUP_LEFT", 1, leaving)
    if solo then w:event("GROUP_ROSTER_UPDATE") end
    w.group = channel
    w:event("GROUP_JOINED", 1, joining)
end

local function joinBeforeLeave(w, leaving, joining, delayedEvent)
    w:event("GROUP_JOINED", 1, joining)
    w:event("GROUP_LEFT", 1, leaving)
    w:event(delayedEvent or "GROUP_JOINED", 1, leaving)
end

dofile("tests/sender-home.lua")(test, property, client, immediate, namedHome)

test("a text-only Done survives reload in another party and waits for its original party", function()
    local w = immediate({ sendBanner = false }, namedHome)
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink())
    expect(w.chat, partyHold)
    w.locked = true
    w:power(100)
    clearAurasNextFrame(w)
    moveHome(w, "PARTY", "Party-A", "Party-B")
    w:event("PLAYER_LOGOUT")

    w = immediate(copySave(w.api.HoldThePullDB), function(world)
        namedHome(world)
        world.mana = w.mana
        world.reloading, world.serverNow = true, w.serverNow
    end)
    w:event("GROUP_JOINED", 1, "Party-B")
    w:advance(10)
    expect(w.chat)
    moveHome(w, "PARTY", "Party-B", "Party-A")
    expect(w.chat, partyDone)
    w:advance(20)
    expect(w.chat, partyDone)
    expect(w.markers)
end)

for _, channel in ipairs({ "PARTY", "RAID" }) do
    for _, native in ipairs(channel == "RAID" and { false, true } or { false }) do
        local route = native and "RAID_WARNING" or channel
        test(route .. " defers old Done past a late formation until the named home returns", function()
            local w = immediate({ partyChat = not native, raidChat = not native, raidWarning = native,
                sendBanner = false }, function(world)
                world.group, world.leader = channel, native
                namedHome(world)
            end)
            w:event("GROUP_FORMED", 1, "Party-A")
            w:buffs(w:drink(1, 30))
            expect(w.chat, route .. " " .. hold)
            w.locked = true
            w:power(100)
            clearAurasNextFrame(w)
            w:advance(7.75)
            joinBeforeLeave(w, "Party-A", "Party-B", "GROUP_FORMED")

            w:advance(4.75)
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat, route .. " " .. hold)

            w:advance(2.5)
            w.locked = true
            moveHome(w, channel, "Party-B", "Party-A")
            w:event("GROUP_FORMED", 1, "Party-B")
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat, route .. " " .. hold, route .. " " .. done)
            w:advance(25)
            expect(w.chat, route .. " " .. hold, route .. " " .. done)
            expect(w.markers)
            assert(w.blockedCalls == 0)
        end)
    end

    test(channel .. " ignores obsolete home hints while away and after a confirmed solo return", function()
        local w = immediate({ partyChat = false, raidChat = false }, function(world)
            world.group = channel
            namedHome(world)
        end)
        local peer = markerRecipient(channel)
        namedHome(peer)
        peer:event("GROUP_JOINED", 1, "Party-A")
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(1, 30))
        local first = assert(w.markers[1])
        local id = assert(first:match(" D3:(%x+):0$"))
        local relayed = relayMarkers(w, peer, 0, 0)

        w:advance(0.25)
        w.addonRestricted = true
        moveHome(w, channel, "Party-A", "Party-B", true)
        w:buffs()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:event("GROUP_JOINED", secret, "Party-A")
        w.addonRestricted = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(7.5)
        expect(w.markers, first)
        expect(w.chat)

        w.addonRestricted = true
        moveHome(w, channel, "Party-B", "Party-A", true)
        w:event("GROUP_FORMED", 1, "Party-B")
        w:event("GROUP_LEFT", secret, "Party-B")
        w.addonRestricted = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        relayMarkers(w, peer, 7.75, relayed)
        peer:receive("F1:" .. id, "Mira", channel)
        expect(w.markers, first, channel .. " F1:" .. id)
        expect(w.chat)
        expectPeerFinish(peer)
        assert(w.blockedCalls == 0)
    end)

    test(channel .. " checks the original home when addon messaging becomes available", function()
        local w = immediate({ partyChat = false, raidChat = false }, function(world)
            world.group = channel
            namedHome(world)
        end)
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink())
        local first = assert(w.markers[1])
        local id = assert(first:match(" D3:(%x+):0$"))
        w.addonRestricted = true
        w:power(100)
        clearAurasNextFrame(w)
        w:advance(8)
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:event("GROUP_JOINED", 1, secret)
        w:event("GROUP_LEFT", secret, "Party-B")
        w:event("GROUP_JOINED", 2, "Instance-I")
        w.addonRestricted = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.markers, first, channel .. " F1:" .. id)
        expect(w.chat)
        assert(w.blockedCalls == 0)
    end)

    for _, restricted in ipairs({ "home category", "home route" }) do
        test(channel .. " keeps A's Done when B has a restricted " .. restricted, function()
            local routeHidden = false
            local w = immediate({ partyChat = false, raidChat = false }, function(world)
                world.group = channel
                namedHome(world)
                local grouped = world.api.IsInGroup
                world.api.IsInGroup = function(category)
                    if category == 1 and routeHidden then return secret end
                    return grouped(category)
                end
            end)
            w:event("GROUP_FORMED", 1, "Party-A")
            w:buffs(w:drink(1, 30))
            local first = assert(w.markers[1])
            local id = assert(first:match(" D3:(%x+):0$"))
            w.addonRestricted = true
            w:power(100)
            clearAurasNextFrame(w)
            w:advance(8)
            w.group = nil
            w:event("GROUP_LEFT", 1, "Party-A")
            w:event("GROUP_ROSTER_UPDATE")

            w.group = channel
            routeHidden = restricted == "home route"
            local category = restricted == "home category" and secret or 1
            w:event("GROUP_JOINED", category, routeHidden and secret or "Party-B")
            w.addonRestricted = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.markers, first)

            w:power(25)
            w:buffs(w:drink(2, 30))
            if routeHidden then
                expect(w.markers, first)
            else
                local nextHold = assert(w.markers[2])
                local nextID = assert(nextHold:match(" D3:(%x+):0$"))
                assert(nextID ~= id and #nextID < 32)
                w:nextFrame()
                w:power(100)
                expect(w.markers, first, nextHold, channel .. " F1:" .. nextID)
            end
            w:buffs()
            local count = #w.markers
            w:advance(4)
            routeHidden = false
            moveHome(w, channel, "Party-B", "Party-A")
            w:event("GROUP_ROSTER_UPDATE")
            assert(#w.markers == count + 1)
            assert(w.markers[count + 1] == channel .. " F1:" .. id)
            expect(w.chat)
            assert(w.blockedCalls == 0)
        end)
    end

    test(channel .. " waits for the original route when the named home returns after reload", function()
        local function configure(world)
            world.group = channel
            namedHome(world)
        end
        local w = immediate({ partyChat = false, raidChat = false }, configure)
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(1, 30))
        local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
        w.addonRestricted = true
        w:power(100)
        clearAurasNextFrame(w)
        moveHome(w, channel, "Party-A", "Party-B")
        w:event("PLAYER_LOGOUT")
        w = immediate(copySave(w.api.HoldThePullDB), function(world)
            configure(world)
            world.mana = w.mana
            world.reloading, world.serverNow = true, w.serverNow
        end)
        w:event("GROUP_JOINED", 1, "Party-B")
        w:advance(8)
        expect(w.markers)
        local opposite = channel == "PARTY" and "RAID" or "PARTY"
        moveHome(w, opposite, "Party-B", "Party-A")
        expect(w.markers)
        w.group = channel
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.markers, channel .. " F1:" .. id)
        expect(w.chat)
        assert(w.blockedCalls == 0)
    end)
end

test("queued native Done waits for its home and the addon's lead-or-assist check", function()
    local w = immediate({ raidChat = false, raidWarning = true }, function(world)
        world.group, world.leader, world.prefixResult = "RAID", true, 2
        namedHome(world)
    end)
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(1, 30))
    w:nextFrame()
    w.locked = true
    w:power(100)
    w:buffs()
    moveHome(w, "RAID", "Party-A", "Party-B")
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(1)
    expect(w.chat, "RAID_WARNING " .. hold)
    w.leader = false
    moveHome(w, "RAID", "Party-B", "Party-A")
    w:advance(1)
    expect(w.chat, "RAID_WARNING " .. hold)
    w.assist = true
    w:event("GROUP_ROSTER_UPDATE")
    w:advance(1)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.markers)
    assert(w.blockedCalls == 0)
end)

test("enabling ordinary raid chat delivers Done after the leader is demoted", function()
    local w = immediate({ raidChat = false, raidWarning = true }, function(world)
        twoPlayers(world)
        world.group, world.leader = "RAID", true
    end)
    w:buffs(w:drink())
    w:nextFrame()
    w.leader = false
    w:power(100)
    w:buffs()
    expect(w.chat, "RAID_WARNING " .. hold)
    w:set("raidChat", true)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID " .. done)
    w.assist = true
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, "RAID_WARNING " .. hold, "RAID " .. done)
end)

test("a health gain after Food expires cannot announce a first Hold", function()
    local w = new()
    w.locked = true
    w:buffs(w:food(21, 1))
    w:advance(1.01)
    w.locked = false
    w:heal(82)
    expectQuiet(w)
end)

test("Food refreshed past its original expiry can supply a timely estimate", function()
    for _, secondAt in ipairs({ 0.875, 1.125 }) do
        local w = new()
        w.locked = true
        local food = w:food(21, 0.375)
        w:buffs(food)
        food.expires = 10
        healthAfter(w, 0.5, 82)
        expectQuiet(w)
        w.locked = false
        healthAfter(w, secondAt - w.now, 84)
        local expected = secondAt < 1 and partyHold .. " (ready in about 3s)" or partyHold
        local seconds = secondAt < 1 and 3 or 0
        expect(w.chat, expected)
        expect(w.chatTimes, secondAt)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:" .. seconds .. "$"))
    end
end)

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, scenario in ipairs({
        { name = "distinct high-mana Drink", seconds = 3 },
        { name = "two qualified Drinks", seconds = 8 },
        { name = "qualified Drink refresh", seconds = 6 },
        { name = "mixed Food and Drink", seconds = 7 },
    }) do
        test(route .. " times only qualifying auras with " .. scenario.name, function()
            local w = new({ partyChat = false, raidChat = false }, function(world) world.group = route end)
            w.locked = true
            local first, second, food = w:drink(81, 4), w:drink(82, 40), w:food(83, 8)
            local mixed = scenario.name == "mixed Food and Drink"
            if scenario.name == "two qualified Drinks" then
                second.expires = 9
                w:buffs(first, second)
            elseif mixed then
                w:buffs(first, food)
                healthAfter(w, 0.125, 85)
            else
                w:buffs(first)
            end
            manaAfter(w, 0.25 - w.now, 60)
            w:advance(0.5)
            if scenario.name == "qualified Drink refresh" then first.expires = 7 end
            if mixed then
                w:buffs(first, second, food)
                w:heal(86)
            else
                w:buffs(first, second)
            end
            w.locked = false
            manaAfter(w, 0.125, 62)
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            local warning = "Hold the pull, Mira is eating/drinking, ready in about " .. scenario.seconds .. "s."
            expect(peer.warnings, warning)
            expect(peer.sounds, 8959)
            if scenario.name == "distinct high-mana Drink" then
                w:advance(4 - w.now)
                w:buffs(second)
                relayed = relayMarkers(w, peer, w.now, relayed)
                expect(peer.warnings, warning)
                w:advance(1)
                assert(#w.markers == relayed)
                w:buffs()
                w:advance(1)
                relayMarkers(w, peer, w.now, relayed)
                expect(peer.warnings, warning, done)
                expect(peer.sounds, 8959)
            end
        end)
    end
end

test("a raw expiration field alone provides no estimate", function()
    local w = new()
    local drink = w:drink(1)
    drink.expirationTime = 60
    w:buffs(drink)
    expect(w.chat, partyHold)
    assert(w.markers[1]:match("^PARTY D3:%x+:0$"))
end)

test("Time to Full uses the drink's unrounded projection before adding a chat estimate", function()
    for _, bannerCountdown in ipairs({ false, true }) do
        for _, case in ipairs({
            { mana = 50, expires = 7 },
            { mana = 50, expires = 7.125, chatSeconds = 6 },
            { mana = 46, expires = 7.625, chatSeconds = 7 },
        }) do
            local w = new({ bannerCountdown = bannerCountdown }, function(world) world.mana = case.mana - 10 end)
            w.locked = true
            w:buffs(w:drink(1, case.expires))
            manaAfter(w, 0.25, case.mana - 5)
            expectQuiet(w)
            expect(w.warnings)
            w.locked = false
            manaAfter(w, 0.625, case.mana)
            local suffix = case.chatSeconds and (" (ready in about %ds)"):format(case.chatSeconds) or ""
            expect(w.chat, partyHold .. suffix)
            expect(w.chatTimes, 0.875)
            local bannerSeconds = bannerCountdown and 6 or 0
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:" .. bannerSeconds .. "$"))
            local warning = bannerCountdown and "Hold the pull, Mira is eating/drinking, ready in about 6s."
                or "Hold the pull, Mira is eating/drinking."
            expect(w.warnings, warning)
        end
    end
end)

test("Time to Full requires both resources to reach full on a mixed meal", function()
    for _, limited in ipairs({ "drink", "food", "neither", "already full" }) do
        local w = new(nil, function(world) world.mana = 40 end)
        w.locked = true
        local drink = w:drink(1, limited == "drink" and 7 or 20)
        local food = w:food(2, (limited == "food" or limited == "already full") and 1.875 or 20)
        w:buffs(drink, food)
        healthAfter(w, 0.125, 85)
        manaAfter(w, 0.125, 45)
        healthAfter(w, 0.5, limited == "already full" and 100 or 90)
        expectQuiet(w)
        w.locked = false
        manaAfter(w, 0.125, 50)
        local reachesFull = limited == "neither" or limited == "already full"
        expect(w.chat, partyHold .. (reachesFull and " (ready in about 6s)" or ""))
        expect(w.chatTimes, 0.875)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:6$"))
    end
end)

for _, case in ipairs({
    { name = "party text", settings = { sendBanner = false } },
    { name = "instance text", group = "INSTANCE_CHAT" },
    { name = "raid text", group = "RAID", settings = { sendBanner = false } },
    { name = "native warning", group = "RAID", settings = { raidWarning = true } },
    { name = "party text with a restricted banner",
        configure = function(w) w.addonRestricted = true end },
    { name = "party text without addon messaging",
        configure = function(w) w.api.C_ChatInfo.SendAddonMessage = nil end },
    { name = "party text without addon send results",
        configure = function(w) w.api.Enum.SendAddonMessageResult = nil end },
    { name = "party text with no room for an ETA", defaultTiming = true,
        settings = { sendBanner = false, message = "Hold the pull, " .. string.rep("x", 240) } },
}) do
    property("MEAL-SHORT a short drink announces Hold and Done through " .. case.name, function(draw)
        local group, settings = case.group or "PARTY", case.settings or {}
        if not case.defaultTiming then settings.chatTime = false end
        local w = new(settings, function(world)
            world.group, world.leader = group, true
            if case.configure then case.configure(world) end
        end)
        local startRoute = settings.raidWarning and "RAID_WARNING" or group
        local first = startRoute .. " " .. (settings.message or hold)
        w:buffs(w:drink(draw(100000), 15 + draw(50)))
        expect(w.chat, first)
        w:advance(draw(30) / 16)
        w:buffs()
        w:advance(3)
        expect(w.chat, first, group .. " " .. done)
        expect(w.markers)
        assert(w.blockedCalls == 0)
    end)
end

property("MEAL-SHORT a short drink sends paired banners when only disabled chat requests an ETA", function(draw)
    local w = new({ partyChat = false, bannerCountdown = false })
    local peer = markerRecipient("PARTY")
    w:buffs(w:drink(draw(100000), 15 + draw(50)))
    local count = relayMarkers(w, peer, w.now, 0)
    expect(peer.warnings, peerHold)
    w:advance(draw(30) / 16)
    w:buffs()
    w:advance(3)
    relayMarkers(w, peer, w.now, count)
    expect(peer.warnings, peerHold, done)
    expect(w.chat)
    assert(#w.markers == 2)
end)

for _, case in ipairs({
    { name = "raid text", group = "RAID", prefix = "RAID" },
    { name = "instance text", group = "INSTANCE_CHAT", prefix = "INSTANCE_CHAT" },
    { name = "native warning", group = "RAID", prefix = "RAID_WARNING" },
}) do
    test(case.name .. " uses gains only when already available at the first eligible event", function()
        for _, locked in ipairs({ false, true }) do
            local w = new({ raidWarning = case.prefix == "RAID_WARNING", raidChat = case.prefix == "RAID",
                sendBanner = false, bannerCountdown = false },
                function(world) world.group, world.leader = case.group, true end)
            w.locked = locked
            w:buffs(w:drink(1, 60))
            local message = case.prefix .. " " .. hold
            if locked then expectQuiet(w) else expect(w.chat, message) end
            manaAfter(w, 0.25, 30)
            w.locked = false
            manaAfter(w, 0.625, 35)
            expect(w.chat, message .. (locked and " (ready in about 8s)" or ""))
            expect(w.chatTimes, locked and 0.875 or 0)
            expect(w.markers)
        end
    end)
end

test("a banner-only drink keeps gains within the deadline when its route opens late", function()
    for _, secondAt in ipairs({ 1, 1.125 }) do
        local w = new({ partyChat = false, chatTime = false, showBanners = false }, function(world)
            world.addonRestricted = true
        end)
        w:buffs(w:drink(1, 60))
        manaAfter(w, 0.5, 30)
        manaAfter(w, secondAt - w.now, 35)
        w:advance(1.25 - w.now)
        expectQuiet(w)
        w.addonRestricted = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        local peer = markerRecipient("PARTY")
        local count = relayMarkers(w, peer, w.now, 0)
        local warning = secondAt == 1 and "Hold the pull, Mira is eating/drinking, ready in about 7s." or peerHold
        expect(peer.warnings, warning)
        clearAurasNextFrame(w)
        relayMarkers(w, peer, w.now, count)
        expect(peer.warnings, warning, done)
        expect(w.chat)
        assert(w.blockedCalls == 0)
    end
end)

test("a raid member's fallback banner uses its own ETA", function()
    local w = new({ raidWarning = true, raidChat = false, chatTime = false }, function(world)
        world.group = "RAID"
    end)
    w.locked = true
    w:buffs(w:drink(1, 60))
    manaAfter(w, 0.25, 30)
    expect(w.markers)
    w.locked = false
    manaAfter(w, 0.5, 35)
    local id = assert(w.markers[1]:match("^RAID D3:(%x+):7$"))
    clearAurasNextFrame(w)
    expect(w.markers, "RAID D3:" .. id .. ":7", "RAID F1:" .. id)
    expect(w.chat)
end)

test("promotion allows a native Hold when chat unlocks", function()
    local w = new({ raidWarning = true, raidChat = false, chatTime = false }, function(world)
        world.group = "RAID"
    end)
    w.locked = true
    local drink = w:drink(1, 60)
    w:buffs(drink)
    expect(w.chat)
    expect(w.markers)
    w:advance(0.25)
    w.assist = true
    w.locked = false
    w:event("GROUP_ROSTER_UPDATE")
    w:buffs(drink)
    expect(w.chat, "RAID_WARNING " .. hold)
    w:nextFrame()
    w:buffs()
    w:advance(1)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.markers)
end)

for _, route in ipairs({ "PARTY", "RAID" }) do
    for _, copied in ipairs({ false, true }) do
        test(("%s pending Drink ID is occupied, copied reload %s"):format(route, tostring(copied)), function()
            local w = immediate({ partyChat = false, raidChat = false }, function(world)
                world.group, world.locked, world.health = route, true, 100
            end)
            local drink, food = drinkOfSpell(w, 83, 430), w:food(90, 60)
            w:buffs(drink)
            manaAfter(w, 0.5, 35)
            manaAfter(w, 0.5, 80)
            w:buffs(secret)
            w.secretIndex, w.locked = 1, false
            returnFromLoading(w, 1, 80, drink, food)
            local id = assert(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
            local peer = markerRecipient(route)
            local relayed = relayMarkers(w, peer, w.now, 0)
            expect(peer.warnings, peerHold)
            assert(w.api.HoldThePullDB.resumeBreak.pendingDrinkIDs[83])
            local occupied = { auraInstanceID = 83, name = "Stamina", spellId = 1243 }
            if copied then
                local saved = copySave(w.api.HoldThePullDB)
                w = immediate(saved, function(world)
                    world.group, world.reloading, world.mana, world.health = route, true, 80, 100
                    world.now, world.serverNow = w.now, w.serverNow
                    world.auras, world.secretIndex = { food, occupied, {} }, 3
                end)
                relayed = 0
            else
                w.secretIndex = 3
                w:buffs(food, occupied, {})
            end
            assert(#w.markers == relayed)
            expect(peer.warnings, peerHold)
            assert(not w.api.HoldThePullDB.resumeBreak.pendingDrinkIDs)
            w.secretIndex = nil
            w:buffs(food, drinkOfSpell(w, 83, 430))
            w:nextFrame()
            assert(#w.markers == relayed)
            w:power(100)
            relayed = relayMarkers(w, peer, w.now, relayed)
            assert(w.markers[relayed] == route .. " F1:" .. id)
            expectPeerFinish(peer)
            assert(not w.api.HoldThePullDB.resumeBreak or not w.api.HoldThePullDB.resumeBreak.pendingDrinkIDs)
        end)
    end
end

for _, legacy in ipairs({ "mixed pending drink", "untyped finished" }) do
    property("MEAL-LEGACY " .. legacy, function(draw)
        local pending = legacy == "mixed pending drink"
        local saved = { route = "PARTY", zone = "openWorld", finished = not pending }
        if pending then
            saved.kinds, saved.pendingDrinkIDs = { food = true }, { [draw(100000)] = true }
        else
            saved.rearm = "clear"
        end
        local w = immediate({ resumeBreak = saved }, function(world)
            world.reloading = true
            if pending then world.mana = secret else world.manaMax = secret end
        end)
        for _ = 1, draw(3) do
            w:power(pending and secret or 0)
            expect(w.chat, partyDone)
        end
        if not pending then w.manaMax = 0 end
        w:power(pending and draw(99) or 0)
        expect(w.chat, partyDone)
        clearAurasNextFrame(w)
        expect(w.chat, partyDone)
    end)
end

test("reload retains a confirmed removal while unrelated auras are still hidden", function()
    local w = immediate()
    w:buffs(w:drink(71), w:food(72))
    expect(w.chat, partyHold)
    w:nextFrame()
    w.locked = true
    w.auras, w.secretIndex = { { name = "Shield", spellId = 17, auraInstanceID = 73 } }, 1
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 71, 72 } })
    expect(w.chat, partyHold)
    local reloaded = new(copySave(w.api.HoldThePullDB), function(world)
        world.reloading, world.auras, world.secretIndex, world.mana = true, w.auras, 1, secret
        world.serverNow = w.serverNow
    end)
    expect(reloaded.chat, partyDone)
    reloaded:power(25)
    expect(reloaded.chat, partyDone)

    local concealed = new(copySave(w.api.HoldThePullDB), function(world)
        world.reloading, world.auras, world.secretIndex = true, { w.auras[1], secret }, 1
        world.serverNow = w.serverNow
    end)
    expect(concealed.chat)
    concealed:power(25)
    expect(concealed.chat)
    concealed.secretIndex = nil
    concealed:buffs(concealed:drink(74))
    expect(concealed.chat, partyHold)
    clearAurasNextFrame(concealed)
    expect(concealed.chat, partyHold, partyDone)
end)

for _, id in ipairs({ 2, 3 }) do
    test("Drink " .. id .. " measures two new gains after its predecessor expires", function()
        local w = new()
        w:buffs(w:drink(1))
        w:advance(0.25)
        w.locked = true
        w:buffs()
        w:advance(0.75)
        w:buffs(w:drink(2, 2))
        manaAfter(w, 0.25, 30)
        w:advance(1)
        w.auras = { w:drink(id, 40) }
        w:power(35)
        manaAfter(w, 0.25, 40)
        w:advance(0.5)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        w.locked = false
        w:power(45)
        assert(w.chat[#w.chat] == partyHold .. " (ready in about 6s)")
        assert(#w.markers == 2 and w.markers[2]:match("^PARTY D3:%x+:6$"))
    end)
end

test("refreshing a Drink does not extend the window for measuring gains during lockdown", function()
    local w = new()
    w.locked = true
    w:buffs(w:drink(1, 2))
    manaAfter(w, 0.75, 30)
    w:buffs(w:drink(1, 40))
    w:advance(0.375)
    expectQuiet(w)
    w.locked = false
    w:power(35)
    expect(w.chatTimes, 1.125)
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
end)

for _, scenario in ipairs({
    { name = "before expiry", delay = 0.5, qualifies = true },
    { name = "before expiry with a delayed zone reading", delay = 0.5, qualifies = true, hiddenZone = true },
    { name = "after expiry", delay = 1 },
    { name = "after expiry with a previously unreadable party route", delay = 1, hiddenRoute = true },
}) do
    property("MEAL-SUCCESSOR a successor above the cutoff returns " .. scenario.name, function(draw)
        local w = new()
        w:buffs(w:drink(1))
        w:advance(0.25)
        w.locked = true
        w:buffs()
        w:advance(0.75)
        local inRaid = w.api.IsInRaid
        if scenario.hiddenRoute then w.api.IsInRaid = function() return secret end end
        w:buffs(w:drink(2, 2))
        if scenario.hiddenRoute then
            w:advance(0.125)
            w.api.IsInRaid = inRaid
            w:event("UNIT_AURA", "player")
        end
        manaAfter(w, 1.25 - w.now, 60)
        local cap = 40 + draw(15)
        w:event("LOADING_SCREEN_ENABLED")
        w:advance(scenario.delay)
        w.auras = { w:drink(2, cap) }
        if scenario.hiddenZone then w.zone = secret end
        w:event("LOADING_SCREEN_DISABLED")
        w:advance(scenario.hiddenZone and 0.5 or 0.125)
        w.zone, w.locked = "none", false
        local gainAt = w.now
        w:power(61)
        w:advance(3)
        if scenario.qualifies then
            local projected = 39 * (gainAt - 1.25)
            local rounded = math.floor(projected + 0.5)
            local remaining = cap - gainAt
            local seconds = scenario.hiddenZone and 0 or math.min(rounded, math.floor(remaining))
            local text = not scenario.hiddenZone and rounded > 0 and projected <= remaining
                and (" (ready in about %ds)"):format(rounded) or ""
            assert(w.chat[#w.chat] == partyHold .. text)
            assert(#w.markers == 2 and w.markers[2]:match("^PARTY D3:%x+:" .. seconds .. "$"))
        else
            w:buffs()
            expect(w.chat, partyHold, partyDone)
            assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        end
    end)
end

for _, membership in ipairs({ "replacement", "departure", "partial raid", "unreadable member", "idle change" }) do
    property("MEAL-ROSTER a break continues through " .. membership, function(draw)
        local raid = membership == "partial raid"
        local w = immediate(nil, function(world)
            if raid then
                world.group = "RAID"
                world.api.GetNumGroupMembers = function() return 5 end
                world.roster.raid3 = { "Uma" }
            elseif membership == "departure" or membership == "unreadable member" then
                world.roster.party2 = nil
            end
        end)
        local channel = w.group .. " "
        local substitute = { ({ "Nia", "Mali", "Ana" })[draw(3)] }
        if membership == "idle change" then
            w.roster.party1, w.roster.party2 = substitute, nil
            w:event("GROUP_ROSTER_UPDATE")
        end
        w:buffs(w:drink(draw(100000), 10 + draw(60)))
        expect(w.chat, channel .. hold)
        w:nextFrame()
        if raid then
            w.roster.raid2, w.roster.raid3, w.roster.raid4 = substitute, { "Paz", "Other" }, { "Kai" }
        else
            w.roster.party1, w.roster.party2 = substitute, { "Paz", "Other" }
            if membership == "unreadable member" then w.roster.party1 = nil end
        end
        for _ = 1, draw(4) do w:event("GROUP_ROSTER_UPDATE") end
        expect(w.chat, channel .. hold)
        if membership == "unreadable member" then
            w.roster.party1 = { "Lin" }
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, channel .. hold)
        end
        if membership == "idle change" or membership == "unreadable member" then w:power(100)
        else w:buffs() end
        expect(w.chat, channel .. hold, channel .. done)
        w:event("GROUP_ROSTER_UPDATE")
        w:power(100)
        expect(w.chat, channel .. hold, channel .. done)
    end)
end

for _, kind in ipairs({ "drink", "food" }) do
    for gains = 0, 2 do
        test(("Hold and banners precede %d later resource gains for %s"):format(gains, kind), function()
            local w = new()
            local gain = kind == "drink" and w.power or w.heal
            local startingValue = kind == "drink" and w.mana or w.health
            w:advance(0.375)
            local qualifiedAt = w.now
            w:buffs(w[kind](w, 81, 60))
            expect(w.chat, partyHold)
            expect(w.chatTimes, qualifiedAt)
            expect(w.warnings, peerHold)
            local marker = assert(w.markers[1])
            assert(marker:match("^PARTY D3:%x+:0$"))
            for i = 1, gains do
                w:advance(i == 1 and 0.25 or 0.5)
                gain(w, startingValue + i * 5)
            end
            w:advance(2)
            expect(w.chat, partyHold)
            expect(w.chatTimes, qualifiedAt)
            expect(w.markers, marker)
            expect(w.warnings, peerHold)
            assert(w.blockedCalls == 0)
        end)
    end
end

for _, case in ipairs({
    { name = "with a gain at the estimate cutoff", elapsed = 1, gain = true, seconds = 10 },
    { name = "with a gain after the estimate cutoff", elapsed = 1.25, gain = true },
    { name = "without a second gain", elapsed = 1.25 },
    { name = "with a stale resource reading", elapsed = 1.25, stale = true },
}) do
    test("Hold when chat unlocks " .. case.name, function()
        local w = new()
        w.locked = true
        w:buffs(w:drink(81, 60))
        w:advance(0.25)
        w:power(30)
        if case.stale then
            w:advance(0.5)
            w:power(35)
            w.mana = 37
        end
        w:advance(case.elapsed - w.now)
        expect(w.chat)
        w.locked = false
        if case.gain then w:power(35) else w:event("ADDON_RESTRICTION_STATE_CHANGED") end
        local expected = case.seconds and partyHold .. " (ready in about 10s)" or partyHold
        expect(w.chat, expected)
        expect(w.chatTimes, case.elapsed)
        w:advance(2)
        expect(w.chat, expected)
        assert(#w.markers == 1 and w.markers[1]:match(":%d+$") == ":" .. (case.seconds or 0))
        assert(w.blockedCalls == 0)
    end)
end

test("Hold chat resumes on the first half-second check after silent zone recovery", function()
    local w = new()
    w.locked = true
    local food = w:food(21, 35)
    w:buffs(food)
    w:advance(0.125)
    w.zone = secret
    w.locked = false
    returnFromLoading(w, 0.125, w.mana, food)
    w:advance(65 / 64 - w.now)
    expect(w.chat)
    w.zone = "none"
    w:advance(79 / 64 - w.now)
    expect(w.chat)
    w:advance(1 / 64)
    expect(w.chat, partyHold)
    expect(w.chatTimes, 1.25)
    w:advance(6)
    expect(w.chat, partyHold)
    assert(#w.markers == 1 and w.blockedCalls == 0)
end)

for _, transition in ipairs({ "hidden Food", "unknown zone with Food", "unknown zone with Drink" }) do
    test("Hold sends on the first readable aura event after " .. transition, function()
        local w = new()
        w.locked = true
        local kind = transition == "unknown zone with Drink" and "drink" or "food"
        local gain, value = kind == "drink" and w.power or w.heal, kind == "drink" and 25 or 40
        if kind == "food" then w.health = value end
        w:buffs(w[kind](w, 77, 30))
        w:advance(0.375)
        if transition == "hidden Food" then w.aurasSecret = true else w.zone = secret end
        w:event("UNIT_AURA", "player")
        w.locked = false
        w:advance(0.375)
        expectQuiet(w)
        w.aurasSecret, w.zone = false, "none"
        w:event("UNIT_AURA", "player")
        expect(w.chat, partyHold)
        expect(w.chatTimes, 0.75)
        w:advance(0.375)
        gain(w, value + 5)
        w:advance(0.25)
        gain(w, value + 10)
        w:advance(0.5)
        expect(w.chat, partyHold)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$") and w.blockedCalls == 0)
    end)
end

for _, transition in ipairs({ "same audience", "same roster", "replaced audience", "late chat unlock",
    "new Drink", "new Drink spell", "discontinuous clock" }) do
    test("Hold after a watcher reload with " .. transition, function()
        local w = new()
        w.locked = true
        local named = transition ~= "same roster"
        if named then w:event("GROUP_JOINED", 1, "original") end
        w:buffs(w:drink(77, 30))
        w:advance(0.75)
        expect(w.chat)
        w:event("PLAYER_LOGOUT")
        local replaced, locked = transition == "replaced audience", transition == "late chat unlock"
        local newID, newSpell = transition == "new Drink", transition == "new Drink spell"
        local now = transition == "discontinuous clock" and 0 or 1.25
        local reloaded = new(copySave(w.api.HoldThePullDB), function(world)
            world.now, world.serverNow, world.reloading = now, 1000001.25, true
            world.locked = locked or newID or newSpell
            world.auras = { world:drink(newID and 78 or 77, now + 28.75) }
            if newSpell then world.auras[1].spellId = 431 end
        end, function(world, loaded)
            loaded()
            world:event("PLAYER_LOGIN")
            if named then world:event("GROUP_JOINED", 1, replaced and "replacement" or "original") end
            world:event("GROUP_ROSTER_UPDATE")
            world:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        if replaced or newID or newSpell or locked then expect(reloaded.chat) else expect(reloaded.chat, partyHold) end
        reloaded:advance(0.125)
        reloaded:power(30)
        reloaded:advance(0.25)
        reloaded:power(35)
        if reloaded.locked then
            expect(reloaded.chat)
            reloaded.locked = false
            reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        reloaded:advance(1)
        if replaced then
            expect(reloaded.chat)
            expect(reloaded.markers)
            reloaded:buffs()
            reloaded:buffs(reloaded:drink(78, 30))
            reloaded:advance(1)
            expect(reloaded.chat, partyHold)
        elseif newID or newSpell then
            expect(reloaded.chat, partyHold .. " (ready in about 3s)")
            expect(reloaded.chatTimes, now + 0.375)
        else
            expect(reloaded.chat, partyHold)
            expect(reloaded.chatTimes, locked and now + 0.375 or now)
            assert(#reloaded.markers == 1 and reloaded.markers[1]:match("^PARTY D3:%x+:0$"))
        end
        assert(reloaded.blockedCalls == 0)
    end)
end

for _, kind in ipairs({ "drink", "food" }) do
    for _, recover in ipairs({ false, true }) do
        local name = ("Hold sampling for %s after a contrary reading, recovery %s"):format(kind, tostring(recover))
        test(name, function()
            local w = new()
            w.locked = true
            local gain, field = kind == "drink" and w.power or w.heal, kind == "drink" and "mana" or "health"
            local initial = w[field]
            w:buffs(w[kind](w, 77, 30))
            w:advance(0.25)
            gain(w, initial + 5)
            w:advance(0.25)
            w[field] = initial + 15
            w:event("UNIT_AURA", "player", { isFullUpdate = true })
            w:advance(recover and 0.125 or 0.25)
            gain(w, initial + 10)
            expect(w.chat)
            if recover then
                w:advance(0.0625)
                gain(w, initial + 13)
                w:advance(0.25)
                w.locked = false
                gain(w, initial + 15)
                expect(w.chat, partyHold .. (kind == "drink" and " (ready in about 8s)" or " (ready in about 1s)"))
            else
                w:advance(0.25)
                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                expect(w.chat, partyHold)
            end
            expect(w.chatTimes, recover and 0.9375 or 1)
            assert(w.blockedCalls == 0)
        end)
    end
end

test("enabling ordinary raid chat during lockdown makes it the preferred Done route", function()
    local w = immediate({ raidChat = false, raidWarning = true }, function(world)
        twoPlayers(world)
        world.group, world.leader = "RAID", true
    end)
    w:buffs(w:drink())
    w.locked = true
    w:power(100)
    clearAurasNextFrame(w)
    w:set("raidChat", true)
    expect(w.chat, "RAID_WARNING " .. hold)
    assert(w.blockedCalls == 0)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "RAID_WARNING " .. hold, "RAID " .. done)
    w:advance(5)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID " .. done)
end)


test("opting into raid warnings during lockdown sends a native Hold when chat unlocks", function()
    local w = new({ raidWarning = false, raidChat = false, chatTime = false }, function(world)
        world.group, world.assist = "RAID", true
    end)
    w.locked = true
    w:buffs(w:drink(1, 60))
    w:advance(0.5)
    expectQuiet(w)
    w:set("raidWarning", true)
    w.locked = false
    w:power(30)
    expect(w.chat, "RAID_WARNING " .. hold)
    w:advance(0.5)
    w:buffs()
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.chatTimes, 0.5, 1)
    expect(w.markers)
end)


local estimateCases = 0
for _, limiting in ipairs({ "Drink", "Food" }) do
    for _, offset in ipairs({ -1 / 64, 0, 1 / 64 }) do
        for _, powerEvent in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT" }) do
            estimateCases = estimateCases + 1
            property(("MEAL-ETA-EXPIRY %s at %+gs / %s"):format(limiting, offset, powerEvent), function(draw)
                local w = new(nil, function(world)
                    world.mana, world.health = 10 + draw(30), 10 + draw(30)
                end)
                w.locked = true
                local secondAt, gain = 0.75, 4
                local manaMissing, healthMissing = 32 + draw(7), 16
                local manaETA, healthETA = manaMissing / 8, healthMissing / 8
                local drinkExpiry = limiting == "Drink" and secondAt + manaETA + offset or 20
                local foodExpiry = limiting == "Food" and secondAt + healthETA + offset or 20
                local drink, food = w:drink(draw(100000), drinkExpiry), w:food(draw(100000) + 100000, foodExpiry)
                w:buffs(drink, food)
                manaAfter(w, 0.25, 100 - manaMissing - gain, powerEvent)
                w:heal(100 - healthMissing - gain)
                healthAfter(w, 0.5, 100 - healthMissing)
                expectQuiet(w)
                w.locked = false
                w:power(100 - manaMissing, powerEvent)

                local rounded = math.floor(manaETA + 0.5)
                local text = offset >= 0 and (" (ready in about %ds)"):format(rounded) or ""
                local seconds = limiting == "Drink" and 4 or rounded
                expect(w.chat, partyHold .. text)
                expect(w.chatTimes, secondAt)
                local id = assert(w.markers[1]:match("^PARTY D3:(%x+):%d+$"))
                expect(w.markers, ("PARTY D3:%s:%d"):format(id, seconds))
                w:advance(0.25)
                expect(w.chat, partyHold .. text)
                expect(w.markers, ("PARTY D3:%s:%d"):format(id, seconds))
            end)
        end
    end
end
assert(estimateCases == 12)

report("Drink and food scenarios", 632 + estimateCases)
