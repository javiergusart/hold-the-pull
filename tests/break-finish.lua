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

test("moving after the Hold frame finishes even with the drink still visible", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
    fullUpdate(w)
    w:advance(3)
    w:power(30)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    expect(w.chat, hold, done)
end)

test("movement on the Hold frame is ignored and a later move can finish with unreadable mana", function()
    local w = immediate()
    w.mana = client.secret
    w:buffs(w:drink(81, 30))
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold)
    w:nextFrame()
    fullUpdate(w)
    expect(w.chat, hold)
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, hold, done)
end)

test("a refill on the Hold frame is checked against the next frame's reading", function()
    for _, staysFull in ipairs({ true, false }) do
        local w = immediate()
        w:buffs(w:drink(81, 30))
        w:power(100)
        expect(w.chat, hold)
        if not staysFull then w:power(40) end
        w:nextFrame()
        if not staysFull then
            expect(w.chat, hold)
            w:power(100)
        end
        expect(w.chat, hold, done)
    end
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("refilling " .. kind .. " while seated sends one Done", function()
        local w = immediate()
        w:buffs(w[kind](w, 81, 30))
        expect(w.chat, hold)
        w:nextFrame()
        local refill = kind == "drink" and w.power or w.heal
        refill(w, 90)
        expect(w.chat, hold)
        refill(w, 100)
        expect(w.chat, hold, done)
        -- The same buff is still visible when the resource falls below its start threshold again.
        refill(w, 25)
        fullUpdate(w)
        w:advance(3)
        refill(w, 100)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

for _, change in ipairs({ "same drink", "new instance", "new spell", "refreshed duration" }) do
    test("revealing a " .. change .. " after mana reached full", function()
        local w = immediate()
        local original = w:drink(81, 30)
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 82 }
        w:buffs(original, shield)
        expect(w.chat, hold)
        w:nextFrame()
        w.secretIndex = 2
        w:power(100)
        expect(w.chat, hold)

        local drink = w:drink(change == "new instance" and 83 or 81, change == "refreshed duration" and 60 or 30)
        if change == "new spell" then drink.spellId = 431 end
        w.secretIndex = 1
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
    test("an updated " .. kind .. " with no comparable expiry needs its own refill", function()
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
                w.secretIndex = 2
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
        w.secretIndex = 2
        w:power(100)
        expect(w.chat, hold)
        w.secretIndex = nil
        local readDuration = w.api.C_UnitAuras.GetAuraDuration
        w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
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

test("revealing an updated meal's expiry preserves a refill earned after the update", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, locked in ipairs({ false, true }) do
            for _, expiry in ipairs({ 30, 30.5, false }) do
                local w = immediate()
                local refill = kind == "drink" and w.power or w.heal
                local meal = w[kind](w, 81, 30)
                local shield = { name = "Shield", spellId = 17, auraInstanceID = 82 }
                w:buffs(meal, shield)
                w:advance(0.25)
                w.locked, w.secretIndex = locked, not locked and 2 or nil
                refill(w, 100)
                expect(w.chat, hold)
                w:advance(0.25)
                w.secretIndex = nil
                local readDuration = w.api.C_UnitAuras.GetAuraDuration
                w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
                meal.expires = expiry or nil
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
                w:advance(0.125)
                refill(w, 75)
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

test("a queued finish cannot use a timed meal's refill after it becomes untimed", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, finish in ipairs({ "movement", "refill" }) do
            local w = immediate()
            local refill = kind == "drink" and w.power or w.heal
            local meal = w[kind](w, 81, 30)
            w:buffs(meal)
            w:advance(0.25)
            w.locked = true
            if finish == "movement" then w:event("PLAYER_STARTED_MOVING") else refill(w, 100) end
            w:advance(0.25)
            meal.expires = nil
            w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
            w:advance(0.125)
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat, hold)
            refill(w, 75)
            expect(w.chat, hold)
            refill(w, 100)
            expect(w.chat, hold, done)
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

for _, kind in ipairs({ "drink", "food" }) do
    test("a fresh finish after a hidden " .. kind .. " update closes the original Hold", function()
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
                local readDuration = w.api.C_UnitAuras.GetAuraDuration
                w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
                meal.expires = 30.5
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 137 } })
                w:advance(0.125)
                w.secretIndex = nil
                refill(w, 74)
                w:advance(0.125)
                if signal == "movement" then w:event("PLAYER_STARTED_MOVING")
                elseif signal == "refill" then refill(w, 100) end
                expect(w.chat, hold)

                w:advance(0.125)
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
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

test("a queued Done compares a refresh with the most recent readable expiry", function()
    for _, lastExpiry in ipairs({ 20, 25 }) do
        local w = immediate()
        local drink = w:drink(137, 30)
        w:buffs(drink)
        w:nextFrame()
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        drink.expires = 20
        fullUpdate(w)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        drink.expires = lastExpiry
        fullUpdate(w)
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if lastExpiry == 25 then
            expect(w.chat, hold)
            w:event("PLAYER_STARTED_MOVING")
        end
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a mixed meal needs both resources to refill while seated", function()
    for _, manaFirst in ipairs({ true, false }) do
        local w = immediate()
        w:buffs(w:drink(81, 30), w:food(82, 30))
        expect(w.chat, hold)
        w:nextFrame()
        local first, last = w.power, w.heal
        if not manaFirst then first, last = last, first end
        first(w, 100)
        fullUpdate(w)
        expect(w.chat, hold)
        last(w, 100)
        expect(w.chat, hold, done)
        fullUpdate(w)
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
        w.secretIndex = 2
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

test("an incomplete aura scan cannot hide an unreadable resource change", function()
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
            refill(w, 75)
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

test("a mixed meal at full health and 75 percent mana finishes when mana really refills", function()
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

test("a biscuit can finish when one bar first reads full and the other genuinely refills", function()
    for _, hiddenBar in ipairs({ "health", "mana" }) do
        local w = immediate()
        local food, drink = w:food(81, 30), w:drink(82, 30)
        food.spellId, drink.spellId = 25695, 25696
        w[hiddenBar] = client.secret
        w:buffs(food, drink)
        w:nextFrame()
        local reveal, refill = w.heal, w.power
        if hiddenBar == "mana" then reveal, refill = w.power, w.heal end
        reveal(w, 100)
        expect(w.chat, hold)
        refill(w, 100)
        expect(w.chat, hold, done)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

test("revealing two full bars on a biscuit does not count as a refill", function()
    local w = immediate()
    w.health, w.mana = client.secret, client.secret
    w:buffs(w:food(81, 30), w:drink(82, 30))
    expect(w.chat, hold)
    w:nextFrame()
    w:power(100)
    w:heal(100)
    fullUpdate(w)
    expect(w.chat, hold)
    w:power(70)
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

test("an early removal on the Hold frame stays early when checked on the next frame", function()
    local w = immediate()
    w:buffs(w:drink(81, 0.06))
    w:advance(0.005)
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

for _, change in ipairs({ "combat", "settings" }) do
    test(change .. " preserves the natural grace deadline after a late expiry observation", function()
        for _, deferred in ipairs({ false, true }) do
            for _, restricted in ipairs({ false, true }) do
                local w = immediate()
                if deferred then
                    w:buffs(w:drink(81, 30))
                    w:advance(2)
                    w.locked = true
                    w:buffs()
                    w:power(75)
                end
                w:buffs(w:drink(82, 5))
                w.locked = false
                w:advance(5.125 - w.now)
                if change == "settings" then w:set("sound", false) else w:buffs() end
                expect(w.chat, hold)
                w:advance(0.25)
                if change == "combat" then
                    w.combat, w.aurasSecret, w.locked = true, restricted, restricted
                    w:event("PLAYER_REGEN_DISABLED")
                else
                    w:buffs()
                    w.locked = restricted
                end
                expect(w.chat, hold)
                w:advance(0.25)
                w.combat, w.aurasSecret, w.locked = false, false, false
                w:event(change == "combat" and "PLAYER_REGEN_ENABLED" or "ADDON_RESTRICTION_STATE_CHANGED")
                w:advance(23 / 64)
                expect(w.chat, hold)
                w:advance(1 / 64)
                expect(w.chat, hold, done)
                fullUpdate(w)
                expect(w.chat, hold, done)
            end
        end
    end)
end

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
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold, done)
        w:advance(2)
        expect(w.chat, hold, done)
    end
end)

test("a predicted deadline alone cannot finish a listed drink with unreadable duration", function()
    local w = immediate()
    w:buffs(w:drink(81, 5))
    w:nextFrame()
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
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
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
        expect(w.chat, hold, done)
        removed(w, last.auraInstanceID)
        expect(w.chat, hold, done)
    end
end)

test("movement and refill respect current spell and aura secrecy", function()
    for _, finish in ipairs({ "move", "refill" }) do
        for _, restriction in ipairs({ "spell", "auras" }) do
            local w = immediate()
            w:buffs(w:drink(81, 30))
            w:nextFrame()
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

test("a named Drink keeps its known spell when the next spell ID is unreadable", function()
    for _, source in ipairs({ "scan", "added" }) do
        for _, hidden in ipairs({ false, true }) do
            for _, finish in ipairs({ "remove", "full" }) do
                local w = immediate()
                w:buffs(w:drink(81, 30))
                expect(w.chat, hold)
                w:nextFrame()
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

test("a readable added Drink after an unreadable addition cancels the old Done", function()
    local unreadable = setmetatable({}, { __index = function() error("unreadable aura field") end })
    for _, scan in ipairs({ "partial", "throws" }) do
        for _, first in ipairs({ client.secret, { spellId = client.secret }, unreadable }) do
            local w = immediate()
            w:buffs(w:drink(81, 30))
            expect(w.chat, hold)
            w:nextFrame()
            w:power(client.secret)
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
        local w = immediate()
        w:buffs(w:drink(81, 30))
        expect(w.chat, hold)
        w:nextFrame()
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
            local w = immediate()
            w:buffs(w:drink(81, 30))
            expect(w.chat, hold)
            w:nextFrame()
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

test("a cached removal waits for current spell and aura restrictions", function()
    for _, restriction in ipairs({ "spell", "auras", "hidden update" }) do
        local w = immediate()
        w:buffs(w:drink(81, 30))
        expect(w.chat, hold)
        w:nextFrame()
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
        if restriction == "hidden update" then
            expect(w.chat, hold)
            w.secretIndex = nil
            fullUpdate(w)
        end
        expect(w.chat, hold, done)
    end
end)

test("an added name with no spell preserves a new spell read in the same scan", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    w:nextFrame()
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

test("a repeated removal keeps both confirmed spells subject to secrecy", function()
    local w = immediate()
    local first, second = w:drink(81, 30), w:drink(82, 30)
    second.spellId = 431
    w:buffs(first, second)
    expect(w.chat, hold)
    w:nextFrame()
    w:power(client.secret)
    w.auras, w.secretIndex = { { spellId = 17, name = "Shield", auraInstanceID = 83 } }, 1
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 81, 82 } })
    removed(w, 81)
    w.secretSpells[430] = true
    w:power(25)
    expect(w.chat, hold)
    w.secretSpells[430] = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, hold, done)
end)

test("a newly hidden aura slot invalidates an earlier drink removal", function()
    for _, keepFirstHidden in ipairs({ true, false }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 73 }
        w:buffs(w:drink(81, 30), shield)
        w:nextFrame()
        w:power(client.secret)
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

test("a duplicate removal after visibility loss preserves the spell secrecy check", function()
    for _, scenario in ipairs({ { 81 }, { 81, 82 }, { 82, 81 } }) do
        local w = immediate()
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 73 }
        local drink = w:drink(scenario[1], 30)
        drink.spellId = scenario[1] == 81 and 430 or 431
        if scenario[2] then
            local second = w:drink(scenario[2], 30)
            second.spellId = scenario[2] == 81 and 430 or 431
            w:buffs(drink, second, shield)
        else
            w:buffs(drink, shield)
        end
        expect(w.chat, hold)
        w:nextFrame()
        w:power(client.secret)
        w.auras, w.secretIndex = { shield }, 1
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = scenario })
        w.auras, w.secretIndex = { shield, w:drink(83, 30) }, 2
        fullUpdate(w)
        removed(w, scenario[1])
        w.secretSpells[drink.spellId] = true
        w:power(25)
        w.secretIndex = nil
        w:buffs(shield)
        expect(w.chat, hold)
        w.secretSpells[drink.spellId] = false
        fullUpdate(w)
        expect(w.chat, hold, done)
        fullUpdate(w)
        expect(w.chat, hold, done)
    end
end)

for _, signal in ipairs({ "movement", "refill" }) do
    test("a replacement before chat unlocks supersedes a pending " .. signal .. " Done", function()
        for _, replacement in ipairs({ false, true }) do
            local w = immediate()
            w:buffs(w:drink(81, 45))
            w:nextFrame()
            w.locked = true
            if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
            w.mana = 70
            w:buffs(w:drink(replacement and 82 or 81, 45))
            w:nextFrame()
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            if replacement then expect(w.chat, hold) else expect(w.chat, hold, done) end
            w:buffs()
            fullUpdate(w)
            expect(w.chat, hold, done)
        end
    end)
end

test("a movement or refill cannot reveal a newly restricted replacement spell", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        local w = immediate()
        w:buffs(w:drink(81, 45))
        w:nextFrame()
        local replacement = w:drink(82, 45)
        replacement.spellId = 431
        w.auras, w.secretSpells[431] = { replacement }, true
        if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
        expect(w.chat, hold)
        w.secretSpells[431] = false
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a shrinking maximum cannot complete the health part of a mixed refill", function()
    local w = immediate()
    w.health = 100
    w:buffs(w:drink(81, 45), w:food(82, 45))
    w:nextFrame()
    w.healthMax = 200
    w:heal(150)
    w.healthMax = 100
    w:heal(100)
    w:power(100)
    expect(w.chat, hold)
    w:heal(90)
    w:heal(100)
    expect(w.chat, hold, done)
end)

test("a known replacement spell stays protected when its aura instance ID is hidden", function()
    for _, reload in ipairs({ false, true }) do
        local w = immediate()
        w:buffs(w:drink(81, 45))
        w:nextFrame()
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

test("converting a party to a raid preserves the natural expiry deadline", function()
    local w = immediate()
    w:event("GROUP_JOINED", 1, "original")
    w:buffs(w:drink(81, 5))
    w:advance(5)
    w:buffs()
    w:advance(0.1)
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, hold)
    w:advance(0.89)
    expect(w.chat, hold)
    w:advance(0.02)
    expect(w.chat, hold, "RAID " .. client.done)
end)

test("a same-instance refresh cancels a blocked finish live and after reload", function()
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
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            if refreshed then
                if reload then expect(w.chat) else expect(w.chat, hold) end
            elseif reload then expect(w.chat, done)
            else expect(w.chat, hold, done) end
            w:buffs()
            if reload then expect(w.chat, done) else expect(w.chat, hold, done) end
        end
    end
end)

for _, signal in ipairs({ "movement", "refill" }) do
    test("an unannounced replacement finishes the original Hold on " .. signal, function()
        local w = immediate()
        w:event("GROUP_JOINED", 1, "original")
        w:buffs(w:drink(81, 60))
        w:advance(2)
        w.locked = true
        w:buffs()
        w:power(75)
        w:buffs(w:drink(82, 90))
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold)
        if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
        expect(w.chat, hold, done)
        fullUpdate(w)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

test("the original group's expiry grace survives reload after a replacement", function()
    local w = immediate()
    w:buffs(w:drink(81, 30))
    w:advance(2)
    w.locked = true
    w:buffs()
    w:power(75)
    w:buffs(w:drink(82, 5))
    w.locked = false
    w:advance(3)
    w:buffs()
    w:advance(0.1)
    expect(w.chat, hold)
    w:event("PLAYER_LOGOUT")
    local serverNow = w.serverNow
    w = client.new(w.api.HoldThePullDB, function(world)
        world.reloading, world.zone, world.serverNow = true, "party", serverNow
    end)
    expect(w.chat)
    w:advance(0.89)
    expect(w.chat)
    w:advance(0.02)
    expect(w.chat, done)
end)

test("a whole-second server clock preserves the fraction of expiry grace left on reload", function()
    local function serverClock(world)
        world.api.GetServerTime = function() return math.floor(1000000.5 + world.now) end
    end
    for _, replacement in ipairs({ false, true }) do
        for _, reloadAt in ipairs({ 5.25, 5.75 }) do
            local w = client.new({ chatTime = false, bannerCountdown = false }, serverClock)
            w:buffs(w:drink(81, replacement and 30 or 5))
            if replacement then
                w:advance(2)
                w.locked = true
                w:buffs()
                w:power(75)
                w:buffs(w:drink(82, 5))
                w.locked = false
            end
            w:advance(5 - w.now)
            w:buffs()
            w:advance(0.1)
            w.group = "RAID"
            w:event("GROUP_ROSTER_UPDATE")
            w:advance(reloadAt - w.now)
            expect(w.chat, hold)
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.now, world.reloading, world.group = reloadAt, true, "RAID"
                serverClock(world)
            end)
            expect(w.chat)
            w:advance(5.99 - w.now)
            expect(w.chat)
            w:advance(0.02)
            expect(w.chat, "RAID " .. client.done)
        end
    end
end)

local function wholeSecondClock(w)
    w.api.GetServerTime = function() return math.floor(w.serverNow + 0.5) end
end

for _, kind in ipairs({ "food", "drink" }) do
    test("turning off new " .. kind .. " alerts leaves both mixed-meal resources required", function()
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
    test("movement waits for the same meal after a restriction on " .. restriction, function()
        for _, reload in ipairs({ false, true }) do
            for _, change in ipairs({ "same", "new instance", "new spell", "renewal", "gone" }) do
                local w = immediate()
                local meal = w:drink(137, 30)
                w:buffs(meal)
                w:advance(0.25)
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
                if change == "new instance" then meal.auraInstanceID = 138 end
                if change == "new spell" then meal.spellId = 431 end
                if change == "renewal" then meal.expires = 30.5 end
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
        local w = immediate()
        local meal = w:drink(137, 30)
        w:buffs(meal)
        w:nextFrame()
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

test("a move finishes a hidden renewal only when it follows the last reported update", function()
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

test("combat and Hold-frame movement are ignored even if the meal slot is hidden", function()
    for _, combat in ipairs({ false, true }) do
        local w = immediate()
        w:buffs(w:drink(137, 30))
        w.secretIndex = 1
        if combat then
            w:nextFrame()
            w.combat = true
            w:event("PLAYER_REGEN_DISABLED")
        end
        w:event("PLAYER_STARTED_MOVING")
        w:nextFrame()
        w.secretIndex, w.combat = nil, false
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.chat, hold)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold, done)
    end
end)

test("a different restricted spell first seen on movement needs a fresh finish", function()
    local w = immediate()
    w:buffs(w:drink(137, 30))
    w:nextFrame()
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
        local w = immediate()
        w:buffs(w:drink(137, 30))
        w:nextFrame()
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
    local w = immediate()
    local drink = w:drink(137, 30)
    w:buffs(drink)
    w:nextFrame()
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

test("seeing the companion on movement leaves the hidden meal's renewal unresolved", function()
    for _, renewed in ipairs({ false, true }) do
        local w = immediate()
        local drink, food = w:drink(137, 30), w:food(138, 45)
        w:buffs(drink, food)
        w:nextFrame()
        w.secretIndex = 1
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, hold)
        w.secretIndex = nil
        if renewed then drink.expires = 31 end
        fullUpdate(w)
        if renewed then
            expect(w.chat, hold)
            w:event("PLAYER_STARTED_MOVING")
        end
        expect(w.chat, hold, done)
    end
end)

test("a biscuit refresh first readable on movement waits for the hidden companion", function()
    for _, hidden in ipairs({ "food", "drink" }) do
        for _, laterRefresh in ipairs({ false, "visible", "hidden" }) do
            local w = immediate()
            local food, drink = w:food(81, 30), w:drink(82, 30)
            food.spellId, drink.spellId = 25695, 25696
            w:buffs(food, drink)
            expect(w.chat, hold)
            w:nextFrame()
            local renewed, companion = drink, food
            if hidden == "drink" then renewed, companion = food, drink end
            w.secretIndex = hidden == "food" and 1 or 2
            local readDuration = w.api.C_UnitAuras.GetAuraDuration
            w.api.C_UnitAuras.GetAuraDuration = function(unit, id)
                if id == renewed.auraInstanceID then return client.secret end
                return readDuration(unit, id)
            end
            renewed.expires = 55
            w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { renewed.auraInstanceID } })
            w.api.C_UnitAuras.GetAuraDuration = readDuration
            w:event("PLAYER_STARTED_MOVING")
            expect(w.chat, hold)
            if laterRefresh then
                local aura = laterRefresh == "visible" and renewed or companion
                aura.expires = 65
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { aura.auraInstanceID } })
            end
            expect(w.chat, hold)
            w.secretIndex = nil
            fullUpdate(w)
            if laterRefresh then
                expect(w.chat, hold)
                w:event("PLAYER_STARTED_MOVING")
            end
            expect(w.chat, hold, done)
            fullUpdate(w)
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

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

test("a refresh of a known meal spell can retain movement through a companion spell restriction", function()
    local w = immediate()
    local drink, food = w:drink(81, 30), w:food(82, 30)
    w:buffs(drink, food)
    w:nextFrame()
    local readDuration = w.api.C_UnitAuras.GetAuraDuration
    w.api.C_UnitAuras.GetAuraDuration = function(unit, id)
        if id == drink.auraInstanceID then return client.secret end
        return readDuration(unit, id)
    end
    drink.expires = 55
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { drink.auraInstanceID } })
    w.api.C_UnitAuras.GetAuraDuration = readDuration
    w.secretSpells[food.spellId] = true
    w:event("PLAYER_STARTED_MOVING")
    fullUpdate(w)
    expect(w.chat, hold)
    w.secretSpells[food.spellId] = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, hold, done)
    fullUpdate(w)
    expect(w.chat, hold, done)
