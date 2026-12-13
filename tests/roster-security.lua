local client = dofile("tests/client.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local generator = dofile("tests/generator.lua")
local new, expect, secret, done = client.new, client.expect, client.secret, client.done
local copySave = client.copySave
local hold = "Hold the pull, Lin is eating/drinking."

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
            cases[#cases + 1] = { pipes .. unicode .. pipes .. tail .. pipes, unicode .. tail }
        end
    end
    return cases
end

local function holdText(name, seconds)
    local text = "Hold the pull, " .. name .. " is eating/drinking"
    return text .. (seconds and (", ready in about %ds."):format(seconds) or ".")
end

for _, output in ipairs({ "warnings", "printed" }) do
    local prefix = output == "printed" and "[HoldThePull] " or ""
    for _, timed in ipairs({ false, true }) do
        local mode = timed and "timed" or "normal"
        test("roster text peer " .. output .. " " .. mode, function()
            for _, group in ipairs({ "PARTY", "RAID", "INSTANCE_CHAT", "overlap" }) do
                for _, namesCase in ipairs(rosterTextCases()) do
                    local raw, plain = unpack(namesCase)
                    local sender, display = raw .. " Suárez", plain .. " Suárez"
                    local w = new(nil, function(world)
                        if output == "printed" then world.api.RaidWarningUtil = nil end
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
                    local seconds = timed and 17
                    local expected = prefix .. holdText(display, seconds)
                    if sender ~= display then w:receive("D3:a1:0", display) end
                    expect(w[output])
                    w:receive("D3:a1:" .. (seconds or 0), sender)
                    expect(w[output], expected)
                    w:advance(10)
                    if sender ~= display then w:receive("F1:a1", display) end
                    expect(w[output], expected)
                    if timed then client.setCombat(w, true) end
                    w:receive("F1:a1", sender)
                    if timed then
                        expect(w[output], expected)
                        client.setCombat(w, false)
                    end
                    expect(w[output], expected, prefix .. done)
                end
            end
        end)

        test("roster text own " .. output .. " " .. mode, function()
            for _, namesCase in ipairs(rosterTextCases()) do
                local raw, plain = unpack(namesCase)
                local w = new({ bannerCountdown = timed, chatTime = false }, function(world)
                    if output == "printed" then world.api.RaidWarningUtil = nil end
                    world.regionalNames = true
                    world.roster.player = { raw, "Suárez" }
                    world.mana = 40
                end)
                w:buffs(w:drink(1, 7.125))
                w:advance(0.25)
                w:power(45)
                w:advance(0.625)
                w:power(50)
                local expected = prefix .. holdText(plain, timed and 6)
                expect(w[output], expected)
                w:nextFrame()
                w:power(100)
                w:advance(1)
                expect(w[output], expected)
                expect(w.chat, "PARTY Hold the pull, eating/drinking.", "PARTY " .. done)
            end
        end)
    end
end

for _, entry in ipairs({ "slash", "settings" }) do
    test("roster text preview " .. entry, function()
        for _, namesCase in ipairs(rosterTextCases()) do
            local raw, plain = unpack(namesCase)
            local w = new(nil, function(world) world.roster.player = { "Ren", raw } end)
            if entry == "slash" then
                w.api.SlashCmdList.HTP("test")
            else
                settings.findRow(w.option, "Preview Banner").buttonClick()
            end
            expect(w.warnings, holdText("Ren " .. plain))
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
            w:receive("D3:a1:0", sender)
        end
        expect(w.warnings)
        w:receive("D3:a1:0", "fERN-aSH wEST-wIND")
        expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.")
        w:receive("F1:a1", "Fern-Ash West-Wind")
        expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.", done)
    end)
end

test("198d4bf namesake Hold intervals and Done belong to the full roster identity", function()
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
            w:receive("D3:a1:0", a)
            w:receive("D3:a2:0", a)
            w:receive("F1:a1", b)
            w:receive("D3:b1:0", b)
            w:receive("F1:b1", a)
            w.showSurname = not show
            if same then
                expect(w.warnings)
                expect(w.sounds)
            else
                local warning = "Hold the pull, %s is eating/drinking."
                local firstBanner = warning:format(show and a or first)
                local secondBanner = warning:format(show and b or first)
                expect(w.warnings, firstBanner, secondBanner)
                w:receive("F1:b1", b)
                w:receive("F1:a1", a)
                expect(w.warnings, firstBanner, secondBanner, done, done)
                expect(w.sounds, 8959, 8959)
            end
        end
    end
end)

test("sender normalization happens before roster matching and cannot change a queued Done", function()
    local w = new(nil, names)
    w.api.Ambiguate = function(sender, mode)
        assert(mode == "none")
        if sender == "Wire Name" then return "Fern-Ash West-Wind" end
    end
    w:receive("D3:a1:0", "Wire Name")
    w.combat = true
    w:receive("F1:a1", "Wire Name")
    w:event("GROUP_ROSTER_UPDATE")
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.", done)
end)

for _, regional in ipairs({ false, true }) do
    for _, show in ipairs({ false, true }) do
        for _, combined in ipairs({ false, true }) do
            local fix = "198d4bf surname preference"
            if combined and regional then
                fix = show and "c4a03b5 empty full lookup" or "d265ded combined first name"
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
                local eta = random(60)
                w:receive("D3:b1:" .. eta, fullPeer:upper())
                if combined and regional and show then w.api.GetUnitName = function() return nil end end
                w.api.SlashCmdList.HTP("test")
                local full = not regional or show
                local warning = ("Hold the pull, %s is eating/drinking, ready in about %ds."):format(
                    full and fullPeer or first, eta)
                local preview = "Hold the pull, " .. (full and fullSelf or first) .. " is eating/drinking."
                expect(w.warnings, warning, preview)
                expect(w.markers)
                expect(w.chat)
            end)
        end
    end
end

test("missing first-name helpers split a readable full name on the literal client separator", function()
    local w = new(nil, names)
    w.regionalNames = true
    w.api.NameUtil = nil
    w.api.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "." } }
    w.roster.party1 = { "Fern-Ash.West-Wind" }
    w:receive("D3:a1:0", "Fern-Ash.West-Wind")
    w.api.Constants = nil
    w.api.SlashCmdList.HTP("test")
    local banner = "Hold the pull, Fern-Ash is eating/drinking."
    expect(w.warnings, banner, banner)
end)

