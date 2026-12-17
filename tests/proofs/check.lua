local client = dofile("tests/client.lua")
local absent, secret = {}, client.secret
local booleans = { false, true }
local unreadable = { absent, false, true, secret }
local selected = arg and arg[1]
local expectedChecks = {
    S1 = 1075, S2 = 5576, S3 = 666,
    E1 = 330,
    C1 = 208, C2 = 52488, C3 = 24, C4 = 2504, C5 = 508, C6 = 80, C7 = 24, C8 = 180,
    A1 = 433, A2 = 290, A3 = 16, A4 = 6,
    R1 = 76, R2 = 36,
    T1 = 1857,
    U1 = 192, U2 = 80,
}
if selected then assert(expectedChecks[selected], "unknown invariant " .. selected) end

local function value(input)
    if input ~= absent then return input end
end

local function cases(domains, check)
    local inputs = {}
    local function visit(index)
        if index > #domains then
            check(unpack(inputs))
            return
        end
        for _, input in ipairs(domains[index]) do
            inputs[index] = input
            visit(index + 1)
        end
    end
    visit(1)
end

local function prove(name, enumerate)
    local id = name:match("^%S+")
    local expected = assert(expectedChecks[id], "unexpected or duplicate invariant " .. id)
    expectedChecks[id] = nil
    if selected and id ~= selected then return end
    local count = 0
    enumerate(function(condition, trace)
        assert(condition, name .. (trace and (" / " .. trace) or ""))
        count = count + 1
    end)
    assert(count == expected, ("%s expected %d checks, ran %d"):format(name, expected, count))
    print(("%s: %d checks"):format(name, count))
end

local booleanDefaults = {
    enabled = true, breaksEnabled = true, meals = true, ready = true, showWhatsNew = true,
    announceInterrupted = true, announceOutOfMana = false, bannersEnabled = true, sendBanner = true,
    showOwnBanner = true, showBanners = true,
    ownHold = true, ownDone = true, ownInterrupted = true, ownMana = true,
    shareHold = true, shareDone = true, shareInterrupted = true, shareMana = true,
    groupHold = true, groupDone = true, groupInterrupted = true, groupMana = true,
    holdSound = true, doneSound = false, interruptedSound = false, manaSound = false,
    dungeons = true, raids = true, openWorld = true,
    bannerDungeons = true, bannerRaids = true, bannerOpenWorld = true,
    tankHealerMarks = false, keepMarkIcons = false,
    markDungeons = true, markRaids = true, markOpenWorld = true,
    thankBuffers = false, showCompartment = true,
    thankDungeons = true, thankRaids = true, thankOpenWorld = true,
}

prove("S1 saved settings shape and defaults", function(check)
    local w = client.new({ needMana = true, heal = "", raidWarning = true, keepMarkIcons = true })
    local settings, api = w.addon.settings, w.api
    check(not w.option.settings.raidWarning, "the old raid warning switch stays hidden")
    check(w.option.settings.keepMarkIcons:GetValue() == true, "keep the saved mark icon preference")
    check(api.HoldThePullDB.watchedSpell == "" and api.HoldThePullDB.heal == nil,
        "an empty legacy selection uses Any Spell")
    for _, root in ipairs({ absent, false, 0, "", {} }) do
        api.HoldThePullDB = value(root)
        settings.load()
        local db = api.HoldThePullDB
        for key, default in pairs(booleanDefaults) do check(db[key] == default, key) end
        check(db.onlyGrouped == nil)
        check(db.watchedSpell == "" and db.heal == nil and db.message == client.hold)
        check(db.outOfManaMessage == "Out of mana, need a drink.")
        check(db.minimap.hide == false and db.minimap.minimapPos == nil)
    end
    for key, default in pairs(booleanDefaults) do
        for _, input in ipairs({ absent, false, true, 0, "true", {} }) do
            local expected = default
            if type(input) == "boolean" then expected = input end
            api.HoldThePullDB = { [key] = value(input), food = true, foodCounts = true }
            settings.load()
            local db = api.HoldThePullDB
            check(db[key] == expected and db.food == nil and db.foodCounts == nil, key)
        end
    end
    local legacy = { absent, false, true }
    local current = { {}, { false }, { true }, { true, "own" }, { true, "group" } }
    cases({ legacy, legacy, legacy, current }, function(sound, own, group, saved)
        local db = { sound = value(sound), ownBannerSound = value(own), otherBannerSound = value(group),
            holdSound = saved[1], mutedHoldSource = saved[2] }
        api.HoldThePullDB = db
        if saved[1] ~= nil then
            own, group = saved[1] and saved[2] ~= "own", saved[1] and saved[2] ~= "group"
        elseif sound ~= absent then
            own, group = sound, sound
        end
        for _ = 1, 2 do
            settings.load()
            check(db.sound == nil and db.ownBannerSound == nil and db.otherBannerSound == nil, "retired sounds")
            check(settings.bannerSound("Hold", true) == (own ~= false)
                and settings.bannerSound("Hold", false) == (group ~= false), "Hold sound precedence across loads")
        end
    end)
    for _, sound in ipairs(booleans) do
        api.HoldThePullDB = { ownBannerSound = sound, otherBannerSound = not sound }
        settings.load()
        local loaded = client.new(client.copySave(api.HoldThePullDB))
        loaded:receive("D3:ab:0", "Lin")
        local groupSounds = #loaded.sounds
        loaded:buffs(loaded:drink())
        check(#loaded.warnings == 2 and groupSounds == (sound and 0 or 1) and #loaded.sounds == 1,
            "the next load preserves the muted Hold source")
    end
    for _, input in ipairs({ absent, false, true, 0, "true", {} }) do
        api.HoldThePullDB = { onlyGrouped = value(input), needMana = value(input) }
        settings.load()
        check(api.HoldThePullDB.onlyGrouped == nil)
        check(api.HoldThePullDB.needMana == nil and api.HoldThePullDB.announceOutOfMana == false)
    end
    local bad = { absent, 0 / 0, -math.huge, math.huge, -1, 101, "60", false, {} }
    for _, input in ipairs(bad) do
        api.HoldThePullDB = { minimap = { hide = 0, minimapPos = value(input), showInCompartment = false } }
        settings.load()
        local db = api.HoldThePullDB
        check(db.minimap.hide == false)
        check(db.minimap.showInCompartment == nil and db.minimap.minimapPos ==
            ((input == -1 or input == 101) and input or nil))
    end
    api.HoldThePullDB = { heal = 0 }
    settings.load()
    check(api.HoldThePullDB.watchedSpell == "" and api.HoldThePullDB.heal == nil, "legacy zero selects Any Spell")
    api.HoldThePullDB = { announceOutOfMana = true, heal = 2061, outOfManaMessage = "Need mana." }
    settings.load()
    local db = api.HoldThePullDB
    check(db.watchedSpell == "" and db.heal == 2061, "the spell ID waits for a login spellbook match")
    check(db.announceOutOfMana == true and db.outOfManaMessage == "Need mana.")
    api.HoldThePullDB = { heal = "2061" }
    settings.load()
    check(api.HoldThePullDB.watchedSpell == "" and api.HoldThePullDB.heal == 2061,
        "a numeric string becomes a pending spell ID")
    api.HoldThePullDB = { heal = " Flash Heal ", announceOutOfMana = false }
    settings.load()
    db = api.HoldThePullDB
    check(db.watchedSpell == "Flash Heal" and db.heal == nil and db.announceOutOfMana == false,
        "migrating a legacy name preserves the opt-out")
    api.HoldThePullDB = { watchedSpell = "Renew", announceOutOfMana = true }
    settings.load()
    db = api.HoldThePullDB
    check(db.watchedSpell == "Renew" and db.heal == nil and db.announceOutOfMana == true,
        "loading a saved name preserves Highest Rank and the opt-in")
    api.HoldThePullDB = { watchedSpell = "2061" }
    settings.load()
    check(api.HoldThePullDB.watchedSpell == "2061", "an exact rank keeps its spell ID as a string")
end)