end)

test("a queued finish earned after a meal update survives its first readable expiry", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, reload in ipairs({ false, true }) do
            for _, updatedAgain in ipairs({ false, true }) do
                local w = immediate()
                local meal = w:drink(81, 30)
                w:buffs(meal)
                w:advance(0.25)
                w.locked = true
                w:power(100)
                local readDuration = w.api.C_UnitAuras.GetAuraDuration
                w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
                meal.expires = 45
                w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 81 } })
                w:power(75)
                if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
                expect(w.chat, hold)
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                        world.now, world.serverNow, world.reloading, world.locked = w.now, w.serverNow, true, true
                        world.auras, world.mana = { meal }, w.mana
                        readDuration = world.api.C_UnitAuras.GetAuraDuration
                        world.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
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

local function expectRemainingGrace(w, channel, ...)
    w:buffs(...)
    w:advance(1.25)
    expect(w.chat)
    w.secretIndex, w.aurasSecret = nil, false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat)
    w:advance(47 / 64)
    fullUpdate(w)
    expect(w.chat)
    w:advance(1 / 64)
    expect(w.chat, channel .. " " .. client.done)
    fullUpdate(w)
    expect(w.chat, channel .. " " .. client.done)
end

test("a restricted reload preserves the remaining grace for Drink or Food", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, reloadAt in ipairs({ false, 4, 0 }) do
            local w = client.new({ chatTime = false, bannerCountdown = false }, wholeSecondClock)
            w:buffs(w[kind](w, 81, 5))
            restrictAtFour(w)
            if reloadAt then w = reloadRestricted(w, reloadAt) else w.chat = {} end
            expectRemainingGrace(w, "PARTY")
        end
    end
end)

