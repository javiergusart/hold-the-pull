local client = dofile("tests/client.lua")
local register, report = client.suite(arg and arg[1])
local generator = dofile("tests/generator.lua")
local seed = os.getenv("HTP_TEST_SEED") or 1729
local nextSeed, draw = generator(seed), nil
local expect = client.expect
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local interrupted = "Break interrupted, back in the fight."

local function test(name, run)
    local caseSeed = nextSeed(2147483646)
    register(("%s [seed %s, case %d]"):format(name, seed, caseSeed), function()
        draw = generator(caseSeed)
        run()
    end)
end

local function party(settings)
    return client.new(settings, function(w)
        w.zone, w.mana, w.health = "party", draw(55), 60 + draw(39)
    end)
end

local function immediate()
    return party({ chatTime = false, bannerCountdown = false })
end

local function fullUpdate(w)
    for _ = 1, draw(3) do w:event("UNIT_AURA", "player", { isFullUpdate = true }) end
end

local function removed(w, id)
    for _ = 1, draw(3) do
        w:event("UNIT_AURA", "player", { isFullUpdate = false, removedAuraInstanceIDs = { id } })
    end
end

local function hideDuration(w, onlyID)
    local read = w.api.C_UnitAuras.GetAuraDuration
    w.api.C_UnitAuras.GetAuraDuration = function(unit, id)
        if not onlyID or id == onlyID then return client.secret end
        return read(unit, id)
    end
    return read
end

local function finishSignal(w, signal, resource)
    if signal == "movement" then w:event("PLAYER_STARTED_MOVING")
    elseif signal == "refill" then (resource or w.power)(w, 100) end
end

local function startedDrink(id, expires)
    local w = immediate()
    local drink = w:drink(id, expires)
    w:buffs(drink)
    expect(w.chat, hold)
    w:nextFrame()
    return w, drink
end

local function unlock(w)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
end

local function expectQueuedFinish(w, reload, finished)
    local chat = reload and {} or { hold }
    if finished then chat[#chat + 1] = done end
    expect(w.chat, unpack(chat))
end

test("MEAL-REFILL-OWNER a hidden Shield does not block the original Drink's refill", function()
    for _, scenario in ipairs({ "refill", "from the start", "chat locked" }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        if scenario == "from the start" then w.secretIndex = 2 end
        w:buffs(w:drink(81, 30), shield)
        expect(w.chat, hold)
        w:nextFrame()
        w.secretIndex = 2
        w.locked = scenario == "chat locked"
        w:power(100)
        if w.locked then
            expect(w.chat, hold)
            unlock(w)
        end
        expect(w.chat, hold, done)
        w.secretIndex = nil
        w:buffs(shield)
        w:advance(2)
        expect(w.chat, hold, done)
    end
end)

for _, change in ipairs({ "same drink", "new instance", "new spell", "refreshed duration" }) do
    test("MEAL-REFILL-OWNER revealing a " .. change .. " after mana reached full", function()
        local w = immediate()
        local original = w:drink(81, 30)
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w:buffs(original, shield)
        expect(w.chat, hold)
        w:nextFrame()
        w.secretIndex = 1
        w:power(100)
        expect(w.chat, hold)

        local drink = w:drink(change == "new instance" and 83 or 81, change == "refreshed duration" and 60 or 30)
        if change == "new spell" then drink.spellId = 431 end
        w:buffs(drink, shield)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        if change ~= "same drink" then
            expect(w.chat, hold)
            w:power(70)
            expect(w.chat, hold)
            w:power(100)
        end
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

for _, kind in ipairs({ "drink", "food" }) do
    test("MEAL-UPDATE an updated " .. kind .. " with no comparable expiry needs its own refill", function()
        for _, update in ipairs({ "meal", "shield", "full scan" }) do
            for _, initial in ipairs({ "hidden", "untimed" }) do
                local w = immediate()
                local changeResource = kind == "drink" and w.power or w.heal
                local meal = w[kind](w, 81)
                local shield = { name = "Shield", spellId = 17, auraInstanceID = 82 }
                local readDuration = w.api.C_UnitAuras.GetAuraDuration
                if initial == "hidden" then
                    w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
                end
                w:buffs(meal, shield)
                w:advance(0.25)
                w.secretIndex = 1
                changeResource(w, 100)
                expect(w.chat, hold)
                w:advance(0.25)
                w.secretIndex = nil
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                if initial == "hidden" or update == "meal" then meal.expires = 45 end
                if update == "full scan" then fullUpdate(w)
                else w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { update == "meal" and 81 or 82 } }) end
                if update == "meal" then
                    expect(w.chat, hold)
                    fullUpdate(w)
                    expect(w.chat, hold)
                    changeResource(w, 75)
                    changeResource(w, 100)
                end
                expect(w.chat, hold, done)
                w:buffs()
                expect(w.chat, hold, done)
            end
        end
    end)
end

test("an updated meal waits for its hidden duration before using an earlier refill", function()
    for _, refreshed in ipairs({ false, true }) do
        local w = immediate()
        local drink = w:drink(81, 30)
        local shield = { name = "Shield", spellId = 17, auraInstanceID = 82 }
        w:buffs(drink, shield)
        w:advance(0.25)
        w.secretIndex = 1
        w:power(100)
        expect(w.chat, hold)
        w.secretIndex = nil
        local readDuration = hideDuration(w)
        if refreshed then drink.expires = 45 end
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
        fullUpdate(w)
        expect(w.chat, hold)
        w.api.C_UnitAuras.GetAuraDuration = readDuration
        fullUpdate(w)
        if refreshed then
            expect(w.chat, hold)
            w:power(75)
            w:power(100)
        end
        expect(w.chat, hold, done)
    end
end)

test("MEAL-UPDATE-REFILL revealing an updated meal's expiry preserves a refill earned after the update", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, locked in ipairs({ false, true }) do
            for _, expiry in ipairs({ 30, 30 + draw(12) / 8, false }) do
                local w = immediate()
                local refill = kind == "drink" and w.power or w.heal
                local meal = w[kind](w, 81, 30)
                local shield = { name = "Shield", spellId = 17, auraInstanceID = 82 }
                w:buffs(meal, shield)
                w:advance(0.25)
                w.locked, w.secretIndex = locked, not locked and 1 or nil
                refill(w, 100)
                expect(w.chat, hold)
                w:advance(0.25)
                w.secretIndex = nil
                local readDuration = hideDuration(w)
                meal.expires = expiry or nil
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
                w:advance(0.125)
                refill(w, draw(99))
                expect(w.chat, hold)
                w:advance(0.125)
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                w.locked = false
                refill(w, 100)
                expect(w.chat, hold, done)
                fullUpdate(w)
                w:buffs()
                expect(w.chat, hold, done)
            end
        end
    end
end)

test("MEAL-UNTIMED a queued finish cannot use a timed meal's refill after it becomes untimed", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, finish in ipairs({ "movement", "refill" }) do
            local w = immediate()
            local refill = kind == "drink" and w.power or w.heal
            local meal = w[kind](w, 81, 30)
            w:buffs(meal)
            w:advance(0.25)
            w.locked = true
            finishSignal(w, finish, refill)
            w:advance(0.25)
            meal.expires = nil
            w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
            w:advance(0.125)
            unlock(w)
            expect(w.chat, hold)
            refill(w, draw(99))
            expect(w.chat, hold)
            refill(w, 100)
            expect(w.chat, hold, done)
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("MEAL-UPDATE-END a fresh finish after a hidden " .. kind .. " update closes the original Hold", function()
        local settings = { "hidden meal slot", "start toggle off" }
        if kind == "drink" then settings[#settings + 1] = "zero mana threshold" end
        for _, setting in ipairs(settings) do
            local signals = { "none", "movement", "refill" }
            for _, signal in ipairs(signals) do
                local w = immediate()
                local refill = kind == "drink" and w.power or w.heal
                local meal = w[kind](w, 137, 30)
                w:buffs(meal)
                w:advance(0.25)
                w.locked = true
                refill(w, 100)
                expect(w.chat, hold)

                if setting == "start toggle off" then w:set(kind .. "s", false)
                elseif setting == "zero mana threshold" then w:set("manaPercent", 0) end
                w:advance(0.25)
                if setting == "hidden meal slot" then w.secretIndex = 1 end
                local readDuration = hideDuration(w)
                meal.expires = 30 + draw(12) / 8
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 137 } })
                w:advance(0.125)
                w.secretIndex = nil
                refill(w, draw(99))
                w:advance(0.125)
                finishSignal(w, signal, refill)
                expect(w.chat, hold)

                w:advance(0.125)
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                unlock(w)
                if signal == "none" or (signal == "refill" and setting ~= "hidden meal slot") then
                    expect(w.chat, hold)
                else
                    expect(w.chat, hold, done)
                end
                fullUpdate(w)
                w:buffs()
                expect(w.chat, hold, done)
            end
        end
    end)
end

test("MEAL-SHORTEN a queued Done compares a refresh with the most recent readable expiry", function()
    for _, refreshed in ipairs({ false, true }) do
        local shorter = 10 + draw(15)
        local w, drink = startedDrink(137, 30)
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        drink.expires = shorter
        fullUpdate(w)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        drink.expires = refreshed and shorter + draw(4) or shorter
        fullUpdate(w)
        unlock(w)
        if refreshed then
            expect(w.chat, hold)
            w:event("PLAYER_STARTED_MOVING")
        end
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a full companion can finish with the continuing aura that refilled", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = immediate()
        local other = kind == "drink" and "food" or "drink"
        local refill = kind == "drink" and w.power or w.heal
        local companionResource = other == "food" and "health" or "mana"
        local original, companion = w[kind](w, 81, 30), w[other](w, 82, 30)
        w[companionResource] = client.secret
        w:buffs(original, companion)
        expect(w.chat, hold)
        w:nextFrame()
        w[companionResource] = 100
        w:buffs(original, w[other](w, 83, 30))
        expect(w.chat, hold)
        refill(w, 100)
        expect(w.chat, hold, done)
    end
end)

test("only a continuing Drink can supply the mana gain after two Drinks overlap", function()
    for _, keepOriginal in ipairs({ false, true }) do
        local w = immediate()
        local original, added = w:drink(81, 30), w:drink(82, 30)
        local shield = { name = "Shield", spellId = 17, auraInstanceID = 83 }
        w:buffs(original, shield)
        w:nextFrame()
        w.secretIndex = 1
        w:power(100)
        w:buffs(original, shield, added)
        w:buffs(keepOriginal and original or added, shield)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        if not keepOriginal then
            expect(w.chat, hold)
            w:power(75)
            w:power(100)
        end
        expect(w.chat, hold, done)
    end
end)

test("a mixed meal cannot use an earlier full reading for a currently unreadable resource", function()
    for _, hiddenResource in ipairs({ "mana", "health" }) do
        local w = immediate()
        w:buffs(w:drink(81, 30), w:food(82, 30))
        w:nextFrame()
        local hide, refill = w.power, w.heal
        if hiddenResource == "health" then hide, refill = w.heal, w.power end
        hide(w, 100)
        hide(w, client.secret)
        refill(w, 100)
        expect(w.chat, hold)
        hide(w, 90)
        hide(w, 100)
        expect(w.chat, hold, done)
    end
end)

test("an unreadable mana reading breaks the refill evidence for a hidden Drink", function()
    local w = immediate()
    local original, other, food = w:drink(81, 30), w:drink(82, 30), w:food(83, 30)
    w.health = 100
    w:buffs(original, food)
    w:nextFrame()
    w.secretIndex = 1
    w:buffs(original, other, food)
    w:power(client.secret)
    w.secretIndex, w.mana = nil, 100
    w:buffs(original, food)
    expect(w.chat, hold)
    w:power(75)
    w:power(100)
    expect(w.chat, hold, done)
end)

test("MEAL-HIDDEN-RESOURCE an incomplete aura scan cannot hide an unreadable resource change", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, hidden in ipairs({ "shield", "meal", "all auras" }) do
            local w = immediate()
            local refill = kind == "drink" and w.power or w.heal
            local shield = { name = "Shield", spellId = 17, auraInstanceID = 83 }
            w:buffs(w[kind](w, 81, 30), shield)
            w:nextFrame()
            w.aurasSecret = hidden == "all auras"
            w.secretIndex = hidden == "meal" and 1 or 2
            refill(w, client.secret)
            w.secretIndex, w.aurasSecret = nil, false
            refill(w, 100)
            expect(w.chat, hold)
            refill(w, draw(99))
            refill(w, 100)
            expect(w.chat, hold, done)
        end
    end
end)