test("missing name and preference APIs keep preview local and require a readable full roster match", function()
    local w = new(nil, names)
    w.api.Ambiguate, w.api.RegionalUniqueNamesEnabled, w.api.C_PlayerInfo = nil, nil, nil
    w.api.NameUtil, w.api.Constants = nil, nil
    w:receive("D3:b1:0", "Fern-Ash East")
    expect(w.warnings, "Hold the pull, Fern-Ash is eating/drinking.")
    w.api.GetUnitName, w.api.UnitName = nil, nil
    w:receive("D3:a1:0", "Fern-Ash West-Wind")
    w.api.SlashCmdList.HTP("test")
    expect(w.warnings, "Hold the pull, Fern-Ash is eating/drinking.", "Hold the pull, Player is eating/drinking.")
end)

test("the full-name formatter can supply roster and preview names when GetUnitName is unavailable", function()
    local w = new(nil, names)
    w.api.NameUtil.FormatUnitNameForDisplay = w.api.GetUnitName
    w.api.GetUnitName = nil
    w:receive("D3:a1:0", "Fern-Ash West-Wind")
    w.api.SlashCmdList.HTP("test")
    expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.",
        "Hold the pull, Fern-Ash Vale is eating/drinking.")
end)

test("a readable full roster match can receive while a different slot is unreadable", function()
    local w = new(nil, names)
    w.roster.party2 = { secret }
    w:receive("D3:a1:0", "Fern-Ash East")
    expect(w.warnings)
    w:receive("D3:a1:0", "Fern-Ash West-Wind")
    expect(w.warnings, "Hold the pull, Fern-Ash West-Wind is eating/drinking.")
end)

test("unreadable sender or local identity cannot admit a Hold", function()
    local w = new(nil, names)
    local normalize = w.api.Ambiguate
    for _, bad in ipairs({ secret, "", " ", "-", " Fern-Ash East", "Fern-Ash East ", "-Fern-Ash East",
        "Fern-Ash East-", "Fern-Ash\tEast", "Fern-Ash\0East", "Placeholder", ("a"):rep(129) }) do
        w.roster.party2 = { bad }
        w.api.Ambiguate = function() return bad end
        w:receive("D3:a1:0", "Fern-Ash East")
    end
    w.api.Ambiguate = normalize
    names(w)
    w.roster.player = { secret }
    w:receive("D3:a1:0", "Fern-Ash East")
    expect(w.warnings)
    expect(w.sounds)
end)