test("a hidden Shield before reload preserves the timing of a readable meal", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, reloadAt in ipairs({ false, 4, 0 }) do
            local w = client.new({ chatTime = false, bannerCountdown = false }, wholeSecondClock)
            local shield = { name = "Shield", spellId = 17, auraInstanceID = 82 }
            w:buffs(w[kind](w, 81, 5), shield)
            w:advance(3.75)
            w.secretIndex = 2
            fullUpdate(w)
            restrictAtFour(w)
            if reloadAt then w = reloadRestricted(w, reloadAt) else w.chat = {} end
            expectRemainingGrace(w, "PARTY", shield)
        end
    end
end)

test("reload preserves an unknown meal expiry after its duration becomes unreadable", function()
    for _, kind in ipairs({ "drink", "food" }) do
        for _, reload in ipairs({ false, true }) do
            local w = client.new({ chatTime = false, bannerCountdown = false }, wholeSecondClock)
            w:buffs(w[kind](w, 81, 5))
            w:advance(3.75)
            w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
            fullUpdate(w)
            restrictAtFour(w)
            if reload then w = reloadRestricted(w, 4) else w.chat = {} end
            w:buffs()
            w:advance(1.25)
            expect(w.chat)
            w.aurasSecret = false
            fullUpdate(w)
            expect(w.chat, done)
            w:advance(1)
            expect(w.chat, done)
        end
    end
end)