test("a food buff at full health needs a later injury and refill", function()
    local w = immediate()
    w.health = 100
    w:buffs(w:food(82, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:heal(100)
    fullUpdate(w)
    w:advance(3)
    expect(w.chat, hold)
    w:heal(80)
    expect(w.chat, hold)
    w:heal(100)
    expect(w.chat, hold, done)
end)

test("MEAL-FULL-HEALTH a mixed meal at full health and 75 percent mana finishes when mana really refills", function()
    local w = party()
    w.health, w.mana = 100, 75
    w:buffs(w:food(82, 30), w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:heal(100)
    w:power(75)
    fullUpdate(w)
    expect(w.chat, hold)
    w:power(100)
    expect(w.chat, hold, done)
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("unreadable " .. kind .. " resources never prove a refill", function()
        for _, hidden in ipairs({ false, true }) do
            local w = immediate()
            local change = kind == "drink" and w.power or w.heal
            local unreadable = hidden and client.secret or nil
            change(w, unreadable)
            w:buffs(w[kind](w, 81, 30))
            expect(w.chat, hold)
            w:nextFrame()
            change(w, 100)
            fullUpdate(w)
            expect(w.chat, hold)
            change(w, 50)
            change(w, unreadable)
            expect(w.chat, hold)
            change(w, 60)
            change(w, 100)
            expect(w.chat, hold, done)
        end
    end)
end

test("a known zero mana pool permits Done after removal and an unreadable maximum waits", function()
    for _, mixed in ipairs({ false, true }) do
        for _, maximum in ipairs({ 0, false, client.secret }) do
            local w = immediate()
            w.mana, w.manaMax = 0, maximum or nil
            local drink = w:drink(81, 30)
            if mixed then w:buffs(drink, w:food(82, 30)) else w:buffs(drink) end
            expect(w.chat, hold)
            w:nextFrame()
            w:power(0)
            fullUpdate(w)
            expect(w.chat, hold)
            w:buffs()
            if maximum ~= 0 then
                expect(w.chat, hold)
                w.manaMax = 0
                w:power(0, "UNIT_MAXPOWER")
            end
            expect(w.chat, hold, done)
        end
    end
end)

test("disabled food with unreadable health cannot strand a drink", function()
    for _, finish in ipairs({ "refill", "removal" }) do
        local w = immediate()
        w:set("foods", false)
        w.health = client.secret
        w:buffs(w:drink(81, 30), w:food(82, 30))
        expect(w.chat, hold)
        w:nextFrame()
        if finish == "refill" then w:power(100) else w:buffs() end
        expect(w.chat, hold, done)
    end
end)

test("MEAL-EARLY-REMOVAL an early removal on the Hold frame stays early when checked on the next frame", function()
    local w = immediate()
    local removedAt = draw(5) / 1024
    w:buffs(w:drink(draw(100000), removedAt + 0.05 + draw(8) / 1024))
    w:advance(removedAt)
    w:buffs()
    expect(w.chat, hold)
    w:nextFrame()
    expect(w.chat, hold, done)
end)

test("mana becoming readable after expiry cannot turn an early removal into a natural end", function()
    local w = immediate()
    w:buffs(w:drink(81, 5))
    w:advance(2)
    w:power(client.secret)
    w:buffs()
    w:advance(5)
    expect(w.chat, hold)
    w:power(25)
    expect(w.chat, hold, done)
end)

test("a natural removal starts its one-second grace while mana is still unreadable", function()
    for _, delay in ipairs({ 0.5, 2 }) do
        local w = immediate()
        w:buffs(w:drink(81, 5))
        w:advance(4)
        w:power(client.secret)
        w:advance(1)
        w:buffs()
        w:advance(delay)
        expect(w.chat, hold)
        w:power(25)
        if delay < 1 then
            w:advance(0.49)
            expect(w.chat, hold)
            w:advance(0.02)
        end
        expect(w.chat, hold, done)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("removing a listed buff after its verified expiry does not restart the grace period", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = immediate()
        w:buffs(w[kind](w, 81, 5))
        w:advance(5)
        fullUpdate(w)
        w:advance(0.5)
        expect(w.chat, hold)
        w:advance(1.5)
        w:buffs()
        expect(w.chat, hold, done)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("only safe movement can shorten the grace for an original party", function()
    for _, deferred in ipairs({ false, true }) do
        local w = immediate()
        if deferred then
            w:buffs(w:drink(81, 30))
            w:advance(2)
            w.locked = true
            w:buffs()
            w:power(75)
        end
        w:buffs(w:drink(82, 5))
        w:advance(5.125 - w.now)
        w:buffs()
        w.combat = true
        w:event("PLAYER_REGEN_DISABLED")
        w:event("PLAYER_STARTED_MOVING")
        w.combat = false
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.chat, hold)
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        w:advance(0.25)
        unlock(w)
        expect(w.chat, hold, done)
        w:advance(2)
        expect(w.chat, hold, done)
    end
end)

test("a predicted deadline alone cannot finish a listed drink with unreadable duration", function()
    local w = startedDrink(81, 5)
    w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
    w:advance(7)
    fullUpdate(w)
    w:advance(2)
    expect(w.chat, hold)
    w:buffs()
    w:advance(1)
    expect(w.chat, hold, done)
end)

test("starting a drink in combat waits for an unrestricted observation", function()
    local w = immediate()
    w.combat, w.aurasSecret = true, true
    w:event("PLAYER_REGEN_DISABLED")
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    fullUpdate(w)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat)

    w.combat, w.aurasSecret = false, false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.chat, hold)
    w:nextFrame()
    w:buffs()
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("MEAL-COMBAT a loss first seen after combat sends Done", function()
    local w = startedDrink(draw(100000), 15 + draw(50))
    local start = assert(w.markers[1])

    w.combat, w.aurasSecret = true, true
    w:event("PLAYER_REGEN_DISABLED")
    w:buffs()
    for _ = 1, draw(4) do
        fullUpdate(w)
        w:power(100)
    end
    w:advance(draw(32) / 4)
    expect(w.chat, hold)

    w.combat, w.aurasSecret = false, false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.chat, hold, done)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold, done)
    expect(w.markers, start)
end)

test("MEAL-UNCHANGED a full update with no change keeps the visible drink", function()
    local w = immediate()
    local drink = w:drink(81, 30)
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 998 }
    local fortitude = { spellId = 1243, name = "Power Word: Fortitude", auraInstanceID = 999 }
    w:buffs(drink, shield, fortitude)
    expect(w.chat, hold)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold)
    w:power(40)
    fullUpdate(w)
    expect(w.chat, hold)

    w.secretIndex = 1
    w.auras = { drink, shield }
    removed(w, 999)
    expect(w.chat, hold)
    w.auras = { shield }
    removed(w, 81)
    w:nextFrame()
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
    local w = startedDrink(81, 30)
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

    local w = startedDrink(81, 30)
    w.locked = true
    w:buffs()
    w:nextFrame()
    w:power(75)
    w:buffs(w:drink(83, 30))
    unlock(w)
    w:advance(3)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
    fullUpdate(w)
    expect(w.chat, hold, done)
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
    expect(w.chat, hold)
    w.secretIndex = nil
    fullUpdate(w)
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
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("an ineligible replacement keeps Done for the party that heard Hold", function()
    local w = immediate()
    w:set("sendBanner", false)
    w:event("GROUP_JOINED", 1, "original")
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w.locked = true
    w:buffs()
    w:event("GROUP_LEFT", 1, "original")
    w:event("GROUP_JOINED", 1, "visiting")
    w:power(75)
    w:buffs(w:drink(83, 30))
    unlock(w)
    w:advance(3)
    expect(w.chat, hold)
    w:buffs()
    fullUpdate(w)
    expect(w.chat, hold)
    w:event("GROUP_LEFT", 1, "visiting")
    w:event("GROUP_JOINED", 1, "original")
    fullUpdate(w)
    expect(w.chat, hold, done)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("MEAL-NAME a replacement with a missing name keeps the previous Done out of chat", function()
    local w = immediate()
    local id, spell = draw(100000), 2000000 + draw(1000)
    local first = { spellId = spell, auraInstanceID = id, name = "Drink" }
    local second = { spellId = spell, auraInstanceID = id + draw(50) }
    w:buffs(first)
    w:nextFrame()
    w:power(client.secret)
    w.auras = {}
    removed(w, id)
    w:nextFrame()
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

test("MEAL-SHIELD a readable shield update preserves a matching removal in the same event", function()
    local w = immediate()
    local id = draw(100000)
    local fortitude = { spellId = 1243, name = "Power Word: Fortitude", auraInstanceID = id + 1 }
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = id + 2 }
    local hidden = draw(2)
    local buffs = hidden == 1 and { fortitude, shield } or { shield, fortitude }
    w:buffs(w:drink(id), unpack(buffs))
    w:nextFrame()
    w.auras, w.secretIndex = buffs, hidden
    w:event("UNIT_AURA", "player", {
        updatedAuraInstanceIDs = { shield.auraInstanceID }, removedAuraInstanceIDs = { id },
    })
    w:nextFrame()
    expect(w.chat, hold, done)
end)

test("two independent drink removals finish only after the last instance goes", function()
    for _, firstID in ipairs({ 81, 82 }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 73 }
        local first, last = w:drink(firstID, 30), w:drink(firstID == 81 and 82 or 81, 30)
        last.spellId = 431
        w:buffs(shield, first, last)
        w:nextFrame()
        w.secretIndex, w.auras = 1, { shield, last }
        removed(w, first.auraInstanceID)
        expect(w.chat, hold)
        w.auras = { shield }
        removed(w, last.auraInstanceID)
        w:nextFrame()
        expect(w.chat, hold, done)
        removed(w, last.auraInstanceID)
        expect(w.chat, hold, done)
    end
end)

test("movement and refill respect current spell and aura secrecy", function()
    for _, finish in ipairs({ "move", "refill" }) do
        for _, restriction in ipairs({ "spell", "auras" }) do
            local w = startedDrink(81, 30)
            if restriction == "spell" then w.secretSpells[430] = true else w.aurasSecret = true end
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            if finish == "move" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
            expect(w.chat, hold)
            w.aurasSecret, w.secretSpells[430] = false, false
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("MEAL-RETAIN-SPELL a named Drink keeps its known spell when the next spell ID is unreadable", function()
    for _, source in ipairs({ "scan", "added" }) do
        for _, hidden in ipairs({ false, true }) do
            for _, finish in ipairs({ "remove", "full" }) do
                local w = startedDrink(81, 30)
                local named = w:drink(81, 30)
                named.spellId = hidden and client.secret or nil
                if source == "scan" then
                    -- The index is readable even when a field in its record is secret.
                    w.api.C_Secrets.ShouldUnitAuraIndexBeSecret = function() return false end
                    w.api.C_UnitAuras.GetAuraDataByIndex = function(_, index) return w.auras[index] end
                    w:buffs(named)
                else
                    w.secretIndex = 1
                    w:event("UNIT_AURA", "player", { addedAuras = { named } })
                end
                w.secretIndex, w.auras, w.secretSpells[430] = nil, {}, true
                if finish == "remove" then removed(w, 81) else fullUpdate(w) end
                w:power(40)
                expect(w.chat, hold)
                w.secretSpells[430] = false
                fullUpdate(w)
                expect(w.chat, hold, done)
            end
        end
    end
end)

test("MEAL-ADDITION a readable added Drink after an unreadable addition cancels the old Done", function()
    local unreadable = setmetatable({}, { __index = function() error("unreadable aura field") end })
    for _, scan in ipairs({ "partial", "throws" }) do
        for _, first in ipairs({ client.secret, { spellId = client.secret }, unreadable }) do
            local w = startedDrink(81, 30)
            w:power(client.secret)
            w.auras = {}
            removed(w, 81)
            w:nextFrame()
            expect(w.chat, hold)

            local getAura = w.api.C_UnitAuras.GetAuraDataByIndex
            if scan == "partial" then
                w.secretIndex = 1
            else
                w.api.C_UnitAuras.GetAuraDataByIndex = function() error("scan unavailable") end
            end
            local nextDrink = w:drink(82, 30)
            w.auras = { nextDrink }
            w:event("UNIT_AURA", "player", { addedAuras = { first, nextDrink } })
            w:power(25)
            expect(w.chat, hold)
            w.api.C_UnitAuras.GetAuraDataByIndex, w.secretIndex = getAura, nil
            w:buffs(nextDrink)
            expect(w.chat, hold, hold)
            w:nextFrame()
            w:buffs()
            expect(w.chat, hold, hold, done)
        end
    end
end)

test("an unchanged hidden slot on a full update can conceal a replacement", function()
    for _, hasRemoval in ipairs({ true, false }) do
        local w = startedDrink(81, 30)
        w:power(client.secret)
        w.auras, w.secretIndex = { { spellId = 17, name = "Shield", auraInstanceID = 82 } }, 1
        if hasRemoval then removed(w, 81) end
        w.auras[1] = w:drink(83, 30)
        fullUpdate(w)
        expect(w.chat, hold)
        w:power(75)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("an unreadable change prevents a partial scan from confirming removal", function()
    for _, changed in ipairs({ { addedAuras = { client.secret } }, { updatedAuraInstanceIDs = { 82 } } }) do
        changed.removedAuraInstanceIDs = { 81 }
        for _, alreadyRemoved in ipairs({ false, true }) do
            local w = startedDrink(81, 30)
            w:power(client.secret)
            w.auras, w.secretIndex = { client.secret }, 1
            if alreadyRemoved then removed(w, 81) end
            w:event("UNIT_AURA", "player", changed)
            fullUpdate(w)
            w:power(25)
            expect(w.chat, hold)
            w.secretIndex = nil
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("a removal waits until an unidentified slot becomes readable", function()
    for _, restriction in ipairs({ "spell", "auras", "hidden update" }) do
        local w = startedDrink(81, 30)
        w:power(client.secret)
        w.auras, w.secretIndex = { { spellId = 17, name = "Shield", auraInstanceID = 82 } }, 1
        removed(w, 81)
        if restriction == "spell" then w.secretSpells[430] = true else w.aurasSecret = true end
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if restriction == "hidden update" then fullUpdate(w) end
        w:power(25)
        expect(w.chat, hold)
        w.secretSpells[430], w.aurasSecret = false, false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("an added name with no spell preserves a new spell read in the same scan", function()
    local w = startedDrink(81, 30)
    local changed = w:drink(81, 30)
    changed.spellId = 431
    w.auras = { changed }
    w:event("UNIT_AURA", "player", { addedAuras = { { name = "Drink", auraInstanceID = 81 } } })
    w.secretSpells[431] = true
    w:buffs()
    expect(w.chat, hold)
    w.secretSpells[430], w.secretSpells[431] = true, false
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("MEAL-NEW-SLOT a newly hidden aura slot invalidates an earlier drink removal", function()
    for _, keepFirstHidden in ipairs({ true, false }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 73 }
        w:buffs(w:drink(81, 30), shield)
        w:nextFrame()
        w:power(client.secret)
        w.auras, w.secretIndex = { shield }, 1
        removed(w, 81)
        w:nextFrame()
        expect(w.chat, hold)

        local replacement = w:drink(82, 30)
        w.auras = { shield, replacement }
        w.secretIndex = keepFirstHidden and 1 or nil
        local indexSecret = w.api.C_Secrets.ShouldUnitAuraIndexBeSecret
        w.api.C_Secrets.ShouldUnitAuraIndexBeSecret = function(unit, index, filter)
            return index == 2 or indexSecret(unit, index, filter)
        end
        fullUpdate(w)
        w:power(25)
        removed(w, 81)
        expect(w.chat, hold)

        w.secretIndex = nil
        w.api.C_Secrets.ShouldUnitAuraIndexBeSecret = indexSecret
        fullUpdate(w)
        expect(w.chat, hold, hold)
        w:nextFrame()
        w:buffs(shield)
        expect(w.chat, hold, hold, done)
    end
end)

for _, signal in ipairs({ "movement", "refill" }) do
    test("MEAL-REPLACEMENT a replacement before chat unlocks supersedes a pending " .. signal .. " Done", function()
        for _, replacement in ipairs({ false, true }) do
            local w = startedDrink(81, 45)
            w.locked = true
            finishSignal(w, signal)
            w.mana = 70
            w:buffs(w:drink(replacement and 82 or 81, 45))
            w:nextFrame()
            unlock(w)
            if replacement or signal == "refill" then expect(w.chat, hold) else expect(w.chat, hold, done) end
            w:buffs()
            fullUpdate(w)
            if replacement or signal == "movement" then expect(w.chat, hold, done) else expect(w.chat, hold) end
        end
    end)
end

test("MEAL-NEW-SPELL a movement or refill cannot reveal a newly restricted replacement spell", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        local w = startedDrink(81, 45)
        local replacement = w:drink(82, 45)
        replacement.spellId = 431
        w.auras, w.secretSpells[431] = { replacement }, true
        finishSignal(w, signal)
        expect(w.chat, hold)
        w.secretSpells[431] = false
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("MEAL-MAXIMUM a shrinking maximum cannot complete the health part of a mixed refill", function()
    local w = immediate()
    w.health = 100
    w:buffs(w:drink(81, 45), w:food(82, 45))
    w:nextFrame()
    w.healthMax = 150 + draw(100)
    w:heal(100 + draw(49))
    w.healthMax = 100
    w:heal(100)
    w:power(100)
    expect(w.chat, hold)
    w:heal(90)
    w:heal(100)
    expect(w.chat, hold, done)
end)

test("MEAL-HIDDEN-ID a known replacement spell stays protected when its aura instance ID is hidden", function()
    for _, reload in ipairs({ false, true }) do
        local w = startedDrink(81, 45)
        local replacement = w:drink(client.secret, 45)
        replacement.spellId = 431
        w.auras, w.secretSpells[431] = { replacement }, true
        w:event("UNIT_AURA", "player", { addedAuras = { replacement }, removedAuraInstanceIDs = { 81 } })
        expect(w.chat, hold)
        if reload then
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.reloading, world.zone, world.serverNow = true, "party", w.serverNow
                world.secretSpells[431] = true
            end)
        end
        w:buffs()
        if reload then expect(w.chat) else expect(w.chat, hold) end
        w.secretSpells[431] = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        fullUpdate(w)
        if reload then expect(w.chat, done) else expect(w.chat, hold, done) end
    end
end)

test("MEAL-SAME-ID a same-instance refresh cancels a blocked finish live and after reload", function()
    for _, reload in ipairs({ false, true }) do
        for _, refreshed in ipairs({ false, true }) do
            local w = immediate()
            w.now = 100
            w:buffs(w:drink(81, 130))
            w:advance(2)
            w.locked = true
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)
            if reload then
                w:event("PLAYER_LOGOUT")
                local serverNow = w.serverNow
                w = client.new(w.api.HoldThePullDB, function(world)
                    world.locked, world.reloading, world.serverNow = true, true, serverNow
                    world.auras = { world:drink(81, 28) }
                end)
            end
            if refreshed then w:buffs(w:drink(81, w.now + 60)) end
            unlock(w)
            expectQueuedFinish(w, reload, not refreshed)
            w:buffs()
            expectQueuedFinish(w, reload, true)
        end
    end
end)

for _, signal in ipairs({ "movement", "refill" }) do
    test("MEAL-DEFERRED-END an unannounced replacement finishes the original Hold on " .. signal, function()
        local w = immediate()
        w:event("GROUP_JOINED", 1, "original")
        w:buffs(w:drink(81, 60))
        w:advance(2)
        w.locked = true
        w:buffs()
        w:power(75)
        w:buffs(w:drink(82, 90))
        unlock(w)
        expect(w.chat, hold)
        finishSignal(w, signal)
        expect(w.chat, hold, done)
        fullUpdate(w)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

local function wholeSecondClock(w)
    w.api.GetServerTime = function() return math.floor(w.serverNow + 0.5) end
end

for _, kind in ipairs({ "food", "drink" }) do
    test("MEAL-START-SWITCH turning off new " .. kind .. " alerts leaves both mixed-meal resources required", function()
        for _, reload in ipairs({ false, true }) do
            local w = immediate()
            w:buffs(w:drink(137, 30), w:food(138, 30))
            w:nextFrame()
            if kind == "food" then w:set("foods", false) else w:set("manaPercent", 0) end
            expect(w.chat, hold)
            if reload then
                w:event("PLAYER_LOGOUT")
                w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                    world.now, world.serverNow, world.reloading, world.zone = w.now, w.serverNow, true, w.zone
                    world.mana, world.health, world.auras = w.mana, w.health, w.auras
                end)
            else
                w.chat = {}
            end
            expect(w.chat)
            local enabled, disabled = w.heal, w.power
            if kind == "food" then enabled, disabled = w.power, w.heal end
            enabled(w, 100)
            expect(w.chat)
            disabled(w, 100)
            expect(w.chat, done)
            fullUpdate(w)
            w:buffs()
            expect(w.chat, done)
        end
    end)
end

test("an announced meal can finish refilling after its start switch is turned off", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, mixed in ipairs({ false, true }) do
            local w = immediate()
            local meal = w[kind](w, 137, 30)
            if mixed and kind == "food" then
                w.mana = 100
                w:buffs(meal, w:drink(138, 30))
            elseif mixed then
                w.health = 100
                w:buffs(meal, w:food(138, 30))
            else
                w:buffs(meal)
            end
            w:nextFrame()
            w:set(kind .. "s", false)
            expect(w.chat, hold)
            if kind == "food" then w:heal(100) else w:power(100) end
            expect(w.chat, hold, done)
        end
    end
end)

for _, restriction in ipairs({ "meal slot", "all auras", "known spell" }) do
    test("MEAL-HIDDEN-MOVE movement waits for the same meal after a restriction on " .. restriction, function()
        for _, reload in ipairs({ false, true }) do
            for _, change in ipairs({ "same", "new instance", "new spell", "renewal", "gone" }) do
                local w = immediate()
                local meal = w:drink(137, 30)
                w:buffs(meal)
                w:advance(draw(30) / 32)
                w.secretIndex = restriction == "meal slot" and 1 or nil
                w.aurasSecret = restriction == "all auras"
                w.secretSpells[430] = restriction == "known spell"
                w:event("PLAYER_STARTED_MOVING")
                expect(w.chat, hold)
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                        world.reloading, world.zone, world.now, world.serverNow = true, "party", w.now, w.serverNow
                        world.secretIndex, world.aurasSecret = w.secretIndex, w.aurasSecret
                        world.auras, world.secretSpells[430] = { meal }, w.secretSpells[430]
                    end)
                else
                    w.chat = {}
                end
                expect(w.chat)
                if change == "new instance" then meal.auraInstanceID = 137 + draw(100000) end
                if change == "new spell" then meal.spellId = 431 end
                if change == "renewal" then meal.expires = 30 + draw(12) / 8 end
                if change == "gone" then w.auras, w.mana = {}, client.secret end
                w.secretIndex, w.aurasSecret, w.secretSpells[430] = nil, false, false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                fullUpdate(w)
                if change ~= "same" and change ~= "gone" then
                    expect(w.chat)
                    w:event("PLAYER_STARTED_MOVING")
                end
                expect(w.chat, done)
                w:buffs()
                expect(w.chat, done)
            end
        end
    end)
end

test("a name without the original spell ID cannot confirm movement while the meal was hidden", function()
    for _, spell in ipairs({ 430, 431 }) do
        local w, meal = startedDrink(137, 30)
        w.secretIndex = 1
        w:event("PLAYER_STARTED_MOVING")
        w.secretIndex, meal.spellId = nil, nil
        fullUpdate(w)
        expect(w.chat, hold)
        meal.spellId = spell
        fullUpdate(w)
        if spell == 431 then
            expect(w.chat, hold)
            w:event("PLAYER_STARTED_MOVING")
        end
        expect(w.chat, hold, done)
    end
end)

test("MEAL-ORDER a move finishes a hidden renewal only when it follows the last reported update", function()
    for _, laterUpdate in ipairs({ false, "named", "restricted", "unreadable IDs", "full scan" }) do
        for _, reload in ipairs({ false, true }) do
            local w = immediate()
            local meal = w:drink(137, 30)
            local shield = { name = "Shield", spellId = 17, auraInstanceID = 212 }
            w:buffs(meal, shield)
            w:nextFrame()
            w.secretIndex, meal.expires = 1, 45
            w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 137 } })
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)
            if reload then
                w:event("PLAYER_LOGOUT")
                w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                    world.reloading, world.zone, world.now, world.serverNow = true, "party", w.now, w.serverNow
                    world.secretIndex, world.auras = 1, { meal, shield }
                end)
            else
                w.chat = {}
            end
            if laterUpdate then
                meal.expires = 60
                w.aurasSecret = laterUpdate == "restricted"
                if laterUpdate == "full scan" then
                    fullUpdate(w)
                else
                    local updates = laterUpdate == "unreadable IDs" and client.secret or { 137 }
                    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = updates })
                end
                w.aurasSecret = false
            else
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 212 } })
            end
            expect(w.chat)
            w.secretIndex = nil
            fullUpdate(w)
            if laterUpdate then
                expect(w.chat)
                w:event("PLAYER_STARTED_MOVING")
            end
            expect(w.chat, done)
            fullUpdate(w)
            expect(w.chat, done)
        end
    end
