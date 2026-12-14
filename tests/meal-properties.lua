local client = dofile("tests/client.lua")
local generate = dofile("tests/generator.lua")
local test, report = client.suite(arg and arg[1])
local expect, secret = client.expect, client.secret
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local seed = os.getenv("HTP_TEST_SEED") or 1729
local nextSeed = generate(seed)

local function property(id, count, run)
    for i = 1, count do
        local caseSeed = nextSeed(2147483646)
        test(("%s case %d (seed %s, case seed %d)"):format(id, i, seed, caseSeed), function()
            run(i, generate(caseSeed))
        end)
    end
end

local function update(w)
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
end

local function move(w)
    w:event("PLAYER_STARTED_MOVING")
end

local function recordChat(w, chatSentAt)
    local send = w.api.C_ChatInfo.SendChatMessage
    w.api.C_ChatInfo.SendChatMessage = function(...)
        chatSentAt[#chatSentAt + 1] = w.serverNow
        return send(...)
    end
end

-- Forever SpellEffect records show each parent triggering both children (Effect 64).
-- Each child applies an aura to the caster (Effect 6, ImplicitTarget_0 1). SpellName supplies deDE names.
local biscuits = {
    {
        -- Alterac Manna Biscuit (23692)
        -- https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=23692
        -- Food (aura 84)
        -- https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=26260
        -- https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=26260&locale=deDE
        food = { spellId = 26260, name = "Essen" },
        -- Drink (aura 85)
        -- https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=26261
        -- https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=26261&locale=deDE
        drink = { spellId = 26261, name = "Trinken" },
    },
    {
        -- Enriched Manna Biscuit (1226814)
        -- https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=1226814
        -- Food (aura 84)
        -- https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=25695
        -- https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=25695&locale=deDE
        food = { spellId = 25695, name = "Nahrungsmittel" },
        -- Drink (aura 85)
        -- https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=25696
        -- https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=25696&locale=deDE
        drink = { spellId = 25696, name = "Trinken" },
    },
}

local spells = {
    food = { 433, 434, 435, 18233, 1127, 1129, 1131, 2639, 5004, 5007, 6410, 7737, 10256, 24005,
        24707, 24869, 25660, 29008, 29073, 470362, 470369, 1225769, 1225771, 1225772 },
    drink = { 430, 431, 432, 1133, 1135, 1137, 22734, 24355, 26475, 29007, 1226814, 23692, 25990, 468767, 1330734 },
}

for _, kind in ipairs({ "food", "drink" }) do
    local ids = spells[kind]
    for _, biscuit in ipairs(biscuits) do ids[#ids + 1] = biscuit[kind].spellId end
    property("MEAL-ID " .. kind, #ids + #biscuits + 1, function(i, draw)
        local w = client.new()
        local aura = w[kind](w, draw(100000), 15 + draw(60))
        local biscuit = biscuits[i - #ids]
        if biscuit then
            aura.spellId, aura.name = biscuit[kind].spellId, biscuit[kind].name
        elseif ids[i] then
            aura.spellId, aura.name = ids[i], "Fixture aura"
        else
            aura.spellId = 2000000 + draw(1000) -- Keep the English Food or Drink name for fallback.
        end
        w:set(kind .. "s", false)
        w:buffs(aura)
        expect(w.chat)
        expect(w.markers)
        w:set(kind .. "s", true)
        w:buffs(aura)
        expect(w.chat, hold)
        local target, other = w.heal, w.power
        if kind == "drink" then target, other = other, target end
        w:nextFrame()
        other(w, 100)
        target(w, 60 + draw(39))
        expect(w.chat, hold)
        target(w, 100)
        if kind == "food" then expect(w.chat, hold, done) else expect(w.chat, hold) end
        target(w, draw(50))
        update(w)
        w:advance(3)
        target(w, 100)
        if kind == "drink" then expect(w.chat, hold) end
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

test("MEAL-NAME unrelated auras stay quiet with localized meal names", function()
    local w = client.new()
    for i, name in ipairs({ "Essen", "Nahrungsmittel", "Trinken" }) do
        w:buffs({ spellId = 2000000 + i, name = name, auraInstanceID = i, expires = 30 })
        expect(w.chat)
        expect(w.markers)
    end
end)

for _, first in ipairs({ "food", "drink" }) do
    test("a biscuit still announces when " .. first .. " alerts are off and other buffs drop", function()
        local w = client.new()
        w:set(first .. "s", false)
        w:buffs({ spellId = 1243, name = "Fortitude", auraInstanceID = 1 },
            { spellId = 17, name = "Shield", auraInstanceID = 2 })
        expect(w.chat)
        local biscuit = biscuits[1]
        local other = first == "food" and "drink" or "food"
        w:buffs({ spellId = biscuit[first].spellId, name = biscuit[first].name, auraInstanceID = 3 },
            { spellId = biscuit[other].spellId, name = biscuit[other].name, auraInstanceID = 4 })
        expect(w.chat, hold)
        w:nextFrame()
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

local function checkRefill(i, draw, localized)
    local w = client.new()
    local id, expires = draw(100000), 10 + draw(60)
    local food, drink = w:food(id, expires), w:drink(id + 1, expires)
    local biscuit = biscuits[localized and math.floor((i - 1) / 12) % #biscuits + 1 or 2]
    food.spellId, drink.spellId = biscuit.food.spellId, biscuit.drink.spellId
    if localized then food.name, drink.name = biscuit.food.name, biscuit.drink.name end
    local first, last = w.heal, w.power
    local firstBar, lastBar = "health", "mana"
    if i % 2 == 0 then first, last, firstBar, lastBar = last, first, lastBar, firstBar end
    local initial = { draw(45), 100, secret }
    w[firstBar] = initial[math.floor((i - 1) / 2) % 3 + 1]
    w[lastBar] = math.floor((i - 1) / 6) % 2 == 1 and secret or draw(45)
    if i % 4 == 0 then w:buffs(food) end
    if i % 4 == 1 then w:buffs(drink) end
    w:buffs(food, drink)
    expect(w.chat, hold)
    w:nextFrame()
    if i > 24 then w:set(firstBar == "health" and "foods" or "drinks", false) end
    first(w, 100)
    update(w)
    expect(w.chat, hold)
    last(w, 100)
    update(w)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end

property("MEAL-REFILL", 48, function(i, draw)
    checkRefill(i, draw, true)
end)

property("MEAL-REFILL English Enriched Manna Biscuit", 48, checkRefill)

property("MEAL-FRAME", 48, function(i, draw)
    local w = client.new()
    local signal = ({ "secret", "move", "temporary refill", "full", "loss", "full mana" })[(i - 1) % 6 + 1]
    local meal = (signal == "temporary refill" or signal == "full") and w.food or w.drink
    if signal == "secret" then w.mana = secret end
    w:buffs(meal(w, draw(100000), 20 + draw(50)))
    if signal == "secret" or signal == "move" then move(w)
    elseif signal == "loss" then w:buffs()
    elseif signal == "full mana" then w:power(100)
    else w:heal(100) end
    expect(w.chat, hold)
    if signal == "temporary refill" then w:heal(draw(55)) end
    w:nextFrame()
    local finished = signal == "full" or signal == "loss"
    if finished then expect(w.chat, hold, done) end
    update(w)
    if not finished then
        expect(w.chat, hold)
        if signal == "temporary refill" then w:heal(100) else move(w) end
    end
    expect(w.chat, hold, done)
    for _ = 1, draw(6) do
        if draw(2) == 1 then move(w) else w:power(draw(50)) end
        update(w)
        expect(w.chat, hold, done)
    end
    w:buffs()
    expect(w.chat, hold, done)
end)

property("MEAL-EXPIRY", 96, function(i, draw)
    local deferred = i % 2 == 0
    local boundary = ({ "combat", "settings", "raid", "reload" })[math.floor((i - 1) / 2) % 4 + 1]
    local frame = 1 / 64
    local natural = math.floor((i - 1) / 8) % 2 == 0
    local expires = 5 + draw(20) / 4
    local lossLag = math.floor((i - 1) / 16) * 3 * frame
    local convertOnReload = i % 3 ~= 0
    local chatSentAt = {}
    local w = client.new(nil, function(world)
        recordChat(world, chatSentAt)
        if convertOnReload then
            world.api.GetServerTime = function() return math.floor(world.serverNow + 0.5) end
        end
    end)
    w:event("GROUP_JOINED", 1, "original")
    local id = draw(100000)
    local holdAt = w.serverNow
    if deferred then
        w:buffs(w:drink(id, 60))
        w:nextFrame()
        w.locked = true
        w:buffs()
        w:set("drinks", false)
    end
    w:buffs(w:drink(id + 1, expires))
    w.locked = natural and boundary == "reload"
    local expiry = w.serverNow - w.now + expires
    if not natural then
        w:advance(expires - w.now - 1)
        local lossAt = w.serverNow
        w:buffs()
        expect(w.chat, hold, done)
        expect(chatSentAt, holdAt, lossAt)
        update(w)
        w:advance(2)
        expect(w.chat, hold, done)
        return
    end
    w:advance(expires - w.now - frame)
    expect(w.chat, hold)
    w:advance(frame)
    if w.locked then
        expect(w.chat, hold)
    else
        expect(w.chat, hold, done)
        expect(chatSentAt, holdAt, expiry)
    end
    w:advance(lossLag)
    if boundary == "settings" then w:set("ownBannerSound", false) else w:buffs() end
    w:advance(draw(48) * frame)
    local channel = "PARTY"
    if boundary == "raid" then
        w.group = "RAID"
        w:event("GROUP_ROSTER_UPDATE")
    elseif boundary == "combat" then
        w.locked, w.aurasSecret = true, true
        client.setCombat(w, true)
        move(w)
        w.locked, w.aurasSecret = false, false
        client.setCombat(w, false)
    elseif boundary == "settings" then
        w:buffs()
        w.locked = draw(2) == 1
        update(w)
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
    else
        if convertOnReload then
            w.group, channel = "RAID", "RAID"
            w:event("GROUP_ROSTER_UPDATE")
        end
        w:event("PLAYER_LOGOUT")
        local db = client.copySave(w.api.HoldThePullDB)
        local record = db.resumeBreak
        if deferred then record = select(2, next(record.deferredFinishes)) end
        record.doneAt, record.doneServerAt = expires + 1, expiry + 1
        record.mealEnded = nil
        w = client.new(db, function(fresh)
            recordChat(fresh, chatSentAt)
            fresh.reloading, fresh.group, fresh.serverNow = true, channel, w.serverNow
            if convertOnReload then
                fresh.now = w.now
                fresh.api.GetServerTime = function() return math.floor(fresh.serverNow + 0.5) end
            end
        end)
        w:event("GROUP_JOINED", 1, "original")
        expect(w.chat, channel .. " " .. client.done)
        expect(chatSentAt, holdAt, w.serverNow)
    end
    local prior = boundary == "reload" and { channel .. " " .. client.done } or { hold, done }
    update(w)
    expect(w.chat, unpack(prior))
    w:buffs()
    w:advance(2)
    expect(w.chat, unpack(prior))
end)

property("MEAL-COMPANION", 64, function(i, draw)
    local kind = ({ "food", "drink", "unknown", "shield" })[(i - 1) % 4 + 1]
    local reload = math.floor((i - 1) / 4) % 2 == 1
    local removeOriginal = math.floor((i - 1) / 8) % 2 == 1
    local w = client.new()
    local id, finish = draw(100000), 10 + draw(60)
    local original = w:drink(id, finish)
    local added = { spellId = 1000000 + draw(500), auraInstanceID = id + 1, expires = finish + 1 }
    if kind == "shield" then added.name = "Shield"
    elseif kind ~= "unknown" then added = w[kind](w, id + 1, finish + 1) end
    w:buffs(original)
    w:advance(draw(12) / 8)
    w.locked = true
    local moved = i % 32 < 16
    if moved then move(w) else w:power(100) end
    expect(w.chat, hold)
    if reload then
        w:event("PLAYER_LOGOUT")
        w = client.new(client.copySave(w.api.HoldThePullDB), function(fresh)
            fresh.reloading, fresh.locked, fresh.secretIndex = true, true, kind ~= "unknown" and 2 or nil
            fresh.now, fresh.serverNow, fresh.mana, fresh.auras = w.now, w.serverNow, w.mana, { original, added }
        end)
    else
        w.auras, w.secretIndex = { original, added }, 2
        w:event("UNIT_AURA", "player", { addedAuras = { secret } })
        w.chat = {}
    end
    if removeOriginal then
        w.auras, w.secretIndex = { added }, 1
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { id } })
    end
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat)
    w.secretIndex = nil
    if kind == "unknown" then added.name = "Drink" end
    update(w)
    if kind == "shield" and (moved or removeOriginal) then expect(w.chat, done) else expect(w.chat) end
    w:buffs()
    update(w)
    expect(w.chat, done)
end)

property("MEAL-REMOVAL", 96, function(i, draw)
    local w = client.new()
    local id = draw(100000)
    local shield = { spellId = 17, name = "Shield", auraInstanceID = id + 8 }
    local count = (i - 1) % 3 + 1
    local ids, auras = {}, {}
    for n = 1, count do
        local aura = w:drink(id + n, 10 + draw(50))
        aura.spellId = spells.drink[n]
        auras[n], ids[n] = aura, aura.auraInstanceID
    end
    auras[count + 1] = shield
    w:buffs(unpack(auras))
    w:nextFrame()
    w.locked = true
    w.auras, w.secretIndex = { shield }, 1
    if draw(2) == 1 then ids[1], ids[count] = ids[count], ids[1] end
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = ids })
    if math.floor((i - 1) / 3) % 2 == 1 then
        w.auras, w.secretIndex = { shield, w:drink(id + 4, 50) }, 2
        update(w)
    end
    for _ = 1, draw(4) do
        w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { ids[draw(count)] } })
    end
    local restricted = auras[draw(count)].spellId
    w.secretSpells[restricted] = true
    w.locked = false
    w:power(draw(50))
    w.secretIndex = nil
    w:buffs(shield)
    expect(w.chat, hold)
    w.secretSpells[restricted] = false
    update(w)
    expect(w.chat, hold, done)
    update(w)
    expect(w.chat, hold, done)
