local client = dofile("tests/client.lua")
local generate = dofile("tests/generator.lua")
local test, report = client.suite(arg and arg[1])
local expect, secret = client.expect, client.secret
local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
local outOfMana = "PARTY Out of mana, need a drink."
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
        24707, 24869, 25660, 29008, 29073, 470362, 470369, 1225769, 1225771, 1225772,
        18124, 21149, 26030, 26263, 29038, 29055, 1269354, 1312719,
        25700, 25886, 26401, 26472, 26474 },
    drink = { 430, 431, 432, 1133, 1135, 1137, 22734, 24355, 26475, 29007, 25990, 468767, 1330734,
        833, 18140, 23698, 29039, 25701, 25887, 26402, 26473, 1291782 },
}

for _, kind in ipairs({ "food", "drink" }) do
    local ids = spells[kind]
    for _, biscuit in ipairs(biscuits) do ids[#ids + 1] = biscuit[kind].spellId end
    property("MEAL-ID " .. kind, #ids + #biscuits + 1, function(i, draw)
        local w = client.new({ bannersEnabled = false, announceOutOfMana = true, watchedSpell = "" })
        local function manaError()
            w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA, "Not enough mana")
        end
        local aura = w[kind](w, draw(100000), 15 + draw(60))
        local biscuit = biscuits[i - #ids]
        if biscuit then
            aura.spellId, aura.name = biscuit[kind].spellId, biscuit[kind].name
        elseif ids[i] then
            aura.spellId, aura.name = ids[i], "Fixture aura"
        else
            aura.spellId = 2000000 + draw(1000) -- Keep the English Food or Drink name for fallback.
        end
        manaError()
        expect(w.chat, outOfMana)
        w:set("meals", false)
        w:buffs(aura)
        expect(w.chat, outOfMana)
        expect(w.markers)
        w:set("meals", true)
        w:buffs(aura)
        expect(w.chat, outOfMana, hold)
        w:nextFrame()
        update(w)
        w:advance(3)
        expect(w.chat, outOfMana, hold)
        w:buffs()
        expect(w.chat, outOfMana, hold, done)
        -- Only a drink allows another Out of Mana alert, so an ID on the wrong side fails here.
        manaError()
        expect(w.chat, outOfMana, hold, done, kind == "drink" and outOfMana or nil)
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

-- SpellName 1.60.1.71619, enUS and deDE. These drinks are not named Drink, so only their IDs identify them.
for _, name in ipairs({ "Skum's Bucket", "Skums Eimer" }) do
    test("MEAL-NAME " .. name .. " announces as a drink", function()
        local w = client.new()
        w:buffs({ spellId = 1291782, name = name, auraInstanceID = 1, expires = 24 })
        expect(w.chat, hold)
        w:nextFrame()
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

for _, meal in ipairs({
    { food = 25700, drink = 25701, foodName = "Food", drinkName = "Brain Food" },
    { food = 25886, drink = 25887, foodName = "Essen", drinkName = "Gehirnnahrung" },
}) do
    test("MEAL-NAME " .. meal.drinkName .. " holds after its food ends and rearms the next meal", function()
        local w = client.new()
        local function eat(id)
            local food = { spellId = meal.food, name = meal.foodName, auraInstanceID = id, expires = w.now + 21 }
            local drink = { spellId = meal.drink, name = meal.drinkName, auraInstanceID = id + 1, expires = w.now + 21 }
            w:buffs(food, drink)
            w:nextFrame()
            w:buffs(drink)
        end
        eat(1)
        expect(w.chat, hold)
        w:buffs()
        expect(w.chat, hold, done)
        w:advance(30)
        eat(3)
        expect(w.chat, hold, done, hold)
        w:buffs()
        expect(w.chat, hold, done, hold, done)
    end)
end

for _, first in ipairs({ "food", "drink" }) do
    test("a biscuit announces with " .. first .. " first after losing other buffs", function()
        local w = client.new()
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

-- Both German biscuits and the English one, with each half first or both together, and with Meals on or off at the end.
property("MEAL-BISCUIT", 18, function(i, draw)
    local w = client.new()
    local id, expires = draw(100000), 10 + draw(60)
    local food, drink = w:food(id, expires), w:drink(id + 1, expires)
    local version = math.floor((i - 1) / 6) + 1
    local biscuit = biscuits[version] or biscuits[2]
    food.spellId, drink.spellId = biscuit.food.spellId, biscuit.drink.spellId
    if biscuits[version] then food.name, drink.name = biscuit.food.name, biscuit.drink.name end
    if i % 3 == 0 then w:buffs(food) end
    if i % 3 == 1 then w:buffs(drink) end
    w:buffs(food, drink)
    expect(w.chat, hold)
    w:nextFrame()
    if i % 2 == 0 then w:set("meals", false) end
    w:power(100)
    update(w)
    expect(w.chat, hold)
    w:buffs()
    expect(w.chat, hold, done)
end)

property("MEAL-FRAME", 24, function(i, draw)
    local w = client.new()
    local signal = ({ "move", "loss", "power update" })[(i - 1) % 3 + 1]
    w:buffs(w:drink(draw(100000), 20 + draw(50)))
    if signal == "move" then move(w)
    elseif signal == "loss" then w:buffs()
    else w:power(100) end
    expect(w.chat, hold)
    w:nextFrame()
    if signal == "loss" then expect(w.chat, hold, done) end
    update(w)
    if signal ~= "loss" then
        expect(w.chat, hold)
        move(w)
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
    local w = client.new({ bannersEnabled = not deferred }, function(world)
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
        w.deferDone = true
        w:buffs()
        w:set("meals", false)
    end
    w:buffs(w:drink(id + 1, expires))
    w.deferDone = natural and boundary == "reload"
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
    if w.deferDone then
        expect(w.chat, hold)
    else
        expect(w.chat, hold, done)
        expect(chatSentAt, holdAt, expiry)
    end
    w:advance(lossLag)
    if boundary == "settings" then w:set("holdSound", false) else w:buffs() end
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
    w.deferDone = true
    local moved = i % 32 < 16
    if moved then move(w) else w:power(100) end
    expect(w.chat, hold)
    if reload then
        w:event("PLAYER_LOGOUT")
        w = client.new(client.copySave(w.api.HoldThePullDB), function(fresh)
            fresh.reloading, fresh.deferDone, fresh.secretIndex = true, true, kind ~= "unknown" and 2 or nil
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
    w.deferDone = false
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
    w.deferDone = true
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
    w.deferDone = false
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
    w.deferDone = true
    w:buffs()
    leave(2, original)
    w.deferDone = false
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
    expect(w.chat, unpack(history))
    w:advance(30)
    expect(w.chat, unpack(history))
end)

report("Meal properties", 406)