end)

test("Hold-frame movement out of combat is ignored even if the meal slot is hidden", function()
    local w = immediate()
    w:buffs(w:drink(137, 30))
    w.secretIndex = 1
    w:event("PLAYER_STARTED_MOVING")
    w:nextFrame()
    w.secretIndex = nil
    fullUpdate(w)
    expect(w.chat, hold)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
end)

test("a different restricted spell first seen on movement needs a fresh finish", function()
    local w = startedDrink(137, 30)
    local replacement = w:drink(137, 30)
    replacement.spellId = 431
    w.secretSpells[431], w.auras = true, { replacement }
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold)
    w.secretSpells[431] = false
    fullUpdate(w)
    expect(w.chat, hold)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
end)

test("movement with a hidden meal waits through an unreadable addition and removal", function()
    for _, replacement in ipairs({ false, true }) do
        local w = startedDrink(137, 30)
        w.secretIndex = 1
        w:event("PLAYER_STARTED_MOVING")
        w.auras = { replacement and w:food(138, 45) or { spellId = 17, name = "Shield", auraInstanceID = 138 } }
        w:event("UNIT_AURA", "player", { addedAuras = client.secret, removedAuraInstanceIDs = { 137 } })
        removed(w, 137)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        if replacement then
            expect(w.chat, hold)
            w:buffs()
        end
        expect(w.chat, hold, done)
    end
end)

test("a different meal spell with a hidden instance ID cancels earlier movement", function()
    local w, drink = startedDrink(137, 30)
    w.secretIndex = 1
    w:event("PLAYER_STARTED_MOVING")
    local food = w:food(client.secret, 45)
    w.auras = { drink, food }
    w:event("UNIT_AURA", "player", { addedAuras = { food } })
    expect(w.chat, hold)
    w.secretIndex = nil
    w:buffs(drink)
    expect(w.chat, hold)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
end)

for _, hidden in ipairs({ "food", "drink" }) do
    for _, visibility in ipairs({ "hidden slot", "secret spell", "no earlier update" }) do
        for _, later in ipairs({ false, "visible", "hidden", "unreported" }) do
            local name = ("MEAL-MOVE-COMPANION %s, %s, later %s"):format(hidden, visibility, tostring(later))
            test(name, function()
                local w, id = immediate(), draw(100000)
                local food, drink = w:food(id, 30), w:drink(id + 1, 30)
                food.spellId, drink.spellId = 25695, 25696
                local hiddenIndex = hidden == "food" and 1 or 2
                local companion, visible = food, drink
                if hidden == "drink" then companion, visible = drink, food end
                w:buffs(food, drink)
                expect(w.chat, hold)
                w:nextFrame()
                if visibility ~= "secret spell" then w.secretIndex = hiddenIndex end
                if visibility ~= "no earlier update" then
                    local read = hideDuration(w, visible.auraInstanceID)
                    visible.expires = 31 + draw(20)
                    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { visible.auraInstanceID } })
                    w.api.C_UnitAuras.GetAuraDuration = read
                end
                w.secretSpells[companion.spellId] = visibility == "secret spell"
                w:event("PLAYER_STARTED_MOVING")
                expect(w.chat, hold)
                if later then
                    local aura = later == "visible" and visible or companion
                    aura.expires = 55 + draw(20)
                    if later ~= "unreported" then
                        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { aura.auraInstanceID } })
                    end
                end
                expect(w.chat, hold)
                w.secretIndex, w.secretSpells[companion.spellId] = nil, false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                fullUpdate(w)
                if later then
                    expect(w.chat, hold)
                    w:event("PLAYER_STARTED_MOVING")
                end
                expect(w.chat, hold, done)
                w:buffs()
                expect(w.chat, hold, done)
            end)
        end
    end
end

test("movement with a hidden meal finishes for the original group after a route change", function()
    local w = immediate()
    w:event("GROUP_JOINED", 1, "original")
    w:buffs(w:drink(137, 30))
    w:nextFrame()
    w.aurasSecret = true
    w:event("PLAYER_STARTED_MOVING")
    w.group = "INSTANCE_CHAT"
    w:event("GROUP_ROSTER_UPDATE")
    w.aurasSecret = false
    fullUpdate(w)
    expect(w.chat, hold)
    w.group = "RAID"
    w:event("GROUP_JOINED", 1, "original")
    w:event("GROUP_ROSTER_UPDATE")
    fullUpdate(w)
    expect(w.chat, hold, "RAID " .. client.done)
end)

test("MEAL-UPDATED-RELOAD a queued finish earned after a meal update survives its first readable expiry", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, reload in ipairs({ false, true }) do
            for _, updatedAgain in ipairs({ false, true }) do
                local w = immediate()
                local meal = w:drink(81, 30)
                w:buffs(meal)
                w:advance(0.25)
                w.locked = true
                w:power(100)
                local readDuration = hideDuration(w)
                meal.expires = 45
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
                w:power(75)
                finishSignal(w, signal)
                expect(w.chat, hold)
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                        world.now, world.serverNow, world.reloading, world.locked = w.now, w.serverNow, true, true
                        world.auras, world.mana = { meal }, w.mana
                        readDuration = hideDuration(world)
                    end)
                else
                    w.chat = {}
                end
                if updatedAgain then
                    meal.expires = 60
                    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
                end
                expect(w.chat)
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                w.locked = false
                fullUpdate(w)
                if updatedAgain then
                    expect(w.chat)
                    w:event("PLAYER_STARTED_MOVING")
                end
                expect(w.chat, done)
                w:buffs()
                expect(w.chat, done)
            end
        end
    end
end)

local function restrictAtFour(w)
    w:advance(4 - w.now)
    w.aurasSecret = true
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, hold)
end

local function reloadRestricted(w, now)
    w:event("PLAYER_LOGOUT")
    return client.new(client.copySave(w.api.HoldThePullDB), function(world)
        world.now, world.serverNow, world.reloading, world.aurasSecret = now, w.serverNow, true, true
        world.group, world.mana, world.auras = w.group, w.mana, w.auras
        wholeSecondClock(world)
    end)
end

local function checkSavedExpiry(kind, deferred, reloadAt, duration, shield, channel)
    local w = client.new({ chatTime = false, bannerCountdown = false, foods = not deferred }, wholeSecondClock)
    local id = draw(100000)
    local meal = w[kind](w, id + 1, 5)
    if deferred then
        w:buffs(w:drink(id, 30))
        w:advance(2)
        w.locked = true
        w:buffs()
        w:power(60 + draw(39))
    end
    shield = shield and { spellId = 17, name = "Shield", auraInstanceID = id + 2 } or nil
    w:buffs(meal, shield)
    w.locked = false
    if channel == "RAID" then
        w.group = channel
        w:event("GROUP_ROSTER_UPDATE")
    end
    w:advance(3.75 - w.now)
    if shield then w.secretIndex = 2 end
    local read = w.api.C_UnitAuras.GetAuraDuration
    if duration == "extended" then meal.expires = 8 + draw(20)
    elseif duration ~= "timed" then w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end end
    fullUpdate(w)
    if duration == "readable again" then
        w.api.C_UnitAuras.GetAuraDuration = read
        fullUpdate(w)
    end
    restrictAtFour(w)
    local deadline = w.serverNow + 2
    if reloadAt then w = reloadRestricted(w, reloadAt) else w.chat = {} end
    w:buffs(shield)
    w:advance(1 + draw(31) / 32)
    expect(w.chat)
    w.aurasSecret, w.secretIndex = false, nil
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    if duration == "timed" or duration == "readable again" then
        w:advance(deadline - w.serverNow - 1 / 64)
        fullUpdate(w)
        expect(w.chat)
        w:advance(1 / 64)
    end
    expect(w.chat, channel .. " " .. client.done)
    w:advance(1)
    fullUpdate(w)
    expect(w.chat, channel .. " " .. client.done)
end

for _, kind in ipairs({ "drink", "food" }) do
    for _, deferred in ipairs({ false, true }) do
        for _, reloadAt in ipairs({ false, 0, 4 }) do
            for _, duration in ipairs({ "timed", "unreadable", "extended", "readable again" }) do
                local name = ("MEAL-SAVED-CLOCK %s %s %s reload %s"):format(kind,
                    deferred and "deferred" or "active", duration, tostring(reloadAt))
                test(name .. " behind a shield", function()
                    checkSavedExpiry(kind, deferred, reloadAt, duration, true, "PARTY")
                end)
                if duration == "timed" or duration == "unreadable" then
                    test(name .. " without a shield", function()
                        checkSavedExpiry(kind, deferred, reloadAt, duration, false, deferred and "RAID" or "PARTY")
                    end)
                end
            end
        end
    end
end

test("an early removal after a restricted reload finishes a mixed break immediately", function()
    for _, foodExpiry in ipairs({ 9, false }) do
        local w = client.new({ chatTime = false, bannerCountdown = false }, wholeSecondClock)
        w:buffs(w:drink(81, 5), w:food(82, foodExpiry or nil))
        restrictAtFour(w)
        w = reloadRestricted(w, 30)
        w:buffs()
        w:advance(1.25)
        expect(w.chat)
        w.aurasSecret = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, done)
    end
end)

test("MEAL-ZERO-CLOCK a second restricted reload remembers an expiry at or before the new clock's origin", function()
    for _, elapsed in ipairs({ 1, 1 + draw(30) / 8 }) do
        local w = client.new({ chatTime = false, bannerCountdown = false }, wholeSecondClock)
        w:buffs(w:drink(81, 5))
        restrictAtFour(w)
        w:advance(elapsed)
        w = reloadRestricted(w, 0)
        w:buffs()
        w:advance(0.25)
        w = reloadRestricted(w, w.now)
        w.aurasSecret, w.secretSpells[430] = false, true
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(2)
        expect(w.chat)
        w.secretSpells[430] = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, done)
    end
end)

