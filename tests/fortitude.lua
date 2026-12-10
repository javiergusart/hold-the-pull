local client = dofile("tests/client.lua")
local test, report = client.suite(arg and arg[1])
local generator = dofile("tests/generator.lua")
local ranks = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 }
local secret = client.secret
local checks = 0

local function check(condition)
    client.assert(condition)
    checks = checks + 1
end

local function aura(spell, id, expires)
    return { spellId = spell, auraInstanceID = id, expirationTime = expires }
end

local function world()
    local w = { members = {}, units = {}, icons = {}, overlays = {}, created = 0, reads = 0, partyShown = true,
        positions = 0, tooltipCalls = 0, writes = 0 }
    function w.newMember(token)
        return { unit = token, displayedUnit = token, shown = true,
            IsVisible = function(self) return w.partyShown and self.shown end }
    end
    for index, token in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
        w.members[index] = w.newMember(token)
        w.units[token] = { guid = "member-" .. index, auras = {} }
    end
    local party = { memberUnitFrames = w.members, petUnitFrames = { { displayedUnit = "partypet1" } } }
    function party.IsVisible() return w.partyShown end
    local db = { enabled = true, fortitude = true }
    local game = client.new(db)
    local env = game.api
    local tooltip = {}
    function tooltip:SetOwner(owner, anchor)
        assert(anchor == "ANCHOR_RIGHT")
        self.owner, self.anchor = owner, anchor
    end
    function tooltip:IsOwned(owner) return self.owner == owner end
    function tooltip:Hide() self.owner, self.unit, self.id = nil, nil, nil end
    function tooltip:SetUnitBuffByAuraInstanceID(unit, id, filter)
        assert(filter == "HELPFUL")
        w.tooltipCalls = w.tooltipCalls + 1
        for _, data in ipairs(w.units[unit].auras) do
            if data.auraInstanceID == id then
                self.unit, self.id = unit, id
                return true
            end
        end
        return false
    end
    local partyAPI = {
        CompactPartyFrame = party,
        PartyFrame = { OnAnyEditModeSystemAnchorChanged = function() end },
        GameTooltip = tooltip,
        UIParent = {},
        InCombatLockdown = function() return w.combat end,
        UnitGUID = function(unit) return w.units[unit].guid end,
        UnitIsVisible = function() return true end,
        UnitIsConnected = function() return true end,
        UnitInRange = function() return true, true end,
        C_Secrets = { ShouldAurasBeSecret = function() return false end },
        C_UnitAuras = {
            GetUnitAuraBySpellID = function(unit, spell)
                w.reads = w.reads + 1
                for _, data in ipairs(w.units[unit].auras) do
                    if data.spellId == spell then return data end
                end
            end,
            GetBuffDataByIndex = function(unit, index, filter)
                assert(filter == "HELPFUL")
                w.reads = w.reads + 1
                return w.units[unit].auras[index]
            end,
            GetAuraDataByIndex = env.C_UnitAuras.GetAuraDataByIndex,
        },
    }
    for key, value in pairs(partyAPI) do env[key] = value end
    function env.UnitBuff() error("legacy aura API") end
    function env.UnitAura() error("legacy aura API") end
    function env.CompactPartyFrame_Generate() env.CompactPartyFrame = party end
    function env.CompactRaidGroup_UpdateLayout() end
    function env.CompactUnitFrame_SetUnit(member, unit) member.unit, member.displayedUnit = unit, unit end
    function env.CompactUnitFrame_UpdateUnitEvents() end
    function env.hooksecurefunc(owner, name, hook)
        assert(not w.combat and not w.combatEvent)
        local original = assert(owner[name])
        owner[name] = function(...)
            original(...)
            hook(...)
        end
    end
    function env.CreateFrame(kind, name, parent, template)
        assert(not w.combat and not w.combatEvent and kind == "Frame" and not name and not template)
        assert(parent == env.UIParent)
        local overlay = { parent = parent, clicks = false }
        function overlay:SetPoint(point, member, relativePoint, x, y)
            assert(not w.combat and not w.combatEvent and member ~= self.parent)
            self.anchor = { point, member, relativePoint, x, y }
            self.member = member
            w.icons[member] = self
            w.positions = w.positions + 1
        end
        function overlay:ClearAllPoints()
            assert(not w.combat and not w.combatEvent)
            if self.member and w.icons[self.member] == self then w.icons[self.member] = nil end
            self.anchor = nil
        end
        function overlay.SetSize(_, width, height) assert(not w.combat and width > 0 and height > 0) end
        function overlay.SetFrameStrata(_, strata) assert(not w.combat and strata == "MEDIUM") end
        if w.mouseAPI == "legacy-motion" then
            function overlay:EnableMouseMotion(value) self.motion = value end
        elseif w.mouseAPI ~= "none" then
            function overlay:SetMouseClickEnabled(value) self.clicks = value end
            function overlay:SetMouseMotionEnabled(value) self.motion = value end
        end
        function overlay:EnableMouse(value)
            assert(value == false, "mouse clicks would intercept member targeting")
            self.clicks, self.motion = value, value
        end
        function overlay:SetScript(script, fn)
            self[script] = fn
            if fn and (script == "OnEnter" or script == "OnLeave") then
                self.clicks, self.motion = true, true
            end
        end
        function overlay:SetShown(value)
            w.writes = w.writes + 1
            self.shown = value
        end
        function overlay:Hide() self:SetShown(false) end
        function overlay.CreateTexture()
            assert(not w.combat)
            local icon = {}
            function icon.SetAllPoints(_, relativeTo) assert(not w.combat and relativeTo == overlay) end
            function icon.SetTexture(_, texture) assert(not w.combat and texture) end
            return icon
        end
        w.overlays[#w.overlays + 1] = overlay
        w.created = w.created + 1
        return overlay
    end
    w.env, w.db, w.game, w.refresh, w.tooltip = env, db, game, game.addon.fortitude.refresh, tooltip
    function w.event(event, ...)
        if event == "PLAYER_REGEN_DISABLED" then w.combatEvent = true end
        if event == "PLAYER_REGEN_ENABLED" then w.combatEvent = false end
        game:event(event, ...)
    end
    function w:icon(index) return self.icons[self.members[index]] end
    function w:visible(index) local icon = self:icon(index) return icon and icon.shown end
    function w:tick()
        for _, icon in ipairs(self.overlays) do
            if icon.shown then icon:OnUpdate() end
        end
    end
    return w
end

test("3756e6a both switches control the overlays without reading auras while disabled", function()
    local random = generator()
    local w = world()
    w.units.party4.auras = { aura(ranks[random(#ranks)], random(1000)) }
    w.db.fortitude = false
    w.refresh()
    check(w.created == 0)
    w.db.fortitude = true
    w.refresh()
    check(w.created == 5 and w:visible(5) and not w:visible(1))
    for _, key in ipairs({ "enabled", "fortitude" }) do
        w.db[key] = false
        w.refresh()
        check(not w:visible(5))
        local reads, writes = w.reads, w.writes
        w.refresh()
        w.event("UNIT_AURA", "party4", { addedAuras = w.units.party4.auras })
        check(not w:visible(5) and w.reads == reads and w.writes == writes)
        w.db[key] = true
        w.refresh()
        check(w:visible(5) and w.created == 5)
    end
end)

test("Fortitude stays inside each current member's top right corner through layout changes", function()
    local w = world()
    w.refresh()
    local function anchored()
        for index, member in ipairs(w.members) do
            local icon = w:icon(index)
            local a = icon.anchor
            check(a[1] == "TOPRIGHT" and a[2] == member and a[3] == "TOPRIGHT" and a[4] == -2 and a[5] == -2)
            check(icon.parent == w.env.UIParent)
        end
    end
    anchored()
    w.env.PartyFrame:OnAnyEditModeSystemAnchorChanged()
    w.env.CompactRaidGroup_UpdateLayout(w.env.CompactPartyFrame)
    anchored()
    w.combat = true
    w.env.PartyFrame:OnAnyEditModeSystemAnchorChanged()
    anchored()
    w.combat = false
    w.event("PLAYER_REGEN_ENABLED")
    anchored()
    check(w.created == 5 and w.positions == 5)
end)

test("9ba04a4 all ranks and aura APIs / 82d36bd confirmed removal while range is unreadable", function()
    local random = generator()
    for _, lookup in ipairs({ "direct", "indexed" }) do
        local w = world()
        if lookup == "indexed" then w.env.C_UnitAuras.GetUnitAuraBySpellID = nil end
        w.refresh()
        for _, spell in ipairs(ranks) do
            local id = random(50000)
            w.units.player.auras = { aura(430, id), aura(spell, id + 1) }
            w.event("UNIT_AURA", "player", { isFullUpdate = true })
            check(w:visible(1))
            w.units.player.auras = { aura(430, id) }
            w.event("UNIT_AURA", "player")
            check(not w:visible(1))
            local slot = random(4) + 1
            local unit = w.members[slot].displayedUnit
            local reads = w.reads
            w.event("UNIT_AURA", unit, { addedAuras = { aura(430, id), aura(spell, id + 1) } })
            w.event("UNIT_AURA", unit, { removedAuraInstanceIDs = { id } })
            check(w:visible(slot) and not w:visible(1) and w.reads == reads)
            w.env.UnitInRange = function() return secret, secret end
            w.units[unit].auras = { aura(ranks[random(#ranks)], id + 2) }
            w.event("UNIT_AURA", unit, { removedAuraInstanceIDs = { id + 1 } })
            check(w:visible(slot))
            w.units[unit].auras = {}
            w.event("UNIT_AURA", unit, { removedAuraInstanceIDs = { id + 2 }, updatedAuraInstanceIDs = { id } })
            check(not w:visible(slot))
            w.event("PLAYER_REGEN_ENABLED")
            check(not w:visible(slot))
            w.env.UnitInRange = function() return true, true end
            w.units[unit].auras = { aura(spell, id + 3) }
            w.event("UNIT_AURA", unit, { updatedAuraInstanceIDs = { id + 3 } })
            check(w:visible(slot))
            w.units[unit].auras = {}
            w.event("UNIT_AURA", unit, { updatedAuraInstanceIDs = { id + 3 } })
            check(not w:visible(slot))
        end
    end
end)

test("a timed buff disappears at its absolute expiry without an aura event or hover", function()
    for _, lookup in ipairs({ "direct", "indexed" }) do
        local w = world()
        if lookup == "indexed" then w.env.C_UnitAuras.GetUnitAuraBySpellID = nil end
        w.game:advance(70)
        w.units.party1.auras = { aura(1243, 42, 100) }
        w.refresh()
        local reads = w.reads
        w.game:advance(29.75)
        w:tick()
        check(w:visible(2) and w.reads == reads)
        w.units.party1.auras = {}
        w.game:advance(0.25)
        check(not w:visible(2) and w.reads > reads)
    end
end)

test("a new Fortitude can show after a confirmed loss even when its timer is hidden", function()
    for _, lookup in ipairs({ "direct", "indexed" }) do
        for _, oldID in ipairs({ 42, secret }) do
            for _, newID in ipairs({ 43, secret }) do
                for _, update in ipairs({ "added", "scan" }) do
                    local w = world()
                    if lookup == "indexed" then w.env.C_UnitAuras.GetUnitAuraBySpellID = nil end
                    w.units.party1.auras = { aura(1243, oldID, 100) }
                    w.refresh()
                    check(w:visible(2))
                    w.units.party1.auras = {}
                    w.game:advance(100)
                    check(not w:visible(2))

                    w.game:advance(20)
                    local recast = aura(1243, newID, secret)
                    w.units.party1.auras = { recast }
                    local delta = update == "added" and { addedAuras = { recast } } or { isFullUpdate = true }
                    w.event("UNIT_AURA", "party1", delta)
                    check(w:visible(2))
                end
            end
        end
    end
end)

test("an eventless renewal keeps the icon until the refreshed deadline", function()
    local w = world()
    w.units.party1.auras = { aura(1243, 42, 100) }
    w.refresh()
    w.game:advance(99)
    w.units.party1.auras = { aura(1243, 42, 120) }
    w.game:advance(1)
    check(w:visible(2))
    local reads = w.reads
    w.game:advance(19.75)
    w:tick()
    check(w:visible(2) and w.reads == reads)
    w.game:advance(0.25)
    check(not w:visible(2) and w.reads > reads)
    w.event("UNIT_AURA", "party1", { isFullUpdate = true })
    check(not w:visible(2))
end)

test("a removed Fortitude and its replacement can arrive in one update", function()
    for _, lookup in ipairs({ "direct", "indexed" }) do
        for _, added in ipairs({ false, true }) do
            local w = world()
            if lookup == "indexed" then w.env.C_UnitAuras.GetUnitAuraBySpellID = nil end
            w.units.party1.auras = { aura(1243, 42, 2) }
            w.refresh()
            w.game:advance(2)
            check(not w:visible(2))
            local recast = aura(1243, secret, secret)
            w.units.party1.auras = { recast }
            w.event("UNIT_AURA", "party1", {
                removedAuraInstanceIDs = { 17, 42 },
                addedAuras = added and { recast } or nil,
            })
            check(w:visible(2))
            w:icon(2):OnEnter()
            check(w.tooltip.owner == nil)
        end
    end
end)

test("confirmed Fortitude removal clears the old icon when another slot is unreadable", function()
    local w = world()
    w.env.C_UnitAuras.GetUnitAuraBySpellID = nil
    local shield = aura(17, 95, 600)
    w.units.party1.auras = { aura(1243, 42, secret), shield }
    w.refresh()
    check(w:visible(2))
    w.units.party1.auras = { shield }
    w.env.C_Secrets.ShouldUnitAuraIndexBeSecret = function(_, slot) return slot == 1 end
    w.event("UNIT_AURA", "party1", { removedAuraInstanceIDs = { 99 } })
    check(w:visible(2))
    w.event("UNIT_AURA", "party1", { removedAuraInstanceIDs = { 42 } })
    check(not w:visible(2))
    w.game:advance(300)
    check(not w:visible(2))
    local recast = aura(1243, 43, 600)
    w.units.party1.auras[2] = recast
    w.event("UNIT_AURA", "party1", { addedAuras = { recast } })
    check(w:visible(2))
end)

test("an expired row cannot mask a live replacement rank", function()
    for _, lookup in ipairs({ "direct", "indexed" }) do
        local w = world()
        if lookup == "indexed" then w.env.C_UnitAuras.GetUnitAuraBySpellID = nil end
        local stale = aura(1243, 42, 100)
        w.units.party1.auras = { stale }
        w.refresh()
        w.game:advance(99)
        w.units.party1.auras = { stale, aura(21564, 43, 120) }
        w.game:advance(1)
        check(w:visible(2))
        w:icon(2):OnEnter()
        check(w.tooltip.unit == "party1" and w.tooltip.id == 43)
        w:icon(2):OnLeave()
        w.game:advance(19.75)
        check(w:visible(2))
        w.game:advance(0.25)
        check(not w:visible(2))
    end
end)

test("a known deadline still clears the icon when the recheck is unreadable", function()
    for _, failure in ipairs({ "restricted", "out of range", "secret fields", "missing time", "error" }) do
        local w = world()
        local buff = aura(1243, 42, 100)
        w.units.party1.auras = { buff }
        w.refresh()
        w.game:advance(99)
        local lookup = w.env.C_UnitAuras.GetUnitAuraBySpellID
        if failure == "restricted" then
            w.env.C_Secrets.ShouldAurasBeSecret = function() return true end
        elseif failure == "out of range" then
            w.units.party1.auras = {}
            w.env.UnitInRange = function(unit) return unit ~= "party1", true end
            w.event("UNIT_IN_RANGE_UPDATE", "party1", false)
        elseif failure == "secret fields" then
            buff.expirationTime, buff.auraInstanceID = secret, secret
        elseif failure == "missing time" then
            buff.expirationTime = nil
        else
            w.env.C_UnitAuras.GetUnitAuraBySpellID = function() error("aura unavailable") end
        end
        w.event("UNIT_AURA", "party1", { isFullUpdate = true })
        check(w:visible(2))
        w.game:advance(1)
        check(not w:visible(2))
        w.env.C_Secrets.ShouldAurasBeSecret = function() return false end
        w.env.UnitInRange = function() return true, true end
        w.env.C_UnitAuras.GetUnitAuraBySpellID = lookup
        w.units.party1.auras = { aura(1243, 42, secret) }
        w.event("UNIT_IN_RANGE_UPDATE", "party1", true)
        check(not w:visible(2))
        w.units.party1.auras = { aura(1243, 42, 120) }
        w.event("UNIT_IN_RANGE_UPDATE", "party1", true)
        check(w:visible(2))
    end
end)

test("a confirmed aura without a readable deadline stays visible", function()
    local w = world()
    w.units.player.auras = { aura(1243, 41) }
    w.units.party1.auras = { aura(1244, 42, 0) }
    w.units.party2.auras = { aura(1245, 43, secret) }
    w.units.party3.auras = { aura(2791, 44, math.huge) }
    w.units.party4.auras = { aura(10937, 45, 100) }
    w.refresh()
    w.units.party4.auras = { aura(10937, secret, secret) }
    w.event("UNIT_AURA", "party4", { isFullUpdate = true })
    w:icon(5):OnEnter()
    check(w:visible(5) and w.tooltipCalls == 0)
    w.units.party4.auras = { aura(10937, 46, secret) }
    w.game:advance(200)
    for i = 1, 5 do check(w:visible(i)) end
    local reads = w.reads
    w.game:advance(200)
    check(w:visible(5) and w.reads == reads)
end)

test("expiry follows the current GUID after a slot swap or a token is reused", function()
    local w = world()
    w.units.party1.auras = { aura(1243, 42, 100) }
    w.units.party2.auras = { aura(1244, 43, 120) }
    w.refresh()
    w.game:advance(99)
    w.members[2].displayedUnit, w.members[3].displayedUnit = "party2", "party1"
    w.units.party1.auras = {}
    w.game:advance(1)
    check(w:visible(2) and not w:visible(3))
    w.units.party2.guid, w.units.party2.auras = "replacement", { aura(1244, 43, 140) }
    w.game:advance(20)
    check(w:visible(2) and not w:visible(3))
    w.game:advance(20)
    check(not w:visible(2) and w.positions == 5)
end)

test("timed deltas and option toggles reconcile without moving combat anchors", function()
    local w = world()
    w.refresh()
    w.combat = true
    w.event("PLAYER_REGEN_DISABLED")
    local buff = aura(1243, 42, 100)
    w.units.party1.auras = { buff }
    w.event("UNIT_AURA", "party1", { addedAuras = { buff } })
    check(w:visible(2) and w.positions == 5)
    w.db.fortitude = false
    w.refresh()
    local reads = w.reads
    w.game:advance(100)
    check(not w:visible(2) and w.positions == 5 and w.reads == reads)
    w.db.fortitude = true
    w.refresh()
    check(not w:visible(2))
    buff.expirationTime = 120
    w.event("UNIT_AURA", "party1", { addedAuras = { buff } })
    w.game:advance(19.75)
    check(w:visible(2) and w.positions == 5)
    w.game:advance(0.25)
    check(not w:visible(2) and w.positions == 5)
    w.combat = false
    w.event("PLAYER_REGEN_ENABLED")
    check(not w:visible(2) and w.positions == 5 and w.created == 5)
end)

test("an updated expiry changes visibility only when the buff expires", function()
    local w = world()
    w.units.party1.auras = { aura(1243, 42, 100) }
    w.refresh()
    w.game:advance(99)
    local writes = w.writes
    w.units.party1.auras = { aura(1243, 42, 120) }
    w.event("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 42 } })
    local reads = w.reads
    w.game:advance(1)
    check(w:visible(2) and w.writes == writes and w.reads == reads)
    w.game:advance(20)
    check(not w:visible(2) and w.writes == writes + 1)
    w.event("UNIT_AURA", "party1", { isFullUpdate = true })
    check(not w:visible(2) and w.writes == writes + 1)
end)

test("unrelated aura updates leave icon visibility alone", function()
    local random = generator()
    local w = world()
    w.refresh()
    local buff = aura(ranks[random(#ranks)], random(1000))
    local writes = w.writes
    w.event("UNIT_AURA", "party2", { addedAuras = { buff } })
    check(w:visible(3) and w.writes == writes + 1)
    w.event("UNIT_AURA", "party2", { removedAuraInstanceIDs = { buff.auraInstanceID + 1 } })
    check(w:visible(3) and w.writes == writes + 1)
    w.event("UNIT_AURA", "party2", { removedAuraInstanceIDs = { buff.auraInstanceID } })
    check(not w:visible(3) and w.writes == writes + 2)
    w.event("UNIT_AURA", "party2", { removedAuraInstanceIDs = { buff.auraInstanceID } })
    check(not w:visible(3) and w.writes == writes + 2)
end)

test("icons follow the displayed party member through layout and identity changes", function()
    local w = world()
    w.units.party1.auras = { aura(1243, 1) }
    w.refresh()
    check(w:visible(2) and not w:visible(3))
    w.env.C_Secrets.ShouldAurasBeSecret = function() return true end
    w.env.CompactUnitFrame_SetUnit(w.members[2], "party2")
    w.env.CompactUnitFrame_SetUnit(w.members[3], "party1")
    check(not w:visible(2) and w:visible(3))
    w.members[3].displayedUnit = "partypet1"
    w.env.CompactUnitFrame_UpdateUnitEvents(w.members[3])
    check(not w:visible(3))
    w.env.CompactUnitFrame_SetUnit(w.members[3], "party1")
    check(w:visible(3))
    w.units.party1.guid = "replacement"
    w.event("GROUP_ROSTER_UPDATE")
    check(not w:visible(3))
    w.env.CompactUnitFrame_SetUnit(w.members[3], "raid1")
    w.event("UNIT_AURA", "raid1", { addedAuras = { aura(1244, 7) } })
    check(not w:visible(3))
    w.env.CompactUnitFrame_SetUnit({ displayedUnit = "party1" }, "party1")
    check(w.created == 5)
end)

test("9ba04a4 / dc5a9d2 party icons follow their GUID's last readable Fortitude", function()
    local random = generator()
    local states = { { false, false }, { false, true }, { true, false }, { true, true } }
    for _, before in ipairs(states) do
        for _, after in ipairs(states) do
            for flags = 0, 7 do
                local restricted, swap, replace = flags % 2 == 1, math.floor(flags / 2) % 2 == 1, flags >= 4
                local w = world()
                local function buffs(state)
                    for i = 1, 2 do
                        local spell = aura(ranks[random(#ranks)], random(10000))
                        w.units["party" .. i].auras = state[i] and { spell } or {}
                    end
                end
                buffs(before)
                w.refresh()
                check(w:visible(2) == before[1] and w:visible(3) == before[2])
                w.env.C_Secrets.ShouldAurasBeSecret = function() return restricted end
                if replace then w.units.party1.guid = "replacement-" .. random(1000) end
                buffs(after)
                local first, second = swap and 3 or 2, swap and 2 or 3
                w.env.CompactUnitFrame_SetUnit(w.members[first], "party1")
                w.env.CompactUnitFrame_SetUnit(w.members[second], "party2")
                w.event("GROUP_ROSTER_UPDATE")
                local visible = restricted and before or after
                check(w:visible(first) == (visible[1] and not (restricted and replace)))
                check(w:visible(second) == visible[2])
                restricted = false
                w.event("ADDON_RESTRICTION_STATE_CHANGED")
                check(w:visible(first) == after[1] and w:visible(second) == after[2])
            end
        end
    end
end)

test("ea43fa6 a return to range reconciles the member's last known aura", function()
    local random = generator()
    local w = world()
    w.units.party1.auras = { aura(ranks[random(#ranks)], random(1000)) }
    w.refresh()
    check(w:visible(2))
    w.units.party1.auras = {}
    w.env.UnitInRange = function() return false, true end
    w.event("UNIT_AURA", "party1", { isFullUpdate = true })
    check(w:visible(2))
    local reads = w.reads
    w.event("UNIT_IN_RANGE_UPDATE", "party1", false)
    w.event("UNIT_IN_RANGE_UPDATE", "party1", secret)
    w.event("UNIT_IN_RANGE_UPDATE", secret, true)
    check(w:visible(2) and w.reads == reads)
    w.env.UnitInRange = function() return true, true end
    w.env.C_Secrets.ShouldAurasBeSecret = function() return true end
    w.event("UNIT_IN_RANGE_UPDATE", "party1", true)
    check(w:visible(2) and w.reads == reads)
    w.env.C_Secrets.ShouldAurasBeSecret = function() return false end
    w.event("UNIT_IN_RANGE_UPDATE", "party1", true)
    check(not w:visible(2))
    w.units.party1.auras = { aura(ranks[random(#ranks)], random(1000)) }
    w.event("UNIT_IN_RANGE_UPDATE", "party1", true)
    check(w:visible(2))
end)

test("hidden compact party members and containers leave no overlay hitbox", function()
    local w = world()
    w.units.party3.auras = { aura(10938, 3) }
    w.refresh()
    check(w:visible(4))
    w.partyShown = false
    w:tick()
    check(not w:visible(4))
    w.units.party3.auras = {}
    w.event("UNIT_AURA", "party3", { removedAuraInstanceIDs = { 3 } })
    w.partyShown = true
    check(not w:visible(4))
    w.members[4].shown = false
    w.event("UNIT_AURA", "party3", { addedAuras = { aura(1243, 4) } })
    check(not w:visible(4))
    w.members[4].shown = true
    w.env.CompactUnitFrame_UpdateUnitEvents(w.members[4])
    check(w:visible(4))
end)

for _, retry in ipairs({ "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED" }) do
    test("dc5a9d2 first readable " .. retry .. " reconciles only visible party members", function()
        local random = generator()
        local w = world()
        local start = random(3)
        local had, gained, away = start + 1, start % 3 + 2, (start + 1) % 3 + 2
        local a, b, c = w.members[had].displayedUnit, w.members[gained].displayedUnit, w.members[away].displayedUnit
        local id, spell = random(1000), ranks[random(#ranks)]
        w.units[a].auras, w.units[c].auras = { aura(spell, id) }, { aura(spell, id + 1) }
        w.refresh()
        check(w:visible(had) and not w:visible(gained) and w:visible(away))
        w.units[a].auras, w.units[b].auras, w.units[c].auras = {}, { aura(spell, id + 2) }, {}
        w.units.raid1 = { guid = "raid-member", auras = { aura(spell, id + 3) } }
        w.env.CompactUnitFrame_SetUnit(w.members[5], "raid1")
        local reads = w.reads
        for _, hidden in ipairs({ true, secret }) do
            w.env.C_Secrets.ShouldAurasBeSecret = function() return hidden end
            w.event("PLAYER_ENTERING_WORLD")
            w.event("UNIT_AURA", b, { addedAuras = w.units[b].auras })
            w.event("UNIT_AURA", a, { removedAuraInstanceIDs = { id } })
            w.event(retry)
            check(w:visible(had) and not w:visible(gained) and w:visible(away) and w.reads == reads)
        end
        w.env.C_Secrets.ShouldAurasBeSecret = function() return false end
        w.env.UnitInRange = function(unit) return unit ~= c, true end
        w.event(retry)
        check(not w:visible(had) and w:visible(gained) and w:visible(away) and not w:visible(5))
    end)
end

test("an incomplete scan cannot remove a known buff", function()
    local w = world()
    w.units.party4.auras = { aura(10937, 6) }
    w.refresh()
    check(w:visible(5))
    w.units.party4.auras = {}
    for _, challenge in ipairs({
        { w.env, "UnitIsVisible", function() return false end },
        { w.env, "UnitIsConnected", function() return false end },
        { w.env, "UnitInRange", function() return false, true end },
        { w.env, "UnitInRange", function() return false, false end },
        { w.env, "UnitInRange", function() return secret, true end },
        { w.env.C_UnitAuras, "GetUnitAuraBySpellID", function() error("unavailable") end },
        { w.env.C_UnitAuras, "GetUnitAuraBySpellID", function() return secret end },
        { w.env.C_UnitAuras, "GetUnitAuraBySpellID", function() return { spellId = secret } end },
        { w.env.C_Secrets, "ShouldSpellAuraBeSecret", function(spell) return spell == 10937 end },
    }) do
        local api, key, value = unpack(challenge)
        local saved = api[key]
        api[key] = value
        w.event("UNIT_AURA", "party4", { isFullUpdate = true })
        check(w:visible(5))
        api[key] = saved
    end
    w.env.C_UnitAuras.GetUnitAuraBySpellID = nil
    w.env.C_Secrets.ShouldUnitAuraIndexBeSecret = function(_, index) return index == 1 end
    w.event("UNIT_AURA", "party4")
    check(w:visible(5))
    w.env.C_Secrets.ShouldUnitAuraIndexBeSecret = nil
    w.event("UNIT_AURA", "party4")
    check(not w:visible(5))
end)

test("late party frames acquire their icons when out of combat", function()
    local w = world()
    w.env.CompactPartyFrame = nil
    w.units.party2.auras = { aura(1243, 9) }
    w.refresh()
    check(w.created == 0)
    w.combat = true
    w.env.CompactPartyFrame_Generate()
    w.event("GROUP_ROSTER_UPDATE")
    check(w.created == 0)
    w.combat = false
    w.event("PLAYER_REGEN_ENABLED")
    check(w.created == 5 and w:visible(3))
    w.combat = true
    w.units.party2.auras = {}
    w.event("UNIT_AURA", "party2", { isFullUpdate = true })
    check(not w:visible(3) and w.created == 5)
    w.event("UNIT_AURA", "party2", { addedAuras = { aura(1243, 10) } })
    check(w:visible(3))
    w.db.fortitude = false
    w.refresh()
    check(not w:visible(3))
end)

test("07b7c77 setup waits for readable lockdown and retries after combat", function()
    local random = generator()
    local w = world()
    w.units.party1.auras = { aura(ranks[random(#ranks)], random(1000)) }
    w.env.InCombatLockdown = function() error("unavailable") end
    w.refresh()
    check(w.created == 0)
    w.env.InCombatLockdown = function() return secret end
    w.event("PLAYER_ENTERING_WORLD")
    check(w.created == 0)
    w.env.InCombatLockdown = function() return false end
    w.event("PLAYER_REGEN_ENABLED")
    check(w.created == 5 and w:visible(2))
end)

test("enabling compact party frames out of combat displays the current buff immediately", function()
    local w = world()
    w.env.CompactPartyFrame = nil
    w.refresh()
    check(w.created == 0)
    w.units.party4.auras = { aura(21564, 5) }
    w.env.CompactPartyFrame_Generate()
    check(w.created == 5 and w:visible(5))
    w.env.CompactPartyFrame_Generate()
    check(w.created == 5 and w:visible(5))
end)

test("the combat event defers new anchors while the lockdown query still reports false", function()
    local w = world()
    w.env.CompactPartyFrame = nil
    w.db.fortitude = false
    w.refresh()
    w.event("PLAYER_REGEN_DISABLED")
    w.db.fortitude = true
    w.env.CompactPartyFrame_Generate()
    w.refresh()
    w.event("GROUP_ROSTER_UPDATE")
    check(w.positions == 0 and w.created == 0)
    w.combat = true
    w.event("UNIT_AURA", "party2", { isFullUpdate = true })
    check(w.positions == 0 and w.created == 0)
    w.combat = false
    w.units.party2.auras = { aura(1243, 9) }
    w.event("GROUP_ROSTER_UPDATE")
    check(w.positions == 0)
    w.event("PLAYER_REGEN_ENABLED")
    check(w.positions == 5 and w:visible(3))
end)

test("replaced frames release their icon and tooltip before layout can rebind", function()
    local w = world()
    w.units.party2.auras = { aura(21564, 41) }
    w.refresh()
    local oldMember, oldIcon = w.members[3], w:icon(3)
    oldIcon:OnEnter()
    check(w.tooltip.owner == oldIcon and w.tooltip.id == 41)
    w.event("PLAYER_REGEN_DISABLED")
    w.members[3] = w.newMember("party2")
    w:tick()
    check(oldMember.shown and not oldIcon.shown and w.tooltip.owner == nil)
    w.env.C_Secrets.ShouldAurasBeSecret = function() return true end
    w.event("GROUP_ROSTER_UPDATE")
    check(w.positions == 5 and not w:visible(3))
    w.event("PLAYER_REGEN_ENABLED")
    check(w.positions == 6 and w.created == 5 and w:visible(3))
    check(w:icon(3).anchor[2] == w.members[3])

    w.env.CompactPartyFrame = nil
    w:tick()
    check(not w:visible(3))
    w.env.CompactPartyFrame_Generate()
    check(w:visible(3))

    w.game.group = "RAID"
    w.event("GROUP_ROSTER_UPDATE")
    check(not w:visible(3))
    w.game.group = "PARTY"
    w.env.CompactRaidGroup_UpdateLayout(w.env.CompactPartyFrame)
    check(w:visible(3))
    w.game.group = nil
    w:tick()
    check(not w:visible(3))
end)

test("aura and vehicle changes resolve the active member's token after a slot reorder", function()
    local w = world()
    w.units.party1.auras = { aura(10938, 11) }
    w.units.party3.auras = { aura(21562, 33) }
    w.refresh()
    local first, third = w.members[2], w.members[4]
    first.displayedUnit, first.unit = nil, "party3"
    third.displayedUnit = "party1"
    w.event("UNIT_AURA", "party1", { isFullUpdate = true })
    w:icon(2):OnEnter()
    check(w.tooltip.unit == "party3" and w.tooltip.id == 33)
    w:icon(4):OnEnter()
    check(w.tooltip.unit == "party1" and w.tooltip.id == 11)
    check(w.positions == 5)
    third.displayedUnit = "partypet3"
    w.env.CompactUnitFrame_UpdateUnitEvents(third)
    check(not w:visible(4) and w.tooltip.owner == nil)
    third.displayedUnit = "party1"
    w.env.CompactUnitFrame_UpdateUnitEvents(third)
    check(w:visible(4))
    third.displayedUnit = secret
    w.env.CompactUnitFrame_UpdateUnitEvents(third)
    check(not w:visible(4))
end)

test("native hover refreshes the current instance and leaves party clicks enabled underneath", function()
    local w = world()
    w.units.party2.auras = { aura(21564, 401002) }
    w.refresh()
    local icon = w:icon(3)
    check(icon.motion and not icon.clicks)
    icon:OnEnter()
    check(w.tooltip.owner == icon and w.tooltip.anchor == "ANCHOR_RIGHT")
    check(w.tooltip.unit == "party2" and w.tooltip.id == 401002 and w.tooltipCalls == 1)
    w:tick()
    check(w.tooltipCalls == 2)
    w.units.party2.auras = { aura(21564, 702011) }
    w:tick()
    check(w.tooltip.id == 702011 and w.tooltipCalls == 3)
    w.units.party2.auras = { aura(10938, 802731) }
    w.event("UNIT_AURA", "party2", { isFullUpdate = true })
    check(w.tooltip.id == 802731 and w.tooltipCalls == 4)
    icon:OnLeave()
    check(w.tooltip.owner == nil and w:visible(3))

    local other = {}
    icon:OnEnter()
    w.tooltip:SetOwner(other, "ANCHOR_RIGHT")
    local calls = w.tooltipCalls
    w:tick()
    icon:OnLeave()
    w.db.fortitude = false
    w.refresh()
    check(w.tooltip.owner == other and w.tooltipCalls == calls and not w:visible(3))
end)

test("indexed hover uses the matched buff's instance ID and supports motion-only fallback", function()
    for _, mouseAPI in ipairs({ "legacy-motion", "none" }) do
        local w = world()
        w.mouseAPI = mouseAPI
        w.env.C_UnitAuras.GetUnitAuraBySpellID = nil
        w.units.party1.auras = { aura(430, 99), aura(1243, 1900927) }
        w.refresh()
        local icon = w:icon(2)
        check(w:visible(2) and not icon.clicks and (icon.motion == true) == (mouseAPI == "legacy-motion"))
        if icon.motion then
            icon:OnEnter()
            check(w.tooltip.unit == "party1" and w.tooltip.id == 1900927)
        end
    end
end)

test("unreadable source lookups and setter failures keep the icon and close only its tooltip", function()
    local w = world()
    local data = aura(1243, 99)
    local apis, predicates = w.env.C_UnitAuras, w.env.C_Secrets
    w.units.party1.auras = { data }
    w.refresh()
    local icon, other = w:icon(2), {}
    local function assertSourceRejected(api, key, failure)
        icon:OnEnter()
        check(w.tooltip.owner == icon)
        local saved, calls = api[key], w.tooltipCalls
        api[key] = failure
        w:tick()
        check(w.tooltip.owner == nil and w:visible(2) and w.tooltipCalls == calls)
        w.tooltip:SetOwner(other, "ANCHOR_RIGHT")
        icon:OnEnter()
        check(w.tooltip.owner == other and w.tooltipCalls == calls)
        api[key] = saved
    end
    assertSourceRejected(predicates, "ShouldAurasBeSecret", function() return secret end)
    assertSourceRejected(predicates, "ShouldSpellAuraBeSecret", function() return true end)
    assertSourceRejected(predicates, "ShouldUnitAuraInstanceBeSecret", function(unit, id)
        assert(unit == "party1" and id == 99)
        return secret
    end)
    assertSourceRejected(apis, "GetUnitAuraBySpellID", function() error("Aura lookup blocked") end)
    assertSourceRejected(apis, "GetUnitAuraBySpellID", function() return secret end)
    assertSourceRejected(apis, "GetUnitAuraBySpellID", function() return aura(secret, 99) end)
    assertSourceRejected(apis, "GetUnitAuraBySpellID", function() return aura(1243, secret) end)
    assertSourceRejected(apis, "GetUnitAuraBySpellID", function() return aura(1243, 0) end)
    assertSourceRejected(apis, "GetUnitAuraBySpellID", function() return nil end)

    apis.GetUnitAuraBySpellID = nil
    assertSourceRejected(predicates, "ShouldUnitAuraIndexBeSecret", function() return true end)
    assertSourceRejected(apis, "GetBuffDataByIndex", function() error("Buff lookup blocked") end)
    assertSourceRejected(apis, "GetBuffDataByIndex", function() return secret end)

    data.expirationTime, data.duration, data.sourceUnit = secret, secret, secret
    local setter = w.tooltip.SetUnitBuffByAuraInstanceID
    for _, fail in ipairs({
        function() return false end,
        function() return secret end,
        function() error("Native tooltip blocked") end,
        function(self) self:SetOwner(other, "ANCHOR_RIGHT") return false end,
    }) do
        icon:OnEnter()
        check(w.tooltip.owner == icon and w.tooltip.id == 99)
        w.tooltip.SetUnitBuffByAuraInstanceID = fail
        w:tick()
        check(w.tooltip.owner ~= icon and w:visible(2))
        w.tooltip.SetUnitBuffByAuraInstanceID = setter
    end
    w.tooltip.SetUnitBuffByAuraInstanceID = function(self)
        self:SetOwner(other, "ANCHOR_RIGHT")
        return false
    end
    icon:OnEnter()
    check(w.tooltip.owner == other)
end)

test("hover sends only an instance ID from a fresh API lookup", function()
    local w = world()
    w.refresh()
    w.event("UNIT_AURA", "party4", { addedAuras = { aura(1245, 8) } })
    local icon = w:icon(5)
    check(w:visible(5))
    icon:OnEnter()
    check(w.tooltip.owner == nil and w.tooltipCalls == 0)
    w.units.party4.auras = { aura(1245, 928181) }
    icon:OnEnter()
    check(w.tooltip.owner == icon and w.tooltip.id == 928181 and w.tooltipCalls == 1)
    w.units.party4.guid = "different-player"
    w:tick()
    check(w.tooltip.owner == nil and w.tooltipCalls == 1)
    w.event("GROUP_ROSTER_UPDATE")
    check(w:visible(5))
    w.units.party4.auras = { aura(1245, secret) }
    w.event("UNIT_AURA", "party4", { isFullUpdate = true })
    icon:OnEnter()
    check(w:visible(5) and w.tooltip.owner == nil and w.tooltipCalls == 1)
end)

local replacementCases = 0
for _, lookup in ipairs({ "direct", "indexed" }) do
    for _, relativeTime in ipairs({ -0.125, 0, 0.125 }) do
        for _, source in ipairs({ "delta", "lookup" }) do
            for _, kind in ipairs({ "same rank hidden ID", "same rank new ID", "different rank hidden ID" }) do
                for _, inRange in ipairs({ false, true }) do
                    replacementCases = replacementCases + 1
                    test(("FORT-REPLACEMENT %s / %+g / %s / %s / range=%s")
                        :format(lookup, relativeTime, source, kind, tostring(inRange)), function()
                        local w = world()
                        if lookup == "indexed" then w.env.C_UnitAuras.GetUnitAuraBySpellID = nil end
                        w.env.UnitInRange = function(unit) return unit ~= "party1" or inRange, true end
                        local deadline = 2
                        w.units.party1.auras = { aura(1243, 42, deadline) }
                        w.refresh()
                        check(w:visible(2))
                        w.game:advance(deadline + relativeTime)
                        check(w:visible(2) == (relativeTime < 0))

                        local spell = kind == "different rank hidden ID" and 21564 or 1243
                        local id = kind == "same rank new ID" and 43 or secret
                        local recast = aura(spell, id, secret)
                        w.units.party1.auras = { recast }
                        w.event("UNIT_AURA", "party1", {
                            removedAuraInstanceIDs = { secret, 17, 42 },
                            addedAuras = source == "delta" and { recast } or nil,
                        })
                        check(w:visible(2))
                        w.game:advance(deadline + 0.25 - w.game.now)
                        w:icon(2):OnEnter()
                        check(w:visible(2))
                        check(w.tooltip.id == (id == 43 and 43 or nil))

                        w.units.party1.auras = {}
                        w.env.UnitInRange = function() return true, true end
                        w.event("UNIT_IN_RANGE_UPDATE", "party1", true)
                        check(not w:visible(2) and w.tooltip.owner == nil)
                    end)
                end
            end
        end
    end
end
assert(replacementCases == 72)

report(("Fortitude scenarios (%d checks)"):format(checks), 32 + replacementCases)