test("secret viewer preferences and first-name results keep the surname hidden", function()
    local w = new(nil, names)
    w.api.RegionalUniqueNamesEnabled = function() return secret end
    w.api.C_PlayerInfo.ShouldDisplaySurname = function() return secret end
    w.api.NameUtil.GetUnitFirstName = function() return secret end
    w.api.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = secret } }
    w:receive("D3:b1:0", "Fern-Ash East")
    w.api.SlashCmdList.HTP("test")
    local banner = "Hold the pull, Fern-Ash is eating/drinking."
    expect(w.warnings, banner, banner)
end)

for _, args in ipairs({ { "GROUP_LEFT", 1, "Party-1" }, { "GROUP_ROSTER_UPDATE" } }) do
    local event = args[1]
    test(event .. " clears open Holds and queued Dones before rejoining", function()
        local w = new()
        w:receive("D3:a1:0", "Lin")
        w:receive("D3:a2:0", "Paz Other")
        w:advance(10)
        w.combat = true
        w:receive("F1:a2", "Paz Other")

        w.group = nil
        w:event(unpack(args))
        w:advance(4)
        w.group, w.combat = "PARTY", false
        w:receive("F1:a1", "Lin")
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.warnings, hold, "Hold the pull, Paz Other is eating/drinking.")

        w:receive("D3:a3:0", "Lin")
        w:advance(10)
        w:receive("F1:a3", "Lin")
        expect(w.warnings, hold, "Hold the pull, Paz Other is eating/drinking.", hold, done)
        expect(w.sounds, 8959, 8959, 8959)
    end)

    test(event .. " retires open and queued state when the current roster excludes the senders", function()
        local w = new()
        w:receive("D3:a1:0", "Lin")
        w:receive("D3:a2:0", "Paz Other")
        w:advance(10)
        w.combat = true
        w:receive("F1:a2", "Paz Other")
        w.roster.party1, w.roster.party2 = { "Nox" }, { "Zed" }
        w:event(unpack(args))

        w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
        w.combat = false
        w:receive("F1:a1", "Lin")
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.warnings, hold, "Hold the pull, Paz Other is eating/drinking.")
        expect(w.sounds, 8959, 8959)
    end)
end

test("an instance leave and an incomplete home roster preserve a long open Hold", function()
    local w = new()
    w:receive("D3:a1:0", "Lin")
    w:event("GROUP_LEFT", 2, "Instance-1")
    w.roster.party1, w.roster.party2 = { "Nox" }, { secret, "MoonGuard" }
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("F1:a1", "Lin")
    expect(w.warnings, hold)

    w:advance(61)
    w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("F1:a1", "Lin")
    expect(w.warnings, hold, done)
    expect(w.sounds, 8959)
end)

test("a sender leaving the roster preserves another sender's Hold", function()
    local w = new()
    w:receive("D3:a1:0", "Lin")
    w:receive("D3:a2:0", "Paz Other")
    w.roster.party1 = { "Nox" }
    w:event("GROUP_ROSTER_UPDATE")
    w.roster.party1 = { "Lin" }
    w:advance(10)
    w:receive("F1:a1", "Lin")
    w:receive("F1:a2", "Paz Other")
    expect(w.warnings, hold, "Hold the pull, Paz Other is eating/drinking.", done)
    expect(w.sounds, 8959, 8959)
end)

local function queueDone(w)
    w:receive("D3:a1:0", "Lin")
    w:advance(10)
    w.combat = true
    w:receive("F1:a1", "Lin")
    expect(w.warnings, hold)
end