prove("S2 chat normalization and size", function(check)
    local w = client.new()
    local strings, settings = w.addon.strings, w.addon.settings
    local prefix = "Hold the pull, "
    local tokens = { "", "a", "\r\n", " ", "|", "|c12345678X|r", "|Hid|hlink|h", "|Ttex|t", "|Aicon|a",
        "|Ksecret|k", "|n", "\194\162", "\226\130\172", "\240\159\152\128", "\194\224" }
    cases({ tokens, tokens, { 0, 1, 236, 237, 238, 239, 240, 241 } }, function(first, second, length)
        local db = w.api.HoldThePullDB
        db.message = ("x"):rep(length) .. first .. second
        settings.load()
        local normalized = db.message
        check(#normalized <= #prefix + 255 and normalized:find("%S") and not normalized:find("[%z|\r\n]"))
        check(normalized:sub(1, #prefix) == prefix and strings.cleanMessage("message", normalized) == normalized)
        local plain = strings.chatHold()
        if #normalized <= 255 then
            check(plain == normalized)
        else
            check(#plain <= 255 and normalized:sub(1, #plain) == plain)
        end
    end)
    for _, character in ipairs({ "\194\162", "\226\130\172", "\240\159\152\128" }) do
        local exactFit = ("x"):rep(240 - #character) .. character
        check(strings.cleanMessage("message", exactFit) == prefix .. exactFit,
            #character .. "-byte character ending at byte 255")
        for bytes = 1, #character - 1 do
            local suffix = ("x"):rep(240 - bytes)
            w.api.HoldThePullDB.message = strings.cleanMessage("message", suffix .. character)
            check(w.api.HoldThePullDB.message == prefix .. suffix .. character
                and strings.chatHold() == prefix .. suffix)
        end
    end
    local invalid = { "\128", "\255", "\0", "\194\224", "\192\128", "\224\159\128", "\237\160\128",
        "\240\143\128\128", "\244\144\128\128" }
    cases({ invalid, invalid }, function(first, second)
        local db = w.api.HoldThePullDB
        db.message = "x" .. first .. second .. "y"
        settings.load()
        check(db.message == prefix .. "xy")
        settings.save()
        check(db.message == prefix .. "xy")
    end)
    for _, input in ipairs({ absent, false, 0, "", " \r\n|n|Ticon|t" }) do
        w.api.HoldThePullDB.message = value(input)
        settings.load()
        check(w.api.HoldThePullDB.message == client.hold)
    end
end)

prove("S3 upgrades preserve meal chat, raid markers, banner locations and active mana exclusions", function(check)
    local w = client.new()
    local choice = { absent, false, true }
    local function reloadTwice(db, verify)
        w.api.HoldThePullDB = db
        for _ = 1, 2 do
            w.addon.settings.load()
            verify(w.api.HoldThePullDB)
        end
    end
    cases({ choice, choice, choice, { absent, 0, 75 } }, function(meals, foods, drinks, percent)
        local expected = meals
        if meals == absent then expected = foods ~= false or (drinks ~= false and percent ~= 0) end
        reloadTwice({ meals = value(meals), foods = value(foods), drinks = value(drinks),
            manaPercent = value(percent) }, function(db)
            check(db.manaPercent == nil and db.drinks == nil and db.foods == nil
                and db.meals == expected, "meal choice after removing the drink threshold")
        end)
    end)
    cases({ choice, choice }, function(current, old)
        local expected = current == true or (current == absent and old ~= false)
        reloadTwice({ markRaids = value(current), showMarksInRaids = value(old) }, function(db)
            check(db.markRaids == expected and db.showMarksInRaids == nil, "raid marker choice")
        end)
    end)
    local zones = {
        dungeons = { "bannerDungeons", "manaDungeons" },
        openWorld = { "bannerOpenWorld", "manaOpenWorld" },
        raids = { "bannerRaids", "manaRaids" },
    }
    for zone, keys in pairs(zones) do
        local banner, mana = unpack(keys)
        cases({ choice, choice, choice, choice }, function(enabled, shared, saved, override)
            local expectedMana
            if enabled == true and saved == false then expectedMana = false end
            local expectedBanner = override == true or (override == absent and shared ~= false)
            reloadTwice({ announceOutOfMana = value(enabled), [zone] = value(shared),
                [mana] = value(saved), [banner] = value(override) },
                function(db)
                    check(db[mana] == expectedMana and db[zone] == (shared ~= false)
                        and db[banner] == expectedBanner, zone)
                end)
        end)
    end
end)

prove("E1 nil-safe event dispatch and unit filtering", function(check)
    local orders = { "LWR", "LRW", "WLR", "WRL", "RLW", "RWL" }
    cases({ orders, { "W", "R", "neither" }, booleans, booleans }, function(order, stale, named, finished)
        local w = client.new()
        if named then w:event("GROUP_JOINED", 1, "A") end
        w:buffs(w:drink(1))
        w.locked = secret
        if finished then
            w:nextFrame()
            w:buffs()
        end
        w:event("PLAYER_LOGOUT")
        w = client.new(w.api.HoldThePullDB, function(world)
            world.reloading, world.serverNow = true, w.serverNow
            if not finished then world.auras = { world:drink(1) } end
        end, function(world, loaded)
            for event in order:gmatch(".") do
                world.group = "PARTY"
                if stale == event then world.group = nil end
                if event == "L" then loaded()
                elseif event == "W" then world:event("PLAYER_ENTERING_WORLD", false, true)
                else world:event("GROUP_ROSTER_UPDATE") end
            end
        end)
        w.group = "PARTY"
        w:nextFrame()
        check(#w.chat == (finished and 1 or 0), order .. " / transient " .. stale)
        w:buffs()
        w:event("GROUP_ROSTER_UPDATE")
        check(#w.chat == 1 and w.chat[1] == "PARTY " .. client.done, "one finish after recovery")
    end)
    for _, staleSolo in ipairs(booleans) do
        local w = client.new()
        w:buffs(w:drink(1))
        w:event("PLAYER_LOGOUT")
        w = client.new(w.api.HoldThePullDB, nil, function(world, loaded)
            loaded()
            if staleSolo then world.group = nil end
            world.auras = { world:drink(1) }
            world:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        w:nextFrame()
        check(#w.chat == 0, "a world read alone cannot interrupt the Hold")
        w.group = "PARTY"
        w:buffs()
        check(#w.chat == 1 and w.chat[1] == "PARTY " .. client.done, "recovery without a roster callback")
    end
    local unitEvents = { "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_AURA" }
    local others = { "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "GROUP_ROSTER_UPDATE", "GROUP_JOINED",
        "GROUP_FORMED", "GROUP_LEFT", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD",
        "PLAYER_STARTED_MOVING", "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED", "CHAT_MSG_ADDON",
        "ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_LOGIN", "PLAYER_LOGOUT" }
    for _, event in ipairs(others) do
        local w = client.new()
        w:event(event)
        check(#w.chat == 0 and #w.warnings == 0 and #w.emotes == 0, event)
    end
    cases({ unitEvents, { absent, "player", "party1", secret }, { absent, "MANA", "RAGE", secret, {} } },
        function(event, unit, detail)
            local w = client.new()
            w.auras[1] = w:drink(1, 20)
            w:event(event, value(unit), value(detail))
            local expected = event == "UNIT_AURA" and unit == "player" and 1 or 0
            check(#w.chat == expected and #w.warnings == expected and #w.markers == expected, event)
            check(#w.emotes == 0)
        end)

    local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
    local food = client.new()
    food:buffs(food:food(2, 20))
    check(#food.chat == 1 and food.chat[1] == hold and food.chatSentAt[1] == 0, "Food sends Hold on admission")
    food:nextFrame()
    food.auras = {}
    food:event("UNIT_AURA", "party1")
    check(#food.chat == 1 and food.chat[1] == hold, "party1 aura updates cannot finish Food")
    food:event("UNIT_AURA", "player")
    check(#food.chat == 2 and food.chat[1] == hold and food.chat[2] == done, "player aura loss finishes Food")

    local drink = client.new()
    drink:buffs(drink:drink(1, 20))
    check(#drink.chat == 1 and drink.chat[1] == hold and drink.chatSentAt[1] == 0, "Drink sends Hold on admission")
    drink:nextFrame()
    drink.auras = {}
    drink:event("UNIT_POWER_UPDATE", "player", "RAGE")
    check(#drink.chat == 1 and drink.chat[1] == hold, "player RAGE cannot finish Drink")
    drink:event("UNIT_POWER_UPDATE", "player", "MANA")
    check(#drink.chat == 2 and drink.chat[1] == hold and drink.chat[2] == done, "player MANA rechecks for Drink")
end)

prove("C1 group routes and chat policy", function(check)
    local w = client.new()
    local channels, api = w.addon.channels, w.api
    local function onlyRoute(route, ...)
        check(next({ ... }) == nil, "route returned an extra destination")
        return route
    end
    cases({ unreadable, unreadable, unreadable }, function(instance, grouped, raid)
        api.IsInGroup = function(category)
            if category == api.LE_PARTY_CATEGORY_INSTANCE then return value(instance) end
            return value(grouped)
        end
        api.IsInRaid = function() return value(raid) end
        local routes = { [false] = "PARTY", [true] = "RAID" }
        local expected, home
        if grouped == true then home = routes[raid] end
        if grouped == false and raid ~= true then home = "LOCAL" end
        if instance == false and type(raid) == "boolean" then expected = home end
        if instance == true then expected = home == "LOCAL" and "INSTANCE_CHAT" or home end
        check(onlyRoute(channels.route()) == expected and channels.homeRosterRoute() == home)
    end)
    for _, generic in ipairs(booleans) do
        api.IsInGroup = function(category)
            if category == nil then return generic end
            return category == api.LE_PARTY_CATEGORY_HOME and not generic
        end
        api.IsInRaid = function() return false end
        check(onlyRoute(channels.route()) == nil, "contradictory HOME and default membership")
    end
    api.IsInGroup = function(category) return category ~= api.LE_PARTY_CATEGORY_INSTANCE end
    for _, defaultRaid in ipairs(booleans) do
        api.IsInRaid = function(category)
            if category == nil then return defaultRaid end
            return category == api.LE_PARTY_CATEGORY_HOME and not defaultRaid
        end
        check(onlyRoute(channels.route()) == nil,
            defaultRaid and "default RAID, HOME PARTY" or "default PARTY, HOME RAID")
    end
    cases({ { "PARTY", "RAID", "INSTANCE_CHAT", "LOCAL" }, booleans, booleans, unreadable },
        function(channel, partyChat, raidChat, instanceRaid)
            api.HoldThePullDB.partyChat, api.HoldThePullDB.raidChat = partyChat, raidChat
            api.IsInRaid = function() return value(instanceRaid) end
            local expected
            if channel == "PARTY" or (channel == "INSTANCE_CHAT" and instanceRaid == false) then
                expected = partyChat
            end
            if channel == "RAID" or (channel == "INSTANCE_CHAT" and instanceRaid == true) then expected = raidChat end
            check(channels.textEnabled(channel) == expected)
        end)
    for _, zone in ipairs({ absent, secret, "party", "raid", "none", "pvp", "arena", "unknown" }) do
        api.IsInInstance = function() return true, value(zone) end
        local key, readable = channels.zone()
        check(key == ({ party = "dungeons", raid = "raids", none = "openWorld" })[zone]
            and (readable == true) == (type(zone) == "string"))
    end
end)

local linDone = "Lin is done eating/drinking, ready."

prove("C2 recipient Hold deduplication and Done correlation", function(check)
    local actions = { "hold", "duplicate", "supersede", "done", "wrongID", "wrongSender", "wrongRoute",
        "combat", "leaveCombat" }
    cases({ actions, actions, actions, actions }, function(...)
        local w = client.new()
        local trace = { ... }
        local armed, holds, finishes = nil, 0, 0
        for _, action in ipairs(trace) do
            w:advance(10)
            if action == "hold" or action == "duplicate" or action == "supersede" then
                local id = action == "supersede" and "b" or "a"
                local packetID = action == "duplicate" and "A" or id
                if id ~= armed then armed, holds = id, holds + 1 end
                local sender = action == "duplicate" and "LIN" or "Lin"
                w:receive("D3:" .. packetID, sender)
            elseif action == "combat" or action == "leaveCombat" then
                client.setCombat(w, action == "combat")
            else
                local sender = action == "wrongSender" and "Paz Other" or "Lin"
                local id = action == "wrongID" and "c" or "a"
                local channel = action == "wrongRoute" and "RAID" or "PARTY"
                if id == armed and sender == "Lin" and channel == "PARTY" then
                    armed, finishes = nil, finishes + 1
                end
                w:receive("F1:" .. id, sender, channel)
            end
            check(#w.sounds == holds and #w.warnings == holds + finishes, table.concat(trace, ", "))
            local done = 0
            for _, line in ipairs(w.warnings) do if line == linDone then done = done + 1 end end
            check(done == finishes)
        end
    end)
end)

prove("C3 unreadable zone preserves a matching Done", function(check)
    cases({ { "PARTY", "RAID" }, booleans, booleans }, function(channel, combat, enabledOnRecovery)
        local w = client.new(nil, function(world) world.group = channel end)
        w:receive("D3:a", "Lin")
        w:advance(10)
        w.zone, w.combat = secret, combat
        w:receive("F1:a", "Lin")
        check(#w.warnings == 1 and #w.sounds == 1, "unreadable zone defers Done")
        w.zone, w.combat = "none", false
        w.api.HoldThePullDB.bannerOpenWorld = enabledOnRecovery
        w:event("PLAYER_REGEN_ENABLED")
        local expected = enabledOnRecovery and 2 or 1
        check(#w.warnings == expected and #w.sounds == 1
            and (not enabledOnRecovery or w.warnings[2] == linDone), "recovery after one F1")
        w:receive("F1:a", "Lin")
        check(#w.warnings == expected and #w.sounds == 1, "duplicate F1 stays silent")
    end)
end)

prove("C4 pending Done stays with its observed home", function(check)
    local function expectedDone(route, markerOnly, hold)
        if markerOnly then return route .. " F1:" .. assert(hold:match("D3:(%x+):0$")) end
        return route .. " " .. client.done
    end

    local function endBreak(w)
        w:nextFrame()
        w:buffs()
    end
    local function sender(route, markerOnly)
        local w = client.new({ partyChat = not markerOnly, raidChat = not markerOnly, sendBanner = markerOnly },
            function(world) world.group = route end)
        return w, markerOnly and w.markers or w.chat
    end
    local function deferFinish(w)
        w.locked = secret
        endBreak(w)
    end
    local function leaveHome(w, home)
        w.group = nil
        w:event("GROUP_LEFT", 1, home)
    end
    local function soloRoster(w)
        w.group = nil
        w:event("GROUP_ROSTER_UPDATE")
    end
    local routes = { "PARTY", "RAID" }
    for _, named in ipairs(booleans) do
        local w = client.new()
        if named then w:event("GROUP_JOINED", 1, "A") end
        w:buffs(w:drink(1))
        deferFinish(w)
        if not named then
            soloRoster(w)
        end
        w:event("PLAYER_LOGOUT")
        w = client.new(w.api.HoldThePullDB, nil, function(world, loaded)
            world:event("GROUP_JOINED", 1, "B")
            loaded()
            world:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        check(#w.chat == 0, "early B join cannot receive A's Done")
        if named then
            w:event("GROUP_JOINED", 1, "A")
            check(#w.chat == 0, "A needs B's departure")
            w:event("GROUP_LEFT", 1, "B")
        else
            for _, id in ipairs({ "C", "D" }) do
                soloRoster(w)
                w.group = "PARTY"
                w:event("GROUP_JOINED", 1, id)
            end
            w:event("GROUP_LEFT", 1, "B")
            w:event("GROUP_JOINED", 1, "B")
            check(#w.chat == 0, "a later home cannot claim the unnamed Hold")
            w:event("GROUP_LEFT", 1, "A")
            leaveHome(w, "B")
            w.group = "PARTY"
            w:event("GROUP_JOINED", 1, "A")
        end
        check(#w.chat == 1 and w.chat[1] == "PARTY " .. client.done)
    end
    cases({ routes, booleans, booleans }, function(origin, named, reload)
        local w = client.new({ sendBanner = false }, function(world) world.group = origin end)
        if named then w:event("GROUP_JOINED", 1, "A") end
        w:buffs(w:drink(1))
        check(#w.chat == 1 and w.chat[1] == origin .. " " .. client.hold)
        w.group = "INSTANCE_CHAT"
        w:event("GROUP_ROSTER_UPDATE")
        endBreak(w)
        check(#w.chat == 1, "the instance did not hear the home Hold")
        if reload then
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.reloading, world.group = true, "INSTANCE_CHAT"
            end)
        end
        local before = reload and 0 or 1
        w:buffs(w:drink(2))
        check(#w.chat == before + 1 and w.chat[#w.chat] == "INSTANCE_CHAT " .. client.hold,
            "a fresh instance Drink can Hold while home Done waits")
        endBreak(w)
        check(#w.chat == before + 2 and w.chat[#w.chat] == "INSTANCE_CHAT " .. client.done,
            "the instance Drink finishes on its own route")
        before = before + 2
        w.group = origin
        w:event("GROUP_JOINED", 1, "B")
        w:event("GROUP_LEFT", 1, "A")
        check(#w.chat == before, "the replacement home did not hear the Hold")
        w.group = "INSTANCE_CHAT"
        w:event("GROUP_LEFT", 1, "B")
        w.group = origin
        w:event("GROUP_JOINED", 1, "A")
        check(#w.chat == before + 1 and w.chat[#w.chat] == origin .. " " .. client.done)
    end)
    for _, replacement in ipairs(routes) do
        local w = client.new(nil, function(world) world.group = "INSTANCE_CHAT" end)
        w:buffs(w:drink(1))
        w.group = replacement
        w:event("GROUP_ROSTER_UPDATE")
        check(#w.chat == 1 and w.chat[1] == "INSTANCE_CHAT " .. client.hold)
    end
    local orders = { "named solo", "leave then join", "join then leave", "unreadable solo raid status" }
    local reloadOrders = { "none", "before solo", "during solo", "start solo" }
    cases({ routes, routes, booleans, orders, booleans, reloadOrders },
        function(home, replacement, markerOnly, order, unlockEarly, reload)
        local w, delivered = sender(reload ~= "start solo" and home or nil, markerOnly)
        w.group = home
        w:buffs(w:drink(1))
        check(#delivered == 1)
        deferFinish(w)
        local beforeDone = 1
        if reload == "before solo" or reload == "during solo" then
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.locked, world.reloading = secret, true
                if reload == "during solo" then world.group = nil else world.group = home end
            end)
            delivered = markerOnly and w.markers or w.chat
            beforeDone = 0
            check(#delivered == beforeDone)
        end
        w.group = nil
        local raid = w.api.IsInRaid
        if order == "unreadable solo raid status" then w.api.IsInRaid = function() return secret end end
        if order ~= "named solo" then
            if reload ~= "during solo" then w:event("GROUP_ROSTER_UPDATE") end
            w.group = replacement
        end
        w.api.IsInRaid = raid
        local delayed = order == "join then leave" or order == "unreadable solo raid status"
        if not delayed then w:event("GROUP_LEFT", 1, "A") end
        w.group = replacement
        w:event("GROUP_JOINED", 1, "B")
        if unlockEarly then
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        check(#delivered == beforeDone)
        if delayed then w:event("GROUP_LEFT", 1, "A") end
        check(#delivered == beforeDone)
        leaveHome(w, "B")
        w.group, w.locked = home, false
        w:event("GROUP_JOINED", 1, "A")
        check(#delivered == beforeDone + 1 and delivered[#delivered]:match("^(%S+)") == home)
        w:event("GROUP_ROSTER_UPDATE")
        check(#delivered == beforeDone + 1)
    end)
    local arrivals = { "A", "B" }
    for _, visits in ipairs({ 1, 40, 41, 65 }) do
        local w = sender("PARTY", false)
        w:buffs(w:drink(1))
        deferFinish(w)
        soloRoster(w)
        w.group = "PARTY"
        for visit = 1, visits do w:event("GROUP_JOINED", 1, "visit-" .. visit) end
        w:event("PLAYER_LOGOUT")
        local db = w.api.HoldThePullDB
        local count = 0
        for _ in pairs(db.resumeBreak and db.resumeBreak.laterHomes or {}) do count = count + 1 end
        check(count == (visits > 40 and 0 or visits))
        w = client.new(db, function(world) world.group, world.reloading = "PARTY", true end)
        w:event("GROUP_LEFT", 1, "original")
        leaveHome(w, "visit-" .. visits)
        w.group = "PARTY"
        w:event("GROUP_JOINED", 1, "original")
        check(#w.chat == (visits > 40 and 0 or 1))
    end
    cases({ routes, booleans, arrivals, booleans, booleans }, function(route, markerOnly, arrived, reload, hidden)
        local w, delivered = sender(route, markerOnly)
        w:buffs(w:drink(1))
        local hold = assert(delivered[1])
        local done = expectedDone(route, markerOnly, hold)
        deferFinish(w)
        soloRoster(w)
        w.group, w.locked = route, false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:event("GROUP_ROSTER_UPDATE")
        check(#delivered == 1)
        w:event("GROUP_JOINED", 1, arrived)
        check(#delivered == 1)
        local beforeDone = 1
        if reload then
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.group, world.reloading = route, true
            end)
            delivered = markerOnly and w.markers or w.chat
            beforeDone = 0
            check(#delivered == beforeDone)
            w:event("GROUP_JOINED", 1, arrived)
            check(#delivered == beforeDone)
        end
        local membership = w.api.IsInGroup
        if hidden then w.api.IsInGroup = function() return secret end end
        w:event("GROUP_LEFT", 1, "A")
        w.api.IsInGroup = membership
        w:event("GROUP_JOINED", 1, arrived)
        check(#delivered == beforeDone)
        if arrived == "B" then
            leaveHome(w, "B")
            w.group = route
            w:event("GROUP_JOINED", 1, "A")
            check(#delivered == beforeDone + 1 and delivered[#delivered] == done)
        else
            local pending = w.api.HoldThePullDB.resumeBreak
            check(pending and pending.laterHomes and not pending.home)
        end
        w:event("GROUP_JOINED", 1, "A")
        check(#delivered == beforeDone + (arrived == "B" and 1 or 0))
    end)
    local reloads = { "none", "holding", "finished" }
    local schedules = { "A leaves first", "B leaves first", "B leaves with stale roster", "B leaves unreadable",
        "A leaves before reload join", "A named before reload", "B leaves after C and D join" }
    cases({ routes, booleans, reloads, schedules }, function(route, markerOnly, reload, schedule)
        local w, delivered = sender(route, markerOnly)
        local namedA = false
        local function restart(drinking)
            w:event("PLAYER_LOGOUT")
            w = client.new(w.api.HoldThePullDB, function(world)
                world.group, world.reloading = route, true
                if drinking then world.auras = { world:drink(2) } end
            end)
            delivered = markerOnly and w.markers or w.chat
            if schedule == "A leaves before reload join" then
                w:event("GROUP_LEFT", 1, "A")
                namedA = true
            end
            w:event("GROUP_JOINED", 1, "B")
            check(#delivered == 0)
        end
        w:buffs(w:drink(1))
        local first = assert(delivered[1])
        local prefix = markerOnly and route .. " F1:" or route .. " "
        local doneA = prefix .. (markerOnly and assert(first:match("D3:(%x+):0$")) or client.done)
        deferFinish(w)
        soloRoster(w)
        w.group, w.locked = route, false
        w:event("GROUP_JOINED", 1, "B")
        w:buffs(w:drink(2))
        check(#delivered == 2)
        local doneB = prefix .. (markerOnly and assert(delivered[2]:match("D3:(%x+):0$")) or client.done)
        if schedule == "A named before reload" then
            w:event("GROUP_LEFT", 1, "A")
            namedA = true
        end
        local beforeDone = 3
        if reload == "holding" then
            restart(true)
            beforeDone = 1
        end
        endBreak(w)
        check(#delivered == beforeDone and delivered[beforeDone] == doneB)
        if reload == "finished" then
            restart(false)
            beforeDone = 0
        end
        local currentHome = "B"
        if schedule == "B leaves after C and D join" then
            for _, visit in ipairs({ "C", "D" }) do
                soloRoster(w)
                w.group = route
                w:event("GROUP_JOINED", 1, visit)
            end
            currentHome = "D"
            w:event("GROUP_LEFT", 1, "B")
            w:event("GROUP_LEFT", 1, "C")
        elseif schedule:sub(1, 8) == "B leaves" then
            local membership = w.api.IsInGroup
            if schedule == "B leaves first" then w.group = nil end
            if schedule == "B leaves unreadable" then w.api.IsInGroup = function() return secret end end
            w:event("GROUP_LEFT", 1, "B")
            w.api.IsInGroup = membership
            if w.group then w:event("GROUP_JOINED", 1, "B") end
            check(#delivered == beforeDone)
        end
        if not namedA then w:event("GROUP_LEFT", 1, "A") end
        check(#delivered == beforeDone)
        if w.group then
            leaveHome(w, currentHome)
        end
        w.group = route
        w:event("GROUP_JOINED", 1, "A")
        check(#delivered == beforeDone + 1 and delivered[#delivered] == doneA)
    end)
    cases({ routes, booleans, booleans }, function(route, markerOnly, leaveBeforeName)
        local w, delivered = sender(route, markerOnly)
        w:buffs(w:drink(1))
        local doneA = expectedDone(route, markerOnly, delivered[1])
        deferFinish(w)
        soloRoster(w)
        w.group, w.locked = route, false
        w:event("GROUP_JOINED", 1, "B")
        w:buffs(w:drink(2))
        endBreak(w)
        check(#delivered == 3 and delivered[3] == expectedDone(route, markerOnly, delivered[2]))
        leaveHome(w, "B")
        w.group, w.mana = route, 25
        w:buffs(w:drink(3))
        check(#delivered == 3)
        if leaveBeforeName then w:event("GROUP_LEFT", 1, "A") end
        w:event("GROUP_JOINED", 1, "C")
        if not leaveBeforeName then w:event("GROUP_LEFT", 1, "A") end
        check(#delivered == 4)
        endBreak(w)
        check(#delivered == 5 and delivered[5] == expectedDone(route, markerOnly, delivered[4]))
        leaveHome(w, "C")
        w.group = route
        w:event("GROUP_JOINED", 1, "A")
        check(#delivered == 6 and delivered[6] == doneA)
    end)
    cases({ routes, booleans, booleans, booleans, arrivals }, function(route, markerOnly, explicitlyLeftB, solo, stale)
        local w, delivered = sender(route, markerOnly)
        local function enter(home)
            w.group, w.locked = route, false
            local prefix = route == "PARTY" and "party" or "raid"
            w.roster[prefix .. "2"] = { home }
            w:event("GROUP_JOINED", 1, home)
        end
        w:buffs(w:drink(1))
        local doneA = expectedDone(route, markerOnly, delivered[1])
        deferFinish(w)
        soloRoster(w)
        enter("B")
        w:buffs(w:drink(2))
        check(#delivered == 2)
        local doneB = expectedDone(route, markerOnly, delivered[2])
        deferFinish(w)
        w.group = nil
        if explicitlyLeftB then w:event("GROUP_LEFT", 1, "B") else w:event("GROUP_ROSTER_UPDATE") end
        if solo then w:event("GROUP_LEFT", 1, "A") end
        enter("C")
        w:buffs(w:drink(3))
        local before = #delivered
        if not solo then w:event("GROUP_LEFT", 1, "A") end
        w:event("GROUP_JOINED", 1, stale)
        check(#delivered == before)
        leaveHome(w, "C")
        enter(stale)
        check(#delivered == before, "the active replacement keeps the old finish pending")
        endBreak(w)
        check(#delivered == before + 1 and delivered[#delivered] == (stale == "A" and doneA or doneB))
    end)
    cases({ routes, booleans, booleans }, function(route, markerOnly, finishC)
        local w, delivered = sender(route, markerOnly)
        w:buffs(w:drink(1))
        local doneA = expectedDone(route, markerOnly, delivered[1])
        deferFinish(w)
        soloRoster(w)
        w.group, w.locked = route, false
        w:event("GROUP_JOINED", 1, "C")
        w:buffs(w:drink(2))
        local doneC = expectedDone(route, markerOnly, delivered[2])
        w:event("GROUP_LEFT", 1, "A")
        w:event("GROUP_JOINED", 1, "A")
        check(#delivered == 2, "an old join cannot replace the current home")
        if finishC then
            endBreak(w)
            check(#delivered == 3 and delivered[3] == doneC, "a stale join leaves current Done eligible")
        else
            w:event("GROUP_LEFT", 1, "C")
            check(#delivered == 2, "a leave with a grouped roster cannot promote an old join")
            w:event("GROUP_JOINED", 1, "D")
            check(#delivered == 2, "the replacement cannot consume an old Done")
        end
        local beforeReturn = #delivered
        leaveHome(w, finishC and "C" or "D")
        w.group = route
        w:event("GROUP_JOINED", 1, "A")
        if not finishC then endBreak(w) end
        check(#delivered == beforeReturn + 1 and delivered[#delivered] == doneA)
    end)
    cases({ routes, booleans }, function(route, markerOnly)
        local w, delivered = sender(route, markerOnly)
        w:event("GROUP_JOINED", 1, "B")
        w:buffs(w:drink(1))
        local doneB = expectedDone(route, markerOnly, delivered[1])
        deferFinish(w)
        leaveHome(w, "B")
        w.group, w.locked = route, false
        w:buffs(w:drink(2))
        check(#delivered == 2, "an unnamed home can Hold after a solo gap")
        local doneC = expectedDone(route, markerOnly, delivered[2])
        deferFinish(w)
        soloRoster(w)
        w.group, w.locked = route, false
        w:event("GROUP_JOINED", 1, "B")
        check(#delivered == 3 and delivered[3] == doneB, "unnamed finish cannot block confirmed return")
        w:event("GROUP_LEFT", 1, "C")
        check(#delivered == 3, "naming the older finish preserves the current route")
        leaveHome(w, "B")
        w.group = route
        w:event("GROUP_JOINED", 1, "C")
        check(#delivered == 4 and delivered[4] == doneC, "the previously unnamed finish survives the return")
    end)
    local returnReloads = { "none", "confirm current", "leave confirms", "two reloads" }
    cases({ routes, booleans, booleans, booleans, returnReloads }, function(route, markerOnly, named, soloFirst, reload)
        local w, delivered = sender(route, markerOnly)
        if named then w:event("GROUP_JOINED", 1, "A") end
        w:buffs(w:drink(1))
        local doneA = expectedDone(route, markerOnly, delivered[1])
        deferFinish(w)
        w.group = nil
        if soloFirst then w:event("GROUP_ROSTER_UPDATE") end
        w:event("GROUP_LEFT", 1, "A")
        w.group, w.locked = route, false
        w:event("GROUP_JOINED", 1, "B")
        w:buffs(w:drink(2))
        local doneB = expectedDone(route, markerOnly, delivered[2])
        deferFinish(w)
        local beforeReturn = #delivered
        if reload ~= "none" then
            for _ = 1, reload == "two reloads" and 2 or 1 do
                w:event("PLAYER_LOGOUT")
                w = client.new(w.api.HoldThePullDB, function(world)
                    world.group, world.reloading, world.locked = route, true, secret
                end)
                delivered = markerOnly and w.markers or w.chat
            end
            beforeReturn = 0
            if reload == "confirm current" then w:event("GROUP_JOINED", 1, "B") end
        end
        w:event("GROUP_JOINED", 1, "A")
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        check(#delivered == beforeReturn, "an early join alone cannot finish a previous home")
        w:event("GROUP_LEFT", 1, "B")
        check(#delivered == beforeReturn + 1 and delivered[#delivered] == doneA, "first corroborated direct return")
        w:event("GROUP_LEFT", 1, "A")
        w:event("GROUP_JOINED", 1, "B")
        check(#delivered == beforeReturn + 2 and delivered[#delivered] == doneB)
    end)
    cases({ routes, booleans }, function(route, markerOnly)
        local w, delivered = sender(route, markerOnly)
        local function visit(id)
            w.group, w.locked = route, false
            w:event("GROUP_JOINED", 1, id)
        end
        local function leave(id)
            w.group, w.locked = nil, secret
            w:event("GROUP_ROSTER_UPDATE")
            w:event("GROUP_LEFT", 1, id)
        end
        visit("A")
        w:buffs(w:drink(1))
        deferFinish(w)
        leave("A")
        visit("B")
        leave("B")
        visit("C")
        w:buffs(w:drink(2))
        local doneC = expectedDone(route, markerOnly, delivered[2])
        deferFinish(w)
        leave("C")
        w:event("GROUP_LEFT", 1, "A")
        visit("D")
        w:event("GROUP_JOINED", 1, "C")
        check(#delivered == 2, "a delayed leave during solo cannot replace the recent departure")
        leave("D")
        visit("C")
        check(#delivered == 3 and delivered[3] == doneC)
    end)
end)

prove("C5 current and legacy Hold packets show the same plain banner", function(check)
    cases({ { "2", "3", "4" }, { "a", ("a"):rep(32), ("a"):rep(33), "zz", "" },
        { "", ":0", ":1", ":3600", ":3601", ":00001", ":-1", ":" }, { "Lin", "LIN", "Mira", "Unknown" } },
        function(version, id, suffix, sender)
            local w = client.new()
            local packet = "D" .. version .. ":" .. id .. suffix
            w:receive(packet, sender)
            local legacy = suffix == ":0" or suffix == ":1" or suffix == ":3600"
            local accepted = version ~= "4" and (id == "a" or #id == 32)
                and (legacy or (version == "3" and suffix == ""))
                and (sender == "Lin" or sender == "LIN")
            check(#w.warnings == (accepted and 1 or 0) and #w.sounds == #w.warnings, packet .. " from " .. sender)
            if accepted then check(w.warnings[1] == "Hold the pull, Lin is eating/drinking.", packet) end
        end)
end)

prove("C6 combat ends the break immediately and never retries Interrupted chat", function(check)
    local hold = "PARTY " .. client.hold
    local interrupted = "PARTY Break interrupted, back in the fight."
    local domains = { { "food", "drink" }, booleans, booleans, booleans }
    cases(domains, function(meal, announce, chatLocked, markerLocked)
        local trace = table.concat({ meal, announce and "enabled" or "disabled",
            chatLocked and "chat locked" or "chat open", markerLocked and "marker locked" or "marker open" }, " / ")
        local w = client.new({ announceInterrupted = announce }, function(world) world.zone = "party" end)
        w:buffs(w[meal](w, 81, 30))
        w:nextFrame()
        w.aurasSecret, w.locked, w.addonRestricted = true, chatLocked, markerLocked
        client.setCombat(w, true)
        local expected = announce and not chatLocked and hold .. "|" .. interrupted or hold
        check(table.concat(w.chat, "|") == expected and #w.markers == ((chatLocked or markerLocked) and 1 or 2)
            and w.warnings[2] == "Mira's break was interrupted, back in the fight.", trace .. " at combat start")
        w:buffs()
        check(table.concat(w.chat, "|") == expected, trace .. " after meal loss")

        w.locked, w.addonRestricted, w.aurasSecret = false, false, false
        client.setCombat(w, false)
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(30)
        local id = w.markers[1] and w.markers[1]:match("^PARTY D3:(%x+):0$")
        check(table.concat(w.chat, "|") == expected and #w.warnings == 2, trace .. " after combat and expiry")
        local shared = not chatLocked and not markerLocked
        check(id and #w.markers == (shared and 2 or 1) and (not shared or w.markers[2] == "PARTY I1:" .. id), trace)
        check(w.blockedCalls == 0, trace)
    end)
end)

prove("C7 mixed meals recheck player status when chat unlocks", function(check)
    local hold, done = "PARTY " .. client.hold, "PARTY " .. client.done
    cases({ booleans, { "alive", "dead", "ghost" } }, function(reload, status)
        local trace = table.concat({ reload and "reload" or "live", status }, " / ")
        local w = client.new()
        local food = w:food(82, 30)
        w:buffs(w:drink(81, 30), food)
        w:nextFrame()
        w.locked = true
        w:power(100)
        w:buffs(food)
        check(#w.chat == 1 and w.chat[1] == hold, trace)
        if reload then
            w:event("PLAYER_LOGOUT")
            w = client.new(client.copySave(w.api.HoldThePullDB), function(world)
                world.reloading, world.locked, world.now, world.serverNow = true, true, w.now, w.serverNow
                world.auras, world.mana = { food }, 100
            end)
        end
        local expected = reload and {} or { hold }
        check(#w.chat == #expected and w.blockedCalls == 0, trace)
        w.dead, w.ghost, w.locked = status == "dead", status == "ghost", false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        check(table.concat(w.chat, "|") == table.concat(expected, "|"), trace)
        w.dead, w.ghost = false, false
        w:power(100)
        w:buffs()
        w:advance(6)
        if status == "alive" then expected[#expected + 1] = done end
        check(table.concat(w.chat, "|") == table.concat(expected, "|") and w.blockedCalls == 0, trace)
    end)
end)

prove("C8 mana alerts and Interrupted resolve independently for the original group", function(check)
    local hold = "PARTY " .. client.hold
    local interrupted = "|PARTY Break interrupted, back in the fight."
    local outOfMana = "|PARTY Out of mana, need a drink."
    local function manaPackets(w)
        local count = 0
        for _, packet in ipairs(w.markers) do
            if packet:match("^PARTY M1:%x+$") then count = count + 1 end
        end
        return count
    end
    local domains = { { "open", "locked", "locked then regrouped" }, booleans,
        { "no press", "Any Spell", "affordable", "still short", "recovered" } }
    cases(domains, function(chat, banner, mana)
        local trace = table.concat({ chat, banner and "sharing on" or "sharing off", mana }, " / ")
        local spell = mana == "Any Spell" and "" or "Lesser Heal"
        local w = client.new({ announceOutOfMana = true, watchedSpell = spell, sendBanner = banner }, function(world)
            world.zone, world.mana = "party", secret
            client.setSpellBook(world, { { spellID = 2050, name = "Lesser Heal", cost = 30 } })
            world.api.C_Spell.IsSpellUsable = function() return not world.insufficient, world.insufficient end
        end)
        w:event("GROUP_JOINED", 1, "A")
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        check(table.concat(w.chat, "|") == hold, trace)
        w.locked, w.aurasSecret = chat ~= "open", true
        client.setCombat(w, true)
        local expected = w.locked and hold or hold .. interrupted
        w.insufficient = mana == "still short" or mana == "recovered" or mana == "no press"
        local triggered = mana ~= "no press" and mana ~= "affordable"
        local sentMana = triggered and not w.locked
        if mana ~= "no press" then w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA, "Not enough mana") end
        if sentMana then expected = expected .. outOfMana end
        local warnings = triggered and 3 or 2
        check(table.concat(w.chat, "|") == expected and manaPackets(w) == (banner and sentMana and 1 or 0)
            and #w.warnings == warnings
            and (not triggered or w.warnings[3] == "Mira is out of mana."), trace .. " in combat")
        w:buffs()
        w.aurasSecret = false
        if mana == "recovered" then w.insufficient = false end
        client.setCombat(w, false)
        check(table.concat(w.chat, "|") == expected, trace .. " after combat")
        if chat == "locked then regrouped" then
            w.group = nil
            w:event("GROUP_LEFT", 1, "A")
            w.group = "PARTY"
            w:event("GROUP_JOINED", 1, "B")
        end
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if chat == "locked" and (mana == "Any Spell" or mana == "still short") then
            sentMana, expected = true, expected .. outOfMana
        end
        local shared = banner and sentMana and 1 or 0
        check(table.concat(w.chat, "|") == expected and manaPackets(w) == shared, trace)
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:power(100)
        w:advance(2)
        check(table.concat(w.chat, "|") == expected and manaPackets(w) == shared and #w.warnings == warnings, trace)
        check(w.blockedCalls == 0, trace)
    end)
end)

prove("A1 aura observation bounds", function(check)
    local masked = client.new(nil, function(world)
        local ordinary = world.api.issecretvalue
        world.api.issecretvalue = function(v) return v == 7.25 or ordinary(v) end
    end)
    masked.auras = { masked:drink(1, 7.25), masked:food(2, 9) }
    local observed, _, drinks = masked.addon.auras.scan(0)
    check(#drinks == 1 and drinks[1].expires == nil and observed.food.ids[2] == 9)
    local w = client.new()
    local scan, filter = w.addon.auras.scan, w.addon.auras.filterRetired
    local slots = { "empty", "hidden", "drink", "food", "expired", "occupied", "unreadableDuration" }
    cases({ slots, slots, { false, true } }, function(first, second, sameID)
        local records = {
            hidden = secret, drink = { spellId = 430, expires = 9 }, food = { spellId = 433, expires = 4 },
            expired = { spellId = 430, expires = 0 }, occupied = { spellId = 1 },
            unreadableDuration = { name = "Drink" },
        }
        w.auras = { records[first], records[second] }
        if first == second and records[first] and records[first] ~= secret then
            w.auras[2] = {}
            for key, v in pairs(records[first]) do w.auras[2][key] = v end
        end
        if w.auras[1] and w.auras[1] ~= secret then w.auras[1].auraInstanceID = 1 end
        if w.auras[2] and w.auras[2] ~= secret then w.auras[2].auraInstanceID = sameID and 1 or 2 end
        w.secretAuraRead = nil
        local seen, unclear, visible, expired, occupied = scan(0)
        check(not w.secretAuraRead and visible and #visible <= 2)
        check(unclear == (first == "hidden" or (first ~= "empty" and second == "hidden")))
        for _, slot in ipairs(visible) do
            check((slot.id == 1 or slot.id == 2) and (slot.expires == nil or slot.expires > 0))
        end
        filter(seen, unclear, visible, expired)
        if first == "drink" and second == "drink" then
            check(seen.drink.size == (sameID and 1 or 2))
        end
        if seen.drink then
            local count = 0
            for id in pairs(seen.drink.ids) do
                check(id == 1 or id == 2)
                count = count + 1
            end
            check(count == seen.drink.size and count == #visible)
        end
        if seen.food then
            for _, expiry in pairs(seen.food.ids) do check(expiry == true or expiry > 0) end
        end
        for id in pairs(expired) do check(id == 1 or id == 2) end
        for id in pairs(occupied) do check(id == 1 or id == 2) end
    end)
    local reads = 0
    w.api.C_Secrets.ShouldUnitAuraIndexBeSecret = function() return false end
    w.api.C_UnitAuras.GetAuraDataByIndex = function()
        reads = reads + 1
        return { spellId = 430, auraInstanceID = reads }
    end
    local _, unclear, visible = scan(0)
    check(reads == 255 and unclear and visible.truncated and #visible == 255)
end)

prove("A2 exact retirement and bounded alternatives", function(check)
    local auras = client.new().addon.auras
    cases({ booleans, booleans, booleans, booleans }, function(retired1, retired2, visible1, visible2)
        local ids, slots, seen = {}, {}, {}
        if retired1 then ids[1] = true end
        if retired2 then ids[2] = true end
        if visible1 then slots[#slots + 1] = { id = 1, spell = 430 } end
        if visible2 then slots[#slots + 1] = { id = 2, spell = 430 } end
        local count = (retired1 and 1 or 0) + (retired2 and 1 or 0)
        auras.filterRetired(seen, false, slots, {}, { ids = ids, count = count })
        local fresh = seen.drink and seen.drink.ids or {}
        check((fresh[1] == true) == (visible1 and not retired1))
        check((fresh[2] == true) == (visible2 and not retired2))
    end)
    for count = 1, 256 do
        local first, second = { ids = { [1] = true }, count = 1 }, { ids = {}, count = count }
        for id = 2, count + 1 do second.ids[id] = true end
        local fallback = { zone = "openWorld" }
        local retained = auras.alternatives({ first, first, second }, "openWorld", fallback)
        if count + 3 > 255 then
            check(retained == fallback)
        else
            check(retained.variants[1] == first and retained.variants[2] == second and #retained.variants == 2)
        end
    end

    local expired = { ids = {}, count = 251 }
    for id = 1, expired.count do expired.ids[id] = true end
    local first = { ids = {}, count = 0, slots = { size = 1, spells = { [430] = 1 }, expired = expired } }
    local second = { ids = {}, count = 0, slots = { size = 1, spells = { [431] = 1 } } }
    local records, fallback = { first, second }, { zone = "openWorld" }
    local retained = auras.alternatives(records, fallback.zone, fallback)
    check(retained.variants and #retained.variants == 2 and retained.variants[1] == first
        and retained.variants[2] == second, "keep both slot alternatives at 255 units")

    expired.ids[252], expired.count = true, 252
    check(auras.alternatives(records, fallback.zone, fallback) == fallback, "use the fallback at 256 units")
end)

local function resumed(record, configure)
    record.finished, record.rearm, record.retiredDrinkZone = true, "clear", "openWorld"
    return client.new({ resumeBreak = record }, function(w)
        w.reloading = true
        if configure then configure(w) end
    end)
end

prove("A3 complete gap clears retirement before the search budget", function(check)
    for count = 1, 8 do
        local ids, spells = {}, {}
        for i = 1, count do ids[i], spells[429 + i] = true, 1 end
        local w = resumed({ retiredDrinkIDs = ids, retiredDrinkSlots = { spells = spells } })
        local saved = w.api.HoldThePullDB.resumeBreak
        check(not saved or not saved.retiredDrinkZone)
        w:buffs(w:drink(1))
        check(#w.chat == 1)
    end
end)

prove("A4 exhausted evidence keeps still-possible Drink retirement", function(check)
    for _, count in ipairs({ 1, 254, 255, 256, 257 }) do
        local w = resumed({ retiredDrinkIDs = {}, retiredDrinkSlots = { spells = { [430] = 1 } } }, function(world)
            world.auras = { secret }
        end)
        for id = 1, count do w:buffs(secret, w:drink(id, 0)) end
        w:buffs(w:drink(900, 40))
        check(#w.chat == 0, "exclusion count " .. count)
    end
    local ids = { [81] = true, [82] = true, [83] = true }
    local spells = { [430] = 1, [431] = 1, [432] = 1 }
    local first = { auraInstanceID = 81, spellId = 430, expires = 40 }
    local second = { auraInstanceID = 82, spellId = 430, expires = 40 }
    local third = { auraInstanceID = 83, spellId = 432, expires = 40 }
    local w = resumed({ retiredDrinkIDs = ids, retiredDrinkSlots = { spells = spells } }, function(world)
        world.locked, world.auras = true, { first, second, third }
    end)
    w.locked = false
    w:buffs(first, third)
    check(#w.chat == 0, "zero compatible assignments")
end)

prove("R1 saved delivery shape and legacy marker routing", function(check)
    local w = client.new()
    cases({ { absent, "LOCAL", "PARTY", "RAID", "INSTANCE_CHAT", "unknown" }, { absent, true, false, "true" },
        { absent, "ab", "!!" } }, function(route, finished, marker)
        local db = w.api.HoldThePullDB
        db.resumeBreak = { route = value(route), finished = value(finished), marker = value(marker) }
        w.addon.runtime.initialize()
        local expected = false
        if type(finished) == "boolean" then
            if route == absent then
                expected = finished and marker == absent
            elseif route ~= "unknown" then
                expected = marker == absent or (marker == "ab" and (route == "PARTY" or route == "RAID"))
            end
        end
        check((db.resumeBreak ~= nil) == expected
            and (not db.resumeBreak or db.resumeBreak.marker == value(marker))
            and (route ~= "LOCAL" or not db.resumeBreak or db.resumeBreak.route == nil))
    end)
    for _, route in ipairs({ "LOCAL", "PARTY", "RAID", "INSTANCE_CHAT" }) do
        local world = client.new({ midBreak = { phase = "observing", channel = route, markerOnly = "ab" },
            midDrinkBannerChannels = { [route] = true }, midDrinkWarning = "ab" }, function(loaded)
            loaded.reloading = true
            if route ~= "LOCAL" then loaded.group = route else loaded.group = nil end
        end)
        check(#world.printed == 0 and #world.chat == ((route == "PARTY" or route == "RAID") and 1 or 0))
    end
end)

prove("R2 restored slot witnesses agree with the saved spell capacities", function(check)
    cases({ { 81, 82 }, { 430, 431, 432 }, booleans }, function(revealed, binding, unknown)
        local spells = unknown and { [0] = 1, [430] = 1 } or { [430] = 1, [431] = 1 }
        local w = resumed({ retiredDrinkIDs = { [81] = true }, retiredDrinkSlots = {
            spells = spells, revealed = { ids = { [revealed] = true } }, byID = { [81] = binding },
        } }, function(world) world.secretIndex = 1 end)
        local saved = w.api.HoldThePullDB.resumeBreak
        local slots = saved and saved.retiredDrinkSlots
        local allowed = revealed == 82 and (unknown or binding ~= 432)
        if allowed then
            check(saved and saved.retiredDrinkIDs and saved.retiredDrinkIDs[81]
                and slots and slots.byID and slots.byID[81] == binding)
            if unknown then check(slots.revealed and slots.revealed.ids[82]) end
        else
            check(saved and saved.retiredDrinkIDs[81])
            if slots then
                check(not (slots.revealed and slots.revealed.ids[revealed]))
                check(not (slots.byID and slots.byID[81] == binding))
            end
        end
    end)
    for _, secondSpell in ipairs({ 431, 0 }) do
        local w = resumed({ retiredDrinkIDs = { [81] = true }, retiredDrinkSlots = {
            spells = { [430] = 1, [secondSpell] = 1 }, revealed = { ids = { [82] = true } },
            byID = { [81] = 430, [82] = 430 },
        } }, function(world) world.secretIndex = 1 end)
        local saved = w.api.HoldThePullDB.resumeBreak
        check(saved and saved.retiredDrinkIDs and saved.retiredDrinkIDs[81], "the known ID stays retired")
        local slots = saved.retiredDrinkSlots
        if secondSpell == 0 then
            check(slots and slots.byID and slots.byID[81] == 430 and slots.byID[82] == 430,
                "an unnamed slot covers the second binding")
            check(slots.revealed and slots.revealed.ids[82])
        else
            check(not slots or (not next(slots.byID or {}) and not (slots.revealed and slots.revealed.ids[82])),
                "another spell's slot cannot cover the second binding")
        end
    end
    local w = resumed({ retiredDrinkIDs = { [81] = true }, retiredDrinkSlots = {
        spells = { [0] = 1, [430] = 1 }, revealed = { ids = { [82] = true } }, byID = { [83] = 430 },
    } }, function(world) world.secretIndex = 1 end)
    local saved = w.api.HoldThePullDB.resumeBreak
    check(saved and saved.retiredDrinkIDs and saved.retiredDrinkIDs[81], "the foreign binding leaves ID 81 retired")
    local slots = saved.retiredDrinkSlots
    check(not slots or not slots.byID or slots.byID[83] == nil, "ID 83 is neither known nor revealed")
end)

local function addedBuff(w, index)
    local token = "buffCaster" .. index
    w.playerUnits[token] = true
    w.roster[token] = { "Caster" .. index, "Vale" }
    return { isHelpful = true, sourceUnit = token, isFromPlayerOrPlayerPet = true, auraInstanceID = index,
        spellId = 1243, duration = 600, expirationTime = w.now + 600 }
end

prove("T1 Thank Buffers filters new and refreshed buffs and spaces thanks to eligible casters", function(check)
    local events = { "added", "updated", "existing" }
    local function buffEvent(event, aura)
        local w = client.new({ thankBuffers = true })
        if event ~= "added" then
            local previous = addedBuff(w, 1)
            previous.expirationTime = 20
            if aura then
                previous.spellId = aura.spell
                if aura.addedOnly then previous.duration, previous.expirationTime = 0, 0 end
            end
            if event == "existing" then
                w:buffs(previous)
            else
                previous.sourceUnit = "player"
                w.auras = { previous }
                w:event("UNIT_AURA", "player", { isFullUpdate = false, addedAuras = w.auras })
            end
        end
        local buff = addedBuff(w, 1)
        w.auras = { buff }
        local delta = event == "added" and { addedAuras = w.auras } or { updatedAuraInstanceIDs = { 1 } }
        return w, buff, delta
    end

    local sources = { "self", "controlled player", "other player", "NPC" }
    cases({ unreadable, sources, events }, function(helpful, source, event)
        local w, buff, delta = buffEvent(event)
        buff.isHelpful, buff.isFromPlayerOrPlayerPet = value(helpful), source ~= "NPC"
        w.playerUnits[buff.sourceUnit] = source ~= "NPC"
        w.selfUnits[buff.sourceUnit] = source == "self"
        w.controlledUnits[buff.sourceUnit] = source == "controlled player"
        w:event("UNIT_AURA", "player", delta)
        local eligible = event ~= "existing" and helpful == true and source == "other player"
        check(#w.emotes == (eligible and 1 or 0), event .. " / " .. source)
    end)
    local auraKinds = {
        { spell = 465, duration = 120, expiration = 120 },
        { spell = 1999999, duration = 0, expiration = 120 },
        { spell = 1999999, duration = 120, expiration = 0 },
        { spell = 1999999, duration = 0, expiration = 0 },
        { spell = 1999999, duration = 29, expiration = 29 },
        { spell = 1999999, duration = 30, expiration = 30, eligible = true },
        { spell = 1999999, duration = 120, expiration = 120, eligible = true },
        { spell = 416863, duration = 0, expiration = 0, addedOnly = true },
        { spell = 1259907, duration = 0, expiration = 0, addedOnly = true },
        { spell = 1325968, duration = 0, expiration = 0, addedOnly = true },
        { spell = secret, duration = 120, expiration = 120 },
        { spell = 1243, duration = secret, expiration = 120 },
        { spell = 1243, duration = 120, expiration = secret },
    }
    cases({ auraKinds, events }, function(aura, event)
        local w, buff, delta = buffEvent(event, aura)
        buff.spellId, buff.duration, buff.expirationTime = aura.spell, aura.duration, aura.expiration
        w:event("UNIT_AURA", "player", delta)
        local eligible = (event ~= "existing" and aura.eligible) or (aura.addedOnly and event == "added")
        local expected = eligible and "THANK Caster1 Vale" or ""
        check(table.concat(w.emotes) == expected, event .. " / spell " .. tostring(aura.spell))
    end)

    local function recordAttempts(w, result)
        local times, perform = {}, w.api.C_ChatInfo.PerformEmote
        w.api.C_ChatInfo.PerformEmote = function(...)
            times[#times + 1] = w.now
            perform(...)
            return result
        end
        return times
    end

    local function checkBatch(w, times, count)
        local start = w.now
        w:advance(count + 30)
        check(#w.emotes == count, "one thank per eligible caster")
        local expected = {}
        for index = 1, count do expected["THANK Caster" .. index .. " Vale"] = true end
        for index = 1, count do
            local emote = w.emotes[index]
            check(expected[emote], "unique live target " .. emote)
            expected[emote] = nil
            check(times[index] == start + index - 1, "one attempt per second")
        end
    end

    local casterCounts = { 1, 12, 13, 40 }
    cases({ casterCounts, { "one event", "same-frame events" }, booleans }, function(count, mode, grouped)
        local w = client.new({ thankBuffers = true }, function(world)
            if not grouped then world.group = nil end
        end)
        local times = recordAttempts(w, true)
        for index = 1, count do
            local buff = addedBuff(w, index)
            w.auras[index] = buff
            if mode == "same-frame events" then w:event("UNIT_AURA", "player", { addedAuras = { buff } }) end
        end
        if mode == "one event" then w:event("UNIT_AURA", "player", { addedAuras = w.auras }) end
        w:event("UNIT_AURA", "player", { addedAuras = w.auras })
        checkBatch(w, times, count)
    end)

    cases({ casterCounts, { 0, 29, 30, 31 }, booleans }, function(count, age, restricted)
        local w = client.new({ thankBuffers = true })
        local times = recordAttempts(w, true)
        client.setCombat(w, true)
        local reads = 0
        local update = { addedAuras = { addedBuff(w, count + 1) } }
        local delta = setmetatable({ isFullUpdate = false }, { __index = function(_, key)
            reads = reads + 1
            return update[key]
        end })
        w:event("UNIT_AURA", "player", delta)
        for index = 1, count do w.auras[index] = addedBuff(w, index) end
        w:event("UNIT_AURA", "player", delta)
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(age)
        check(reads == 0 and #w.emotes == 0, "leave combat aura details unread")
        w.aurasSecret = restricted
        client.setCombat(w, false)
        if restricted then
            check(#w.emotes == 0, "wait for readable auras")
            w.aurasSecret = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        checkBatch(w, times, count)
        w:event("PLAYER_REGEN_ENABLED")
        w:advance(1)
        check(#w.emotes == count, "repeat combat end")
    end)

    for _, field in ipairs({ "casting", "channeling" }) do
        local w, _, delta = buffEvent("added")
        local stop = field == "casting" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_CHANNEL_STOP"
        w[field] = "Spell"
        w:event("UNIT_AURA", "player", delta)
        w:advance(2)
        w:event(stop, "player")
        check(#w.emotes == 0, "wait while " .. field)
        w[field] = nil
        w:event(stop, "player")
        check(table.concat(w.emotes) == "THANK Caster1 Vale", "resume after " .. field)
    end

    for _, change in ipairs({ -1, 0, 1 }) do
        local w, buff, delta = buffEvent("added")
        w:event("UNIT_AURA", "player", delta)
        w:advance(301)
        buff.expirationTime = buff.expirationTime + change
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 1 } })
        w:advance(1)
        check(#w.emotes == (change > 0 and 2 or 1), "expiration change " .. change)
        local other = addedBuff(w, 2)
        w.auras[2] = other
        w:event("UNIT_AURA", "player", { addedAuras = { other } })
        check(w.emotes[#w.emotes] == "THANK Caster2 Vale", "new buff after ordinary update")
    end

    cases({ booleans, { 0, 1, 2, 299, 300, 301 } }, function(result, age)
        local w, _, delta = buffEvent("added")
        local times = recordAttempts(w, result)
        w:event("UNIT_AURA", "player", delta)
        check(table.concat(w.emotes) == "THANK Caster1 Vale")
        local saved = w.api.HoldThePullDB.thankBufferServerCooldowns or {}
        check(saved["caster1 vale"] == w.serverNow, "full name cooldown")
        w:advance(age)
        local same, other = addedBuff(w, 2), addedBuff(w, 3)
        w.roster[same.sourceUnit] = { "Caster1", "Vale" }
        w.roster[other.sourceUnit] = { "Caster1", "Lake" }
        w.auras[2], w.auras[3] = same, other
        w:event("UNIT_AURA", "player", { addedAuras = { same, other } })
        local retry = age >= 300
        w:advance(2)
        check(times[2] == math.max(age, 1) and (not retry or times[3] == times[2] + 1), "attempt spacing")
        local targets = { w.emotes[2], w.emotes[3] }
        table.sort(targets)
        local expected = retry and "THANK Caster1 Lake|THANK Caster1 Vale" or "THANK Caster1 Lake"
        check(#w.emotes == (retry and 3 or 2) and table.concat(targets, "|") == expected, "cooldown at " .. age)
    end)
end)

prove("U1 combat queues coalesce and toggle by parity", function(check)
    for opens = 0, 3 do
        for previews = 0, 3 do
            for toggles = 0, 3 do
                local w = client.new()
                w.combat = true
                w:event("PLAYER_REGEN_DISABLED")
                local slash = w.api.SlashCmdList.HTP
                for _ = 1, opens do slash("  ") end
                for _ = 1, previews do slash(" TEST ") end
                for _ = 1, toggles do slash(" Toggle ") end
                check(#w.openedCategories == 0 and #w.warnings == 0 and w.api.HoldThePullDB.enabled)
                w.combat = false
                w:event("PLAYER_REGEN_ENABLED")
                w:event("PLAYER_REGEN_ENABLED")
                check(#w.openedCategories == math.min(opens, 1) and #w.warnings == math.min(previews, 1))
                check(w.api.HoldThePullDB.enabled == (toggles % 2 == 0) and #w.chat == 0 and #w.markers == 0)
            end
        end
    end
end)

prove("U2 optional events and minimap settings are independent", function(check)
    local w = client.new()
    local add = w.addon.registerOptionalEvent
    cases({ unreadable, unreadable, unreadable }, function(probe, result, registered)
        local calls = 0
        w.api.C_EventUtils = probe ~= absent and { IsEventValid = function() return value(probe) end } or nil
        local frame = {
            RegisterEvent = function()
                calls = calls + 1
                return value(result)
            end,
            IsEventRegistered = function() return value(registered) end,
        }
        local permitted = probe == absent or probe == true
        local expected = permitted and (result == true or (type(result) ~= "boolean" and registered == true))
        check(add(frame, "OPTIONAL") == expected and calls == (permitted and 1 or 0))
    end)
    cases({ booleans, booleans, booleans, booleans }, function(show, compartment, nextShow, nextCompartment)
        local settingsWorld = client.new({ minimap = { hide = not show }, showCompartment = compartment })
        local api = settingsWorld.api
        local icon = api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
        local frame = api.AddonCompartmentFrame
        frame.userAddonsDisabled = true
        frame:UpdateDisplay()
        settingsWorld:set("minimap", nextShow)
        settingsWorld:set("showCompartment", nextCompartment)
        settingsWorld.addon.minimap.refresh()
        settingsWorld.addon.minimap.refresh()
        local hidden = not frame:IsShown()
        frame.userAddonsDisabled = false
        frame:UpdateDisplay()
        local entries = frame.registeredAddons
        local entry = entries[1]
        if entry then entry.func(nil, { buttonName = "LeftButton" }) end
        local expectedEntries = (compartment or nextCompartment) and 1 or 0
        check(icon:IsShown() == nextShow and hidden and frame:IsShown() == (expectedEntries == 1)
            and #entries == expectedEntries
            and #settingsWorld.openedCategories == expectedEntries)
    end)
end)

local missing = next(expectedChecks)
assert(not missing, "missing invariant " .. tostring(missing))