test("a restricted reload preserves the original party's grace after a replacement", function()
    local w = client.new({ chatTime = false, bannerCountdown = false }, wholeSecondClock)
    w:buffs(w:drink(81, 30))
    w:advance(2)
    w.locked = true
    w:buffs()
    w:power(75)
    w:buffs(w:drink(82, 5))
    w.locked = false
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    restrictAtFour(w)
    expectRemainingGrace(reloadRestricted(w, 0), "RAID")
end)

test("an original party and a deferred party use the same duration from a partial scan", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, deferred in ipairs({ false, true }) do
            for _, reloadAt in ipairs({ false, 4, 0 }) do
                for _, duration in ipairs({ "unreadable", "extended", "readable again" }) do
                    local w = client.new({ chatTime = false, bannerCountdown = false, foods = not deferred },
                        wholeSecondClock)
                    local shield = { spellId = 17, name = "Shield", auraInstanceID = 83 }
                    local meal = w[kind](w, 82, 5)
                    if deferred then
                        w:buffs(w:drink(81, 30))
                        w:advance(2)
                        w.locked = true
                        w:buffs()
                        w:power(75)
                    end
                    w:buffs(meal, shield)
                    w.locked = false
                    w:advance(3.75 - w.now)
                    local readDuration = w.api.C_UnitAuras.GetAuraDuration
                    w.secretIndex = 2
                    if duration == "extended" then meal.expires = 9
                    else w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end end
                    fullUpdate(w)
                    if duration == "readable again" then
                        w.api.C_UnitAuras.GetAuraDuration = readDuration
                        fullUpdate(w)
                    end
                    restrictAtFour(w)
                    if reloadAt then w = reloadRestricted(w, reloadAt) else w.chat = {} end
                    if duration == "readable again" then
                        expectRemainingGrace(w, "PARTY", shield)
                    else
                        w:buffs(shield)
                        w:advance(1.25)
                        expect(w.chat)
                        w.aurasSecret, w.secretIndex = false, nil
                        fullUpdate(w)
                        expect(w.chat, done)
                        w:advance(1)
                        fullUpdate(w)
                        expect(w.chat, done)
                    end
                end
            end
        end
    end
end)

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