test("MEAL-HIDDEN-DURATION a queued finish needs a readable duration for the same aura", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, renew in ipairs({ false, true }) do
            for _, reload in ipairs({ false, true }) do
                local w = immediate()
                w:buffs(w:drink(81, 30))
                w:advance(2)
                w.locked = true
                finishSignal(w, signal)
                expect(w.chat, hold)
                local expires = renew and 60 or 30
                local readDuration = hideDuration(w)
                w:buffs(w:drink(81, expires))
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(w.api.HoldThePullDB, function(world)
                        world.reloading, world.now, world.serverNow, world.locked = true, w.now, w.serverNow, true
                        world.mana, world.auras = w.mana, { world:drink(81, expires) }
                        readDuration = hideDuration(world)
                    end)
                end
                unlock(w)
                expectQueuedFinish(w, reload, false)
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                fullUpdate(w)
                expectQueuedFinish(w, reload, not renew)
                w:buffs()
                expectQueuedFinish(w, reload, true)
            end
        end
    end
end)

test("an independent move or confirmed removal can end a drink while its duration is unreadable", function()
    for _, ending in ipairs({ "movement", "removal" }) do
        local w = immediate()
        w:buffs(w:drink(81, 30))
        w:advance(2)
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
        w:buffs(w:drink(81, 60))
        unlock(w)
        expect(w.chat, hold)
        if ending == "movement" then w:event("PLAYER_STARTED_MOVING") else w:buffs() end
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("MEAL-OLD-COMPANION a queued finish waits for the mixed meal's hidden companion", function()
    for _, renewal in ipairs({ false, true }) do
        local w = immediate()
        local drink = w:drink(81, 30)
        w:buffs(drink, w:food(82, 30))
        w:advance(2)
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        w.secretIndex = 2
        w:buffs(drink, w:food(82, renewal and 60 or 30))
        unlock(w)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        if renewal then expect(w.chat, hold) else expect(w.chat, hold, done) end
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

local function checkFinishWithHiddenDuration(signal, expiry, foodExpiry, reuseID)
    local w = immediate()
    if foodExpiry then w.health = 100 end
    w:buffs(w:drink(81, reuseID and 45 or 30))
    w:advance(2)
    if not foodExpiry then w:buffs(w:drink(81, 45)) end
    w.locked = true
    if foodExpiry then w:event("PLAYER_STARTED_MOVING") end

    local food, shield
    if foodExpiry then food = w:food(82, foodExpiry) end
    if reuseID then
        local stamina = { spellId = 1243, name = "Fortitude", auraInstanceID = 81 }
        shield = { spellId = 17, name = "Shield", auraInstanceID = 83 }
        w.secretIndex = 3
        w:buffs(stamina, food, shield)
        w.secretIndex = nil
    end
    local readDuration = hideDuration(w, food and 81)
    if not food then finishSignal(w, signal) end
    w:buffs(w:drink(81, expiry), food, shield)
    if food then finishSignal(w, signal) end
    unlock(w)
    expect(w.chat, hold)
    w.api.C_UnitAuras.GetAuraDuration = readDuration
    fullUpdate(w)
    local previousExpiry = food and 30 or 45
    expectQueuedFinish(w, false, not reuseID and signal ~= "none" and expiry == previousExpiry)
    w:buffs()
    expect(w.chat, hold, done)
end

test("MEAL-LAST-DURATION the last readable expiry survives a finish with hidden duration", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, expiry in ipairs({ 45, 60 }) do
            checkFinishWithHiddenDuration(signal, expiry)
        end
    end
end)

test("MEAL-MIXED-DURATION adding Food retains a continuing Drink's expiry for the next finish", function()
    for _, signal in ipairs({ "none", "movement", "refill" }) do
        for _, expiry in ipairs({ 30, 60 }) do
            checkFinishWithHiddenDuration(signal, expiry, 45)
        end
    end
end)

test("MEAL-NEW-HIDDEN removing a visible drink leaves a newly hidden companion unresolved", function()
    for _, event in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_POWER_UPDATE" }) do
        local w = immediate()
        local original, companion = w:drink(81, 30), w:food(82, 60)
        w:buffs(original)
        w:advance(2)
        w.locked = true
        w.auras, w.secretIndex = { original, companion }, 2
        w:event(event, "player", "MANA")
        w.auras, w.secretIndex = { companion }, 1
        removed(w, 81)
        unlock(w)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("MEAL-ID-REUSE a Drink cannot inherit an expiry from before another buff used its ID", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        checkFinishWithHiddenDuration(signal, 25, 50, true)
    end
end)

local function playerAction(w, event)
    if event == "PLAYER_STARTED_MOVING" then
        w:event(event)
    elseif event == "UNIT_SPELLCAST_SENT" then
        w:event(event, "player", client.secret, "Cast-1", 585)
    else
        w:event(event, "player", "Cast-1", 585, 1)
    end
end

test("COMBAT-ACTION a live drink survives movement, a failed send and a cast", function()
    for _, event in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START" }) do
        for _, hidden in ipairs({ false, true }) do
            local w = startedDrink(81, 30)
            local start = assert(w.markers[1])
            client.setCombat(w, true)
            w.aurasSecret = hidden
            playerAction(w, event)
            expect(w.chat, hold)
            expect(w.markers, start)
            w:advance(0.25)
            w.aurasSecret = false
            fullUpdate(w)
            expect(w.chat, hold)
            expect(w.markers, start)
            client.setCombat(w, false)
            expect(w.chat, hold)
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("standing while only teammates fight sends Done", function()
    local w = startedDrink(81, 30)
    w.api.UnitAffectingCombat = function(unit) return unit ~= "player" end
    w:event("UNIT_AURA", "party1", { isFullUpdate = true })
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("a live drink on the next frame cancels an apparent combat loss", function()
    local w = immediate()
    local drink = w:drink(81, 30)
    w:buffs(drink)
    local start = assert(w.markers[1])
    client.setCombat(w, true)
    w:buffs()
    w:buffs(drink)
    w:nextFrame()
    expect(w.chat, hold)
    expect(w.markers, start)
    client.setCombat(w, false)
    w:power(100)
    expect(w.chat, hold, done)
end)

test("a drink that continues after combat finishes normally behind an unreadable Shield", function()
    local w = immediate()
    local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
    w:buffs(w:drink(81, 30), shield)
    w:nextFrame()
    client.setCombat(w, true)
    w.secretIndex = 2
    w:event("PLAYER_STARTED_MOVING")
    client.setCombat(w, false)
    expect(w.chat, hold)
    w.secretIndex = nil
    w:buffs(shield)
    expect(w.chat, hold, done)
end)

test("Interrupted waits for dungeon chat to unlock after combat", function()
    for _, banner in ipairs({ false, true }) do
        local w = party({ chatTime = false, bannerCountdown = false, sendBanner = banner })
        w.api.Enum.AddOnRestrictionType = { Chat = 5 }
        local function chatChanged(locked)
            w.locked = locked
            w:event("ADDON_RESTRICTION_STATE_CHANGED", w.api.Enum.AddOnRestrictionType.Chat)
        end
        w:buffs(w:drink(81, 30))
        local start = w.markers[1]
        local id = banner and assert(start:match("^PARTY D3:(%x+):0$"))
        w:nextFrame()
        client.setCombat(w, true)
        chatChanged(true)
        w:buffs()
        client.setCombat(w, false)
        w:advance(32)
        chatChanged(true)
        expect(w.chat, hold)
        local unlockedAt = w.now
        chatChanged(false)
        expect(w.chat, hold, "PARTY " .. interrupted)
        expect(w.chatTimes, 0, unlockedAt)
        chatChanged(false)
        fullUpdate(w)
        expect(w.chat, hold, "PARTY " .. interrupted)
        if banner then expect(w.markers, start, "PARTY I1:" .. id) else expect(w.markers) end
        client.assert(w.blockedCalls == 0)
    end
end)

test("COMBAT-ACTION movement waits for a hidden drink to end", function()
    local w = startedDrink(81, 30)
    w.aurasSecret = true
    client.setCombat(w, true)
    w:buffs()
    expect(w.chat, hold)

    w:advance(0.25)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold)
    w.aurasSecret = false
    fullUpdate(w)
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.chatTimes, 0, w.now)
end)

test("COMBAT-ACTION sending a spell neither interrupts a meal nor inspects its target", function()
    local target = setmetatable({}, {
        __tostring = function() error("the target was converted to text") end,
        __index = function() error("the target was read") end,
    })
    local w = client.new({ chatTime = false, bannerCountdown = false }, function(world)
        local isSecret = world.api.issecretvalue
        world.api.issecretvalue = function(value)
            if value == target then world.checkedTarget = true end
            return value == target or isSecret(value)
        end
    end)
    w:buffs(w:food(82, 30))
    w:nextFrame()
    w.aurasSecret = true
    client.setCombat(w, true)
    expect(w.chat, hold)

    w:event("UNIT_SPELLCAST_SENT", "player", target, "Cast-1", 585)
    expect(w.chat, hold)
    client.assert(not w.checkedTarget)
    w:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold)
    w.aurasSecret = false
    w:buffs()
    expect(w.chat, hold, "PARTY " .. interrupted)
end)

test("COMBAT-ACTION spell starts leave a live drink alone", function()
    local w = startedDrink(81, 30)
    client.setCombat(w, true)
    for _, unit in ipairs({ "party1", "pet", client.secret }) do
        w:event("UNIT_SPELLCAST_SENT", unit, client.secret, "Cast-1", 585)
        w:event("UNIT_SPELLCAST_START", unit, "Cast-1", 585, 1)
    end
    for _, spell in ipairs({ 430, 433, 23692, 1226814, 26261 }) do
        w:event("UNIT_SPELLCAST_SENT", "player", client.secret, "Cast-2", spell)
        w:event("UNIT_SPELLCAST_START", "player", "Cast-2", spell, 2)
    end
    expect(w.chat, hold)

    w:event("UNIT_SPELLCAST_START", "player", "Cast-3", 585, 3)
    expect(w.chat, hold)
    w:event("UNIT_SPELLCAST_SENT", "player", client.secret, "Cast-4", 585)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, "PARTY " .. interrupted)
end)

test("COMBAT-ACTION ordinary casts while idle and before combat do not interrupt", function()
    local w = immediate()
    local function cast()
        w:event("UNIT_SPELLCAST_SENT", "player", "Wolf", "Cast-1", 585)
        w:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
    end
    cast()
    client.setCombat(w, true)
    cast()
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat)
    client.setCombat(w, false)

    w:buffs(w:drink(81, 30))
    w:nextFrame()
    cast()
    w:buffs()
    expect(w.chat, hold, done)
end)

test("COMBAT-ACTION loss posts once across aura and combat entry orderings", function()
    local orders = { "action before loss", "loss after entry", "loss before entry", "movement before entry" }
    for _, order in ipairs(orders) do
        local w = startedDrink(81, 30)
        local start = assert(w.markers[1])
        local id = assert(start:match("^PARTY D3:(%x+):0$"))
        w.combat = true
        if order == "loss before entry" then w:buffs() end
        if order == "movement before entry" then w:event("PLAYER_STARTED_MOVING") end
        expect(w.chat, hold, order == "loss before entry" and "PARTY " .. interrupted or nil)
        w:event("PLAYER_REGEN_DISABLED")
        if order == "loss after entry" then w:buffs() end
        local lost = order == "loss before entry" or order == "loss after entry"
        expect(w.chat, hold, lost and "PARTY " .. interrupted or nil)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold, lost and "PARTY " .. interrupted or nil)
        w:buffs()
        expect(w.chat, hold, "PARTY " .. interrupted)
        w:event("UNIT_SPELLCAST_SENT", "player", client.secret, "Cast-1", 585)
        w:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
        fullUpdate(w)
        w:event("PLAYER_STARTED_MOVING")
        client.setCombat(w, false)
        expect(w.chat, hold, "PARTY " .. interrupted)
        expect(w.markers, start, "PARTY I1:" .. id)
    end
end)

test("COMBAT-ACTION a later action cannot repeat an interruption after a visible expiry", function()
    for _, removeAura in ipairs({ false, true }) do
        for _, event in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_SPELLCAST_START" }) do
            for _, delay in ipairs({ 5.25, 81 }) do
                local w = startedDrink(81, 5)
                client.setCombat(w, true)
                w:advance(delay)
                if removeAura then w:buffs() else fullUpdate(w) end
                expect(w.chat, hold, "PARTY " .. interrupted)
                playerAction(w, event)
                client.setCombat(w, false)
                w:buffs()
                w:advance(2)
                expect(w.chat, hold, "PARTY " .. interrupted)
            end
        end
    end
end)

test("COMBAT-ACTION a deadline cannot interrupt a renewed or unreadable meal", function()
    for _, evidence in ipairs({ "all hidden", "another slot hidden", "new hidden slot", "duration hidden",
        "renewed", "removed early" }) do
        for _, event in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_SPELLCAST_START" }) do
            local w, meal = startedDrink(81, 5)
            w.auras[2] = { spellId = 17, name = "Shield", auraInstanceID = 82 }
            if evidence == "another slot hidden" then fullUpdate(w) end
            w.aurasSecret = evidence == "all hidden"
            if evidence == "another slot hidden" or evidence == "new hidden slot" or evidence == "renewed" then
                w.secretIndex = 2
            end
            if evidence == "duration hidden" then hideDuration(w, 81) end
            client.setCombat(w, true)
            if evidence == "removed early" then w:buffs() end
            if evidence == "renewed" then meal.expires = 15 end
            w:advance(6.25)
            playerAction(w, event)
            local ended = evidence == "removed early" or evidence == "another slot hidden"
            expect(w.chat, hold, ended and "PARTY " .. interrupted or nil)
            if evidence == "new hidden slot" then
                w.secretIndex = nil
                fullUpdate(w)
                expect(w.chat, hold, "PARTY " .. interrupted)
            end
        end
    end
end)

test("COMBAT-ACTION revealing an expired meal in combat sends Interrupted", function()
    for _, event in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_SPELLCAST_START" }) do
        local w = immediate()
        local readDuration = hideDuration(w, 81)
        w:buffs(w:drink(81, 5))
        w:nextFrame()
        client.setCombat(w, true)
        w:advance(6)
        expect(w.chat, hold)
        w.api.C_UnitAuras.GetAuraDuration = readDuration
        fullUpdate(w)
        expect(w.chat, hold, "PARTY " .. interrupted)
        playerAction(w, event)
        expect(w.chat, hold, "PARTY " .. interrupted)
    end
end)

test("COMBAT-ACTION a renewed drink can still be interrupted without reading health or mana", function()
    local w, meal = startedDrink(81, 5)
    client.setCombat(w, true)
    w:advance(5.25)
    meal.expires = 20
    local reads = 0
    for _, name in ipairs({ "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax" }) do
        local read = w.api[name]
        w.api[name] = function(...)
            reads = reads + 1
            return read(...)
        end
    end
    w:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, "PARTY " .. interrupted)
    client.assert(reads == 0)
end)

test("COMBAT-ACTION turning off new alerts preserves the finish setting for an announced break", function()
    for _, announceInterrupted in ipairs({ true, false }) do
        local w = startedDrink(81, 30)
        w:set("announceInterrupted", announceInterrupted)
        w.api.SlashCmdList.HTP("toggle")
        client.assert(w.api.HoldThePullDB.enabled == false)
        client.setCombat(w, true)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        w:buffs()
        if announceInterrupted then expect(w.chat, hold, "PARTY " .. interrupted)
        else expect(w.chat, hold) end
    end
end)

test("COMBAT-ACTION a hidden loss first confirmed after combat sends Done once", function()
    local w = startedDrink(81, 30)
    w.aurasSecret = true
    client.setCombat(w, true)
    w:buffs()
    expect(w.chat, hold)
    client.setCombat(w, false)
    expect(w.chat, hold)
    w.aurasSecret = false
    fullUpdate(w)
    expect(w.chat, hold, done)

    w:event("PLAYER_STARTED_MOVING")
    w:event("UNIT_SPELLCAST_SENT", "player", client.secret, "Cast-1", 585)
    w:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
    client.setCombat(w, true)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
end)

