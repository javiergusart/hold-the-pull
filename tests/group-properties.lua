local client = dofile("tests/client.lua")
local generator = dofile("tests/generator.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local expect, check = client.expect, client.assert
local noticePrefix = "|cffFFD100HoldThePull:|r |cffFF9C85"
local seed = os.getenv("HTP_TEST_SEED") or "1729"
local seeds = generator()

local function property(name, cases, run)
    for index = 1, cases do
        local random = generator(seeds(1000000))
        test(("%s seed=%s case=%d"):format(name, seed, index), function() run(random, index) end)
    end
end

local function banner(name)
    return "Hold the pull, " .. name .. " is eating/drinking."
end

local function doneBanner(name)
    return name .. " is done eating/drinking, ready."
end

-- PR #3. Deliver the sender's actual wire messages to a second client.
property("distinct breaks, completed or replaced Hold", 16, function(random, index)
    local route = index % 2 == 0 and "RAID" or "PARTY"
    local chat = math.floor((index - 1) / 2) % 2 == 0
    local long = math.floor((index - 1) / 4) % 2 == 0
    local home = "Party-" .. random(9999)
    local sender = client.new({ breaksEnabled = chat }, function(w) w.group = route end)
    local peer = client.new(nil, function(w)
        w.group = route
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
        w.roster.raid1, w.roster.raid2 = w.roster.player, w.roster.party1
    end)
    if not chat then
        for _, w in ipairs({ sender, peer }) do w:event("GROUP_JOINED", 1, home) end
    end
    local function marker(position)
        return check(sender.markers[position]):match("^" .. route .. " (.+)$")
    end
    local function receive(payload)
        for count = 1, 1 + random(3) do peer:receive(payload, count % 2 == 0 and "MIRA" or "Mira") end
    end
    local attempts = client.captureSends(sender, {})
    sender:buffs(sender:drink())
    local first = marker(1)
    receive(first)
    local duration = long and 10 + random(50) or random(7) / 8
    sender:advance(duration)
    peer:advance(duration)
    sender:buffs()
    local warning, done = banner("Mira"), doneBanner("Mira")
    local messages = { warning }
    local firstID = check(first:match("^D3:(%x+):0$"))
    expect(sender.markers, route .. " " .. first, route .. " F1:" .. firstID)
    local firstFinish = marker(2)
    if chat then
        -- Deliver this Done late so the next Hold replaces an open one.
        expect(sender.chat, route .. " " .. client.hold, route .. " " .. client.done)
    else
        expect(sender.chat)
        receive(firstFinish)
        messages[#messages + 1] = done
    end
    receive(first)
    client.expectAudibleBanners(peer, unpack(messages))
    local gap = random(24) / 8
    sender:advance(gap)
    peer:advance(gap)
    sender:set("breaksEnabled", false)
    sender:buffs(sender:drink(2))
    local second = marker(3)
    local secondID = check(second:match("^D3:(%x+):0$"))
    check(secondID ~= firstID)
    receive(second)
    receive(first)
    receive(firstFinish)
    sender:nextFrame()
    sender:buffs()
    local finish = "F1:" .. secondID
    local sent = { route .. " " .. first, route .. " " .. firstFinish, route .. " " .. second, route .. " " .. finish }
    expect(attempts, unpack(sent))
    expect(sender.markers, unpack(sent))
    receive(finish)
    receive(second)
    receive(finish)
    messages[#messages + 1] = warning
    messages[#messages + 1] = done
    client.expectAudibleBanners(peer, unpack(messages))
end)

property("chat and banner sharing work independently in parties and raids", 8, function(random, index)
    local send = index % 2 == 1
    local route = math.floor((index - 1) / 2) % 2 == 0 and "RAID" or "PARTY"
    local text = index <= 4
    local w = client.new({ breaksEnabled = text, shareHold = send, shareDone = send }, function(world)
        world.group = route
    end)
    w:buffs(w:drink(random(100000)))
    w:nextFrame()
    w:buffs()
    if text then expect(w.chat, route .. " " .. client.hold, route .. " " .. client.done)
    else expect(w.chat) end
    if send then
        local id = check(w.markers[1]:match("^" .. route .. " D3:(%x+):0$"))
        expect(w.markers, route .. " D3:" .. id .. ":0", route .. " F1:" .. id)
    else
        expect(w.markers)
    end
    check(w.blockedCalls == 0)
end)

property("dungeon finder banners stay with the instance audience", 24, function(random, index)
    local home = ({ false, "PARTY", "RAID" })[(index - 1) % 3 + 1]
    local text = math.floor((index - 1) / 3) % 2 == 0
    local instanceCount = 1 + random(4)
    local homeCount = instanceCount == 2 and 3 or 2
    local senderName, peerName, homeName = "Mira" .. random(999), "Lin" .. random(999), "Nox" .. random(999)
    local instanceID = "Instance-" .. random(9999)
    local function join(name, member)
        local w = client.new({ breaksEnabled = text },
            function(world)
                world.zone, world.group, world.instanceCount = "party", home or "INSTANCE_CHAT", instanceCount
                world.roster.player = { name }
                for slot = 1, instanceCount - 1 do
                    world.roster["party" .. slot] = { slot == instanceCount - 1 and member or "Member" .. slot }
                end
                world.homeNames = { homeName }
                for slot = 2, homeCount - 1 do world.homeNames[slot] = "Home" .. slot end
                world.api.IsInGroup = function(category) return category == 2 or home ~= false end
                world.api.IsInRaid = function(category) return category ~= 2 and home == "RAID" end
                world.api.GetNumGroupMembers = function(category)
                    if category == 2 then return world.instanceCount end
                    check(category == 1)
                    return home and homeCount or 0
                end
            end)
        if home then w:event("GROUP_JOINED", 1, "Home") end
        w:event("GROUP_JOINED", 2, instanceID)
        return w
    end
    local sender, peer = join(senderName, peerName), join(peerName, senderName)
    local route = home or "INSTANCE_CHAT"
    local observe = peer.addon.channels.observeRoster
    local roster = check(observe(route))
    check(roster.count == instanceCount and #roster == 0)
    local _, sameChanged = observe(route, roster)
    check(not sameChanged)
    peer.instanceCount = instanceCount == 5 and 4 or instanceCount + 1
    local resized, resizedChanged = observe(route, roster)
    check(resized.count == peer.instanceCount and resizedChanged)
    peer.instanceCount = instanceCount

    sender:buffs(sender:drink())
    expect(sender.warnings, banner(senderName))
    expect(sender.sounds, 8959)
    local start = check(sender.markers[1]):match("^INSTANCE_CHAT (D3:%x+:0)$")
    local id = check(start):match("^D3:(%x+):0$")
    local messages = {}
    if home then
        peer:receive(start, senderName, home)
        peer:receive(start, homeName, "INSTANCE_CHAT")
        expect(peer.warnings)
        if index > 12 then
            peer:receive("D3:a1", homeName, home)
            messages[1] = banner(homeName)
        end
    end
    for _ = 1, random(4) do peer:receive(start, senderName, "INSTANCE_CHAT") end
    messages[#messages + 1] = banner(senderName)
    client.expectAudibleBanners(peer, unpack(messages))
    peer:event("GROUP_ROSTER_UPDATE")

    sender:nextFrame()
    sender:event("PLAYER_STARTED_MOVING")
    local finish = "F1:" .. id
    if text then expect(sender.chat, route .. " " .. client.hold, route .. " " .. client.done)
    else expect(sender.chat) end
    expect(sender.markers, "INSTANCE_CHAT " .. start, "INSTANCE_CHAT " .. finish)
    if home then peer:receive(finish, senderName, home) end
    for _ = 1, random(4) do peer:receive(finish, senderName, "INSTANCE_CHAT") end
    messages[#messages + 1] = doneBanner(senderName)
    if home and index > 12 then
        peer:receive("F1:a1", homeName, home)
        messages[#messages + 1] = doneBanner(homeName)
    end
    client.expectAudibleBanners(peer, unpack(messages))
    check(sender.blockedCalls == 0 and peer.blockedCalls == 0)
end)

property("regular party senders can hide their own banner without changing delivery", 32, function(random, index)
    -- False turns sharing off, so there is no send result to vary.
    local result = ({ 0, 3, 5, false })[(index - 1) % 4 + 1]
    local send = result ~= false
    local showOthers = math.floor((index - 1) / 4) % 2 == 0
    local text = (index - 1) % 16 < 8
    local showOwn = index <= 16
    local name = "Mira" .. random(999)
    local count = 1 + random(4)
    local w = client.new({ shareHold = send, shareDone = send, groupHold = showOthers, groupDone = showOthers,
        ownHold = showOwn, ownDone = showOwn, breaksEnabled = text }, function(world)
        world.roster.player = { name }
        world.api.GetNumGroupMembers = function() return count end
        for slot = 1, count - 1 do world.roster["party" .. slot] = { "Member" .. slot } end
    end)
    local attempts = client.captureSends(w, { result })
    local drink = w:drink()
    w:buffs(drink)
    local function localOutput(finished)
        if showOwn then
            client.expectAudibleBanners(w, banner(name), finished and doneBanner(name) or nil)
        else
            expect(w.warnings)
            expect(w.sounds)
        end
    end
    localOutput()
    w:advance(1)
    local marker = send and check(attempts[1]):match("^PARTY (D3:%x+:0)$")
    if send then
        check(marker)
        local start = "PARTY " .. marker
        if result == 3 then expect(attempts, start, start)
        else expect(attempts, start) end
        if result == 5 then expect(w.markers)
        else expect(w.markers, start) end
        for _ = 1, random(4) do w:receive(marker, name, "PARTY") end
    else
        expect(attempts)
        expect(w.markers)
    end
    w:buffs(drink)
    w:event("GROUP_ROSTER_UPDATE")
    localOutput()
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    if text then expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
    else expect(w.chat) end
    if send and result == 5 then
        check(#w.markers == 1 and w.markers[1]:match("^PARTY F2:%x+$"))
    elseif send then
        expect(w.markers, "PARTY " .. marker, "PARTY F1:" .. marker:match("^D3:(%x+):0$"))
    else
        expect(w.markers)
    end
    localOutput(true)
    check(w.blockedCalls == 0)
end)

local zones = {
    { "none", "bannerOpenWorld", "PARTY" },
    { "party", "bannerDungeons", "PARTY" },
    { "raid", "bannerRaids", "RAID" },
}
property("plain D2/D3 banners, recipient settings and per-sender interval", 24, function(random, index)
    local version = index % 2 == 0 and "D3" or "D2"
    local suffix = math.floor((index - 1) / 2) % 2 == 0 and ":0" or ":3600"
    local sound = math.floor((index - 1) / 4) % 2 == 0
    local zone, toggle, route = unpack(zones[math.floor((index - 1) / 8) % 3 + 1])
    local w = client.new({ holdSound = sound }, function(world)
        world.zone, world.group = zone, route
    end)
    local expected, sounds = {}, {}
    local function record(name, audible)
        expected[#expected + 1] = banner(name)
        if audible then sounds[#sounds + 1] = 8959 end
    end
    local id = ("ab%x"):format(random(4095))
    for _, name in ipairs({ "Lin", "Paz Other" }) do
        w:receive(version .. ":" .. id:upper() .. suffix, name:upper())
        record(name, sound)
        for n = 1, 100 do
            w:receive(("%s:%x:0"):format(n % 2 == 0 and "D3" or "D2", n), name)
        end
    end
    w:advance(10)
    w:receive("F1:" .. id, "Lin")
    expected[#expected + 1] = doneBanner("Lin")
    sounds[#sounds + 1] = 8959
    w:advance(10)
    w:receive("D2:b2:21", "Lin")
    record("Lin", sound)
    w:advance(10)
    for _, gate in ipairs({ toggle, "bannersEnabled" }) do
        w:set(gate, false)
        w:receive("D3:c3:8", "Lin")
        w:receive("F1:c3", "Lin")
        expect(w.warnings, unpack(expected))
        expect(w.sounds, unpack(sounds))
        w:set(gate, true)
    end
    w:set("holdSound", false)
    w:receive("D3:c3:8", "Lin")
    record("Lin", false)
    w:advance(10)
    w:set("holdSound", true)
    w:receive("D3:d4", "Lin")
    record("Lin", true)
    expect(w.warnings, unpack(expected))
    expect(w.sounds, unpack(sounds))
    expect(w.printed)
    check(not w.otherAuraRead)
end)

property("access actions, minimap and compartment", 12, function(random, index)
    local w = client.new()
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local entry = w.api.AddonCompartmentFrame.registeredAddons[1]
    local enabled, showAfterReload = true, true
    local printed, opened = {}, {}
    for step = 1, 24 do
        local action = step == 1 and (index - 1) % 6 + 1 or random(6)
        if action == 1 then
            showAfterReload = not showAfterReload
            w:set("showCompartment", showAfterReload)
        elseif action == 2 then
            icon:GetScript("OnClick")(icon, "LeftButton")
            opened[#opened + 1] = w.option.id
        elseif action == 3 then
            entry.func(nil, { buttonName = "LeftButton" })
            opened[#opened + 1] = w.option.id
        else
            if action == 4 then icon:GetScript("OnClick")(icon, "RightButton")
            elseif action == 5 then entry.func(nil, { buttonName = "RightButton" })
            else w.api.SlashCmdList.HTP("  ToGgLe  ") end
            enabled = not enabled
            printed[#printed + 1] = enabled and noticePrefix .. "Back on.|r"
                or noticePrefix .. "Paused. If you announced a break in chat, your group can still get a Done"
                    .. " or Interrupted chat message.|r"
        end
        check(w.api.HoldThePullCharDB.enabled == enabled)
        check(w.option.settings.showCompartment:GetValue() == showAfterReload)
        check(#w.api.AddonCompartmentFrame.registeredAddons == 1 and icon:IsShown())
        expect(w.openedCategories, unpack(opened))
        expect(w.printed, unpack(printed))
    end
end)

test("Break Chat Line keeps its opening visible while editing, clearing and resetting the suffix", function()
    local w = client.new()
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local editor = row.Editor
    local prefix = check(row.HoldPrefix, "missing fixed opening")
    check(prefix.font == "ChatFontNormal" and prefix.wrap == false and prefix.justify == "LEFT")
    check(prefix.layer == "ARTWORK" or prefix.layer == "OVERLAY")
    local anchor, width = editor.LEFT, editor.width
    local function checkLine(suffix)
        check(prefix.shown and editor.LEFT == anchor and editor.width == width)
        check(prefix.text == (suffix == "" and "Hold the pull." or "Hold the pull,"))
        check(editor:GetText() == suffix)
    end
    checkLine("eating/drinking.")
    editor:SetFocus()
    editor:TypeText("wait for mana.")
    checkLine("wait for mana.")
    editor:ClearFocus()
    check(row:GetSetting():GetValue() == "Hold the pull, wait for mana.")
    editor:SetFocus()
    editor:TypeText("")
    checkLine("")
    editor:ClearFocus()
    checkLine("")
    w:buffs(w:drink())
    expect(w.chat, "PARTY Hold the pull.")
    row.Reset:Click()
    checkLine("eating/drinking.")
    check(row:GetSetting():GetValue() == client.hold)
end)

test("Break Chat Line hides the opening during a full-line paste without moving the editor", function()
    local w = client.new({ message = "Hold the pull. Eating or drinking." })
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local editor, prefix = row.Editor, row.HoldPrefix
    editor:SetFocus()
    editor:ClearFocus()
    check(prefix.shown and prefix.text == "Hold the pull." and editor:GetText() == "Eating or drinking.")
    check(row:GetSetting():GetValue() == "Hold the pull. Eating or drinking.")

    local anchor, width = editor.LEFT, editor.width
    local paste = "  Hold the pull, wait for mana."
    editor:SetFocus()
    editor:TypeText(paste)
    check(editor.focused and not prefix.shown and editor:GetText() == paste)
    check(editor.LEFT == anchor and editor.width == width)
    editor:ClearFocus()
    check(prefix.shown and prefix.text == "Hold the pull," and editor:GetText() == "wait for mana.")
    check(row:GetSetting():GetValue() == "Hold the pull, wait for mana.")
    row.Reset:Click()
    check(prefix.shown and prefix.text == "Hold the pull," and editor:GetText() == "eating/drinking.")
end)

test("Break Chat Line dims the fixed opening along with the disabled editor", function()
    local w = client.new()
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    for _, enabled in ipairs({ true, false, true }) do
        w:set("meals", enabled)
        row:EvaluateState()
        local color = enabled and w.api.HIGHLIGHT_FONT_COLOR or w.api.GRAY_FONT_COLOR
        expect(row.HoldPrefix.color, color:GetRGB())
        check(row.HoldPrefix.shown and row.HoldPrefix.font == "ChatFontNormal")
        check(row.Editor.enabled == enabled and row.Reset.enabled == enabled)
    end
end)

test("reused message rows reserve the measured opening width only for Break Chat Line", function()
    local w = client.new()
    local group = settings.findRow(w.option, "Break Chat Line")
    local widths = { ["Hold the pull,"] = 0, ["Hold the pull."] = 0 }
    local row = settings.createMessageRow(w.api, group, widths)
    local editor, prefix = row.Editor, row.HoldPrefix
    local function point(anchor, relative, side, x)
        check(anchor[1] == relative and anchor[2] == side and anchor[3] == x and anchor[4] == 0)
    end
    local function checkLayout(width)
        point(row.Text.RIGHT, row, "LEFT", 187)
        point(row.Tooltip.BOTTOMRIGHT, row, "BOTTOMLEFT", 197)
        point(row.Reset.LEFT, editor, "RIGHT", 10)
        check(row.Reset.width == 65)
        if width then
            check(row.HoldPrefix == prefix and prefix.shown and prefix.text == "Hold the pull,")
            point(prefix.LEFT, row, "LEFT", 203)
            check(prefix.width == width and editor.width == 336 - width - 10)
            point(editor.LEFT, prefix, "RIGHT", 10)
        else
            check(prefix.shown == false and prefix.text == "" and editor.width == 336)
            point(editor.LEFT, row, "LEFT", 203)
        end
    end
    check(prefix.width == nil)
    widths["Hold the pull,"], widths["Hold the pull."] = 81, 84.25
    editor:OnShow()
    checkLayout(85)
    widths["Hold the pull,"] = 91.5
    for _, name in ipairs({ "Done Chat Line", "Interrupted Chat Line", "Out of Mana Chat Line" }) do
        editor:SetFocus()
        row:Release()
        check(not editor.focused)
        check(not editor.shown and not row.Reset.shown, "released chat controls are still visible")
        checkLayout()
        settings.findRow(w.option, name):InitFrame(row)
        check(editor.shown and row.Reset.shown)
        checkLayout()
        check(editor:GetText() == row:GetSetting():GetValue())
        row:Release()
        group:InitFrame(row)
        check(editor.shown and row.Reset.shown)
        checkLayout(92)
        check(editor:GetText() == "eating/drinking.")
    end
end)

local function control(w, key)
    local setting = check(w.option.settings[key], key)
    for _, row in ipairs(w.option.rows) do
        if row.setting == setting or row.data and row.data.setting == setting then return row end
    end
    error("Missing control for " .. key)
end

local function available(w, key)
    local row = control(w, key)
    return not row.predicate or row.predicate()
end

local function trackEnabled(w, key)
    local row = control(w, key)
    local function refresh() row.enabled = row.predicate() end
    for variable in pairs(row.evaluateOn) do w.api.Settings.SetOnValueChangedCallback(variable, refresh) end
    refresh()
    return row
end

test("Done and Interrupted follow meal announcements without losing custom lines", function()
    local w = client.new({ doneMessage = "Ready now.", interruptedMessage = "In combat." })
    local rows = {}
    for _, key in ipairs({ "ready", "announceInterrupted", "doneMessage", "interruptedMessage" }) do
        rows[key] = trackEnabled(w, key)
    end
    for _, enabled in ipairs({ false, true }) do
        w:set("meals", enabled)
        for key, row in pairs(rows) do check(row.enabled == enabled, key) end
        check(w.addon.profile.doneMessage == "Ready now." and w.addon.profile.interruptedMessage == "In combat.")
    end
end)

test("Works In leaves each location usable when the last one is cleared", function()
    local w = client.new({ meals = true, ready = true, announceInterrupted = true, announceOutOfMana = true,
        keepMarkIcons = true, tankMarker = 8 })
    for feature, locations in pairs({
        breaksEnabled = { "dungeons", "raids", "openWorld" },
        bannersEnabled = { "bannerDungeons", "bannerRaids", "bannerOpenWorld" },
        thankBuffers = { "thankDungeons", "thankRaids", "thankOpenWorld" },
        tankHealerMarks = { "markDungeons", "markRaids", "markOpenWorld" },
    }) do
        w:set(feature, true)
        for _, key in ipairs(locations) do w:set(key, false) end
        check(available(w, feature), feature)
        for _, key in ipairs(locations) do check(available(w, key), key) end
    end
    local restore = settings.findRow(w.option, w.addon.strings.enUS.restoreMarks)
    local show = settings.createButtonRow(w.api, restore)
    restore:InitFrame(show)
    local marks = { restoreMarks = show.Button }
    for _, key in ipairs({ "tankMarker", "healerMarker", "keepMarkIcons" }) do marks[key] = trackEnabled(w, key) end
    local function checkMarks(enabled, change)
        for key, row in pairs(marks) do check(row.enabled == enabled, key .. " after " .. change) end
    end
    checkMarks(false, "clearing every location")
    for _, enabled in ipairs({ false, true }) do
        w:set("raids", enabled)
        for _, key in ipairs({ "meals", "message", "ready", "doneMessage", "announceInterrupted",
            "interruptedMessage", "announceOutOfMana", "outOfManaMessage" }) do
            check(available(w, key) == enabled, key)
        end
        for _, key in ipairs({ "markDungeons", "markRaids", "markOpenWorld" }) do
            w:set(key, true)
            checkMarks(true, key)
            w:set("tankHealerMarks", enabled)
            checkMarks(enabled, "tankHealerMarks")
            w:set("tankHealerMarks", true)
            checkMarks(true, "tankHealerMarks")
            w:set(key, false)
            checkMarks(false, key)
        end
    end
    local db = w.addon.profile
    check(db.announceOutOfMana and db.keepMarkIcons and db.tankMarker == 8)
end)

test("Works In gates all banner sounds and only Hold keeps its sound for previews", function()
    local w = client.new({ bannersEnabled = true, bannerDungeons = true, bannerRaids = false,
        bannerOpenWorld = false, manaSound = true })
    local kinds = { "Hold", "Done", "Interrupted", "Mana" }
    for _, enabled in ipairs({ true, false, true }) do
        w:set("bannerDungeons", enabled)
        for _, kind in ipairs(kinds) do
            for _, prefix in ipairs({ "own", "share", "group" }) do
                check(available(w, prefix .. kind) == enabled, prefix .. kind)
            end
            check(available(w, kind:lower() .. "Sound") == enabled, kind)
        end
    end
    for _, kind in ipairs(kinds) do
        local sound = trackEnabled(w, kind:lower() .. "Sound")
        w:set("own" .. kind, false)
        w:set("group" .. kind, false)
        check(sound.enabled == (kind == "Hold"), kind)
        w:set("share" .. kind, false)
        for _, prefix in ipairs({ "own", "group" }) do
            w:set(prefix .. kind, true)
            check(sound.enabled, prefix .. kind)
            w:set(prefix .. kind, false)
            check(sound.enabled == (kind == "Hold"), prefix .. kind)
        end
    end
    check(w.addon.profile.manaSound and not w.addon.profile.groupMana)
end)

test("Preview Banner offers a private demo with no Works In locations or with banners off", function()
    local w = client.new({ bannersEnabled = true, bannerDungeons = false, bannerRaids = false,
        bannerOpenWorld = false, holdSound = true })
    local preview = settings.findRow(w.option, "Preview Banner")
    local help = preview:GetTooltip()
    check(help:find("demo", 1, true) and help:find("banners off", 1, true) and help:find("Works In", 1, true))
    for _, enabled in ipairs({ true, false }) do
        w:set("bannersEnabled", enabled)
        check(not preview.predicate or preview.predicate())
        preview.buttonClick()
    end
    expect(w.warnings, banner("Mira"), banner("Mira"))
    expect(w.sounds, 8959, 8959)
    expect(w.chat)
    expect(w.markers)
end)

test("Warriors and Rogues can receive mana banners and choose their sound without losing saved alerts", function()
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = client.new({ breaksEnabled = true, openWorld = true, bannersEnabled = true, bannerRaids = true,
            announceOutOfMana = true, outOfManaMessage = "Need mana.", ownMana = true, shareMana = true,
            watchedSpell = "Lesser Heal" }, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        for _, key in ipairs({ "announceOutOfMana", "outOfManaMessage", "ownMana", "shareMana", "watchedSpell" }) do
            check(not available(w, key), class .. " " .. key)
        end
        local sound = trackEnabled(w, "manaSound")
        for _, enabled in ipairs({ false, true }) do
            w:set("groupMana", enabled)
            check(available(w, "groupMana") and sound.enabled == enabled, class)
            w:receive("M1:a1", "Lin")
            expect(w.warnings, enabled and "Lin is out of mana." or nil)
            expect(w.sounds, enabled and 8959 or nil)
        end
        w:set("manaSound", false)
        w:receive("M1:a2", "Lin")
        expect(w.warnings, "Lin is out of mana.", "Lin is out of mana.")
        expect(w.sounds, 8959)
        local db = w.addon.profile
        check(db.announceOutOfMana and db.ownMana and db.shareMana, class)
        check(db.outOfManaMessage == "Need mana." and w.api.HoldThePullCharDB.watchedSpell == "Lesser Heal", class)
    end
end)

test("Mana Check Spell follows outgoing chat and banner alerts across Works In changes", function()
    local w = client.new({ breaksEnabled = true, dungeons = false, raids = false, openWorld = false,
        bannersEnabled = true, bannerDungeons = false, bannerRaids = false, bannerOpenWorld = false,
        announceOutOfMana = true, ownMana = true, shareMana = true, groupMana = true, manaSound = true,
        watchedSpell = "Flash Heal" })
    local spell = settings.findRow(w.option, "Mana Check Spell")
    local enabled = spell.predicate()
    check(not enabled)
    local function change(key, value, expected)
        w:set(key, value)
        if spell.evaluateOn[w.option.settings[key]:GetVariable()] then enabled = spell.predicate() end
        check(enabled == expected, key)
    end
    for _, key in ipairs({ "dungeons", "raids", "openWorld", "bannerDungeons", "bannerRaids", "bannerOpenWorld" }) do
        change(key, true, true)
        change(key, false, false)
    end
    change("openWorld", true, true)
    change("breaksEnabled", false, false)
    change("bannerRaids", true, true)
    change("ownMana", false, true)
    change("shareMana", false, false)
    change("ownMana", true, true)
    change("bannersEnabled", false, false)
    change("breaksEnabled", true, true)
    change("announceOutOfMana", false, false)
    change("bannersEnabled", true, true)
    change("ownMana", false, false)
    change("shareMana", true, true)
    check(w.api.HoldThePullCharDB.watchedSpell == "Flash Heal")
end)

property("chat line hover follows combat drafts", 12, function(random)
    local function line() return ("Wait for %d mana. "):format(random(999)):rep(random(10)):sub(1, -2) end
    local saved, changed, draft = line(), line(), line()
    local w = client.new({ message = saved })
    local init = settings.findRow(w.option, "Break Chat Line")
    local function preview(row, message)
        local text
        w.api.Settings.InitTooltip = function(_, body) text = body end
        row.tooltipFunc()
        check(text == init.data.tooltip .. "\n\nHold the pull, " .. message)
    end
    local recycled = settings.createMessageRow(w.api, init)
    recycled:Release()
    w:set("message", "Hold the pull, " .. changed)
    client.setCombat(w, true)
    local fresh = settings.createMessageRow(w.api, init)
    preview(fresh, changed)
    fresh:Release()
    recycled:Init(init)
    recycled.Editor:SetFocus()
    preview(recycled, changed)
    recycled.Editor:TypeText("|cffffffff" .. draft .. "|r")
    preview(recycled, draft)
    recycled:Release()
    fresh:Init(init)
    preview(fresh, draft)
    for _, edit in ipairs({ changed, draft }) do
        fresh.Editor:SetFocus()
        fresh.Editor:TypeText(edit)
        fresh.Editor:ClearFocus()
        preview(fresh, edit)
    end
    client.setCombat(w, false)
    check(fresh:GetSetting():GetValue() == "Hold the pull, " .. draft)
    preview(fresh, draft)
end)

local function breakClient(home, homeID, count, name, other, previous)
    local w = client.new(previous and client.copySave(previous.api.HoldThePullDB) or {
        breaksEnabled = false, groupHold = false, groupDone = false,
    }, function(world)
        world.group = home
        world.roster.player, world.roster.party1 = { name }, { other }
        world.roster.raid1, world.roster.raid2 = world.roster.player, world.roster.party1
        world.homeNames = { other }
        for slot = 2, count - 1 do world.roster["party" .. slot] = { "Member" .. slot } end
        world.api.IsInGroup = function(category) return category ~= 2 or world.inFinder == true end
        world.api.IsInRaid = function(category) return category ~= 2 and home == "RAID" end
        world.api.GetNumGroupMembers = function(category) return category == 2 and count or 2 end
        if previous then
            world.reloading, world.inFinder, world.zone = true, true, "party"
            world.now, world.serverNow = previous.now, previous.serverNow
            world.locked = previous.locked
        end
    end)
    w:event("GROUP_JOINED", 1, homeID)
    return w
end

local function enterFinder(w, instanceID)
    w.inFinder, w.zone = true, "party"
    w:event("GROUP_JOINED", 2, instanceID)
end

local function breakPackets(w, channel)
    local payload = check(w.markers[1]):match("^" .. channel .. " (D3:%x+:0)$")
    local id = check(payload):match("^D3:(%x+):0$")
    return payload, "F1:" .. id
end

local function splitBreak(random, home, result, audience, order)
    local homeID, instanceID = "Home-" .. random(9999), "Instance-" .. random(9999)
    local count, senderName, peerName = 2 + random(3), "Mira" .. random(999), "Lin" .. random(999)
    local sender = breakClient(home, homeID, count, senderName, peerName)
    local peer = breakClient(home, homeID, count, peerName, senderName)
    peer:set("groupHold", true)
    peer:set("groupDone", true)
    local warning, done = banner(senderName), doneBanner(senderName)
    local peerWarnings, senderWarnings = {}, {}
    local function deliver(payload, channel, shown)
        if shown then peerWarnings[#peerWarnings + 1] = shown end
        for copy = 1, 1 + random(4) do
            peer:receive(payload, copy % 2 == 0 and senderName:upper() or senderName, channel)
            client.expectAudibleBanners(peer, unpack(peerWarnings))
        end
    end
    local function expectLocalBanner(message)
        senderWarnings[#senderWarnings + 1] = message
        client.expectAudibleBanners(sender, unpack(senderWarnings))
    end

    sender:buffs(sender:drink(1))
    local homeHold, homeDone = breakPackets(sender, home)
    sender:receive(homeHold, senderName, home)
    expectLocalBanner(warning)
    deliver(homeHold, home, warning)
    sender:advance(1 / 8)
    peer:advance(1 / 8)
    sender:buffs()
    expectLocalBanner(done)
    expect(sender.chat)
    expect(sender.markers, home .. " " .. homeHold, home .. " " .. homeDone)
    sender.markers = {}
    enterFinder(sender, instanceID)
    enterFinder(peer, instanceID)
    deliver(homeHold, "INSTANCE_CHAT")
    sender:set("breaksEnabled", true)

    local attempts = client.captureSends(sender, { result })
    local start = sender.now
    sender:buffs(sender:drink(2))
    local attempt = check(attempts[1])
    expectLocalBanner(warning)
    expect(sender.chat, home .. " " .. client.hold)
    expect(attempts, attempt)
    if result == 0 then expect(sender.markers, attempt) else expect(sender.markers) end
    sender:nextFrame()
    peer:nextFrame()
    local expectedAttempts = { attempt }
    if result == 0 then
        expect(attempts.times, start)
    else
        expectedAttempts[2] = attempt
        expect(attempts.times, start, sender.now)
    end
    expect(attempts, unpack(expectedAttempts))
    expect(sender.chat, home .. " " .. client.hold)
    expect(sender.markers, attempt)
    local instanceHold, instanceDone = breakPackets(sender, "INSTANCE_CHAT")
    sender:set("groupHold", true)
    sender:set("groupDone", true)
    sender:receive(instanceHold, senderName, "INSTANCE_CHAT")
    client.expectAudibleBanners(sender, unpack(senderWarnings))
    deliver(instanceHold, home)
    if order ~= "finish first" then deliver(instanceHold, "INSTANCE_CHAT", warning) end
    local gap = (random(8) - 1) / 8
    sender:advance(gap)
    peer:advance(gap)

    sender.locked = client.secret
    sender:event("PLAYER_STARTED_MOVING")
    expectLocalBanner(done)
    local sent, chat = { attempt }, { home .. " " .. client.hold }
    expect(sender.chat, unpack(chat))
    expect(sender.markers, attempt)
    expect(attempts, unpack(expectedAttempts))
    local instanceReplaced = audience == "new instance" or audience == "new roster"
    local homeReplaced = audience == "new home"
    if audience == "recover roster" or audience == "new roster" then
        sender:event("PLAYER_LOGOUT")
        check(sender.blockedCalls == 0)
        sender = breakClient(home, homeID, count, senderName, peerName, sender)
        client.captureSends(sender, {}, attempts)
        sender.roster.party2 = audience == "new roster" and { "Replacement" } or nil
        sent, chat, senderWarnings = {}, {}, {}
    elseif audience == "new instance" then
        enterFinder(sender, instanceID .. "-next")
    elseif homeReplaced then
        sender:event("GROUP_JOINED", 1, homeID .. "-next")
    end
    if order == "peer reload" then
        peer:event("PLAYER_LOGOUT")
        check(peer.blockedCalls == 0)
        peer = breakClient(home, homeID, count, peerName, senderName, peer)
        enterFinder(peer, instanceID)
        peerWarnings = {}
    end
    if audience == "new roster" then peer.roster.party2 = { "Replacement" } end
    if instanceReplaced then enterFinder(peer, instanceID .. "-next") end
    if homeReplaced then peer:event("GROUP_JOINED", 1, homeID .. "-next") end

    sender.locked = false
    local finishLine = "INSTANCE_CHAT " .. instanceDone
    if audience == "same instance" or homeReplaced then
        sent[#sent + 1], expectedAttempts[#expectedAttempts + 1] = finishLine, finishLine
    end
    if not homeReplaced then chat[#chat + 1] = home .. " " .. client.done end
    sender:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(sender.markers, unpack(sent))
    expect(attempts, unpack(expectedAttempts))
    if audience == "recover roster" then
        sent[#sent + 1], expectedAttempts[#expectedAttempts + 1] = finishLine, finishLine
    end
    sender.roster.party2 = { "Member2" }
    sender:event("GROUP_ROSTER_UPDATE")
    expect(sender.markers, unpack(sent))
    expect(attempts, unpack(expectedAttempts))
    sender:advance(1)
    peer:advance(1)
    sender:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(sender.markers, unpack(sent))
    expect(attempts, unpack(expectedAttempts))
    expect(sender.chat, unpack(chat))
    client.expectAudibleBanners(sender, unpack(senderWarnings))
    deliver(homeDone, "INSTANCE_CHAT")
    local finish
    if instanceReplaced then
        deliver(instanceHold, "INSTANCE_CHAT")
    else
        finish = check(sender.markers[#sent]):match("^INSTANCE_CHAT (F1:%x+)$")
        deliver(finish, home)
        deliver(finish, "INSTANCE_CHAT", done)
    end
    deliver(homeDone, home, not homeReplaced and done or nil)
    if finish then
        deliver(instanceHold, "INSTANCE_CHAT")
        deliver(finish, "INSTANCE_CHAT")
    end
    deliver(homeDone, home)
    check(sender.blockedCalls == 0 and peer.blockedCalls == 0)
end

for _, home in ipairs({ "PARTY", "RAID" }) do
    for _, result in ipairs({ 0, 3 }) do
        for _, audience in ipairs({ "same instance", "recover roster", "new instance", "new roster", "new home" }) do
            for _, order in ipairs({ "ordered", "finish first", "peer reload" }) do
                local name = ("split break %s result=%d audience=%s order=%s"):format(home, result, audience, order)
                property(name, 1, function(random) splitBreak(random, home, result, audience, order) end)
            end
        end
    end
end

report("Group properties (seed " .. seed .. ")", 198)