test("a second restricted reload remembers an expiry at or before the new clock's origin", function()
    for _, elapsed in ipairs({ 1, 2 }) do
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
        w:advance(1)
        expect(w.chat, done)
    end
end)

test("a queued finish waits for a readable duration before accepting the same aura again", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, renew in ipairs({ false, true }) do
            for _, reload in ipairs({ false, true }) do
                local w = immediate()
                w:buffs(w:drink(81, 30))
                w:advance(2)
                w.locked = true
                if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
                expect(w.chat, hold)
                local expires = renew and 60 or 30
                local readDuration = w.api.C_UnitAuras.GetAuraDuration
                w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
                w:buffs(w:drink(81, expires))
                if reload then
                    w:event("PLAYER_LOGOUT")
                    w = client.new(w.api.HoldThePullDB, function(world)
                        world.reloading, world.now, world.serverNow, world.locked = true, w.now, w.serverNow, true
                        world.mana, world.auras = w.mana, { world:drink(81, expires) }
                        readDuration = world.api.C_UnitAuras.GetAuraDuration
                        world.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
                    end)
                end
                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                if reload then expect(w.chat) else expect(w.chat, hold) end
                w.api.C_UnitAuras.GetAuraDuration = readDuration
                fullUpdate(w)
                if renew then
                    if reload then expect(w.chat) else expect(w.chat, hold) end
                elseif reload then expect(w.chat, done)
                else expect(w.chat, hold, done) end
                w:buffs()
                if reload then expect(w.chat, done) else expect(w.chat, hold, done) end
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
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold)
        if ending == "movement" then w:event("PLAYER_STARTED_MOVING") else w:buffs() end
        expect(w.chat, hold, done)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a hidden companion in a mixed break must be accounted for before sending a queued finish", function()
    for _, renewal in ipairs({ false, true }) do
        local w = immediate()
        local drink = w:drink(81, 30)
        w:buffs(drink, w:food(82, 30))
        w:advance(2)
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        w.secretIndex = 2
        w:buffs(drink, w:food(82, renewal and 60 or 30))
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        if renewal then expect(w.chat, hold) else expect(w.chat, hold, done) end
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a queued finish waits for the identity of a newly hidden addition", function()
    for _, kind in ipairs({ "drink", "food", "shield" }) do
        for _, removeOriginal in ipairs({ false, true }) do
            local w = immediate()
            local original = w:drink(81, 30)
            w:buffs(original)
            w:advance(2)
            w.locked = true
            w:event("PLAYER_STARTED_MOVING")
            local added = kind == "shield" and { name = "Shield", spellId = 17, auraInstanceID = 82 }
                or w[kind](w, 82, 60)
            w.auras, w.secretIndex = { original, added }, 2
            w:event("UNIT_AURA", "player", { addedAuras = { client.secret } })
            if removeOriginal then
                w.auras, w.secretIndex = { added }, 1
                removed(w, 81)
            end
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat, hold)
            w.secretIndex = nil
            fullUpdate(w)
            if kind == "shield" then expect(w.chat, hold, done) else expect(w.chat, hold) end
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("a queued finish compares the last readable expiry when duration is hidden at the signal", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, after in ipairs({ 45, 60 }) do
            local w = immediate()
            w:buffs(w:drink(81, 30))
            w:advance(2)
            w:buffs(w:drink(81, 45))
            w.locked = true
            local readDuration = w.api.C_UnitAuras.GetAuraDuration
            w.api.C_UnitAuras.GetAuraDuration = function() return client.secret end
            if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
            w:buffs(w:drink(81, after))
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat, hold)
            w.api.C_UnitAuras.GetAuraDuration = readDuration
            fullUpdate(w)
            if after == 45 then expect(w.chat, hold, done) else expect(w.chat, hold) end
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("adding Food retains a continuing Drink's expiry for the next finish", function()
    for _, signal in ipairs({ "none", "movement", "refill" }) do
        for _, expiry in ipairs({ 30, 60 }) do
            local w = immediate()
            w.health = 100
            w:buffs(w:drink(81, 30))
            w:advance(2)
            w.locked = true
            w:event("PLAYER_STARTED_MOVING")
            local readDuration = w.api.C_UnitAuras.GetAuraDuration
            w.api.C_UnitAuras.GetAuraDuration = function(unit, id)
                if id == 81 then return client.secret end
                return readDuration(unit, id)
            end
            w:buffs(w:drink(81, expiry), w:food(82, 45))
            if signal == "movement" then w:event("PLAYER_STARTED_MOVING")
            elseif signal == "refill" then w:power(100) end
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat, hold)
            w.api.C_UnitAuras.GetAuraDuration = readDuration
            fullUpdate(w)
            if signal ~= "none" and expiry == 30 then expect(w.chat, hold, done)
            else expect(w.chat, hold) end
            w:buffs()
            expect(w.chat, hold, done)
        end
    end
