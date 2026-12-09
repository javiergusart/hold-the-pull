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

local function immediate(configure)
    return client.new({ chatTime = false, bannerCountdown = false }, configure)
end

local function update(w)
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
end

local function move(w)
    w:event("PLAYER_STARTED_MOVING")
end

local spells = {
    food = { 433, 434, 435, 18233, 1127, 1129, 1131, 2639, 5004, 5007, 6410, 7737, 10256, 24005,
        24707, 24869, 25660, 25695, 26260, 29008, 29073, 470362, 470369, 1225769, 1225771, 1225772 },
    drink = { 430, 431, 432, 1133, 1135, 1137, 22734, 24355, 25696, 26261, 26475, 29007,
        1226814, 23692, 25990, 468767, 1330734 },
}
local localized = { [26260] = "Essen", [26261] = "Trinken", [25695] = "Nahrungsmittel" }

for _, kind in ipairs({ "food", "drink" }) do
    property("MEAL-ID " .. kind, #spells[kind] + 1, function(i, draw)
        local w = immediate()
        local spell = spells[kind][i]
        local aura = w[kind](w, draw(100000), 15 + draw(60))
        aura.spellId = spell or (2000000 + draw(1000))
        if spell then aura.name = localized[spell] or "Localized aura" end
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
        expect(w.chat, hold, done)
        target(w, draw(50))
        update(w)
        w:advance(3)
        target(w, 100)
        w:buffs()
        expect(w.chat, hold, done)
    end)
end

-- Both biscuit bars must read full, and at least one must have actually refilled.
property("MEAL-REFILL", 48, function(i, draw)
    local w = immediate()
    local id, expires = draw(100000), 10 + draw(60)
    local food, drink = w:food(id, expires), w:drink(id + 1, expires)
    food.spellId, drink.spellId = 25695, 25696
    local first, last = w.heal, w.power
    local firstBar, lastBar = "health", "mana"
    if i % 2 == 0 then first, last, firstBar, lastBar = last, first, lastBar, firstBar end
    local initial = { draw(45), 100, secret }
    w[firstBar] = initial[math.floor((i - 1) / 2) % 3 + 1]
    w[lastBar] = math.floor((i - 1) / 6) % 2 == 1 and secret or draw(45)
    local observedGain = type(w[firstBar]) == "number" and w[firstBar] < 100 or w[lastBar] ~= secret
    if i % 4 == 0 then w:buffs(food) end
    if i % 4 == 1 then w:buffs(drink) end
    w:buffs(food, drink)
    expect(w.chat, hold)
    w:nextFrame()
    if i > 24 then
        if firstBar == "health" then w:set("foods", false) else w:set("manaPercent", 0) end
    end
    first(w, 100)
    update(w)
    expect(w.chat, hold)
    last(w, 100)
    if not observedGain then
        expect(w.chat, hold)
        last(w, draw(99))
        expect(w.chat, hold)
        last(w, 100)
    end
    expect(w.chat, hold, done)
    update(w)
    w:buffs()
    expect(w.chat, hold, done)
end)

property("MEAL-FRAME", 48, function(i, draw)
    local w = immediate()
    local drink = w:drink(draw(100000), 20 + draw(50))
    local signal = (i - 1) % 4
    if signal == 0 then w.mana = secret end
    w:buffs(drink)
    if signal <= 1 then move(w) else w:power(100) end
    expect(w.chat, hold)
    if signal == 2 then w:power(draw(55)) end
    w:nextFrame()
    update(w)
    if signal ~= 3 then
        expect(w.chat, hold)
        if signal == 2 then w:power(100) else move(w) end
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

-- Measure two actual gains after the output becomes available. Duplicate observations
-- keep the same estimate. An absent second gain must use the untimed fallback at 2.5s.
property("MEAL-ETA", 96, function(i, draw)
    local food, lateRoute = i % 2 == 0, math.floor((i - 1) / 2) % 2 == 1
    local secondGain = math.floor((i - 1) / 4) % 2 == 0
    local chatETA, bannerETA = i % 3 ~= 1, i % 3 ~= 2
    local w = client.new({ chatTime = chatETA, bannerCountdown = bannerETA })
    local readRaid = w.api.IsInRaid
    if lateRoute then w.api.IsInRaid = function() return secret end end
    local id, start = draw(100000), 5 + draw(25)
    w.health, w.mana = start, start
    local firstGain, gain, interval = draw(9), 2 + draw(8), draw(6) / 8
    local cap = 6 + draw(50)
    local openAt = lateRoute and 3 + draw(12) / 8 or 0
    local meal = food and w:food(id, openAt + cap) or w:drink(id, openAt + cap)
    local refill = food and w.heal or w.power
    w:buffs(meal)
    if lateRoute then
        w:advance(openAt)
        expect(w.chat)
        w.api.IsInRaid = readRaid
        update(w)
    end
    w:advance(0.25)
    refill(w, start + firstGain)
    w:advance(interval / 2)
    refill(w, start + firstGain)
    expect(w.chat)
    expect(w.markers)
    w:advance(interval / 2)
    local seconds = 0
    if secondGain then
        local current = start + firstGain + gain
        refill(w, current)
        seconds = math.min(math.floor((100 - current) * interval / gain + 0.5),
            math.floor(cap - 0.25 - interval))
    else
        w:advance(openAt + 2.5 - 1 / 64 - w.now)
        expect(w.chat)
        w:advance(1 / 64)
    end
    local text = chatETA and seconds > 0 and (" (ready in about %ds)"):format(seconds) or ""
    expect(w.chat, hold .. text)
    local marker = assert(w.markers[1]:match("^PARTY D3:(%x+):%d+$"))
    expect(w.markers, ("PARTY D3:%s:%d"):format(marker, bannerETA and seconds or 0))
end)

report("Meal properties", 237)