local function startTaggedBreak(channel, home)
    local sender = new({ partyChat = false, raidChat = false, bannerCountdown = false }, function(w)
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

local function savedHold(channel, home, queued)
    local payload, id = taggedBreak(channel, home or "Party-A")
    local peer = new(nil, function(w) w.group = channel end)
    if home then peer:event("GROUP_JOINED", 1, home) end
    peer:receive(payload, "Lin")
    if queued then
        peer.combat = true
        peer:receive("F1:" .. id, "Lin")
    end
    expect(peer.warnings, hold)
    expect(peer.sounds, 8959)
    peer:event("PLAYER_LOGOUT")
    return copySave(peer.api.HoldThePullDB), "F1:" .. id, payload
end

test("41ba0a2 open Hold survives reload before the original sender finishes", function()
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
    peer = new(copySave(peer.api.HoldThePullDB), function(w) w.reloading, w.serverNow = true, peer.serverNow end)
    sender:nextFrame()
    sender:buffs()
    local finish = assert(sender.markers[2]:match("^PARTY (F1:%x+)$"))
    assert(finish == "F1:" .. id)
    expect(sender.chat)
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    expect(peer.warnings)
    peer:event("GROUP_JOINED", 1, home)
    peer:receive(finish, "Paz Other")
    peer:receive("F1:bad", "Lin")
    peer:receive(finish, "Lin", "RAID")
    peer:receive(payload, "LIN")
    expect(peer.warnings)
    peer:receive(finish, "Lin")
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    expect(peer.warnings, done)
    expect(peer.sounds)
end)

for _, queued in ipairs({ false, true }) do
    local arrival = queued and "before" or "after"
    test("41ba0a2 silent Done after combat when F1 arrives " .. arrival .. " reload", function()
        local random = generator()
        local home = "Party-" .. random(10000)
        local db, finish, payload = savedHold("RAID", home, queued)
        local peer = new(db, function(w) w.group, w.combat = "RAID", true end, function(w, loaded)
            w:event("GROUP_FORMED", 1, home)
            loaded()
            w:event("PLAYER_LOGIN")
            w:event("PLAYER_ENTERING_WORLD", false, true)
        end)
        if not queued then peer:receive(finish, "Lin") end
        expect(peer.warnings)
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, done)
        expect(peer.sounds)
        peer:receive(payload, "Lin")
        peer:receive(finish, "Lin")
        expect(peer.warnings, done)
        expect(peer.sounds)
    end)
end

for _, change in ipairs({ "another home", "another route", "absent sender", "another receiver",
    "ordinary login", "unnamed original home", "departed during reload" }) do
    test("416b193 receiver reload discards the receipt after " .. change, function()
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
        peer:receive(finish, "Lin")
        peer.group, peer.roster.party1 = "PARTY", { "Lin" }
        peer:event("GROUP_JOINED", 1, home)
        peer:receive(finish, "Lin")
        expect(peer.warnings)
        expect(peer.sounds)
    end)
end

