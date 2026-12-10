local client = dofile("tests/client.lua")
local generator = dofile("tests/generator.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local expect, check = client.expect, client.assert
local seed = os.getenv("HTP_TEST_SEED") or "1729"
local seeds = generator()

local function property(name, cases, run)
    for index = 1, cases do
        local random = generator(seeds(1000000))
        test(("%s seed=%s case=%d"):format(name, seed, index), function() run(random, index) end)
    end
end

local function banner(name)
    return "Hold the pull. " .. name .. " is eating or drinking."
end

-- PR #3. Deliver the sender's actual wire messages to a second client.
property("2238ce3 distinct breaks / 2fea723 completed or replaced Hold", 16, function(random, index)
    local route = index % 2 == 0 and "RAID" or "PARTY"
    local chat = math.floor((index - 1) / 2) % 2 == 0
    local long = math.floor((index - 1) / 4) % 2 == 0
    local home = "Party-" .. random(9999)
    local sender = client.new({ partyChat = chat, raidChat = chat, chatTime = false, bannerCountdown = false },
        function(w) w.group = route end)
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
    sender:buffs(sender:drink())
    local first = marker(1)
    receive(first)
    local duration = long and 10 + random(50) or random(7) / 8
    sender:advance(duration)
    peer:advance(duration)
    sender:buffs()
    local messages, warning = { banner("Mira") }, banner("Mira")
    local firstID = check(first:match("^D3:(%x+):0$"))
    if chat then
        expect(sender.chat, route .. " " .. client.hold, route .. " " .. client.done)
        expect(sender.markers, route .. " " .. first)
    else
        check(marker(2) == "F1:" .. firstID)
        receive(marker(2))
        messages[#messages + 1] = client.done
    end
    receive(first)
    expect(peer.warnings, unpack(messages))
    expect(peer.sounds, 8959)
    local gap = random(24) / 8
    sender:advance(gap)
    peer:advance(gap)
    sender:set(route == "PARTY" and "partyChat" or "raidChat", false)
    sender:buffs(sender:drink(2))
    local second = marker(chat and 2 or 3)
    local secondID = check(second:match("^D3:(%x+):0$"))
    check(secondID ~= firstID)
    receive(second)
    receive(first)
    receive("F1:" .. firstID)
    sender:nextFrame()
    sender:buffs()
    local finish = marker(#sender.markers)
    check(finish == "F1:" .. secondID)
    receive(finish)
    receive(second)
    receive(finish)
    messages[#messages + 1] = warning
    messages[#messages + 1] = client.done
    expect(peer.warnings, unpack(messages))
    expect(peer.sounds, 8959, 8959)
end)

property("native Hold follows raid rank and opt-in, and Done prefers ordinary raid chat", 24, function(random, index)
    local rank = ({ "leader", "assist", "member" })[(index - 1) % 3 + 1]
    local external = math.floor((index - 1) / 3) % 2 == 0
    local route = math.floor((index - 1) / 6) % 2 == 0 and "RAID" or "PARTY"
    local optedIn = index <= 12
    local w = client.new({ raidWarning = optedIn, bannerCountdown = false, chatTime = false }, function(world)
        world.group, world[rank] = route, true
    end)
    if external then
        w:raidWarning("Pulling.")
        w:advance((random(32) - 1) / 8)
    end
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    local native = route == "RAID" and rank ~= "member" and optedIn
    expect(w.chat, (native and "RAID_WARNING" or route) .. " " .. client.hold, route .. " " .. client.done)
    if native then expect(w.markers)
    else check(#w.markers == 1 and w.markers[1]:match("^" .. route .. " D3:%x+:0$")) end
    check(w.blockedCalls == 0)
end)

local zones = { { "none", "openWorld", "PARTY" }, { "party", "dungeons", "PARTY" }, { "raid", "raids", "RAID" } }
property("a8832e6 D2/D3 estimate, recipient settings and per-sender interval", 48, function(random, index)
    local version = index % 2 == 0 and "D3" or "D2"
    local countdown, sound = math.floor((index - 1) / 2) % 2 == 0, math.floor((index - 1) / 4) % 2 == 0
    local zone, toggle, route = unpack(zones[math.floor((index - 1) / 8) % 3 + 1])
    local renderer = index <= 24
    local w = client.new({ bannerCountdown = countdown, sound = sound }, function(world)
        world.zone, world.group = zone, route
        if not renderer then world.api.RaidWarningUtil = nil end
    end)
    local messages = renderer and w.warnings or w.printed
    local prefix = renderer and "" or "[HoldThePull] "
    local expected, sounds = {}, {}
    local function record(name, seconds, audible)
        local text = banner(name)
        if seconds then text = text:sub(1, -2) .. ", ready in about " .. seconds .. "s." end
        expected[#expected + 1] = prefix .. text
        if audible then sounds[#sounds + 1] = 8959 end
    end
    local id = ("ab%x"):format(random(4095))
    for _, name in ipairs({ "Lin", "Paz Other" }) do
        local eta = random(3600)
        w:receive(version .. ":" .. id:upper() .. ":" .. eta, name:upper())
        record(name, countdown and version == "D3" and eta, sound)
        for n = 1, 100 do
            w:receive(("%s:%x:0"):format(n % 2 == 0 and "D3" or "D2", n), name)
        end
    end
    w:advance(10)
    w:receive("F1:" .. id, "Lin")
    expected[#expected + 1] = prefix .. client.done
    w:advance(10)
    w:receive("D2:b2:21", "Lin")
    record("Lin", false, sound)
    w:advance(10)
    for _, gate in ipairs({ toggle, "showBanners" }) do
        w:set(gate, false)
        w:receive("D3:c3:8", "Lin")
        w:receive("F1:c3", "Lin")
        expect(messages, unpack(expected))
        expect(w.sounds, unpack(sounds))
        w:set(gate, true)
    end
    w:set("sound", false)
    w:set("bannerCountdown", false)
    w:receive("D3:c3:8", "Lin")
    record("Lin", false, false)
    w:advance(10)
    w:set("sound", true)
    w:receive("D3:d4:8", "Lin")
    record("Lin", false, true)
    expect(messages, unpack(expected))
    expect(w.sounds, unpack(sounds))
    expect(renderer and w.printed or w.warnings)
    check(not w.otherAuraRead)
end)

property("a556895 access actions / a8832e6 minimap and compartment", 12, function(random, index)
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
            printed[#printed + 1] = "[HoldThePull] New alerts are " .. (enabled and "on." or "off.")
        end
        check(w.option.settings.enabled:GetValue() == enabled)
        check(w.option.settings.showCompartment:GetValue() == showAfterReload)
        check(#w.api.AddonCompartmentFrame.registeredAddons == 1 and icon:IsShown())
        expect(w.openedCategories, unpack(opened))
        expect(w.printed, unpack(printed))
    end
end)

property("4c9e6d1 chat line hover follows combat drafts", 12, function(random)
    local function line() return ("Wait for %d mana. "):format(random(999)):rep(random(10)):sub(1, -2) end
    local saved, changed, draft = line(), line(), line()
    local w = client.new({ message = saved })
    local init = settings.findRow(w.option, "Group Chat Line")
    local function preview(row, message)
        local text
        w.api.Settings.InitTooltip = function(_, body) text = body end
        row.tooltipFunc()
        check(text == init.data.tooltip .. "\n\nHold the pull. " .. message)
    end
    local recycled = settings.createMessageRow(w.api, init)
    recycled:Release()
    w:set("message", "Hold the pull. " .. changed)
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
    client.setCombat(w, false)
    preview(fresh, draft)
end)

report("Group properties (seed " .. seed .. ")", 112)