for _, restrictionFirst in ipairs({ true, false }) do
    local first = restrictionFirst and "restriction update" or "combat exit"
    test("OPEN-WORLD REPRO hidden loss with " .. first .. " first posts Done once", function()
        local w = immediate()
        w.zone = "none"
        w:buffs(w:drink(81, 30))
        local start = assert(w.markers[1])

        w:nextFrame()
        w.aurasSecret = true
        client.setCombat(w, true)
        w:buffs()
        w:advance(4)
        expect(w.chat, hold)

        w.combat = false
        if restrictionFirst then
            w.aurasSecret = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        w:event("PLAYER_REGEN_ENABLED")
        if not restrictionFirst then
            w.aurasSecret = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        fullUpdate(w)
        w:advance(1)
        expect(w.chat, hold, done)
        expect(w.markers, start)
    end)
end

test("a meal loss first confirmed in player combat posts once at entry", function()
    for _, entryFirst in ipairs({ false, true }) do
        local w = startedDrink(81, 30)
        local start = assert(w.markers[1])
        local id = assert(start:match("^PARTY D3:(%x+):0$"))
        w.aurasSecret = true
        w:buffs()
        w:advance(1)
        w.combat, w.aurasSecret = true, false
        if entryFirst then w:event("PLAYER_REGEN_DISABLED") end
        fullUpdate(w)
        if not entryFirst then w:event("PLAYER_REGEN_DISABLED") end
        client.setCombat(w, false)
        expect(w.chat, hold, "PARTY " .. interrupted)
        expect(w.markers, start, "PARTY I1:" .. id)
    end
end)

for _, gate in ipairs({ "route", "zone", "lockdown", "secret lockdown", "throwing lockdown",
    "Interrupted toggle", "chat toggle", "missing send", "throwing send" }) do
    test("combat loss respects " .. gate .. " at delivery", function()
        for _, recoverInCombat in ipairs({ false, true }) do
            local w = immediate()
            w:buffs(w:drink(81, 30))
            local start = assert(w.markers[1])
            local id = assert(start:match("^PARTY D3:(%x+):0$"))
            w:nextFrame()
            client.setCombat(w, true)
            local api = w.api
            local group, zone, lockdown, send = api.IsInGroup, w.zone, api.C_ChatInfo.InChatMessagingLockdown,
                api.C_ChatInfo.SendChatMessage
            if gate == "route" then api.IsInGroup = function() return client.secret end end
            if gate == "zone" then w.zone = client.secret end
            if gate == "lockdown" then w.locked = true end
            if gate == "secret lockdown" then w.locked = client.secret end
            if gate == "throwing lockdown" then
                api.C_ChatInfo.InChatMessagingLockdown = function() error("lockdown unavailable") end
                w.locked = true
            end
            if gate == "Interrupted toggle" then w:set("announceInterrupted", false) end
            if gate == "chat toggle" then w:set("partyChat", false) end
            if gate == "missing send" then api.C_ChatInfo.SendChatMessage = nil end
            if gate == "throwing send" then api.C_ChatInfo.SendChatMessage = function() error("send refused") end end
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)
            if not recoverInCombat then
                w:buffs()
                client.setCombat(w, false)
                expect(w.chat, hold)
            end

            api.IsInGroup, w.zone, w.locked = group, zone, false
            api.C_ChatInfo.InChatMessagingLockdown, api.C_ChatInfo.SendChatMessage = lockdown, send
            w:set("announceInterrupted", true)
            w:set("partyChat", true)
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
            if recoverInCombat then
                w:buffs()
                client.setCombat(w, false)
            end
            fullUpdate(w)
            w:advance(3)
            local delayed = gate == "route" or gate == "zone" or gate:find("lockdown")
            expect(w.chat, hold, (recoverInCombat or delayed) and "PARTY " .. interrupted or nil)
            expect(w.markers, start, "PARTY I1:" .. id)
            client.assert(w.blockedCalls == 0)
        end
    end)
end

test("a combat aura gap ends when a readable scan finds the meal still active", function()
    for _, fighting in ipairs({ true, false }) do
        local w, drink = startedDrink(81, 30)
        w.aurasSecret = true
        client.setCombat(w, true)
        fullUpdate(w)
        w.aurasSecret = false
        if not fighting then client.setCombat(w, false) end
        w:buffs(drink)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, fighting and "PARTY " .. interrupted or done)
    end
end)

test("a loss first seen after loading and combat sends Done", function()
    for _, startedBeforeLoading in ipairs({ true, false }) do
        local w = startedDrink(81, 30)
        local start = assert(w.markers[1])

        if startedBeforeLoading then client.setCombat(w, true) end
        w:event("LOADING_SCREEN_ENABLED")
        w:event("PLAYER_LEAVING_WORLD")
        if not startedBeforeLoading then client.setCombat(w, true) end
        w:buffs()
        client.setCombat(w, false)
        w:event("PLAYER_ENTERING_WORLD", false, false)
        w:event("LOADING_SCREEN_DISABLED")
        fullUpdate(w)
        expect(w.chat, hold, done)
        expect(w.markers, start)
    end
end)

test("SEATED a drink expires at half mana with a hidden Shield", function()
    for _, removal in ipairs({ "still listed", "before the timer", "during grace" }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w.mana = 50
        w:buffs(shield, w:drink(81, 2))
        w.secretIndex = 1
        if removal == "before the timer" then w.auras = { shield } end
        w:advance(2)
        if removal == "during grace" then w:buffs(shield) end
        w:advance(63 / 64)
        expect(w.chat, hold)
        w:advance(1 / 64)
        expect(w.chat, hold, done)
        expect(w.chatTimes, 0, 3)
        w.secretIndex = nil
        w:buffs(shield)
        w:advance(2)
        expect(w.chat, hold, done)
        client.assert(not w.secretAuraRead and not w.secretInstanceLookup)
    end
end)

test("SEATED a hidden meal needs proof of expiry even after its original deadline", function()
    for _, restricted in ipairs({ true, false }) do
        local w, drink = startedDrink(81, 2)
        w.secretIndex = 1
        w.secretInstances[81] = restricted
        local read = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
        w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(unit, id)
            if w.secretInstances[id] then w.secretInstanceLookup = true end
            return read(unit, id)
        end
        if restricted then w.auras = {} else drink.expires = 5 end
        w:advance(3)
        expect(w.chat, hold)
        client.assert(not w.secretAuraRead and not w.secretInstanceLookup)
        w.secretIndex, w.secretInstances[81] = nil, nil
        fullUpdate(w)
        if not restricted then expect(w.chat, hold) end
        w:advance(3)
        expect(w.chat, hold, done)
    end
end)

test("SEATED an expired Drink cannot finish a mixed meal while Food is hidden", function()
    local w = immediate()
    w:buffs(w:drink(81, 2), w:food(82, 5))
    w.secretIndex = 2
    w:advance(3)
    expect(w.chat, hold)
    w.secretIndex = nil
    fullUpdate(w)
    w:advance(3)
    expect(w.chat, hold, done)
    expect(w.chatTimes, 0, 6)
end)

test("the natural expiry check confirms readable loss once without an aura event", function()
    for _, evidence in ipairs({ "gone", "expired slot", "hidden", "unreported renewal", "reported renewal" }) do
        local w = immediate()
        local meal = w:drink(81, 2)
        w:buffs(meal)
        w:advance(2)
        if evidence == "gone" or evidence == "hidden" then w.auras = {} end
        if evidence == "hidden" then w.aurasSecret = true end
        local renewed = evidence == "reported renewal" or evidence == "unreported renewal"
        if renewed then
            meal.expires = 8
            if evidence == "reported renewal" then fullUpdate(w) end
        end
        local after, scheduled = w.api.C_Timer.After, 0
        w.api.C_Timer.After = function(...)
            scheduled = scheduled + 1
            return after(...)
        end

        w:advance(63 / 64)
        expect(w.chat, hold)
        w:advance(1 / 64)
        local finished = evidence == "gone" or evidence == "expired slot"
        if finished then
            expect(w.chat, hold, done)
            expect(w.chatTimes, 0, 3)
        else
            expect(w.chat, hold)
        end

        if renewed then
            w:advance(5)
            w.auras = {}
            w:advance(63 / 64)
            expect(w.chat, hold)
            w:advance(1 / 64)
            expect(w.chat, hold, done)
            expect(w.chatTimes, 0, 9)
        elseif not finished then
            w:advance(10)
            expect(w.chat, hold)
            client.assert(scheduled == 0, evidence .. " should not trigger polling after the natural grace period")
            w.aurasSecret = false
            w:buffs()
            expect(w.chat, hold, done)
            expect(w.chatTimes, 0, 13)
        end
        w:advance(10)
        expect(w.chat, hold, done)
    end
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("combat preserves a live " .. kind .. " through a full resource reading", function()
        local w = immediate()
        local refill = kind == "drink" and w.power or w.heal
        w:buffs(w[kind](w, 81, 30))
        w:nextFrame()

        client.setCombat(w, true)
        expect(w.chat, hold)
        refill(w, 100)
        fullUpdate(w)
        w:advance(2)
        expect(w.chat, hold)
        refill(w, 25)
        client.setCombat(w, false)
        expect(w.chat, hold)

        refill(w, 100)
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

for _, evidence in ipairs({ "readable scan", "tracked removal", "after a secret scan", "first seen after combat" }) do
    test("standing without moving or casting uses combat at confirmed loss on " .. evidence, function()
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w:buffs(w:drink(81, 30), shield)
        w:nextFrame()
        client.setCombat(w, true)
        expect(w.chat, hold)
        w:advance(0.25)

        if evidence == "readable scan" then
            w:buffs()
        elseif evidence == "tracked removal" then
            w.auras = { shield }
            w.secretIndex, w.mana = 1, client.secret
            removed(w, 81)
            w:nextFrame()
        else
            w.aurasSecret = true
            w:buffs()
            expect(w.chat, hold)
            w.aurasSecret = false
            if evidence == "after a secret scan" then fullUpdate(w) end
        end

        local start = assert(w.markers[1])
        local id = assert(start:match("^PARTY D3:(%x+):0$"))
        expect(w.chat, hold, evidence ~= "first seen after combat" and "PARTY " .. interrupted or nil)
        client.setCombat(w, false)
        fullUpdate(w)
        local late = evidence == "first seen after combat"
        expect(w.chat, hold, late and done or "PARTY " .. interrupted)
        expect(w.markers, start, not late and "PARTY I1:" .. id or nil)
    end)
end

test("losing one meal aura in combat leaves the companion break active", function()
    for _, fighting in ipairs({ true, false }) do
        local w = immediate()
        local food = w:food(82, 30)
        w:buffs(w:drink(81, 30), food)
        w:nextFrame()
        client.setCombat(w, true)
        w:buffs(food)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        if not fighting then client.setCombat(w, false) end
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, fighting and "PARTY " .. interrupted or done)
    end
end)

for _, action in ipairs({ "stand", "move", "cancel" }) do
    test("early " .. action .. " out of combat sends Done below full resources", function()
        local w = immediate()
        w:buffs(w:drink(81, 30), w:food(82, 30))
        w:nextFrame()
        expect(w.chat, hold)
        if action == "move" then
            w:event("PLAYER_STARTED_MOVING")
        elseif action == "stand" then
            w:buffs()
        else
            w.auras = {}
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81, 82 } })
            w:nextFrame()
        end
        expect(w.chat, hold, done)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end)
end

for _, inCombat in ipairs({ false, true }) do
    local setting = inCombat and "interruptedMessage" or "doneMessage"
    test("saved " .. setting .. " reaches the group chat", function()
        local message = inCombat and "Back to the fight." or "Ready to pull."
        local w = party({ chatTime = false, bannerCountdown = false, [setting] = message })
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        if inCombat then
            client.setCombat(w, true)
            w:event("PLAYER_STARTED_MOVING")
        end
        w:buffs()
        expect(w.chat, hold, "PARTY " .. message)
    end)
end

for _, route in ipairs({ "RAID", "INSTANCE_CHAT" }) do
    test("a combat meal loss uses the allowed " .. route .. " chat route", function()
        for _, chatEnabled in ipairs(route == "RAID" and { false, true } or { true }) do
            local w = client.new({ chatTime = false, bannerCountdown = false, raidWarning = true,
                partyChat = chatEnabled, raidChat = chatEnabled, sendBanner = false }, function(world)
                world.group, world.zone, world.assist = route, route == "RAID" and "raid" or "party", true
            end)
            w:buffs(w:drink(81, 30))
            local first = (route == "RAID" and "RAID_WARNING" or route) .. " " .. client.hold
            expect(w.chat, first)
            w:nextFrame()
            client.setCombat(w, true)
            w:event("PLAYER_STARTED_MOVING")
            w:buffs()
            if chatEnabled then expect(w.chat, first, route .. " " .. interrupted)
            else expect(w.chat, first) end
            client.setCombat(w, false)
            w:advance(6)
            fullUpdate(w)
            if chatEnabled then expect(w.chat, first, route .. " " .. interrupted)
            else expect(w.chat, first) end
            expect(w.markers)
            assert(w.blockedCalls == 0)
        end
    end)
end