end)

property("MEAL-INSTANCE", 32, function(i, draw)
    local home = i % 2 == 0 and "RAID" or "PARTY"
    local w = client.new(nil, function(world) world.group, world.zone = "INSTANCE_CHAT", "party" end)
    local history = {}
    local original = "Instance-" .. draw(100000)
    local function arrive(category, group, id)
        w.group, w.zone = group, category == 2 and "party" or "none"
        w:event("GROUP_JOINED", category, id)
        w:event("GROUP_ROSTER_UPDATE")
    end
    local function leave(category, id)
        w.group = nil
        w:event("GROUP_LEFT", category, id)
    end
    arrive(2, "INSTANCE_CHAT", original)
    w:buffs(w:drink(draw(100000), 60))
    history[1] = "INSTANCE_CHAT " .. client.hold
    expect(w.chat, unpack(history))
    w:nextFrame()
    w.locked = true
    w:buffs()
    leave(2, original)
    w.locked = false
    arrive(1, home, "Home")
    expect(w.chat, unpack(history))
    w:buffs(w:drink(100000 + draw(100000), 60))
    w:advance(draw(8) / 8)
    w:buffs()
    history[2], history[3] = home .. " " .. client.hold, home .. " " .. client.done
    expect(w.chat, unpack(history))
    if math.floor((i - 1) / 2) % 2 == 1 then
        w:event("PLAYER_LOGOUT")
        w = client.new(client.copySave(w.api.HoldThePullDB), function(fresh)
            fresh.reloading, fresh.serverNow, fresh.group = true, w.serverNow, home
        end)
        history = {}
        expect(w.chat)
    end
    leave(1, "Home")
    for visit = 1, draw(4) do
        local other = "Other-" .. visit
        arrive(2, "INSTANCE_CHAT", other)
        w:advance(draw(8))
        expect(w.chat, unpack(history))
        leave(2, other)
    end
    arrive(2, "INSTANCE_CHAT", original)
    history[#history + 1] = "INSTANCE_CHAT " .. client.done
    expect(w.chat, unpack(history))
    w:advance(30)
    expect(w.chat, unpack(history))
end)

report("Meal properties", 484)
