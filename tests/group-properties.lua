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

property("dungeon finder banners stay with the instance audience", 24, function(random, index)
    local home = ({ false, "PARTY", "RAID" })[(index - 1) % 3 + 1]
    local text = math.floor((index - 1) / 3) % 2 == 0
    local instanceCount = 1 + random(4)
    local homeCount = instanceCount == 2 and 3 or 2
    local senderName, peerName, homeName = "Mira" .. random(999), "Lin" .. random(999), "Nox" .. random(999)
    local instanceID = "Instance-" .. random(9999)
    local function join(name, member)
        local w = client.new({ partyChat = text, raidChat = text, chatTime = false, bannerCountdown = false },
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
    local start = check(sender.markers[1]):match("^INSTANCE_CHAT (D3:%x+:0)$")
    local id = check(start):match("^D3:(%x+):0$")
    local messages, sounds = {}, {}
    if home then
        peer:receive(start, senderName, home)
        peer:receive(start, homeName, "INSTANCE_CHAT")
        expect(peer.warnings)
        if index > 12 then
            peer:receive("D3:a1:0", homeName, home)
            messages[1], sounds[1] = banner(homeName), 8959
        end
    end
    for _ = 1, random(4) do peer:receive(start, senderName, "INSTANCE_CHAT") end
    messages[#messages + 1], sounds[#sounds + 1] = banner(senderName), 8959
    expect(peer.warnings, unpack(messages))
    expect(peer.sounds, unpack(sounds))
    peer:event("GROUP_ROSTER_UPDATE")

    sender:nextFrame()
    sender:event("PLAYER_STARTED_MOVING")
    local finish = "F1:" .. id
    if text then expect(sender.chat, route .. " " .. client.hold, route .. " " .. client.done)
    else expect(sender.chat) end
    if text and not home then
        expect(sender.markers, "INSTANCE_CHAT " .. start)
    else
        expect(sender.markers, "INSTANCE_CHAT " .. start, "INSTANCE_CHAT " .. finish)
        if home then peer:receive(finish, senderName, home) end
        for _ = 1, random(4) do peer:receive(finish, senderName, "INSTANCE_CHAT") end
        messages[#messages + 1] = client.done
    end
    if home and index > 12 then
        peer:receive("F1:a1", homeName, home)
        messages[#messages + 1] = client.done
    end
    expect(peer.warnings, unpack(messages))
    expect(peer.sounds, unpack(sounds))
    check(sender.blockedCalls == 0 and peer.blockedCalls == 0)
end)

property("regular party senders see one local banner per eligible break", 24, function(random, index)
    local result = ({ 0, 3, 5 })[(index - 1) % 3 + 1]
    local send = math.floor((index - 1) / 3) % 2 == 0
    local showOthers = math.floor((index - 1) / 6) % 2 == 0
    local text = index <= 12
    local name = "Mira" .. random(999)
    local count = 1 + random(4)
    local w = client.new({ sendBanner = send, showBanners = showOthers, partyChat = text, raidWarning = true,
        chatTime = false, bannerCountdown = false }, function(world)
        world.leader = true
        world.roster.player = { name }
        world.api.GetNumGroupMembers = function() return count end
        for slot = 1, count - 1 do world.roster["party" .. slot] = { "Member" .. slot } end
    end)
    local attempts = {}
    local sendAddon = w.api.C_ChatInfo.SendAddonMessage
    w.api.C_ChatInfo.SendAddonMessage = function(prefix, payload, channel)
        attempts[#attempts + 1] = channel .. " " .. payload
        if #attempts == 1 and result ~= 0 then return result end
        return sendAddon(prefix, payload, channel)
    end
    local drink = w:drink()
    w:buffs(drink)
    local function localOutput(shown)
        if shown then
            expect(w.warnings, banner(name))
            expect(w.sounds, 8959)
        else
            expect(w.warnings)
            expect(w.sounds)
        end
    end
    localOutput(send and (text or result == 0))
    w:advance(1)
    local shown = send and (text or result ~= 5)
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
    localOutput(shown)
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    if text then expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
    else expect(w.chat) end
    if send and result ~= 5 then
        if text then expect(w.markers, "PARTY " .. marker)
        else expect(w.markers, "PARTY " .. marker, "PARTY F1:" .. marker:match("^D3:(%x+):0$")) end
    else
        expect(w.markers)
    end
    localOutput(shown)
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

report("Group properties (seed " .. seed .. ")", 160)
