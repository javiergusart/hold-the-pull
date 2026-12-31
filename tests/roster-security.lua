local client = dofile("tests/client.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local generator = dofile("tests/generator.lua")
local new, expect, secret = client.new, client.expect, client.secret
local copySave = client.copySave

local function holdText(name)
    return "Hold the pull, " .. name .. " is eating/drinking."
end

local function doneText(name)
    return name .. " is done eating/drinking, ready."
end

local hold, done = holdText("Lin"), doneText("Lin")
local linInterrupted = "Lin's break was interrupted, back in the fight."
local pazInterrupted = "Paz Other's break was interrupted, back in the fight."

local function names(w)
    w.roster.player = { "Fern-Ash", "Vale" }
    w.roster.party1 = { "Fern-Ash", "West-Wind" }
    w.roster.party2 = { "Fern-Ash", "East" }
    w.roster.raid1, w.roster.raid2, w.roster.raid3 = w.roster.player, w.roster.party1, w.roster.party2
end

local function rosterTextCases()
    local random = generator()
    local punctuation = { "Jo-Lee", "O’Neil", "Jo.An", "D'Arc", "Jo+An" }
    local cases = {}
    for _, unicode in ipairs({ "Élodie", "山田", "𐐷" }) do
        for _, pipes in ipairs({ "", "|", "||" }) do
            local tail = punctuation[random(#punctuation)]
            local escaped = pipes .. pipes
            cases[#cases + 1] = {
                pipes .. unicode .. pipes .. tail .. pipes,
                escaped .. unicode .. escaped .. tail .. escaped,
                unicode .. tail,
            }
        end
    end
    return cases
end

test("roster text from a peer", function()
    for _, group in ipairs({ "PARTY", "RAID", "INSTANCE_CHAT", "overlap" }) do
        for _, namesCase in ipairs(rosterTextCases()) do
            local raw, escaped, plain = unpack(namesCase)
            local sender, display = raw .. " Suárez", escaped .. " Suárez"
            local stripped = plain .. " Suárez"
            local w = new(nil, function(world)
                if group == "overlap" then
                    local inGroup = world.api.IsInGroup
                    world.api.IsInGroup = function(category) return category == 2 or inGroup(category) end
                    world.homeNames = { sender, "Jun" }
                else
                    world.group = group
                    world.roster[group == "RAID" and "raid2" or "party1"] = { raw, "Suárez" }
                end
                if group == "overlap" or group == "INSTANCE_CHAT" then world.zone = "party" end
            end)
            if sender ~= stripped then w:receive("D3:a1", stripped) end
            expect(w.warnings)
            w:receive("D3:a1", sender)
            expect(w.warnings, holdText(display))
            w:advance(10)
            if sender ~= stripped then w:receive("F1:a1", stripped) end
            expect(w.warnings, holdText(display))
            w:receive("F1:a1", sender)
            expect(w.warnings, holdText(display), doneText(display))
        end
    end
end)

for _, locked in ipairs({ false, true }) do
    test("roster text own with chat " .. (locked and "locked" or "open"), function()
        for _, namesCase in ipairs(rosterTextCases()) do
            local raw, escaped = unpack(namesCase)
            local w = new(nil, function(world)
                world.regionalNames = true
                world.roster.player = { raw, "Suárez" }
            end)
            w.locked = locked
            w:buffs(w:drink())
            if locked then
                expect(w.warnings, holdText(escaped))
                expect(w.chat)
                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
            end
            expect(w.warnings, holdText(escaped))
            expect(w.chat, "PARTY " .. client.hold)
            w:nextFrame()
            w:buffs()
            expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
            w:advance(1)
            expect(w.warnings, holdText(escaped), doneText(escaped))
            expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
        end
    end)
end

for _, entry in ipairs({ "slash", "settings" }) do
    test("roster text preview " .. entry, function()
        for _, namesCase in ipairs(rosterTextCases()) do
            local raw, escaped = unpack(namesCase)
            local w = new(nil, function(world) world.roster.player = { "Ren", raw } end)
            if entry == "slash" then
                w.api.SlashCmdList.HTP("test")
            else
                settings.findRow(w.option, "Preview Banner").buttonClick()
            end
            expect(w.warnings, holdText("Ren " .. escaped))
            expect(w.chat)
            expect(w.markers)
        end
    end)
end

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test(channel .. " matches the full roster identity and rejects first-only, self and outsider senders", function()
        local w = new(nil, names)
        w.group = channel
        for _, sender in ipairs({ "Fern-Ash", "Fern-Ash Vale", "Fern-Ash North", "Fern Ash West-Wind" }) do
            w:receive("D3:a1", sender)
        end
        expect(w.warnings)
        w:receive("D3:a1", "fERN-aSH wEST-wIND")
        expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.")
        w:receive("F1:a1", "Fern-Ash West-Wind")
        expect(w.warnings, holdText("Fern-Ash West-Wind"), doneText("Fern-Ash West-Wind"))
    end)
end

test("namesake Hold intervals and Done belong to the full roster identity", function()
    local random = generator()
    for _, route in ipairs({ "PARTY", "RAID" }) do
        for flags = 0, 7 do
            local same, show, reverse = flags % 2 == 1, math.floor(flags / 2) % 2 == 1, flags >= 4
            local first = ({ "Fern-Ash", "Ana-Mai", "Ada" })[random(3)]
            local west, east = { first, "West-Wind" }, { first, same and "West-Wind" or "East" }
            local w = new(nil, function(world)
                world.group, world.regionalNames, world.showSurname = route, true, show
                world.roster.party1, world.roster.raid2 = west, west
                world.roster.party2, world.roster.raid3 = east, east
            end)
            local a, b = table.concat(west, " "), table.concat(east, " ")
            if reverse then a, b = b, a end
            w:receive("D3:a1", a)
            w:receive("D3:a2", a)
            w:receive("D3:b1", b)
            w:receive("F1:a1", b)
            w:receive("F1:b1", a)
            w.showSurname = not show
            if same then
                expect(w.warnings)
                expect(w.sounds)
            else
                local firstBanner = holdText(show and a or first)
                local secondBanner = holdText(show and b or first)
                expect(w.warnings, firstBanner, secondBanner)
                w:receive("F1:b1", b)
                w:receive("F1:a1", a)
                client.expectAudibleBanners(w, firstBanner, secondBanner,
                    doneText(w.showSurname and b or first), doneText(w.showSurname and a or first))
            end
        end
    end
end)

test("sender normalization matches the roster name for Hold and Done in combat", function()
    local w = new(nil, names)
    w.api.Ambiguate = function(sender, mode)
        assert(mode == "none")
        if sender == "Wire Name" then return "Fern-Ash West-Wind" end
    end
    w:receive("D3:a1", "Wire Name")
    w.combat = true
    w:receive("F1:a1", "Wire Name")
    local name = "Fern-Ash West-Wind"
    expect(w.warnings, holdText(name), doneText(name))
    w:event("GROUP_ROSTER_UPDATE")
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, holdText(name), doneText(name))
end)

for _, regional in ipairs({ false, true }) do
    for _, show in ipairs({ false, true }) do
        for _, combined in ipairs({ false, true }) do
            local fix = "surname preference"
            if combined and regional then
                fix = show and "empty full lookup" or "combined first name"
            end
            test(("%s (regional=%s shown=%s combined=%s)"):format(fix, tostring(regional), tostring(show),
                tostring(combined)), function()
                local random = generator()
                local w = new(nil, names)
                local first = ({ "Fern-Ash", "Ana-Mai", "Ash" })[random(3)]
                local suffix = ({ "West-Wind", "East", "Vale" })[random(3)]
                w.roster.player, w.roster.party2 = { first, "Grey" }, { first, suffix }
                w.roster.party1 = { first, "North" }
                local fullPeer, fullSelf = first .. " " .. suffix, first .. " Grey"
                w.regionalNames, w.showSurname = regional, show
                if combined then w.api.NameUtil.GetUnitFirstName = w.api.GetUnitName end
                w:receive("D3:b1", fullPeer:upper())
                if combined and regional and show then w.api.GetUnitName = function() return nil end end
                w.api.SlashCmdList.HTP("test")
                local full = not regional or show
                expect(w.warnings, holdText(full and fullPeer or first), holdText(full and fullSelf or first))
                expect(w.markers)
                expect(w.chat)
            end)
        end
    end
end

test("the full-name formatter can supply roster and preview names when GetUnitName is unavailable", function()
    local w = new(nil, names)
    w.api.NameUtil.FormatUnitNameForDisplay = w.api.GetUnitName
    w.api.GetUnitName = nil
    w:receive("D3:a1", "Fern-Ash West-Wind")
    w.api.SlashCmdList.HTP("test")
    expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.",
        "Hold the pull, Fern-Ash Vale is eating/drinking.")
end)

test("a readable full roster match can receive while a different slot is unreadable", function()
    local w = new(nil, names)
    w.roster.party2 = { secret }
    w:receive("D3:a1", "Fern-Ash East")
    expect(w.warnings)
    w:receive("D3:a1", "Fern-Ash West-Wind")
    expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.")
end)

test("unreadable sender or local identity cannot admit a Hold", function()
    local w = new(nil, names)
    local normalize = w.api.Ambiguate
    for _, bad in ipairs({ secret, "", " ", "-", " Fern-Ash East", "Fern-Ash East ", "-Fern-Ash East",
        "Fern-Ash East-", "Fern-Ash\tEast", "Fern-Ash\0East", "Placeholder", ("a"):rep(129) }) do
        w.roster.party2 = { bad }
        w.api.Ambiguate = function() return bad end
        w:receive("D3:a1", "Fern-Ash East")
    end
    w.api.Ambiguate = normalize
    names(w)
    w.roster.player = { secret }
    w:receive("D3:a1", "Fern-Ash East")
    expect(w.warnings)
    expect(w.sounds)
end)

test("secret viewer preferences and first-name results keep the surname hidden", function()
    local w = new(nil, names)
    w.api.RegionalUniqueNamesEnabled = function() return secret end
    w.api.C_PlayerInfo.ShouldDisplaySurname = function() return secret end
    w.api.NameUtil.GetUnitFirstName = function() return secret end
    w.api.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "." } }
    w.roster.player, w.roster.party2 = { "Fern-Ash.Vale" }, { "Fern-Ash.East" }
    w:receive("D3:b1", "Fern-Ash.East")
    w.api.SlashCmdList.HTP("test")
    local banner = "Hold the pull, Fern-Ash is eating/drinking."
    expect(w.warnings, banner, banner)
end)

local function receiveWithUnreadableZone(w, payload, sender)
    local zone = w.zone
    w.zone = secret
    w:receive(payload, sender)
    w.zone = zone
end

local pazHold, pazDone = holdText("Paz Other"), doneText("Paz Other")
for _, args in ipairs({ { "GROUP_LEFT", 1, "Party-1" }, { "GROUP_ROSTER_UPDATE" } }) do
    local event = args[1]
    test(event .. " clears open Holds without repeating a combat Done after rejoining", function()
        local w = new()
        w:receive("D3:a1", "Lin")
        w:receive("D3:a2", "Paz Other")
        w:advance(10)
        w.combat = true
        w:receive("F1:a2", "Paz Other")
        expect(w.warnings, hold, pazHold, pazDone)

        w.group = nil
        w:event(unpack(args))
        w:advance(4)
        w.group, w.combat = "PARTY", false
        w:receive("F1:a1", "Lin")
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.warnings, hold, pazHold, pazDone)

        w:receive("D3:a3", "Lin")
        w:advance(10)
        w:receive("F1:a3", "Lin")
        client.expectAudibleBanners(w, hold, pazHold, pazDone, hold, done)
    end)

    test(event .. " retires open and queued state when the current roster excludes the senders", function()
        local w = new()
        w:receive("D3:a1", "Lin")
        w:receive("D3:a2", "Paz Other")
        w:advance(10)
        w.combat = true
        receiveWithUnreadableZone(w, "F1:a2", "Paz Other")
        expect(w.warnings, hold, pazHold)
        w.roster.party1, w.roster.party2 = { "Nox" }, { "Zed" }
        w:event(unpack(args))

        w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
        w.combat = false
        w:receive("I1:a1", "Lin")
        w:receive("F1:a1", "Lin")
        w:receive("F1:a2", "Paz Other")
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.warnings, hold, pazHold)
        expect(w.sounds, 8959, 8959)
    end)
end

test("an instance leave and an incomplete home roster preserve a long open Hold", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    w:event("GROUP_LEFT", 2, "Instance-1")
    w.roster.party1, w.roster.party2 = { "Nox" }, { secret, "MoonGuard" }
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("F1:a1", "Lin")
    expect(w.warnings, hold)

    w:advance(61)
    w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("F1:a1", "Lin")
    client.expectAudibleBanners(w, hold, done)
end)

test("a sender leaving the roster preserves another sender's Hold", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    w:receive("D3:a2", "Paz Other")
    w.roster.party1 = { "Nox" }
    w:event("GROUP_ROSTER_UPDATE")
    w.roster.party1 = { "Lin" }
    w:advance(10)
    w:receive("I1:a1", "Lin")
    w:receive("F1:a1", "Lin")
    w:receive("F1:a2", "Paz Other")
    client.expectAudibleBanners(w, hold, pazHold, pazDone)
end)

local function queueDone(w)
    w:receive("D3:a1", "Lin")
    w:advance(10)
    w.combat = true
    receiveWithUnreadableZone(w, "F1:a1", "Lin")
    expect(w.warnings, hold)
end