local combatActions = {
    { "PLAYER_STARTED_MOVING" },
    { "UNIT_SPELLCAST_SENT", "player", client.secret, "Cast-1", 585 },
    { "UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1 },
}
local combatRoutes = {
    { route = "PARTY", text = false },
    { route = "PARTY", text = true, banner = "INSTANCE_CHAT" },
    { route = "RAID", text = true },
    { route = "RAID", text = true, native = true },
    { route = "RAID", text = false, native = true },
    { route = "INSTANCE_CHAT", text = true },
    { route = "INSTANCE_CHAT", text = false },
}
for _, delivery in ipairs(combatRoutes) do
    local route, text, native = delivery.route, delivery.text, delivery.native
    local holdRoute = native and "RAID_WARNING" or route
    local bannerRoute = delivery.banner or route
    for _, action in ipairs(combatActions) do
        test(("COMBAT-ROUTE %s on %s with %s banners and group chat %s")
            :format(action[1], holdRoute, native and "native" or bannerRoute, tostring(text)), function()
            local w = client.new({ chatTime = false, bannerCountdown = false, raidWarning = native,
                partyChat = text, raidChat = text }, function(world)
                world.group, world.zone, world.assist = route, route == "RAID" and "raid" or "party", true
                if delivery.banner then
                    local member = world.api.IsInGroup
                    world.api.IsInGroup = function(category) return category == 2 or member(category) end
                end
            end)
            if delivery.banner then
                w:event("GROUP_JOINED", 1, "Home")
                w:event("GROUP_JOINED", 2, "Instance")
            end
            w:buffs(w:drink(81, 30))
            local chat = (text or native) and { holdRoute .. " " .. client.hold } or {}
            local chatTimes = (text or native) and { 0 } or {}
            local markers, markerID = {}, nil
            if not native then
                markers[1] = assert(w.markers[1])
                markerID = assert(markers[1]:match("^" .. bannerRoute .. " D3:(%x+):0$"))
            end
            w:nextFrame()
            client.setCombat(w, true)
            w:advance(0.25)
            expect(w.chat, unpack(chat))
            expect(w.markers, unpack(markers))

            w:event(unpack(action))
            expect(w.chat, unpack(chat))
            expect(w.markers, unpack(markers))
            w:advance(0.125)
            w:buffs()
            if text then chat[2], chatTimes[2] = route .. " " .. interrupted, w.now end
            if markerID then markers[2] = bannerRoute .. " I1:" .. markerID end
            expect(w.chat, unpack(chat))
            expect(w.chatTimes, unpack(chatTimes))
            expect(w.markers, unpack(markers))

            for _, replay in ipairs(combatActions) do w:event(unpack(replay)) end
            w:buffs()
            client.setCombat(w, false)
            w:advance(6)
            fullUpdate(w)
            expect(w.chat, unpack(chat))
            expect(w.markers, unpack(markers))
            if route == "PARTY" then
                expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
                expect(w.sounds, 8959)
            else
                expect(w.warnings)
                expect(w.sounds)
            end
            assert(w.blockedCalls == 0)
        end)
    end
end

test("combat break loss clears only the matching peer receipt without a banner or sound", function()
    for _, matches in ipairs({ false, true }) do
        local sender = party({ chatTime = false, bannerCountdown = false, partyChat = false })
        local peer = client.new({ chatTime = false, bannerCountdown = false }, function(w)
            w.zone = "party"
            w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
        end)
        sender:event("GROUP_JOINED", 1, "Party-A")
        peer:event("GROUP_JOINED", 1, "Party-A")
        sender:buffs(sender:drink(81, 30))
        local start, id = sender.markers[1]:match("^PARTY (D3:(%x+):0)$")
        assert(start)
        local warning = "Hold the pull, Mira is eating/drinking."
        peer:receive(start, "Mira")
        expect(peer.warnings, warning)

        sender:nextFrame()
        client.setCombat(sender, true)
        sender:buffs()
        local clear = "I1:" .. id
        expect(sender.markers, "PARTY " .. start, "PARTY " .. clear)
        expect(sender.chat)
        client.setCombat(peer, true)
        peer:receive("F1:" .. id, "Mira")
        peer:receive(clear, "Paz Other")
        peer:receive("I1:abc", "Mira")
        peer:receive(clear, "Mira", "RAID")
        if matches then
            peer:receive(clear, "Mira")
            peer:receive(clear, "Mira")
        end
        client.setCombat(peer, false)
        peer:receive("F1:" .. id, "Mira")
        peer:receive(start, "Mira")
        if matches then expect(peer.warnings, warning) else expect(peer.warnings, warning, client.done) end
        expect(peer.sounds, 8959)
        expect(peer.printed)
    end
end)

local function rejoinPartyA(world, loaded)
    loaded()
    world:event("PLAYER_LOGIN")
    world:event("GROUP_JOINED", 1, "Party-A")
    world:event("GROUP_ROSTER_UPDATE")
    world:event("PLAYER_ENTERING_WORLD", false, true)
end

for _, chatLocked in ipairs({ false, true }) do
    local restricted = chatLocked and "locked" or "open"
    test("only the silent clear survives reload with chat " .. restricted, function()
        local w = party({ chatTime = false, bannerCountdown = false, ready = false, announceInterrupted = true })
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 30))
        local start, id = w.markers[1]:match("^PARTY (D3:(%x+):0)$")
        assert(start)
        w:nextFrame()
        w.locked, w.addonRestricted = chatLocked, true
        client.setCombat(w, true)
        w:event("PLAYER_STARTED_MOVING")
        w:buffs()
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if chatLocked then expect(w.chat, hold) else expect(w.chat, hold, "PARTY " .. interrupted) end
        expect(w.markers, "PARTY " .. start)
        assert(w.blockedCalls == 0)
        w:event("PLAYER_LOGOUT")

        local reloaded = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.addonRestricted, world.combat = true, true, true
            world.locked, world.zone, world.serverNow = chatLocked, "party", w.serverNow
        end, rejoinPartyA)
        expect(reloaded.chat)
        expect(reloaded.markers)
        reloaded.locked, reloaded.addonRestricted = false, false
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        reloaded:event("UNIT_SPELLCAST_START", "player", "Cast-1", 585, 1)
        expect(reloaded.markers, "PARTY I1:" .. id)
        expect(reloaded.chat)
        client.setCombat(reloaded, false)
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(reloaded.markers, "PARTY I1:" .. id)
        expect(reloaded.chat)
        assert(reloaded.blockedCalls == 0)
    end)
end

test("older latched Interrupted saves only clear the peer Hold", function()
    local w = immediate()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    local saved = client.copySave(w.api.HoldThePullDB)
    saved.resumeBreak.interrupted = true
    saved.resumeBreak.interruptPending = true
    for _, legacyChatSent in ipairs({ false, true }) do
        saved.resumeBreak.chatSent = legacyChatSent or nil
        for _, inCombat in ipairs({ false, true }) do
            local reloaded = client.new(client.copySave(saved), function(world)
                world.reloading, world.combat, world.zone = true, inCombat, w.zone
            end, rejoinPartyA)
            client.setCombat(reloaded, false)
            fullUpdate(reloaded)
            expect(reloaded.chat)
            expect(reloaded.markers, "PARTY I1:" .. id)
        end
    end
end)

test("a combat meal loss never announces to a replacement group", function()
    local w = immediate()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    local start = assert(w.markers[1])
    w:nextFrame()
    client.setCombat(w, true)
    w.group = nil
    w:event("GROUP_LEFT", 1, "Party-A")
    w.group = "PARTY"
    w:event("GROUP_JOINED", 1, "Party-B")
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    client.setCombat(w, false)
    fullUpdate(w)
    expect(w.chat, hold)
    expect(w.markers, start)
end)

test("death and regen do not finish an already interrupted break again", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    client.setCombat(w, true)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    expect(w.chat, hold, "PARTY " .. interrupted)
    local clear = assert(w.markers[2])
    w.dead = true
    w:event("PLAYER_DEAD")
    client.setCombat(w, false)
    w.dead = false
    fullUpdate(w)
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.markers, w.markers[1], clear)
end)

for _, reading in ipairs({ "gone", "gone after combat", "present", "unreadable" }) do
    test("first meal reading after a combat reload is " .. reading, function()
        local w = immediate()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 30))
        local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
        w:nextFrame()
        client.setCombat(w, true)
        expect(w.chat, hold)
        w:event("PLAYER_LOGOUT")

        local reloaded = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            world.combat, world.reloading, world.zone = reading ~= "gone after combat", true, "party"
            world.now, world.serverNow = w.now, w.serverNow
            world.aurasSecret = reading == "unreadable"
            if reading == "present" then world.auras = { world:drink(81, 30) } end
        end, rejoinPartyA)
        reloaded:event("PLAYER_STARTED_MOVING")
        local gone = reading == "gone"
        expect(reloaded.chat, gone and "PARTY " .. interrupted or reading == "gone after combat" and done or nil)
        reloaded.aurasSecret = false
        client.setCombat(reloaded, false)
        if reading == "present" then
            expect(reloaded.chat)
            reloaded:buffs()
        end
        reloaded:advance(2)
        fullUpdate(reloaded)
        if not gone then
            expect(reloaded.chat, done)
        else
            expect(reloaded.chat, "PARTY " .. interrupted)
            expect(reloaded.markers, "PARTY I1:" .. id)
        end
    end)
end

for _, case in ipairs({
    { name = "early loss", ends = 2, eventAt = 2, chatAt = 2 },
    { name = "natural loss", ends = 5, eventAt = 5, chatAt = 6 },
    { name = "late aura event", ends = 5, eventAt = 5.25, chatAt = 6 },
    { name = "timer before aura event at grace deadline", ends = 5, eventAt = 6, chatAt = 6 },
    { name = "aura event before timer at grace deadline", ends = 5, eventAt = 6, chatAt = 6, deferTimer = true },
    { name = "aura event after grace deadline", ends = 5, eventAt = 6.5, chatAt = 6 },
    { name = "listed but expired aura", ends = 6.5, eventAt = 6.5, chatAt = 6 },
}) do
    test("Done chat latency for " .. case.name, function()
        local wake
        local w = immediate()
        if case.deferTimer then
            local after = w.api.C_Timer.After
            w.api.C_Timer.After = function(delay, callback)
                if delay == 6 then wake = callback else after(delay, callback) end
            end
        end
        w:buffs(w:drink(81, 5))
        if case.ends > 6 then
            w:advance(6)
            expect(w.chat, hold, done)
        end
        w:advance(case.ends - w.now)
        w.auras = {}
        if case.eventAt < case.chatAt then
            w:advance(case.eventAt - w.now)
            fullUpdate(w)
        end
        if case.chatAt > case.ends then
            w:advance(case.chatAt - 1 / 64 - w.now)
            expect(w.chat, hold)
            w:advance(1 / 64)
        end
        if case.eventAt == case.chatAt then
            if case.deferTimer then expect(w.chat, hold) end
            fullUpdate(w)
        end
        if case.deferTimer then
            assert(wake)
            wake()
        end
        expect(w.chat, hold, done)
        expect(w.chatTimes, 0, case.chatAt)
        if case.eventAt > case.chatAt then
            w:advance(case.eventAt - w.now)
            fullUpdate(w)
        end
        w:advance(2)
        expect(w.chat, hold, done)
        assert(w.blockedCalls == 0)
    end)
end

test("the natural grace timer reads a renewed aura and checks its new expiry", function()
    local w = immediate()
    local drink = w:drink(81, 5)
    w:buffs(drink)
    w:advance(4)
    drink.expires = 9
    w:advance(2)
    expect(w.chat, hold)
    w:advance(3)
    w.auras = {}
    w:advance(63 / 64)
    expect(w.chat, hold)
    w:advance(1 / 64)
    expect(w.chat, hold, done)
    expect(w.chatTimes, 0, 10)
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("the natural grace timer cannot prove a hidden loss and does not poll", function()
    local w = immediate()
    w:buffs(w:drink(81, 5))
    w:advance(5)
    w.auras, w.aurasSecret = {}, true
    local after, reschedules = w.api.C_Timer.After, 0
    w.api.C_Timer.After = function(...)
        reschedules = reschedules + 1
        after(...)
    end
    w:advance(1.5)
    expect(w.chat, hold)
    assert(reschedules == 0)
    w.aurasSecret = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, hold, done)
    expect(w.chatTimes, 0, 6.5)
    assert(w.blockedCalls == 0)
end)

test("Done chat keeps the original grace when reload first sees the natural loss", function()
    local w = immediate()
    w:buffs(w:drink(81, 5))
    w:advance(5)
    w.auras = {}
    w:advance(0.25)
    w:event("PLAYER_LOGOUT")
    local reloaded = client.new(client.copySave(w.api.HoldThePullDB), function(world)
        world.now, world.serverNow, world.reloading, world.zone = w.now, w.serverNow, true, w.zone
    end)
    reloaded:advance(47 / 64)
    expect(reloaded.chat)
    reloaded:advance(1 / 64)
    expect(reloaded.chat, done)
    expect(reloaded.chatTimes, 6)
    reloaded:advance(2)
    fullUpdate(reloaded)
    expect(reloaded.chat, done)
end)

test("Done chat latency when lockdown outlasts the natural grace", function()
    local w = immediate()
    w:buffs(w:drink(81, 5))
    w:advance(5)
    w.locked = true
    w:buffs()
    w:advance(1.5)
    expect(w.chat, hold)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, hold, done)
    expect(w.chatTimes, 0, 6.5)
    w:advance(2)
    fullUpdate(w)
    expect(w.chat, hold, done)
    assert(w.blockedCalls == 0)
end)

for _, case in ipairs({ "later frame", "Hold frame", "under chat lockdown" }) do
    test("Interrupted chat latency " .. case, function()
        local w = immediate()
        w:buffs(w:drink(81, 30))
        if case ~= "Hold frame" then w:advance(2) end
        client.setCombat(w, true)
        w.locked = case == "under chat lockdown"
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        w:buffs()
        if w.locked then
            w:advance(1.5)
            expect(w.chat, hold)
            unlock(w)
        elseif case == "Hold frame" then
            expect(w.chat, hold)
            w:nextFrame()
        end
        expect(w.chat, hold, "PARTY " .. interrupted)
        expect(w.chatTimes, 0, w.now)
        client.setCombat(w, false)
        w:advance(3)
        fullUpdate(w)
        expect(w.chat, hold, "PARTY " .. interrupted)
        assert(#w.markers == 2 and w.blockedCalls == 0)
    end)
end

test("native-only Done arrives within one second of early loss or natural expiry", function()
    for _, natural in ipairs({ false, true }) do
        local w = client.new({ raidChat = false, raidWarning = true, chatTime = false }, function(world)
            world.group, world.leader = "RAID", true
        end)
        local nativeHold, nativeDone = "RAID_WARNING " .. client.hold, "RAID_WARNING " .. client.done
        local expires = natural and 2 or 30
        w:buffs(w:drink(81, expires))
        w:advance(natural and expires or 0.25)
        expect(w.chat, nativeHold)
        local endedAt = w.now
        w:buffs()
        w:advance(1)
        expect(w.chat, nativeHold, nativeDone)
        local latency = w.chatTimes[2] - endedAt
        assert(latency >= 0 and latency <= 1, ("native Done latency was %.3fs"):format(latency))
        fullUpdate(w)
        w:advance(6)
        expect(w.chat, nativeHold, nativeDone)
        expect(w.markers)
        assert(w.blockedCalls == 0)
    end
end)

test("SEATED a full resource finishes without a final unit event", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, expires in ipairs({ false, 30 }) do
            local w = immediate()
            local field, api = "mana", "UnitPower"
            if kind == "food" then field, api = "health", "UnitHealth" end
            local read, reads = w.api[api], 0
            w.api[api] = function(...)
                reads = reads + 1
                return read(...)
            end
            local auraAPI = w.api.C_UnitAuras
            local readAura, auraReads = auraAPI.GetAuraDataByIndex, 0
            auraAPI.GetAuraDataByIndex = function(...)
                auraReads = auraReads + 1
                return readAura(...)
            end
            w:advance(1)
            client.assert(reads == 0)
            w:buffs(w[kind](w, 81, expires or nil))
            local once = auraReads
            w:advance(0.625)
            client.assert(auraReads == once)
            expect(w.chat, hold)
            local filledAt = w.now
            w[field] = 100
            w:advance(1)
            expect(w.chat, hold, done)
            client.assert(w.chatTimes[2] >= filledAt and w.chatTimes[2] <= filledAt + 1)
            local finishedReads = reads
            w[field] = 75
            w:advance(2)
            client.assert(reads == finishedReads and w.blockedCalls == 0)
            expect(w.chat, hold, done)
        end
    end
end)

test("SEATED registered unit gain events finish promptly on and after the Hold frame", function()
    for _, event in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_HEALTH" }) do
        for _, sameFrame in ipairs({ true, false }) do
            local w = immediate()
            local food = event == "UNIT_HEALTH"
            w:buffs(food and w:food(81, 30) or w:drink(81, 30))
            if not sameFrame then w:advance(0.125) end
            if food then w:heal(100) else w:power(100, event) end
            if sameFrame then
                expect(w.chat, hold)
                w:nextFrame()
            end
            expect(w.chat, hold, done)
            expect(w.chatTimes, 0, sameFrame and 1 / 60 or 0.125)
            w:advance(1)
            expect(w.chat, hold, done)
        end
    end
end)

test("SEATED a refill which triggers an estimated Hold also finishes it", function()
    for _, companion in ipairs({ "none", "drink", "hidden Shield" }) do
        local w = party()
        local food = w:food(81, 30)
        if companion == "hidden Shield" then
            w.secretIndex = 2
            w:buffs(food, { spellId = 17, name = "Shield", auraInstanceID = 82 })
        elseif companion == "drink" then
            w:buffs(food, w:drink(82, 30))
        else
            w:buffs(food)
        end
        expect(w.chat)
        w:advance(0.25)
        if companion == "drink" then w.mana = 100 end
        w:heal(100)
        expect(w.chat, hold)
        w:advance(1)
        expect(w.chat, hold, done)
        client.assert(w.chatTimes[2] > w.chatTimes[1] and w.chatTimes[2] <= 1.25)
    end
end)

test("SEATED a Hold posted at full health needs proof from the same readable Food", function()
    for _, change in ipairs({ "renewal", "replacement", "hidden duration", "new maximum" }) do
        local w = party()
        local food = w:food(81, 30)
        w:buffs(food)
        expect(w.chat)
        w:advance(0.25)
        if change == "renewal" then
            w.health, food.expires = 100, 45
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81 }, addedAuras = { food } })
        elseif change == "replacement" then
            w.auras = { w:food(82, 45) }
            w.auras[1].spellId = 434
        end
        local read = w.api.C_UnitAuras.GetAuraDuration
        if change == "hidden duration" then
            w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
        end
        if change == "new maximum" then w.healthMax = 125 end
        w:heal(w.healthMax)
        expect(w.chat, hold)
        w.api.C_UnitAuras.GetAuraDuration = read
        w:advance(1)
        expect(w.chat, hold)
        w:heal(50)
        w:heal(w.healthMax)
        expect(w.chat, hold, done)
    end
