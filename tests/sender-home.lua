return function(test, client, immediate, namedHome)
    local assert, expect, done = client.assert, client.expect, client.done
    local healer, partner = "Mira", "Lin"
    local banner = "Hold the pull. Mira is eating/drinking."

    test("a party member leaving and rejoining keeps the Hold until the Drink leaves", function()
        local w = immediate(nil, function(world)
            world.api.GetNumGroupMembers = function() return world.roster.party2 and 3 or 2 end
        end)
        local partyHold, partyDone = "PARTY " .. client.hold, "PARTY " .. done
        w:buffs(w:drink())
        expect(w.chat, partyHold)
        local holdMarker = assert(w.markers[1])
        assert(holdMarker:match("^PARTY D3:%x+:0$"))

        local member = w.roster.party2
        w:nextFrame()
        w.roster.party2 = nil
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, partyHold)
        expect(w.markers, holdMarker)

        w.roster.party2 = member
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, partyHold)
        w:buffs()
        expect(w.chat, partyHold, partyDone)
        expect(w.markers, holdMarker)

        w:power(100)
        expect(w.chat, partyHold, partyDone)
        expect(w.markers, holdMarker)
    end)

    local function setPartner(w, name)
        w.roster.party1 = { name }
        w.roster.raid2 = w.roster.party1
    end

    local function copy(value)
        if type(value) ~= "table" then return value end
        local result = {}
        for k, v in pairs(value) do result[k] = copy(v) end
        return result
    end

    local function visit(channel, secondPartner)
        local function player(name, other, db, configure)
            return immediate(db or { partyChat = false, raidChat = false }, function(w)
                w.group = channel
                namedHome(w)
                w.roster.player = { name }
                w.roster.raid1 = w.roster.player
                setPartner(w, other)
                w.finishes, w.doneTimes = {}, {}
                w.api.UnitName = function() return name end
                if configure then configure(w) end
            end)
        end
        local a, b = player(partner, healer), player(secondPartner or partner, healer)
        a:event("GROUP_JOINED", 1, "A")
        b:event("GROUP_JOINED", 1, "B")
        local w = player(healer, partner)
        w.peer = a
        local function connect(sender)
            local chat = sender.api.C_ChatInfo
            local sendMarker, sendChat = chat.SendAddonMessage, chat.SendChatMessage
            local function peer()
                local p = sender.peer
                p:advance(sender.serverNow - p.serverNow)
                return p
            end
            chat.SendAddonMessage = function(prefix, payload, route)
                local result = sendMarker(prefix, payload, route)
                if result == 0 then
                    local p = peer()
                    local id = payload:match("^F1:(%x+)$")
                    if id then
                        p.finishes[#p.finishes + 1] = id
                        p.doneTimes[#p.doneTimes + 1] = sender.serverNow - 1000000
                    end
                    p:receive(payload, healer, route)
                end
                return result
            end
            chat.SendChatMessage = function(message, route)
                sendChat(message, route)
                local p = peer()
                p.chat[#p.chat + 1] = route .. " " .. message
                if message == done then p.doneTimes[#p.doneTimes + 1] = sender.serverNow - 1000000 end
            end
        end
        connect(w)
        w:event("GROUP_FORMED", 1, "A")
        w:buffs(w:drink(1, 30))
        local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
        w.locked = true
        w:advance(0.25)
        w:buffs()
        w:advance(7.5)
        w.peer = b
        local function reload(lockedOnLogin)
            w:event("PLAYER_LOGOUT")
            local fresh = player(healer, secondPartner or partner, copy(w.api.HoldThePullDB), function(reloaded)
                reloaded.serverNow, reloaded.reloading, reloaded.locked = w.serverNow, true, lockedOnLogin
            end)
            expect(fresh.chat)
            expect(fresh.markers)
            fresh.peer, fresh.locked = b, true
            connect(fresh)
            return fresh
        end
        return w, a, b, id, reload
    end

    local function unlock(w, at)
        w:advance(1000000 + at - w.serverNow)
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
    end

    local function afterSolo(w, channel, id)
        w.group = nil
        w:event("GROUP_LEFT", 1, "A")
        w:event("GROUP_ROSTER_UPDATE")
        w.group = channel
        w:event("GROUP_JOINED", 1, id)
        unlock(w, 12.5)
        w:advance(0.125)
        w:power(25)
        w:buffs(w:drink(2, 30))
    end

    for _, channel in ipairs({ "PARTY", "RAID" }) do
        for _, schedule in ipairs({ "early unlock in A", "unlock after B leaves", "delayed A while in B",
            "fresh B confirmation", "copied save with fresh B confirmation" }) do
            for _, transport in ipairs({ "chat", "marker" }) do
                test(channel .. " " .. schedule .. " sends one " .. transport .. " Done per home", function()
                    local w, a, b, idA, reload = visit(channel, "Paz")
                    local copied = schedule == "copied save with fresh B confirmation"
                    local confirmed = copied or schedule == "fresh B confirmation"
                    local inB = confirmed or schedule == "delayed A while in B"
                    local lateUnlock = schedule == "unlock after B leaves"
                    local text = transport == "chat"
                    setPartner(w, "Paz")
                    afterSolo(w, channel, client.secret)
                    local idB = assert(w.markers[2]:match(" D3:(%x+):0$"))
                    assert(idA ~= idB, "B reused A's Hold ID")
                    w:advance(0.625)
                    w:event("GROUP_FORMED", 1, "B")
                    w:advance(0.625)
                    local db = w.api.HoldThePullDB
                    db.partyChat, db.raidChat = text, text
                    w.locked = true
                    w:buffs()
                    if copied then w = reload(true) end
                    w:advance(0.25)
                    if confirmed then w:event("GROUP_JOINED", 1, "B") end
                    w:advance(0.125)
                    -- The fixture keeps B's roster through A's formation in both histories.
                    if not inB then w.peer = a end
                    w:event("GROUP_FORMED", 1, "A")
                    w:advance(0.125)
                    if confirmed then w:event("GROUP_JOINED", 1, "B") end
                    w:advance(0.125)
                    if not lateUnlock then unlock(w, 14.5) end
                    w:advance(0.125)
                    if schedule == "delayed A while in B" then w:event("GROUP_JOINED", 1, "B") end
                    w:advance(0.375)
                    w.peer = a
                    setPartner(w, partner)
                    w:event("GROUP_LEFT", 1, "B")
                    if inB then w:event("GROUP_JOINED", 1, "A") end
                    if lateUnlock then unlock(w, 15) end
                    w:advance(2)
                    w:event("GROUP_ROSTER_UPDATE")
                    w:advance(3)
                    w.peer = b
                    setPartner(w, "Paz")
                    w:event("GROUP_LEFT", 1, "A")
                    w:event("GROUP_JOINED", 1, "B")
                    w:advance(20)
                    local bTime = confirmed and 14.5 or inB and 14.625 or 20
                    expect(a.doneTimes, 15)
                    expect(b.doneTimes, bTime)
                    if text then
                        expect(a.chat, channel .. " " .. done)
                        expect(b.chat, channel .. " " .. done)
                        expect(a.finishes)
                        expect(b.finishes)
                        expect(a.warnings, banner)
                        expect(b.warnings, banner)
                    else
                        expect(a.chat)
                        expect(b.chat)
                        expect(a.finishes, idA)
                        expect(b.finishes, idB)
                        expect(a.warnings, banner, done)
                        expect(b.warnings, banner, done)
                    end
                    expect(a.sounds, 8959)
                    expect(b.sounds, 8959)
                end)
            end
        end
        local transports = { "marker", "ordinary", "copied save", "copied before name", "first named leave",
            "A join before first B leave", "solo before first B leave" }
        if channel == "RAID" then transports[#transports + 1] = "native" end
        for _, mode in ipairs(transports) do
            test(channel .. " returns each blocked finish to its own home with " .. mode, function()
                local w, a, b, idA, reload = visit(channel)
                local db = w.api.HoldThePullDB
                local native, text = mode == "native", mode == "ordinary"
                db.raidWarning, w.leader = native, native
                afterSolo(w, channel, client.secret)
                local idB
                if native then
                    expect(b.chat, "RAID_WARNING " .. client.hold)
                else
                    idB = assert(w.markers[2]:match(" D3:(%x+):0$"))
                    assert(#idB < 32 and #idA == 32)
                    expect(b.warnings, banner)
                    expect(b.sounds, 8959)
                end
                w:advance(0.625)
                if mode == "marker" or text or native or mode == "copied save" then
                    w:event("GROUP_FORMED", 1, "B")
                end
                w:advance(0.625)
                db.partyChat, db.raidChat = text, text
                w.locked = true
                w:buffs()
                if mode == "copied save" or mode == "copied before name" then
                    w = reload(false)
                    if mode == "copied save" then w:event("GROUP_JOINED", 1, "B") end
                end
                w:advance(1.125)
                w.peer = a
                if mode == "A join before first B leave" then
                    w:event("GROUP_JOINED", 1, "A")
                    w:event("GROUP_LEFT", 1, "B")
                else
                    if mode == "solo before first B leave" then
                        w.group = nil
                        w:event("GROUP_ROSTER_UPDATE")
                    end
                    w:event("GROUP_LEFT", 1, "B")
                    w.group = channel
                    w:event("GROUP_JOINED", 1, "A")
                end
                unlock(w, 15)
                expect(a.doneTimes, 15)
                if text then
                    expect(a.chat, channel .. " " .. done)
                    expect(a.finishes)
                    expect(a.warnings, banner)
                else
                    expect(a.chat)
                    expect(a.finishes, idA)
                    expect(a.warnings, banner, done)
                end
                expect(a.sounds, 8959)
                w:advance(2)
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(3)
                expect(a.doneTimes, 15)
                w.peer = b
                w:event("GROUP_LEFT", 1, "A")
                w:event("GROUP_JOINED", 1, "B")
                if native then
                    expect(b.chat, "RAID_WARNING " .. client.hold, "RAID_WARNING " .. done)
                    expect(b.warnings)
                    expect(b.sounds)
                elseif text then
                    expect(b.chat, channel .. " " .. done)
                    expect(b.warnings, banner)
                    expect(b.sounds, 8959)
                else
                    assert(w.markers[#w.markers] == channel .. " F1:" .. idB, "B missed its exact F1 at 20")
                    expect(b.warnings, banner, done)
                    expect(b.sounds, 8959)
                end
                local markerCount, lineCount = #w.markers, #w.chat
                w:advance(20)
                assert(#w.markers == markerCount and #w.chat == lineCount)
                assert(w.blockedCalls == 0)
            end)
        end

        for _, scenario in ipairs({
            { "unlocks on the confirmed A return", "GROUP_JOINED", true },
            { "waits for B to leave after A forms", "GROUP_FORMED" },
            { "requires fresh A confirmation when B reconfirms", "GROUP_JOINED", false, true },
        }) do
            local name, event, locked, renewedB = unpack(scenario)
            test(channel .. " " .. name, function()
                local w, a, b, id = visit(channel)
                w:event("GROUP_JOINED", 1, "B")
                w:event("GROUP_LEFT", 1, "A")
                unlock(w, 12.5)
                assert(#w.markers == 1)
                expect(b.warnings)
                w:advance(2.5)
                if locked then w.locked, w.peer = true, a end
                w:event(event, 1, "A")
                expect(a.warnings, banner)
                expect(b.warnings)
                assert(#w.markers == 1)
                if renewedB then
                    w:event(event, 1, "B")
                    w:event("GROUP_LEFT", 1, "B")
                    w:event("GROUP_ROSTER_UPDATE")
                    assert(#w.markers == 1, "B reconfirmed after the obsolete A hint")
                    w.peer = a
                    w:event(event, 1, "A")
                else
                    w.peer = a
                    w:event("GROUP_LEFT", 1, "B")
                end
                if locked then unlock(w, 15) end
                assert(w.markers[2] == channel .. " F1:" .. id, "A missed the first corroborated return")
                expect(a.warnings, banner, done)
                expect(a.sounds, 8959)
                w:advance(2)
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(23)
                assert(#w.markers == 2)
            end)
        end

        for _, repeated in ipairs({ false, true }) do
            local clue = repeated and " on the first readable roster" or " after B left"
            local event = repeated and "GROUP_JOINED" or "GROUP_FORMED"
            test(channel .. " finishes both short visits with a repeated B " .. event .. clue, function()
                local w, a, b, idA = visit(channel)
                -- The fixture keeps the solo reading available.
                local grouped = w.api.IsInGroup
                w.api.IsInGroup = function(category)
                    if repeated and category == 1 and w.group and w.now < 13.25 then return client.secret end
                    return grouped(category)
                end
                afterSolo(w, channel, repeated and "B" or client.secret)
                w:advance(0.625)
                if repeated then
                    assert(#w.markers == 1)
                    w:event(event, 1, "B")
                end
                local holdB = assert(w.markers[2], "B missed the readable callback during its short Drink")
                local idB = assert(holdB:match(" D3:(%x+):0$"))
                assert(idA ~= idB, "B reused A's Hold ID")
                w:advance(0.625)
                w:buffs()
                assert(w.markers[3] == channel .. " F1:" .. idB)
                expect(b.warnings, banner, done)
                expect(b.sounds, 8959)
                w:advance(1.125)
                w.locked, w.peer = true, a
                w:event("GROUP_LEFT", 1, "B")
                w:event("GROUP_JOINED", 1, "A")
                w:event(event, 1, "B")
                unlock(w, 15)
                expect(a.finishes, idA)
                expect(a.warnings, banner, done)
                expect(a.sounds, 8959)
                w:advance(25)
                assert(#w.markers == 4 and w.blockedCalls == 0)
            end)
        end
    end
end