local function startTaggedBreak(channel, home, chatEnabled)
    local sender = new({ breaksEnabled = chatEnabled == true }, function(w)
        w.group = channel
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
        w.roster.raid1, w.roster.raid2, w.roster.raid3 = w.roster.player, w.roster.party1, nil
        w.roster.party2 = nil
        w.api.GetNumGroupMembers = function() return 2 end
    end)
    sender:event("GROUP_JOINED", 1, home)
    sender:buffs(sender:drink())
    local payload, id = assert(sender.markers[1]):match("^" .. channel .. " (D3:(%x+):0)$")
    assert(payload and #id == 32 and #payload <= 40)
    return sender, payload, id
end

local function taggedBreak(channel, home)
    local sender, payload, id = startTaggedBreak(channel, home)
    sender:nextFrame()
    sender:buffs()
    expect(sender.markers, channel .. " " .. payload, channel .. " F1:" .. id)
    return payload, id, assert(sender.markers[2]:match("^" .. channel .. " (F1:%x+)$"))
end

local function savedHold(channel, home, finished)
    local payload, id = taggedBreak(channel, home or "Party-A")
    local peer = new(nil, function(w) w.group = channel end)
    if home then peer:event("GROUP_JOINED", 1, home) end
    peer:receive(payload, "Lin")
    if finished then
        peer.combat = true
        peer:receive("F1:" .. id, "Lin")
    end
    client.expectAudibleBanners(peer, hold, finished and done or nil)
    peer:event("PLAYER_LOGOUT")
    return copySave(peer.api.HoldThePullDB), "F1:" .. id, payload
end

local function assertOpenHold(db, id)
    for _, peer in pairs(assert(db.peerHolds).peers) do
        if peer.id == id then return end
    end
    error("missing open Hold " .. id)
end

test("open Hold survives reload before the original sender finishes", function()
    for _, case in ipairs({ { joins = true }, { joins = false }, { joins = true, interrupted = true } }) do
        local joins = case.joins
        local random = generator()
        local home = "Party-" .. random(10000)
        local sender, payload, id = startTaggedBreak("PARTY", home)
        local peer = new()
        peer:event("GROUP_JOINED", 1, home)
        peer:receive(payload, "Lin")
        expect(peer.warnings, hold)
        expect(peer.sounds, 8959)
        peer:advance(random(30) / 8)
        peer:event("PLAYER_LOGOUT")
        peer = new(copySave(peer.api.HoldThePullDB), function(w)
            w.reloading, w.serverNow = true, peer.serverNow
        end)
        sender:nextFrame()
        if case.interrupted then client.setCombat(sender, true) else sender:buffs() end
        local finish = (case.interrupted and "I1:" or "F1:") .. id
        expect(sender.markers, "PARTY " .. payload, "PARTY " .. finish)
        expect(sender.chat)
        if joins then peer:event("GROUP_JOINED", 1, home) end
        peer:receive(payload, "Lin")
        peer:receive("F1:bad", "Lin")
        peer:receive(finish, "Lin", "RAID")
        peer:receive(payload, "LIN")
        expect(peer.warnings)
        peer:receive(finish, "Paz Other")
        -- Done can stand alone. Interrupted needs the Hold restored from the save.
        local others = case.interrupted and {} or { pazDone }
        client.expectAudibleBanners(peer, unpack(others))
        peer:receive(finish, "Lin")
        peer:receive(payload, "Lin")
        peer:receive(finish, "Lin")
        others[#others + 1] = case.interrupted and linInterrupted or done
        client.expectAudibleBanners(peer, unpack(others))
    end
end)

for _, finished in ipairs({ false, true }) do
    local arrival = finished and "before" or "after"
    test("Done sounds once in combat when F1 arrives " .. arrival .. " reload", function()
        local random = generator()
        local home = "Party-" .. random(10000)
        local db, finish, payload = savedHold("RAID", home, finished)
        local peer = new(db, function(w) w.group, w.combat = "RAID", true end, function(w, loaded)
            w:event("GROUP_FORMED", 1, home)
            loaded()
            w:event("PLAYER_LOGIN")
            w:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        local expected = finished and {} or { done }
        if not finished then peer:receive(finish, "Lin") end
        expect(peer.warnings, unpack(expected))
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        client.expectAudibleBanners(peer, unpack(expected))
        peer:receive(payload, "Lin")
        peer:receive(finish, "Lin")
        client.expectAudibleBanners(peer, unpack(expected))
    end)
end

for _, change in ipairs({ "another home", "another route", "absent sender", "another receiver",
    "ordinary login", "unnamed original home", "departed during reload" }) do
    test("receiver reload discards the receipt after " .. change, function()
        local random = generator()
        local home = "Party-" .. random(5000)
        local db, finish = savedHold("PARTY", change ~= "unnamed original home" and home)
        local peer = new(db, function(w)
            if change == "another route" then w.group = "RAID" end
            if change == "absent sender" then w.roster.party1 = { "Lin", "South" } end
            if change == "another receiver" then w.roster.player = { "Mira", "North" } end
        end, function(w, loaded)
            if change == "departed during reload" then w:event("GROUP_LEFT", 1, home) end
            w:event("GROUP_JOINED", 1, change == "another home" and "Party-B" or home)
            loaded()
            w:event("PLAYER_LOGIN")
            w:event("PLAYER_ENTERING_WORLD", change == "ordinary login", change ~= "ordinary login")
        end)
        local interruption = finish:gsub("^F", "I")
        peer:receive(interruption, "Lin")
        if change == "another home" or change == "absent sender" then peer:receive(finish, "Lin") end
        peer.group, peer.roster.party1 = "PARTY", { "Lin" }
        peer:event("GROUP_JOINED", 1, home)
        peer:receive(interruption, "Lin")
        expect(peer.warnings)
        expect(peer.sounds)
        -- The unnamed receiver saw a packet tagged for Party-A, a different group from this one.
        peer:receive(finish, "Lin")
        client.expectAudibleBanners(peer, change ~= "unnamed original home" and done or nil)
    end)
end

test("receiver reload waits for a readable roster and still matches a sender who changed slots", function()
    for _, interrupted in ipairs({ false, true }) do
        local db, finish = savedHold("PARTY", "Party-A")
        if interrupted then finish = finish:gsub("^F", "I") end
        local peer = new(db, function(w)
            w.reloading, w.roster.party1 = true, { secret }
        end)
        peer:event("GROUP_JOINED", 1, "Party-A")
        peer:receive(finish, "Lin")
        expect(peer.warnings)
        peer.roster.party1, peer.roster.party2 = peer.roster.party2, { "Lin" }
        peer:receive(finish, "Lin")
        client.expectAudibleBanners(peer, interrupted and linInterrupted or done)
    end
end)

test("banners off or a raid packet after reload discards the saved party Hold", function()
    for _, change in ipairs({ "none", "banners off", "raid packet" }) do
        local db, finish = savedHold("PARTY", "Party-A")
        local peer = new(db, function(w) w.reloading, w.roster.party1 = true, { secret } end)
        peer:event("GROUP_JOINED", 1, "Party-A")
        if change == "banners off" then
            peer:set("bannersEnabled", false)
            peer:event("GROUP_ROSTER_UPDATE")
            peer:set("bannersEnabled", true)
        elseif change == "raid packet" then
            peer.group = "RAID"
            peer:receive("M1:b1", "Paz Other")
            peer.group = "PARTY"
        end
        peer.roster.party1 = { "Lin" }
        peer:receive(finish:gsub("^F", "I"), "Lin")
        local expected = change == "raid packet" and { "Paz Other is out of mana." } or {}
        if change == "none" then expected[1] = linInterrupted end
        client.expectAudibleBanners(peer, unpack(expected))
    end
end)

test("a Hold restored from the last party can show again in a different one", function()
    -- Equal seconds and counters give no order, so only the replay window decides.
    local first, second = "dD1000001aaaaaa00000001", "dD1000001bbbbbb00000001"
    for _, home in ipairs({ "Party-A", "Party-B" }) do
        local peer = new()
        peer:event("GROUP_JOINED", 1, "Party-A")
        peer:receive("D3:" .. first .. ":0", "Lin")
        peer:event("PLAYER_LOGOUT")
        peer = new(copySave(peer.api.HoldThePullDB), function(w) w.reloading = true end)
        peer:receive("D3:" .. second .. ":0", "Lin")
        peer:event("GROUP_JOINED", 1, home)
        peer:receive("D3:" .. first .. ":0", "Lin")
        client.expectAudibleBanners(peer, hold, home == "Party-B" and hold or nil)
    end
end)

test("receiver reload retires a queued Done when the zone or settings block banners", function()
    for _, gate in ipairs({ "pvp", "bannerOpenWorld", "bannersEnabled", "enabled" }) do
        local db, finish = savedHold("PARTY", "Party-A")
        local peer = new(db, function(w) w.reloading = true end)
        peer.combat = true
        peer:event("PLAYER_REGEN_DISABLED")
        peer:event("GROUP_JOINED", 1, "Party-A")
        receiveWithUnreadableZone(peer, finish, "Lin")
        if gate == "pvp" then peer.zone = "pvp" else peer:set(gate, false) end
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        if gate == "pvp" then peer.zone = "none" else peer:set(gate, true) end
        peer:event("GROUP_ROSTER_UPDATE")
        peer:receive(finish, "Lin")
        expect(peer.warnings)
        expect(peer.sounds)
    end
end)

test("receiver reload saves no character names and consumes the open receipt", function()
    local db, finish = savedHold("PARTY", "Party-A")
    local function checkNames(value)
        if type(value) == "table" then
            for key, item in pairs(value) do
                checkNames(key)
                checkNames(item)
            end
        elseif type(value) == "string" then
            assert(not value:lower():find("lin", 1, true) and not value:lower():find("mira", 1, true))
        end
    end
    assertOpenHold(db, finish:sub(4))
    checkNames(db.peerHolds)
    local peer = new(db, function(w) w.reloading = true end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(finish, "Lin")
    expect(peer.warnings, done)
    peer:event("PLAYER_LOGOUT")
    checkNames(peer.api.HoldThePullDB.peerHolds)
    peer = new(copySave(peer.api.HoldThePullDB), function(w) w.reloading = true end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(finish, "Lin")
    expect(peer.warnings)
    expect(peer.sounds)
end)

for _, channel in ipairs({ "PARTY", "RAID" }) do
    for _, gap in ipairs({ "same tick", "next tick", "clock reset" }) do
        test(channel .. " finished Hold replay at ten seconds after " .. gap, function()
            local random = generator()
            local payload, _, finish = taggedBreak(channel, "Party-A")
            local finishedAt = gap == "clock reset" and random(5) or random(40) / 8
            local whole = math.ceil(finishedAt) + 1
            local logoutAt = gap == "clock reset" and finishedAt or whole + (gap == "next tick" and 7 or 1) / 8
            local reloadAt = logoutAt + (gap == "clock reset" and 2 or 0.25)
            local function clock(w, now)
                w.group, w.now, w.serverNow = channel, now, 1000000 + now
                w.api.GetServerTime = function() return math.floor(w.serverNow) end
            end
            local peer = new(nil, function(w) clock(w, 0) end)
            peer:event("GROUP_JOINED", 1, "Party-A")
            peer:receive(payload, "Lin")
            peer:advance(finishedAt)
            peer:receive(finish, "Lin")
            peer:receive(payload, "Lin")
            client.expectAudibleBanners(peer, hold, done)
            peer:advance(logoutAt - finishedAt)
            peer:event("PLAYER_LOGOUT")
            local saved = peer.api.HoldThePullDB
            local function reload()
                local w = new(copySave(saved), function(world)
                    clock(world, reloadAt)
                    if gap == "clock reset" then world.now = 0 end
                    world.reloading = true
                end)
                w:event("GROUP_JOINED", 1, "Party-A")
                return w
            end
            -- A fresh ID isn't a replay, so only the ten seconds since the last Hold can stop it.
            local fresh = reload()
            fresh:advance(9.875 - reloadAt)
            fresh:receive("D3:a1", "Lin")
            expect(fresh.warnings)
            fresh:advance(0.125)
            fresh:receive("D3:a2", "Lin")
            fresh:receive("F1:a2", "Lin")
            client.expectAudibleBanners(fresh, hold, done)

            peer = reload()
            peer:receive(payload, "Lin")
            expect(peer.warnings)
            peer:advance(finishedAt + 9.875 - reloadAt)
            peer:receive(finish, "Lin")
            peer:receive(payload, "Lin")
            expect(peer.warnings)
            expect(peer.sounds)
            peer:advance(0.125)
            peer:receive(finish, "Lin")
            expect(peer.warnings)
            peer:receive(payload, "Lin")
            peer:receive(finish, "Lin")
            client.expectAudibleBanners(peer)
        end)
    end
end

test("receiver reload restores a late sender's finished Hold alongside another sender's open Hold", function()
    local payload, _, finish = taggedBreak("PARTY", "Party-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(payload, "Paz Other")
    peer:advance(12)
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    expect(peer.warnings, pazHold, hold, done)
    peer:event("PLAYER_LOGOUT")
    assertOpenHold(peer.api.HoldThePullDB, finish:sub(4))
    peer = new(copySave(peer.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.roster.party1 = true, peer.serverNow + 2, { secret }
    end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(finish, "Paz Other")
    peer:receive(payload, "Lin")
    expect(peer.warnings, pazDone)
    peer.roster.party1 = { "Lin" }
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    peer:receive(finish, "Paz Other")
    client.expectAudibleBanners(peer, pazDone)
end)

test("learning the home keeps live replay and saves only named-group Holds", function()
    local random = generator()
    local prefix = ("dd%d%012x"):format(random(8), random(100000))
    local first, secondID = "D3:" .. prefix .. "01", prefix .. "02"
    local second = "D3:" .. secondID
    local peer = new()
    peer:receive(first, "Lin")
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:advance(random(8) / 8)
    peer:receive(second, "Lin")
    peer:receive(first, "Lin")
    expect(peer.sounds, 8959, 8959)
    peer:receive("F1:" .. secondID, "Lin")
    expect(peer.warnings, hold, hold, done)
    peer:event("PLAYER_LOGOUT")
    peer = new(copySave(peer.api.HoldThePullDB), function(w) w.reloading, w.serverNow = true, peer.serverNow end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(second, "Lin")
    expect(peer.warnings)
    peer:receive(first, "Lin")
    client.expectAudibleBanners(peer)
end)

local function numberedBreak(number)
    return ("dd%d000abcdef%08x"):format(36000 + number, number)
end

test("untimed IDs share a sender limit without blocking a finish or a timed ID", function()
    local w = new()
    for number = 1, 3 do w:receive("M1:b" .. number, "Lin") end
    w:receive("D3:a1", "Lin")
    local open = w.banners[4]
    assert(open and not open.hidden and #w.sounds == 4)
    w:receive("M1:b4", "Lin")
    assert(#w.sounds == 4 and #w.printed == 0)
    w:receive("F1:a1", "Lin")
    assert(open.hidden and #w.sounds == 5)
    w:receive("I2:b5", "Lin")
    w:receive("F2:b6", "Lin")
    assert(#w.sounds == 5)
    w:receive("M1:b4", "Paz Other")
    w:receive("M1:" .. numberedBreak(1), "Lin")
    assert(#w.sounds == 7)
    w:advance(10)
    w:receive("M1:b4", "Lin")
    assert(#w.sounds == 8)
end)

test("a finish over the banner limit still ends its Hold without a banner or sound", function()
    for _, finish in ipairs({ "F1:", "I1:", "queued Done" }) do
        local w = new()
        -- A missed Done, seven whole breaks and one Hold make sixteen banners.
        w:receive("F1:" .. numberedBreak(1), "Lin")
        for number = 2, 8 do
            w:receive("D3:" .. numberedBreak(number), "Lin")
            w:receive("F1:" .. numberedBreak(number), "Lin")
        end
        w:advance(6)
        w:receive("D3:" .. numberedBreak(9), "Lin")
        local open = w.banners[#w.banners]
        assert(#w.sounds == 16 and not open.hidden)
        local shown = #w.warnings + #w.printed
        assert(shown == 16)

        if finish == "queued Done" then
            receiveWithUnreadableZone(w, "F1:" .. numberedBreak(9), "Lin")
            w:event("GROUP_ROSTER_UPDATE")
        else
            w:receive(finish .. numberedBreak(9), "Lin")
        end
        assert(open.hidden, "the finished Hold is still visible")
        w:receive("F1:" .. numberedBreak(9), "Lin")
        w:receive("D3:" .. numberedBreak(10), "Lin")
        assert(#w.sounds == 16 and #w.warnings + #w.printed == shown)

        w:receive("F1:a1", "Paz Other")
        assert(#w.sounds == 17, "one sender's limit silenced another")
        w:advance(10)
        w:receive("I1:" .. numberedBreak(9), "Lin")
        assert(#w.sounds == 17)
        w:receive("D3:" .. numberedBreak(11), "Lin")
        assert(#w.sounds == 18)
    end
end)

test("receiver reload retains the sender's remaining capacity for distinct Holds", function()
    local sender = startTaggedBreak("PARTY", "Party-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    local payload, finish
    for index = 1, 9 do
        if index > 1 then
            sender:nextFrame()
            sender:buffs(sender:drink(index))
        end
        sender:nextFrame()
        sender:buffs()
        payload = assert(sender.markers[index * 2 - 1]:match("^PARTY (D3:%x+:0)$"))
        finish = assert(sender.markers[index * 2]:match("^PARTY (F1:%x+)$"))
        if index == 8 then
            assert(#peer.sounds == 14 and #peer.warnings + #peer.printed == 14)
            peer:event("PLAYER_LOGOUT")
            peer = new(copySave(peer.api.HoldThePullDB), function(w)
                w.serverNow, w.reloading = peer.serverNow + 2, true
            end)
            peer:event("GROUP_JOINED", 1, "Party-A")
        end
        peer:receive(payload, "Lin")
        peer:receive(finish, "Lin")
    end
    client.expectAudibleBanners(peer, hold, done)
    peer:advance(8)
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    client.expectAudibleBanners(peer, hold, done, hold, done)
end)

test("receiver reload keeps the current Hold when a recent earlier Hold repeats", function()
    local random = generator()
    local sender, first = startTaggedBreak("PARTY", "Party-A")
    sender:nextFrame()
    sender:buffs()
    sender:nextFrame()
    sender:buffs(sender:drink(2))
    sender:nextFrame()
    sender:buffs()
    local firstDone = assert(sender.markers[2]:match("^PARTY (F1:%x+)$"))
    local second = assert(sender.markers[3]:match("^PARTY (D3:%x+:0)$"))
    local secondDone = assert(sender.markers[4]:match("^PARTY (F1:%x+)$"))
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(first, "Lin")
    peer:receive(firstDone, "Lin")
    peer:advance(2)
    peer:receive(second, "Lin")
    expect(peer.warnings, hold, done, hold)
    peer:event("PLAYER_LOGOUT")
    assertOpenHold(peer.api.HoldThePullDB, secondDone:sub(4))
    for _, elapsed in ipairs({ random(7), 10 + random(9) }) do
        local fresh = new(copySave(peer.api.HoldThePullDB), function(w)
            w.reloading, w.serverNow = true, peer.serverNow + elapsed
        end)
        fresh:event("GROUP_JOINED", 1, "Party-A")
        fresh:receive(first, "Lin")
        fresh:receive(firstDone, "Lin")
        client.expectAudibleBanners(fresh)
        fresh:receive(secondDone, "Lin")
        client.expectAudibleBanners(fresh, done)
    end
end)

test("receiver reload pairs a Finish with a Hold received in combat", function()
    local payload, id = taggedBreak("PARTY", "Party-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer.combat = true
    peer:receive(payload, "Lin")
    expect(peer.warnings, hold)
    expect(peer.sounds, 8959)
    peer:event("PLAYER_LOGOUT")
    assertOpenHold(peer.api.HoldThePullDB, id)
    peer = new(copySave(peer.api.HoldThePullDB), function(w) w.reloading = true end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive("F1:" .. id, "Lin")
    client.expectAudibleBanners(peer, done)
end)

test("a teammate's Done and Interrupted survive repeated reloads before the group settles", function()
    for _, earlyReloads in ipairs({ 1, 2 }) do
        for _, case in ipairs({ { "F", done }, { "I", linInterrupted } }) do
            local db, finish = savedHold("PARTY", "Party-A")
            for _ = 1, earlyReloads do
                local early = new(db, nil, function(w, loaded)
                    loaded()
                    w:event("PLAYER_LOGIN")
                    w:event("PLAYER_ENTERING_WORLD", false, true)
                    w:event("PLAYER_LOGOUT")
                end)
                db = copySave(early.api.HoldThePullDB)
            end
            local peer = new(db, function(w) w.reloading = true end)
            peer:receive((finish:gsub("^F", case[1])), "Lin")
            client.expectAudibleBanners(peer, case[2])
        end
    end
end)

test("receiver reload after an interrupted login cannot recover an earlier session's Hold", function()
    local db, finish = savedHold("PARTY", "Party-A")
    local login = new(db, nil, function(w, loaded)
        loaded()
        w:event("PLAYER_LOGIN")
        w:event("PLAYER_LOGOUT")
    end)
    local peer = new(copySave(login.api.HoldThePullDB), function(w) w.reloading = true end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive((finish:gsub("^F", "I")), "Lin")
    expect(peer.warnings)
    expect(peer.sounds)
    peer:receive(finish, "Lin")
    client.expectAudibleBanners(peer, done)
end)

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test(channel .. " preserves the tagged marker when a saved finish resumes", function()
        local _, id = taggedBreak(channel, "Party-B")
        local w = new({ breaksEnabled = false,
            resumeBreak = { route = channel, marker = id, finished = true } }, function(reloaded)
            reloaded.group, reloaded.reloading = channel, true
        end)
        w:advance(6)
        expect(w.markers, channel .. " F1:" .. id)
        expect(w.chat)
    end)
    test(channel .. " checks the sender's home against the receiving home", function()
        local payload, id = taggedBreak(channel, "Party-A")
        local peer = new(nil, function(w) w.group = channel end)
        peer:event("GROUP_JOINED", 1, "Party-B")
        peer:receive(payload, "Lin")
        expect(peer.warnings)
        peer:event("GROUP_JOINED", 1, "Party-A")
        peer:receive(payload, "Lin")
        peer:advance(10)
        peer:receive("F1:" .. id, "Lin")
        expect(peer.warnings, hold, done)
    end)
end
for _, queued in ipairs({ false, true }) do
    local pairing = queued and "queued Done" or "open Hold"
    test("a replacement with the same first name cannot retain the departed sender's " .. pairing, function()
        local w = new()
        if queued then queueDone(w) else w:receive("D3:a1", "Lin") end
        if not queued then w:advance(10) end
        w.roster.party1, w.roster.party2 = { "Lin", "South" }, { "Zed" }
        w:event("GROUP_ROSTER_UPDATE")

        w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
        w.combat = false
        w:event("PLAYER_REGEN_ENABLED")
        w:receive("I1:a1", "Lin")
        w:receive("F1:a1", "Lin")
        expect(w.warnings, hold)

        w:advance(4)
        w:receive("D3:a2", "Lin")
        w:advance(10)
        w:receive("F1:a2", "Lin")
        client.expectAudibleBanners(w, hold, hold, done)
    end)
end

for _, reading in ipairs({
    { "group membership", function(w)
        w.api.IsInGroup = function(category) if category == 2 then return false end end
    end },
    { "raid membership", function(w)
        w.api.IsInRaid = function() return secret end
    end },
    { "roster count", function(w)
        w.api.GetNumGroupMembers = function() return secret end
    end },
    { "roster identity", function(w)
        w.roster.party1 = { "Lin", secret }
    end },
    { "player identity", function(w)
        w.roster.player = { "Mira", secret }
    end },
}) do
    test("a queued Done waits for readable " .. reading[1], function()
        local w = new()
        local inGroup, inRaid, count = w.api.IsInGroup, w.api.IsInRaid, w.api.GetNumGroupMembers
        local player, party1 = w.roster.player, w.roster.party1
        queueDone(w)
        reading[2](w)
        w:event("GROUP_LEFT", 2, "Instance-1")
        w.combat = false
        w:event("PLAYER_REGEN_ENABLED")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.warnings, hold)

        w.api.IsInGroup, w.api.IsInRaid, w.api.GetNumGroupMembers = inGroup, inRaid, count
        w.roster.player, w.roster.party1 = player, party1
        w:event("GROUP_ROSTER_UPDATE")
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.warnings, hold, done)
        w:receive("F1:a1", "Lin")
        client.expectAudibleBanners(w, hold, done)
    end)
end

test("confirmed home departure clears pairings even when HOME raid status is unreadable", function()
    for _, event in ipairs({ "GROUP_LEFT", "GROUP_ROSTER_UPDATE" }) do
        local w = new()
        local home, instance = 1, w.api.LE_PARTY_CATEGORY_INSTANCE
        local inHome, inInstance, homeRaid = true, false, false
        w.api.LE_PARTY_CATEGORY_HOME = home
        w.api.IsInGroup = function(category)
            if category == home then return inHome end
            if category == instance then return inInstance end
            return inHome or inInstance
        end
        w.api.IsInRaid = function(category)
            if category == home then return homeRaid end
            return false
        end
        w:receive("D3:a2", "Paz Other")
        w:receive("D3:a1", "Lin")
        w:advance(10)
        w.combat = true
        w:receive("F1:a1", "Lin")
        expect(w.warnings, pazHold, hold, done)
        inHome, inInstance, homeRaid = false, true, secret
        if event == "GROUP_LEFT" then w:event(event, home, "Party-1") else w:event(event) end

        inHome, inInstance, homeRaid, w.combat = true, false, false, false
        w:receive("F1:a2", "Paz Other")
        w:event("PLAYER_REGEN_ENABLED")
        client.expectAudibleBanners(w, pazHold, hold, done)
    end
end)

for _, transition in ipairs({ { "PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", false, false },
    { "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED" } }) do
    test(transition[2] .. " retires an open Hold on a confirmed solo return", function()
        local w = new()
        w:receive("D3:a1", "Lin")
        w:event(transition[1])
        w.group = nil
        w:event(unpack(transition, 2))

        w.group = "PARTY"
        w:advance(10)
        w:receive("F1:a1", "Lin")
        expect(w.warnings, hold)

        w:event("GROUP_JOINED", w.api.LE_PARTY_CATEGORY_HOME, "Party-B")
        w:advance(4)
        w:receive("D3:a2", "Lin")
        w:advance(10)
        w:receive("F1:a2", "Lin")
        w:receive("F1:a2", "Lin")
        client.expectAudibleBanners(w, hold, hold, done)
    end)

    test(transition[2] .. " preserves an open Hold when membership is unreadable", function()
        local w = new()
        w:receive("D3:a1", "Lin")
        w:event(transition[1])
        local inGroup = w.api.IsInGroup
        w.api.IsInGroup = function() return secret end
        w:event(unpack(transition, 2))

        w.api.IsInGroup = inGroup
        w:advance(10)
        w:receive("F1:a1", "Lin")
        client.expectAudibleBanners(w, hold, done)
    end)
end

test("PvP retires a queued Done even while membership is unreadable", function()
    local w = new()
    queueDone(w)
    local inGroup = w.api.IsInGroup
    w.api.IsInGroup = function() return secret end
    w.zone, w.combat = "pvp", false
    w:event("PLAYER_REGEN_ENABLED")
    w.zone, w.api.IsInGroup = "none", inGroup
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("F1:a1", "Lin")
    expect(w.warnings, hold)
    expect(w.sounds, 8959)
end)

test("an unreadable zone pauses a queued Done", function()
    local w = new()
    queueDone(w)
    w.zone = secret
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, hold)
    w.zone = "none"
    w:event("GROUP_ROSTER_UPDATE")
    client.expectAudibleBanners(w, hold, done)
end)

test("two clients recover after loading", function()
    local function create(player, member)
        return new({ breaksEnabled = false }, function(w)
            w.roster.player, w.roster.party1 = { player }, { member }
            w.roster.party2 = nil
            w.api.GetNumGroupMembers = function() return 2 end
        end)
    end
    local lin, mira = create("Lin", "Mira"), create("Mira", "Lin")
    for _, w in ipairs({ lin, mira }) do
        assert(w.frame.events.LOADING_SCREEN_ENABLED and w.frame.events.LOADING_SCREEN_DISABLED)
    end
    local function send(sender, peer, caster, round)
        sender:power(25)
        sender:buffs(sender:drink(round))
        sender:nextFrame()
        sender:event("PLAYER_STARTED_MOVING")
        sender:buffs()
        assert(#sender.markers == 2 * round, caster .. " sent " .. #sender.markers .. " markers")
        local warnings, sounds = #peer.warnings, #peer.sounds
        peer:receive(assert(sender.markers[2 * round - 1]:match("^PARTY (.+)$")), caster)
        peer:advance(10)
        peer:receive(assert(sender.markers[2 * round]:match("^PARTY (.+)$")), caster)
        assert(#peer.sounds == sounds + 2)
        assert(#peer.warnings == warnings + 2 and peer.warnings[warnings + 2] == doneText(caster))
    end
    for round, at in ipairs({ 0, 20, 40 }) do
        lin:advance(at - lin.now)
        mira:advance(at - mira.now)
        send(lin, mira, "Lin", round)
        send(mira, lin, "Mira", round)
        if round == 1 then
            for _, w in ipairs({ lin, mira }) do
                w:event("LOADING_SCREEN_ENABLED")
                w:event("PLAYER_LEAVING_WORLD")
                w:event("PLAYER_ENTERING_WORLD", false, false)
                w:event("LOADING_SCREEN_DISABLED")
            end
        end
    end
end)

test("re-enabling a zone after switching parties preserves personal Hold tracking", function()
    local partyHold = "PARTY " .. client.hold
    for _, finishes in ipairs({ true, false }) do
        local w = new({ dungeons = false, bannerDungeons = false })
        w:event("GROUP_JOINED", 1, "Party-A")
        w:buffs(w:drink(81, 30))
        w:nextFrame()
        expect(w.chat, partyHold)
        assert(#w.banners == 1 and not w.banners[1].hidden)

        w.zone = "party"
        w:event("GROUP_LEFT", 1, "Party-A")
        w:event("GROUP_JOINED", 1, "Party-B")
        w:set("dungeons", true)

        if finishes then
            w:buffs()
            expect(w.chat, partyHold)
        else
            w:event("UNIT_AURA", "player")
            w:nextFrame()
            expect(w.chat, partyHold, partyHold)
            expect(w.warnings, holdText("Mira"))
            w:buffs()
            expect(w.chat, partyHold, partyHold, "PARTY " .. client.done)
        end
        assert(w.banners[1].hidden)
    end
end)

test("a fifth Hold goes to private chat until a finish frees one of the four slots", function()
    local w = new({ groupDone = false }, function(world)
        for index, name in ipairs({ "Nox", "Zed", "Ivo" }) do
            world.roster["raid" .. index + 3] = { name }
        end
        world.group = "RAID"
        world.api.GetNumGroupMembers = function() return 6 end
    end)
    for _, sender in ipairs({ "Lin", "Paz Other", "Nox", "Zed", "Ivo" }) do
        w:receive("D3:a1", sender)
    end
    expect(client.visibleBanners(w), hold, pazHold, holdText("Nox"), holdText("Zed"))
    expect(w.printed, "|cffFFD100HoldThePull:|r |cffFF9C85" .. holdText("Ivo") .. "|r")
    expect(w.sounds, 8959, 8959, 8959, 8959, 8959)
    w:receive("F1:a1", "Ivo")
    expect(client.visibleBanners(w), hold, pazHold, holdText("Nox"), holdText("Zed"))
    w:receive("F1:a1", "Lin")
    w:buffs(w:drink())
    expect(client.visibleBanners(w), holdText("Mira"), pazHold, holdText("Nox"), holdText("Zed"))
    assert(#w.printed == 1 and #w.sounds == 6)
end)

test("only the player's Hold clears when their break ends", function()
    local cases = {
        { combat = true, finish = "Mira's break was interrupted, back in the fight." },
        { finish = doneText("Mira") },
        { ownDone = false },
        { locked = true, finish = doneText("Mira") },
        { locked = true, combat = true, finish = "Mira's break was interrupted, back in the fight." },
    }
    for _, case in ipairs(cases) do
        local w = new({ ownDone = case.ownDone })
        w.locked = case.locked
        w:buffs(case.combat and w:drink() or w:food())
        w:nextFrame()
        w:receive("D3:a1", "Lin")
        local own, peer = w.banners[1], w.banners[2]
        assert(not own.hidden and not peer.hidden)
        if case.combat then client.setCombat(w, true) else w:buffs() end
        assert(own.hidden, "the player's Hold is still visible")
        assert(not peer.hidden)
        expect(w.warnings, holdText("Mira"), hold, case.finish)
        if case.locked then
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            expect(w.warnings, holdText("Mira"), hold, case.finish)
            expect(w.markers)
            expect(w.chat)
        else
            local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
            expect(w.markers, "PARTY D3:" .. id .. ":0", (case.combat and "PARTY I1:" or "PARTY F1:") .. id)
        end
    end
end)

local personalHold = { breaksEnabled = false, shareHold = false, shareDone = false, shareInterrupted = false,
    ownDone = false, ownInterrupted = false }
for _, case in ipairs({
    { "pause while waiting", locked = true },
    { "pause with only a personal Hold", settings = personalHold },
    { "pause with personal finish banners", settings = { breaksEnabled = false, shareHold = false } },
    { "pause after a chat Hold", settings = { shareHold = false }, keep = true },
    { "pause after a shared banner", settings = { breaksEnabled = false }, keep = true },
    { "disabling Banners", disable = "bannersEnabled" },
    { "disabling personal Hold banners", disable = "ownHold" },
    { "disabling personal Hold banners after returning to party", disable = "ownHold", pending = true,
        settings = personalHold },
    { "going solo with a personal Hold", settings = personalHold, solo = true },
    { "going solo with a shared Hold", solo = true },
    { "death with a personal Hold", settings = personalHold, dead = true },
    { "death with a shared Hold", dead = true },
}) do
    test("personal Hold on " .. case[1], function()
        local w = new(copySave(case.settings))
        w.locked = case.locked
        if case.pending then w.group = "RAID" end
        w:buffs(w:drink())
        w:nextFrame()
        if case.pending then
            w.group = "PARTY"
            w:event("GROUP_ROSTER_UPDATE")
        end
        w:receive("D3:a1", "Lin")
        local own, peer = unpack(w.banners)
        local chat, marker = w.chat[1], w.markers[1]
        assert(not own.hidden and not peer.hidden)
        if case.solo then
            w.group = nil
            w:event("GROUP_ROSTER_UPDATE")
        elseif case.dead then
            w.dead = true
            w:event("PLAYER_DEAD")
        else
            w:set(case.disable or "enabled", false)
        end
        assert(own.hidden == (not case.keep), "unexpected personal Hold visibility")
        assert(peer.hidden == (case.solo == true), "unexpected peer Hold visibility")
        expect(w.chat, chat)
        expect(w.markers, marker)
        expect(w.warnings, holdText("Mira"), hold)
        expect(w.sounds, 8959, 8959)
        expect(w.printed)
    end)
end

test("hiding your own Hold while chat is locked keeps your Done and Interrupted banners", function()
    for _, combat in ipairs({ false, true }) do
        for _, case in ipairs({ {}, { converted = true }, { muted = true } }) do
            local w = new(case.muted and { ownDone = false, ownInterrupted = false } or nil)
            w.locked = true
            w:buffs(w:drink())
            w:nextFrame()
            if case.converted then
                w.group = "RAID"
                w:event("GROUP_ROSTER_UPDATE")
            end
            w:set("ownHold", false)
            assert(w.banners[1].hidden, "the personal Hold is still visible")
            if combat then client.setCombat(w, true) else w:buffs() end
            local finish = combat and "Mira's break was interrupted, back in the fight." or doneText("Mira")
            client.expectAudibleBanners(w, holdText("Mira"), not case.muted and finish or nil)
            expect(w.chat)
            expect(w.markers)
        end
    end
end)

test("a waiting Hold clears when the break ends during or after a raid conversion", function()
    for _, drinking in ipairs({ false, true }) do
        local w = new()
        w.locked = true
        w:buffs(w:drink())
        w:nextFrame()
        local original = w.banners[1]
        w.group = "RAID"
        if not drinking then w.auras = {} end
        w:event("GROUP_ROSTER_UPDATE")
        if drinking then
            assert(not original.hidden)
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            w:nextFrame()
            expect(w.chat, "RAID " .. client.hold)
            expect(w.warnings, holdText("Mira"))
            expect(w.sounds, 8959)
            client.setCombat(w, true)
        end
        assert(original.hidden, "the pre-conversion Hold is still visible")
    end
end)

test("a new meal replaces the personal Hold during raid conversion", function()
    local w = new(copySave(personalHold))
    w:buffs(w:drink())
    w:nextFrame()
    local original = w.banners[1]
    assert(not original.hidden)
    w.group = "RAID"
    w.auras = { w:food() }
    w:event("GROUP_ROSTER_UPDATE")
    assert(original.hidden, "the previous meal's personal Hold is still visible")
    local replacement = w.banners[2]
    assert(not replacement.hidden)
    w:buffs()
    assert(replacement.hidden, "the replacement Hold is still visible after the meal")
end)

test("a personal Hold clears after a return to party before the first raid roster update", function()
    local w = new(copySave(personalHold))
    w.group = "RAID"
    w:buffs(w:drink())
    w:nextFrame()
    local original = w.banners[1]
    w.group = "PARTY"
    w:event("GROUP_ROSTER_UPDATE")
    assert(not original.hidden)
    w:buffs()
    assert(original.hidden, "the personal Hold is still visible after drinking ends")
end)

test("a waiting personal Hold clears when combat starts just after a switch between raid and party", function()
    for _, locked in ipairs({ false, true }) do
        local w = new(not locked and copySave(personalHold) or nil)
        w.locked = locked
        w.group = "RAID"
        w:buffs(w:drink())
        w:nextFrame()
        local own = w.banners[1]
        w.group = "PARTY"
        w:event("GROUP_ROSTER_UPDATE")
        assert(not own.hidden)
        client.setCombat(w, true)
        assert(own.hidden, "the waiting Hold is still visible in combat")
    end
end)

test("replacing a meal without a gap keeps one personal Hold until the break ends", function()
    for _, blocked in ipairs({ false, true }) do
        local w = new(not blocked and copySave(personalHold) or nil)
        w.locked = blocked
        w:buffs(w:drink(1), w:food(3))
        w:buffs(w:drink(2), w:food(3))
        w:buffs(w:drink(4))
        expect(w.warnings, holdText("Mira"))
        assert(not w.banners[1].hidden, "the personal Hold cleared while drinking")
        w:buffs()
        assert(w.banners[1].hidden, "the personal Hold is still visible after the break")
        w:buffs(w:drink(5))
        if blocked then
            expect(w.warnings, holdText("Mira"), doneText("Mira"), holdText("Mira"))
        else
            expect(w.warnings, holdText("Mira"), holdText("Mira"))
        end
    end
end)

test("hidden buffs keep the personal Hold through a raid conversion followed by a reload", function()
    local w = new(nil, function(world) world.locked = true end)
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink())
    expect(w.warnings, holdText("Mira"))
    w.aurasSecret = true
    w:event("UNIT_AURA", "player")
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    w:event("PLAYER_LOGOUT")
    w = new(copySave(w.api.HoldThePullDB), function(world)
        world.group, world.locked, world.reloading, world.auras = "RAID", true, true, { world:drink() }
    end)
    w:event("GROUP_JOINED", 1, "Party-A")
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    w:nextFrame()
    w:buffs()
    expect(w.chat, "RAID " .. client.hold, "RAID " .. client.done)
    expect(w.warnings, doneText("Mira"))
end)

test("an unnamed raid reads each slot once at Hold and only a new raid hears it again", function()
    local raidHold = "RAID " .. client.hold
    for _, replaced in ipairs({ false, true }) do
        local w = new(nil, function(world) world.group = "RAID" end)
        local read, slots = w.api.GetUnitName, {}
        w.api.GetUnitName = function(unit)
            if unit:match("^raid") then slots[#slots + 1] = unit end
            return read(unit)
        end
        w:buffs(w:drink())
        expect(w.chat, raidHold)
        table.sort(slots)
        expect(slots, "raid1", "raid2", "raid3")

        w:nextFrame()
        w.group = nil
        w:event("GROUP_ROSTER_UPDATE")
        w:nextFrame()
        if replaced then w.roster.raid2, w.roster.raid3 = { "Nox" }, { "Zed" } end
        w.group = "RAID"
        w:event("GROUP_JOINED", 1, "Raid-B")
        expect(w.chat, raidHold, replaced and raidHold or nil)
    end
end)

test("a blocked break in a party the game never named keeps one Hold after a reload", function()
    for _, dungeon in ipairs({ false, true }) do
        local function setup(w)
            w.locked = true
            if not dungeon then return end
            w.zone = "party"
            local member = w.api.IsInGroup
            w.api.IsInGroup = function(category) return category == 2 or member(category) end
        end
        local w = new(nil, setup)
        w:buffs(w:drink())
        expect(w.warnings, holdText("Mira"))
        w:event("PLAYER_LOGOUT")
        w = new(copySave(w.api.HoldThePullDB), function(world)
            setup(world)
            world.reloading, world.auras = true, { world:drink() }
        end)
        w:nextFrame()
        w.roster.party2 = { "Nox" }
        w:event("GROUP_ROSTER_UPDATE")
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:nextFrame()
        w:buffs()
        expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
        client.expectAudibleBanners(w, doneText("Mira"))
    end
end)

test("reloading during a blocked break and replacing the meal does not repeat the personal Hold", function()
    local w = new(nil, function(world) world.locked = true end)
    w:event("GROUP_JOINED", 1, "Party-A")
    w:buffs(w:drink())
    expect(w.warnings, holdText("Mira"))
    for _, hidden in ipairs({ true, false }) do
        w.aurasSecret = hidden
        w:event("UNIT_AURA", "player")
        w:event("PLAYER_LOGOUT")
        w = new(copySave(w.api.HoldThePullDB), function(world)
            world.locked, world.reloading, world.auras = true, true, { world:drink() }
        end)
        w:event("GROUP_JOINED", 1, "Party-A")
        w:nextFrame()
        expect(w.warnings)
        expect(w.sounds)
    end
    w:event("PLAYER_LEAVING_WORLD")
    w.zone, w.aurasSecret = "party", true
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w.aurasSecret = false
    w:buffs(w:drink(2))
    w:buffs(w:drink(2), w:food(3))
    w:buffs(w:food(3))
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.warnings)
    expect(w.sounds)
    w.group = "PARTY"
    w:event("GROUP_ROSTER_UPDATE")
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "PARTY " .. client.hold)
    expect(w.warnings)
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
    w:buffs(w:drink(4))
    expect(w.warnings, doneText("Mira"), holdText("Mira"))
end)

for _, transition in ipairs({ { "PARTY", "PARTY" }, { "PARTY", "RAID" }, { "RAID", "PARTY" } }) do
    local origin, destination = unpack(transition)
    local startLine = origin .. " " .. client.hold
    local interrupted = destination .. " Break interrupted, back in the fight."
    local toggled = origin == destination
    local change = toggled and "disabling Hold sharing" or ("converting " .. origin .. " to " .. destination)
    test("interruption clears the original Hold after " .. change, function()
        for _, chatEnabled in ipairs({ false, true }) do
            local sender, start, id = startTaggedBreak(origin, "Party-A", chatEnabled)
            local peer = new(nil, function(w) w.group = origin end)
            peer:event("GROUP_JOINED", 1, "Party-A")
            peer:receive(start, "Lin", origin)
            peer:receive("D3:a1", "Paz Other", origin)
            local original, other = peer.banners[1], peer.banners[2]
            assert(not original.hidden and not other.hidden)

            sender:nextFrame()
            if toggled then
                sender:set("shareHold", false)
            else
                sender.group, peer.group = destination, destination
                peer:event("GROUP_ROSTER_UPDATE")
                sender:event("GROUP_ROSTER_UPDATE")
            end
            client.setCombat(sender, true)
            client.setCombat(peer, true)
            sender:buffs()
            sender:event("PLAYER_STARTED_MOVING")
            expect(sender.warnings, hold, linInterrupted)
            if chatEnabled then expect(sender.chat, startLine, interrupted) end
            local clear = "I1:" .. id
            expect(sender.markers, origin .. " " .. start, destination .. " " .. clear)
            peer:receive(clear, "Paz Other", destination)
            peer:receive("I1:a1", "Lin", destination)
            assert(not original.hidden and not other.hidden)
            peer:receive(clear, "Lin", destination)
            assert(original.hidden, "the original Hold is still visible")
            assert(not other.hidden)
            expect(peer.warnings, hold, pazHold, linInterrupted)

            peer:receive(clear, "Lin", destination)
            peer:receive("F1:" .. id, "Lin", destination)
            client.setCombat(peer, false)
            peer:receive(start, "Lin", destination)
            client.setCombat(sender, false)
            sender:set("shareHold", true)
            sender.group = origin
            sender:event("GROUP_ROSTER_UPDATE")
            sender:event("ADDON_RESTRICTION_STATE_CHANGED")
            sender:advance(6)
            client.expectAudibleBanners(peer, hold, pazHold, linInterrupted)
            expect(peer.printed)
            expect(sender.markers, origin .. " " .. start, destination .. " " .. clear)
            if chatEnabled then
                expect(sender.chat, startLine, interrupted)
            else
                expect(sender.chat)
            end
            assert(sender.blockedCalls == 0)

            peer:event("PLAYER_LOGOUT")
            local reloaded = new(copySave(peer.api.HoldThePullDB), function(w)
                w.group, w.reloading = destination, true
            end)
            reloaded:event("GROUP_JOINED", 1, "Party-A")
            reloaded:receive(start, "Lin", destination)
            reloaded:receive("F1:" .. id, "Lin", destination)
            expect(reloaded.warnings)
            expect(reloaded.sounds)
        end
    end)
end

test("a returning teammate can finish an untagged Hold after their banner clears", function()
    for _, fight in ipairs({ false, true }) do
        local sender = new({ breaksEnabled = false }, function(w)
            w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
        end)
        local peer = new()
        peer:event("GROUP_JOINED", 1, "A")
        sender:buffs(sender:drink())
        peer:receive(sender.markers[1]:match("^PARTY (.+)$"), "Lin")
        sender:nextFrame()
        sender.group, peer.roster.party1 = nil, { "Nox" }
        sender:event("GROUP_ROSTER_UPDATE")
        peer:event("GROUP_ROSTER_UPDATE")
        assert(peer.banners[1].hidden)
        sender.group, peer.roster.party1 = "PARTY", { "Lin" }
        sender:event("GROUP_JOINED", 1, "A")
        peer:event("GROUP_ROSTER_UPDATE")
        if fight then client.setCombat(sender, true) else sender:buffs() end
        local finish = sender.markers[2]:match("^PARTY (.+)$")
        peer:receive(finish, "Lin")
        peer:receive(finish, "Lin")
        client.expectAudibleBanners(peer, hold, fight and linInterrupted or done)
    end
end)

test("a new group Hold replaces the same sender's banner across a raid conversion", function()
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    local start = taggedBreak("PARTY", "Party-A")
    peer:receive(start, "Lin")
    peer.group = "RAID"
    peer:event("GROUP_ROSTER_UPDATE")
    assert(not peer.banners[1].hidden)
    local replacement, _, finish = taggedBreak("RAID", "Party-A")
    peer:receive(replacement, "Lin")
    assert(peer.banners[1].hidden and not peer.banners[2].hidden)
    peer:receive(finish, "Lin")
    assert(peer.banners[2].hidden)
    client.expectAudibleBanners(peer, hold, hold, done)
end)

test("returning to party after a raid conversion restores the matching Done and sound", function()
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    local start, _, finish = taggedBreak("PARTY", "Party-A")
    peer:receive(start, "Lin")
    peer.group = "RAID"
    peer:event("GROUP_ROSTER_UPDATE")
    peer.group = "PARTY"
    peer:event("GROUP_ROSTER_UPDATE")
    assert(not peer.banners[1].hidden)
    peer:receive(finish, "Lin")
    assert(peer.banners[1].hidden)
    client.expectAudibleBanners(peer, hold, done)
end)

test("a party that becomes a raid mid-break gets the shared Done, which clears the original Hold", function()
    for _, transition in ipairs({ { "PARTY", "RAID" }, { "RAID", "PARTY" } }) do
        local origin, destination = unpack(transition)
        local sender, start, id = startTaggedBreak(origin, "Party-A", true)
        local peer = new(nil, function(w) w.group = origin end)
        peer:event("GROUP_JOINED", 1, "Party-A")
        peer:receive(start, "Lin")
        sender:nextFrame()
        sender.group, peer.group = destination, destination
        peer:event("GROUP_ROSTER_UPDATE")
        sender:event("GROUP_ROSTER_UPDATE")
        sender:buffs()
        expect(sender.chat, origin .. " " .. client.hold, destination .. " " .. client.done)
        expect(sender.markers, origin .. " " .. start, destination .. " F1:" .. id)
        peer:receive("F1:a1", "Lin")
        assert(not peer.banners[1].hidden, "an older break's Done cleared the open Hold")
        peer:receive("F1:" .. id, "Lin")
        assert(peer.banners[1].hidden, "the original Hold is still visible")
        peer:receive("F1:" .. id, "Lin")
        client.expectAudibleBanners(peer, hold, done)
    end
end)

test("a replacement home retires the old Hold and ignores its interruption after conversion", function()
    local sender, start, id = startTaggedBreak("PARTY", "Party-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(start, "Lin")
    local original = peer.banners[1]

    peer.group, sender.group = "RAID", "RAID"
    peer:event("GROUP_ROSTER_UPDATE")
    sender:event("GROUP_ROSTER_UPDATE")
    peer:event("GROUP_JOINED", 1, "Party-B")
    assert(original.hidden)
    local _, replacement = startTaggedBreak("RAID", "Party-B")
    peer:receive(replacement, "Lin")
    sender:nextFrame()
    client.setCombat(sender, true)
    sender:buffs()
    local clear = assert(sender.markers[2]):match("^RAID (I1:%x+)$")
    assert(clear == "I1:" .. id)
    peer:receive(clear, "Lin")
    assert(not peer.banners[2].hidden)
    expect(peer.warnings, hold, hold)
    expect(peer.sounds, 8959, 8959)
end)

test("standalone finishes clear only the sender's older Hold, even with Done muted", function()
    local w = new({ groupDone = false })
    local first = "dd1000abcdef0000000"
    w:receive("D3:" .. first .. "3", "Lin")
    w:receive("D3:" .. first .. "4", "Paz Other")
    local lin, paz = unpack(w.banners)
    w:receive("M1:" .. first .. "5", "Lin")
    w:receive("F2:" .. first .. "1", "Lin")
    w:receive("I2:" .. first .. "2", "Lin")
    assert(not lin.hidden, "an older break's finish cleared the open Hold")
    w:receive("F2:" .. first .. "6", "Paz Other")
    assert(paz.hidden and not lin.hidden)
    w:receive("I2:" .. first .. "7", "Lin")
    assert(lin.hidden)
    w:receive("I1:" .. first .. "3", "Lin")
    expect(w.warnings, hold, pazHold, "Lin is out of mana.", linInterrupted)
end)

test("a 1.2.2 finish text on the converted channel ends only its own Hold", function()
    local w = new()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive("D3:cd1000abcdef00000001:0", "Lin")
    w.group = "RAID"
    w:receive("C1:cd2000abcdef00000002", "Lin")
    assert(not w.banners[1].hidden)
    w:receive("C1:cd1000abcdef00000001", "Lin")
    assert(w.banners[1].hidden)
    w:receive("F1:cd1000abcdef00000001", "Lin")
    expect(w.warnings, hold)
    w:receive("D3:dd3000abcdef00000003:0", "Lin")
    w:receive("F1:dd3000abcdef00000003", "Lin")
    client.expectAudibleBanners(w, hold, hold, done)
end)

test("muting Hold still lets a raid conversion finish the break with Interrupted", function()
    local w = new({ groupHold = false })
    local start, id = taggedBreak("PARTY", "Party-A")
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive(start, "Lin")
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("I1:" .. id, "Lin")
    client.expectAudibleBanners(w, linInterrupted)
end)

test("a teammate's Done still shows after they restart their computer and you miss their Hold", function()
    local peer = new()
    for index, uptime in ipairs({ 500000, 60 }) do
        local sender = new({ breaksEnabled = false }, function(w)
            w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
            w.now, w.serverNow = uptime, 1000000 + index * 600
        end)
        sender:buffs(sender:drink())
        sender:nextFrame()
        sender:buffs()
        peer:receive(assert(sender.markers[2]:match("^PARTY (F1:%x+)$")), "Lin")
    end
    client.expectAudibleBanners(peer, done, done)
end)

test("a 1.2.2 teammate can start again at lower uptime without replaying the previous break", function()
    local first, second = "dde0000410000411dcd6500d7168a001", "dde0000410000411dcdc6b964f647002"
    local restarted, nextDrink = "dde0000410000410000ea60cc6690001", "dde00004100004100014c19e961b8002"
    for _, missed in ipairs({ false, true }) do
        local peer = new()
        peer:event("GROUP_JOINED", 1, "A")
        peer:receive("F1:" .. first, "Lin")
        peer:receive("F1:" .. second, "Lin")
        peer:advance(90)
        if not missed then peer:receive("D3:" .. restarted .. ":0", "Lin") end
        peer:receive("F1:" .. restarted, "Lin")
        peer:receive("F1:" .. nextDrink, "Lin")
        peer:receive("D3:" .. first .. ":0", "Lin")
        peer:receive("F1:" .. second, "Lin")
        if missed then client.expectAudibleBanners(peer, done, done, done, done)
        else client.expectAudibleBanners(peer, done, done, hold, done, done) end
    end
end)

test("a 1.2.2 teammate's Holds still show after they restart their computer or change versions", function()
    -- The released sender shares its Hold as a banner and its Done only as chat, so no finish arrives here.
    local before = { "dde0000410000410225510025c400001", "dde00004100004102263b60b43266002" }
    local restart = { "dde0000410000410000ea60cc6690001", "dde00004100004100014c19e961b8002" }
    local secondComputer = "dde00004100004102237c404ae261001"
    for _, change in ipairs({ "restart", "relog", "switch" }) do
        local peer = new()
        peer:event("GROUP_JOINED", 1, "A")
        -- We join too late to hear the other computer's first break before the switch.
        if change ~= "switch" then peer:receive("D3:" .. before[1] .. ":0", "Lin") end
        peer:receive("D3:" .. before[2] .. ":0", "Lin")
        client.expectAudibleBanners(peer, unpack({ hold, hold }, change == "switch" and 2 or 1))
        if change == "relog" then
            peer:event("PLAYER_LOGOUT")
            peer = new(copySave(peer.api.HoldThePullDB), function(w) w.serverNow = 1000090 end)
            peer:event("GROUP_JOINED", 1, "A")
        else
            peer:advance(90)
        end
        if change == "switch" then
            peer:receive("D3:" .. secondComputer .. ":0", "Lin")
            peer:receive("F1:" .. secondComputer, "Lin")
            client.expectAudibleBanners(peer, hold, hold, done)
        else
            for _, id in ipairs(restart) do peer:receive("D3:" .. id .. ":0", "Lin") end
            peer:receive("D3:" .. before[2] .. ":0", "Lin")
            if change == "relog" then client.expectAudibleBanners(peer, hold, hold)
            else client.expectAudibleBanners(peer, hold, hold, hold, hold) end
        end
    end
    local start, _, finish = taggedBreak("PARTY", "A")
    for _, missed in ipairs({ false, true }) do
        local peer = new()
        peer:event("GROUP_JOINED", 1, "A")
        peer:receive(start, "Lin")
        if missed then
            peer:receive("F1:" .. before[1], "Lin")
        else
            peer:advance(30)
            peer:receive("D3:" .. before[1] .. ":0", "Lin")
        end
        client.expectAudibleBanners(peer, hold, missed and done or hold)
        peer:advance(30)
        peer:receive(start, "Lin")
        peer:receive(finish, "Lin")
        client.expectAudibleBanners(peer, hold, missed and done or hold)
    end
end)

test("a late 1.2.2 finish leaves the open Hold alone but one from a restarted computer ends it", function()
    local open = "dde000041000041022725c0cd3c0f003"
    for _, case in ipairs({ { "dde0000410000410225510025c400001", false },
        { "dde000041000041020e6da0c51912001", false },
        { "dde0000410000410000ea60cc6690001", true } }) do
        local peer = new()
        peer:event("GROUP_JOINED", 1, "A")
        peer:receive("D3:" .. open .. ":0", "Lin")
        peer:advance(90)
        peer:receive("F1:" .. case[1], "Lin")
        client.expectAudibleBanners(peer, hold, case[2] and done or nil)
        peer:receive("F1:" .. open, "Lin")
        peer:receive("F1:" .. case[1], "Lin")
        client.expectAudibleBanners(peer, hold, done)
    end
end)

test("a teammate's upgrade replaces the old uptime clock even if you miss their next Hold", function()
    -- After 25 days up, the old clock's milliseconds are a larger number than the server's seconds.
    local legacy = ("dde000041000041%08xd7168a001"):format(25 * 24 * 60 * 60 * 1000)
    local sender = new({ breaksEnabled = false }, function(w) w.serverNow = 1798063200 end)
    sender:event("GROUP_JOINED", 1, "A")
    sender:buffs(sender:drink())
    sender:nextFrame()
    sender:buffs()
    local finish = assert(sender.markers[2]:match("^PARTY (F1:%x+)$"))
    for _, finished in ipairs({ false, true }) do
        local peer = new()
        peer:event("GROUP_JOINED", 1, "A")
        peer:receive("D3:" .. legacy .. ":0", "Lin")
        if finished then peer:receive("F1:" .. legacy, "Lin") end
        peer:receive(finish, "Lin")
        peer:receive("F1:" .. legacy, "Lin")
        client.expectAudibleBanners(peer, hold, done, finished and done or nil)
    end
end)

test("a second group Hold hides the first before an interruption clears the second", function()
    local w = new()
    local first, second = "dd1000abcdef00000001", "dd3000abcdef00000002"
    w:receive("D3:" .. first .. ":0", "Lin")
    w:advance(2)
    assert(not w.banners[1].hidden)
    w:receive("D3:" .. second .. ":0", "Lin")
    expect(w.warnings, hold, hold)
    local original, replacement = unpack(w.banners)
    assert(original.hidden, "the previous group Hold is still visible")
    assert(not replacement.hidden)
    w:receive("I1:" .. second, "Lin")
    client.expectAudibleBanners(w, hold, hold, linInterrupted)
    assert(replacement.hidden and not w.banners[3].hidden)
end)

test("interruption hides just the matching player's Hold", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    w:receive("D3:a1", "Paz Other")
    local lin, paz = w.banners[1], w.banners[2]
    w:receive("I1:a2", "Lin")
    w:receive("I1:a1", "Mira")
    assert(not lin.hidden and not paz.hidden)
    w:receive("I1:a1", "Lin")
    w:receive("F1:a1", "Lin")
    assert(lin.hidden and not paz.hidden)
    client.expectAudibleBanners(w, hold, pazHold, linInterrupted)
end)

test("Done hides the matching Hold in combat and a later interruption leaves Done visible", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    client.setCombat(w, true)
    w:receive("F1:a1", "Lin")
    expect(w.warnings, hold, done)
    assert(w.banners[1].hidden, "Lin's Hold is still visible after Done")
    w:receive("I1:a1", "Lin")
    assert(not w.banners[2].hidden)
    client.setCombat(w, false)
    client.expectAudibleBanners(w, hold, done)
end)

test("a finished Hold's late interruption leaves the banner that reused its slot", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    local holdBanner = w.banners[1]
    w:advance(6)
    w:receive("D3:a1", "Paz Other")
    assert(holdBanner.hidden and w.banners[2].line == holdBanner.line)
    w:receive("I1:a1", "Lin")
    expect(client.visibleBanners(w), pazHold, linInterrupted)
end)

test("a banner that can't be drawn goes to private chat and gives its slot back", function()
    local w, peer, line = new(), new(), "|cffFFD100HoldThePull:|r |cffFF9C85%s|r"
    w.bannerFailure, peer.bannerFailure = true, true
    w:buffs(w:drink())
    expect(w.chat, "PARTY Hold the pull, eating/drinking.")
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    expect(w.printed, line:format(holdText("Mira")))
    w.addon.banner.show("Mana", nil, "A|B")
    expect(w.printed, line:format(holdText("Mira")), line:format("A||B is out of mana."))
    peer:receive("D3:" .. id .. ":0", "Lin")
    peer:receive("F1:" .. id, "Lin")
    peer:nextFrame()
    expect(peer.printed, line:format(hold), line:format(done))
    assert(not peer.bannerFrame.OnUpdate)

    peer.bannerFailure = nil
    for number = 1, 4 do peer:receive("M1:b" .. number, "Lin") end
    assert(#client.visibleBanners(peer) == 4 and #peer.printed == 2)
end)

for _, key in ipairs({ "enabled", "bannersEnabled", "bannerOpenWorld" }) do
    test("a group Hold still clears after " .. key .. " goes off and on again", function()
        for _, finish in ipairs({ "I1:", "F1:" }) do
            for _, during in ipairs({ false, true }) do
                local w = new()
                w:receive("D3:a1", "Lin")
                w:set(key, false)
                w:event("GROUP_ROSTER_UPDATE")
                assert(not w.banners[1].hidden)
                if not during then w:set(key, true) end
                w:receive(finish .. "a1", "Lin")
                assert(w.banners[1].hidden, "the Hold is stuck on screen")
                if during then w:set(key, true) end
                w:receive(finish .. "a1", "Lin")
                local shown = finish == "I1:" and linInterrupted or done
                client.expectAudibleBanners(w, hold, not during and shown or nil)
            end
        end
    end)
end

test("a group Hold kept while paused still ends when its sender or group leaves", function()
    for _, change in ipairs({ "sender", "group" }) do
        local w = new()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:receive("D3:a1", "Lin")
        w:set("enabled", false)
        if change == "sender" then
            w.roster.party1 = { "Nox" }
            w:event("GROUP_ROSTER_UPDATE")
        else
            w:event("GROUP_LEFT", 1, "Party-A")
        end
        assert(w.banners[1].hidden, change)
        w.roster.party1 = { "Lin" }
        w:set("enabled", true)
        w:event("GROUP_ROSTER_UPDATE")
        w:receive("I1:a1", "Lin")
        client.expectAudibleBanners(w, hold)
    end
end)

local function instanceGroup(w)
    w.group, w.zone = "INSTANCE_CHAT", "party"
end

-- A reload that repeats no join event, like the ones Forever can give.
local function reloadPeer(w, change, startup)
    w:event("PLAYER_LOGOUT")
    return new(copySave(w.api.HoldThePullDB), function(world)
        world.group, world.zone, world.now, world.serverNow = w.group, w.zone, w.now, w.serverNow
        world.roster, world.reloading = w.roster, true
        if change then change(world) end
    end, startup)
end

local function taggedInstanceBreak(home)
    local sender = new({ breaksEnabled = false }, function(world)
        instanceGroup(world)
        world.roster.player, world.roster.party1 = { "Lin" }, { "Mira" }
    end)
    sender:event("GROUP_JOINED", 2, home)
    sender:buffs(sender:drink())
    local start, id = assert(sender.markers[1]):match("^INSTANCE_CHAT (D3:(%x+):0)$")
    assert(#id == 32)
    return start, id
end

test("an instance group Hold still pairs with its finish after one or more reloads", function()
    for _, joined in ipairs({ false, true }) do
        for _, finish in ipairs({ "I1:a1", "F1:a1" }) do
            for reloads = 1, 3 do
                local w = new(nil, instanceGroup)
                if joined then w:event("GROUP_JOINED", 2, "Instance-A") end
                w:receive("D3:a1", "Lin")
                expect(w.warnings, hold)
                for _ = 1, reloads do
                    w:advance(20)
                    w = reloadPeer(w)
                end
                w:receive(finish, "Lin")
                w:receive(finish, "Lin")
                client.expectAudibleBanners(w, finish == "I1:a1" and linInterrupted or done)
            end
        end
    end
end)

test("an instance group's saved receipts hold no names and go away with the group, viewer or login", function()
    for _, change in ipairs({ "none", "left at login", "left after", "left event", "another instance", "another viewer",
        "ordinary login", "banners off" }) do
        local w = new(nil, instanceGroup)
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:receive("D3:a1", "Lin")
        w:event("PLAYER_LOGOUT")
        for key in pairs(w.api.HoldThePullDB.instancePeerHolds.peers) do assert(key:match("^%x+$")) end
        w = reloadPeer(w, function(world)
            if change == "another viewer" then world.roster.player = { "Mira", "North" } end
            if change == "left at login" then world.group, world.zone = "PARTY", "none" end
        end, function(world, loaded)
            loaded()
            world:event("PLAYER_LOGIN")
            if change == "left event" then world:event("GROUP_LEFT", 2, "Instance-A") end
            if change == "another instance" then world:event("GROUP_JOINED", 2, "Instance-B") end
            world:event("GROUP_ROSTER_UPDATE")
            world:event("PLAYER_ENTERING_WORLD", change == "ordinary login", change ~= "ordinary login")
        end)
        if change == "left after" then
            w.group = "PARTY"
            w:event("GROUP_ROSTER_UPDATE")
        elseif change == "banners off" then
            w = reloadPeer(w, function(world) world.roster.party1 = { secret } end)
            w:set("bannersEnabled", false)
            w:event("GROUP_ROSTER_UPDATE")
            w:set("bannersEnabled", true)
            w.roster.party1 = { "Lin" }
        end
        instanceGroup(w)
        w:event("GROUP_ROSTER_UPDATE")
        w:receive("I1:a1", "Lin")
        client.expectAudibleBanners(w, change == "none" and linInterrupted or nil)
        w:receive("D3:a2", "Lin")
        client.expectAudibleBanners(w, change == "none" and linInterrupted or hold)
    end
end)

test("an instance group's ten-second Hold gap survives reloads and ends when you leave", function()
    for reloads = 0, 2 do
        for _, left in ipairs({ false, "group", "for another instance" }) do
            local w = new(nil, instanceGroup)
            w:event("GROUP_JOINED", 2, "Instance-A")
            w:receive("D3:a1", "Lin")
            w:receive("F1:a1", "Lin")
            for _ = 1, reloads do
                w:advance(1)
                w = reloadPeer(w)
            end
            if left == "for another instance" then
                w:event("GROUP_JOINED", 2, "Instance-B")
            elseif left then
                w.group = "PARTY"
                w:event("GROUP_ROSTER_UPDATE")
                instanceGroup(w)
                w:event("GROUP_ROSTER_UPDATE")
            end
            local before = #w.sounds
            w:advance(9.875 - w.now)
            w:receive("D3:a2", "Lin")
            assert(#w.sounds == before + (left and 1 or 0))
            w:advance(0.125)
            w:receive("D3:a3", "Lin")
            assert(#w.sounds == before + 1 and w.warnings[#w.warnings] == hold)
        end
    end
end)

test("party and instance Holds are saved separately through a reload", function()
    local function overlap(w)
        w.group, w.zone, w.homeNames = "PARTY", "party", { "Lin", "Paz Other" }
        w.api.IsInGroup = function() return true end
    end
    local w = new(nil, overlap)
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive("D3:a1", "Lin", "PARTY")
    w:receive("D3:a2", "Paz Other", "INSTANCE_CHAT")
    expect(w.warnings, hold, pazHold)
    w = reloadPeer(w, overlap)
    w:receive("I1:a1", "Lin", "INSTANCE_CHAT")
    w:receive("I1:a2", "Paz Other", "PARTY")
    expect(w.warnings)
    w:receive("I1:a1", "Lin", "PARTY")
    w:receive("I1:a2", "Paz Other", "INSTANCE_CHAT")
    client.expectAudibleBanners(w, linInterrupted, "Paz Other's break was interrupted, back in the fight.")
end)

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test("a " .. channel .. " Hold survives several reloads that never repeat the join", function()
        for reloads = 1, 4 do
            local w = new(nil, function(world) world.group = channel end)
            w:event("GROUP_JOINED", 1, "Party-A")
            w:receive("D3:a1", "Lin")
            for reload = 1, reloads do
                w:advance(20)
                w = reloadPeer(w)
                -- A Hold heard between reloads belongs to the same group.
                if reload == 1 and reloads > 1 then w:receive("D3:a2", "Paz Other") end
            end
            w:receive("I1:a1", "Lin")
            w:receive("I1:a2", "Paz Other")
            client.expectAudibleBanners(w, linInterrupted,
                reloads > 1 and "Paz Other's break was interrupted, back in the fight." or nil)
        end
    end)
end

test("a second reload keeps matched and hidden teammates' Holds together", function()
    local w = new()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive("D3:a1", "Lin")
    w:receive("D3:a2", "Paz Other")
    w = reloadPeer(w, function(world) world.roster.party2 = { secret } end)
    for _ = 1, 2 do
        w:advance(1)
        w = reloadPeer(w)
    end
    w:receive("I1:a1", "Lin")
    w.roster.party2 = { "Paz", "Other" }
    w:receive("I1:a2", "Paz Other")
    client.expectAudibleBanners(w, linInterrupted, "Paz Other's break was interrupted, back in the fight.")
end)

test("a hidden teammate's ten-second Hold gap keeps its deadline through a second reload", function()
    -- The server clock has whole seconds, so a new estimate at each reload would drift.
    local function wholeSeconds(world)
        world.api.GetServerTime = function() return math.floor(world.serverNow) end
    end
    local w = new(nil, wholeSeconds)
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive("D3:a1", "Lin")
    w:receive("D3:a2", "Paz Other")
    w:receive("F1:a2", "Paz Other")
    w:advance(0.9)
    w = reloadPeer(w, function(world)
        wholeSeconds(world)
        world.roster.party2 = { secret }
    end)
    w:advance(1.1)
    w = reloadPeer(w, wholeSeconds)
    w.roster.party2 = { "Paz", "Other" }
    w:advance(9.875 - w.now)
    w:receive("D3:a3", "Paz Other")
    expect(w.warnings)
    w:advance(0.125)
    w:receive("D3:a4", "Paz Other")
    client.expectAudibleBanners(w, pazHold)
end)

test("a restored group name only links reloads and ends with the group", function()
    for _, change in ipairs({ "none", "solo", "raid", "another party", "left", "another viewer" }) do
        local w = new()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:receive("D3:a1", "Lin")
        w = reloadPeer(w, function(world)
            if change == "another viewer" then world.roster.player = { "Mira", "North" } end
        end)
        w:receive("D3:a2", "Paz Other")
        if change == "solo" or change == "raid" then
            w.group = change == "raid" and "RAID" or nil
            w:event("GROUP_ROSTER_UPDATE")
            w.group = "PARTY"
            w:event("GROUP_ROSTER_UPDATE")
        elseif change == "another party" then
            w:event("GROUP_JOINED", 1, "Party-B")
        elseif change == "left" then
            w:event("GROUP_LEFT", 1, "Party-A")
        end
        w:event("PLAYER_LOGOUT")
        local saved = w.api.HoldThePullDB.peerHolds
        assert((saved and saved.home) == (change == "none" and "Party-A" or nil), change)
    end

    -- Without a join event, a Hold tagged for another party may still be from ours.
    local start = taggedBreak("PARTY", "Party-B")
    local w = new()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive("D3:a1", "Lin")
    w = reloadPeer(w)
    w:receive(start, "Paz Other")
    client.expectAudibleBanners(w, pazHold)
end)

test("an instance Hold heard while earlier teammates are hidden survives the next reload", function()
    for _, joined in ipairs({ false, true }) do
        local w = new(nil, instanceGroup)
        if joined then w:event("GROUP_JOINED", 2, "Instance-A") end
        w:receive("D3:a1", "Lin")
        w = reloadPeer(w, function(world) world.roster.party1 = { secret } end)
        w:receive("D3:a2", "Paz Other")
        expect(w.warnings, pazHold)
        w:advance(1)
        w = reloadPeer(w)
        w:receive("I1:a2", "Paz Other")
        w:advance(8.875)
        w:receive("D3:a3", "Paz Other")
        expect(w.warnings, pazInterrupted)
        w.roster.party1 = { "Lin" }
        w:receive("I1:a1", "Lin")
        expect(w.warnings, pazInterrupted, linInterrupted)
        w:advance(0.125)
        w:receive("D3:a4", "Paz Other")
        client.expectAudibleBanners(w, pazInterrupted, linInterrupted, pazHold)
    end

    -- The saved group's name still tells the next instance apart.
    local w = new(nil, instanceGroup)
    w:event("GROUP_JOINED", 2, "Instance-A")
    w:receive("D3:a1", "Lin")
    w = reloadPeer(w, function(world) world.roster.party1 = { secret } end)
    w:receive("D3:a2", "Paz Other")
    w = reloadPeer(w)
    w:event("GROUP_JOINED", 2, "Instance-B")
    w.roster.party1 = { "Lin" }
    w:receive("I1:a1", "Lin")
    w:receive("I1:a2", "Paz Other")
    client.expectAudibleBanners(w)
end)

test("an instance Hold heard before the group has a name survives a reload once it does", function()
    local start, id = taggedInstanceBreak("Instance-A")
    for _, reloaded in ipairs({ false, true }) do
        for _, replaced in ipairs({ false, true }) do
            local w = new(nil, instanceGroup)
            w:receive(start, "Lin")
            if reloaded then w = reloadPeer(w) end
            w:event("GROUP_JOINED", 2, "Instance-A")
            if replaced then w:event("GROUP_JOINED", 2, "Instance-B") end
            w:advance(1)
            w = reloadPeer(w)
            w:receive("I1:" .. id, "Lin")
            w:advance(8.875)
            w:receive("D3:a2", "Lin")
            client.expectAudibleBanners(w, replaced and hold or linInterrupted)
            if not replaced then
                w:advance(0.125)
                w:receive("D3:a3", "Lin")
                client.expectAudibleBanners(w, linInterrupted, hold)
            end
        end
    end
end)

test("a Hold heard before the roster shows a party or raid change isn't saved under the old group", function()
    for _, routes in ipairs({ { "PARTY", "RAID" }, { "RAID", "PARTY" } }) do
        for _, change in ipairs({ "none", "converted", "converted and back" }) do
            local w = new(nil, function(world) world.group = routes[1] end)
            w:event("GROUP_JOINED", 1, "Party-A")
            w:receive("D3:a1", "Lin")
            w = reloadPeer(w)
            if change ~= "none" then w.group = routes[2] end
            w:receive("D3:a2", "Paz Other")
            expect(w.warnings, pazHold)
            if change == "converted and back" then w.group = routes[1] end
            w:event("PLAYER_LOGOUT")
            local saved = w.api.HoldThePullDB.peerHolds
            assert((saved and saved.home) == (change == "none" and "Party-A" or nil), routes[1] .. " " .. change)
        end
    end
end)

test("an instance Hold's old finish stays silent after you leave before the reload finds its sender", function()
    for _, joined in ipairs({ false, true }) do
        for _, leave in ipairs({ "none", "startup", "later" }) do
            for _, named in ipairs({ false, true }) do
                local w = new(nil, instanceGroup)
                if joined then w:event("GROUP_JOINED", 2, "Instance-A") end
                w:receive("D3:a1", "Lin")
                w = reloadPeer(w, function(world) world.roster.party1 = { secret } end, function(world, loaded)
                    loaded()
                    world:event("PLAYER_LOGIN")
                    if leave == "startup" then world:event("GROUP_LEFT", 2, "Instance-A") end
                    world:event("PLAYER_ENTERING_WORLD", false, true)
                end)
                if leave == "later" then w:event("GROUP_LEFT", 2, "Instance-A") end
                if named then w:event("GROUP_JOINED", 2, leave == "none" and "Instance-A" or "Instance-B") end
                w.roster.party1 = { "Lin" }
                w:receive("F1:a1", "Lin")
                -- The first named join can't tell whether an untagged Hold is from this instance, so it ends it.
                local finished = leave == "none" and (joined or not named) and done or nil
                client.expectAudibleBanners(w, finished)
                w:receive("D3:a2", "Lin")
                client.expectAudibleBanners(w, leave == "none" and finished or leave ~= "none" and hold or nil)
            end
        end
    end
end)

test("an instance learned after a reload keeps its name when the roster can't be read at the next one", function()
    local start, id = taggedInstanceBreak("Instance-A")
    for _, joined in ipairs({ "Instance-A", "Instance-B" }) do
        local w = new(nil, instanceGroup)
        w:receive(start, "Lin")
        w = reloadPeer(w, function(world) world.roster.party1 = { secret } end)
        w:event("GROUP_JOINED", 2, "Instance-A")
        w.api.GetNumGroupMembers = function() return secret end
        w = reloadPeer(w)
        w:event("GROUP_JOINED", 2, joined)
        w.roster.party1 = { "Lin" }
        w:receive("I1:" .. id, "Lin")
        client.expectAudibleBanners(w, joined == "Instance-A" and linInterrupted or nil)
        -- Only a known old name lets the join end the ten-second gap.
        w:receive("D3:a2", "Lin")
        client.expectAudibleBanners(w, joined == "Instance-A" and linInterrupted or hold)
    end
end)

test("a hidden teammate's Hold isn't saved after an unannounced switch between party and raid", function()
    for _, routes in ipairs({ { "PARTY", "RAID" }, { "RAID", "PARTY" } }) do
        for _, change in ipairs({ "none", "unreadable", "converted" }) do
            local function hideLin(world) world.roster[routes[1] == "RAID" and "raid2" or "party1"] = { secret } end
            local w = new(nil, function(world) world.group = routes[1] end)
            w:event("GROUP_JOINED", 1, "Party-A")
            w:receive("D3:a1", "Lin")
            w = reloadPeer(w, hideLin)
            if change == "converted" then w.group = routes[2] end
            if change == "unreadable" then w.api.IsInRaid = function() return secret end end
            w = reloadPeer(w, function(world)
                world.group = routes[1]
                world.roster[routes[1] == "RAID" and "raid2" or "party1"] = { "Lin" }
            end)
            w:receive("I1:a1", "Lin")
            client.expectAudibleBanners(w, change ~= "converted" and linInterrupted or nil)
        end
    end
end)

test("a tagged instance Hold's old finish stays silent once you leave, even after another reload", function()
    local start, id = taggedInstanceBreak("Instance-A")
    local function check(joined, hidden, leave)
        local w = new(nil, instanceGroup)
        if joined then w:event("GROUP_JOINED", 2, "Instance-A") end
        w:receive(start, "Lin")
        expect(w.warnings, hold)
        if leave == "live" then w:event("GROUP_LEFT", 2, "Instance-A") end
        w = reloadPeer(w, function(world)
            if hidden then world.roster.party1 = { secret } end
        end, function(world, loaded)
            loaded()
            world:event("PLAYER_LOGIN")
            if leave == "startup" then world:event("GROUP_LEFT", 2, "Instance-A") end
            world:event("GROUP_ROSTER_UPDATE")
            world:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        if leave == "none" then
            -- An unreadable group is not a departure.
            local inGroup = w.api.IsInGroup
            w.api.IsInGroup = function() return secret end
            w:event("GROUP_ROSTER_UPDATE")
            w.api.IsInGroup = inGroup
            w:event("GROUP_ROSTER_UPDATE")
        else
            if leave == "after Lin" then
                w.roster.party1 = { "Nox" }
                w:event("GROUP_ROSTER_UPDATE")
            end
            if leave == "after Lin" or leave == "after reload" then w:event("GROUP_LEFT", 2, "Instance-A") end
            if leave == "unannounced" then
                w.group = "PARTY"
                w:event("GROUP_ROSTER_UPDATE")
                instanceGroup(w)
            end
            w:event("GROUP_JOINED", 2, "Instance-B")
        end
        w:receive("D3:a2", "Paz Other")
        w = reloadPeer(w, function(world) world.roster.party1 = { "Lin" } end)
        w:receive("F1:" .. id, "Lin")
        client.expectAudibleBanners(w, leave == "none" and done or nil)
    end
    for _, joined in ipairs({ false, true }) do
        for _, hidden in ipairs({ false, true }) do
            for _, leave in ipairs({ "none", "live", "startup", "after reload", "unannounced", "after Lin" }) do
                check(joined, hidden, leave)
            end
        end
    end
end)

test("a Hold tagged for the instance you just joined still finishes when the join arrives after it", function()
    local start, id = taggedInstanceBreak("Instance-B")
    for _, reloaded in ipairs({ false, true }) do
        local w = new(nil, instanceGroup)
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:receive("D3:a1", "Lin")
        w = reloadPeer(w)
        w:receive(start, "Paz Other")
        client.expectAudibleBanners(w, pazHold)
        if reloaded then
            w = reloadPeer(w, function(world) world.roster.party2 = { secret } end)
        end
        w:event("GROUP_JOINED", 2, "Instance-B")
        w.roster.party2 = { "Paz Other" }
        w:receive("F1:a1", "Lin")
        w:receive("F1:" .. id, "Paz Other")
        if reloaded then
            client.expectAudibleBanners(w, pazDone)
        else
            client.expectAudibleBanners(w, pazHold, pazDone)
        end
    end
end)

test("a restored Hold ends without an error while your own name can't be read", function()
    local w = new(nil, instanceGroup)
    w:event("GROUP_JOINED", 2, "Instance-A")
    w:receive("D3:a1", "Lin")
    w = reloadPeer(w)
    local player = w.roster.player
    w.roster.player = { secret }
    w:event("GROUP_JOINED", 2, "Instance-B")
    w.roster.player = player
    w:receive("F1:a1", "Lin")
    expect(w.warnings)
    w:receive("D3:a2", "Lin")
    w:receive("F1:a2", "Lin")
    client.expectAudibleBanners(w, hold, done)
end)

test("leaving an instance whose name a reload lost ends its tagged breaks but not a party's", function()
    local start, id = taggedInstanceBreak("Instance-A")
    local partyStart, partyID = select(2, startTaggedBreak("PARTY", "Party-A"))
    local function check(leave, reloading)
        local w = new()
        w:event("GROUP_JOINED", 1, "Party-A")
        w:receive(partyStart, "Paz Other")
        instanceGroup(w)
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:receive(start, "Lin")
        client.expectAudibleBanners(w, pazHold, hold)
        -- Lin and Paz leave first, so no receipt can name the instance after the reload.
        w.roster.party1, w.roster.party2 = { "Nox" }, { "Ode" }
        w:event("GROUP_ROSTER_UPDATE")
        w = reloadPeer(w, function(world)
            world.reloading = reloading
            if leave == "unannounced" then world.group, world.zone = "PARTY", "none" end
        end)
        if leave == "another instance" then
            w:event("GROUP_JOINED", 2, "Instance-B")
        elseif leave == "same instance" then
            w:event("GROUP_JOINED", 2, "Instance-A")
        end
        w = reloadPeer(w, function(world)
            instanceGroup(world)
            world.roster.party1, world.roster.party2 = { "Lin" }, { "Paz Other" }
        end)
        w:receive("F1:" .. id, "Lin")
        local finished = leave == "same instance" and done or nil
        client.expectAudibleBanners(w, finished)
        w.group, w.zone = "PARTY", "none"
        w:event("GROUP_ROSTER_UPDATE")
        w:receive("F1:" .. partyID, "Paz Other")
        if finished then
            client.expectAudibleBanners(w, finished, pazDone)
        else
            client.expectAudibleBanners(w, pazDone)
        end
    end
    for _, reloading in ipairs({ true, false }) do
        for _, leave in ipairs({ "same instance", "another instance", "unannounced" }) do check(leave, reloading) end
    end
end)

test("joining an instance clears a restored Hold from one whose name was never known", function()
    local oldStart, oldID = taggedInstanceBreak("Instance-A")
    local newStart, newID = taggedInstanceBreak("Instance-B")
    for _, hidden in ipairs({ false, true }) do
        for _, code in ipairs({ "F1:", "I1:" }) do
            for _, old in ipairs({ { oldStart, oldID }, { "D3:a1", "a1" } }) do
                local w = new(nil, instanceGroup)
                w:receive(old[1], "Lin")
                w:receive(newStart, "Paz Other")
                client.expectAudibleBanners(w, hold, pazHold)
                w = reloadPeer(w, function(world)
                    if hidden then world.roster.party1, world.roster.party2 = { secret }, { secret } end
                end)
                w:event("GROUP_JOINED", 2, "Instance-B")
                w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
                w:receive(code .. old[2], "Lin")
                expect(w.warnings)
                w:receive(code .. newID, "Paz Other")
                client.expectAudibleBanners(w, code == "F1:" and pazDone or pazInterrupted)
            end
        end
    end
end)

test("a Hold tagged for the next instance keeps Done and Interrupted through reloads before the join", function()
    local start, id = taggedInstanceBreak("Instance-B")
    for _, hidden in ipairs({ false, true }) do
        for reloads = 1, 2 do
            for _, code in ipairs({ "F1:", "I1:" }) do
                local w = new(nil, instanceGroup)
                w:event("GROUP_JOINED", 2, "Instance-A")
                w:receive("D3:a1", "Lin")
                w = reloadPeer(w)
                w:receive(start, "Paz Other")
                client.expectAudibleBanners(w, pazHold)
                for _ = 1, reloads do
                    w = reloadPeer(w, function(world)
                        if hidden then world.roster.party2 = { secret } end
                    end)
                end
                w:event("GROUP_JOINED", 2, "Instance-B")
                w.roster.party2 = { "Paz", "Other" }
                w:receive(code .. "a1", "Lin")
                expect(w.warnings)
                w:receive(code .. id, "Paz Other")
                client.expectAudibleBanners(w, code == "F1:" and pazDone or pazInterrupted)
            end
        end
    end
end)

test("leaving an instance after a new login ends its untagged breaks but not a party's", function()
    for _, code in ipairs({ "F1:", "I1:" }) do
        local w = new()
        w:receive("D3:a2", "Paz Other")
        instanceGroup(w)
        w:receive("D3:a1", "Lin")
        client.expectAudibleBanners(w, pazHold, hold)
        w = reloadPeer(w, function(world) world.reloading = false end)
        w:event("GROUP_LEFT", 2, "Instance-A")
        w:event("GROUP_JOINED", 2, "Instance-B")
        w:receive(code .. "a1", "Lin")
        expect(w.warnings)
        w.group, w.zone = "PARTY", "none"
        w:event("GROUP_ROSTER_UPDATE")
        w:receive("F1:a2", "Paz Other")
        client.expectAudibleBanners(w, pazDone)
    end
end)

test("changing instances while your own name can't be read ends the old break through another reload", function()
    for _, code in ipairs({ "F1:", "I1:" }) do
        local w = new(nil, instanceGroup)
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:receive("D3:a1", "Lin")
        w = reloadPeer(w)
        local player = w.roster.player
        w.roster.player = { secret }
        w:event("GROUP_JOINED", 2, "Instance-B")
        w.roster.player = player
        w = reloadPeer(w)
        w:receive(code .. "a1", "Lin")
        expect(w.warnings)
        w:receive("D3:a2", "Lin")
        w:receive(code .. "a2", "Lin")
        client.expectAudibleBanners(w, hold, code == "F1:" and done or linInterrupted)
    end
end)

test("a finished break saved by an earlier 1.3.0 build doesn't show Done again", function()
    -- Commit 200f00c saved these keys for Lin's breaks as seen by Mira.
    for channel, key in pairs({ PARTY = "131b878dcb0f", INSTANCE_CHAT = "d54d4efb5fee" }) do
        for _, reloading in ipairs({ true, false }) do
            local function enter(world)
                world.reloading = reloading
                if channel == "INSTANCE_CHAT" then instanceGroup(world) end
            end
            local w = new({ peerBreaks = { [key] = { id = "a1", at = 1000000 } } }, enter)
            w:receive("F1:a1", "Lin")
            expect(w.warnings)
            w:receive("D3:a2", "Lin")
            w:receive("F1:a2", "Lin")
            client.expectAudibleBanners(w, hold, done)
            w:event("PLAYER_LOGOUT")
            w = new(copySave(w.api.HoldThePullDB), enter)
            w:receive("F1:a2", "Lin")
            expect(w.warnings)
        end
    end
end)

test("ending a Hold while your own name can't be read leaves the same ID open in your other group", function()
    local function overlap(w)
        w.group, w.zone, w.homeNames = "PARTY", "party", { "Lin", "Paz Other" }
        w.api.IsInGroup = function() return true end
    end
    for _, ended in ipairs({ "INSTANCE_CHAT", "PARTY" }) do
        local open = ended == "PARTY" and "INSTANCE_CHAT" or "PARTY"
        local category, name = ended == "PARTY" and 1 or 2, ended == "PARTY" and "Party-A" or "Instance-A"
        local w = new(nil, overlap)
        w:event("GROUP_JOINED", category, name)
        w:receive("D3:a1", "Lin", ended)
        w:receive("D3:a1", "Paz Other", open)
        client.expectAudibleBanners(w, hold, pazHold)
        -- Paz is missing from this save, so only the open break can bring back Done.
        w.homeNames, w.roster.party2 = { "Lin", "Ode" }, { "Ode" }
        w = reloadPeer(w, function(world)
            overlap(world)
            world.homeNames = { "Lin", "Ode" }
        end)
        local player = w.roster.player
        w.roster.player = { secret }
        w:event("GROUP_LEFT", category, name)
        w.roster.player = player
        w.homeNames, w.roster.party2 = { "Lin", "Paz Other" }, { "Paz", "Other" }
        w:receive("F1:a1", "Lin", ended)
        expect(w.warnings)
        w:receive("F1:a1", "Paz Other", open)
        client.expectAudibleBanners(w, pazDone)
    end
end)

test("moving between named instances ends an untagged break that has no receipt but not a party's", function()
    for _, joined in ipairs({ "Instance-A", "Instance-B" }) do
        local w = new()
        w:receive("D3:a2", "Paz Other")
        instanceGroup(w)
        w:receive("D3:a1", "Lin")
        client.expectAudibleBanners(w, pazHold, hold)
        w = reloadPeer(w, function(world) world.reloading = false end)
        -- The first join can't tell whether the break is from this instance, so it stays open.
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:event("GROUP_JOINED", 2, joined)
        w = reloadPeer(w)
        w:receive("F1:a1", "Lin")
        local finished = joined == "Instance-A" and done or nil
        client.expectAudibleBanners(w, finished)
        w.group, w.zone = "PARTY", "none"
        w:event("GROUP_ROSTER_UPDATE")
        w:receive("F1:a2", "Paz Other")
        if finished then
            client.expectAudibleBanners(w, finished, pazDone)
        else
            client.expectAudibleBanners(w, pazDone)
        end
    end
end)

test("a live instance Hold survives a reload unless its sender is known to have left", function()
    local start, id = taggedInstanceBreak("Instance-B")
    local function check(roster, early, reloads, code)
        local w = new(nil, instanceGroup)
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:receive("D3:a1", "Lin")
        w = reloadPeer(w)
        if early then w:receive(start, "Paz Other") end
        w:event("GROUP_JOINED", 2, "Instance-B")
        if not early then w:receive(start, "Paz Other") end
        client.expectAudibleBanners(w, pazHold)
        local player = w.roster.player
        for _ = 1, reloads do
            if roster == "unreadable" then w.api.GetNumGroupMembers = function() return secret end end
            if roster == "hidden" then w.roster.party2 = { secret } end
            if roster == "own name" then w.roster.player = { secret } end
            if roster == "left" then w.roster.party2 = { "Ode" } end
            w = reloadPeer(w, function(world)
                world.roster.player = player
                -- Paz is back before the reload ends, so only the save can drop the Hold.
                if roster == "left" then world.roster.party2 = { "Paz", "Other" } end
            end)
        end
        w.roster.party2 = { "Paz", "Other" }
        if roster == "left" then
            w:receive(code .. id, "Paz Other")
            -- Done can show without its Hold. Interrupted needs one.
            client.expectAudibleBanners(w, code == "F1:" and pazDone or nil)
            return
        end
        w:receive(code .. id, "Paz Other")
        local finished = code == "F1:" and pazDone or pazInterrupted
        client.expectAudibleBanners(w, finished)
        -- The join ended the ten-second gap for a Hold heard before it.
        w:receive("D3:a2", "Paz Other")
        if early then
            client.expectAudibleBanners(w, finished, pazHold)
        else
            client.expectAudibleBanners(w, finished)
        end
    end
    for _, roster in ipairs({ "unreadable", "hidden", "own name", "left" }) do
        for _, early in ipairs({ true, false }) do
            for reloads = 1, 2 do
                for _, code in ipairs({ "I1:", "F1:" }) do check(roster, early, reloads, code) end
            end
        end
    end
end)

test("a hidden teammate's Hold is dropped at the next save only if a readable roster shows they left", function()
    local rosters = {
        { name = "another player", party2 = { "Ode" } },
        { name = "same name on our realm", party2 = { "Paz" } },
        { name = "still here", party2 = { "Paz", "Other" }, kept = true },
        { name = "still hidden", party2 = { secret }, kept = true },
    }
    for _, channel in ipairs({ "INSTANCE_CHAT", "PARTY" }) do
        local instance = channel == "INSTANCE_CHAT"
        for _, roster in ipairs(rosters) do
            local w = new(nil, instance and instanceGroup or nil)
            w:event("GROUP_JOINED", instance and 2 or 1, "Group-A")
            w:receive("D3:a1", "Paz Other")
            w:receive("D3:a2", "Lin")
            client.expectAudibleBanners(w, pazHold, hold)
            w = reloadPeer(w, function(world) world.roster.party2 = { secret } end)
            -- No roster event follows, so only the save can drop the Hold.
            w.roster.party2 = roster.party2
            w = reloadPeer(w, function(world) world.roster.party2 = { "Paz", "Other" } end)
            w:receive("I1:a1", "Paz Other")
            assert(#w.warnings == (roster.kept and 1 or 0), channel .. ", " .. roster.name)
            client.expectAudibleBanners(w, roster.kept and pazInterrupted or nil)
        end
    end
end)

local function parkOwnHold(settingsOverride, mealKind, locked)
    local w = new(settingsOverride and copySave(settingsOverride) or nil)
    w.locked = locked
    w.group = "RAID"
    local meal = mealKind == "food" and w:food(81, 30) or w:drink(81, 30)
    w:buffs(meal)
    w:nextFrame()
    w.group = "PARTY"
    w:event("GROUP_ROSTER_UPDATE")
    return w
end

test("parked pendingOwnHold finishes on buff clear, movement, combat and unchanged roster after dropHold", function()
    local ownHold = holdText("Mira")
    local ownDone = doneText("Mira")
    local ownInterrupted = "Mira's break was interrupted, back in the fight."
    local blockedHoldNotice =
        "|cffFFD100HoldThePull:|r |cffFF9C85Your Hold the pull alert was blocked and didn't go out.|r"

    -- UNIT_AURA fast-return: Food after seen cleared still retires pendingOwnHold and shows personal Done.
    local auraWorld = parkOwnHold(nil, "food", true)
    auraWorld.aurasSecret = true
    auraWorld:event("UNIT_AURA", "player")
    auraWorld.aurasSecret = false
    auraWorld:buffs()
    assert(auraWorld.banners[1].hidden)
    client.expectAudibleBanners(auraWorld, ownHold, ownDone)
    expect(auraWorld.printed, blockedHoldNotice)

    -- PLAYER_STARTED_MOVING works even with secret auras after dropHold cleared blockedHold.
    local moveWorld = parkOwnHold(nil, "drink", true)
    moveWorld.aurasSecret = true
    moveWorld:event("PLAYER_STARTED_MOVING")
    assert(moveWorld.banners[1].hidden)
    client.expectAudibleBanners(moveWorld, ownHold, ownDone)
    expect(moveWorld.printed, blockedHoldNotice)

    -- PLAYER_REGEN_DISABLED flows through watchedHoldFinish so personal Interrupted shows.
    local combatWorld = parkOwnHold(nil, "drink", true)
    client.setCombat(combatWorld, true)
    assert(combatWorld.banners[1].hidden)
    client.expectAudibleBanners(combatWorld, ownHold, ownInterrupted)
    expect(combatWorld.printed, blockedHoldNotice)

    -- Unchanged GROUP_ROSTER_UPDATE sees ended meal (Done) or going solo (silent clear).
    local rosterDoneWorld = parkOwnHold(nil, "drink", true)
    rosterDoneWorld.auras = {}
    rosterDoneWorld:event("GROUP_ROSTER_UPDATE")
    assert(rosterDoneWorld.banners[1].hidden)
    client.expectAudibleBanners(rosterDoneWorld, ownHold, ownDone)
    expect(rosterDoneWorld.printed, blockedHoldNotice)

    local rosterSoloWorld = parkOwnHold(nil, "drink", true)
    rosterSoloWorld.group = nil
    rosterSoloWorld:event("GROUP_ROSTER_UPDATE")
    assert(rosterSoloWorld.banners[1].hidden)
    client.expectAudibleBanners(rosterSoloWorld, ownHold)
    expect(rosterSoloWorld.printed, blockedHoldNotice)
end)

test("parked pendingOwnHold keeps death, disabling, non-blocked silence and duplicate-Hold suppression intact",
function()
    local ownHold = holdText("Mira")
    local ownDone = doneText("Mira")

    local deadWorld = parkOwnHold(nil, "drink", true)
    deadWorld.dead = true
    deadWorld:event("PLAYER_DEAD")
    assert(deadWorld.banners[1].hidden)
    client.expectAudibleBanners(deadWorld, ownHold)

    local disabledWorld = parkOwnHold(nil, "drink", true)
    disabledWorld:set("enabled", false)
    assert(disabledWorld.banners[1].hidden)
    client.expectAudibleBanners(disabledWorld, ownHold)

    local silentMove = parkOwnHold(personalHold, "drink", false)
    silentMove:event("PLAYER_STARTED_MOVING")
    assert(silentMove.banners[1].hidden)
    client.expectAudibleBanners(silentMove, ownHold)

    local silentCombat = parkOwnHold(personalHold, "drink", false)
    client.setCombat(silentCombat, true)
    assert(silentCombat.banners[1].hidden)
    client.expectAudibleBanners(silentCombat, ownHold)

    -- Unlocking and handing off to a new group sends Hold once without duplicating personal Hold.
    local handoffWorld = parkOwnHold(nil, "drink", true)
    handoffWorld.locked = false
    handoffWorld.roster.party2 = { "Ode" }
    handoffWorld:event("GROUP_ROSTER_UPDATE")
    expect(handoffWorld.chat, "PARTY " .. client.hold)
    client.expectAudibleBanners(handoffWorld, ownHold)
    handoffWorld:nextFrame()
    handoffWorld:buffs()
    expect(handoffWorld.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
    client.expectAudibleBanners(handoffWorld, ownHold, ownDone)

    -- Returning to a party that already heard Hold after parking pendingOwnHold suppresses a duplicate Hold.
    local toldWorld = new()
    toldWorld:event("GROUP_JOINED", 1, "Party-A")
    local drink = toldWorld:drink(81, 30)
    toldWorld:buffs(drink)
    toldWorld:nextFrame()
    expect(toldWorld.chat, "PARTY " .. client.hold)
    toldWorld.locked = true
    toldWorld:event("GROUP_LEFT", 1, "Party-A")
    toldWorld.group = "RAID"
    toldWorld:event("GROUP_JOINED", 1, "Party-B")
    toldWorld:buffs(drink)
    toldWorld.group = "PARTY"
    toldWorld:event("GROUP_LEFT", 1, "Party-B")
    toldWorld:event("GROUP_JOINED", 1, "Party-A")
    toldWorld:event("GROUP_ROSTER_UPDATE")
    toldWorld.locked = false
    toldWorld.roster.party2 = { "Ode" }
    toldWorld:event("GROUP_ROSTER_UPDATE")
    expect(toldWorld.chat, "PARTY " .. client.hold)
    client.expectAudibleBanners(toldWorld, ownHold)
    toldWorld:nextFrame()
    toldWorld:buffs()
    expect(toldWorld.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
    client.expectAudibleBanners(toldWorld, ownHold, ownDone)
end)

test("queued showAfterCombat Done shows after reload without GROUP_JOINED while keeping mismatch and departure guards",
function()
    local _, payload, id = startTaggedBreak("PARTY", "Home-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Home-A")
    peer:receive(payload, "Lin")
    peer.zone = secret
    peer:receive("F1:" .. id, "Lin")
    client.expectAudibleBanners(peer, hold)
    peer:event("PLAYER_LOGOUT")
    local db = copySave(peer.api.HoldThePullDB)

    -- Without GROUP_JOINED after reload, maybeSameGroup lets the queued Done fire once zone is readable.
    local reloaded = new(copySave(db), function(w)
        w.reloading, w.serverNow, w.zone = true, peer.serverNow, secret
    end)
    reloaded:event("GROUP_ROSTER_UPDATE")
    expect(reloaded.warnings)
    reloaded.zone = "none"
    reloaded:event("PLAYER_REGEN_ENABLED")
    client.expectAudibleBanners(reloaded, done)

    -- A known group mismatch still retires the queued Done.
    local mismatched = new(copySave(db), function(w)
        w.reloading, w.serverNow, w.zone = true, peer.serverNow, secret
    end)
    mismatched:event("GROUP_JOINED", 1, "Home-B")
    mismatched.zone = "none"
    mismatched:event("PLAYER_REGEN_ENABLED")
    expect(mismatched.warnings)

    -- A proven departure in a complete roster still retires the queued Done.
    local departed = new(copySave(db), function(w)
        w.reloading, w.serverNow, w.zone = true, peer.serverNow, secret
    end)
    departed.roster.party1 = { "Ode" }
    departed:event("GROUP_ROSTER_UPDATE")
    departed.roster.party1 = { "Lin" }
    departed.zone = "none"
    departed:event("PLAYER_REGEN_ENABLED")
    expect(departed.warnings)
end)

test("queued showAfterCombat Done resolves across same-home party and raid conversion", function()
    local _, payload, id = startTaggedBreak("PARTY", "Home-A")

    -- Ready when converting PARTY -> RAID: shows Done via active RAID route and records RAID history.
    local ready = new()
    ready:event("GROUP_JOINED", 1, "Home-A")
    ready:receive(payload, "Lin")
    ready.zone = secret
    ready:receive("F1:" .. id, "Lin")
    client.expectAudibleBanners(ready, hold)
    ready.zone = "none"
    ready.group = "RAID"
    ready:event("GROUP_ROSTER_UPDATE")
    client.expectAudibleBanners(ready, hold, done)
    ready:receive("F1:" .. id, "Lin", "RAID")
    client.expectAudibleBanners(ready, hold, done)

    -- Unreadable zone during conversion keeps showAfterCombat queued on RAID, then shows when readable.
    local deferred = new()
    deferred:event("GROUP_JOINED", 1, "Home-A")
    deferred:receive(payload, "Lin")
    deferred.zone = secret
    deferred:receive("F1:" .. id, "Lin")
    deferred.group = "RAID"
    deferred:event("GROUP_ROSTER_UPDATE")
    client.expectAudibleBanners(deferred, hold)
    deferred.zone = "none"
    deferred:event("PLAYER_REGEN_ENABLED")
    client.expectAudibleBanners(deferred, hold, done)

    -- Disabled zone during conversion retires showAfterCombat before conversion handling.
    local disabled = new({ bannerOpenWorld = false })
    disabled.zone = "party"
    disabled:event("GROUP_JOINED", 1, "Home-A")
    disabled:receive(payload, "Lin")
    disabled.zone = secret
    disabled:receive("F1:" .. id, "Lin")
    disabled.zone = "none"
    disabled.group = "RAID"
    disabled:event("GROUP_ROSTER_UPDATE")
    disabled.zone = "party"
    disabled:event("PLAYER_REGEN_ENABLED")
    client.expectAudibleBanners(disabled, hold)
end)

test("converted pending showAfterCombat Done persists across reload under the active route", function()
    for _, routes in ipairs({ { "PARTY", "RAID" }, { "RAID", "PARTY" } }) do
        local fromRoute, toRoute = routes[1], routes[2]
        local _, payload, id = startTaggedBreak(fromRoute, "Home-A")

        -- Convert while zone is unreadable, then reload before zone becomes readable.
        local peer = new(nil, function(w) w.group = fromRoute end)
        peer:event("GROUP_JOINED", 1, "Home-A")
        peer:receive(payload, "Lin")
        peer.zone = secret
        peer:receive("F1:" .. id, "Lin")
        peer.group = toRoute
        peer:event("GROUP_ROSTER_UPDATE")
        peer:event("PLAYER_LOGOUT")
        local db = copySave(peer.api.HoldThePullDB)
        assert(db.peerHolds and db.peerHolds.route == toRoute, fromRoute .. "->" .. toRoute)

        -- Reloading into the active route delivers Done once zone becomes readable, without duplicating replays.
        local reloaded = new(copySave(db), function(w)
            w.reloading, w.group, w.serverNow, w.zone = true, toRoute, peer.serverNow, secret
        end)
        reloaded:event("GROUP_ROSTER_UPDATE")
        expect(reloaded.warnings)
        reloaded.zone = "none"
        reloaded:event("PLAYER_REGEN_ENABLED")
        client.expectAudibleBanners(reloaded, done)
        reloaded:receive("F1:" .. id, "Lin", toRoute)
        client.expectAudibleBanners(reloaded, done)

        -- Mismatched home group after reload still retires the converted pending Done.
        local mismatched = new(copySave(db), function(w)
            w.reloading, w.group, w.serverNow, w.zone = true, toRoute, peer.serverNow, secret
        end)
        mismatched:event("GROUP_JOINED", 1, "Home-B")
        mismatched.zone = "none"
        mismatched:event("PLAYER_REGEN_ENABLED")
        expect(mismatched.warnings)

        -- Proven departure on the active route after reload still retires the converted pending Done.
        local departed = new(copySave(db), function(w)
            w.reloading, w.group, w.serverNow, w.zone = true, toRoute, peer.serverNow, secret
        end)
        local linSlot = toRoute == "RAID" and "raid2" or "party1"
        departed.roster[linSlot] = { "Ode" }
        departed:event("GROUP_ROSTER_UPDATE")
        departed.roster[linSlot] = { "Lin" }
        departed.zone = "none"
        departed:event("PLAYER_REGEN_ENABLED")
        expect(departed.warnings)

        -- F1 on the converted route while zone is unreadable persists on immediate logout without a roster update.
        local lateFinish = new(nil, function(w) w.group = fromRoute end)
        lateFinish:event("GROUP_JOINED", 1, "Home-A")
        lateFinish:receive(payload, "Lin")
        lateFinish.group = toRoute
        lateFinish:event("GROUP_ROSTER_UPDATE")
        lateFinish.zone = secret
        lateFinish:receive("F1:" .. id, "Lin", toRoute)
        lateFinish:event("PLAYER_LOGOUT")
        local lateDB = copySave(lateFinish.api.HoldThePullDB)
        assert(lateDB.peerHolds and lateDB.peerHolds.route == toRoute)
        local afterLate = new(lateDB, function(w)
            w.reloading, w.group, w.serverNow, w.zone = true, toRoute, lateFinish.serverNow, secret
        end)
        afterLate.zone = "none"
        afterLate:event("PLAYER_REGEN_ENABLED")
        client.expectAudibleBanners(afterLate, done)

        -- Unannounced conversion before logout still persists the same-home pending Done under the active route.
        local unannounced = new(nil, function(w) w.group = fromRoute end)
        unannounced:event("GROUP_JOINED", 1, "Home-A")
        unannounced:receive(payload, "Lin")
        unannounced.zone = secret
        unannounced:receive("F1:" .. id, "Lin")
        unannounced.group = toRoute
        unannounced:event("PLAYER_LOGOUT")
        local unannouncedDB = copySave(unannounced.api.HoldThePullDB)
        assert(unannouncedDB.peerHolds and unannouncedDB.peerHolds.route == toRoute)
        local afterUnannounced = new(unannouncedDB, function(w)
            w.reloading, w.group, w.serverNow, w.zone = true, toRoute, unannounced.serverNow, secret
        end)
        afterUnannounced.zone = "none"
        afterUnannounced:event("PLAYER_REGEN_ENABLED")
        client.expectAudibleBanners(afterUnannounced, done)

        -- Unreadable route at logout after conversion falls back to activeHomeRoute on the converted route.
        local unreadable = new(nil, function(w) w.group = fromRoute end)
        unreadable:event("GROUP_JOINED", 1, "Home-A")
        unreadable:receive(payload, "Lin")
        unreadable.zone = secret
        unreadable:receive("F1:" .. id, "Lin")
        unreadable.group = toRoute
        unreadable:event("GROUP_ROSTER_UPDATE")
        unreadable.api.IsInRaid = function() return secret end
        unreadable:event("PLAYER_LOGOUT")
        local unreadableDB = copySave(unreadable.api.HoldThePullDB)
        assert(unreadableDB.peerHolds and unreadableDB.peerHolds.route == toRoute)
        local afterUnreadable = new(unreadableDB, function(w)
            w.reloading, w.group, w.serverNow, w.zone = true, toRoute, unreadable.serverNow, secret
        end)
        afterUnreadable.zone = "none"
        afterUnreadable:event("PLAYER_REGEN_ENABLED")
        client.expectAudibleBanners(afterUnreadable, done)
    end
end)

test("savePeers filters unmatched pending home receipts against a complete roster on logout", function()
    local _, pLin, idLin = startTaggedBreak("PARTY", "Home-A")
    local _, pPaz, idPaz = startTaggedBreak("PARTY", "Home-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Home-A")
    peer:receive(pLin, "Lin")
    peer:receive(pPaz, "Paz Other")
    peer:event("PLAYER_LOGOUT")
    local savedDB = copySave(peer.api.HoldThePullDB)
    local origTime = assert(savedDB.peerHolds.timeAtSave)
    local origServer = assert(savedDB.peerHolds.serverAtSave)

    local function countKeys(t)
        local n = 0
        for _ in pairs(t) do n = n + 1 end
        return n
    end

    local function reloadUnmatched(mutate)
        local w = new(copySave(savedDB), function(world)
            world.reloading, world.serverNow, world.now = true, peer.serverNow + 2, peer.now + 2
            local read = world.api.GetUnitName
            world.api.GetUnitName = function() return secret end
            world.restoreName = function() world.api.GetUnitName = read end
        end)
        w.restoreName()
        if mutate then mutate(w) end
        w:event("PLAYER_LOGOUT")
        return w
    end

    -- Complete roster with Lin gone keeps only Paz, preserves timestamps, and does not set matched.
    local filtered = reloadUnmatched(function(w)
        w.roster.party1 = { "Paz", "Other" }
        w.roster.party2 = nil
        w.api.GetNumGroupMembers = function() return 2 end
    end)
    local kept = assert(filtered.api.HoldThePullDB.peerHolds)
    assert(countKeys(kept.peers) == 1)
    assert(kept.timeAtSave == origTime and kept.serverAtSave == origServer)
    assert(kept.matched == nil)
    local check = new(copySave(filtered.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.now = true, filtered.serverNow, filtered.now
    end)
    check:receive("I1:" .. idLin, "Lin")
    expect(check.warnings)
    check:receive("I1:" .. idPaz, "Paz Other")
    client.expectAudibleBanners(check, pazInterrupted)

    -- Complete roster with no matching pending peers returns nil.
    local empty = reloadUnmatched(function(w)
        w.roster.party1 = { "Ode" }
        w.roster.party2 = nil
        w.api.GetNumGroupMembers = function() return 2 end
    end)
    assert(empty.api.HoldThePullDB.peerHolds == nil)

    -- Incomplete or unreadable roster leaves unresolved saved receipts unchanged.
    for _, mode in ipairs({ "incomplete", "unreadable" }) do
        local unchanged = reloadUnmatched(function(w)
            if mode == "incomplete" then
                w.roster.party1 = { secret }
            else
                w.api.GetUnitName = function() return secret end
            end
        end)
        local preserved = assert(unchanged.api.HoldThePullDB.peerHolds)
        assert(countKeys(preserved.peers) == 2)
        assert(preserved.timeAtSave == origTime and preserved.serverAtSave == origServer)
        assert(preserved.matched == nil)
    end
end)

test("logout cleans up confirmed instance departure before peerBreaks while keeping unknown or pending instance peers",
function()
    local function instanceBreak(id)
        local sender = new(nil, function(w) w.group, w.zone = "INSTANCE_CHAT", "party" end)
        sender:event("GROUP_JOINED", 2, id)
        sender:buffs(sender:drink())
        local payload = assert(sender.markers[1]:match("^INSTANCE_CHAT (D3:%x+:%d+)$"))
        return payload, assert(payload:match("^D3:(%x+):"))
    end

    -- Confirmed departure on logout clears instancePeerHolds and closes open instance peerBreaks.
    local p1, id1 = instanceBreak("Inst-1")
    local departed = new(nil, function(w) w.group, w.zone = "INSTANCE_CHAT", "party" end)
    departed:event("GROUP_JOINED", 2, "Inst-1")
    departed:receive(p1, "Lin", "INSTANCE_CHAT")
    client.expectAudibleBanners(departed, hold)
    departed.group = nil
    departed:event("PLAYER_LOGOUT")
    assert(departed.api.HoldThePullDB.instancePeerHolds == nil)
    local afterDepart = new(copySave(departed.api.HoldThePullDB), function(w)
        w.reloading, w.group, w.zone, w.serverNow = true, "INSTANCE_CHAT", "party", departed.serverNow
    end)
    afterDepart:receive("F1:" .. id1, "Lin", "INSTANCE_CHAT")
    expect(afterDepart.warnings)

    -- Unknown instance membership preserves instance peers across reload.
    local unknown = new(nil, function(w) w.group, w.zone = "INSTANCE_CHAT", "party" end)
    unknown:event("GROUP_JOINED", 2, "Inst-1")
    unknown:receive(p1, "Lin", "INSTANCE_CHAT")
    unknown.api.IsInGroup = function() return secret end
    unknown:event("PLAYER_LOGOUT")
    assert(unknown.api.HoldThePullDB.instancePeerHolds ~= nil)
    local afterUnknown = new(copySave(unknown.api.HoldThePullDB), function(w)
        w.reloading, w.group, w.zone, w.serverNow = true, "INSTANCE_CHAT", "party", unknown.serverNow
    end)
    afterUnknown:receive("I1:" .. id1, "Lin", "INSTANCE_CHAT")
    client.expectAudibleBanners(afterUnknown, linInterrupted)

    -- Pending instance join preserves instance peers even while IsInGroup(2) is still false.
    local p2, id2 = instanceBreak("Inst-2")
    local pending = new(nil, function(w) w.group, w.zone = "INSTANCE_CHAT", "party" end)
    pending:receive(p2, "Lin", "INSTANCE_CHAT")
    pending.group = nil
    pending:event("GROUP_JOINED", 2, "Inst-2")
    pending:event("PLAYER_LOGOUT")
    assert(pending.api.HoldThePullDB.instancePeerHolds ~= nil)
    local afterPending = new(copySave(pending.api.HoldThePullDB), function(w)
        w.reloading, w.group, w.zone, w.serverNow = true, "INSTANCE_CHAT", "party", pending.serverNow
    end)
    afterPending:receive("I1:" .. id2, "Lin", "INSTANCE_CHAT")
    client.expectAudibleBanners(afterPending, linInterrupted)
end)

test("logout preserves live home holds, unexpired history, and fallback home route when roster is unreadable",
function()
    local _, pLin, idLin = startTaggedBreak("PARTY", "Home-A")

    -- Incomplete roster preserves live PARTY Hold and unexpired history.
    local incomplete = new()
    incomplete:event("GROUP_JOINED", 1, "Home-A")
    incomplete:receive(pLin, "Lin")
    incomplete:receive("M1:a1", "Paz Other")
    incomplete.roster.party1, incomplete.roster.party2 = { secret }, { secret }
    incomplete:event("PLAYER_LOGOUT")
    assert(incomplete.api.HoldThePullDB.peerHolds ~= nil)
    local afterIncomplete = new(copySave(incomplete.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.now = true, incomplete.serverNow, incomplete.now
    end)
    afterIncomplete:receive("I1:" .. idLin, "Lin")
    afterIncomplete:receive("M1:a1", "Paz Other")
    client.expectAudibleBanners(afterIncomplete, linInterrupted)

    -- Unreadable homeRosterRoute with no savedPeers falls back to live holds.PARTY and cached viewer.
    local noRouteHold = new()
    noRouteHold:event("GROUP_JOINED", 1, "Home-A")
    noRouteHold:receive(pLin, "Lin")
    noRouteHold.api.IsInGroup = function() return secret end
    noRouteHold.api.GetUnitName = function() return secret end
    noRouteHold:event("PLAYER_LOGOUT")
    assert(noRouteHold.api.HoldThePullDB.peerHolds and noRouteHold.api.HoldThePullDB.peerHolds.route == "PARTY")
    local afterNoRoute = new(copySave(noRouteHold.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.now = true, noRouteHold.serverNow, noRouteHold.now
    end)
    afterNoRoute:receive("I1:" .. idLin, "Lin")
    client.expectAudibleBanners(afterNoRoute, linInterrupted)

    -- Unreadable homeRosterRoute with empty holds and no savedPeers falls back to unexpired RAID channelHistory.
    local raidHist = new(nil, function(w) w.group = "RAID" end)
    raidHist:event("GROUP_JOINED", 1, "Raid-A")
    raidHist:receive("M1:b2", "Lin", "RAID")
    raidHist.api.IsInGroup = function() return secret end
    raidHist:event("PLAYER_LOGOUT")
    assert(raidHist.api.HoldThePullDB.peerHolds and raidHist.api.HoldThePullDB.peerHolds.route == "RAID")
    local afterRaidHist = new(copySave(raidHist.api.HoldThePullDB), function(w)
        w.reloading, w.group, w.serverNow, w.now = true, "RAID", raidHist.serverNow, raidHist.now
    end)
    afterRaidHist:receive("M1:b2", "Lin", "RAID")
    expect(afterRaidHist.warnings)

    -- Unreadable viewer with uncached recipient skips nil keys cleanly without crashing.
    local nilKey = new()
    nilKey:event("GROUP_JOINED", 1, "Home-A")
    nilKey:receive("M1:c3", "Lin")
    nilKey.api.IsInGroup = function() return secret end
    nilKey.api.GetUnitName = function() return secret end
    nilKey:event("PLAYER_LOGOUT")
    assert(nilKey.api.HoldThePullDB.peerHolds == nil)

    -- Unreadable roster on logout preserves a matched live Hold (via entry.key) alongside an unmatched pending receipt.
    local _, pPaz, idPaz = startTaggedBreak("PARTY", "Home-A")
    local both = new()
    both:event("GROUP_JOINED", 1, "Home-A")
    both:receive(pLin, "Lin")
    both:receive(pPaz, "Paz Other")
    both:event("PLAYER_LOGOUT")
    local partialReload = new(copySave(both.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.now = true, both.serverNow, both.now
        w.roster.party2 = { secret }
    end)
    partialReload.api.IsInGroup = function() return secret end
    partialReload.api.GetUnitName = function() return secret end
    partialReload:event("PLAYER_LOGOUT")
    local afterBoth = new(copySave(partialReload.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.now = true, partialReload.serverNow, partialReload.now
    end)
    afterBoth:receive("I1:" .. idLin, "Lin")
    afterBoth:receive("I1:" .. idPaz, "Paz Other")
    client.expectAudibleBanners(afterBoth, linInterrupted, pazInterrupted)
end)

test("HOME group events clear stale instance holds and refreshRecipients hides removed instance banners as fallback",
function()
    local sender = new(nil, function(w) w.group, w.zone = "INSTANCE_CHAT", "party" end)
    sender:event("GROUP_JOINED", 2, "Inst-1")
    sender:buffs(sender:drink())
    local payload = assert(sender.markers[1]:match("^INSTANCE_CHAT (D3:%x+:%d+)$"))
    local id = assert(payload:match("^D3:(%x+):"))

    for _, homeEvent in ipairs({ "GROUP_JOINED", "GROUP_FORMED", "GROUP_LEFT" }) do
        local inInstance = true
        local w = new(nil, function(world)
            world.zone = "party"
            world.homeNames = { "Lin", "Paz Other" }
            local inGroup = world.api.IsInGroup
            world.api.IsInGroup = function(category)
                if category == 2 then return inInstance end
                return inGroup(category)
            end
        end)
        w:event("GROUP_JOINED", 2, "Inst-1")
        w:receive(payload, "Lin", "INSTANCE_CHAT")
        assert(not w.banners[1].hidden, homeEvent)
        inInstance = false
        w:event(homeEvent, 1, "Home-A")
        assert(w.banners[1].hidden, homeEvent)
        inInstance = true
        w:receive("F1:" .. id, "Lin", "INSTANCE_CHAT")
        client.expectAudibleBanners(w, hold)
    end

    -- Fallback hide inside refreshRecipients when instanceMembership flips false after observeInstance.
    local w = new(nil, function(world) world.group, world.zone = "INSTANCE_CHAT", "party" end)
    w:receive(payload, "Lin", "INSTANCE_CHAT")
    assert(not w.banners[1].hidden)
    local calls = 0
    local inGroup = w.api.IsInGroup
    w.api.IsInGroup = function(category)
        if category == 2 then
            calls = calls + 1
            return calls == 1
        end
        return inGroup(category)
    end
    w:event("GROUP_ROSTER_UPDATE")
    assert(w.banners[1].hidden)
    w.api.IsInGroup = inGroup
    w:receive("I1:" .. id, "Lin", "INSTANCE_CHAT")
    client.expectAudibleBanners(w, hold)
end)

report("Roster security scenarios", 163)