end)

test("a hidden companion first seen on reload can outlast the original drink", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        for _, kind in ipairs({ "food", "drink", "shield", "unknown name" }) do
            local w = immediate()
            w:buffs(w:drink(81, 30))
            w:advance(2)
            w.locked = true
            if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
            expect(w.chat, hold)
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.reloading, world.locked, world.secretIndex = true, true, 2
                world.now, world.serverNow, world.mana = w.now, w.serverNow, w.mana
                local added
                if kind == "unknown name" then
                    added = { spellId = 90001, auraInstanceID = 82, expires = 60 }
                    world.secretIndex = nil
                elseif kind == "shield" then added = { name = "Shield", spellId = 17, auraInstanceID = 82 }
                else added = world[kind](world, 82, 60) end
                world.auras = { world:drink(81, 30), added }
            end)
            w.auras, w.secretIndex = { w.auras[2] }, 1
            removed(w, 81)
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.chat)
            w.secretIndex = nil
            if kind == "unknown name" then w.auras[1].name = "Drink" end
            fullUpdate(w)
            if kind == "shield" then expect(w.chat, done) else expect(w.chat) end
            w:buffs()
            fullUpdate(w)
            expect(w.chat, done)
        end
    end
end)

test("removing a visible drink leaves a newly hidden companion unresolved", function()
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
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold)
        w.secretIndex = nil
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

