local client = dofile("tests/client.lua")
local register, report = client.suite(arg and arg[1])
local generator = dofile("tests/generator.lua")
local seed = os.getenv("HTP_TEST_SEED") or 1729
local nextSeed, draw = generator(seed), nil
local expect = client.expect
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local interrupted = "Break interrupted, back in the fight."
local doneBanner = "Mira is done eating/drinking, ready."
local interruptedBanner = "Mira's break was interrupted, back in the fight."
local function blockedNotice(name)
    return "|cffFFD100HoldThePull:|r |cffFF9C85Your " .. name .. " was blocked and didn't go out.|r"
end

local function test(name, run)
    local caseSeed = nextSeed(2147483646)
    register(("%s [seed %s, case %d]"):format(name, seed, caseSeed), function()
        draw = generator(caseSeed)
        run()
    end)
end

local function party(settings)
    return client.new(settings, function(w)
        w.zone, w.mana = "party", draw(55)
    end)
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

local function startedDrink(id, expires, settings)
    local w = party(settings)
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

for _, change in ipairs({ "same food", "new instance", "new spell", "refreshed duration" }) do
    test("revealing Food after a hidden update keeps the original Hold, " .. change, function()
        local w = party()
        local original = w:food(81, 30)
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w:buffs(original, shield)
        expect(w.chat, hold)
        w:nextFrame()
        w.secretIndex = 1
        fullUpdate(w)
        expect(w.chat, hold)

        local food = w:food(change == "new instance" and 83 or 81, change == "refreshed duration" and 60 or 30)
        if change == "new spell" then food.spellId = 434 end
        w:buffs(food, shield)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

test("MEAL-UPDATE a Food aura with no comparable expiry stays active across updates", function()
    for _, update in ipairs({ "meal", "shield", "full scan" }) do
        for _, initial in ipairs({ "hidden", "untimed" }) do
            local w = party()
            local meal = w:food(81)
            local shield = { name = "Shield", spellId = 17, auraInstanceID = 82 }
            local readDuration = w.api.C_UnitAuras.GetAuraDuration
            if initial == "hidden" then
                w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
            end
            w:buffs(meal, shield)
            w:advance(0.25)
            w.secretIndex = 1
            fullUpdate(w)
            expect(w.chat, hold)
            w:advance(0.25)
            w.secretIndex = nil
            w.api.C_UnitAuras.GetAuraDuration = readDuration
            if initial == "hidden" or update == "meal" then meal.expires = 45 end
            if update == "full scan" then fullUpdate(w)
            else w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { update == "meal" and 81 or 82 } }) end
            expect(w.chat, hold)
            fullUpdate(w)
            expect(w.chat, hold)
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("MEAL-UNTIMED a queued finish cannot carry over when a timed meal becomes untimed", function()
    for _, kind in ipairs({ "food", "drink" }) do
        local w = party()
        local meal = w[kind](w, 81, 30)
        w:buffs(meal)
        w:advance(0.25)
        w.locked = client.secret
        w:event("PLAYER_STARTED_MOVING")
        w:advance(0.25)
        meal.expires = nil
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
        w:advance(0.125)
        unlock(w)
        expect(w.chat, hold)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("MEAL-UPDATE-END a fresh finish after a hidden " .. kind .. " update closes the original Hold", function()
        for _, setting in ipairs({ "hidden meal slot", "start toggle off" }) do
            for _, moved in ipairs({ false, true }) do
                local w = party()
                local meal = w[kind](w, 137, 30)
                w:buffs(meal)
                w:advance(0.25)
                w.locked = client.secret
                w:event("PLAYER_STARTED_MOVING")
                expect(w.chat, hold)

                if setting == "start toggle off" then w:set("meals", false) end
                w:advance(0.25)
                if setting == "hidden meal slot" then w.secretIndex = 1 end
                local readDuration = hideDuration(w)
                meal.expires = 30 + draw(12) / 8
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 137 } })
                w:advance(0.25)
                w.secretIndex = nil
                if moved then w:event("PLAYER_STARTED_MOVING") end
                expect(w.chat, hold)

                w:advance(0.125)
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                unlock(w)
                if moved then expect(w.chat, hold, done) else expect(w.chat, hold) end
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
        w.locked = client.secret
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

