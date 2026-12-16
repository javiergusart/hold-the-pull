return function(test, property, client, immediate, namedHome)
    local assert, expect, done = client.assert, client.expect, client.done
    local healer, partner = "Mira", "Lin"
    local banner = "Hold the pull, Mira is eating/drinking."
    local doneBanner = "Mira is done eating/drinking, ready."

    test("a party member leaving and rejoining keeps the Hold until the Drink leaves", function()
        local w = immediate(nil, function(world)
            world.api.GetNumGroupMembers = function() return world.roster.party2 and 3 or 2 end
        end)
        local partyHold, partyDone = "PARTY " .. client.hold, "PARTY " .. done
        w:buffs(w:drink())
        expect(w.chat, partyHold)
        local holdMarker = assert(w.markers[1])
        local id = assert(holdMarker:match("^PARTY D3:(%x+):0$"))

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
        expect(w.markers, holdMarker, "PARTY F1:" .. id)

        w:power(100)
        expect(w.chat, partyHold, partyDone)
        expect(w.markers, holdMarker, "PARTY F1:" .. id)
    end)

    local function setPartner(w, name)
        w.roster.party1 = { name }
        w.roster.raid2 = w.roster.party1
    end

    local function finishLocked(w, draw)
        w.locked = client.secret
        local signal = draw(3)
        if signal == 1 then w:event("PLAYER_STARTED_MOVING")
        elseif signal == 2 then w:power(100) end
        w:buffs()
    end

    local function visit(channel, draw, secondPartner, text)
        local function player(name, other, db, configure)
            return immediate(db or { partyChat = text == true, raidChat = text == true }, function(w)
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
        w:buffs(w:drink(draw(100000), 30 + draw(20)))
        local id = assert(w.markers[1]:match(" D3:(%x+):0$"))
        w:advance(draw(12) / 32)
        finishLocked(w, draw)
        w:advance(7.75 - w.now)
        w.peer = b
        local function reload(lockedOnLogin)
            w:event("PLAYER_LOGOUT")
            local saved = client.copySave(w.api.HoldThePullDB)
            local fresh = player(healer, secondPartner or partner, saved, function(reloaded)
                reloaded.serverNow, reloaded.reloading = w.serverNow, true
                reloaded.locked = lockedOnLogin and client.secret
                reloaded.mana = w.mana
            end)
            expect(fresh.chat)
            expect(fresh.markers)
            fresh.peer, fresh.locked = b, client.secret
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

    local function expectDone(peer, channel, id, text)
        if text then
            expect(peer.chat, channel .. " " .. client.hold, channel .. " " .. done)
        else
            expect(peer.chat)
        end
        expect(peer.finishes, id)
        expect(peer.warnings, banner, doneBanner)
        expect(peer.sounds, 8959)
    end

    for _, channel in ipairs({ "PARTY", "RAID" }) do
        for _, schedule in ipairs({ "early unlock in A", "unlock after B leaves", "delayed A while in B",
            "fresh B confirmation", "copied save with fresh B confirmation" }) do
            for _, transport in ipairs({ "chat", "marker" }) do
                property(("MEAL-HOME %s %s %s Done per home"):format(channel, schedule, transport), function(draw)
                    local text = transport == "chat"
                    local w, a, b, idA, reload = visit(channel, draw, "Paz", text)
                    local copied = schedule == "copied save with fresh B confirmation"
                    local confirmed = copied or schedule == "fresh B confirmation"
                    local inB = confirmed or schedule == "delayed A while in B"
                    local lateUnlock = schedule == "unlock after B leaves"
                    setPartner(w, "Paz")
                    afterSolo(w, channel, client.secret)
                    local idB = assert(w.markers[2]:match(" D3:(%x+):0$"))
                    assert(idA ~= idB, "B reused A's Hold ID")
                    w:advance(0.625)
                    w:event("GROUP_FORMED", 1, "B")
                    w:advance(0.625)
                    finishLocked(w, draw)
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
                    expect(a.doneTimes, 15, text and 15 or nil)
                    expect(b.doneTimes, bTime, text and bTime or nil)
                    expectDone(a, channel, idA, text)
                    expectDone(b, channel, idB, text)
                end)
            end
        end
        local transports = { "marker", "ordinary", "copied save", "copied before name", "first named leave",
            "A join before first B leave", "solo before first B leave" }
        if channel == "RAID" then transports[#transports + 1] = "raid chat disabled before Done" end
        for _, mode in ipairs(transports) do
            property("MEAL-HOME " .. channel .. " returns each blocked finish with " .. mode, function(draw)
                local text = mode == "ordinary"
                local w, a, b, idA, reload = visit(channel, draw, nil, text)
                local db = w.api.HoldThePullDB
                local raidHold = mode == "raid chat disabled before Done"
                if raidHold then db.raidChat, w.leader = true, true end
                afterSolo(w, channel, client.secret)
                local holdB = assert(w.markers[2], "B missed its Hold banner")
                local idB = assert(holdB:match("^" .. channel .. " D3:(%x+):0$"))
                assert(#idB < 32 and #idA == 32)
                if raidHold then expect(b.chat, "RAID " .. client.hold) end
                expect(b.warnings, banner)
                expect(b.sounds, 8959)
                w:advance(0.625)
                if mode == "marker" or text or raidHold or mode == "copied save" then
                    w:event("GROUP_FORMED", 1, "B")
                end
                w:advance(0.625)
                if raidHold then db.raidChat = false end
                finishLocked(w, draw)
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
                expect(a.doneTimes, 15, text and 15 or nil)
                expectDone(a, channel, idA, text)
                w:advance(2)
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(3)
                expect(a.doneTimes, 15, text and 15 or nil)
                w.peer = b
                w:event("GROUP_LEFT", 1, "A")
                w:event("GROUP_JOINED", 1, "B")
                if raidHold then
                    expect(b.chat, "RAID " .. client.hold)
                    expect(b.warnings, banner, doneBanner)
                    expect(b.sounds, 8959)
                else
                    expectDone(b, channel, idB, text)
                end
                assert(w.markers[#w.markers] == channel .. " F1:" .. idB, "B missed its exact F1 at 20")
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
            property("MEAL-HOME " .. channel .. " " .. name, function(draw)
                local w, a, b, id = visit(channel, draw)
                w:event("GROUP_JOINED", 1, "B")
                w:event("GROUP_LEFT", 1, "A")
                unlock(w, 12.5)
                assert(#w.markers == 1)
                expect(b.warnings)
                w:advance(2.5)
                if locked then w.locked, w.peer = client.secret, a end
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
                expect(a.warnings, banner, doneBanner)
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
            property("MEAL-HOME " .. channel .. " finishes both short visits on " .. event .. clue, function(draw)
                local w, a, b, idA = visit(channel, draw)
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
                expect(b.warnings, banner, doneBanner)
                expect(b.sounds, 8959)
                w:advance(1.125)
                w.locked, w.peer = client.secret, a
                w:event("GROUP_LEFT", 1, "B")
                w:event("GROUP_JOINED", 1, "A")
                w:event(event, 1, "B")
                unlock(w, 15)
                expect(a.finishes, idA)
                expect(a.warnings, banner, doneBanner)
                expect(a.sounds, 8959)
                w:advance(25)
                assert(#w.markers == 4 and w.blockedCalls == 0)
            end)
        end
    end
end
