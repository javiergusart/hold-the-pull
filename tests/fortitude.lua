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

local function aura(spell, id)
    return { spellId = spell, auraInstanceID = id }
end

local function world()
    local w = { members = {}, units = {}, icons = {}, created = 0, reads = 0, partyShown = true }
    for index, token in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
        w.members[index] = { displayedUnit = token, shown = true }
        w.units[token] = { guid = "member-" .. index, auras = {} }
    end
    local party = { memberUnitFrames = w.members, petUnitFrames = { { displayedUnit = "partypet1" } } }
    w.right, w.scale, w.anchors = 500, 1, {}
    function party.GetRight() return w.right end
    function party.GetEffectiveScale() return w.scale end
    local db = { enabled = true, fortitude = true }
    local game = client.new(db)
    local env = game.api
    local partyAPI = {
        CompactPartyFrame = party,
        PartyFrame = { OnAnyEditModeSystemAnchorChanged = function() end },
        EditModeManagerFrame = { ShouldRaidFrameUseHorizontalRaidGroups = function() return w.horizontal end },
        UIParent = { GetRight = function() return 1000 end, GetEffectiveScale = function() return 1 end },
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
            GetAuraDataByIndex = function(unit, index, filter)
                assert(filter == "HELPFUL")
                w.reads = w.reads + 1
                return w.units[unit].auras[index]
            end,
        },
    }
    for key, value in pairs(partyAPI) do env[key] = value end
    function env.CompactPartyFrame_Generate() env.CompactPartyFrame = party end
    function env.CompactRaidGroup_UpdateLayout() end
    function env.CompactUnitFrame_SetUnit(member, unit) member.displayedUnit = unit end
    function env.CompactUnitFrame_UpdateUnitEvents() end
    function env.hooksecurefunc(owner, name, hook)
        assert(not w.combat)
        if type(owner) == "string" then owner, name, hook = env, owner, name end
        local original = assert(owner[name])
        owner[name] = function(...)
            original(...)
            hook(...)
        end
    end
    function env.CreateFrame(kind, name, parent, template)
        assert(not w.combat and kind == "Frame" and not name and not template)
        assert(not w.icons[parent])
        local overlay = {}
        function overlay.SetPoint(_, point, relativeTo, relativePoint, x, y)
            assert(not w.combat and relativeTo == parent)
            w.anchors[parent] = { point, relativePoint, x, y }
        end
        function overlay.ClearAllPoints() assert(not w.combat) end
        function overlay.SetClampedToScreen(_, clamped) assert(not w.combat and clamped) end
        function overlay.SetSize(_, width, height) assert(not w.combat and width > 0 and height > 0) end
        function overlay.CreateTexture()
            assert(not w.combat)
            local icon = {}
            function icon.SetAllPoints(_, relativeTo) assert(not w.combat and relativeTo == overlay) end
            function icon.SetTexture(_, texture) assert(not w.combat and texture) end
            function icon.SetShown(_, shown) icon.shown = shown end
            function icon.Hide() icon.shown = false end
            w.icons[parent] = icon
            return icon
        end
        w.created = w.created + 1
        return overlay
    end
    w.env, w.db, w.refresh = env, db, game.addon.fortitude.refresh
    function w.event(...) game:event(...) end
    function w:visible(index)
        local member = self.members[index]
        return self.partyShown and member.shown and self.icons[member].shown
    end
    return w
end

test("3756e6a both switches control icons outside the party members' role corners", function()
    local random = generator()
    local w = world()
    w.units.party4.auras = { aura(ranks[random(#ranks)], random(1000)) }
    w.db.fortitude = false
    w.refresh()
    check(w.created == 0)
    w.db.fortitude = true
    w.refresh()
    check(w.created == 5 and w:visible(5) and not w:visible(1))
    local point, relativePoint, x, y = unpack(w.anchors[w.members[5]])
    local beside = point == "LEFT" and relativePoint == "RIGHT" and x >= 0
    local above = point:find("BOTTOM") and relativePoint:find("TOP") and y >= 0
    check(beside or above)
    for _, key in ipairs({ "enabled", "fortitude" }) do
        w.db[key] = false
        w.refresh()
        check(not w:visible(5))
        w.event("UNIT_AURA", "party4", { addedAuras = w.units.party4.auras })
        check(not w:visible(5))
        w.db[key] = true
        w.refresh()
        check(w:visible(5) and w.created == 5)
    end
end)

test("8e89d60 Fortitude placement at the screen edge", function()
    local random = generator()
    local w = world()
    w.refresh()
    local function anchored(point, relativePoint, x, y)
        for _, member in ipairs(w.members) do
            local a = w.anchors[member]
            check(a[1] == point and a[2] == relativePoint and a[3] == x and a[4] == y)
        end
    end
    anchored("LEFT", "RIGHT", 1, 0)
    w.scale = random(4) / 2
    w.right = 1000 / w.scale - 13
    w.env.PartyFrame:OnAnyEditModeSystemAnchorChanged()
    anchored("LEFT", "RIGHT", 1, 0)
    w.right = w.right + random(16) / 16
    w.env.PartyFrame:OnAnyEditModeSystemAnchorChanged()
    anchored("RIGHT", "LEFT", -1, 0)
    w.horizontal = true
    w.env.CompactRaidGroup_UpdateLayout(w.env.CompactPartyFrame)
    anchored("BOTTOMRIGHT", "TOPRIGHT", -1, 1)
    w.combat, w.horizontal = true, false
    w.env.PartyFrame:OnAnyEditModeSystemAnchorChanged()
    anchored("BOTTOMRIGHT", "TOPRIGHT", -1, 1)
    w.combat = false
    w.event("PLAYER_REGEN_ENABLED")
    anchored("RIGHT", "LEFT", -1, 0)
    check(w.created == 5)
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

test("an icon inherits visibility from its compact party member and container", function()
    local w = world()
    w.units.party3.auras = { aura(10938, 3) }
    w.refresh()
    check(w:visible(4))
    w.partyShown = false
    check(not w:visible(4))
    w.units.party3.auras = {}
    w.event("UNIT_AURA", "party3", { removedAuraInstanceIDs = { 3 } })
    w.partyShown = true
    check(not w:visible(4))
    w.members[4].shown = false
    w.event("UNIT_AURA", "party3", { addedAuras = { aura(1243, 4) } })
    check(not w:visible(4))
    w.members[4].shown = true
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

report(("Fortitude scenarios (%d checks)"):format(checks), 13)