test("a mixed meal stays active when a companion is replaced and mana fills", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = party()
        local other = kind == "drink" and "food" or "drink"
        local original, companion = w[kind](w, 81, 30), w[other](w, 82, 30)
        if other == "drink" then w.mana = client.secret end
        w:buffs(original, companion)
        expect(w.chat, hold)
        w:nextFrame()
        if other == "drink" then w.mana = 100 end
        w:buffs(original, w[other](w, 83, 30))
        expect(w.chat, hold)
        if kind == "drink" then
            w:power(100)
            expect(w.chat, hold)
        end
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("overlapping Food auras stay active until the last removal", function()
    for _, keepOriginal in ipairs({ false, true }) do
        local w = party()
        local original, other = w:food(81, 30), w:food(82, 30)
        w:buffs(original)
        w:nextFrame()
        w.secretIndex = 1
        w:buffs(original, other)
        expect(w.chat, hold)
        w.secretIndex = nil
        w:buffs(keepOriginal and original or other)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("MEAL-HIDDEN-RESOURCE an incomplete aura scan cannot finish Food", function()
    for _, hidden in ipairs({ "shield", "meal", "all auras" }) do
        local w = party()
        local shield = { name = "Shield", spellId = 17, auraInstanceID = 83 }
        w:buffs(w:food(81, 30), shield)
        w:nextFrame()
        w.aurasSecret = hidden == "all auras"
        w.secretIndex = hidden == "meal" and 1 or 2
        fullUpdate(w)
        expect(w.chat, hold)
        w.secretIndex, w.aurasSecret = nil, false
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a food break stays active until the aura expires", function()
    local w = party()
    w:buffs(w:food(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    fullUpdate(w)
    w:advance(29 - w.now)
    expect(w.chat, hold)
    w:advance(1)
    expect(w.chat, hold, done)
    expect(w.chatSentAt, 0, 30)
end)

test("a combined meal ends when both buffs are removed at full mana", function()
    local w = party()
    w:buffs(w:drink(81, 30), w:food(82, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:power(100)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("MEAL-EARLY-REMOVAL an early removal on the Hold frame stays early when checked on the next frame", function()
    local w = party()
    local removedAt = draw(5) / 1024
    w:buffs(w:drink(draw(100000), removedAt + 0.05 + draw(8) / 1024))
    w:advance(removedAt)
    w:buffs()
    expect(w.chat, hold)
    w:nextFrame()
    expect(w.chat, hold, done)
end)

test("standing up finishes once without current mana", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = party()
        w.mana = client.secret
        w:buffs(w[kind](w, 81, 5))
        w:advance(2)
        expect(w.chat, hold)
        w.auras = {}
        removed(w, 81)
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, 2)
        w:advance(5)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("Done posts at the last expiry without current mana", function()
    for _, kind in ipairs({ "drink", "food", "both" }) do
        local w = party()
        w.mana = client.secret
        if kind == "both" then w:buffs(w:drink(81, 3), w:food(82, 5))
        else w:buffs(w[kind](w, 81, 5)) end
        w:advance(4)
        expect(w.chat, hold)
        w:advance(1)
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, 5)
        w:buffs()
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("removing a listed buff after its verified expiry does not repeat Done", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = party()
        w:buffs(w[kind](w, 81, 5))
        w:advance(5)
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, 5)
        fullUpdate(w)
        w:advance(2)
        w:buffs()
        expect(w.chat, hold, done)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("chat lockdown at expiry keeps Done silent after unlock, movement and combat", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, deferred in ipairs({ false, true }) do
            for _, moves in ipairs({ false, true }) do
                local w = party({ bannersEnabled = not deferred })
                if deferred then
                    w:buffs(w:drink(81, 30))
                    w:advance(2)
                    w.locked = client.secret
                    w:buffs()
                    w:set("meals", false)
                end
                w:buffs(w[kind](w, 82, 5))
                w.locked = true
                w:advance(5.125 - w.now)
                w:buffs()
                if moves then
                    w.combat = true
                    w:event("PLAYER_REGEN_DISABLED")
                    w:event("PLAYER_STARTED_MOVING")
                    w.combat = false
                    w:event("PLAYER_REGEN_ENABLED")
                    expect(w.chat, hold)
                    w:event("PLAYER_STARTED_MOVING")
                end
                expect(w.chat, hold)
                w:advance(0.25)
                unlock(w)
                expect(w.chat, hold)
                expect(w.chatSentAt, 0)
                client.assert(w.blockedCalls == 0)
                w:advance(2)
                fullUpdate(w)
                expect(w.chat, hold)
            end
        end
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
    expect(w.chat, hold, done)
end)

test("starting a drink in combat waits for an unrestricted observation", function()
    local w = party()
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

test("MEAL-COMBAT combat interrupts a hidden drink immediately", function()
    local w = startedDrink(draw(100000), 15 + draw(50))
    local start = assert(w.markers[1])
    local id = assert(start:match("^PARTY D3:(%x+):0$"))
    w.combat, w.aurasSecret = true, true
    w:event("PLAYER_REGEN_DISABLED")
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.chatSentAt, 0, w.now)
    w:buffs()
    for _ = 1, draw(4) do
        fullUpdate(w)
        w:power(client.secret)
    end
    w:advance(draw(32) / 4)
    expect(w.chat, hold, "PARTY " .. interrupted)

    w.combat, w.aurasSecret = false, false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.chat, hold, "PARTY " .. interrupted)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.markers, start, "PARTY I1:" .. id)
end)

test("MEAL-UNCHANGED a full update with no change keeps the visible drink", function()
    local w = party()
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
    expect(w.chat, hold, done)
    removed(w, 81)
    fullUpdate(w)
    expect(w.chat, hold, done)

    w = party()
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
        local w = party()
        local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 998 }
        w:buffs(w:drink(81, 30), shield)
        expect(w.chat, hold)
        w.auras, w.secretIndex = { shield }, secretIndex
        removed(w, 81)
        expect(w.chat, hold)
        w:power(25)
        if renew then w:buffs(shield, w:drink(83, 30)) end
        expect(w.chat, hold)

        w:nextFrame()
        if not renew then expect(w.chatSentAt, 0, w.now) end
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

    local w = startedDrink(81, 30, { bannersEnabled = false })
    w.locked = client.secret
    w:buffs()
    w:nextFrame()
    w:set("meals", false)
    w:buffs(w:drink(83, 30))
    unlock(w)
    w:advance(3)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("Food and Drink keep one Hold until both disappear", function()
    local w = party()
    w.mana = 75
    local drink = w:drink(81, 30)
    w:buffs(w:food(82, 30), drink)
    expect(w.chat, hold)
    w:nextFrame()
    w.auras = { drink }
    removed(w, 82)
    expect(w.chat, hold)

    w:buffs()
    expect(w.chat, hold, done)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("plain water finishes on confirmed loss even without a mana reading", function()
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
    expect(w.chat, hold, done)
    w:power(25)
    fullUpdate(w)
    expect(w.chat, hold, done)
    w:nextFrame()
    w:power(100)
    expect(w.chat, hold, done)

    w = party()
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:power(client.secret)
    w.auras = { { spellId = 17, name = "Power Word: Shield", auraInstanceID = 91 } }
    w.secretIndex = 1
    removed(w, 81)
    expect(w.chat, hold, done)
    w:power(25)
    w:nextFrame()
    expect(w.chat, hold, done)
    fullUpdate(w)
    expect(w.chat, hold, done)

    w = party()
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    w:power(client.secret)
    w:buffs()
    expect(w.chat, hold, done)
    w:set("meals", false)
    w:buffs(w:drink(83, 30))
    w:nextFrame()
    expect(w.chat, hold, done)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("an ineligible replacement never revives Done for a party you left", function()
    local w = party({ bannersEnabled = false })
    w:event("GROUP_JOINED", 1, "original")
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w.locked = client.secret
    w:buffs()
    w:event("GROUP_LEFT", 1, "original")
    w:event("GROUP_JOINED", 1, "visiting")
    w:set("meals", false)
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
    expect(w.chat, hold)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold)
end)

test("MEAL-NAME a replacement with a missing name keeps the previous Done out of chat", function()
    local w = party()
    local id, spell = draw(100000), 2000000 + draw(1000)
    local first = { spellId = spell, auraInstanceID = id, name = "Drink" }
    local second = { spellId = spell, auraInstanceID = id + draw(50) }
    w:buffs(first)
    w:nextFrame()
    w.locked = true
    w.auras = {}
    removed(w, id)
    w.auras = { second }
    w:event("UNIT_AURA", "player", { addedAuras = { second } })
    unlock(w)
    expect(w.chat, hold)
    second.name = "Drink"
    fullUpdate(w)
    expect(w.chat, hold, hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, hold, hold, done)
end)

test("MEAL-SHIELD a readable shield update preserves a matching removal in the same event", function()
    local w = party()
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
    expect(w.chat, hold, done)
end)

test("two independent drink removals finish only after the last instance goes", function()
    for _, firstID in ipairs({ 81, 82 }) do
        local w = party()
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
        expect(w.chat, hold, done)
        removed(w, last.auraInstanceID)
        expect(w.chat, hold, done)
    end
end)

test("movement respects current spell and aura secrecy", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, restriction in ipairs({ "spell", "auras" }) do
            local w = party()
            local meal = w[kind](w, 81, 30)
            w:buffs(meal)
            w:nextFrame()
            if restriction == "spell" then w.secretSpells[meal.spellId] = true else w.aurasSecret = true end
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)
            w.aurasSecret, w.secretSpells[meal.spellId] = false, false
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
            w.locked = true
            w.auras = {}
            removed(w, 81)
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
            unlock(w)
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
        local w = startedDrink(81, 30, { bannersEnabled = false })
        w.locked = client.secret
        w.auras, w.secretIndex = { { spellId = 17, name = "Shield", auraInstanceID = 82 } }, 1
        if hasRemoval then removed(w, 81) end
        w.auras[1] = w:drink(83, 30)
        fullUpdate(w)
        expect(w.chat, hold)
        w:set("meals", false)
        w.locked = false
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
            w.locked = client.secret
            w.auras, w.secretIndex = { client.secret }, 1
            if alreadyRemoved then removed(w, 81) end
            w:event("UNIT_AURA", "player", changed)
            fullUpdate(w)
            unlock(w)
            expect(w.chat, hold)
            w.secretIndex = nil
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("a cached removal waits for current spell and aura restrictions", function()
    for _, restriction in ipairs({ "spell", "auras", "hidden update" }) do
        local w = startedDrink(81, 30)
        w.locked = client.secret
        w.auras, w.secretIndex = { { spellId = 17, name = "Shield", auraInstanceID = 82 } }, 1
        removed(w, 81)
        if restriction == "spell" then w.secretSpells[430] = true else w.aurasSecret = true end
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if restriction == "hidden update" then fullUpdate(w) end
        unlock(w)
        expect(w.chat, hold)
        w.secretSpells[430], w.aurasSecret = false, false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if restriction == "hidden update" then
            expect(w.chat, hold)
            w.secretIndex = nil
            fullUpdate(w)
        end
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
        local w = party()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 73 }
        w:buffs(w:drink(81, 30), shield)
        w:nextFrame()
        w.locked = true
        w.auras, w.secretIndex = { shield }, 1
        removed(w, 81)
        expect(w.chat, hold)

        local replacement = w:drink(82, 30)
        w.auras = { shield, replacement }
        w.secretIndex = keepFirstHidden and 1 or nil
        local indexSecret = w.api.C_Secrets.ShouldUnitAuraIndexBeSecret
        w.api.C_Secrets.ShouldUnitAuraIndexBeSecret = function(unit, index, filter)
            return index == 2 or indexSecret(unit, index, filter)
        end
        fullUpdate(w)
        unlock(w)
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

for _, kind in ipairs({ "drink", "food" }) do
    test("MEAL-REPLACEMENT a replacement before chat unlocks supersedes a pending " .. kind .. " Done", function()
        for _, replacement in ipairs({ false, true }) do
            local w = party()
            local meal = w[kind]
            w:buffs(meal(w, 81, 45))
            expect(w.chat, hold)
            w:nextFrame()
            w.locked = client.secret
            w:event("PLAYER_STARTED_MOVING")
            w:buffs(meal(w, replacement and 82 or 81, 45))
            w:nextFrame()
            unlock(w)
            if replacement then expect(w.chat, hold) else expect(w.chat, hold, done) end
            w:buffs()
            fullUpdate(w)
            expect(w.chat, hold, done)
        end
    end)
end

test("MEAL-NEW-SPELL movement cannot reveal a newly restricted replacement spell", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = party()
        local meal = w[kind]
        w:buffs(meal(w, 81, 45))
        expect(w.chat, hold)
        w:nextFrame()
        local replacement = meal(w, 82, 45)
        replacement.spellId = kind == "food" and 434 or 431
        w.auras, w.secretSpells[replacement.spellId] = { replacement }, true
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        w.secretSpells[replacement.spellId] = false
        w:buffs()
        expect(w.chat, hold, done)
    end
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
            local w = party()
            w.now = 100
            w:buffs(w:drink(81, 130))
            w:advance(2)
            w.locked = client.secret
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)
            if reload then
                w:event("PLAYER_LOGOUT")
                local serverNow = w.serverNow
                w = client.new(w.api.HoldThePullDB, function(world)
                    world.locked, world.reloading, world.serverNow = client.secret, true, serverNow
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

test("MEAL-DEFERRED-END an unannounced replacement finishes the original Hold on movement", function()
    local w = party({ bannersEnabled = false })
    w:event("GROUP_JOINED", 1, "original")
    w:buffs(w:drink(81, 60))
    w:advance(2)
    w.locked = client.secret
    w:buffs()
    w:set("meals", false)
    w:buffs(w:drink(82, 90))
    unlock(w)
    expect(w.chat, hold)
    w:power(100)
    expect(w.chat, hold)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
    fullUpdate(w)
    w:buffs()
    expect(w.chat, hold, done)
end)

local function wholeSecondClock(w)
    w.api.GetServerTime = function() return math.floor(w.serverNow + 0.5) end
end

for _, kind in ipairs({ "food", "drink" }) do
    test("MEAL-START-SWITCH disabling Meals keeps the mixed meal active with " .. kind .. " first", function()
        for _, reload in ipairs({ false, true }) do
            local w = party()
            local other = kind == "drink" and "food" or "drink"
            w:buffs(w[kind](w, 137, 30), w[other](w, 138, 30))
            w:nextFrame()
            w:set("meals", false)
            expect(w.chat, hold)
            if reload then
                w:event("PLAYER_LOGOUT")
                w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                    world.now, world.serverNow, world.reloading, world.zone = w.now, w.serverNow, true, w.zone
                    world.mana, world.auras = w.mana, w.auras
                end)
            else
                w.chat = {}
            end
            expect(w.chat)
            w:power(100)
            expect(w.chat)
            fullUpdate(w)
            w:buffs()
            expect(w.chat, done)
        end
    end)
end

test("an announced meal can finish after its start switch is turned off", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, mixed in ipairs({ false, true }) do
            local w = party()
            local meal = w[kind](w, 137, 30)
            if mixed and kind == "food" then
                w.mana = 100
                w:buffs(meal, w:drink(138, 30))
            elseif mixed then
                w:buffs(meal, w:food(138, 30))
            else
                w:buffs(meal)
            end
            w:nextFrame()
            w:set("meals", false)
            expect(w.chat, hold)
            if kind == "drink" then
                w:power(100)
                expect(w.chat, hold)
            end
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold, done)
        end
    end
end)

for _, restriction in ipairs({ "meal slot", "all auras", "known spell" }) do
    test("MEAL-HIDDEN-MOVE movement waits for the same meal after a restriction on " .. restriction, function()
        for _, reload in ipairs({ false, true }) do
            for _, change in ipairs({ "same", "new instance", "new spell", "renewal", "gone" }) do
                local w = party()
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
            local w = party()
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
    local w = party()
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
                local w, id = party(), draw(100000)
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

test("movement with a hidden meal skips the departed group after a route change", function()
    local w = party()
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
    expect(w.chat, hold)
end)

test("MEAL-UPDATED-RELOAD a queued finish earned after a meal update survives its first readable expiry", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, reload in ipairs({ false, true }) do
            for _, updatedAgain in ipairs({ false, true }) do
                local w = party()
                local meal = w[kind](w, 81, 30)
                w:buffs(meal)
                w:advance(0.25)
                w.locked = client.secret
                w:event("PLAYER_STARTED_MOVING")
                local readDuration = hideDuration(w)
                meal.expires = 45
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
                w:event("PLAYER_STARTED_MOVING")
                expect(w.chat, hold)
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                        world.now, world.serverNow = w.now, w.serverNow
                        world.reloading, world.locked = true, client.secret
                        world.auras = { meal }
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
        world.zone, world.combat = w.zone, w.combat
        wholeSecondClock(world)
    end)
end

local function checkSavedExpiry(kind, deferred, reloadAt, duration, shield, channel)
    local w = client.new({ bannersEnabled = not deferred }, wholeSecondClock)
    local id = draw(100000)
    local meal = w[kind](w, id + 1, 5)
    if deferred then
        w:buffs(w:drink(id, 30))
        w:advance(2)
        w.locked = client.secret
        w:buffs()
        w:set("meals", false)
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
    if reloadAt then w = reloadRestricted(w, reloadAt) else w.chat = {} end
    w:buffs(shield)
    w:advance(1 + draw(31) / 32)
    expect(w.chat)
    w.aurasSecret, w.secretIndex = false, nil
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, channel .. " " .. client.done)
    w:advance(1)
    fullUpdate(w)
    expect(w.chat, channel .. " " .. client.done)
end

for _, kind in ipairs({ "drink", "food" }) do
    for _, deferred in ipairs({ false, true }) do
        for _, reloadAt in ipairs({ false, 0, 4 }) do
            for _, duration in ipairs({ "timed", "unreadable", "extended", "readable again" }) do
                local name = ("MEAL-SAVED-REMOVAL %s %s %s ends when readable, reload %s"):format(kind,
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
        local w = client.new(nil, wholeSecondClock)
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
        local w = client.new(nil, wholeSecondClock)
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
    for _, kind in ipairs({ "drink", "food" }) do
        for _, renew in ipairs({ false, true }) do
            for _, reload in ipairs({ false, true }) do
                local w = party()
                local meal = w[kind]
                w:buffs(meal(w, 81, 30))
                w:advance(2)
                w.locked = client.secret
                w:event("PLAYER_STARTED_MOVING")
                expect(w.chat, hold)
                local expires = renew and 60 or 30
                local readDuration = hideDuration(w)
                w:buffs(meal(w, 81, expires))
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(w.api.HoldThePullDB, function(world)
                        world.now, world.serverNow = w.now, w.serverNow
                        world.reloading, world.locked = true, client.secret
                        world.auras = { meal(world, 81, expires) }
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
        local w = party()
        w:buffs(w:drink(81, 30))
        w:advance(2)
        w.locked = client.secret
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
        local w = party()
        local drink = w:drink(81, 30)
        w:buffs(drink, w:food(82, 30))
        w:advance(2)
        w.locked = client.secret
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

local function checkFinishWithHiddenDuration(kind, moved, expiry, foodExpiry, reuseID)
    local w = party()
    local meal = w[kind]
    w:buffs(meal(w, 81, reuseID and 45 or 30))
    w:advance(2)
    if not foodExpiry then w:buffs(meal(w, 81, 45)) end
    w.locked = client.secret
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
    if not food and moved then w:event("PLAYER_STARTED_MOVING") end
    w:buffs(meal(w, 81, expiry), food, shield)
    if food and moved then w:event("PLAYER_STARTED_MOVING") end
    unlock(w)
    expect(w.chat, hold)
    w.api.C_UnitAuras.GetAuraDuration = readDuration
    fullUpdate(w)
    local previousExpiry = food and 30 or 45
    expectQueuedFinish(w, false, not reuseID and moved and expiry == previousExpiry)
    w:buffs()
    expect(w.chat, hold, done)
end

test("MEAL-LAST-DURATION the last readable expiry survives a finish with hidden duration", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, expiry in ipairs({ 45, 60 }) do
            checkFinishWithHiddenDuration(kind, true, expiry)
        end
    end
end)

test("MEAL-MIXED-DURATION adding Food retains a continuing Drink's expiry for the next finish", function()
    for _, moved in ipairs({ false, true }) do
        for _, expiry in ipairs({ 30, 60 }) do
            checkFinishWithHiddenDuration("drink", moved, expiry, 45)
        end
    end
end)

test("MEAL-NEW-HIDDEN removing a visible drink leaves a newly hidden companion unresolved", function()
    for _, event in ipairs({ "PLAYER_STARTED_MOVING", "UNIT_POWER_UPDATE" }) do
        local w = party()
        local original, companion = w:drink(81, 30), w:food(82, 60)
        w:buffs(original)
        w:advance(2)
        w.locked = client.secret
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
    checkFinishWithHiddenDuration("drink", true, 25, 50, true)
end)

test("standing while only teammates fight sends Done", function()
    local w = startedDrink(81, 30)
    w.api.UnitAffectingCombat = function(unit) return unit ~= "player" end
    w:event("UNIT_AURA", "party1", { isFullUpdate = true })
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("a blocked Hold gets one private notice only if the break ends before it goes out", function()
    for _, late in ipairs({ false, true }) do
        local w = party({ ownHold = false })
        w.locked = true
        w:buffs(w:drink(81, 30))
        fullUpdate(w)
        expect(w.printed)
        if late then unlock(w) end
        w:nextFrame()
        w:buffs()
        unlock(w)
        expect(w.warnings, doneBanner)
        expect(w.printed, not late and blockedNotice("Hold the pull alert") or nil)
        expect(w.chat, late and hold or nil, late and done or nil)
        client.assert(#w.markers == (late and 2 or 0))
    end
end)

test("a chat lock at the start of a break keeps the finish on your screen only", function()
    for _, ending in ipairs({ "expiry", "move", "combat", "death" }) do
        local w = party({ ownHold = false, breaksEnabled = false, shareHold = false })
        w.locked = true
        w:buffs(w:food(81, 5))
        w:nextFrame()
        if ending == "expiry" then w:advance(5)
        elseif ending == "move" then w:event("PLAYER_STARTED_MOVING")
        elseif ending == "death" then
            w.dead = true
            w:buffs()
        else client.setCombat(w, true) end
        local banner = ending == "combat" and interruptedBanner or (ending ~= "death" and doneBanner or nil)
        expect(w.warnings, banner)
        w:buffs()
        unlock(w)
        expect(w.warnings, banner)
        expect(w.chat)
        expect(w.markers)
    end
end)

test("a blocked Hold reports once unless the same meal can announce after reload", function()
    for _, outcome in ipairs({ "same", "ended", "combat", "replacement" }) do
        local w = party()
        w.locked = true
        w:buffs(w:drink(81, 30))
        w:event("PLAYER_LOGOUT")
        w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.zone = true, w.zone
            world.combat = outcome == "combat"
            if outcome ~= "ended" then
                world.auras = { world:drink(outcome == "replacement" and 82 or 81, 30) }
            end
        end)
        fullUpdate(w)
        expect(w.chat, not w.combat and outcome ~= "ended" and hold or nil)
        expect(w.printed, outcome ~= "same" and blockedNotice("Hold the pull alert") or nil)
    end
end)

test("a throttled Hold reports a block on retry only if neither output goes out", function()
    for _, outcome in ipairs({ "blocked", "chat", "late banner", "throttled", "chat locked" }) do
        local chat, late = outcome == "chat", outcome == "late banner"
        local w = party({ meals = chat, shareDone = false, shareInterrupted = false, ownHold = late, ownDone = late })
        local attempts = client.captureSends(w, { 3, outcome == "throttled" and 8 or 11 })
        w:buffs(w:drink(81, 30))
        local start = assert(attempts[1])
        w.locked = outcome == "chat locked"
        w:nextFrame()
        fullUpdate(w)
        expect(w.printed)
        if late then unlock(w) end
        w:buffs()
        expect(attempts, start, not w.locked and start or nil, late and start or nil)
        expect(w.chat, chat and hold or nil, chat and done or nil)
        expect(w.markers, late and start or nil)
        expect(w.printed, (outcome == "blocked" or w.locked) and blockedNotice("Hold the pull alert") or nil)
    end
end)

test("reload reports a lost Hold banner retry once unless chat went out", function()
    for _, chat in ipairs({ false, true }) do
        local w = party({ meals = chat })
        client.captureSends(w, { 11 })
        w:buffs(w:drink(81, 30))
        expect(w.printed)
        expect(w.chat, chat and hold or nil)
        expect(w.markers)
        for n = 1, 2 do
            w:event("PLAYER_LOGOUT")
            w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                world.reloading, world.zone = true, w.zone
            end)
            expect(w.printed, n == 1 and not chat and blockedNotice("Hold the pull alert") or nil)
        end
    end
end)

test("a blocked dungeon Done after reload stays quiet if home chat already went out", function()
    local function dungeon(w)
        w.zone = "party"
        w.api.IsInGroup = function() return true end
    end
    for _, ready in ipairs({ true, false }) do
        local w = client.new({ ready = ready }, dungeon)
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        w.roster.party1 = nil
        w:buffs()
        expect(w.chat, hold, ready and done or nil)
        client.assert(#w.markers == 1 and w.markers[1]:match("^INSTANCE_CHAT D3:"))
        w:event("PLAYER_LOGOUT")
        w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            dungeon(world)
            world.reloading, world.locked = true, true
        end)
        expect(w.printed, not ready and blockedNotice("Done alert") or nil)
        expect(w.chat)
        expect(w.markers)
    end
end)

test("a blocked finish banner gets a notice only when the group got no chat line", function()
    for _, chat in ipairs({ false, true }) do
        local w = party({ meals = chat })
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        client.captureSends(w, { 11 })
        client.setCombat(w, true)
        unlock(w)
        expect(w.printed, not chat and blockedNotice("Interrupted alert") or nil)
        expect(w.chat, chat and hold or nil, chat and "PARTY " .. interrupted or nil)
        client.assert(#w.markers == 1)
    end
end)

test("chat locked at combat entry drops Interrupted chat and the shared banner", function()
    for _, banner in ipairs({ false, true }) do
        local w = party({ shareHold = banner, shareDone = banner, shareInterrupted = banner })
        local function chatChanged(locked)
            w.locked = locked
            w:event("ADDON_RESTRICTION_STATE_CHANGED", w.api.Enum.AddOnRestrictionType.Chat)
        end
        w:buffs(w:drink(81, 30))
        local start = w.markers[1]
        if banner then assert(start:match("^PARTY D3:%x+:0$")) else assert(start == nil) end
        w:nextFrame()
        chatChanged(true)
        client.setCombat(w, true)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold)
        client.setCombat(w, false)
        w:advance(32)
        chatChanged(true)
        expect(w.chat, hold)
        chatChanged(false)
        expect(w.chat, hold)
        expect(w.chatSentAt, 0)
        chatChanged(false)
        fullUpdate(w)
        expect(w.chat, hold)
        expect(w.markers, start)
        expect(w.printed, blockedNotice("Interrupted alert"))
        client.assert(w.blockedCalls == 0)
    end
end)

test("combat without an announced break stays quiet", function()
    local w = party()
    client.setCombat(w, true)
    w:event("PLAYER_STARTED_MOVING")
    client.setCombat(w, false)
    expect(w.chat)
    expect(w.markers)
end)

test("turning off new alerts preserves the finish setting for an announced break", function()
    for _, announceInterrupted in ipairs({ true, false }) do
        local w = startedDrink(81, 30)
        w:set("announceInterrupted", announceInterrupted)
        w.api.SlashCmdList.HTP("toggle")
        client.assert(w.api.HoldThePullCharDB.enabled == false)
        client.setCombat(w, true)
        expect(w.chat, hold, announceInterrupted and "PARTY " .. interrupted or nil)
        w:buffs()
        if announceInterrupted then expect(w.chat, hold, "PARTY " .. interrupted)
        else expect(w.chat, hold) end
    end
end)

for _, gate in ipairs({ "route", "zone", "lockdown", "secret lockdown", "throwing lockdown",
    "Interrupted toggle", "chat toggle", "missing send", "throwing send" }) do
    test("Interrupted respects " .. gate .. " at combat entry", function()
        for _, recoverInCombat in ipairs({ false, true }) do
            local w = party()
            w:buffs(w:drink(81, 30))
            local start = assert(w.markers[1])
            local id = assert(start:match("^PARTY D3:(%x+):0$"))
            w:nextFrame()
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
            if gate == "chat toggle" then w:set("breaksEnabled", false) end
            if gate == "missing send" then api.C_ChatInfo.SendChatMessage = nil end
            if gate == "throwing send" then api.C_ChatInfo.SendChatMessage = function() error("send refused") end end
            client.setCombat(w, true)
            expect(w.chat, hold)
            if not recoverInCombat then
                w:buffs()
                client.setCombat(w, false)
                expect(w.chat, hold)
            end

            api.IsInGroup, w.zone, w.locked = group, zone, false
            api.C_ChatInfo.InChatMessagingLockdown, api.C_ChatInfo.SendChatMessage = lockdown, send
            w:set("announceInterrupted", true)
            w:set("breaksEnabled", true)
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            if recoverInCombat then
                w:buffs()
                client.setCombat(w, false)
            end
            fullUpdate(w)
            w:advance(3)
            expect(w.chat, hold)
            local shared = gate == "Interrupted toggle" or gate == "chat toggle"
                or gate == "missing send" or gate == "throwing send"
            expect(w.markers, start, shared and "PARTY I1:" .. id or nil)
            client.assert(w.blockedCalls == 0)
        end
    end)
end

test("combat during loading skips a late Done but preserves a meal that continues", function()
    for _, continues in ipairs({ false, true }) do
        local w = startedDrink(81, 30)
        local start = w.markers[1]
        w:event("LOADING_SCREEN_ENABLED")
        client.setCombat(w, true)
        if not continues then w:buffs() end
        w:event("LOADING_SCREEN_DISABLED")
        client.setCombat(w, false)
        expect(w.chat, hold)
        expect(w.markers, start)
        w:buffs()
        expect(w.chat, hold, continues and done or nil)
        expect(w.markers, start, continues and "PARTY F1:" .. assert(start:match("D3:(%x+)")) or nil)
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.", continues and doneBanner or nil)
    end
end)

test("loading after combat entry does not repeat Interrupted", function()
    local w = startedDrink(81, 30)
    local start = assert(w.markers[1])
    local id = assert(start:match("^PARTY D3:(%x+):0$"))
    client.setCombat(w, true)
    expect(w.chat, hold, "PARTY " .. interrupted)
    w:event("LOADING_SCREEN_ENABLED")
    w:event("PLAYER_LEAVING_WORLD")
    w:buffs()
    client.setCombat(w, false)
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("LOADING_SCREEN_DISABLED")
    fullUpdate(w)
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.markers, start, "PARTY I1:" .. id)
end)

test("SEATED a drink expires at half mana with a hidden Shield", function()
    for _, removal in ipairs({ "still listed", "before the timer", "after the timer" }) do
        local w = party()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w.mana = 50
        w:buffs(shield, w:drink(81, 2))
        w.secretIndex = 1
        w:advance(2 - 1 / 64)
        expect(w.chat, hold)
        if removal == "before the timer" then w.auras = { shield } end
        w:advance(1 / 64)
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, 2)
        if removal == "after the timer" then w:buffs(shield) end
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
    local w = party()
    w:buffs(w:drink(81, 2), w:food(82, 5))
    w.secretIndex = 2
    w:advance(3)
    expect(w.chat, hold)
    w.secretIndex = nil
    fullUpdate(w)
    w:advance(2)
    expect(w.chat, hold, done)
    expect(w.chatSentAt, 0, 5)
end)

test("the natural expiry check confirms readable loss once without an aura event", function()
    for _, evidence in ipairs({ "gone", "expired slot", "hidden", "unreported renewal", "reported renewal" }) do
        local w = party()
        local meal = w:drink(81, 2)
        w:buffs(meal)
        w:advance(2 - 1 / 64)
        expect(w.chat, hold)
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

        w:advance(1 / 64)
        local finished = evidence == "gone" or evidence == "expired slot"
        if finished then
            expect(w.chat, hold, done)
            expect(w.chatSentAt, 0, 2)
        else
            expect(w.chat, hold)
        end

        if renewed then
            w:advance(6 - 1 / 64)
            expect(w.chat, hold)
            w.auras = {}
            w:advance(1 / 64)
            expect(w.chat, hold, done)
            expect(w.chatSentAt, 0, 8)
        elseif not finished then
            w:advance(10)
            expect(w.chat, hold)
            client.assert(scheduled == 0, evidence .. " should not trigger polling after expiry")
            w.aurasSecret = false
            w:buffs()
            expect(w.chat, hold, done)
            expect(w.chatSentAt, 0, 12)
        end
        w:advance(10)
        expect(w.chat, hold, done)
    end
end)

test("combat interrupts the entire mixed meal before either buff disappears", function()
    local w = party()
    local food = w:food(82, 30)
    w:buffs(w:drink(81, 30), food)
    w:nextFrame()
    client.setCombat(w, true)
    expect(w.chat, hold, "PARTY " .. interrupted)
    w:buffs(food)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    client.setCombat(w, false)
    expect(w.chat, hold, "PARTY " .. interrupted)
end)

for _, action in ipairs({ "move", "cancel" }) do
    test("early " .. action .. " out of combat sends Done", function()
        local w = party()
        w:buffs(w:drink(81, 30), w:food(82, 30))
        w:nextFrame()
        expect(w.chat, hold)
        if action == "move" then
            w:event("PLAYER_STARTED_MOVING")
        else
            w.auras = {}
            w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81, 82 } })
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
        local w = party({ [setting] = message })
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
    test("an interruption uses the allowed " .. route .. " chat route", function()
        for _, chatEnabled in ipairs(route == "RAID" and { false, true } or { true }) do
            local settings = { breaksEnabled = chatEnabled, shareHold = false, shareDone = false,
                shareInterrupted = false }
            local w = client.new(settings, function(world)
                world.group, world.zone = route, route == "RAID" and "raid" or "party"
            end)
            w:buffs(w:drink(81, 30))
            local chat = chatEnabled and { route .. " " .. client.hold } or {}
            expect(w.chat, unpack(chat))
            w:nextFrame()
            client.setCombat(w, true)
            w:event("PLAYER_STARTED_MOVING")
            w:buffs()
            if chatEnabled then chat[2] = route .. " " .. interrupted end
            expect(w.chat, unpack(chat))
            client.setCombat(w, false)
            w:advance(6)
            fullUpdate(w)
            expect(w.chat, unpack(chat))
            expect(w.markers)
            assert(w.blockedCalls == 0)
        end
    end)
end

local combatRoutes = {
    { route = "PARTY", text = false },
    { route = "PARTY", text = true, banner = "INSTANCE_CHAT" },
    { route = "RAID", text = true },
    { route = "RAID", text = false },
    { route = "INSTANCE_CHAT", text = true },
    { route = "INSTANCE_CHAT", text = false },
}
for _, delivery in ipairs(combatRoutes) do
    local route, text = delivery.route, delivery.text
    local bannerRoute = delivery.banner or route
    test(("COMBAT-ROUTE interruption on %s with %s banners and group chat %s")
        :format(route, bannerRoute, tostring(text)), function()
        local w = client.new({ breaksEnabled = text }, function(world)
            world.group, world.zone = route, route == "RAID" and "raid" or "party"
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
        local chat = text and { route .. " " .. client.hold } or {}
        local chatSentAt = text and { 0 } or {}
        local markers = { assert(w.markers[1]) }
        local markerID = assert(markers[1]:match("^" .. bannerRoute .. " D3:(%x+):0$"))
        w:nextFrame()
        client.setCombat(w, true)
        if text then chat[2], chatSentAt[2] = route .. " " .. interrupted, w.now end
        markers[2] = bannerRoute .. " I1:" .. markerID
        expect(w.chat, unpack(chat))
        expect(w.chatSentAt, unpack(chatSentAt))
        expect(w.markers, unpack(markers))
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.", interruptedBanner)

        w:event("PLAYER_STARTED_MOVING")
        w:buffs()
        client.setCombat(w, false)
        w:advance(6)
        fullUpdate(w)
        expect(w.chat, unpack(chat))
        expect(w.markers, unpack(markers))
        client.expectAudibleBanners(w, "Hold the pull, Mira is eating/drinking.", interruptedBanner)
        assert(w.blockedCalls == 0)
    end)
end

test("only the first matching finish shows a peer banner in combat", function()
    for _, matches in ipairs({ false, true }) do
        local sender = party({ breaksEnabled = false })
        local peer = client.new(nil, function(w)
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
        local interrupt = "I1:" .. id
        expect(sender.markers, "PARTY " .. start, "PARTY " .. interrupt)
        expect(sender.chat)
        client.setCombat(peer, true)
        peer:receive(interrupt, "Paz Other")
        peer:receive("I1:abc", "Mira")
        peer:receive(interrupt, "Mira", "RAID")
        if matches then
            peer:receive(interrupt, "Mira")
            peer:receive(interrupt, "Mira")
        end
        peer:receive("F1:" .. id, "Mira")
        expect(peer.warnings, warning, matches and interruptedBanner or doneBanner)
        client.setCombat(peer, false)
        peer:receive("F1:" .. id, "Mira")
        peer:receive(start, "Mira")
        client.expectAudibleBanners(peer, warning, matches and interruptedBanner or doneBanner)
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
    local chat = chatLocked and "blocked" or "sent"
    test("reload skips the blocked banner after Interrupted chat was " .. chat, function()
        local w = party({ ready = false, announceInterrupted = true })
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 30))
        local start = w.markers[1]:match("^PARTY (D3:%x+:0)$")
        assert(start)
        w:nextFrame()
        if chatLocked then w.locked = true else client.lockDuringSend(w) end
        client.setCombat(w, true)
        w:event("PLAYER_STARTED_MOVING")
        w:buffs()
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if chatLocked then expect(w.chat, hold) else expect(w.chat, hold, "PARTY " .. interrupted) end
        expect(w.markers, "PARTY " .. start)
        assert(w.blockedCalls == 0)
        w:event("PLAYER_LOGOUT")

        local reloaded = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.locked, world.combat = true, true, true
            world.zone, world.serverNow = "party", w.serverNow
        end, rejoinPartyA)
        expect(reloaded.chat)
        expect(reloaded.markers)
        reloaded.locked = false
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(reloaded.markers)
        expect(reloaded.chat)
        client.setCombat(reloaded, false)
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(reloaded.markers)
        expect(reloaded.chat)
        assert(reloaded.blockedCalls == 0)
    end)
end

test("older latched Interrupted saves never replay after reload", function()
    local w = party()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    assert(w.markers[1]:match("^PARTY D3:%x+:0$"))
    local saved = client.copySave(w.api.HoldThePullDB)
    saved.resumeBreak.interrupted = true
    for _, inCombat in ipairs({ false, true }) do
        local reloaded = client.new(client.copySave(saved), function(world)
            world.reloading, world.combat, world.zone = true, inCombat, w.zone
        end, rejoinPartyA)
        client.setCombat(reloaded, false)
        fullUpdate(reloaded)
        expect(reloaded.chat)
        expect(reloaded.markers)
        expect(reloaded.warnings)
    end
end)

for _, ending in ipairs({ "Done", "Interrupted" }) do
    test("going back to a group that already heard Hold sends it only " .. ending, function()
        for _, reload in ipairs({ false, "with logout", "without logout" }) do
            local w = party()
            local function move(from, to)
                w.group = nil
                w:event("GROUP_LEFT", 1, from)
                w:event("GROUP_ROSTER_UPDATE")
                w.group = "PARTY"
                w:event("GROUP_JOINED", 1, to)
                w:event("GROUP_ROSTER_UPDATE")
                w:nextFrame()
            end
            w:event("GROUP_JOINED", 1, "Party-A")
            local drink = w:drink(81, 60)
            w:buffs(drink)
            w:nextFrame()
            move("Party-A", "Party-B")
            expect(w.chat, hold, hold)
            expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
            local sent = 2
            if reload then
                if reload == "with logout" then w:event("PLAYER_LOGOUT") end
                w = client.new(client.copySave(w.api.HoldThePullDB), function(after)
                    after.reloading, after.zone, after.auras = true, "party", { drink }
                    after.now, after.serverNow = w.now, w.serverNow
                end)
                w:event("GROUP_JOINED", 1, "Party-B")
                sent = 0
            end
            move("Party-B", "Party-A")
            client.assert(#w.chat == sent and #w.markers == sent)
            if ending == "Done" then w:buffs() else client.setCombat(w, true) end
            client.assert(#w.chat == sent + 1 and #w.markers == sent + 1)
            client.assert(w.chat[sent + 1] == (ending == "Done" and done or "PARTY " .. interrupted))
            client.assert(w.markers[sent + 1]:find(ending == "Done" and "^PARTY F2:" or "^PARTY I2:"))
            client.assert(w.warnings[#w.warnings] == (ending == "Done" and doneBanner or interruptedBanner))
            client.assert(#w.warnings == (reload and 1 or 2))
            client.setCombat(w, false)
            w:buffs()
            w:buffs(w:drink(82, 60))
            client.assert(#w.chat == sent + 2 and w.chat[sent + 2] == hold)
        end
    end)

    test("returning while paused sends only " .. ending .. " to a party that heard Hold", function()
        local w = party()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 60))
        w:nextFrame()
        w:event("GROUP_LEFT", 1, "Party-A")
        w:event("GROUP_JOINED", 1, "Party-B")
        w:nextFrame()
        expect(w.chat, hold, hold)
        w:set("enabled", false)
        w:event("GROUP_LEFT", 1, "Party-B")
        w:event("GROUP_JOINED", 1, "Party-A")
        w:nextFrame()
        expect(w.chat, hold, hold)
        if ending == "Done" then w:buffs() else client.setCombat(w, true) end
        expect(w.chat, hold, hold, ending == "Done" and done or "PARTY " .. interrupted)
        client.assert(#w.markers == 2)
    end)
end

local function blockedSwitch(blockedInA)
    local w = party()
    w.locked = blockedInA
    w:event("GROUP_JOINED", 1, "A")
    w:buffs(w:drink(81, 60))
    w:nextFrame()
    w.locked = true
    w:event("GROUP_LEFT", 1, "A")
    w:event("GROUP_JOINED", 1, "B")
    return w
end

local function reloadSwitch(w)
    w:event("PLAYER_LOGOUT")
    return client.new(client.copySave(w.api.HoldThePullDB), function(after)
        after.reloading, after.locked, after.zone, after.auras = true, w.locked, "party", w.auras
    end)
end

test("reloading in the blocked party keeps the first party's Hold", function()
    local w = blockedSwitch(false)
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, hold)
    w = reloadSwitch(w)
    w:event("GROUP_JOINED", 1, "B")
    w:event("GROUP_JOINED", 1, "A")
    unlock(w)
    expect(w.chat)
    expect(w.markers)
    w:event("GROUP_LEFT", 1, "B")
    w:nextFrame()
    w:buffs()
    expect(w.chat, done)
    client.assert(#w.markers == 1 and w.markers[1]:find("^PARTY F2:"))
end)

test("a return before the old party leaves survives unlock and reload", function()
    for _, blocked in ipairs({ false, true }) do
        local w = blockedSwitch(blocked)
        w:event("GROUP_JOINED", 1, "A")
        unlock(w)
        expect(w.chat, hold)
        local peer = party()
        peer:event("GROUP_JOINED", 1, "A")
        peer:receive(w.markers[1]:match("^PARTY (.+)$"), "Lin")
        client.expectAudibleBanners(peer, "Hold the pull, Lin is eating/drinking.")
        local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
        w = reloadSwitch(w)
        if not blocked then w:event("GROUP_LEFT", 1, "B") end
        w:nextFrame()
        w:buffs()
        expect(w.chat, done)
        if blocked then expect(w.markers, "PARTY F1:" .. id)
        else client.assert(#w.markers == 1 and w.markers[1]:find("^PARTY F2:")) end
    end
end)

test("a personal Hold turned on while chat is blocked still shows after a reload", function()
    local before = client.new({ ownHold = false }, function(w) w.locked = true end)
    before:buffs(before:drink(81))
    before:set("ownHold", true)
    before:event("PLAYER_LOGOUT")
    local w = client.new(client.copySave(before.api.HoldThePullDB), function(after)
        after.reloading, after.locked, after.auras = true, true, before.auras
    end)
    unlock(w)
    client.expectAudibleBanners(w, "Hold the pull, Mira is eating/drinking.")
    expect(w.chat, hold)
end)

test("each party hears one Hold when joins and leaves arrive in either order around a reload or unlock", function()
    local rosters = { friends = { { "Lin" }, { "Paz", "Other" } }, strangers = { { "Nox" }, { "Zed" } },
        mixed = { { "Nox" }, { "Paz", "Other" } }, loading = { { "Placeholder" }, { "Nox" } } }
    -- "+B" joins B and "-B" leaves it. Forever may not repeat the join after a reload.
    for script, expected in pairs({
        ["+A drink stand reload drink +B -A"] = { hold, hold, done },
        ["+A drink stand reload drink -A +B"] = { hold, hold, done },
        ["+A drink stand +B -A +A reload -B drink +B -A"] = { hold, hold, done },
        ["+A drink +B lock -A -B +C -C unlock +A"] = { hold, hold, done },
        ["+A lock drink -A unlock +B +C -B"] = { hold, hold, done },
        ["+A drink hide +B -A reload show"] = { hold, hold, done },
        ["+A drink -A +B hide +A reload -B show"] = { hold, hold, done },
        ["+A lock drink reload raid unlock"] = { hold, done },
        ["+A reload lock drink reload raid unlock"] = { hold, done },
        ["+A lock drink -A reload +B raid unlock"] = { hold, done },
        ["+A reload drink solo +B"] = { hold, hold, done },
        ["+A drink -A stand +B drink reload"] = { hold, done },
        -- The first party has no name here, so who is in the next one decides.
        ["drink solo +B reload"] = { hold, done },
        ["drink solo strangers +B reload"] = { hold, hold, done },
        ["drink reload solo strangers +B reload friends +A"] = { hold, hold, done },
        ["drink solo strangers lock +B reload unlock"] = { hold, hold, done },
        ["drink solo loading +B strangers roster"] = { hold, hold, done },
        ["raid drink solo strangers raid +B"] = { hold, hold, done },
        ["drink solo mixed +B reload"] = { hold },
        ["drink solo loading +B mixed roster roster"] = { hold },
        ["drink solo mixed +B strangers roster"] = { hold, hold, done },
        ["drink solo strangers +B mixed +A"] = { hold, hold },
        ["drink solo strangers +B mixed +A friends roster"] = { hold, hold, done },
        ["drink solo strangers +B mixed +A reload loading +B"] = { hold, hold, done },
        ["drink solo strangers +B reload -A -B mixed +A"] = { hold, hold, done },
        -- B's names can stay up for a moment after we return to A. A new party with B's members still hears Hold.
        ["drink solo strangers +B +A friends roster"] = { hold, hold, done },
        ["drink solo strangers +B +A friends"] = { hold, hold, done },
        ["drink solo strangers +B +A reload friends roster"] = { hold, hold, done },
        ["drink solo loading +B reload strangers roster solo friends +A"] = { hold, hold, done },
        ["drink solo strangers +B +C wait"] = { hold, hold, hold, done },
        -- Someone who joined the first party after Hold doesn't decide whether the next one heard it.
        ["drink mixed roster solo mixed +A"] = { hold, done },
        ["drink mixed reload solo mixed +A"] = { hold, done },
        ["drink strangers roster solo strangers +B"] = { hold, hold, done },
        ["drink strangers roster solo strangers +B +A friends roster"] = { hold, hold, done },
        ["drink solo mixed +B -A +A -B"] = { hold, hold, done },
        ["drink solo +B reload -A"] = { hold, hold, done },
        ["drink solo mixed +B reload -A"] = { hold, hold, done },
        ["drink solo mixed +B reload stand drink"] = { hold, done },
    }) do
        local w = client.new()
        local chat, meals = {}, 0
        for step in script:gmatch("%S+") do
            local sent = #w.chat
            if step == "reload" then
                w:event("PLAYER_LOGOUT")
                local db = client.copySave(w.api.HoldThePullDB)
                w = client.new(db, function(after)
                    after.reloading, after.auras, after.locked = true, w.auras, w.locked
                    after.now, after.serverNow, after.group = w.now, w.serverNow, w.group
                    after.aurasSecret, after.roster = w.aurasSecret, w.roster
                end)
                sent = 0
            elseif step == "drink" then
                meals = meals + 1
                w:buffs(w:drink(meals))
            elseif step == "stand" then
                w:buffs()
            elseif step == "lock" or step == "unlock" then
                w.locked = step == "lock"
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
            elseif step == "hide" or step == "show" then
                w.aurasSecret = step == "hide"
                w:event("UNIT_AURA", "player")
            elseif rosters[step] then
                for i, name in ipairs(rosters[step]) do
                    w.roster["party" .. i], w.roster["raid" .. i + 1] = name, name
                end
            elseif step == "roster" then
                w:event("GROUP_ROSTER_UPDATE")
            elseif step == "wait" then
                w:advance(1)
            elseif step == "raid" or step == "solo" then
                w.group = step == "raid" and "RAID" or nil
                w:event("GROUP_ROSTER_UPDATE")
            else
                w.group = w.group or "PARTY"
                w:event(step:sub(1, 1) == "+" and "GROUP_JOINED" or "GROUP_LEFT", 1, step:sub(2))
            end
            w:nextFrame()
            if step == "stand" then chat = {} else
                for i = sent + 1, #w.chat do chat[#chat + 1] = w.chat[i] end
            end
        end
        local sent = #w.chat
        w:buffs()
        w:nextFrame()
        for i = sent + 1, #w.chat do chat[#chat + 1] = w.chat[i] end
        local heard = table.concat(chat, "|"):gsub("RAID ", "PARTY ")
        client.assert(heard == table.concat(expected, "|"), script .. ": " .. heard)
        client.assert(w.warnings[#w.warnings] == doneBanner, script .. ": missing personal Done")
    end
end)

test("an interruption never announces to a replacement group", function()
    local w = party()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    local start = assert(w.markers[1])
    w:nextFrame()
    w.group = nil
    w:event("GROUP_LEFT", 1, "Party-A")
    client.setCombat(w, true)
    w.group = "PARTY"
    w:event("GROUP_JOINED", 1, "Party-B")
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    client.setCombat(w, false)
    fullUpdate(w)
    expect(w.chat, hold)
    expect(w.markers, start)
end)

for _, order in ipairs({ "leave, roster, join", "leave and join at once", "roster before join" }) do
    for _, ending in ipairs({ "Done", "Interrupted" }) do
        test("switching groups mid-break tells the new group Hold and " .. ending .. ", " .. order, function()
            local w = party()
            w:event("GROUP_JOINED", 1, "Party-A")
            w:event("GROUP_ROSTER_UPDATE")
            w:buffs(w:drink(81, 30))
            w:nextFrame()
            if order == "leave and join at once" then
                w:event("GROUP_LEFT", 1, "Party-A")
            else
                w.group = nil
                w:event("GROUP_LEFT", 1, "Party-A")
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(draw(3))
                w.group = "PARTY"
                if order == "roster before join" then w:event("GROUP_ROSTER_UPDATE") end
            end
            w:event("GROUP_JOINED", 1, "Party-B")
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, hold, hold)
            fullUpdate(w)
            w:nextFrame()
            if ending == "Done" then w:buffs() else client.setCombat(w, true) end
            local first, second = w.markers[1], w.markers[2]
            local id = assert(second:match("^PARTY D3:(%x+):0$"))
            assert(first ~= second)
            expect(w.chat, hold, hold, ending == "Done" and done or "PARTY " .. interrupted)
            expect(w.markers, first, second, "PARTY " .. (ending == "Done" and "F1:" or "I1:") .. id)
            expect(w.warnings, "Hold the pull, Mira is eating/drinking.",
                ending == "Done" and doneBanner or interruptedBanner)
        end)
    end
end

test("returning to the same group mid-break sends no second Hold", function()
    local w = party()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    w.group = nil
    w:event("GROUP_LEFT", 1, "Party-A")
    w.group = "PARTY"
    w:event("GROUP_JOINED", 1, "Party-A")
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("death and regen do not finish an already interrupted break again", function()
    local w = party()
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    client.setCombat(w, true)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    expect(w.chat, hold, "PARTY " .. interrupted)
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    local clear = w.markers[2]
    assert(clear == "PARTY I1:" .. id)
    w.dead = true
    w:event("PLAYER_DEAD")
    client.setCombat(w, false)
    w.dead = false
    fullUpdate(w)
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.markers, w.markers[1], clear)
end)

test("reloading into combat without a combat entry event does not infer Interrupted", function()
    local w = party()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    client.assert(w.markers[1]:match("^PARTY D3:%x+:0$"))
    w:nextFrame()
    w:event("PLAYER_LOGOUT")

    local reloaded = client.new(client.copySave(w.api.HoldThePullDB), function(world)
        world.combat, world.reloading, world.zone = true, true, "party"
        world.now, world.serverNow = w.now, w.serverNow
        world.aurasSecret = true
    end, rejoinPartyA)
    fullUpdate(reloaded)
    expect(reloaded.chat)
    reloaded.aurasSecret = false
    client.setCombat(reloaded, false)
    fullUpdate(reloaded)
    expect(reloaded.chat)
    expect(reloaded.markers)
    expect(reloaded.warnings)
    expect(reloaded.printed)

    reloaded:buffs(reloaded:drink(82, reloaded.now + 30))
    reloaded:nextFrame()
    reloaded:buffs()
    expect(reloaded.chat, hold, done)
end)

local function reload(w, combat, ...)
    w:event("PLAYER_LOGOUT")
    local auras = { ... }
    return client.new(client.copySave(w.api.HoldThePullDB), function(world)
        world.combat, world.aurasSecret, world.auras = combat, combat, auras
        world.reloading, world.zone = true, "party"
        world.now, world.serverNow = w.now, w.serverNow
    end, rejoinPartyA)
end

local function reloadIntoCombat()
    local w = party()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    return reload(w, true, w:drink(81, 30)), "PARTY F1:" .. assert(w.markers[1]:match("D3:(%x+)"))
end

for _, ending in ipairs({ "running out", "moving", "running out during another reload" }) do
    test("a meal that outlasts a reload into combat sends its real Done after " .. ending, function()
        local w, finish = reloadIntoCombat()
        w.aurasSecret = false
        if ending == "moving" then
            w.combat = false
            w:event("PLAYER_STARTED_MOVING")
        else
            client.setCombat(w, false)
            fullUpdate(w)
            expect(w.chat)
            if ending == "running out" then w:buffs() else w = reload(w, false) end
        end
        fullUpdate(w)
        expect(w.chat, done)
        expect(w.markers, finish)
        expect(w.warnings, doneBanner)
    end)
end

test("a second reload still ends quietly when the meal ended in the fight", function()
    local w = reload(reloadIntoCombat(), false)
    fullUpdate(w)
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
end)

test("a second fight interrupts a restored break even if death is already visible", function()
    for _, deathFirst in ipairs({ false, true }) do
        local w, finish = reloadIntoCombat()
        client.setCombat(w, false)
        w.dead, w.combat = true, true
        if deathFirst then w:event("PLAYER_DEAD") end
        client.setCombat(w, true)
        expect(w.chat, "PARTY " .. interrupted)
        expect(w.markers, (finish:gsub("F1:", "I1:")))
        expect(w.warnings, interruptedBanner)
    end
end)

for _, case in ipairs({
    { name = "early loss", eventAt = 2 },
    { name = "loss just before expiry", eventAt = 5 - 1 / 64 },
    { name = "natural loss without an aura event", gone = true },
    { name = "timer before aura event at expiry", eventAt = 5, gone = true },
    { name = "aura event before timer at expiry", eventAt = 5, deferTimer = true },
    { name = "late aura event", eventAt = 5.25, gone = true },
    { name = "listed but expired aura", eventAt = 6.5 },
}) do
    test("Done chat latency for " .. case.name, function()
        local deferred = {}
        local w = party()
        if case.deferTimer then
            local after = w.api.C_Timer.After
            w.api.C_Timer.After = function(delay, callback)
                if w.now + delay == 5 then
                    deferred[#deferred + 1] = callback
                else
                    after(delay, callback)
                end
            end
        end
        w:buffs(w:drink(81, 5))
        local chatAt = math.min(case.eventAt or 5, 5)
        w:advance(chatAt - 1 / 64)
        expect(w.chat, hold)
        if case.gone then w.auras = {} end
        w:advance(1 / 64)
        if chatAt < 5 or case.deferTimer then
            expect(w.chat, hold)
            w:buffs()
        end
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, chatAt)
        if case.deferTimer then
            assert(#deferred > 0)
            for _, callback in ipairs(deferred) do callback() end
        elseif case.eventAt and case.eventAt >= 5 then
            w:advance(case.eventAt - w.now)
            w:buffs()
        end
        w:advance(5)
        expect(w.chat, hold, done)
        assert(w.blockedCalls == 0)
    end)
end

test("reload sends Done at once for a meal that ended before or during it", function()
    for _, endedBefore in ipairs({ false, true }) do
        local w = startedDrink(81, 5)
        w:advance(4.75 - w.now)
        if endedBefore then
            w.locked = client.secret
            w:advance(0.25)
            w:buffs()
        end
        w:event("PLAYER_LOGOUT")
        expect(w.chat, hold)
        local db = client.copySave(w.api.HoldThePullDB)
        if endedBefore then assert(db.resumeBreak).mealEnded = nil end
        local reloaded = client.new(db, function(world)
            world.now, world.serverNow = 5.25, w.serverNow + (5.25 - w.now)
            world.reloading, world.zone = true, w.zone
        end)
        expect(reloaded.chat, done)
        expect(reloaded.chatSentAt, 5.25)
        reloaded:advance(2)
        fullUpdate(reloaded)
        expect(reloaded.chat, done)
    end
end)

test("raid chat delivers Done on early loss or natural expiry", function()
    for _, natural in ipairs({ false, true }) do
        local w = client.new(nil, function(world) world.group = "RAID" end)
        local raidHold, raidDone = "RAID " .. client.hold, "RAID " .. client.done
        local expires = natural and 2 or 30
        w:buffs(w:drink(81, expires))
        local endedAt = natural and expires or 0.25
        w:advance(endedAt - 1 / 64)
        expect(w.chat, raidHold)
        local start = assert(w.markers[1])
        local id = assert(start:match("^RAID D3:(%x+):0$"))
        w:advance(1 / 64)
        if not natural then w:buffs() end
        expect(w.chat, raidHold, raidDone)
        expect(w.chatSentAt, 0, endedAt)
        w:buffs()
        w:advance(6)
        expect(w.chat, raidHold, raidDone)
        expect(w.markers, start, "RAID F1:" .. id)
        assert(w.blockedCalls == 0)
    end
end)

test("SEATED an active meal needs no aura polling", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, expires in ipairs({ false, 30 }) do
            local w = party()
            local auraAPI = w.api.C_UnitAuras
            local readAura, auraReads = auraAPI.GetAuraDataByIndex, 0
            auraAPI.GetAuraDataByIndex = function(...)
                auraReads = auraReads + 1
                return readAura(...)
            end
            w:advance(1)
            w:buffs(w[kind](w, 81, expires or nil))
            local once = auraReads
            w:advance(1.625)
            client.assert(auraReads == once)
            expect(w.chat, hold)
            w:buffs()
            w:advance(2)
            client.assert(w.blockedCalls == 0)
            expect(w.chat, hold, done)
        end
    end
end)

test("SEATED power updates leave a drink active on and after the Hold frame", function()
    for _, sameFrame in ipairs({ true, false }) do
        local w = party()
        local attempts = client.captureSends(w, { sameFrame and 0 or 8 })
        w:buffs(w:drink(81, 30))
        expect(w.chat, hold)
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
        local marker = assert(attempts[1])
        local id = client.assert(marker:match("^PARTY D3:(%x+):0$"))
        expect(attempts.times, 0)
        if not sameFrame then
            expect(w.markers)
            w:nextFrame()
            expect(attempts, marker, marker)
            expect(attempts.times, 0, w.now)
            w:advance(0.125 - w.now)
        end
        expect(w.markers, marker)
        w:power(100)
        if sameFrame then
            expect(w.chat, hold)
            w:nextFrame()
        end
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, sameFrame and 1 / 60 or 0.125)
        w:advance(1)
        expect(w.chat, hold, done)
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.", doneBanner)
        expect(w.markers, marker, "PARTY F1:" .. id)
    end
end)

local function countAuraReads(w)
    local api, count = w.api.C_UnitAuras, { reads = 0 }
    local read = api.GetAuraDataByIndex
    function api.GetAuraDataByIndex(...)
        count.reads = count.reads + 1
        return read(...)
    end
    return count
end

test("SEATED one mana change reads the buffs once during a drink", function()
    local w = party()
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    local count = countAuraReads(w)
    -- The game can fire all three for one change.
    for _, event in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER" }) do
        if w.frame:IsEventRegistered(event) then w:power(60, event) end
    end
    client.assert(count.reads == 2, "expected the Drink and the end of the list, got " .. count.reads)
    expect(w.chat, hold)
end)

test("MEAL-COMBAT idle buff updates wait for the fight to end", function()
    local w = party()
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 998 }
    w:buffs(shield)
    client.setCombat(w, true)
    local count = countAuraReads(w)
    fullUpdate(w)
    w:event("UNIT_AURA", "player", { addedAuras = { shield } })
    w:buffs(shield, w:drink(81, 30))
    client.assert(count.reads == 0, "an idle fight read " .. count.reads .. " buffs")
    expect(w.chat)
    client.setCombat(w, false)
    expect(w.chat, hold)
    w:nextFrame()
    w:buffs(shield)
    expect(w.chat, hold, done)
end)

test("MEAL-COMBAT after a reload during a fight, later buff updates wait for it to end", function()
    local w = client.new(nil, function(world)
        world.zone, world.reloading, world.combat = "party", true, true
    end)
    local count = countAuraReads(w)
    fullUpdate(w)
    w:buffs(w:drink(81, 30))
    client.assert(count.reads == 0, "a reloaded fight read " .. count.reads .. " buffs")
    expect(w.chat)
    client.setCombat(w, false)
    expect(w.chat, hold)
end)

test("SEATED a food break posts a plain Hold when chat unlocks", function()
    for _, companion in ipairs({ "none", "drink", "hidden Shield" }) do
        local w = party()
        w.locked = true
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
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
        expect(w.markers)
        w:advance(0.25)
        unlock(w)
        expect(w.chat, hold)
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
        client.assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
        w:nextFrame()
        expect(w.chat, hold)
        w.secretIndex = nil
        w:buffs()
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0.25, w.now)
        client.assert(w.blockedCalls == 0)
    end
end)

test("SEATED Food stays active through an unreported renewal", function()
    for _, change in ipairs({ "unchanged", "duration", "instance" }) do
        local w = party()
        local food = w:food(81, 30)
        w:buffs(food)
        w:advance(0.125)
        if change == "duration" then food.expires = 45 end
        if change == "instance" then w.auras = { w:food(82, 45) } end
        w:advance(1)
        expect(w.chat, hold)
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("SEATED Food stays active across an aura change during chat lockdown", function()
    for _, change in ipairs({ "renewal", "replacement", "hidden duration" }) do
        local w = party()
        w.locked = true
        local food = w:food(81, 30)
        w:buffs(food)
        expect(w.chat)
        w:advance(0.25)
        if change == "renewal" then food.expires = 45 end
        if change == "replacement" then w.auras = { w:food(82, 45) } end
        local read = w.api.C_UnitAuras.GetAuraDuration
        if change == "hidden duration" then
            w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
        end
        unlock(w)
        expect(w.chat, hold)
        expect(w.chatSentAt, 0.25)
        client.assert(w.blockedCalls == 0)
        w.api.C_UnitAuras.GetAuraDuration = read
        w:advance(1)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("SEATED a mixed meal without a mana pool stays active while Food is hidden", function()
    for _, hidden in ipairs({ false, true }) do
        local w = party()
        w.mana, w.manaMax = 0, 0
        w:buffs(w:drink(81, 30), w:food(82, 30))
        w:advance(0.125)
        w:power(0)
        expect(w.chat, hold)
        if hidden then w.secretIndex = 2 end
        w:advance(0.75)
        expect(w.chat, hold)
        fullUpdate(w)
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
        client.assert(#w.markers == 2 and w.blockedCalls == 0)
    end
end)

test("SEATED Food stays active when its spell becomes readable again", function()
    local w = party()
    w:buffs(w:food(81, 30))
    w:advance(0.125)
    w.secretSpells[433] = true
    fullUpdate(w)
    w:advance(0.75)
    expect(w.chat, hold)
    w.secretSpells[433] = false
    fullUpdate(w)
    w:advance(0.75)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

test("SEATED a hidden renewal keeps checking after the old expiry", function()
    for _, kind in ipairs({ "food", "drink" }) do
        local w = party()
        local meal = w[kind](w, 81, 2)
        w.mana = 25
        w:buffs(meal)
        w:advance(1.875)
        w.secretIndex, meal.expires = 1, 30
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
        w:advance(0.25)
        if kind == "drink" then w:power(35) end
        w:advance(1.25)
        w.secretIndex = nil
        w:advance(3)
        expect(w.chat, hold)
        if kind == "drink" then w.mana = 100 end
        w:advance(1)
        expect(w.chat, hold)
        w:advance(30 - w.now)
        expect(w.chat, hold, done)
        expect(w.chatSentAt, 0, 30)
        client.assert(w.blockedCalls == 0)
    end
end)

-- Rotate the loss time and the evidence so every order sees all four pairs without a full cross product.
local interruptCase = 0
for _, order in ipairs({ "combat before loss", "combat after loss", "regen before next frame" }) do
    for _, delivery in ipairs({ "chat and marker", "marker only" }) do
        for _, blocked in ipairs({ "none", "lock", "lock during send" }) do
            local lossAt = interruptCase % 2 * 0.125
            local evidence = interruptCase % 4 < 2 and "full scan" or "exact removal"
            interruptCase = interruptCase + 1
            test(("INTERRUPT-ORDER %gs / %s / %s / %s / %s")
                :format(lossAt, order, evidence, delivery, blocked), function()
                local chatEnabled = delivery == "chat and marker"
                local w = party({ breaksEnabled = chatEnabled })
                w:event("GROUP_JOINED", 1, "Party-A")
                w:buffs(w:drink(81, 30))
                local start = assert(w.markers[1])
                local id = assert(start:match("^PARTY D3:(%x+):0$"))
                local combatLoss = order ~= "combat after loss"
                local chat, markers = chatEnabled and { hold } or {}, { start }
                expect(w.chat, unpack(chat))
                expect(w.markers, start)

                w:advance(lossAt)
                w.locked = blocked == "lock"
                if blocked == "lock during send" then client.lockDuringSend(w) end
                if combatLoss then
                    client.setCombat(w, true)
                    if chatEnabled and blocked ~= "lock" then chat[2] = "PARTY " .. interrupted end
                    expect(w.chat, unpack(chat))
                end
                if evidence == "full scan" then w:buffs()
                else
                    w.auras = {}
                    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81 } })
                end
                if lossAt == 0 and not combatLoss then
                    expect(w.chat, unpack(chat))
                    expect(w.markers, start)
                end
                if not combatLoss then client.setCombat(w, true) end
                if order == "regen before next frame" then client.setCombat(w, false) end
                w:nextFrame()
                local finish = "PARTY " .. (combatLoss and "I1:" or "F1:") .. id
                if chatEnabled and not combatLoss and blocked ~= "lock" then chat[2] = done end
                if blocked == "none" then markers[2] = finish end
                expect(w.chat, unpack(chat))
                expect(w.markers, unpack(markers))

                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                client.setCombat(w, false)
                fullUpdate(w)
                w:advance(1)
                expect(w.chat, unpack(chat))
                expect(w.markers, unpack(markers))
                assert(w.blockedCalls == 0)
            end)
        end
    end
end

test("Done and Interrupted chat settings leave both finish banners enabled", function()
    for _, ready in ipairs({ false, true }) do
        for _, inCombat in ipairs({ false, true }) do
            local w = party()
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
                expect(w.markers, start, "PARTY F1:" .. id)
            end
        end
    end
end)

test("a chat lock drops Done for a confirmed removal and leaves active meals open", function()
    for _, case in ipairs({ "no pool at start", "active drink", "removed while locked" }) do
        local noPoolAtStart = case == "no pool at start"
        local w = party()
        if noPoolAtStart then
            w.mana, w.manaMax = 0, 0
            w:buffs(w:drink(81, 30), w:food(82, 30))
        else
            w:buffs(w:drink(81, 30))
        end
        expect(w.chat, hold)
        w:nextFrame()
        w.locked = true
        if not noPoolAtStart then w:power(100) end
        expect(w.chat, hold)
        if case == "removed while locked" then w:buffs() end
        w.mana, w.manaMax = 0, 0
        unlock(w)
        local finished = case == "removed while locked"
        expect(w.chat, hold)
        w.manaMax = 100
        w:power(100)
        w:buffs()
        expect(w.chat, hold, not finished and done or nil)
        expect(w.printed, finished and blockedNotice("Done alert") or nil)
    end
end)

test("legacy peer Holds show plain text and the matching interruption", function()
    local warning = "Hold the pull, Lin is eating/drinking."
    for _, start in ipairs({ "D2:ab:0", "D2:ab:3600", "D3:ab:0", "D3:ab:3600" }) do
        local w = party()
        w:receive(start, "Lin")
        expect(w.warnings, warning)
        w:receive("I1:ab", "Lin")
        w:receive("F1:ab", "Lin")
        client.expectAudibleBanners(w, warning, "Lin's break was interrupted, back in the fight.")
        expect(w.printed)
    end
end)

local outOfMana = "PARTY Out of mana, need a drink."

local function watchedBreak(locked)
    local w = client.new({ announceOutOfMana = true, watchedSpell = "Lesser Heal" }, function(world)
        world.zone, world.mana = "party", client.secret
        client.setSpellBook(world, { { spellID = 2050, name = "Lesser Heal", cost = 30 } })
        world.spell = { true, false }
        world.api.C_Spell.IsSpellUsable = function(id)
            if id == 2050 then return unpack(world.spell) end
        end
    end)
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    expect(w.chat, hold)
    w.locked, w.aurasSecret = locked, true
    client.setCombat(w, true)
    expect(w.chat, hold, not locked and "PARTY " .. interrupted or nil)
    return w
end

local function manaError(w)
    w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA, "Not enough mana")
end

local function expectFightMarkers(w, start, id, mana)
    if not id then
        if not mana then return expect(w.markers, start) end
        return client.assert(#w.markers == 2 and w.markers[1] == start and w.markers[2]:match("^PARTY M1:%x+$"))
    end
    local interruptedMarker = "PARTY I1:" .. id
    client.assert(#w.markers == 3 and w.markers[1] == start)
    local first, second = w.markers[2], w.markers[3]
    if second == interruptedMarker then first, second = second, first end
    client.assert(first == interruptedMarker and second:match("^PARTY M1:%x+$"))
end

test("Interrupted and Out of Mana each post once in the same fight", function()
    local w = watchedBreak()
    local start = assert(w.markers[1])
    local id = assert(start:match("^PARTY D3:(%x+):0$"))
    w.spell = { false, true }
    manaError(w)
    expect(w.chat, hold, "PARTY " .. interrupted, outOfMana)
    expect(w.warnings, "Hold the pull, Mira is eating/drinking.", interruptedBanner, "Mira is out of mana.")
    expectFightMarkers(w, start, id, true)
    w:buffs()
    manaError(w)
    w.aurasSecret = false
    client.setCombat(w, false)
    fullUpdate(w)
    expect(w.chat, hold, "PARTY " .. interrupted, outOfMana)
    expectFightMarkers(w, start, id, true)
end)

for _, case in ipairs({
    { name = "a shortage without a mana error", spell = { false, true } },
    { name = "an affordable watched spell", spell = { true, false }, press = true },
    { name = "an unavailable spell without a shortage", spell = { false, false }, press = true },
}) do
    test("only Interrupted posts for " .. case.name, function()
        local w = watchedBreak()
        w.spell = case.spell
        if case.press then manaError(w) else w:power(client.secret) end
        w:advance(1)
        expect(w.chat, hold, "PARTY " .. interrupted)
        w.auras, w.aurasSecret = {}, false
        client.setCombat(w, false)
        fullUpdate(w)
        expect(w.chat, hold, "PARTY " .. interrupted)
    end)
end

for _, stillShort in ipairs({ true, false }) do
    local result = stillShort and "only Out of Mana in chat" or "nothing in chat"
    for _, timing in ipairs({ "at combat exit", "after combat" }) do
        test("a locked interruption and mana error send " .. result .. " when chat opens " .. timing, function()
            local w = watchedBreak(true)
            local start = assert(w.markers[1])
            assert(start:match("^PARTY D3:%x+:0$"))
            w.spell = { false, true }
            manaError(w)
            w:buffs()
            expect(w.chat, hold)
            expect(w.markers, start)
            w:advance(1)
            w.aurasSecret = false
            if timing == "after combat" then
                client.setCombat(w, false)
                expect(w.chat, hold)
            end
            if not stillShort then w.spell = { true, false } end
            if timing == "after combat" then
                unlock(w)
            else
                w.locked = false
                client.setCombat(w, false)
            end
            expect(w.chat, hold, stillShort and outOfMana or nil)
            expect(w.chatSentAt, 0, stillShort and w.now or nil)
            expectFightMarkers(w, start, nil, stillShort)
            unlock(w)
            fullUpdate(w)
            expect(w.chat, hold, stillShort and outOfMana or nil)
            expectFightMarkers(w, start, nil, stillShort)
            expect(w.printed, blockedNotice("Interrupted alert"),
                not stillShort and blockedNotice("Out of mana alert") or nil)
            client.assert(w.blockedCalls == 0)
        end)
    end
end

test("Any Spell skips a blocked group alert without a suitable spell and keeps the personal alert", function()
    local w = party({ announceOutOfMana = true, watchedSpell = "" })
    w.mana, w.locked = client.secret, true
    client.setCombat(w, true)
    manaError(w)
    client.setCombat(w, false)
    expect(w.chat)
    unlock(w)
    fullUpdate(w)
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings, "Mira is out of mana.")
    expect(w.printed, blockedNotice("Out of mana alert"))
    client.assert(w.blockedCalls == 0)
end)

test("Any Spell rearms on a drink or a new fight, never on elapsed time", function()
    local w = party({ announceOutOfMana = true, watchedSpell = "" })
    w.mana = client.secret
    manaError(w)
    expect(w.chat, outOfMana)
    w:advance(31)
    manaError(w)
    expect(w.chat, outOfMana)

    w:buffs(w:drink(81, w.now + 30))
    w:advance(2)
    w:buffs()
    manaError(w)
    expect(w.chat, outOfMana, hold, done, outOfMana)
    client.setCombat(w, true)
    manaError(w)
    manaError(w)
    expect(w.chat, outOfMana, hold, done, outOfMana, outOfMana)
end)

test("a drink named only in the added buffs rearms Out of Mana while its slot is hidden", function()
    for _, kind in ipairs({ "drink", "food" }) do
        local w = party({ announceOutOfMana = true, watchedSpell = "" })
        manaError(w)
        expect(w.chat, outOfMana)
        local meal = w[kind](w, 81, 30)
        w.auras, w.secretIndex = { meal }, 1
        w:event("UNIT_AURA", "player", { addedAuras = { meal } })
        w.auras, w.secretIndex = {}, nil
        fullUpdate(w)
        manaError(w)
        expect(w.chat, outOfMana, kind == "drink" and outOfMana or nil)
    end
end)

local function hiddenMeal(w, meal, ...)
    w.auras, w.secretIndex = { meal, ... }, 1
    w:event("UNIT_AURA", "player", { addedAuras = { meal } })
end

test("Out of Mana stays silent during a hidden drink and rearms when it ends", function()
    for _, before in ipairs({ "nothing", "visible drink" }) do
        for _, ending in ipairs({ "full scan", "exact removal" }) do
            local w = party({ announceOutOfMana = true, watchedSpell = "", meals = false, bannersEnabled = false })
            local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 998 }
            manaError(w)
            expect(w.chat, outOfMana)
            if before == "visible drink" then w:buffs(w:drink(80, 30)) end
            hiddenMeal(w, w:drink(81, 30), shield)
            manaError(w)
            w:event("UNIT_AURA", "player", { addedAuras = { shield } })
            manaError(w)
            expect(w.chat, outOfMana)
            if ending == "full scan" then
                w.secretIndex = nil
                w:buffs(shield)
            else
                -- Another hidden buff remains, so only the removal shows that the drink ended.
                w.auras = { client.secret, shield }
                w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81 } })
            end
            manaError(w)
            manaError(w)
            expect(w.chat, outOfMana, outOfMana)
        end
    end
end)

test("an expired drink in a hidden slot does not rearm Out of Mana", function()
    local w = party({ announceOutOfMana = true, watchedSpell = "" })
    w:advance(5)
    manaError(w)
    hiddenMeal(w, w:drink(81, 5))
    manaError(w)
    w.secretIndex = nil
    w:buffs()
    manaError(w)
    expect(w.chat, outOfMana)
end)

test("a fight after a hidden drink rearms Out of Mana once", function()
    local w = party({ announceOutOfMana = true, watchedSpell = "" })
    hiddenMeal(w, w:drink(81, 30))
    client.setCombat(w, true)
    manaError(w)
    expect(w.chat, outOfMana)
    w.auras, w.secretIndex = {}, nil
    client.setCombat(w, false)
    manaError(w)
    expect(w.chat, outOfMana)
end)

test("a visible drink rearms Out of Mana after a hidden drink ends", function()
    local w = party({ announceOutOfMana = true, watchedSpell = "" })
    manaError(w)
    hiddenMeal(w, w:drink(81, 30))
    w.secretIndex = nil
    w:buffs()
    manaError(w)
    expect(w.chat, outOfMana, outOfMana)
    w:buffs(w:drink(82, 30))
    w:nextFrame()
    w:buffs()
    manaError(w)
    expect(w.chat, outOfMana, outOfMana, hold, done, outOfMana)
end)

test("a hidden drink cancels a queued Out of Mana alert", function()
    for _, drinking in ipairs({ true, false }) do
        local w = client.new({ announceOutOfMana = true, watchedSpell = "Lesser Heal" }, function(world)
            world.zone, world.locked = "party", true
            client.setSpellBook(world, { { spellID = 2050, name = "Lesser Heal", cost = 30 } })
            world.api.C_Spell.IsSpellUsable = function() return false, true end
        end)
        client.setCombat(w, true)
        manaError(w)
        client.setCombat(w, false)
        if drinking then hiddenMeal(w, w:drink(81, 30)) end
        unlock(w)
        expect(w.chat, not drinking and outOfMana or nil)
        expect(w.printed, drinking and blockedNotice("Out of mana alert") or nil)
        client.assert(#w.markers == (drinking and 0 or 1))
        w.secretIndex = nil
        w:buffs()
        manaError(w)
        expect(w.chat, outOfMana)
        client.assert(#w.markers == 1 and w.markers[1]:match("^PARTY M1:%x+$"))
    end
end)

test("an expired hidden drink allows Out of Mana while another buff stays hidden", function()
    for _, expired in ipairs({ true, false }) do
        local w = party({ announceOutOfMana = true, watchedSpell = "" })
        local drink = w:drink(81, 5)
        manaError(w)
        hiddenMeal(w, drink, client.secret)
        if expired then
            w:advance(5)
            w.secretIndex = nil
        end
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
        manaError(w)
        manaError(w)
        expect(w.chat, outOfMana, expired and outOfMana or nil)
    end
end)

test("a reload during a hidden drink keeps Out of Mana quiet until the drink ends", function()
    for _, after in ipairs({ "ended", "still hidden", "fight", "after fight", "no drink" }) do
        local w = party({ announceOutOfMana = true, watchedSpell = "", meals = false, bannersEnabled = false })
        manaError(w)
        expect(w.chat, outOfMana)
        if after ~= "no drink" then hiddenMeal(w, w:drink(81, 30)) end
        w:event("PLAYER_LOGOUT")
        local hidden = after == "still hidden"
        w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            world.zone, world.reloading = "party", true
            world.combat = after == "fight" or after == "after fight"
            if hidden then world.auras, world.secretIndex = w.auras, 1 end
            if world.combat then world.auras = { client.secret } end
        end)
        if after == "after fight" then client.setCombat(w, false) end
        manaError(w)
        if hidden then
            expect(w.chat)
            w.secretIndex = nil
            w:buffs()
            manaError(w)
        end
        manaError(w)
        expect(w.chat, after ~= "no drink" and outOfMana or nil)
    end
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("MEAL-COMBAT a new " .. kind .. " aura after combat needs no empty scan", function()
        local w = party()
        w:buffs(w[kind](w, 81, 30))
        w:nextFrame()
        local first = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
        w.aurasSecret = true
        client.setCombat(w, true)
        w:buffs()
        client.setCombat(w, false)
        expect(w.chat, hold, "PARTY " .. interrupted)

        w.aurasSecret = false
        w:buffs(w[kind](w, 82, 45))
        fullUpdate(w)
        expect(w.chat, hold, "PARTY " .. interrupted, hold)
        local second = assert(w.markers[3]:match("^PARTY D3:(%x+):0$"))
        client.assert(first ~= second)
        w:nextFrame()
        w:buffs()
        w:advance(45)
        expect(w.chat, hold, "PARTY " .. interrupted, hold, done)
        expect(w.markers, w.markers[1], "PARTY I1:" .. first, w.markers[3], "PARTY F1:" .. second)
    end)

    test("MEAL-COMBAT the same " .. kind .. " aura starts another break only when renewed", function()
        for _, renewed in ipairs({ false, true }) do
            local w = party()
            local meal = w[kind](w, 81, 30)
            w:buffs(meal)
            w:advance(2)
            w.aurasSecret = true
            client.setCombat(w, true)
            w.aurasSecret = false
            client.setCombat(w, false)
            fullUpdate(w)
            expect(w.chat, hold, "PARTY " .. interrupted)
            if renewed then
                meal.expires = 32
                fullUpdate(w)
                expect(w.chat, hold, "PARTY " .. interrupted, hold)
            end
            w:advance(30)
            w:buffs()
            expect(w.chat, hold, "PARTY " .. interrupted, renewed and hold or nil, renewed and done or nil)
        end
    end)
end

test("MEAL-COMBAT a reload neither repeats Interrupted nor silences the next drink", function()
    local w = startedDrink(81, 30)
    w.aurasSecret = true
    client.setCombat(w, true)
    expect(w.chat, hold, "PARTY " .. interrupted)
    w = reloadRestricted(w, w.now)
    w.aurasSecret = false
    client.setCombat(w, false)
    fullUpdate(w)
    expect(w.chat)
    expect(w.markers)
    w:buffs(w:drink(82, 45))
    expect(w.chat, hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, hold, done)
end)

test("switching profiles retires an announced meal, including across reload", function()
    for _, reloads in ipairs({ false, true }) do
        local w = party()
        client.assert(w.addon.profiles.create(1, "Raid"))
        w:set("doneMessage", "Raid ready.")
        w:set("profileID", 1)
        w:buffs(w:drink(81, 30), w:food(82, 30))
        expect(w.chat, hold)
        w:set("profileID", 2)
        fullUpdate(w)
        expect(w.chat, hold)
        client.assert(#w.markers == 1)
        if reloads then
            w:event("PLAYER_LOGOUT")
            w = client.fromSave(client.copySave(w.api.HoldThePullDB), function(world)
                world.reloading, world.zone, world.auras = true, w.zone, w.auras
            end, nil, client.copySave(w.api.HoldThePullCharDB))
        end
        w:nextFrame()
        w:buffs(w:drink(81, 30))
        w:buffs()
        local expected = reloads and {} or { hold }
        expect(w.chat, unpack(expected))
        expect(w.printed)
        w:buffs(w:drink(83, 30))
        w:nextFrame()
        w:buffs()
        expected[#expected + 1] = hold
        expected[#expected + 1] = "PARTY Raid ready."
        expect(w.chat, unpack(expected))
    end
end)

test("profile replacement cancels blocked Holds and scheduled retry callbacks silently", function()
    for _, blocked in ipairs({ false, true }) do
        local w = party()
        local attempts = client.captureSends(w, { 3 })
        w.locked = blocked
        w:buffs(w:drink(81, 30))
        client.assert(#attempts == (blocked and 0 or 1))
        client.assert(w.addon.profiles.create(1, "Raid"))
        unlock(w)
        w:nextFrame()
        fullUpdate(w)
        w:buffs()
        w:advance(6)
        expect(w.chat, not blocked and hold or nil)
        expect(w.markers)
        expect(w.printed)
        client.assert(#attempts == (blocked and 0 or 1))
    end
end)

test("only Breaks and Banners Defaults retire a meal and its pending finish", function()
    for index = 1, 4 do
        local w = party()
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        w:defaults(w.option.pages[index])
        fullUpdate(w)
        w:buffs()
        expect(w.chat, hold, (index == 1 or index == 4) and done or nil)
    end
end)

test("a profile switch retires a suspended finish before logout", function()
    local w = party({ shareHold = false, shareDone = false })
    w:event("GROUP_JOINED", 1, "Home")
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    w.locked = client.secret
    w:buffs()
    w:buffs(w:drink(82, 30))
    client.assert(next(w.api.HoldThePullDB.resumeBreak.deferredFinishes))
    client.assert(w.addon.profiles.create(1, "Raid"))
    unlock(w)
    w:nextFrame()
    w:buffs()
    w:event("PLAYER_LOGOUT")
    local saved = w.api.HoldThePullDB.resumeBreak
    client.assert(not saved or not saved.deferredFinishes)
    expect(w.chat, hold)
    expect(w.printed)
end)

for _, first in ipairs({ "food", "drink" }) do
    local second = first == "food" and "drink" or "food"
    local function changeDuringMeal(switch, reset)
        local w = party()
        client.assert(w.addon.profiles.create(1, "Raid"))
        local original, companion = w[first](w, 81, 30), w[second](w, 82, 35)
        w:buffs(original)
        expect(w.chat, hold)
        w:advance(2)
        if reset then reset(w) end
        if switch then w:set("profileID", 1) end
        w:advance(3)
        w:buffs(original, companion)
        w:advance(25)
        w:buffs(companion)
        expect(w.chat, hold)
        w:advance(5)
        w:buffs()
        expect(w.chat, hold)
        client.assert(#w.markers == 1)

        w:buffs(w[first](w, 83, 65))
        expect(w.chat, hold, hold)
        w:nextFrame()
        w:buffs()
        expect(w.chat, hold, hold, done)
    end

    test("switching profiles during " .. first .. " keeps overlapping " .. second .. " in the same break", function()
        changeDuringMeal(true)
    end)
    for _, switch in ipairs({ true, false }) do
        local action = switch and "before a profile switch" or "without switching profiles"
        test("resetting " .. action .. " keeps the meal quiet with " .. first .. " first", function()
            changeDuringMeal(switch, function(w) client.assert(w.addon.profiles.reset(2)) end)
            changeDuringMeal(switch, function(w) w:defaults(w.option.pages[2]) end)
            changeDuringMeal(switch, function(w) w:defaults(w.option.pages[3]) end)
            changeDuringMeal(switch, function(w) w:defaults() end)
        end)
    end
end

test("resetting after a profile switch keeps an overlapping meal quiet", function()
    for _, tab in ipairs({ false, "breaks", "banners", "all" }) do
        local w = party()
        client.assert(w.addon.profiles.create(1, "Raid"))
        local food, drink = w:food(81, 30), w:drink(82, 35)
        w:buffs(food)
        expect(w.chat, hold)
        w:set("profileID", 1)
        client.assert(w.addon.profiles.reset(1, tab or nil))
        w:advance(5)
        w:buffs(food, drink)
        w:advance(25)
        w:buffs(drink)
        w:advance(5)
        w:buffs()
        expect(w.chat, hold)
    end
end)

for _, blocked in ipairs({ false, true }) do
    test("dying after a reload into a fight ends " .. (blocked and "a blocked" or "the") .. " break", function()
        for _, order in ipairs({ "dead regen alive", "dead alive regen", "regen dead alive" }) do
            for _, meal in ipairs({ "new", "same", "refreshed" }) do
                local w = party()
                w:event("GROUP_JOINED", 1, "Party-A")
                w.locked = blocked
                local drink = w:drink(81, 60)
                w:buffs(drink)
                w:nextFrame()
                expect(w.chat, not blocked and hold or nil)
                w.combat = true
                w = reloadRestricted(w, w.now)
                w:event("GROUP_JOINED", 1, "Party-A")
                for step in order:gmatch("%a+") do
                    if step == "regen" then client.setCombat(w, false) else w.dead = step == "dead" end
                    if step == "dead" then w:event("PLAYER_DEAD") end
                    fullUpdate(w)
                end
                w.aurasSecret = false
                w:buffs(meal == "same" and drink or w:drink(meal == "new" and 82 or 81, 90))
                w:nextFrame()
                w:buffs()
                if meal == "same" then expect(w.chat) else expect(w.chat, hold, done) end
                w:buffs(w:drink(83, 90))
                client.assert(w.chat[#w.chat] == hold)
            end
        end
    end)
end

test("MEAL-COMBAT a reload and profile switch after interruption still allow the next Hold", function()
    local w, drink = startedDrink(81, 30)
    client.setCombat(w, true)
    expect(w.chat, hold, "PARTY " .. interrupted)
    w = reloadRestricted(w, w.now)
    w.aurasSecret = false
    client.setCombat(w, false)
    client.assert(w.addon.profiles.create(1, "Raid"))
    local food = w:food(82, 35)
    w:buffs(drink, food)
    expect(w.chat)
    w:buffs(food)
    expect(w.chat, hold)
end)

test("standing up with hidden buffs during chat lockdown keeps Done local unless combat started first", function()
    for _, combatFirst in ipairs({ false, true }) do
        local w = startedDrink(81, 30)
        local start = assert(w.markers[1])
        local banner = combatFirst and interruptedBanner or doneBanner
        local notice = blockedNotice(combatFirst and "Interrupted alert" or "Done alert")
        w.locked, w.aurasSecret = true, true
        if combatFirst then client.setCombat(w, true) end
        w:event("PLAYER_STARTED_MOVING")
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.", banner)
        expect(w.printed, notice)

        unlock(w)
        if combatFirst then client.setCombat(w, false) end
        w.aurasSecret = false
        w:buffs()
        w:advance(31)
        expect(w.chat, hold)
        expect(w.markers, start)
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.", banner)
        expect(w.printed, notice)
        client.assert(w.blockedCalls == 0)
    end

    local w = startedDrink(81, 30)
    w.aurasSecret = true
    client.setCombat(w, true)
    w.locked = true
    w:event("PLAYER_STARTED_MOVING")
    unlock(w)
    expect(w.chat, hold, "PARTY " .. interrupted)
    expect(w.printed)
end)

test("dying while a blocked Hold waits clears its banner without a finish", function()
    local ownHold = "Hold the pull, Mira is eating/drinking."
    for _, order in ipairs({ "event", "buffs first", "combat first" }) do
        local w = party()
        w.locked = true
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        client.assert(not w.banners[1].hidden)
        if order == "combat first" then client.setCombat(w, true) end
        w.dead = true
        if order == "buffs first" then w:buffs() end
        client.assert(order == "event" or w.banners[1].hidden, order)
        w:event("PLAYER_DEAD")
        client.assert(w.banners[1].hidden, order)
        w:buffs()
        if order ~= "combat first" then client.setCombat(w, true) end
        client.setCombat(w, false)
        w.dead = false
        unlock(w)
        fullUpdate(w)
        client.expectAudibleBanners(w, ownHold, order == "combat first" and interruptedBanner or nil)
        expect(w.printed, blockedNotice("Hold the pull alert"))
        expect(w.chat)
        expect(w.markers)
    end
end)

test("reopening a signalEnd break clears stale endConfirmed when combat state blocks confirmation", function()
    for _, mode in ipairs({ "secret combat", "active combat" }) do
        for _, change in ipairs({ "new meal", "refreshed meal" }) do
            local w = startedDrink(81, 30)
            w.locked = client.secret
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)

            w.combat = mode == "secret combat" and client.secret or true
            w.auras = { change == "new meal" and w:drink(82, 60) or w:drink(81, 60) }
            unlock(w)
            expect(w.chat, hold)

            w.combat = false
            w:buffs()
            expect(w.chat, hold, done)
        end
    end

    -- Explicit combat interruption still finishes immediately and is not reopened.
    local w = startedDrink(81, 30)
    w.auras = { w:drink(82, 60) }
    client.setCombat(w, true)
    expect(w.chat, hold, "PARTY " .. interrupted)
end)

test("reopening a deferred break clears stale endConfirmed while preserving homeDone and interruption", function()
    for _, mode in ipairs({ "secret combat", "active combat" }) do
        local w = party()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        expect(w.chat, hold)

        w.locked = client.secret
        w:buffs()
        w:buffs(w:drink(82, 30))
        w:buffs()
        expect(w.chat, hold)

        w.auras = { w:drink(83, 60) }
        w.combat = mode == "secret combat" and client.secret or true
        unlock(w)
        expect(w.chat, hold)

        w.combat = false
        w:buffs()
        expect(w.chat, hold, done)
    end

    -- Explicit interruption on a deferred break still finishes immediately without reopening.
    local interruptedWorld = party()
    interruptedWorld:event("GROUP_JOINED", 1, "Party-A")
    interruptedWorld:buffs(interruptedWorld:drink(81, 30))
    interruptedWorld:nextFrame()
    interruptedWorld.locked = client.secret
    interruptedWorld:buffs()
    interruptedWorld:buffs(interruptedWorld:drink(82, 30))
    interruptedWorld.locked = false
    interruptedWorld.auras = { interruptedWorld:drink(83, 60) }
    client.setCombat(interruptedWorld, true)
    expect(interruptedWorld.chat, hold, "PARTY " .. interrupted)

    -- A deferred break whose home Done already went out still sends its separate instance finish.
    local homeDoneWorld = client.new(nil, function(world)
        local inGroup = world.api.IsInGroup
        world.api.IsInGroup = function(category) return category == 2 or inGroup(category) end
        world.homeNames = { "Lin", "Paz Other" }
        world.zone = "party"
    end)
    homeDoneWorld:event("GROUP_JOINED", 1, "Party-A")
    homeDoneWorld:buffs(homeDoneWorld:drink(81, 30))
    homeDoneWorld:nextFrame()
    local markerID = assert(homeDoneWorld.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
    homeDoneWorld.roster.party1 = { client.secret }
    homeDoneWorld:buffs()
    expect(homeDoneWorld.chat, hold, done)
    expect(homeDoneWorld.markers, "INSTANCE_CHAT D3:" .. markerID .. ":0")
    homeDoneWorld.roster.party1 = { "Lin" }
    homeDoneWorld.combat = client.secret
    homeDoneWorld:event("GROUP_ROSTER_UPDATE")
    expect(homeDoneWorld.markers, "INSTANCE_CHAT D3:" .. markerID .. ":0", "INSTANCE_CHAT F1:" .. markerID)
end)

test("delta meal durations preserve expiry, untimed liveness, unreadable state and scan decisions", function()
    -- A readable timed meal in a hidden slot updates owner.expiry instead of wiping it.
    local w = startedDrink(81, 10)
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 90 }
    local food = w:food(82, 20)
    w:advance(5)
    w.auras, w.secretIndex = { food, w:drink(81, 10) }, 1
    w:event("UNIT_AURA", "player", { isFullUpdate = false, addedAuras = { food } })
    w.auras = { shield }
    w:advance(14)
    expect(w.chat, hold)
    w:advance(2)
    expect(w.chat, hold, done)
    expect(w.chatSentAt, 0, 20)

    -- Untimed live meals record 0 without losing liveness, and unreadable durations stay nil without double reads.
    local direct = party()
    direct:advance(5)
    local untimed = direct:drink(81)
    direct.auras, direct.secretIndex = { untimed }, 1
    local _, _, _, _, _, obs = direct.addon.auras.scan(5, nil, { addedAuras = { untimed } })
    client.assert(obs.live == true and obs.expires and obs.expires[81] == 0
        and obs.mealIDs.drink and obs.mealIDs.drink[81] == true and obs.addedDrink == 81)

    direct.secretIndex = nil
    local _, _, _, _, _, scannedUntimed = direct.addon.auras.scan(5, nil, { addedAuras = { untimed } })
    client.assert(scannedUntimed.live == true and scannedUntimed.expires and scannedUntimed.expires[81] == 0
        and scannedUntimed.mealIDs.drink and scannedUntimed.mealIDs.drink[81] == true)

    local reads = 0
    local readDuration = direct.api.C_UnitAuras.GetAuraDuration
    direct.api.C_UnitAuras.GetAuraDuration = function()
        reads = reads + 1
        return client.secret
    end
    direct.auras, direct.secretIndex = { untimed }, 1
    local _, _, _, _, _, hiddenUnreadable = direct.addon.auras.scan(5, nil, { addedAuras = { untimed } })
    client.assert(reads == 1 and hiddenUnreadable.live == true
        and (not hiddenUnreadable.expires or hiddenUnreadable.expires[81] == nil)
        and hiddenUnreadable.mealIDs.drink and hiddenUnreadable.mealIDs.drink[81] == true)

    reads = 0
    direct.secretIndex = nil
    local _, _, _, _, _, scannedUnreadable = direct.addon.auras.scan(5, nil, { addedAuras = { untimed } })
    client.assert(reads == 1 and scannedUnreadable.live == true
        and (not scannedUnreadable.expires or scannedUnreadable.expires[81] == nil)
        and scannedUnreadable.mealIDs.drink and scannedUnreadable.mealIDs.drink[81] == true)
    direct.api.C_UnitAuras.GetAuraDuration = readDuration

    -- Aggregate liveness remains true when another active meal is present alongside a scanned expired drink.
    local liveFood = direct:food(82, 30)
    direct.auras = { direct:drink(81, 5), liveFood }
    local _, _, _, _, _, mixed = direct.addon.auras.scan(5, nil, { addedAuras = { liveFood } })
    client.assert(mixed.live == true and mixed.expired == true
        and mixed.expires[81] == 0 and mixed.expires[82] == 30
        and mixed.mealIDs.food and mixed.mealIDs.food[82] == true
        and not (mixed.mealIDs.drink and mixed.mealIDs.drink[81]))
end)

test("a throwing aura scan resets partial scan state and cannot authorize removing an active meal", function()
    local w = party()
    w:advance(5)
    local observedSpells = { [81] = 430, [82] = 430 }
    local getAura = w.api.C_UnitAuras.GetAuraDataByIndex
    w.auras = {
        { spellId = 17, name = "Power Word: Shield", auraInstanceID = 81 },
        w:drink(82, 5),
        w:food(83, 30),
        w:food(84, 30),
    }
    w.api.C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
        if index == 4 then error("slot 4 failure") end
        return getAura(unit, index, filter)
    end
    local seen, unclear, slots, expiredDrinks, occupiedIDs, obs = w.addon.auras.scan(5, observedSpells)
    client.assert(unclear == true and slots == nil and not next(seen))
    client.assert(not next(expiredDrinks) and not next(occupiedIDs))
    client.assert(observedSpells[81] == 430 and observedSpells[82] == 430)
    client.assert(obs.unrestricted == true and obs.complete == false and obs.reachedEnd == nil)
    client.assert(obs.live == nil and obs.expired == nil and obs.drink == nil and obs.food == nil
        and obs.expires == nil and not next(obs.ids) and not next(obs.mealIDs))

    local added = w:drink(85, 30)
    w.auras[5] = added
    local _, unclearDelta, _, expiredDelta, occupiedDelta, deltaObs =
        w.addon.auras.scan(5, observedSpells, { isFullUpdate = false, addedAuras = { added } })
    client.assert(unclearDelta == true and not next(expiredDelta) and not next(occupiedDelta))
    client.assert(observedSpells[81] == 430 and observedSpells[82] == 430)
    client.assert(deltaObs.unrestricted == true and deltaObs.drink == true and deltaObs.food == nil
        and deltaObs.live == true and deltaObs.ids[85] == 430 and deltaObs.ids[83] == nil
        and deltaObs.expires and deltaObs.expires[85] == 30 and deltaObs.addedDrink == 85)
    w.api.C_UnitAuras.GetAuraDataByIndex = getAura

    -- A failed scan with removedAuraInstanceIDs cannot finish an active break.
    local active = startedDrink(81, 30)
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 90 }
    local readActive = active.api.C_UnitAuras.GetAuraDataByIndex
    active.auras = { shield, active:food(82, 30) }
    active.api.C_UnitAuras.GetAuraDataByIndex = function(unit, index, filter)
        if index == 2 then error("scan threw before end") end
        return readActive(unit, index, filter)
    end
    active:event("UNIT_AURA", "player", { isFullUpdate = false, removedAuraInstanceIDs = { 81 } })
    expect(active.chat, hold)

    active.api.C_UnitAuras.GetAuraDataByIndex = readActive
    active:buffs()
    expect(active.chat, hold, done)
end)

test("personal Hold initializes and refreshes expiry for blocked and non-blocked deliveries while keeping safeguards",
function()
    local personalOnly = { breaksEnabled = false, shareHold = false, shareDone = false, shareInterrupted = false,
        ownDone = false, ownInterrupted = false }
    local shield = { spellId = 17, name = "Power Word: Shield", auraInstanceID = 99 }

    -- Non-blocked personal-only Hold initializes expiry, refreshes on extension, and clears at the deadline.
    local w = party(personalOnly)
    w:buffs(w:drink(81, 2))
    client.assert(not w.banners[1].hidden)
    w:advance(1)
    w:buffs(w:drink(81, 2), w:food(82, 4))
    w.auras, w.secretIndex = { shield, w:food(82, 4) }, 1
    w:advance(1.5)
    client.assert(not w.banners[1].hidden, "extended personal Hold cleared early")
    w.auras = { shield }
    w:advance(1.5)
    client.assert(w.banners[1].hidden, "personal Hold stayed visible past refreshed deadline")
    expect(w.warnings, "Hold the pull, Mira is eating/drinking.")

    -- Throttled retryOnly personal Hold initializes expiry and clears at the deadline even if the retry fails.
    local retryWorld = party({ breaksEnabled = false, shareHold = true, shareDone = false, shareInterrupted = false,
        ownDone = false, ownInterrupted = false })
    local retryAttempts = client.captureSends(retryWorld, {
        retryWorld.api.Enum.SendAddonMessageResult.AddonMessageThrottle,
        retryWorld.api.Enum.SendAddonMessageResult.GeneralError,
    })
    retryWorld:buffs(retryWorld:drink(81, 3))
    retryWorld:nextFrame()
    client.assert(#retryAttempts == 2 and retryAttempts[1] == retryAttempts[2])
    client.assert(not retryWorld.banners[1].hidden)
    retryWorld.auras, retryWorld.secretIndex = { shield }, 1
    retryWorld:advance(3)
    client.assert(retryWorld.banners[1].hidden, "retryOnly personal Hold stayed visible past deadline")

    -- Protected lookup at deadline keeps personal Hold alive without spinning timers, then finishes once readable.
    local protected = party()
    protected.locked = true
    protected:buffs(protected:drink(81, 2))
    protected:nextFrame()
    protected.auras, protected.secretIndex, protected.secretInstances[81] = { shield }, 1, true
    protected:advance(1.5)
    local after, scheduled = protected.api.C_Timer.After, 0
    protected.api.C_Timer.After = function(...)
        scheduled = scheduled + 1
        return after(...)
    end
    protected:advance(1)
    client.assert(not protected.banners[1].hidden and scheduled == 0)
    protected.secretInstances[81] = false
    protected:event("ADDON_RESTRICTION_STATE_CHANGED")
    client.assert(protected.banners[1].hidden)
    expect(protected.warnings, "Hold the pull, Mira is eating/drinking.", doneBanner)

    -- Hidden update prevents premature personal expiry at the old deadline and stops retrying after the proof window.
    local updated = party()
    updated.locked = true
    updated:buffs(updated:drink(81, 2))
    updated:nextFrame()
    updated.auras, updated.secretIndex = { shield }, 1
    updated:event("UNIT_AURA", "player", { isFullUpdate = false, updatedAuraInstanceIDs = { 81 } })
    local afterUpdate, retries = updated.api.C_Timer.After, 0
    updated.api.C_Timer.After = function(...)
        retries = retries + 1
        return afterUpdate(...)
    end
    updated:advance(2.5)
    client.assert(not updated.banners[1].hidden and retries > 0)
    updated:advance(10)
    client.assert(retries <= 12)
    expect(updated.warnings, "Hold the pull, Mira is eating/drinking.")
    updated.secretIndex = nil
    updated:buffs(shield)
    expect(updated.warnings, "Hold the pull, Mira is eating/drinking.", doneBanner)
end)

test("throttled Hold retries keep waitForChat across chat lockdown, including retryOnly deliveries", function()
    local retryOnlySettings = { breaksEnabled = false, ownHold = false, ownDone = false, ownInterrupted = false,
        shareHold = true, shareDone = false, shareInterrupted = false }

    -- retryOnly Hold throttled on frame 0, chat locked on frame 1 retry: commits and sends marker on unlock.
    local lockedRetry = party(retryOnlySettings)
    local throttle = lockedRetry.api.Enum.SendAddonMessageResult.AddonMessageThrottle
    local attempts = client.captureSends(lockedRetry, { throttle })
    lockedRetry:buffs(lockedRetry:drink(81, 30))
    client.assert(#attempts == 1 and #lockedRetry.markers == 0)
    lockedRetry.locked = true
    lockedRetry:nextFrame()
    client.assert(#lockedRetry.markers == 0 and lockedRetry.api.HoldThePullDB.resumeBreak ~= nil)
    unlock(lockedRetry)
    client.assert(#attempts == 2 and #lockedRetry.markers == 1)
    lockedRetry:nextFrame()
    lockedRetry:buffs()
    expect(lockedRetry.printed)

    -- retryOnly Hold throttled then locked on retry, meal ends before unlock: reports blocked and drops retry.
    local endedLocked = party(retryOnlySettings)
    client.captureSends(endedLocked, { throttle })
    endedLocked:buffs(endedLocked:drink(81, 30))
    endedLocked.locked = true
    endedLocked:nextFrame()
    endedLocked:nextFrame()
    endedLocked:buffs()
    expect(endedLocked.printed, blockedNotice("Hold the pull alert"))
    unlock(endedLocked)
    expect(endedLocked.markers)

    -- retryOnly Hold with a non-blocked failure on frame 1 still drops retry cleanly.
    local failedRetry = party(retryOnlySettings)
    local failedAttempts = client.captureSends(failedRetry,
        { throttle, failedRetry.api.Enum.SendAddonMessageResult.GeneralError })
    failedRetry:buffs(failedRetry:drink(81, 30))
    failedRetry:nextFrame()
    client.assert(#failedAttempts == 2 and failedAttempts[1] == failedAttempts[2])
    client.assert(failedRetry.api.HoldThePullDB.resumeBreak == nil)
    unlock(failedRetry)
    expect(failedRetry.markers)

    -- Standard Hold (text + banner) throttled on frame 0, locked on frame 1 retry: still retries marker on unlock.
    local standard = party()
    local stdAttempts = client.captureSends(standard, { throttle })
    standard:buffs(standard:drink(81, 30))
    expect(standard.chat, hold)
    client.assert(#stdAttempts == 1 and #standard.markers == 0)
    standard.locked = true
    standard:nextFrame()
    client.assert(#standard.markers == 0)
    unlock(standard)
    client.assert(#stdAttempts == 2 and #standard.markers == 1)
end)

test("instance GROUP_JOINED wakes a separate INSTANCE_CHAT finish without altering home delivery.away", function()
    local function overlapWorld(savedDB, reloading, keepDrink)
        local function setup(world)
            world.zone, world.mana = "party", 25
            world.reloading = reloading
            world.homeNames = { "Lin", "Paz Other" }
            if keepDrink then world.auras = { world:drink(81, 30) } end
            local inGroup = world.api.IsInGroup
            world.api.IsInGroup = function(category)
                if category == 2 then return true end
                return inGroup(category)
            end
        end
        if savedDB then return client.fromSave(client.copySave(savedDB), setup) end
        return client.new(nil, setup)
    end

    -- Matching INSTANCE GROUP_JOINED wakes finishSeparateBanner immediately with no other events.
    local w = overlapWorld()
    w.roster.party1 = { client.secret }
    w:event("GROUP_JOINED", 1, "Home-A")
    w:event("GROUP_JOINED", 2, "Inst-1")
    w:buffs(w:drink(81, 30))
    w:nextFrame()
    expect(w.chat, hold)
    client.assert(#w.markers == 1 and w.markers[1]:match("^INSTANCE_CHAT D3:"))
    w:event("PLAYER_LOGOUT")

    local reloaded = overlapWorld(w.api.HoldThePullDB, true, true)
    reloaded:buffs()
    expect(reloaded.chat, done)
    expect(reloaded.markers)
    reloaded:event("GROUP_JOINED", 2, "Inst-1")
    client.assert(#reloaded.markers == 1 and reloaded.markers[1]:match("^INSTANCE_CHAT F1:"))

    -- Different INSTANCE GROUP_JOINED retires the stale separate marker without corrupting home delivery.away.
    local otherInstance = overlapWorld(w.api.HoldThePullDB, true, true)
    otherInstance:event("GROUP_JOINED", 2, "Inst-2")
    otherInstance:buffs()
    expect(otherInstance.chat, done)
    expect(otherInstance.markers)
end)

test("a hidden buff replacing a drink delays Done until the scan is clear", function()
    local w = startedDrink(81)
    w.auras, w.secretIndex = { w:drink(82) }, 1
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 82 }, removedAuraInstanceIDs = { 81 } })
    w:nextFrame()
    expect(w.chat, hold)
    w.secretIndex = nil
    w:buffs()
    expect(w.chat, hold, done)
end)

report("Break finish scenarios", 318)