test("a Drink cannot inherit an expiry from before another buff used its ID", function()
    for _, signal in ipairs({ "movement", "refill" }) do
        local w = immediate()
        w.health = 100
        w:buffs(w:drink(81, 45))
        w:advance(2)
        w.locked = true
        w:event("PLAYER_STARTED_MOVING")
        local food = w:food(82, 50)
        local stamina = { spellId = 1243, name = "Fortitude", auraInstanceID = 81 }
        local shield = { spellId = 17, name = "Shield", auraInstanceID = 83 }
        w.secretIndex = 3
        w:buffs(stamina, food, shield)
        w.secretIndex = nil
        local readDuration = w.api.C_UnitAuras.GetAuraDuration
        w.api.C_UnitAuras.GetAuraDuration = function(unit, id)
            if id == 81 then return client.secret end
            return readDuration(unit, id)
        end
        w:buffs(w:drink(81, 25), food, shield)
        if signal == "movement" then w:event("PLAYER_STARTED_MOVING") else w:power(100) end
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, hold)
        w.api.C_UnitAuras.GetAuraDuration = readDuration
        fullUpdate(w)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
    end
end)

local interrupted = "Break interrupted, back in the fight."

for _, kind in ipairs({ "drink", "food" }) do
    test("combat preserves a live " .. kind .. " through a full resource reading", function()
        local w = immediate()
        local refill = kind == "drink" and w.power or w.heal
        w:buffs(w[kind](w, 81, 30))
        w:nextFrame()

        client.setCombat(w, true)
        expect(w.chat, hold)
        w:event("PLAYER_STARTED_MOVING")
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
    test("combat break loss by " .. evidence, function()
        local w = immediate()
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        client.setCombat(w, true)
        expect(w.chat, hold)

        if evidence == "readable scan" then
            w:buffs()
        elseif evidence == "tracked removal" then
            w.auras = { { spellId = 17, name = "Shield", auraInstanceID = 82 } }
            w.secretIndex, w.mana = 1, client.secret
            removed(w, 81)
        else
            w.aurasSecret = true
            w:buffs()
            expect(w.chat, hold)
            w.aurasSecret = false
            if evidence == "after a secret scan" then fullUpdate(w) end
        end

        local finish = evidence == "first seen after combat" and done or "PARTY " .. interrupted
        if evidence == "first seen after combat" then expect(w.chat, hold) else expect(w.chat, hold, finish) end
        client.setCombat(w, false)
        fullUpdate(w)
        expect(w.chat, hold, finish)
    end)
end

test("losing one meal aura in combat leaves the companion break active", function()
    local w = immediate()
    local food = w:food(82, 30)
    w:buffs(w:drink(81, 30), food)
    w:nextFrame()
    client.setCombat(w, true)
    w:buffs(food)
    expect(w.chat, hold)
    client.setCombat(w, false)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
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
        if inCombat then client.setCombat(w, true) end
        w:buffs()
        expect(w.chat, hold, "PARTY " .. message)
    end)
end

for _, route in ipairs({ "RAID", "INSTANCE_CHAT" }) do
    test("combat break loss uses the allowed " .. route .. " chat route", function()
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
        local warning = "Hold the pull. Mira is eating/drinking."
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

for _, chatLocked in ipairs({ false, true }) do
    local restricted = chatLocked and "chat and the silent clear" or "the silent clear"
    test("combat break loss sends chat once when " .. restricted .. " must wait through reload", function()
        local w = immediate()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 30))
        local start, id = w.markers[1]:match("^PARTY (D3:(%x+):0)$")
        assert(start)
        w:advance(2)
        w.locked, w.addonRestricted = chatLocked, true
        client.setCombat(w, true)
        w:buffs()
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if chatLocked then
            expect(w.chat, hold)
        else
            expect(w.chat, hold, "PARTY " .. interrupted)
            expect(w.chatTimes, 0, 2)
        end
        expect(w.markers, "PARTY " .. start)
        assert(w.blockedCalls == 0)
        w:event("PLAYER_LOGOUT")

        local reloaded = client.new(client.copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.addonRestricted, world.combat = true, true, true
            world.locked, world.zone = chatLocked, "party"
            world.now, world.serverNow = w.now + 0.5, w.serverNow + 0.5
        end, function(world, loaded)
            loaded()
            world:event("PLAYER_LOGIN")
            world:event("GROUP_JOINED", 1, "Party-A")
            world:event("GROUP_ROSTER_UPDATE")
            world:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        expect(reloaded.chat)
        expect(reloaded.markers)
        reloaded:advance(1.25)
        expect(reloaded.chat)
        reloaded.locked, reloaded.addonRestricted = false, false
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(reloaded.markers, "PARTY I1:" .. id)
        if chatLocked then
            expect(reloaded.chat, "PARTY " .. interrupted)
            expect(reloaded.chatTimes, 3.75)
        else
            expect(reloaded.chat)
        end
        client.setCombat(reloaded, false)
        reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(reloaded.markers, "PARTY I1:" .. id)
        if chatLocked then expect(reloaded.chat, "PARTY " .. interrupted) else expect(reloaded.chat) end
        assert(reloaded.blockedCalls == 0)
    end)
end

test("combat break loss never announces to a replacement group", function()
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

for _, reading in ipairs({ "gone", "present", "unreadable" }) do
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
            world.combat, world.reloading, world.zone = true, true, "party"
            world.now, world.serverNow = w.now, w.serverNow
            world.aurasSecret = reading == "unreadable"
            if reading == "present" then world.auras = { world:drink(81, 30) } end
        end, function(world, loaded)
            loaded()
            world:event("PLAYER_LOGIN")
            world:event("GROUP_JOINED", 1, "Party-A")
            world:event("GROUP_ROSTER_UPDATE")
            world:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        if reading ~= "gone" then expect(reloaded.chat) end
        reloaded.aurasSecret = false
        client.setCombat(reloaded, false)
        if reading == "present" then
            expect(reloaded.chat)
            reloaded:buffs()
        end
        reloaded:advance(2)
        fullUpdate(reloaded)
        expect(reloaded.chat, reading == "gone" and "PARTY " .. interrupted or done)
        if reading == "gone" then expect(reloaded.markers, "PARTY I1:" .. id) end
    end)
end

for _, case in ipairs({
    { name = "early loss", ends = 2, eventAt = 2, chatAt = 2 },
    { name = "natural loss", ends = 5, eventAt = 5, chatAt = 6 },
    { name = "late aura event", ends = 5, eventAt = 5.25, chatAt = 6 },
    { name = "timer before aura event at grace deadline", ends = 5, eventAt = 6, chatAt = 6 },
    { name = "aura event before timer at grace deadline", ends = 5, eventAt = 6, chatAt = 6, deferTimer = true },
    { name = "aura event after grace deadline", ends = 5, eventAt = 6.5, chatAt = 6 },
    { name = "listed but expired aura", ends = 6.5, eventAt = 6.5, chatAt = 6.5 },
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
            expect(w.chat, hold)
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
        if case.deferTimer then assert(wake) wake() end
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

for _, case in ipairs({ "same event", "next frame", "after chat unlock" }) do
    test("Interrupted chat latency " .. case, function()
        local w = immediate()
        w:buffs(w:drink(81, 30))
        if case ~= "next frame" then w:advance(2) end
        client.setCombat(w, true)
        w.locked = case == "after chat unlock"
        local endedAt = w.now
        w:buffs()
        local chatAt = endedAt
        if case == "next frame" then
            expect(w.chat, hold)
            w:nextFrame()
            chatAt = endedAt + 1 / 60
        elseif case == "after chat unlock" then
            w:advance(1.5)
            expect(w.chat, hold)
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            chatAt = endedAt + 1.5
        end
        expect(w.chat, hold, "PARTY " .. interrupted)
        expect(w.chatTimes, 0, chatAt)
        client.setCombat(w, false)
        w:advance(3)
        fullUpdate(w)
        expect(w.chat, hold, "PARTY " .. interrupted)
        assert(#w.markers == 2 and w.blockedCalls == 0)
    end)
end

for _, natural in ipairs({ false, true }) do
    local ending = natural and "natural expiry" or "early aura loss"
    test("native-only Done arrives within one second of " .. ending, function()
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
    end)
end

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
    for _, mixed in ipairs({ false, true }) do
        local w = party()
        local food = w:food(81, 30)
        if mixed then w:buffs(food, w:drink(82, 30)) else w:buffs(food) end
        expect(w.chat)
        w:advance(0.25)
        if mixed then w.mana = 100 end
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
        if change == "renewal" then food.expires = 45 end
        if change == "replacement" then w.auras = { w:food(82, 45) } end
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

test("SEATED a full Food bar and an unobserved renewal cannot use a prior refill", function()
    for _, change in ipairs({ "starts full", "duration", "instance", "unreadable resource" }) do
        local w = immediate()
        if change == "starts full" then w.health = 100 end
        local food = w:food(81, 30)
        w:buffs(food)
        w:advance(0.125)
        if change == "duration" then food.expires = 45 end
        if change == "instance" then w.auras = { w:food(82, 45) } end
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

report("Break finish scenarios", 158)