test("receiver reload waits for a readable roster and still matches a sender who changed slots", function()
    local db, finish = savedHold("PARTY", "Party-A")
    local peer = new(db, function(w)
        w.reloading, w.roster.party1 = true, { secret }
    end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(finish, "Lin")
    expect(peer.warnings)
    peer.roster.party1, peer.roster.party2 = peer.roster.party2, { "Lin" }
    peer:receive(finish, "Lin")
    expect(peer.warnings, done)
    expect(peer.sounds)
end)

test("receiver reload retires a queued Done when the zone or settings block banners", function()
    for _, gate in ipairs({ "pvp", "openWorld", "showBanners", "enabled" }) do
        local db, finish = savedHold("PARTY", "Party-A", true)
        local peer = new(db, function(w) w.reloading = true end)
        peer.combat = true
        peer:event("PLAYER_REGEN_DISABLED")
        peer:event("GROUP_JOINED", 1, "Party-A")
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
        local fix = gap == "clock reset" and "616e2ec" or "95420f3"
        test(channel .. " " .. fix .. " finished Hold replay at ten seconds after " .. gap, function()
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
            expect(peer.warnings, hold, done)
            expect(peer.sounds, 8959)
            peer:advance(logoutAt - finishedAt)
            peer:event("PLAYER_LOGOUT")
            peer = new(copySave(peer.api.HoldThePullDB), function(w)
                clock(w, reloadAt)
                if gap == "clock reset" then w.now = 0 end
                w.reloading = true
            end)
            peer:event("GROUP_JOINED", 1, "Party-A")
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
            expect(peer.warnings, hold, done)
            expect(peer.sounds, 8959)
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
    expect(peer.warnings, "Hold the pull, Paz Other is eating/drinking.", hold, done)
    peer:event("PLAYER_LOGOUT")
    peer = new(copySave(peer.api.HoldThePullDB), function(w)
        w.reloading, w.serverNow, w.roster.party1 = true, peer.serverNow + 2, { secret }
    end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(finish, "Paz Other")
    peer:receive(payload, "Lin")
    expect(peer.warnings, done)
    peer.roster.party1 = { "Lin" }
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    peer:receive(finish, "Paz Other")
    expect(peer.warnings, done)
    expect(peer.sounds)
end)

test("ac3b93b learning the home keeps live replay and saves only named-group Holds", function()
    local random = generator()
    local prefix = ("dd%d%012x"):format(random(8), random(100000))
    local first, secondID = "D3:" .. prefix .. "01:0", prefix .. "02"
    local second = "D3:" .. secondID .. ":0"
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
    expect(peer.warnings, hold)
    expect(peer.sounds, 8959)
end)

test("receiver reload retains the sender's remaining capacity for distinct Holds", function()
    local sender = startTaggedBreak("PARTY", "Party-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    local payload, finish
    for index = 1, 17 do
        if index > 1 then
            sender:nextFrame()
            sender:buffs(sender:drink(index))
        end
        sender:nextFrame()
        sender:buffs()
        payload = assert(sender.markers[index * 2 - 1]:match("^PARTY (D3:%x+:0)$"))
        finish = assert(sender.markers[index * 2]:match("^PARTY (F1:%x+)$"))
        if index == 16 then
            assert(#peer.sounds == 15 and #peer.warnings == 30)
            peer:event("PLAYER_LOGOUT")
            peer = new(copySave(peer.api.HoldThePullDB), function(w)
                w.serverNow, w.reloading = peer.serverNow + 2, true
            end)
            peer:event("GROUP_JOINED", 1, "Party-A")
        end
        peer:receive(payload, "Lin")
        peer:receive(finish, "Lin")
    end
    expect(peer.warnings, hold, done)
    expect(peer.sounds, 8959)
    peer:advance(8)
    peer:receive(payload, "Lin")
    peer:receive(finish, "Lin")
    expect(peer.warnings, hold, done, hold, done)
    expect(peer.sounds, 8959, 8959)
end)

test("8c5fc3c receiver reload keeps the current Hold when a recent earlier Hold repeats", function()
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
    for _, elapsed in ipairs({ random(7), 10 + random(9) }) do
        local fresh = new(copySave(peer.api.HoldThePullDB), function(w)
            w.reloading, w.serverNow = true, peer.serverNow + elapsed
        end)
        fresh:event("GROUP_JOINED", 1, "Party-A")
        fresh:receive(first, "Lin")
        fresh:receive(secondDone, "Lin")
        if elapsed < 8 then
            expect(fresh.warnings, done)
            expect(fresh.sounds)
        else
            expect(fresh.warnings, hold)
            expect(fresh.sounds, 8959)
        end
    end
end)

test("receiver reload cannot pair a Finish with a Hold that combat blocked", function()
    local payload, id = taggedBreak("PARTY", "Party-A")
    local peer = new()
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer.combat = true
    peer:receive(payload, "Lin")
    expect(peer.warnings)
    peer:event("PLAYER_LOGOUT")
    peer = new(copySave(peer.api.HoldThePullDB), function(w) w.reloading = true end)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive("F1:" .. id, "Lin")
    expect(peer.warnings)
    expect(peer.sounds)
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
    peer:receive(finish, "Lin")
    expect(peer.warnings)
    expect(peer.sounds)
end)

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test(channel .. " preserves the tagged marker when a saved finish resumes", function()
        local _, id = taggedBreak(channel, "Party-B")
        local w = new({ partyChat = false, raidChat = false,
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
test("a Hold blocked in combat preserves the previous queued Done", function()
    local w = new()
    queueDone(w)
    w:advance(4)
    w:receive("D3:a2:0", "Lin")
    expect(w.warnings, hold)
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, hold, done)
    expect(w.sounds, 8959)
end)

for _, queued in ipairs({ false, true }) do
    local pairing = queued and "queued Done" or "open Hold"
    test("a replacement with the same first name cannot retain the departed sender's " .. pairing, function()
        local w = new()
        if queued then queueDone(w) else w:receive("D3:a1:0", "Lin") end
        if not queued then w:advance(10) end
        w.roster.party1, w.roster.party2 = { "Lin", "South" }, { "Zed" }
        w:event("GROUP_ROSTER_UPDATE")

        w.roster.party1, w.roster.party2 = { "Lin" }, { "Paz", "Other" }
        w.combat = false
        w:event("PLAYER_REGEN_ENABLED")
        w:receive("F1:a1", "Lin")
        expect(w.warnings, hold)

        w:advance(4)
        w:receive("D3:a2:0", "Lin")
        w:advance(10)
        w:receive("F1:a2", "Lin")
        expect(w.warnings, hold, hold, done)
        expect(w.sounds, 8959, 8959)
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
        w:receive("F1:a1", "Lin")
        expect(w.warnings, hold, done)
        expect(w.sounds, 8959)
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
        w:receive("D3:a2:0", "Paz Other")
        w:receive("D3:a1:0", "Lin")
        w:advance(10)
        w.combat = true
        w:receive("F1:a1", "Lin")
        inHome, inInstance, homeRaid = false, true, secret
        if event == "GROUP_LEFT" then w:event(event, home, "Party-1") else w:event(event) end

        inHome, inInstance, homeRaid, w.combat = true, false, false, false
        w:receive("F1:a2", "Paz Other")
        w:event("PLAYER_REGEN_ENABLED")
        expect(w.warnings, "Hold the pull, Paz Other is eating/drinking.", hold)
        expect(w.sounds, 8959, 8959)
    end
end)

for _, transition in ipairs({ { "PLAYER_LEAVING_WORLD", "PLAYER_ENTERING_WORLD", false, false },
    { "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED" } }) do
    test(transition[2] .. " retires an open Hold on a confirmed solo return", function()
        local w = new()
        w:receive("D3:a1:0", "Lin")
        w:event(transition[1])
        w.group = nil
        w:event(unpack(transition, 2))

        w.group = "PARTY"
        w:advance(10)
        w:receive("F1:a1", "Lin")
        expect(w.warnings, hold)

        w:event("GROUP_JOINED", w.api.LE_PARTY_CATEGORY_HOME, "Party-B")
        w:advance(4)
        w:receive("D3:a2:0", "Lin")
        w:advance(10)
        w:receive("F1:a2", "Lin")
        w:receive("F1:a2", "Lin")
        expect(w.warnings, hold, hold, done)
        expect(w.sounds, 8959, 8959)
    end)

    test(transition[2] .. " preserves an open Hold when membership is unreadable", function()
        local w = new()
        w:receive("D3:a1:0", "Lin")
        w:event(transition[1])
        local inGroup = w.api.IsInGroup
        w.api.IsInGroup = function() return secret end
        w:event(unpack(transition, 2))

        w.api.IsInGroup = inGroup
        w:advance(10)
        w:receive("F1:a1", "Lin")
        expect(w.warnings, hold, done)
        expect(w.sounds, 8959)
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
    expect(w.warnings, hold)
    expect(w.sounds, 8959)
end)

test("an unreadable zone pauses a queued Done", function()
    local w = new()
    queueDone(w)
    local inInstance = w.api.IsInInstance
    w.api.IsInInstance = function() return true, secret end
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, hold)
    w.api.IsInInstance = inInstance
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.warnings, hold, done)
    expect(w.sounds, 8959)
end)

for _, channel in ipairs({ "PARTY", "RAID", "INSTANCE_CHAT" }) do
    test(channel .. " cancels a queued Done when a new break arrives in an unreadable zone", function()
        local id = "dd10000abcdef00000002"
        local zone = channel == "RAID" and "raid" or "party"
        for _, inCombat in ipairs({ true, false }) do
            local w = new(nil, function(peer) peer.group, peer.zone = channel, zone end)
            queueDone(w)
            w.zone = secret
            if not inCombat then client.setCombat(w, false) end
            w:receive("D3:" .. id .. ":0", "Lin")
            if inCombat then client.setCombat(w, false) end
            w.zone = zone
            w:event("GROUP_ROSTER_UPDATE")
            w:receive("F1:a1", "Lin")
            w:receive("F1:" .. id, "Lin")
            expect(w.warnings, hold)
            expect(w.sounds, 8959)
        end
    end)
end

test("an unreadable zone preserves a queued Done for legacy and wrong-group Holds", function()
    local wrongGroup = taggedBreak("PARTY", "Party-B")
    local w = new()
    w:event("GROUP_JOINED", 1, "Party-A")
    queueDone(w)
    w.zone = secret
    w:receive("D3:a2:0", "Lin")
    w:receive(wrongGroup, "Lin")
    w.zone = "none"
    client.setCombat(w, false)
    expect(w.warnings, hold, done)
    expect(w.sounds, 8959)
end)

for _, scenario in ipairs({
    { "both loading events", true, true },
    { "only the start event available", true, false },
    { "only the end event available", false, true },
    { "neither event available", false, false },
    { "no validity predicate", true, true, "missing predicate" },
    { "failed end event registration", true, false, "error or false" },
    { "silently refused end event registration", true, false, "silent refusal" },
}) do
    local name, canStart, canEnd, probe = unpack(scenario)
    test("two clients recover after loading with " .. name, function()
        local function create(player, member)
            return new({ partyChat = false, bannerCountdown = false }, function(w)
                w.roster.player, w.roster.party1 = { player }, { member }
                w.roster.party2 = nil
                w.api.GetNumGroupMembers = function() return 2 end
                if probe == "missing predicate" then
                    w.api.C_EventUtils.IsEventValid = nil
                else
                    w.api.C_EventUtils.IsEventValid = function(event)
                        if event == "LOADING_SCREEN_ENABLED" then return canStart end
                        if event == "LOADING_SCREEN_DISABLED" then return canEnd or probe ~= nil end
                        return true
                    end
                end
                local register = w.frame.RegisterEvent
                function w.frame:RegisterEvent(event)
                    if probe and not canEnd and event == "LOADING_SCREEN_DISABLED" then
                        if probe == "silent refusal" then return end
                        if player == "Lin" then error("unsupported event") end
                        return false
                    end
                    register(self, event)
                end
            end)
        end
        local lin, mira = create("Lin", "Mira"), create("Mira", "Lin")
        for _, w in ipairs({ lin, mira }) do
            assert((w.frame.events.LOADING_SCREEN_ENABLED == true) == (canStart and canEnd))
            assert((w.frame.events.LOADING_SCREEN_DISABLED == true) == canEnd)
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
            assert(#peer.sounds == sounds + 1)
            assert(#peer.warnings == warnings + 2 and peer.warnings[warnings + 2] == done)
        end
        for round, at in ipairs({ 0, 20, 40 }) do
            lin:advance(at - lin.now)
            mira:advance(at - mira.now)
            send(lin, mira, "Lin", round)
            send(mira, lin, "Mira", round)
            if round == 1 then
                for _, w in ipairs({ lin, mira }) do
                    if canStart and canEnd then w:event("LOADING_SCREEN_ENABLED") end
                    w:event("PLAYER_LEAVING_WORLD")
                    w:event("PLAYER_ENTERING_WORLD", false, false)
                    if canEnd then w:event("LOADING_SCREEN_DISABLED") end
                end
            end
        end
    end)
end

local function nativeWarnings(w)
    local frame = { messageCounter = 0, slots = {} }
    function frame:GetSortedMessages() return self.slots end
    function frame:add(slot)
        if not slot then
            slot = { Hide = function(target) target.hidden = true end }
            self.slots[#self.slots + 1] = slot
        end
        self.messageCounter = self.messageCounter + 1
        slot.messageOrder, slot.hidden = self.messageCounter, false
        return slot
    end
    w.api.RaidWarningFrame = frame
    w.api.RaidWarningUtil.AddMessage = function(message)
        frame:add()
        w.warnings[#w.warnings + 1] = message
    end
    return frame
end

for _, transition in ipairs({ { "PARTY", "PARTY" }, { "PARTY", "RAID" }, { "RAID", "PARTY" } }) do
    local origin, destination = unpack(transition)
    local toggled = origin == destination
    local change = toggled and "disabling group banners" or ("converting " .. origin .. " to " .. destination)
    test("interruption clears the original native Hold after " .. change, function()
        for _, chatEnabled in ipairs({ false, true }) do
            local sender, start, id = startTaggedBreak(origin, "Party-A")
            local peer = new(nil, function(w) w.group = origin end)
            local frame = nativeWarnings(peer)
            peer:event("GROUP_JOINED", 1, "Party-A")
            peer:receive(start, "Lin", origin)
            peer:receive("D3:a1:0", "Paz Other", origin)
            local original, other = frame.slots[1], frame.slots[2]
            local native = frame:add()
            local otherHold = "Hold the pull, Paz Other is eating/drinking."
            assert(not original.hidden and not other.hidden and not native.hidden)

            sender:nextFrame()
            if toggled then
                sender:set("sendBanner", false)
            else
                sender.group, peer.group = destination, destination
                peer:event("GROUP_ROSTER_UPDATE")
                sender:event("GROUP_ROSTER_UPDATE")
            end
            local chatSetting = destination == "PARTY" and "partyChat" or "raidChat"
            sender:set(chatSetting, chatEnabled)
            client.setCombat(sender, true)
            client.setCombat(peer, true)
            if chatEnabled then sender.addonRestricted = true end
            sender:buffs()
            sender:event("PLAYER_STARTED_MOVING")
            if chatEnabled then
                expect(sender.markers, origin .. " " .. start)
                expect(sender.chat, destination .. " Break interrupted, back in the fight.")
                sender.addonRestricted = false
                sender:event("ADDON_RESTRICTION_STATE_CHANGED")
            end
            local clear = "I1:" .. id
            if sender.markers[2] == destination .. " " .. clear then
                peer:receive(clear, "Paz Other", destination)
                peer:receive("I1:a1", "Lin", destination)
                assert(not original.hidden and not other.hidden and not native.hidden)
                peer:receive(clear, "Lin", destination)
            end
            assert(original.hidden, "the original native Hold is still visible")
            assert(not other.hidden and not native.hidden)
            expect(sender.markers, origin .. " " .. start, destination .. " " .. clear)

            peer:receive(clear, "Lin", destination)
            peer:receive("F1:" .. id, "Lin", destination)
            client.setCombat(peer, false)
            peer:receive(start, "Lin", destination)
            client.setCombat(sender, false)
            sender:set("sendBanner", true)
            sender.group = origin
            sender:event("GROUP_ROSTER_UPDATE")
            sender:event("ADDON_RESTRICTION_STATE_CHANGED")
            sender:advance(6)
            expect(peer.warnings, hold, otherHold)
            expect(peer.sounds, 8959, 8959)
            expect(peer.printed)
            expect(sender.markers, origin .. " " .. start, destination .. " " .. clear)
            if chatEnabled then
                expect(sender.chat, destination .. " Break interrupted, back in the fight.")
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

test("a replacement home cannot clear the original native Hold after conversion", function()
    local sender, start, id = startTaggedBreak("PARTY", "Party-A")
    local peer = new()
    local frame = nativeWarnings(peer)
    peer:event("GROUP_JOINED", 1, "Party-A")
    peer:receive(start, "Lin")
    local original = frame.slots[1]
    local native = frame:add()

    peer.group, sender.group = "RAID", "RAID"
    peer:event("GROUP_ROSTER_UPDATE")
    sender:event("GROUP_ROSTER_UPDATE")
    peer:event("GROUP_JOINED", 1, "Party-B")
    local _, replacement = startTaggedBreak("RAID", "Party-B")
    peer:receive(replacement, "Lin")
    sender:nextFrame()
    client.setCombat(sender, true)
    sender:buffs()
    local clear = assert(sender.markers[2]):match("^RAID (I1:%x+)$")
    assert(clear == "I1:" .. id)
    peer:receive(clear, "Lin")
    assert(not original.hidden and not frame.slots[3].hidden and not native.hidden)
    expect(peer.warnings, hold, hold)
    expect(peer.sounds, 8959, 8959)
end)

test("interruption hides just the matching player's native Hold", function()
    local w = new()
    local frame = nativeWarnings(w)
    local other = frame:add()
    w:receive("D3:a1:0", "Lin")
    w:receive("D3:a1:0", "Paz Other")
    local lin, paz = frame.slots[2], frame.slots[3]
    w:receive("I1:a2", "Lin")
    w:receive("I1:a1", "Mira")
    assert(not lin.hidden and not paz.hidden and not other.hidden)
    w:receive("I1:a1", "Lin")
    w:receive("F1:a1", "Lin")
    assert(lin.hidden and not paz.hidden and not other.hidden)
    expect(w.warnings, hold, "Hold the pull, Paz Other is eating/drinking.")
    expect(w.sounds, 8959, 8959)
end)

test("interruption hides a Hold and cancels its queued Done during combat", function()
    local w = new()
    local frame = nativeWarnings(w)
    w:receive("D3:a1:0", "Lin")
    client.setCombat(w, true)
    w:receive("F1:a1", "Lin")
    assert(not frame.slots[1].hidden)
    w:receive("I1:a1", "Lin")
    assert(frame.slots[1].hidden)
    client.setCombat(w, false)
    expect(w.warnings, hold)
    expect(w.sounds, 8959)
end)

test("interruption leaves a newer native warning in a reused Hold slot", function()
    local w = new()
    local frame = nativeWarnings(w)
    w:receive("D3:a1:0", "Lin")
    local slot = frame.slots[1]
    frame:add(slot)
    w:receive("I1:a1", "Lin")
    w:receive("F1:a1", "Lin")
    assert(not slot.hidden)
    expect(w.warnings, hold)
    expect(w.sounds, 8959)
end)

test("interruption ignores native slots when AddMessage does not identify exactly one warning", function()
    local w = new()
    local frame = nativeWarnings(w)
    local add = w.api.RaidWarningUtil.AddMessage
    w.api.RaidWarningUtil.AddMessage = function(message)
        add(message)
        frame:add()
    end
    w:receive("D3:a1:0", "Lin")
    w:receive("I1:a1", "Lin")
    w:receive("F1:a1", "Lin")
    assert(not frame.slots[1].hidden and not frame.slots[2].hidden)
    expect(w.warnings, hold)
    expect(w.sounds, 8959)
end)

report("Roster security scenarios", 97)