end)

test("SEATED a full Food bar and a replacement meal cannot use a prior refill", function()
    for _, change in ipairs({ "starts full", "same ID", "new spell", "unreadable resource" }) do
        local w = immediate()
        if change == "starts full" then w.health = 100 end
        local food = w:food(81, 30)
        w:buffs(food)
        w:advance(0.125)
        if change == "same ID" then
            w.health, food.expires = 100, 45
            w:event("UNIT_AURA", "player", { addedAuras = { food } })
        elseif change == "new spell" then
            w.auras = { w:food(82, 45) }
            w.auras[1].spellId = 434
        end
        if change == "unreadable resource" then
            w.health = client.secret
            w:advance(1)
        end
        w.health = 100
        w:advance(1)
        expect(w.chat, hold)
        w.health = 50
        w:advance(0.75)
        local filledAt = w.now
        w.health = 100
        w:advance(1)
        expect(w.chat, hold, done)
        client.assert(w.chatTimes[2] <= filledAt + 1)
    end
end)

test("SEATED a maximum change with old or new API values is not a refill", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, reading in ipairs({ "new maximum", "old maximum", "old cap" }) do
            local w = immediate()
            local field, maximum, event = "mana", "manaMax", "UNIT_MAXPOWER"
            if kind == "food" then field, maximum, event = "health", "healthMax", "UNIT_MAXHEALTH" end
            w:buffs(w[kind](w, 81, 30))
            w:advance(0.125)
            if reading == "new maximum" then w[maximum] = w[field] end
            if reading == "old cap" then w[field] = w[maximum] end
            w:event(event, "player", "MANA")
            expect(w.chat, hold)
            if reading == "old maximum" then w[maximum] = w[field] end
            if reading == "old cap" then
                w[maximum] = 125
                w[field] = 125
            end
            w:advance(1)
            expect(w.chat, hold)
            w[field] = w[maximum] - 1
            w:advance(0.75)
            local filledAt = w.now
            w[field] = w[maximum]
            w:advance(1)
            expect(w.chat, hold, done)
            client.assert(w.chatTimes[2] <= filledAt + 1)
        end
    end
end)

for _, meal in ipairs({ "drink", "food", "mixed" }) do
    test("SEATED an unchanged maximum event confirms the " .. meal .. " refill", function()
        for _, repeatEvent in ipairs({ false, true }) do
            local w = immediate()
            if meal == "mixed" then w:buffs(w:food(81, 30), w:drink(82, 30))
            else w:buffs(w[meal](w, 81, 30)) end
            expect(w.chat, hold)
            w:advance(0.25)
            if meal ~= "food" then w.mana = 100 end
            if meal ~= "drink" then w.health = 100 end
            local event = meal == "drink" and "UNIT_MAXPOWER" or "UNIT_MAXHEALTH"
            w:event(event, "player", "MANA")
            expect(w.chat, hold)
            if repeatEvent then
                w:event(event, "player", "MANA")
                fullUpdate(w)
                expect(w.chat, hold)
            end
            w:advance(0.5)
            expect(w.chat, hold, done)
        end
    end)
end

test("SEATED a mixed refill needs fresh evidence after its maximum changes", function()
    for _, maximum in ipairs({ 75, 125 }) do
        local w = immediate()
        w:buffs(w:food(81, 30), w:drink(82, 30))
        w:advance(0.25)
        w.health = 100
        w:event("UNIT_MAXHEALTH", "player")
        w:event("UNIT_MAXHEALTH", "player")
        w:power(100)
        expect(w.chat, hold)
        w.healthMax, w.health = maximum, maximum
        w:advance(1.25)
        expect(w.chat, hold)
        w:heal(maximum - 1)
        w:heal(maximum)
        expect(w.chat, hold, done)
    end
end)

test("SEATED a mixed refill waits for both bars and a hidden companion", function()
    for _, hidden in ipairs({ false, true }) do
        local w = immediate()
        w:buffs(w:drink(81, 30), w:food(82, 30))
        w:advance(0.125)
        if hidden then w.secretIndex = 2 end
        w.mana = 100
        w:advance(0.75)
        expect(w.chat, hold)
        w.health = 100
        if hidden then
            w:advance(0.75)
            expect(w.chat, hold)
            w.secretIndex = nil
        end
        local readableAt = w.now
        w:advance(1)
        expect(w.chat, hold, done)
        client.assert(w.chatTimes[2] <= readableAt + 1)
    end
end)

test("SEATED a bar can establish a new baseline after silent aura visibility recovery", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    w:advance(0.125)
    w.secretSpells[430], w.mana = true, client.secret
    w:advance(0.75)
    w.mana = 40
    w:advance(0.75)
    w.secretSpells[430] = false
    w:advance(0.75)
    expect(w.chat, hold)
    local filledAt = w.now
    w.mana = 100
    w:advance(1)
    expect(w.chat, hold, done)
    client.assert(w.chatTimes[2] <= filledAt + 1)
end)

test("SEATED a silent renewal keeps checking at the old meal expiry", function()
    local w = immediate()
    local drink = w:drink(81, 2)
    w:buffs(drink)
    w:advance(1.75)
    drink.expires = 30
    w:advance(0.375)
    local filledAt = w.now
    w.mana = 100
    w:advance(1)
    expect(w.chat, hold, done)
    client.assert(w.chatTimes[2] <= filledAt + 1)
end)

test("SEATED a hidden renewal keeps checking after the old expiry", function()
    for _, kind in ipairs({ "food", "drink" }) do
        local w = immediate()
        local meal = w[kind](w, 81, 2)
        w.health, w.mana = 25, 25
        w:buffs(meal)
        w:advance(1.875)
        w.secretIndex, meal.expires = 1, 30
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
        w:advance(0.25)
        if kind == "food" then w:heal(35) else w:power(35) end
        w:advance(1.25)
        w.secretIndex = nil
        w:advance(3)
        expect(w.chat, hold)
        if kind == "food" then w.health = 100 else w.mana = 100 end
        local filledAt = w.now
        w:advance(1)
        expect(w.chat, hold, done)
        client.assert(w.chatTimes[2] <= filledAt + 1)
        client.assert(w.blockedCalls == 0)
    end
end)

test("SEATED gains during combat or unreadable combat state do not finish a meal", function()
    for _, unreadable in ipairs({ false, true }) do
        local w = immediate()
        w:buffs(w:drink(81, 30))
        w:advance(0.125)
        if unreadable then w.combat = client.secret else client.setCombat(w, true) end
        w.mana = 100
        w:advance(1)
        if unreadable then w.combat = false else client.setCombat(w, false) end
        w:advance(1)
        expect(w.chat, hold)
        w.mana = 40
        w:advance(0.75)
        local filledAt = w.now
        w.mana = 100
        w:advance(1)
        expect(w.chat, hold, done)
        client.assert(w.chatTimes[2] <= filledAt + 1)
    end
end)

test("SEATED a refill under chat lockdown finishes when chat unlocks", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    w:advance(0.125)
    w.locked, w.mana = true, 100
    w:advance(1)
    expect(w.chat, hold)
    local unlockedAt = w.now
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, hold, done)
    expect(w.chatTimes, 0, unlockedAt)
    w:advance(1)
    expect(w.chat, hold, done)
    client.assert(w.blockedCalls == 0)
end)

local interruptionCases = 0
for _, lossAt in ipairs({ 0, 0.125 }) do
    for _, order in ipairs({ "combat before loss", "combat after loss", "regen before next frame" }) do
        for _, evidence in ipairs({ "full scan", "exact removal" }) do
            for _, delivery in ipairs({ "chat and marker", "marker only" }) do
                for _, blocked in ipairs({ "none", "chat", "addon", "both" }) do
                    interruptionCases = interruptionCases + 1
                    test(("INTERRUPT-ORDER %gs / %s / %s / %s / %s")
                        :format(lossAt, order, evidence, delivery, blocked), function()
                        local chatEnabled = delivery == "chat and marker"
                        local w = party({ partyChat = chatEnabled, chatTime = false, bannerCountdown = false })
                        w:event("GROUP_JOINED", 1, "Party-A")
                        w:buffs(w:drink(81, 30))
                        local start = assert(w.markers[1])
                        local id = assert(start:match("^PARTY D3:(%x+):0$"))
                        local combatLoss = order ~= "combat after loss"
                        local chat, markers = chatEnabled and { hold } or {}, { start }
                        expect(w.chat, unpack(chat))
                        expect(w.markers, start)

                        w:advance(lossAt)
                        w.locked = blocked == "chat" or blocked == "both"
                        w.addonRestricted = blocked == "addon" or blocked == "both"
                        if combatLoss then client.setCombat(w, true) end
                        if evidence == "full scan" then w:buffs()
                        else
                            w.auras = {}
                            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81 } })
                        end
                        if lossAt == 0 then
                            expect(w.chat, unpack(chat))
                            expect(w.markers, start)
                        end
                        if not combatLoss then client.setCombat(w, true) end
                        if order == "regen before next frame" then client.setCombat(w, false) end
                        w:nextFrame()
                        local finish = combatLoss and "PARTY " .. interrupted or done
                        local shouldClear = (combatLoss or not chatEnabled) and not w.locked and not w.addonRestricted
                        if chatEnabled and not w.locked then chat[2] = finish end
                        if shouldClear then markers[2] = "PARTY " .. (combatLoss and "I1:" or "F1:") .. id end
                        expect(w.chat, unpack(chat))
                        expect(w.markers, unpack(markers))

                        w.locked, w.addonRestricted = false, false
                        w:event("ADDON_RESTRICTION_STATE_CHANGED")
                        client.setCombat(w, false)
                        fullUpdate(w)
                        w:advance(1)
                        if chatEnabled then chat[2] = finish end
                        if combatLoss or not chatEnabled then
                            markers[2] = "PARTY " .. (combatLoss and "I1:" or "F1:") .. id
                        end
                        expect(w.chat, unpack(chat))
                        expect(w.markers, unpack(markers))
                        assert(w.blockedCalls == 0)
                    end)
                end
            end
        end
    end
end
assert(interruptionCases == 96)

test("Done and Interrupted settings control their own lines while interrupted Holds always clear", function()
    for _, ready in ipairs({ false, true }) do
        for _, inCombat in ipairs({ false, true }) do
            local w = immediate()
            w:buffs(w:drink(81, 30))
            w:nextFrame()
            w:set("ready", ready)
            w:set("announceInterrupted", not ready)
            local start = assert(w.markers[1])
            local id = assert(start:match("^PARTY D3:(%x+):0$"))
            if inCombat then
                client.setCombat(w, true)
                w:event("PLAYER_STARTED_MOVING")
            end
            w:buffs()
            if inCombat then client.setCombat(w, false) end
            fullUpdate(w)
            w:advance(6)
            if inCombat then
                if ready then expect(w.chat, hold) else expect(w.chat, hold, "PARTY " .. interrupted) end
                expect(w.markers, start, "PARTY I1:" .. id)
            else
                expect(w.chat, hold, ready and done or nil)
                expect(w.markers, start)
            end
        end
    end
end)

local bars = {
    { field = "mana", maximum = "manaMax", currentAPI = "UnitPower", maximumAPI = "UnitPowerMax" },
    { field = "health", maximum = "healthMax", currentAPI = "UnitHealth", maximumAPI = "UnitHealthMax" },
}

local function gain(w, bar, value)
    if bar.field == "mana" then w:power(value, "UNIT_POWER_FREQUENT") else w:heal(value) end
end

local function checkCompositeRead(affected, other, reading, fault, entry)
    local w = immediate()
    w.manaMax, w.healthMax = 100 + draw(65), 100 + draw(65)
    local id = draw(100000)
    w:buffs(w:drink(id, 30), w:food(id + 1, 30))
    w:nextFrame()
    local unavailable, reads = affected[reading], {}
    local methods = { affected.currentAPI, affected.maximumAPI, other.currentAPI, other.maximumAPI }
    for _, method in ipairs(methods) do
        local read = w.api[method]
        w.api[method] = function(...)
            reads[method] = (reads[method] or 0) + 1
            local value = read(...)
            if method == unavailable and reads[method] == 1 then
                if fault == "secret" then return client.secret end
                if fault == "missing" then return nil end
                if fault == "throwing" then error("resource unavailable") end
                return -1
            end
            return value
        end
    end

    local maximum, otherMaximum = w[affected.maximum], w[other.maximum]
    w[affected.field] = maximum
    if entry == "gain" then
        gain(w, other, otherMaximum)
    else
        w[other.field] = otherMaximum
        if entry == "poll" then
            w:advance(0.5 - w.now)
        else
            w:event("UNIT_AURA", "player", { isFullUpdate = true })
        end
    end
    expect(w.chat, hold)
    client.assert(reads[other.currentAPI] == 1 and reads[other.maximumAPI] == 1,
        "the readable companion needs one resource pair")
    client.assert(reads[affected.currentAPI] == 1, "the affected current value was reread")
    local maximumReads = reading == "currentAPI" and fault == "throwing" and 0 or 1
    client.assert((reads[affected.maximumAPI] or 0) == maximumReads, "unexpected maximum reads")

    gain(w, affected, maximum)
    expect(w.chat, hold)
    gain(w, affected, maximum - draw(12))
    expect(w.chat, hold)
    gain(w, affected, maximum)
    expect(w.chat, hold, done)
    expect(w.chatTimes, 0, w.now)
    w:buffs()
    w:advance(2)
    expect(w.chat, hold, done)
    client.assert(#w.markers == 1 and w.blockedCalls == 0)
end

local resourceCases = 0
for index, affected in ipairs(bars) do
    local other = bars[3 - index]
    for _, reading in ipairs({ "currentAPI", "maximumAPI" }) do
        for _, fault in ipairs({ "secret", "missing", "throwing", "invalid" }) do
            for _, entry in ipairs({ "gain", "aura scan", "poll" }) do
                resourceCases = resourceCases + 1
                test(("MEAL-COMPOSITE-READ %s %s on %s"):format(affected[reading], fault, entry), function()
                    checkCompositeRead(affected, other, reading, fault, entry)
                end)
            end
        end
    end
end
assert(resourceCases == 48)

local function checkFirstCombatAction(first, offset, evidence, gate)
    local w = immediate()
    local id, expiry = draw(100000), 4 + draw(16) / 8
    local drink, food = w:drink(id, expiry), w:food(id + 1, expiry)
    w:buffs(drink, food)
    local start = assert(w.markers[1])
    local marker = assert(start:match("^PARTY D3:(%x+):0$"))
    w:nextFrame()
    client.setCombat(w, true)
    if evidence == "hidden" then w.aurasSecret = true end
    if evidence == "renewed Food" then food.expires = expiry + draw(8) end
    w:event("UNIT_SPELLCAST_SENT", "pet", client.secret, "Foreign", 585)
    w:event("UNIT_SPELLCAST_START", "player", "Food", 433, 1)
    expect(w.chat, hold)

    w:advance(expiry + offset - w.now)
    w.locked = gate == "locked"
    if gate == "unreadable combat" then w.combat = client.secret end
    if gate == "no live combat" then w.combat = false end
    playerAction(w, first)
    local expired = offset >= 0 and evidence == "listed"
    local combatLoss = expired and w.combat == true
    local moved = first == "PLAYER_STARTED_MOVING" and w.combat == false
        and not expired and evidence ~= "hidden"
    local sent = moved and done or combatLoss and not w.locked and "PARTY " .. interrupted
    expect(w.chat, hold, sent or nil)
    expect(w.chatTimes, 0, sent and expiry + offset or nil)

    w.locked, w.combat, w.aurasSecret = false, true, false
    if not expired then drink.expires, food.expires = expiry + 15, expiry + 15 end
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    playerAction(w, "UNIT_SPELLCAST_SENT")
    playerAction(w, "UNIT_SPELLCAST_START")
    playerAction(w, "PLAYER_STARTED_MOVING")
    expect(w.chat, hold, moved and done or combatLoss and "PARTY " .. interrupted or nil)
    w:buffs()
    client.setCombat(w, false)
    w:advance(2)
    local normal = moved or (expired and not combatLoss)
    expect(w.chat, hold, normal and done or "PARTY " .. interrupted)
    expect(w.markers, start, not normal and "PARTY I1:" .. marker or nil)
    client.assert(w.blockedCalls == 0)
end

local firstActionCases = 0
for _, first in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START" }) do
    for _, offset in ipairs({ -1 / 64, 0, 1 / 64 }) do
        for _, evidence in ipairs({ "hidden", "listed", "renewed Food" }) do
            for _, gate in ipairs({ "open", "locked", "unreadable combat", "no live combat" }) do
                firstActionCases = firstActionCases + 1
                test(("FIRST-COMBAT-ACTION %s at %+gs / %s / %s"):format(first, offset, evidence, gate), function()
                    checkFirstCombatAction(first, offset, evidence, gate)
                end)
            end
        end
    end
end
assert(firstActionCases == 108)

test("death in combat still clears the banner when the drink disappears", function()
    local w = startedDrink(81, 30)
    local start = assert(w.markers[1])
    local id = assert(start:match("^PARTY D3:(%x+):0$"))
    client.setCombat(w, true)
    w.dead = true
    w:event("PLAYER_DEAD")
    expect(w.chat, hold)
    expect(w.markers, start)
    w:buffs()
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.markers, start, "PARTY I1:" .. id)
end)

