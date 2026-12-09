local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local expect = client.expect
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done

local function party(settings)
    return client.new(settings, function(w) w.zone = "party" end)
end

local function immediate()
    return party({ chatTime = false, bannerCountdown = false })
end

local function fullUpdate(w)
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
end

local function removed(w, id)
    w:event("UNIT_AURA", "player", { isFullUpdate = false, removedAuraInstanceIDs = { id } })
end

test("starting a drink in combat waits for an unrestricted observation", function()
    local w = immediate()
    w.combat, w.aurasSecret = true, true
    w:event("PLAYER_REGEN_DISABLED")
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat)

    w.combat, w.aurasSecret = false, false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.chat, hold)
    w:nextFrame()
    w:buffs()
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("a pull mid-drink holds until combat ends and a scan proves absence", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w.combat, w.aurasSecret = true, true
    w:event("PLAYER_REGEN_DISABLED")
    w:buffs()
    w:power(100)
    w:advance(3)
    expect(w.chat, hold)

    w.combat, w.aurasSecret = false, false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.chat, hold, done)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("a full update with no change keeps the visible drink", function()
    local w = immediate()
    local drink = w:drink(81, 30)
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 998 }
    local fortitude = { spellId = 1243, name = "Power Word: Fortitude", auraInstanceID = 999 }
    w:buffs(drink, shield, fortitude)
    expect(w.chat, hold)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold)
    w:power(100)
    w:event("PLAYER_STARTED_MOVING")
    fullUpdate(w)
    expect(w.chat, hold)

    w.secretIndex = 1
    w.auras = { drink, shield }
    removed(w, 999)
    expect(w.chat, hold)
    w.auras = { shield }
    removed(w, 81)
    expect(w.chat, hold, done)
    removed(w, 81)
    fullUpdate(w)
    expect(w.chat, hold, done)

    w = immediate()
    local namedDrink = { spellId = 90001, name = "Drink", auraInstanceID = 84, expires = 30 }
    w:buffs(namedDrink)
    expect(w.chat, hold)
    w:nextFrame()
    namedDrink.name = nil
    fullUpdate(w)
    expect(w.chat, hold)
    namedDrink.name = "Drink"
    fullUpdate(w)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("nil aura reads during a restriction keep the original drink", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w.aurasSecret = true
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    fullUpdate(w)
    w:advance(3)
    expect(w.chat, hold)

    w.aurasSecret = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    fullUpdate(w)
    expect(w.chat, hold)

    w.secretSpells[430] = true
    w:buffs()
    expect(w.chat, hold)
    w.secretSpells[430] = false
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("same-frame removal waits and renewal cancels the pending Done", function()
    local function sameFrameRemoval(renew, secretIndex)
        local w = immediate()
        local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 998 }
        w:buffs(w:drink(81, 30), shield)
        expect(w.chat, hold)
        w.auras, w.secretIndex = { shield }, secretIndex
        removed(w, 81)
        expect(w.chat, hold)
        w:power(25)
        if renew then w:buffs(shield, w:drink(83, 30)) end

        w:nextFrame()
        fullUpdate(w)
        if renew then
            w:advance(2)
            expect(w.chat, hold)
            w.secretIndex = nil
            w:buffs()
        end
        expect(w.chat, hold, done)
        w:nextFrame()
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
    for _, renew in ipairs({ false, true }) do
        sameFrameRemoval(renew)
        sameFrameRemoval(renew, 1)
    end

    local w = immediate()
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w.locked = true
    w:buffs()
    w:nextFrame()
    w:power(75)
    w:buffs(w:drink(83, 30))
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:advance(3)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold)
end)

test("full-health Food and Drink keep one Hold until both disappear", function()
    local w = party()
    w.health, w.mana = 100, 75
    local drink = w:drink(81, 30)
    w:buffs(w:food(82, 30), drink)
    expect(w.chat, hold)
    w:nextFrame()
    w.auras = { drink }
    removed(w, 82)
    expect(w.chat, hold)

    w:heal(client.secret)
    w:buffs()
    expect(w.chat, hold)
    w:nextFrame()
    w:heal(100)
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("plain water waits for readable mana after the aura is gone", function()
    local w = party()
    w.mana = client.secret
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:power(client.secret)
    fullUpdate(w)
    expect(w.chat, hold)

    w:buffs()
    w:advance(3)
    fullUpdate(w)
    expect(w.chat, hold)
    w:power(25)
    fullUpdate(w)
    expect(w.chat, hold, done)
    w:nextFrame()
    w:power(100)
    expect(w.chat, hold, done)

    w = immediate()
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:power(client.secret)
    w.auras = { { spellId = 17, name = "Power Word: Shield", auraInstanceID = 91 } }
    w.secretIndex = 1
    removed(w, 81)
    expect(w.chat, hold)
    w:power(25)
    w:nextFrame()
    expect(w.chat, hold, done)
    fullUpdate(w)
    expect(w.chat, hold, done)

    w = immediate()
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    w:power(client.secret)
    w:buffs()
    expect(w.chat, hold)
    w.mana = 75
    w:buffs(w:drink(83, 30))
    w:nextFrame()
    w:buffs()
    expect(w.chat, hold)
end)

test("a replacement with a missing name keeps the previous Done out of chat", function()
    local w = immediate()
    local first = { spellId = 90001, auraInstanceID = 71, name = "Drink" }
    local second = { spellId = 90001, auraInstanceID = 72 }
    w:buffs(first)
    w:nextFrame()
    w:power(client.secret)
    w.auras = {}
    removed(w, 71)
    w.auras = { second }
    w:event("UNIT_AURA", "player", { addedAuras = { second } })
    w:power(25)
    expect(w.chat, hold)
    second.name = "Drink"
    fullUpdate(w)
    expect(w.chat, hold, hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, hold, hold, done)
end)

test("a readable shield update preserves a matching removal in the same event", function()
    local w = immediate()
    local fortitude = { spellId = 1243, name = "Power Word: Fortitude", auraInstanceID = 73 }
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 74 }
    w:buffs(w:drink(71), fortitude, shield)
    w:nextFrame()
    w.auras, w.secretIndex = { fortitude, shield }, 1
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 74 }, removedAuraInstanceIDs = { 71 } })
    expect(w.chat, hold, done)
end)

report("Break finish scenarios", 9)