test("a queued refill needs a full mana bar if the break started with one", function()
    for _, case in ipairs({ "no pool at start", "active drink", "removed after refill" }) do
        local noPoolAtStart = case == "no pool at start"
        local w = immediate()
        if noPoolAtStart then
            w.mana, w.manaMax = 0, 0
            w:buffs(w:drink(81, 30), w:food(82, 30))
        else
            w:buffs(w:drink(81, 30))
        end
        expect(w.chat, hold)
        w:nextFrame()
        w.locked = true
        if noPoolAtStart then w:heal(100) else w:power(100) end
        expect(w.chat, hold)
        if case == "removed after refill" then w:buffs() end
        w.mana, w.manaMax = 0, 0
        unlock(w)
        expect(w.chat, hold, noPoolAtStart and done or nil)
        w.manaMax = 100
        w:power(100)
        w:buffs()
        expect(w.chat, hold, noPoolAtStart and done or nil)
    end
end)

test("SEATED a confirmed expiry rearms the next meal with a hidden Shield", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, gap in ipairs({ false, true }) do
            local w = immediate()
            local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
            w:buffs(shield, w[kind](w, 81, 2))
            w.secretIndex = 1
            w:advance(3)
            expect(w.chat, hold, done)
            if gap then w:buffs(shield) end
            w:buffs(shield, w[kind](w, 84, 40))
            w:advance(1)
            expect(w.chat, hold, done, hold)
            w.secretIndex = nil
            fullUpdate(w)
            expect(w.chat, hold, done, hold)
        end
    end
end)

test("SEATED a continuing meal can refill across ID and timer changes", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, change in ipairs({ "ID", "expiry", "both", "update", "replacement" }) do
            local w = immediate()
            local meal = w[kind](w, 81, 3)
            w:buffs(meal)
            w:nextFrame()
            if change ~= "expiry" then meal.auraInstanceID = 82 end
            if change ~= "ID" then meal.expires = 3.01 end
            if change == "update" then
                w.mana, w.health = 100, 100
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 82 } })
            end
            if change == "replacement" then
                w.mana, w.health = 100, 100
                w:event("UNIT_AURA", "player", { addedAuras = { meal }, removedAuraInstanceIDs = { 81 } })
            end
            local refill = kind == "drink" and w.power or w.heal
            if change == "replacement" then
                refill(w, 75)
                expect(w.chat, hold)
            end
            refill(w, 100)
            expect(w.chat, hold, done)
            w:advance(5)
            expect(w.chat, hold, done)
        end
    end
end)

test("a hidden replacement cannot finish the original meal at its deadline", function()
    for _, combat in ipairs({ false, true }) do
        for _, change in ipairs({ "new ID", "reused ID", "still visible", "removal" }) do
            local w = immediate()
            local shield = { spellId = 17, name = "Shield", auraInstanceID = 83 }
            w:buffs(shield, w:drink(81, 2))
            w:nextFrame()
            client.setCombat(w, combat)
            w.secretIndex = 1
            local replacement = w:drink(change == "reused ID" and 83 or 82, 30)
            if change == "removal" then
                w.auras = { replacement }
                removed(w, 81)
            else
                w:buffs(replacement, change == "still visible" and shield or nil)
            end
            w:advance(4)
            expect(w.chat, hold)
            w.secretIndex = nil
            fullUpdate(w)
            expect(w.chat, hold)
            w:buffs()
            expect(w.chat, hold, combat and "PARTY " .. interrupted or done)
        end
    end
end)

test("a hidden replacement blocks delayed Done and Interrupted when chat unlocks", function()
    for _, reason in ipairs({ "expiry", "removal", "combat" }) do
        for _, hidden in ipairs({ "slot", "all", "identity" }) do
            local w = startedDrink(81, 2)
            w.locked = true
            if reason == "combat" then client.setCombat(w, true) end
            if reason == "expiry" then w:advance(3) else w:buffs() end
            if reason == "combat" then client.setCombat(w, false) end
            local replacement = w:drink(82, 32)
            w.secretIndex = hidden == "slot" and 1 or nil
            w.aurasSecret = hidden == "all"
            if hidden == "identity" then replacement.auraInstanceID = nil end
            w:buffs(replacement)
            unlock(w)
            w:advance(1)
            expect(w.chat, hold)
            replacement.auraInstanceID = 82
            w.secretIndex, w.aurasSecret = nil, false
            fullUpdate(w)
            w:advance(1)
            expect(w.chat, hold, hold)
            w:buffs()
            expect(w.chat, hold, hold, done)
        end
    end
end)

test("real aura slots keep meal checks working without index or instance secrecy helpers", function()
    local w = immediate()
    local auras, secrets = w.api.C_UnitAuras, w.api.C_Secrets
    secrets.ShouldUnitAuraIndexBeSecret, secrets.ShouldUnitAuraInstanceBeSecret = nil, nil
    auras.GetAuraSlots = function(unit, filter)
        assert(unit == "player" and filter == "HELPFUL")
        if w.auras[1] then return nil, 57 end
    end
    local hidden, unsafeRead = false, false
    secrets.ShouldUnitAuraSlotBeSecret = function(unit, slot)
        assert(unit == "player" and slot == 57)
        return hidden
    end
    auras.GetAuraDataBySlot = function(unit, slot)
        if hidden or unit ~= "player" or slot ~= 57 then unsafeRead = true end
        return w.auras[1]
    end
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    hidden = true
    w:buffs(w:drink(82, 30))
    expect(w.chat, hold)
    client.assert(not unsafeRead)
    local check = secrets.ShouldUnitAuraSlotBeSecret
    secrets.ShouldUnitAuraSlotBeSecret = nil
    w:buffs()
    expect(w.chat, hold)
    secrets.ShouldUnitAuraSlotBeSecret = check
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("a queued seated refill survives repeated changes to a visible meal's ID or timer", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, change in ipairs({ "ID", "expiry", "both" }) do
            local w = immediate()
            local meal = w[kind](w, 81, 30)
            w:buffs(meal)
            w:nextFrame()
            w.locked = true
            local refill = kind == "drink" and w.power or w.heal
            refill(w, 100)
            for i = 1, 7 do
                if change ~= "expiry" then meal.auraInstanceID = 81 + i end
                if change ~= "ID" then meal.expires = 30 + i / 100 end
                w:advance(0.05)
                fullUpdate(w)
            end
            expect(w.chat, hold)
            unlock(w)
            expect(w.chat, hold, done)
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("missing secrecy checks never authorize a hidden meal lookup or a finish", function()
    for _, field in ipairs({ "ShouldAurasBeSecret", "ShouldUnitAuraInstanceBeSecret" }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w:buffs(shield, w:drink(81, 30))
        w:nextFrame()
        local check = w.api.C_Secrets[field]
        w.api.C_Secrets[field] = nil
        w.secretIndex = 1
        local lookup = w.api.C_UnitAuras.GetAuraDataByAuraInstanceID
        local attempted = false
        w.api.C_UnitAuras.GetAuraDataByAuraInstanceID = function(...)
            attempted = true
            return lookup(...)
        end
        w:buffs(shield)
        w:nextFrame()
        expect(w.chat, hold)
        assert(not attempted)
        w.api.C_Secrets[field], w.secretIndex = check, nil
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("a remove and add refresh keeps one Hold even across separate aura events", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, combat in ipairs({ false, true }) do
            for _, id in ipairs({ 81, 82 }) do
                for _, split in ipairs({ false, true }) do
                    local w = immediate()
                    w:buffs(w[kind](w, 81, 30))
                    w:advance(2)
                    local start = assert(w.markers[1])
                    if combat then client.setCombat(w, true) end
                    local meal = w[kind](w, id, 32)
                    local update = { addedAuras = { meal } }
                    if split then
                        w.auras = {}
                        removed(w, 81)
                        expect(w.chat, hold)
                        expect(w.markers, start)
                    else
                        update.removedAuraInstanceIDs = { 81 }
                    end
                    w.auras = { meal }
                    w:event("UNIT_AURA", "player", update)
                    w:advance(1)
                    expect(w.chat, hold)
                    expect(w.markers, start)
                    w:buffs()
                    expect(w.chat, hold, combat and "PARTY " .. interrupted or done)
                end
            end
        end
    end
end)

test("a remove and add refresh cancels a queued finish even with the same ID and expiry", function()
    for _, split in ipairs({ false, true }) do
        local w, drink = startedDrink(81, 30)
        w.locked = true
        w:power(100)
        local update = { addedAuras = { drink } }
        if split then
            w.auras = {}
            removed(w, 81)
            w.auras = { drink }
        else
            update.removedAuraInstanceIDs = { 81 }
        end
        w:event("UNIT_AURA", "player", update)
        unlock(w)
        w:nextFrame()
        expect(w.chat, hold)
        w:power(70)
        w:power(100)
        expect(w.chat, hold, done)
    end
end)

test("a visible meal keeps its refill when the expiration moves in either direction", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, event in ipairs({ "update", "full", "resource", "timer" }) do
            for _, rekey in ipairs({ false, true }) do
                local w = immediate()
                local meal = w[kind](w, 81, 30)
                w:buffs(meal)
                w:advance(0.25)
                meal.expires = 24
                fullUpdate(w)
                if rekey then meal.auraInstanceID = 82 end
                meal.expires = 45
                w.mana, w.health = 100, 100
                if event == "update" then
                    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { meal.auraInstanceID } })
                elseif event == "full" then fullUpdate(w)
                elseif event == "timer" then w:advance(1)
                elseif kind == "drink" then w:power(100)
                else w:heal(100) end
                expect(w.chat, hold, done)
                w:buffs()
                expect(w.chat, hold, done)
            end
        end
    end
end)

test("a recognized meal without an ID clears a combat loss before the next frame", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, fighting in ipairs({ false, true }) do
            local w = immediate()
            w:buffs(w[kind](w, 81, 30))
            w:nextFrame()
            local start = assert(w.markers[1])
            client.setCombat(w, true)
            w.auras = {}
            removed(w, 81)
            local meal = w[kind](w, 82, 32)
            meal.auraInstanceID = nil
            w:buffs(meal)
            if not fighting then client.setCombat(w, false) end
            w:nextFrame()
            expect(w.chat, hold)
            expect(w.markers, start)
            w:buffs()
            expect(w.chat, hold, fighting and "PARTY " .. interrupted or done)
        end
    end
end)

test("a replacement in a mixed meal cannot use the other meal's earlier refill", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, event in ipairs({ "full", "world", "overlap", "hidden", "remove and add", "split" }) do
            for _, id in ipairs({ 81, 83 }) do
                local w = immediate()
                local companion = kind == "drink" and w:food(82, 30) or w:drink(82, 30)
                local refill = kind == "drink" and w.power or w.heal
                local extra = event == "overlap" and w[kind](w, 84, 30) or nil
                if event == "hidden" then extra = { name = "Shield", spellId = 17, auraInstanceID = 84 } end
                w:buffs(w[kind](w, 81, 30), companion, extra)
                w:nextFrame()
                if kind == "drink" then w:heal(100) else w:power(100) end
                expect(w.chat, hold)
                if event == "hidden" then w.secretIndex = 3 end
                if event == "split" then
                    w.auras = { companion }
                    removed(w, 81)
                end
                local meal = w[kind](w, id, 30)
                w.auras, w.mana, w.health = { meal, companion, extra }, 100, 100
                if event ~= "split" and event ~= "remove and add" then meal.spellId = meal.spellId + 1 end
                if event == "world" then w:event("PLAYER_ENTERING_WORLD", false, false)
                elseif event == "full" or extra then fullUpdate(w)
                else
                    w:event("UNIT_AURA", "player", { addedAuras = { meal },
                        removedAuraInstanceIDs = event ~= "split" and { 81 } or nil })
                end
                w:nextFrame()
                expect(w.chat, hold)
                refill(w, 70)
                refill(w, 100)
                expect(w.chat, hold, done)
            end
        end
    end
end)

test("a name alone cannot revalidate a refill after a full update or world entry", function()
    for _, event in ipairs({ "full", "world" }) do
        for _, kind in ipairs({ "drink", "food" }) do
            for _, change in ipairs({ "same", "replacement", "unknown at start" }) do
                local w = immediate()
                local meal = w[kind](w, 81, 30)
                local spell = meal.spellId
                if change == "unknown at start" then meal.spellId = nil end
                w:buffs(meal)
                w:nextFrame()
                meal.spellId, w.mana, w.health = nil, 100, 100
                if event == "world" then w:event("PLAYER_ENTERING_WORLD", false, false)
                else fullUpdate(w) end
                expect(w.chat, hold)
                meal.spellId = change == "same" and spell or spell + 1
                fullUpdate(w)
                if change ~= "same" then
                    expect(w.chat, hold)
                    local refill = kind == "drink" and w.power or w.heal
                    refill(w, 70)
                    refill(w, 100)
                end
                expect(w.chat, hold, done)
            end
        end
    end
end)

test("a verified hidden Shield allows a new Hold after the refilled Drink disappears", function()
    for _, verified in ipairs({ true, false }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w:buffs(shield, w:drink(81, 30))
        w:nextFrame()
        w:power(100)
        expect(w.chat, hold, done)
        w.secretIndex, w.secretInstances[82] = 1, not verified
        w:buffs(shield)
        w:buffs(shield, w:food(83, 40))
        w:advance(1)
        expect(w.chat, hold, done, verified and hold or nil)
        w.secretIndex, w.secretInstances[82] = nil, nil
        fullUpdate(w)
        expect(w.chat, hold, done, verified and hold or nil)
        client.assert(not w.secretAuraRead and not w.secretInstanceLookup)
    end
end)

test("a queued refill finishes after the listed Drink expires and grace ends", function()
    for _, unlockedAt in ipairs({ 11, 10.5 }) do
        local w = immediate()
        w:buffs(w:drink(81, 10))
        w:advance(2)
        w.locked = true
        w:power(100)
        w:advance(unlockedAt - w.now)
        expect(w.chat, hold)
        unlock(w)
        w:advance(26 - w.now)
        expect(w.chat, hold, done)
        expect(w.chatTimes, 0, 11)
    end
end)

report("Break finish scenarios", 304 + interruptionCases + resourceCases + firstActionCases)
