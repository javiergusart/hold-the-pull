local client = dofile("tests/client.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local new, expect, hold, done, secret = client.new, client.expect, client.hold, client.done, client.secret
local holdPrefix = "Hold the pull, "
local outOfMana = "Out of mana, need a drink."
local resetLabel = "Reset HoldThePull to Default Settings"
local restoreLabel = "Bring Back Hidden Markers on Frames"
local noticePrefix = "|cffFFD100HoldThePull:|r |cffFF9C85"
local pausedNotice = noticePrefix .. "Paused. Breaks you already announced can still send a final message.|r"
local ownBanner = "Hold the pull, Mira is eating/drinking."
local miraDone = "Mira is done eating/drinking, ready."
local miraInterrupted = "Mira's break was interrupted, back in the fight."
local linDone = "Lin is done eating/drinking, ready."

local setCombat = client.setCombat
local generator = dofile("tests/generator.lua")

test("the Camelot TOC keeps its interface, title, metadata, and saved variable", function()
    local toc = assert(io.open("HoldThePull/HoldThePull_Camelot.toc"))
    local body = toc:read("*a")
    toc:close()
    assert(body:match("^## Interface: 16001\n"))
    assert(body:match("\n## Title: HoldThePull\n") and body:match("\n## Notes: %S"))
    assert(body:match("\n## Version: 1%.3%.0\n") and body:match("\n## Category: Chat\n"))
    local iconTextures = {}
    for field, value in body:gmatch("\n[ \t]*##[ \t]*([^:%s]+)[ \t]*:[ \t]*([^\r\n]*)") do
        if field:lower() == "icontexture" then iconTextures[#iconTextures + 1] = value end
    end
    expect(iconTextures, "Interface\\AddOns\\HoldThePull\\Media\\icon")
    assert(body:match("\n## SavedVariables: HoldThePullDB\n") and not body:match("|c%x%x%x%x%x%x%x%x"))
    assert(not body:lower():find("addoncompartmentfunc", 1, true))
end)

test("the README lists the registered controls in order with their displayed defaults", function()
    local option = new().option
    local expected, section = {}
    for _, row in ipairs(option.rows) do
        local label = settings.rowName(row)
        if row.kind == "header" then
            if not row.group then section = label end
        else
            local setting = row.setting or (row.data and row.data.setting)
            local default = setting and setting.default
            local shown
            if row.buttonText then
                shown = "Button"
            elseif row.kind == "checkbox" then
                shown = default and "On" or "Off"
            elseif row.kind == "dropdown" then
                for _, choice in ipairs(row.choices()) do
                    if choice.id == default then shown = choice.label:gsub("^|T.-|t ", "") end
                end
            else
                shown = "`" .. default .. "`"
            end
            local group = row.group and section .. " / " .. row.group or section
            expected[#expected + 1] = group .. " | " .. label .. " | " .. assert(shown, label)
        end
    end
    local documented, inTable = {}, false
    for line in io.lines("README.md") do
        if line:match("^| Section | Option | Default |") then
            inTable = true
        elseif inTable and not line:match("^| %-%-%- |") then
            if not line:match("^|") then break end
            local group, label, value = line:match("^| ([^|]+) | %*%*(.-)%*%* | (.-) |")
            assert(group, line)
            documented[#documented + 1] = group .. " | " .. label .. " | " .. value
        end
    end
    expect(documented, unpack(expected))
end)

test("native settings are in their approved sections with their labels and defaults", function()
    local w = new()
    local approved = {
        "HoldThePull",
        { "showWhatsNew", "Show What's New", true },
        { "minimap", "Show Minimap Button", true }, { "showCompartment", "Show in Addon Compartment", true },
        { resetLabel, resetLabel },
        "Breaks",
        { "breaksEnabled", "Enable Breaks", true },
        "Works In",
        { "dungeons", "Dungeons", true }, { "raids", "Raids", true }, { "openWorld", "Open World", true },
        { "meals", "Announce When Eating or Drinking", true },
        { "message", "Break Chat Line", hold },
        { "ready", "Announce When Done", true },
        { "doneMessage", "Done Chat Line", done },
        { "announceInterrupted", "Announce When Interrupted", true },
        { "interruptedMessage", "Interrupted Chat Line", "Break interrupted, back in the fight." },
        { "announceOutOfMana", "Announce When Out of Mana", false },
        { "outOfManaMessage", "Out of Mana Chat Line", outOfMana },
        { "watchedSpell", "Mana Check Spell", "" },
        "Banners",
        { "bannersEnabled", "Enable Banners", true },
        "Works In",
        { "bannerDungeons", "Dungeons", true }, { "bannerRaids", "Raids", true },
        { "bannerOpenWorld", "Open World", true },
        "Show to me",
        { "ownHold", "Hold the pull", true }, { "ownDone", "Done", true },
        { "ownInterrupted", "Interrupted", true }, { "ownMana", "Out of mana", true },
        "Send to group",
        { "shareHold", "Hold the pull", true }, { "shareDone", "Done", true },
        { "shareInterrupted", "Interrupted", true }, { "shareMana", "Out of mana", true },
        "Show from group",
        { "groupHold", "Hold the pull", true }, { "groupDone", "Done", true },
        { "groupInterrupted", "Interrupted", true }, { "groupMana", "Out of mana", true },
        "Sound",
        { "holdSound", "Hold the pull", true }, { "doneSound", "Done", false },
        { "interruptedSound", "Interrupted", false }, { "manaSound", "Out of mana", false },
        { "Preview Banner", "Preview Banner" },
        "Thank Buffers",
        { "thankBuffers", "Enable Thank Buffers", false },
        "Works In",
        { "thankDungeons", "Dungeons", true }, { "thankRaids", "Raids", true },
        { "thankOpenWorld", "Open World", true },
        "Tank & Healer Markers",
        { "tankHealerMarks", "Enable Tank & Healer Markers", false },
        "Works In",
        { "markDungeons", "Dungeons", true }, { "markRaids", "Raids", true },
        { "markOpenWorld", "Open World", true },
        { "tankMarker", "Tank Marker", 6 }, { "healerMarker", "Healer Marker", 4 },
        { "keepMarkIcons", "Always Show Markers on Frames", false },
        { restoreLabel, "Show" },
    }
    local option, controls = w.option, {}
    expect(w.registeredCategories, "HoldThePull")
    assert(#option.rows == #approved)
    for index, expected in ipairs(approved) do
        local row = option.rows[index]
        if type(expected) == "string" then
            assert(row.kind == "header" and row.name == expected, expected)
        elseif row.buttonText then
            assert(row.name == expected[1] and row.buttonText == expected[2])
        else
            local key, label, default = unpack(expected)
            local setting = option.settings[key]
            assert(setting and setting == (row.setting or row.data.setting), key)
            assert(setting.label == label and setting.default == default and setting:GetValue() == default, key)
            controls[key] = row
        end
    end
    for key, setting in pairs(option.settings) do
        local control = controls[key] or settings.findRow(option, setting.label)
        local tooltip = control.tooltip or control.data.tooltip
        if type(tooltip) == "function" then tooltip = tooltip() end
        assert(type(tooltip) == "string" and tooltip:find("%S"), key)
        if key == "watchedSpell" then
            local entries = control.choices()
            assert(control.kind == "dropdown" and #entries == 1)
            assert(entries[1].id == "" and entries[1].label == "Any Spell")
        elseif key == "tankMarker" or key == "healerMarker" then
            local entries = control.choices()
            assert(control.kind == "dropdown" and #entries == 8, key)
            for id, entry in ipairs(entries) do
                local icon = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. id .. ":16|t "
                assert(entry.id == id and entry.label == icon .. w.api["RAID_TARGET_" .. id], key)
            end
        elseif control.kind == "header" then
            assert(setting.default == true and setting:GetValue() == true, key)
        elseif type(setting.default) == "string" then
            assert(control.template == "SettingsListElementTemplate")
        else
            assert(control.kind == "checkbox")
        end
    end
    assert(controls.showWhatsNew.tooltip:find("skips the current update", 1, true))
    assert(controls.thankBuffers.tooltip:find("thank players", 1, true))
    assert(controls.showCompartment.tooltip:lower():find("reload", 1, true))

    for _, enabled in ipairs({ false, true }) do
        w:set("bannersEnabled", enabled)
        for _, prefix in ipairs({ "own", "share", "group" }) do
            for _, kind in ipairs({ "Hold", "Done", "Interrupted", "Mana" }) do
                local child = controls[prefix .. kind]
                assert(not child.parent and child.predicate() == enabled, prefix .. kind)
            end
        end
        for _, key in ipairs({ "holdSound", "doneSound", "interruptedSound", "manaSound" }) do
            assert(controls[key].predicate() == enabled, key)
        end
    end

    controls.restoreMarks = settings.findRow(option, restoreLabel)
    for feature, keys in pairs({
        breaksEnabled = { "dungeons", "raids", "openWorld" },
        bannersEnabled = { "bannerDungeons", "bannerRaids", "bannerOpenWorld" },
        thankBuffers = { "thankDungeons", "thankRaids", "thankOpenWorld" },
        tankHealerMarks = { "markDungeons", "markRaids", "markOpenWorld", "tankMarker", "healerMarker",
            "keepMarkIcons", "restoreMarks" },
    }) do
        for _, enabled in ipairs({ false, true }) do
            w:set(feature, enabled)
            for _, key in ipairs(keys) do
                local child = controls[key]
                assert(child.parent == controls[feature] and child.predicate() == enabled, key)
            end
        end
    end
    w:set("tankMarker", 1)
    w:set("healerMarker", 8)
    local tooltip = controls.tankHealerMarks.tooltip()
    assert(tooltip:find("Star", 1, true) and tooltip:find("Skull", 1, true))
end)

test("each line and its Reset button follow Breaks and the matching announcement", function()
    local w = new()
    local function check(row, enabled)
        row:EvaluateState()
        assert(row.enabled == enabled and row.Editor.enabled == enabled and row.Reset.enabled == enabled)
        if enabled then row.Editor:SetFocus() else assert(not row.Editor.focused) end
    end
    for key, label in pairs({ meals = "Break Chat Line", ready = "Done Chat Line",
        announceInterrupted = "Interrupted Chat Line", announceOutOfMana = "Out of Mana Chat Line" }) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, label))
        w:set(key, true)
        check(row, true)
        w:set("breaksEnabled", false)
        check(row, false)
        assert(settings.findRow(w.option, "Mana Check Spell").predicate())
        w:set("breaksEnabled", true)
        check(row, true)
        w:set(key, false)
        check(row, false)
    end
end)

test("out of mana starts off with Any Spell for all nine classes", function()
    for class, available in pairs({
        Priest = true, Druid = true, Paladin = true, Shaman = true,
        Hunter = true, Mage = true, Rogue = false, Warlock = true, Warrior = false,
    }) do
        local w = new(nil, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        local db, options = w.api.HoldThePullDB, w.option.settings
        assert(db.announceOutOfMana == false and db.watchedSpell == "" and db.heal == nil, class)
        assert(options.announceOutOfMana:GetValue() == false and options.watchedSpell:GetValue() == "", class)
        local spell = settings.findRow(w.option, "Mana Check Spell")
        local line = settings.findRow(w.option, "Out of Mana Chat Line")
        local first = spell.choices()[1]
        assert(first.id == "" and first.label == "Any Spell", class)
        assert(line.parent.predicate() == available and not line.predicate(), class)
        assert(spell.predicate() == available, class)
        if available then
            w:set("announceOutOfMana", true)
            assert(spell.predicate() and line.predicate(), class)
        end
    end
end)

test("Mana Check Spell lists Highest Rank before each mana spell's learned ranks in ascending order", function()
    local w = new(nil, function(world)
        local future = world.api.Enum.SpellBookItemType.FutureSpell
        client.setSpellBook(world, {
            { spellID = 139, name = "Renew", subName = "Rank 1", cost = 30 },
            { spellID = 2052, name = "Lesser Heal", subName = "Rank 2", cost = 45 },
            { spellID = 2050, name = "Lesser Heal", subName = "Rank 1", cost = 30, lowRank = true },
            { spellID = 17, name = "Power Word: Shield", cost = 45 },
            { spellID = 2061, name = "Flash Heal", cost = 125 },
            { spellID = 2060, name = "Greater Heal", cost = 370, itemType = future },
            { spellID = 5019, name = "Shoot", cost = 0 },
            { spellID = 668, name = "Language Common", isPassive = true },
        })
    end)
    local labels, ids = {}, {}
    for index, entry in ipairs(settings.findRow(w.option, "Mana Check Spell").choices()) do
        labels[index], ids[index] = entry.label, entry.id
    end
    expect(labels, "Any Spell", "Flash Heal (Highest Rank)",
        "Lesser Heal (Highest Rank)", "Lesser Heal (Rank 1)", "Lesser Heal (Rank 2)",
        "Power Word: Shield (Highest Rank)", "Renew (Highest Rank)", "Renew (Rank 1)")
    expect(ids, "", "Flash Heal", "Lesser Heal", "2050", "2052", "Power Word: Shield", "Renew", "139")
end)

test("Mana Check Spell adds an exact rank when the spell text arrives", function()
    local w = new(nil, function(world)
        client.setSpellBook(world, { { spellID = 2050, name = "Lesser Heal", subName = "", cost = 30 } })
    end)
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    local entries = choices()
    assert(#entries == 2 and entries[2].id == "Lesser Heal" and entries[2].label == "Lesser Heal (Highest Rank)")
    client.setSpellBook(w, { { spellID = 2050, name = "Lesser Heal", subName = "Rank 1", cost = 30 } })
    w:event("SPELL_TEXT_UPDATE", 2050)
    entries = choices()
    assert(#entries == 3 and entries[3].id == "2050" and entries[3].label == "Lesser Heal (Rank 1)")
end)

test("Mana Check Spell excludes spells that cost only another resource", function()
    local w = new(nil, function(world)
        world.api.UnitClass = function() return "Druid", "DRUID" end
        client.setSpellBook(world, {
            { spellID = 1082, name = "Claw", cost = 45, powerType = 3 },
            { spellID = 5185, name = "Healing Touch", cost = 25 },
        })
    end)
    local entries = settings.findRow(w.option, "Mana Check Spell").choices()
    assert(#entries == 2 and entries[1].id == "" and entries[2].id == "Healing Touch")
end)

local function thankWorld(db, change)
    return new(db, function(w)
        w.roster.target, w.roster.focus = { "Lin", "Vale" }, { "Paz", "Other" }
        w.playerUnits.target, w.playerUnits.focus = true, true
        if change then change(w) end
    end)
end

local buffID = 0
local function buffFrom(source, fromPlayerOrPet)
    buffID = buffID + 1
    return { spellId = 1243, duration = 120, expirationTime = 120, auraInstanceID = buffID,
        isHelpful = true, sourceUnit = source, isFromPlayerOrPlayerPet = fromPlayerOrPet ~= false }
end

local function addedBuffs(w, ...)
    w:event("UNIT_AURA", "player", { isFullUpdate = false, addedAuras = { ... } })
end

test("Thank Buffers starts off and a saved opt-in handles only later aura deltas", function()
    local w = thankWorld()
    local buff = buffFrom("target")
    addedBuffs(w, buff)
    expect(w.emotes)
    w:set("thankBuffers", true)
    w:event("PLAYER_LOGOUT")

    w = thankWorld(w.api.HoldThePullDB, function(reloaded)
        reloaded.reloading, reloaded.auras = true, { buff }
    end)
    assert(w.option.settings.thankBuffers:GetValue() == true)
    w:event("PLAYER_LEAVING_WORLD")
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("UNIT_AURA", "player", { isFullUpdate = true, addedAuras = { buff } })
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { buff.auraInstanceID } })
    w:event("UNIT_AURA", "target", { addedAuras = { buff } })
    expect(w.emotes)
    addedBuffs(w, buff)
    expect(w.emotes, "THANK target")
end)

for zone, key in pairs({ none = "thankOpenWorld", party = "thankDungeons", raid = "thankRaids" }) do
    test("Thank Buffers uses its own " .. zone .. " switch and skips buffs from before it was enabled", function()
        local w = thankWorld({ thankBuffers = true, openWorld = false, dungeons = false, raids = false },
            function(world) world.zone = zone end)
        w:set(key, false)
        local buff = buffFrom("target")
        w.auras = { buff }
        addedBuffs(w, buff)
        expect(w.emotes)
        w:set(key, true)
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { buff.auraInstanceID } })
        expect(w.emotes)
        addedBuffs(w, buffFrom("focus"))
        expect(w.emotes, "THANK focus")
    end)
end

test("Thank Buffers ignores harmful, self, pet, NPC, missing, and secret sources", function()
    local unreadable = setmetatable({}, { __index = function() error("read a secret field") end })
    local w = thankWorld({ thankBuffers = true }, function(world)
        world.roster.pet, world.roster.npc = { "Ownpet" }, { "Villager" }
        world.api.issecretvalue = function(value) return value == secret or value == unreadable end
    end)
    local buff = buffFrom("target")
    w:event("UNIT_AURA", "player", unreadable)
    w:event("UNIT_AURA", secret, { addedAuras = { buff } })
    w:event("UNIT_AURA", "player", { isFullUpdate = secret, addedAuras = { buff } })
    w:event("UNIT_AURA", "player", { addedAuras = secret })
    addedBuffs(w, unreadable, buffFrom("player"), buffFrom("pet"),
        buffFrom("npc", false), buffFrom(nil), buffFrom(""), buffFrom(secret),
        { sourceUnit = "target", isHelpful = false }, { sourceUnit = "target", isHelpful = secret })
    expect(w.emotes)
    addedBuffs(w, buff)
    expect(w.emotes, "THANK target")
end)

test("Thank Buffers requires a full name before thanking a live caster", function()
    local w = thankWorld({ thankBuffers = true })
    for _, fields in ipairs({ {}, { "" }, { w.api.UNKNOWNOBJECT }, { secret }, { "Lin", secret } }) do
        w.roster.target = fields
        addedBuffs(w, buffFrom("target"))
    end
    expect(w.emotes)
    w.roster.target = { "Unknown", "Vale" }
    addedBuffs(w, buffFrom("target"))
    expect(w.emotes, "THANK target")

    w:advance(2)
    w.api.UNKNOWNOBJECT = nil
    addedBuffs(w, buffFrom("focus"))
    expect(w.emotes, "THANK target", "THANK focus")
end)

do
    local function timedBuff(w, source, id, duration)
        local aura = buffFrom(source)
        aura.spellId, aura.name, aura.auraInstanceID = 1243, "Power Word: Fortitude", id
        aura.duration = duration or 120
        aura.expirationTime = aura.duration == 0 and 0 or w.now + aura.duration
        aura.expires = aura.expirationTime
        return aura
    end

    local function receive(w, ...)
        w.auras = { ... }
        addedBuffs(w, ...)
    end

    test("Thank Buffers skips short and untimed buffs and accepts exactly 30 seconds", function()
        local w = thankWorld({ thankBuffers = true })
        receive(w, timedBuff(w, "target", 1, 29), timedBuff(w, "focus", 2, 0))
        w:advance(2)
        expect(w.emotes)
        receive(w, timedBuff(w, "target", 3, 30))
        w:advance(1)
        expect(w.emotes, "THANK target")
    end)

    test("Thank Buffers distinguishes unchanged updates from refreshes and new instances", function()
        local w = thankWorld({ thankBuffers = true })
        receive(w, timedBuff(w, "target", 1, 900))
        w:advance(301)
        assert(#w.emotes == 1)
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 1 } })
        w:advance(1)
        assert(#w.emotes == 1)
        w.auras = { timedBuff(w, "target", 1, 900) }
        w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 1 } })
        w:advance(301)
        assert(#w.emotes == 2)
        receive(w, timedBuff(w, "target", 2, 900))
        w:advance(1)
        assert(#w.emotes == 3)
    end)

    local function liftRestrictions(w)
        w.aurasSecret = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
    end

    local function leaveCombat(w)
        setCombat(w, false)
    end

    for _, order in ipairs({
        { "combat ends first", leaveCombat, liftRestrictions },
        { "restrictions end first", liftRestrictions, leaveCombat },
    }) do
        test("Thank Buffers recovers only new hidden buffs when " .. order[1], function()
            local w = thankWorld({ thankBuffers = true }, function(world)
                world.auras = { timedBuff(world, "target", 1) }
            end)
            w:nextFrame()
            setCombat(w, true)
            w.aurasSecret = true
            w.auras = { w.auras[1], timedBuff(w, "focus", 2) }
            w:event("UNIT_AURA", "player")
            w:advance(35)
            order[2](w)
            w:advance(1)
            expect(w.emotes)
            order[3](w)
            w:advance(5)
            expect(w.emotes, "THANK focus")
        end)
    end

    test("Thank Buffers retries after encounter restrictions while an instance stays secret", function()
        local w = thankWorld({ thankBuffers = true })
        local api = w.api.C_UnitAuras
        local byIndex, byID = api.GetAuraDataByIndex, api.GetAuraDataByAuraInstanceID
        local restrictedRead = false
        api.GetAuraDataByIndex = function(...)
            if w.aurasSecret then restrictedRead = true end
            return byIndex(...)
        end
        api.GetAuraDataByAuraInstanceID = function(unit, id)
            if w.aurasSecret or w.secretInstances[id] then restrictedRead = true end
            return byID(unit, id)
        end
        w.aurasSecret = true
        w.auras = { timedBuff(w, "target", 1) }
        w:event("UNIT_AURA", "player", {})
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:advance(2)
        w.aurasSecret, w.secretInstances[1] = false, true
        w:advance(2)
        assert(not restrictedRead)
        expect(w.emotes)
        w.secretInstances[1] = nil
        w:advance(1)
        expect(w.emotes, "THANK target")
    end)

    for _, stop in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
        test("Thank Buffers waits for an idle player and resumes on " .. stop, function()
            local w = thankWorld({ thankBuffers = true })
            if stop == "UNIT_SPELLCAST_STOP" then w.casting = "Heal" else w.channeling = "Mind Flay" end
            receive(w, timedBuff(w, "target", 1))
            expect(w.emotes)
            w:event(stop, "party1")
            w:advance(2)
            expect(w.emotes)
            w.casting, w.channeling = nil, nil
            w:event(stop, "player")
            w:advance(1)
            expect(w.emotes, "THANK target")
        end)
    end

    test("Thank Buffers waits for both stops and avoids a reassigned target", function()
        local w = thankWorld({ thankBuffers = true })
        w.casting = "Heal"
        receive(w, timedBuff(w, "target", 1))
        w.casting, w.channeling = nil, "Channel"
        w:event("UNIT_SPELLCAST_STOP", "player")
        expect(w.emotes)
        w.roster.target = { "Lin", "East" }
        w.channeling = nil
        w:event("UNIT_SPELLCAST_CHANNEL_STOP", "player")
        expect(w.emotes, "THANK Lin Vale")
    end)

    test("Thank Buffers reconciles missing and empty updates without duplicate thanks", function()
        local w = thankWorld({ thankBuffers = true })
        w.auras = { timedBuff(w, "target", 1, 900) }
        w:event("UNIT_AURA", "player")
        expect(w.emotes, "THANK target")
        w:advance(301)
        w.auras[2] = timedBuff(w, "focus", 2)
        w:event("UNIT_AURA", "player", {})
        w:advance(1)
        expect(w.emotes, "THANK target", "THANK focus")
    end)

    test("Thank Buffers spaces attempts for simultaneous casters by one second", function()
        local w = thankWorld({ thankBuffers = true })
        local times, perform = {}, w.api.C_ChatInfo.PerformEmote
        w.api.C_ChatInfo.PerformEmote = function(...)
            times[#times + 1] = w.now
            return perform(...)
        end
        receive(w, timedBuff(w, "target", 1), timedBuff(w, "focus", 2))
        w:advance(2)
        assert(#times == 2 and times[2] - times[1] >= 1)
        table.sort(w.emotes)
        expect(w.emotes, "THANK Lin Vale", "THANK Paz Other")
    end)

    test("Thank Buffers starts the five-minute cooldown even when PerformEmote returns false", function()
        local w = thankWorld({ thankBuffers = true })
        w.emoteResult = false
        receive(w, timedBuff(w, "target", 1))
        assert(#w.emotes == 1)
        w:advance(299)
        receive(w, timedBuff(w, "target", 2))
        assert(#w.emotes == 1)
        w:advance(1)
        receive(w, timedBuff(w, "target", 3))
        assert(#w.emotes == 2)
    end)

    test("Thank Buffers starts the player cooldown only after a successful emote", function()
        local w = thankWorld({ thankBuffers = true })
        w.emoteError = true
        receive(w, timedBuff(w, "target", 1))
        w:advance(0.5)
        assert(#w.emotes == 1)
        w.emoteError = false
        receive(w, timedBuff(w, "target", 2))
        w:advance(0.49)
        assert(#w.emotes == 1)
        w:advance(0.51)
        assert(#w.emotes == 2)
        w:advance(299)
        receive(w, timedBuff(w, "target", 3))
        assert(#w.emotes == 2)
        w:advance(2)
        receive(w, timedBuff(w, "target", 4))
        w:advance(1)
        assert(#w.emotes == 3)
    end)

    test("Thank Buffers uses the caster name for GUIDs inside and outside the party", function()
        local w = thankWorld({ thankBuffers = true })
        local api = w.api
        w.playerUnits.party2 = true
        api.C_UnitAuras.GetAuraCasterGUID = function(_, id)
            return id == 1 and api.UnitGUID("party2") or "Player-1-00000004"
        end
        api.C_PlayerInfo.GUIDIsPlayer = function() return true end
        api.GetPlayerInfoByGUID = function(guid)
            local name = guid == api.UnitGUID("party2") and "Paz Other" or "Tao East"
            return "Priest", "PRIEST", "Human", "Human", 2, name, "MoonGuard"
        end
        receive(w, timedBuff(w, nil, 1))
        w:advance(2)
        expect(w.emotes, "THANK Paz Other")
        receive(w, timedBuff(w, nil, 2))
        w:advance(1)
        expect(w.emotes, "THANK Paz Other", "THANK Tao East")
    end)

    test("Thank Buffers remembers a still-active buff received over 30 seconds before combat ends", function()
        local w = thankWorld({ thankBuffers = true })
        setCombat(w, true)
        receive(w, timedBuff(w, "target", 1))
        w:advance(45)
        expect(w.emotes)
        setCombat(w, false)
        w:advance(5)
        expect(w.emotes, "THANK target")
    end)

    test("Thank Buffers keeps the checked option and saved caster cooldown from 1.2.1", function()
        local w = thankWorld({ lastSeenVersion = "1.2.1", thankBuffers = true, partyChat = false,
            thankBufferServerCooldowns = { ["lin vale"] = 999900 } })
        assert(w.option.settings.thankBuffers:GetValue() == true)
        assert(w.api.HoldThePullDB.partyChat == false)
        receive(w, timedBuff(w, "target", 1))
        w:advance(199)
        expect(w.emotes)
        w:advance(2)
        receive(w, timedBuff(w, "target", 2))
        w:advance(1)
        expect(w.emotes, "THANK target")
    end)
end

test("editor applies a custom Hold, saves an open draft on logout, and Reset restores the default", function()
    local w = new(nil, function(world)
        client.setSpellBook(world, { { spellID = 2061, name = "Flash Heal", cost = 125 } })
    end)
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    assert(row.Reset.text == "Reset" and row.Editor.maxBytes == 255)
    assert(row.Editor:GetText() == "eating/drinking.")
    row.Editor:SetFocus()
    local suffix = string.rep("Wait for mana. ", 16)
    row.Editor:TypeText(suffix)
    local tooltip
    w.api.Settings.InitTooltip = function(_, body) tooltip = body end
    row.tooltipFunc()
    local fullLine = holdPrefix .. suffix
    assert(tooltip:sub(-#fullLine) == fullLine and #fullLine == 255)
    row.Editor:TypeText("|cffffffffWait for mana.|r")
    row.Editor:ClearFocus()
    assert(w.api.HoldThePullDB.message == holdPrefix .. "Wait for mana.", "blur did not save the cleaned draft")
    assert(row.Editor:GetText() == "Wait for mana.")
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. holdPrefix .. "Wait for mana.", "PARTY " .. done)

    row.Editor:SetFocus()
    row.Editor:TypeText("Wait for the healer.")
    w:set("announceOutOfMana", true)
    w:set("watchedSpell", "Flash Heal")
    w:set("meals", false)
    w:event("PLAYER_LOGOUT")

    w = new(w.api.HoldThePullDB, function(clientWorld) clientWorld.reloading = true end)
    row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    assert(row.Editor:GetText() == "Wait for the healer.")
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal" and not w.option.settings.meals:GetValue())
    w.option.settings.meals:SetValueToDefault()
    assert(w.option.settings.meals:GetValue())
    row.Reset:Click()
    assert(w.api.HoldThePullDB.message == hold, "Reset click did not save the default message")
    assert(row.Editor:GetText() == "eating/drinking.")
    w.option.settings.watchedSpell:SetValueToDefault()
    assert(w.option.settings.watchedSpell:GetValue() == "")
end)

-- Settings captured on PLAYER_LOGOUT after editing Settings and dragging the minimap button in v1.0.0 (a8832e6).
local v100Save = {
    drinks = true,
    dungeons = false,
    enabled = true,
    foods = false,
    heal = 2061,
    message = "Give the healer a moment for mana.",
    minimap = {
        hide = true,
        minimapPos = 90,
    },
    needMana = true,
    onlyGrouped = false,
    openWorld = true,
    partyChat = true,
    raidChat = false,
    raidWarning = true,
    raids = false,
    ready = true,
    sendBanner = false,
    showBanners = false,
    showCompartment = false,
    sound = false,
    thankBuffers = true,
}

local function expectUpgradedSettings(w, showMinimap, showCompartment)
    local db, options = w.api.HoldThePullDB, w.option.settings
    for key, value in pairs(v100Save) do
        if key == "heal" then
            assert(db.heal == value and options.watchedSpell:GetValue() == tostring(value))
        elseif key == "enabled" or key == "raidChat" then
            assert(db[key] == value and not options[key])
        elseif key == "partyChat" then
            assert(db.partyChat ~= false and not options.partyChat)
        elseif key == "raidWarning" then
            assert(options.raidWarning == nil)
        elseif key == "sound" then
            assert(db.sound == nil and options.holdSound:GetValue() == value)
        elseif key == "drinks" or key == "foods" then
            assert(db[key] == nil and options.meals:GetValue() == true, key)
        elseif key ~= "minimap" and key ~= "showCompartment" and key ~= "onlyGrouped" and key ~= "needMana" then
            assert(options[key]:GetValue() == (key == "message" and holdPrefix .. value or value), key)
        end
    end
    assert(db.onlyGrouped == nil and options.onlyGrouped == nil)
    assert(db.needMana == nil and options.needMana == nil and options.announceOutOfMana:GetValue() == false)
    for _, row in ipairs(w.option.rows) do
        assert(settings.rowName(row) ~= "Only When Grouped")
    end
    assert(options.minimap:GetValue() == showMinimap)
    assert(options.showCompartment:GetValue() == showCompartment)
    assert(db.minimap.minimapPos == v100Save.minimap.minimapPos)
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(icon:IsShown() == showMinimap)
    local compartment = w.api.AddonCompartmentFrame
    assert(compartment:IsShown() == showCompartment)
    if showCompartment then
        assert(#compartment.registeredAddons == 1 and compartment.registeredAddons[1].text == "HoldThePull")
    else
        assert(#compartment.registeredAddons == 0)
    end
end

local function expectUpgradeChatEditors(w, doneText, interruptedText)
    w.api.SlashCmdList.HTP("")
    expect(w.openedCategories, w.option.id)
    for label, text in pairs({
        ["Break Chat Line"] = v100Save.message,
        ["Done Chat Line"] = doneText,
        ["Interrupted Chat Line"] = interruptedText,
        ["Out of Mana Chat Line"] = outOfMana,
    }) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, label))
        assert(row.Editor:GetText() == text, label)
    end
end

local function reloadUpgrade(w)
    w:event("PLAYER_LOGOUT")
    return new(client.copySave(w.api.HoldThePullDB), function(world)
        world.reloading = true
    end)
end

test("bottom Reset restores the page and discarded edits stay gone after reload", function()
    local w = new({ enabled = false, bannersEnabled = false, partyChat = false, raidChat = false,
        dungeons = false, bannerOpenWorld = false, announceOutOfMana = true, manaRaids = false, heal = 2061,
        message = "Wait.", doneMessage = "Ready.", interruptedMessage = "Fight.", outOfManaMessage = "Mana.",
        thankBuffers = true, thankOpenWorld = false, tankHealerMarks = true, tankMarker = 8, healerMarker = 1,
        markRaids = false, keepMarkIcons = true, minimap = { hide = true, minimapPos = 90 } })
    local reset = settings.findRow(w.option, resetLabel).buttonClick
    setCombat(w, true)
    reset()
    assert(not w.api.HoldThePullDB.enabled and w.option.settings.tankMarker:GetValue() == 8)
    setCombat(w, false)
    local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line")).Editor
    editor:SetFocus()
    editor:TypeText("Unsaved draft.")
    reset()
    assert(editor:GetText() == "eating/drinking.")
    editor:ClearFocus()
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
    for load = 1, 2 do
        local db = w.api.HoldThePullDB
        assert(db.enabled and db.partyChat ~= false and db.raidChat ~= false and db.manaRaids ~= false)
        assert(db.minimap.minimapPos == 90 and db.heal == nil)
        for key, option in pairs(w.option.settings) do
            assert(option:GetValue() == option.default, key)
        end
        if load == 1 then w = reloadUpgrade(w) end
    end
end)

test("bottom Reset skips a meal already in progress and announces the next one", function()
    local w = new({ enabled = false })
    w:buffs(w:drink())
    settings.findRow(w.option, resetLabel).buttonClick()
    w:power(75)
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
    w:buffs(w:food())
    expect(w.chat, "PARTY " .. hold)
    expect(w.warnings, ownBanner)
end)

test("upgrading clears both retired time settings", function()
    for _, enabled in ipairs({ false, true }) do
        local db = new({ chatTime = enabled, bannerCountdown = enabled }).api.HoldThePullDB
        assert(db.chatTime == nil and db.bannerCountdown == nil)
    end
end)

test("upgrading combines eating and drinking announcements once", function()
    for _, case in ipairs({ { true, true, true }, { true, false, true }, { false, true, true },
        { false, false, false } }) do
        local drinks, foods, enabled = unpack(case)
        local w = new({ drinks = drinks, foods = foods })
        local db = w.api.HoldThePullDB
        assert(db.drinks == nil and db.foods == nil and w.option.settings.meals:GetValue() == enabled)
        w:set("meals", not enabled)
        assert(reloadUpgrade(w).option.settings.meals:GetValue() == (not enabled))
    end
end)

test("v1.2.2 with eating off and a zero mana threshold keeps meal announcements off", function()
    local w = new({ lastSeenVersion = "1.2.2", drinks = true, foods = false, manaPercent = 0 })
    assert(w.api.HoldThePullDB.manaPercent == nil and w.option.settings.meals:GetValue() == false)
    w:buffs(w:drink())
    expect(w.chat)
end)

test("upgrading copies shared zones and the raid marker preference only once", function()
    for _, raidMarks in ipairs({ true, false }) do
        local w = new({ dungeons = false, raids = true, openWorld = false, showMarksInRaids = raidMarks,
            thankRaids = false, tankHealerMarks = true, keepMarkIcons = true, tankMarker = 1, healerMarker = 8 })
        local db = w.api.HoldThePullDB
        assert(not db.bannerDungeons and db.bannerRaids and not db.bannerOpenWorld)
        assert(db.markRaids == raidMarks and db.markDungeons and db.markOpenWorld)
        w:set("dungeons", true)
        w:set("bannerRaids", false)
        w:set("bannerOpenWorld", true)
        w:set("markRaids", not raidMarks)
        db = reloadUpgrade(w).api.HoldThePullDB
        assert(db.dungeons and db.raids and not db.openWorld)
        assert(not db.bannerDungeons and not db.bannerRaids and db.bannerOpenWorld)
        assert(db.markRaids == (not raidMarks) and db.tankHealerMarks and db.keepMarkIcons)
        assert(db.tankMarker == 1 and db.healerMarker == 8 and not db.thankRaids)
    end
end)

test("old channel exclusions survive reload until the player changes Breaks", function()
    for _, key in ipairs({ "openWorld", "breaksEnabled" }) do
        local w = reloadUpgrade(new({ partyChat = false, raidChat = false }))
        w:set("bannerOpenWorld", false)
        w:buffs(w:drink())
        w:buffs()
        expect(w.chat)
        w:set(key, false)
        w:set(key, true)
        w:buffs(w:drink(2))
        expect(w.chat, "PARTY " .. hold)
        assert(w.api.HoldThePullDB.raidChat ~= false)
    end
end)

test("upgrading clears the retired Fortitude setting on load and reload", function()
    for _, fortitude in ipairs({ false, true }) do
        for _, thankBuffers in ipairs({ false, true }) do
            local w = new({ fortitude = fortitude, thankBuffers = thankBuffers })
            for load = 1, 2 do
                assert(w.api.HoldThePullDB.fortitude == nil)
                assert(w.option.settings.thankBuffers:GetValue() == thankBuffers)
                if load == 1 then w = reloadUpgrade(w) end
            end
        end
    end
end)

test("out of mana trims legacy spell names and keeps an empty selection on reload", function()
    for heal, expected in pairs({ [""] = "", ["  Flash Heal  "] = "Flash Heal" }) do
        local w = new({ needMana = true, heal = heal })
        assert(w.api.HoldThePullDB.heal == nil and w.api.HoldThePullDB.watchedSpell == expected)
        assert(w.option.settings.announceOutOfMana:GetValue() == false)
        assert(reloadUpgrade(w).option.settings.watchedSpell:GetValue() == expected)
    end
end)

test("out of mana keeps a legacy spell ID until its lower rank appears in the book", function()
    for _, heal in ipairs({ 2050, "2050" }) do
        local w = new({ lastSeenVersion = "1.2.2", heal = heal }, function(world)
            client.setSpellBook(world, { { spellID = 139, name = "Renew", cost = 30 } })
        end)
        assert(w.api.HoldThePullDB.announceOutOfMana == false)
        local choice = settings.findRow(w.option, "Mana Check Spell").choices()[2]
        assert(choice.id == w.option.settings.watchedSpell:GetValue() and choice.label == "Previous spell unavailable")
        w = reloadUpgrade(w)
        local db = w.api.HoldThePullDB
        assert(tonumber(db.heal) == 2050 and db.watchedSpell == "")
        client.setSpellBook(w, {
            { spellID = 2050, name = "Lesser Heal", cost = 30, lowRank = true },
            { spellID = 2052, name = "Lesser Heal", cost = 45 },
        })
        w:event("SPELLS_CHANGED")
        assert(db.heal == nil and db.watchedSpell == "Lesser Heal")
        assert(w.option.settings.watchedSpell:GetValue() == "Lesser Heal")
        assert(reloadUpgrade(w).option.settings.watchedSpell:GetValue() == "Lesser Heal")
    end
end)

test("out of mana preserves either saved preference when upgrading a known spell", function()
    for _, enabled in ipairs({ false, true }) do
        local w = new({ lastSeenVersion = "1.2.2", announceOutOfMana = enabled, heal = 2054 }, function(world)
            client.setSpellBook(world, { { spellID = 2054, name = "Heal", cost = 155 } })
        end)
        local db = w.api.HoldThePullDB
        assert(db.announceOutOfMana == enabled and db.watchedSpell == "Heal" and db.heal == nil)
        local options = reloadUpgrade(w).option.settings
        assert(options.announceOutOfMana:GetValue() == enabled and options.watchedSpell:GetValue() == "Heal")
    end
end)

test("v1.0.0 upgrade preserves Settings and gives new controls their defaults on repeat load", function()
    local w = new(client.copySave(v100Save), function(world)
        world.group = nil
    end)
    local function checkSettings(world)
        expectUpgradedSettings(world, false, false)
        expectUpgradeChatEditors(world, done, "Break interrupted, back in the fight.")
        assert(settings.findRow(world.option, "Show What's New").kind == "checkbox")
        assert(world.option.settings.showWhatsNew:GetValue() == true)
    end

    checkSettings(w)
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat)
    expect(w.printed)

    w = reloadUpgrade(w)
    checkSettings(w)
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. holdPrefix .. v100Save.message, "PARTY " .. done)
end)

test("v1.0.0 upgrade keeps edited controls and chat lines across reload", function()
    local w = new(client.copySave(v100Save))
    local doneText, interruptedText = "Ready for the next pull.", "Back in combat."
    for label, text in pairs({ ["Done Chat Line"] = doneText, ["Interrupted Chat Line"] = interruptedText }) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, label))
        row.Editor:SetFocus()
        row.Editor:TypeText(text)
        row.Editor:ClearFocus()
    end
    w:set("showWhatsNew", false)
    w:set("minimap", true)

    w = reloadUpgrade(w)
    expectUpgradedSettings(w, true, false)
    w:set("minimap", false)
    w:set("showCompartment", true)

    w = reloadUpgrade(w)
    expectUpgradedSettings(w, false, true)
    expectUpgradeChatEditors(w, doneText, interruptedText)
    assert(w.option.settings.showWhatsNew:GetValue() == false)

    w:buffs(w:drink(1, 30))
    w:nextFrame()
    w:buffs()
    w:advance(6)
    w:buffs(w:drink(2, 30))
    w:nextFrame()
    setCombat(w, true)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    expect(w.chat, "PARTY " .. holdPrefix .. v100Save.message, "PARTY " .. doneText,
        "PARTY " .. holdPrefix .. v100Save.message, "PARTY " .. interruptedText)
end)

test("v1.1.0 break messages keep the full saved suffix and fit the outgoing chat limit", function()
    local nearLimit = string.rep("a", 238)
    local cases = {
        { "Hold the pull, eating/drinking (food/mana break).", "eating/drinking." },
        { "Hold the pull. HOLD THE PULL. Quick drink.", "Quick drink.", nil, "Hold the pull. Quick drink." },
        { "Hold the pull. Hold the pull.", "", nil, "HOLD THE PULL. " },
        { "Hold the pull Quick drink.", "Quick drink." },
        { "Hold the pull lever until I get back.", "lever until I get back." },
        { "Hold the pull. Hold the pull timer until I refill.", "timer until I refill." },
        { "Hold the pull.", "" },
        { "Hold the pulley.", "Hold the pulley." },
        { "Eating/drinking (food/mana break).", "Eating/drinking (food/mana break)." },
        { "Hold the pull." .. nearLimit .. "é", nearLimit .. "é" },
        { nearLimit .. "é!", nearLimit .. "é!", nearLimit .. "é" },
        { nearLimit .. "xé", nearLimit .. "xé", nearLimit .. "x" },
        { string.rep("x", 255), string.rep("x", 255), string.rep("x", 240) },
    }
    for _, opening in ipairs({ "Hold the pull", "HOLD THE PULL", "hold the pull", "HoLd ThE PuLl" }) do
        for _, separator in ipairs({ ".", ", ", "!", ": ", "\t" }) do
            for _, suffix in ipairs({ "Quick drink.", "food first!", "Wait.", "Élune waits  15s." }) do
                cases[#cases + 1] = { opening .. separator .. suffix, suffix }
            end
        end
    end
    for _, case in ipairs(cases) do
        local w = new({ message = case[1] })
        local expected = case[2] == "" and "Hold the pull." or holdPrefix .. case[2]
        local sent = case[3] and holdPrefix .. case[3] or expected
        assert(w.api.HoldThePullDB.message == expected, case[1])
        for _ = 1, 2 do
            local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
            assert(row.Editor:GetText() == case[2], case[1])
            row.Editor:SetFocus()
            row.Editor:TypeText(case[4] or case[2])
            local tooltip
            w.api.Settings.InitTooltip = function(_, body) tooltip = body end
            row.tooltipFunc()
            assert(tooltip:match("\n\n(.*)$") == sent, case[1])
            row.Editor:ClearFocus()
            w:buffs(w:drink())
            w:nextFrame()
            w:buffs()
            expect(w.chat, "PARTY " .. sent, "PARTY " .. done)
            w = reloadUpgrade(w)
            assert(w.api.HoldThePullDB.message == expected, case[1])
        end
    end
end)

local function expectLegacyHold(w, suffix, ready)
    local db = w.api.HoldThePullDB
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local expected = holdPrefix .. suffix
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect({ db.message, row.Editor:GetText(), w.chat[1] }, expected, suffix, "PARTY " .. expected)
    assert(db.ready == ready and db.announceInterrupted == ready)
    assert(db.doneMessage == "Ready  NOW!" and db.interruptedMessage == "Back in the fight.")
    assert(db.sendBanner == false)
    if ready then expect(w.chat, "PARTY " .. expected, "PARTY Ready  NOW!")
    else expect(w.chat, "PARTY " .. expected) end
end

local function newWithHoldMessage(message, ready, announceInterrupted)
    return new({ message = message, ready = ready, sendBanner = false,
        doneMessage = "Ready  NOW!", interruptedMessage = "Back in the fight.",
        announceInterrupted = announceInterrupted })
end

for _, separator in ipairs({ { "joined", "" }, { "em dash", "—" } }) do
    test("v1.1.0 legacy Hold upgrade with " .. separator[1] .. " opening", function()
        local draw = generator()
        local openings = { "Hold the pull", "HOLD THE PULL", "hold the pull", "HoLd ThE PuLl" }
        local starts = { "Quick drink", "Wait", "Heal", "Ready" }
        for _, ready in ipairs({ false, true }) do
            local w = newWithHoldMessage("Hold the pull" .. separator[2] .. "Quick drink.", ready)
            expectLegacyHold(w, "Quick drink.", ready)
            expectLegacyHold(reloadUpgrade(w), "Quick drink.", ready)

            for _, opening in ipairs(openings) do
                for i = 1, 4 do
                    local join, start = separator[2], starts[draw(#starts)]
                    if join ~= "" and draw(2) == 1 then join, start = " — ", "Élune waits" end
                    local suffix = ("%s,  %d?! Élune—NOW."):format(start, draw(999))
                    local initial = i % 2 == 0 and "Hold the pull. " or ""
                    w = newWithHoldMessage(initial .. opening .. join .. suffix, ready)
                    expectLegacyHold(w, suffix, ready)
                    expectLegacyHold(reloadUpgrade(w), suffix, ready)
                end
            end
        end
    end)
end

test("v1.1.0 legacy Hold upgrade strips nested openings before joined acronyms", function()
    for _, ready in ipairs({ false, true }) do
        local w = newWithHoldMessage("Hold the pull. Hold the pull—Hold the pullAFK,  back Soon!", ready)
        expectLegacyHold(w, "AFK,  back Soon!", ready)
        expectLegacyHold(reloadUpgrade(w), "AFK,  back Soon!", ready)
        for _, case in ipairs({
            { "HOLD THE PULLAFK, back soon.", "AFK, back soon." },
            { "Hold the pullÉlune waits.", "Élune waits." },
            { "Hold the pull. Hold the pull Quick drink.", "Quick drink." },
            { "Hold the pull. Hold the pull. Quick drink.", "Quick drink." },
            { "Hold the pull . Hold the pull. Quick drink.", "Quick drink." },
            { "Hold the pullŁukasz waits.", "Łukasz waits." },
            { "Hold the pull. Hold the pull Élune waits.", "Élune waits." },
            { "Hold the pull. Hold the pull quick drink.", "quick drink." },
            { "Hold the pull - Hold the pull. Quick drink.", "Quick drink." },
            { "HOLD THE PULLHOLD THE PULL. Quick drink.", "Quick drink." },
            { "Hold the pull. Hold the pull：Hold the pull. Quick drink.", "Quick drink." },
        }) do
            w = newWithHoldMessage(case[1], ready)
            expectLegacyHold(w, case[2], ready)
            expectLegacyHold(reloadUpgrade(w), case[2], ready)
        end
    end
end)

test("v1.1.0 legacy Hold upgrade preserves punctuation and numbers in the suffix", function()
    local draw = generator()
    for _, ready in ipairs({ false, true }) do
        local seconds = tostring(draw(99))
        for _, case in ipairs({
            { "(quick drink)", "(quick drink)" },
            { ": (Hold the pull) is the call.", "(Hold the pull) is the call." },
            { ': "Hold the pull" is the call.', '"Hold the pull" is the call.' },
            { ": [Hold the pull] is the call.", "[Hold the pull] is the call." },
            { "-—Quick drink.", "Quick drink." },
            { "- Quick drink.", "Quick drink." },
            { "-：Quick drink.", "Quick drink." },
            { "- AFK,  back soon.", "AFK,  back soon." },
            { "–quick drink.", "quick drink." },
            { "…Quick drink.", "Quick drink." },
            { " Quick drink.", "Quick drink." }, -- nonbreaking space
            { " — Quick drink.", "Quick drink." }, -- narrow and ordinary nonbreaking spaces
            { "[Wait  " .. seconds .. "s]", "[Wait  " .. seconds .. "s]" },
            { seconds .. "s,  back Soon!", seconds .. "s,  back Soon!" },
            { "-" .. seconds .. "s", "-" .. seconds .. "s" },
        }) do
            local w = newWithHoldMessage("Hold the pull" .. case[1], ready)
            expectLegacyHold(w, case[2], ready)
            expectLegacyHold(reloadUpgrade(w), case[2], ready)
        end
    end
end)

test("v1.1.0 separator pairs normalize once and preserve unrelated text", function()
    local separators = { ".", ",", ": ", " — ", "–", "…", " ", " ", " ", "　", " ", " - ", " - ", "：", "。" }
    local w = new()
    for _, left in ipairs(separators) do
        for _, right in ipairs(separators) do
            for _, suffix in ipairs({ "Łukasz waits.", "Élune!", "休憩", "Quick  drink.", "quick drink." }) do
                local pair = left .. right
                for _, case in ipairs({
                    { "HOLD THE PULL" .. pair .. "hold the pull" .. pair .. suffix, suffix },
                    { suffix .. pair .. "Hold the pull.", suffix .. pair .. "Hold the pull." },
                }) do
                    local db = { message = case[1] }
                    w.api.HoldThePullDB = db
                    for _ = 1, 2 do
                        w.addon.settings.load()
                        assert(db.message == holdPrefix .. case[2], case[1])
                    end
                end
            end
        end
    end
end)

test("v1.1.0 legacy Hold upgrade and current reload preserve deliberate suffixes", function()
    local draw = generator()
    for _, ready in ipairs({ false, true }) do
        local padded = ("  Quick drink %d!  "):format(draw(999))
        local saved = newWithHoldMessage(padded, ready)
        expectLegacyHold(saved, padded, ready)
        local untouched = settings.createMessageRow(saved.api, settings.findRow(saved.option, "Break Chat Line")).Editor
        untouched:SetFocus()
        assert(saved.addon.readPendingMessage("message") == holdPrefix .. padded)
        untouched:ClearFocus()
        expectLegacyHold(reloadUpgrade(saved), padded, ready)
        for _, case in ipairs({
            { suffix = "Hold the pulley." }, { suffix = "HOLD THE PULLEY." },
            { suffix = "Hold the pullout line." }, { suffix = "Hold the pullquick drink." },
            { suffix = "Hold the pull-up bar." }, { suffix = "Hold the pull's handle." },
            { suffix = "HOLD THE PULL-UP BAR." }, { suffix = "HOLD THE PULL-DOWN MENU." },
            { suffix = "Hold the Pull-Up Bar." }, { suffix = "Hold the Pull-Down Menu." },
            { suffix = "Hold the pull-Quick drink." },
            { suffix = "Hold the Pull-Hold the pulley." },
            { suffix = "Hold the pull’s handle." }, { suffix = "Hold the pull‑up bar." },
            { suffix = "Hold the pullʼs handle." }, { suffix = "Hold the pull＇s handle." },
            { suffix = "Hold the pull‘s handle." },
            { suffix = "Hold the pull_up position." },
            { suffix = ("Quick drink %d?!  HOLD THE PULL."):format(draw(999)) },
            { suffix = "Hold the pullQuick drink.", alreadyPrefixed = true },
            { suffix = "Hold the pull—Quick drink.", alreadyPrefixed = true },
            { suffix = "Hold the pull(quick drink)", alreadyPrefixed = true },
            { suffix = "Hold the pull timer until I refill.", alreadyPrefixed = true },
        }) do
            local text = case.suffix
            local w
            if case.alreadyPrefixed then
                w = newWithHoldMessage(holdPrefix .. text, ready, ready)
            else
                w = newWithHoldMessage(text, ready)
            end
            expectLegacyHold(w, text, ready)
            w = reloadUpgrade(w)
            expectLegacyHold(w, text, ready)
            expectLegacyHold(reloadUpgrade(w), text, ready)

            w = newWithHoldMessage("Wait here.", ready)
            local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line")).Editor
            editor:SetFocus()
            editor:TypeText(text)
            editor:ClearFocus()
            expectLegacyHold(w, text, ready)
            expectLegacyHold(reloadUpgrade(w), text, ready)
        end
    end
end)

test("v1.1.0 upgrade gives Interrupted the saved Done setting once", function()
    local savedValues = { {}, { false }, { true }, { "invalid" } }
    for _, savedReady in ipairs(savedValues) do
        for _, savedInterrupted in ipairs(savedValues) do
            local ready = savedReady[1] ~= false
            local interrupted = savedInterrupted[1]
            if type(interrupted) ~= "boolean" then interrupted = ready end
            local w = new({ ready = savedReady[1], announceInterrupted = savedInterrupted[1],
                message = "Hold the pull, short drink." })
            local case = ("Done %s, Interrupted %s"):format(tostring(savedReady[1]), tostring(savedInterrupted[1]))
            for load = 1, 3 do
                local option = w.option.settings
                assert(option.ready:GetValue() == ready, case)
                assert(option.announceInterrupted:GetValue() == interrupted, case)
                local first = "PARTY Hold the pull, short drink."
                local expected = { first }
                if ready then expected[#expected + 1] = "PARTY " .. done end
                w:buffs(w:drink(1))
                w:nextFrame()
                w:buffs()
                expect(w.chat, unpack(expected))

                w:advance(6)
                w:buffs(w:drink(2))
                w:nextFrame()
                setCombat(w, true)
                w:event("PLAYER_STARTED_MOVING")
                w:buffs()
                expected[#expected + 1] = first
                if interrupted then expected[#expected + 1] = "PARTY Break interrupted, back in the fight." end
                expect(w.chat, unpack(expected))
                setCombat(w, false)

                if load == 1 then
                    ready = not ready
                    w:set("ready", ready)
                end
                if load < 3 then w = reloadUpgrade(w) end
            end
            w.option.settings.announceInterrupted:SetValueToDefault()
            assert(w.option.settings.ready:GetValue() == ready
                and w.option.settings.announceInterrupted:GetValue() == true, case)
        end
    end
end)

local function expectUpgradedLines(w, message, suffix, doneText)
    local db = w.api.HoldThePullDB
    expect({ db.message, db.doneMessage }, message, doneText)
    for _, line in ipairs({
        { "Break Chat Line", suffix, message },
        { "Done Chat Line", doneText, doneText },
    }) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, line[1]))
        local tooltip
        w.api.Settings.InitTooltip = function(_, body) tooltip = body end
        row.Editor:SetFocus()
        row.tooltipFunc()
        expect({ row.Editor:GetText(), tooltip:match("\n\n(.*)$") }, line[2], line[3])
        if line[1] == "Break Chat Line" then
            assert(row.Editor.fontStrings[1].text == message:match("^Hold the pull[.,]"))
        end
        row.Editor:ClearFocus()
    end
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. message, "PARTY " .. doneText)
end

local oldHold, oldDone = "Hold the pull. Eating or drinking.", "Done eating/drinking."
local function upgradeCases(message, expected, suffix)
    for _, ready in ipairs({ oldDone, oldDone .. " ", "  Done eating/drinking.  Prêt?!  " }) do
        local expectedDone = ready == oldDone and done or ready
        test(("v1.2.0 upgrade checks each line independently %q / %q"):format(message, ready), function()
            for _, interrupted in ipairs({ false, true }) do
                local w = new({ announceInterrupted = interrupted,
                    message = message, doneMessage = ready })
                expectUpgradedLines(w, expected, suffix, expectedDone)
                expectUpgradedLines(reloadUpgrade(w), expected, suffix, expectedDone)
            end
        end)
    end
end

for _, message in ipairs({ oldHold, "Eating or drinking.", "Hold the pull, eating/drinking (food/mana break)." }) do
    upgradeCases(message, hold, "eating/drinking.")
end
for _, suffix in ipairs({
    "  Élune  waits?!  休憩  ", "Eating or drinking. ", "Eating or drinking!", "Hold the pull timer until I refill.",
    "Quick drink.", "",
}) do
    local message = suffix == "" and "Hold the pull." or "Hold the pull. " .. suffix
    upgradeCases(message, message, suffix)
end

test("my banners start on after a v1.2.2 upgrade and stay off when disabled", function()
    local w = new({ lastSeenVersion = "1.2.2", upgradedChatDefaults = true, announceInterrupted = true,
        sendBanner = true, showBanners = false, sound = false })
    assert(w.option.settings.showOwnBanner:GetValue() == true)
    w:set("showOwnBanner", false)
    local options = reloadUpgrade(w).option.settings
    assert(options.showOwnBanner:GetValue() == false)
    assert(options.sendBanner:GetValue() and not options.showBanners:GetValue())
    assert(not options.holdSound:GetValue())
end)

test("a saved mute applies to the Hold sound once", function()
    local w = new({ sound = false })
    assert(w.api.HoldThePullDB.sound == nil and not w.option.settings.holdSound:GetValue())
    w:set("holdSound", true)
    w = reloadUpgrade(w)
    assert(w.api.HoldThePullDB.sound == nil and w.option.settings.holdSound:GetValue())
end)

test("v1.2.0 upgrade preserves custom settings and fills missing chat lines", function()
    local saved = {
        enabled = false, showWhatsNew = false, drinks = false, foods = false, ready = false,
        announceInterrupted = true, needMana = true, heal = 2061,
        partyChat = false, raidChat = false, raidWarning = true, message = "Hold the pull. Quick drink.",
        doneMessage = "Ready!", interruptedMessage = "In combat!",
        sendBanner = false, showBanners = false, sound = false,
        dungeons = false, raids = false, openWorld = false, showCompartment = false, thankBuffers = true,
        minimap = { hide = true, minimapPos = 91 },
    }
    local w = new(client.copySave(saved))
    for load = 1, 2 do
        local db = w.api.HoldThePullDB
        assert(db.enabled == false and db.partyChat == false and db.raidChat == false)
        for key, setting in pairs(w.option.settings) do
            if key == "minimap" then
                assert(not setting:GetValue() and w.api.HoldThePullDB.minimap.minimapPos == 91)
            elseif key == "holdSound" then
                assert(setting:GetValue() == saved.sound, key)
            elseif key == "meals" then
                assert(setting:GetValue() == false, key)
            elseif key == "bannerDungeons" or key == "bannerRaids" or key == "bannerOpenWorld" then
                assert(setting:GetValue() == false, key)
            elseif key == "watchedSpell" then
                assert(setting:GetValue() == tostring(saved.heal), key)
            elseif saved[key] == nil then
                assert(setting:GetValue() == setting.default, key)
            else
                assert(setting:GetValue() == saved[key], key)
            end
        end
        if load == 1 then w = reloadUpgrade(w) end
    end
    for _, key in ipairs({ "message", "doneMessage", "interruptedMessage" }) do
        local partial = client.copySave(saved)
        partial[key] = nil
        local setting = new(partial).option.settings[key]
        assert(setting:GetValue() == setting.default, key)
    end
end)

local function editChatLines(w, message, ready)
    for label, text in pairs({ ["Break Chat Line"] = message, ["Done Chat Line"] = ready }) do
        local editor = settings.createMessageRow(w.api, settings.findRow(w.option, label)).Editor
        editor:SetFocus()
        editor:TypeText(text)
        editor:ClearFocus()
    end
end

for _, line in ipairs({ "Hold", "Done" }) do
    test("v1.2.0 upgrade with two custom lines keeps a retyped " .. line .. " default", function()
        local w = new({ announceInterrupted = true,
            message = oldHold .. " ", doneMessage = oldDone .. " " })
        if line == "Hold" then
            editChatLines(w, oldHold)
            expectUpgradedLines(reloadUpgrade(w), oldHold, "Eating or drinking.", oldDone .. " ")
        else
            editChatLines(w, nil, oldDone)
            expectUpgradedLines(reloadUpgrade(w), oldHold .. " ", "Eating or drinking. ", oldDone)
        end
    end)
end

test("v1.2.0 upgrade swaps defaults only once, even when both lines are typed again", function()
    local w = new({ announceInterrupted = true, message = oldHold, doneMessage = oldDone })
    assert(w.api.HoldThePullDB.upgradedChatDefaults == true)
    expectUpgradedLines(w, hold, "eating/drinking.", done)
    editChatLines(w, oldHold, oldDone)
    expectUpgradedLines(reloadUpgrade(w), oldHold, "Eating or drinking.", oldDone)
end)

test("v1.2.0 upgrade keeps old defaults the player types again after updating", function()
    local w = new({ announceInterrupted = true, doneMessage = oldDone })
    local suffix = "eating/drinking (food/mana break)."
    editChatLines(w, suffix, oldDone)
    expectUpgradedLines(reloadUpgrade(w), holdPrefix .. suffix, suffix, oldDone)
end)

test("v1.2.0 edits use a comma for a new suffix and a period when cleared", function()
    local w = new({ announceInterrupted = true,
        message = "Hold the pull. Wait for mana.", doneMessage = "Ready!" })
    for _, edit in ipairs({ { "A moment!", "Hold the pull, A moment!" }, { "", "Hold the pull." } }) do
        local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line")).Editor
        editor:SetFocus()
        editor:TypeText(edit[1])
        assert(editor.fontStrings[1].text == edit[2]:match("^Hold the pull[.,]"))
        w = reloadUpgrade(w)
        expectUpgradedLines(w, edit[2], edit[1], "Ready!")
    end
end)

test("chat editors clean, preview and reset only their own line", function()
    local w = new({ message = "Old Hold", doneMessage = false, interruptedMessage = "|cffffffff|r",
        announceOutOfMana = true })
    local lines = {
        { "Break Chat Line", "Old Hold", hold, "eating/drinking." },
        { "Done Chat Line", done, done },
        { "Interrupted Chat Line", "Break interrupted, back in the fight.", "Break interrupted, back in the fight." },
        { "Out of Mana Chat Line", outOfMana, outOfMana },
    }
    local rows = {}
    for i, line in ipairs(lines) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, line[1]))
        rows[i] = row
        assert(row.Reset.text == "Reset" and row.Editor.maxBytes == 255)
        assert(row.Editor:GetText() == line[2])
        row.Editor:SetFocus()
        row.Editor:TypeText("|cffffffffLine " .. i .. "|r")
        local preview
        w.api.Settings.InitTooltip = function(_, body) preview = body end
        row.tooltipFunc()
        local expected = (i == 1 and holdPrefix or "") .. "Line " .. i
        assert(preview:sub(-#expected - 2) == "\n\n" .. expected)
        row.Editor:ClearFocus()
        assert(row:GetSetting():GetValue() == expected)
    end
    for i, row in ipairs(rows) do
        for j = i, #rows do assert(rows[j].Editor:GetText() == "Line " .. j) end
        row.Reset:Click()
        assert(row.Editor:GetText() == (lines[i][4] or lines[i][3]))
        row.Editor:SetFocus()
        row.Editor:TypeText(" |Ticon|t ")
        row.Editor:ClearFocus()
        assert(row:GetSetting():GetValue() == lines[i][3])
    end
end)

test("combat drafts for different chat lines survive logout and save independently", function()
    local w = new()
    local rows = {}
    for i, label in ipairs({ "Break Chat Line", "Done Chat Line", "Interrupted Chat Line" }) do
        rows[i] = settings.createMessageRow(w.api, settings.findRow(w.option, label))
    end
    setCombat(w, true)
    for i, row in ipairs(rows) do
        row.Editor:SetFocus()
        row.Editor:TypeText("Draft " .. i)
        if i < #rows then row.Editor:ClearFocus() end
    end
    w:event("PLAYER_LOGOUT")
    local db = w.api.HoldThePullDB
    assert(db.message == holdPrefix .. "Draft 1" and db.doneMessage == "Draft 2" and db.interruptedMessage == "Draft 3")
    rows[3].Editor:ClearFocus()
    setCombat(w, false)
    for i, row in ipairs(rows) do assert(row.Editor:GetText() == "Draft " .. i) end
    local loaded = new(db)
    for i, key in ipairs({ "message", "doneMessage", "interruptedMessage" }) do
        assert(loaded.option.settings[key]:GetValue() == (i == 1 and holdPrefix or "") .. "Draft " .. i)
    end
end)

test("stray bars preserve adjacent text in the saved and outgoing chat line", function()
    local w = new()
    local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line")).Editor
    editor:SetFocus()
    editor:TypeText("|cffffffff|Hitem:1|hHello|World|h|r")
    editor:ClearFocus()
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. holdPrefix .. "HelloWorld")
    assert(editor:GetText() == "HelloWorld" and w.api.HoldThePullDB.message == holdPrefix .. "HelloWorld")

    local prefix = string.rep("x", 239)
    w = new({ message = prefix .. "|7é" })
    assert(w.api.HoldThePullDB.message == holdPrefix .. prefix .. "7é")
    w:buffs(w:drink(1, 60))
    expect(w.chat, "PARTY " .. holdPrefix .. prefix .. "7")
end)

test("combat UI ignores Reset and saves a blurred chat draft once after combat", function()
    local w = new({ message = "Wait here." })
    local setting = w.option.settings.message
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local editor = row.Editor
    local writes = editor.textWrites
    local draft = "|cffffffffWait for mana.|r"
    editor:SetFocus()
    setCombat(w, true)
    editor:TypeText(draft)
    row.Reset:Click()
    assert(editor.focused and editor:GetText() == draft)
    assert(setting:GetValue() == holdPrefix .. "Wait here." and not setting.notifications)

    editor:ClearFocus()
    assert(not editor.focused and editor:GetText() == draft and editor.textWrites == writes)
    assert(setting:GetValue() == holdPrefix .. "Wait here." and not setting.notifications)

    setCombat(w, false)
    assert(setting:GetValue() == holdPrefix .. "Wait for mana." and setting.notifications == 1)
    assert(editor:GetText() == "Wait for mana." and editor.textWrites == writes + 1)
    setCombat(w, true)
    setCombat(w, false)
    assert(setting:GetValue() == holdPrefix .. "Wait for mana." and setting.notifications == 1)
    assert(editor:GetText() == "Wait for mana." and editor.textWrites == writes + 1)

    row.Reset:Click()
    assert(setting:GetValue() == hold and setting.notifications == 2)
    assert(editor:GetText() == "eating/drinking.")
end)

test("combat UI preserves an active chat draft when the setting changes", function()
    local w = new({ message = "Wait here." })
    local setting = w.option.settings.message
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local editor = row.Editor
    local writes = editor.textWrites
    editor:SetFocus()
    setCombat(w, true)
    setting:SetValue(holdPrefix .. "Hold a moment.")
    assert(editor.focused and editor:GetText() == "Wait here." and editor.textWrites == writes)

    editor:TypeText("Wait for the healer.")
    setCombat(w, false)
    assert(editor.focused and editor:GetText() == "Wait for the healer." and editor.textWrites == writes)
    assert(setting:GetValue() == holdPrefix .. "Hold a moment." and setting.notifications == 1)

    editor:ClearFocus()
    assert(setting:GetValue() == holdPrefix .. "Wait for the healer." and setting.notifications == 2)
    assert(editor:GetText() == "Wait for the healer." and editor.textWrites == writes + 1)
end)

for _, sound in ipairs({ false, true }) do
    test("local previews follow raid-warning color and holdSound=" .. tostring(sound), function()
        local random = generator()
        local r, g, b = random(255) / 255, random(255) / 255, random(255) / 255
        local w = new({ holdSound = sound, bannersEnabled = false, showOwnBanner = false }, function(world)
            world.group = nil
            world.api.ChatTypeInfo = { RAID_WARNING = { r = r, g = g, b = b } }
            world.api.RaidWarningUtil.AddMessage = function(message, color)
                expect({ color.r, color.g, color.b }, r, g, b)
                world.warnings[#world.warnings + 1] = message
            end
        end)
        local warning = "Hold the pull, Mira is eating/drinking."
        settings.findRow(w.option, "Preview Banner").buttonClick()
        expect(w.warnings, warning)
        w.api.SlashCmdList.HTP("test")
        expect(w.warnings, warning, warning)
        if sound then expect(w.sounds, 8959, 8959) else expect(w.sounds) end
        expect(w.chat)
        expect(w.markers)
        expect(w.printed)
    end)
end

test("local slash commands, minimap button, and one compartment entry", function()
    local w = new()
    local api = w.api
    assert(api.SLASH_HTP1 == "/htp" and api.SLASH_HTP2 == "/holdthepull")
    local slash = api.SlashCmdList.HTP
    slash("")
    expect(w.openedCategories, w.option.id)
    local minimap = api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local entries = api.AddonCompartmentFrame.registeredAddons
    assert(icon:IsShown() and #entries == 1)
    local launcherIcon = icon.dataObject.icon
    assert(launcherIcon == "Interface\\AddOns\\HoldThePull\\Media\\icon",
        "unexpected minimap launcher icon: " .. tostring(launcherIcon))
    local entry = entries[1]
    assert(entry.text == "HoldThePull")
    assert(entry.icon == "Interface\\AddOns\\HoldThePull\\Media\\compartment-icon")
    icon:GetScript("OnEnter")(icon)
    assert(minimap.tooltip.lines[1] == "HoldThePull")
    icon:GetScript("OnLeave")(icon)
    w:set("minimap", false)
    assert(not icon:IsShown() and #entries == 1)
    w:set("minimap", true)
    assert(icon:IsShown() and #entries == 1)
    w:set("showCompartment", false)
    assert(api.AddonCompartmentFrame:IsShown() and #entries == 1 and icon:IsShown())
    local row, description, menu = {}, {}, {}
    entry.funcOnEnter(row, description)
    assert(minimap.tooltip:IsOwned(row) and minimap.tooltip:IsShown() and minimap.tooltip.lines[1] == "HoldThePull")
    entry.funcOnLeave({}, description)
    assert(minimap.tooltip:IsShown())
    entry.funcOnLeave(row, description)
    assert(not minimap.tooltip:IsShown())
    entry.func(nil, { buttonName = "LeftButton" }, menu)
    entry.func(nil, { buttonName = "RightButton" }, menu)
    expect(w.openedCategories, w.option.id, w.option.id)
    assert(w.api.HoldThePullDB.enabled == false)
    w:set("showCompartment", true)
    w:set("showCompartment", true)
    assert(#entries == 1 and entries[1] == entry)
    entry.func(nil, { buttonName = "LeftButton" }, menu)
    expect(w.openedCategories, w.option.id, w.option.id, w.option.id)
    slash("help")
    slash("toggle")
    assert(w.api.HoldThePullDB.enabled == true)
    expect(w.printed, pausedNotice,
        noticePrefix .. "- /htp opens Settings.|r"
            .. "\n|cffFF9C85- /htp test previews a banner just for you. Use it between fights.|r"
            .. "\n|cffFF9C85- /htp toggle pauses or resumes breaks, banners, thanks and markers."
            .. " Announced breaks can still finish.|r"
            .. "\n|cffFF9C85  Settings and toggle wait until combat ends.|r"
            .. "\n|cffFF9C85- /htp marks hides or restores all party icons outside combat where markers are on.|r"
            .. "\n|cffFF9C85- /htp whatsnew opens What's New, even during a fight.|r"
            .. "\n|cffFF9C85- /htp help lists these commands. You can also use /holdthepull.|r",
        noticePrefix .. "Back on.|r")
end)

test("compartment registration and the minimap button are independent of native visibility", function()
    for _, frameState in ipairs({ "missing", "hidden", "test build" }) do
        local compartment
        local missing = frameState == "missing"
        local w = new(nil, nil, function(world, loaded)
            compartment = world.api.AddonCompartmentFrame
            if missing then
                world.api.AddonCompartmentFrame = nil
            else
                compartment.userAddonsDisabled = true
                compartment.isTestBuild = frameState == "test build"
            end
            loaded()
        end)
        assert(w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull"):IsShown())
        local entries = compartment.registeredAddons
        local entry = entries[1]
        assert(#entries == (missing and 0 or 1) and compartment:IsShown() == (frameState == "test build"))
        w.api.AddonCompartmentFrame = compartment
        compartment.userAddonsDisabled = false
        compartment:UpdateDisplay()
        w.addon.minimap.refresh()
        assert(compartment:IsShown() and #entries == 1 and (missing or entries[1] == entry))
    end
end)

test("an enabled empty compartment accepts its first entry after login", function()
    for _, inCombat in ipairs({ false, true }) do
        local w = new({ showCompartment = inCombat }, function(world) world.combat = inCombat end)
        local compartment = w.api.AddonCompartmentFrame
        assert(not compartment:IsShown() and #compartment.registeredAddons == 0)
        w.api.AddonCompartmentFrame = {
            RegisterAddon = function(_, entry) compartment:RegisterAddon(entry) end,
        }
        if inCombat then setCombat(w, false) else w:set("showCompartment", true) end
        assert(compartment:IsShown() and #compartment.registeredAddons == 1)
    end
end)

test("Settings shortcuts open quietly and minimap right-click gates a fresh break", function()
    local w = new()
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local click = icon:GetScript("OnClick")
    local entry = w.api.AddonCompartmentFrame.registeredAddons[1]
    click(icon, "LeftButton")
    expect(w.openedCategories, w.option.id)
    entry.func(nil, { buttonName = "LeftButton" })
    expect(w.openedCategories, w.option.id, w.option.id)
    expect(w.printed)

    click(icon, "RightButton")
    assert(w.api.HoldThePullDB.enabled == false)
    w:buffs(w:drink())
    w:buffs()
    w:advance(6)
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
    expect(w.sounds)
    expect(w.printed, pausedNotice)

    click(icon, "RightButton")
    assert(w.api.HoldThePullDB.enabled == true)
    expect(w.openedCategories, w.option.id, w.option.id)
    w:buffs(w:drink(2))
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
end)

test("selected spell, minimap position and shortcut visibility persist after reload and logout", function()
    local function start(db, reloading)
        return new(db, function(w)
            w.reloading = reloading
            client.setSpellBook(w, { { spellID = 2061, name = "Flash Heal", cost = 125 } })
        end)
    end

    local w = start()
    w:set("announceOutOfMana", true)
    local choice = settings.findRow(w.option, "Mana Check Spell").choices()[2]
    w:set("watchedSpell", choice.id)
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnUpdate")(icon)
    icon:GetScript("OnDragStop")(icon)
    w:set("minimap", false)
    w:event("PLAYER_LOGOUT")

    w = start(w.api.HoldThePullDB, true)
    icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal")
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90)
    assert(not icon:IsShown() and #w.api.AddonCompartmentFrame.registeredAddons == 1)

    w:set("minimap", true)
    w:set("showCompartment", false)
    w:event("PLAYER_LOGOUT")

    w = start(w.api.HoldThePullDB, true)
    icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal")
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90)
    local compartment = w.api.AddonCompartmentFrame
    assert(icon:IsShown() and not compartment:IsShown() and #compartment.registeredAddons == 0)

    w:event("PLAYER_LOGOUT")
    w = start(w.api.HoldThePullDB)
    assert(w.option.settings.showCompartment:GetValue() == false and not w.api.AddonCompartmentFrame:IsShown())
end)

test("combat UI defers startup registration and runs queued slash actions once", function()
    local w = new(nil, function(world) world.combat = true end)
    local slash = w.api.SlashCmdList.HTP
    local db = w.api.HoldThePullDB
    local retryNotice = noticePrefix .. "Wait until combat ends, then try again.|r"
    slash("")
    slash("")
    slash("test")
    slash("test")
    slash("toggle")
    assert(w.option == nil and db.enabled == true)
    expect(w.registeredCategories)
    expect(w.openedCategories)
    expect(w.warnings)
    expect(w.sounds)
    expect(w.printed, retryNotice, retryNotice)

    setCombat(w, false)
    local option = w.option
    assert(db.enabled == false)
    expect(w.registeredCategories, "HoldThePull")
    expect(w.openedCategories, option.id)
    expect(w.warnings)
    expect(w.sounds)
    expect(w.printed, retryNotice, retryNotice, pausedNotice)

    setCombat(w, true)
    local preview = settings.findRow(option, "Preview Banner").buttonClick
    preview()
    expect(w.printed, retryNotice, retryNotice, pausedNotice, retryNotice)
    setCombat(w, false)
    assert(w.option == option and db.enabled == false)
    expect(w.registeredCategories, "HoldThePull")
    expect(w.openedCategories, option.id)
    expect(w.warnings)
    expect(w.sounds)
    preview()
    expect(w.warnings, ownBanner)
    expect(w.sounds, 8959)
    expect(w.printed, retryNotice, retryNotice, pausedNotice, retryNotice)
    expect(w.chat)
    expect(w.markers)
end)


test("combat UI blocks new minimap drags and releases an interrupted drag once", function()
    local w = new({ minimap = { minimapPos = 225 } })
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local position = w.api.HoldThePullDB.minimap
    local texture = icon.icon
    local writes = texture.texCoordWrites

    setCombat(w, true)
    icon:GetScript("OnMouseDown")(icon)
    icon:GetScript("OnDragStart")(icon)
    assert(not icon:GetScript("OnUpdate") and not icon.highlightLocked and texture.texCoordWrites == writes)
    icon:GetScript("OnDragStop")(icon)
    setCombat(w, false)
    assert(not icon:GetScript("OnUpdate") and texture.texCoordWrites == writes and position.minimapPos == 225)

    icon:GetScript("OnMouseDown")(icon)
    icon:GetScript("OnDragStart")(icon)
    local drag = assert(icon:GetScript("OnUpdate"))
    drag(icon)
    assert(icon.highlightLocked and position.minimapPos == 90)
    writes = texture.texCoordWrites

    setCombat(w, true)
    w.api.GetCursorPosition = function() return 200, 100 end
    drag(icon)
    assert(position.minimapPos == 90)
    icon:GetScript("OnDragStop")(icon)
    assert(icon.highlightLocked and texture.texCoordWrites == writes)

    setCombat(w, false)
    assert(not icon:GetScript("OnUpdate") and not icon.highlightLocked)
    assert(texture.texCoordWrites == writes + 1 and position.minimapPos == 90)
    setCombat(w, true)
    setCombat(w, false)
    assert(not icon:GetScript("OnUpdate") and texture.texCoordWrites == writes + 1)
end)

test("combat UI releases a pressed minimap button once after combat", function()
    local w = new()
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local texture = icon.icon
    local releasedCoords = texture.texCoord
    icon:GetScript("OnMouseDown")(icon)
    assert(texture.texCoord[1] ~= releasedCoords[1])
    local writes = texture.texCoordWrites

    setCombat(w, true)
    icon:GetScript("OnMouseUp")(icon)
    assert(texture.texCoordWrites == writes)
    setCombat(w, false)
    expect(texture.texCoord, unpack(releasedCoords))
    assert(texture.texCoordWrites == writes + 1)
    setCombat(w, true)
    setCombat(w, false)
    assert(texture.texCoordWrites == writes + 1)
end)

test("combat UI hides a minimap tooltip once after combat and blocks new hover", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local tip = minimap.tooltip
    icon:GetScript("OnEnter")(icon)
    assert(tip:IsOwned(icon) and tip:IsShown())
    local writes = #tip.writes

    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    assert(tip:IsShown() and #tip.writes == writes)
    setCombat(w, false)
    assert(not tip:IsShown() and #tip.writes == writes + 1 and tip.writes[writes + 1] == "Hide")
    setCombat(w, true)
    icon:GetScript("OnEnter")(icon)
    assert(not tip:IsShown() and #tip.writes == writes + 1)
    setCombat(w, false)
    assert(not tip:IsShown() and #tip.writes == writes + 1)
end)

local affordable, insufficientMana, unavailable = { true, false }, { false, true }, { false, false }

local function manaWorld(db, items, class, reloading)
    items = items or { { spellID = 2050, name = "Lesser Heal", cost = 30 } }
    class = class or "Priest"
    return new(db, function(w)
        local checked
        w.usability = affordable
        w.reloading = reloading
        w.api.UnitClass = function() return class, class:upper() end
        client.setSpellBook(w, items)
        w.api.C_Spell.IsSpellUsable = function(id)
            checked = id
            return unpack(w.usability)
        end
        function w:manaError(state, expectedID)
            self.usability, checked = state, nil
            self:event("UI_ERROR_MESSAGE", self.api.LE_GAME_ERR_OUT_OF_MANA, "Not enough mana")
            if expectedID then
                assert(checked == expectedID, ("expected spell %d, got %s"):format(expectedID, tostring(checked)))
            end
            return checked
        end
    end)
end

test("out of mana requires the mana error even when Lesser Heal is unaffordable", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    w.usability = insufficientMana
    w:advance(1)
    if w.frame.OnUpdate then w.frame:OnUpdate(1) end
    expect(w.chat)
    w:event("UI_ERROR_MESSAGE", "OTHER", "Not enough mana")
    expect(w.chat)
    w:manaError(insufficientMana, 2050)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana posts immediately during a trash fight", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    setCombat(w, true)
    w:manaError(insufficientMana, 2050)
    expect(w.chat, "PARTY " .. outOfMana)
    expect(w.chatSentAt, 0)
end)

test("out of mana can post immediately after a break interruption in the same fight", function()
    local w = manaWorld({ announceOutOfMana = true })
    w:buffs(w:drink())
    w.aurasSecret = true
    setCombat(w, true)
    local interrupted = "PARTY Break interrupted, back in the fight."
    expect(w.chat, "PARTY " .. hold, interrupted)
    w:manaError(affordable)
    expect(w.chat, "PARTY " .. hold, interrupted, "PARTY " .. outOfMana)
    expect(w.warnings, ownBanner, miraInterrupted, "Mira is out of mana.")
end)

test("out of mana posts once for ten failed casts in one fight and resets for the next fight", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    local line = "PARTY " .. outOfMana
    setCombat(w, true)
    for _ = 1, 10 do w:manaError(insufficientMana) end
    expect(w.chat, line)
    w:advance(31)
    w:manaError(insufficientMana)
    setCombat(w, false)
    expect(w.chat, line)
    setCombat(w, true)
    w:manaError(insufficientMana)
    expect(w.chat, line, line)
end)

local frostboltThroughRank2 = {
    { spellID = 116, name = "Frostbolt", subName = "Rank 1", cost = 25, lowRank = true },
    { spellID = 205, name = "Frostbolt", subName = "Rank 2", cost = 35 },
}
local frostboltThroughRank3 = {
    { spellID = 837, name = "Frostbolt", subName = "Rank 3", cost = 50 },
    { spellID = 205, name = "Frostbolt", subName = "Rank 2", cost = 35, lowRank = true },
    { spellID = 116, name = "Frostbolt", subName = "Rank 1", cost = 25, lowRank = true },
}

test("out of mana maps old spell names and legacy rank IDs to Highest Rank", function()
    for _, db in ipairs({ { watchedSpell = "Frostbolt" }, { heal = "Frostbolt" }, { heal = 116 }, { heal = "116" } }) do
        db.announceOutOfMana = true
        local w = manaWorld(db, frostboltThroughRank2, "Mage")
        local highest = settings.findRow(w.option, "Mana Check Spell").choices()[2]
        assert(highest.label == "Frostbolt (Highest Rank)" and highest.id == "Frostbolt")
        assert(w.option.settings.watchedSpell:GetValue() == highest.id)
        assert(w.api.HoldThePullDB.watchedSpell == highest.id and w.api.HoldThePullDB.heal == nil)
        w:manaError(affordable, 205)
    end
end)

test("out of mana tracks the mage's Frostbolt choice when a higher rank is learned", function()
    local w = manaWorld(nil, frostboltThroughRank2, "Mage")
    w:set("announceOutOfMana", true)
    local choice = settings.findRow(w.option, "Mana Check Spell").choices()[2]
    assert(choice.id == "Frostbolt" and choice.label == "Frostbolt (Highest Rank)")
    w:set("watchedSpell", choice.id)
    w:manaError(affordable, 205)
    client.setSpellBook(w, frostboltThroughRank3)
    w:event("SPELLS_CHANGED")
    w:manaError(insufficientMana, 837)
    expect(w.chat, "PARTY " .. outOfMana)
    assert(w.api.HoldThePullDB.watchedSpell == "Frostbolt")
end)

test("out of mana keeps Frostbolt Rank 2 after learning Rank 3 and reloading", function()
    local w = manaWorld({ announceOutOfMana = true }, frostboltThroughRank2, "Mage")
    local choice = settings.findRow(w.option, "Mana Check Spell").choices()[4]
    assert(choice.id == "205" and choice.label == "Frostbolt (Rank 2)")
    w:set("watchedSpell", choice.id)
    assert(w.api.HoldThePullDB.watchedSpell == "205")
    w:manaError(affordable, 205)
    client.setSpellBook(w, frostboltThroughRank3)
    w:event("SPELLS_CHANGED")
    w:manaError(affordable, 205)
    w:event("PLAYER_LOGOUT")
    w = manaWorld(client.copySave(w.api.HoldThePullDB), frostboltThroughRank3, "Mage", true)
    assert(w.option.settings.watchedSpell:GetValue() == "205" and w.api.HoldThePullDB.watchedSpell == "205")
    w:manaError(affordable, 205)
end)

test("out of mana stays quiet outside combat until the next drink", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "205" }, frostboltThroughRank3, "Mage")
    local line = "PARTY " .. outOfMana
    w:manaError(insufficientMana, 205)
    expect(w.chat, line)
    w:advance(60)
    w:manaError(insufficientMana)
    expect(w.chat, line)
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    w:manaError(insufficientMana, 205)
    expect(w.chat, line, "PARTY " .. hold, "PARTY " .. done, line)
end)

test("out of mana stays silent when only a lower rank of the selected spell is learned", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "205" }, {
        { spellID = 116, name = "Frostbolt", subName = "Rank 1", cost = 25 },
    }, "Mage")
    local choice = settings.findRow(w.option, "Mana Check Spell").choices()[2]
    assert(choice.id == "205" and choice.label == "Previous spell unavailable")
    assert(w:manaError(insufficientMana) == nil)
    expect(w.chat)
end)

test("choosing Any Spell replaces an unavailable Key Heal", function()
    local w = manaWorld({ announceOutOfMana = true, heal = 2061 })
    assert(w:manaError(insufficientMana) == nil)
    expect(w.chat)
    w:set("watchedSpell", "")
    assert(w.api.HoldThePullDB.heal == nil)
    w:manaError(insufficientMana)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana retries empty login costs after two seconds without a spell change", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" }, {
        { spellID = 2050, name = "Lesser Heal" },
    })
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    assert(choices()[2].label == "Previous spell unavailable")
    client.setSpellBook(w, { { spellID = 2050, name = "Lesser Heal", cost = 30 } })
    w:advance(1.5)
    assert(choices()[2].label == "Previous spell unavailable")
    expect(w.chat)
    w:advance(0.5)
    assert(choices()[2].id == "Lesser Heal")
    w:manaError(insufficientMana, 2050)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana defers a spellbook change until combat ends", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Renew" })
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    setCombat(w, true)
    client.setSpellBook(w, {
        { spellID = 2050, name = "Lesser Heal", cost = 30 },
        { spellID = 139, name = "Renew", cost = 30 },
    })
    w:event("SPELLS_CHANGED")
    assert(choices()[2].label == "Previous spell unavailable")
    expect(w.chat)
    setCombat(w, false)
    assert(choices()[3].id == "Renew")
    w:manaError(insufficientMana, 139)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana watches the current rank after migrating a saved lower rank", function()
    for _, case in ipairs({
        { "Priest", "Heal", 2054, 6063 }, { "Druid", "Healing Touch", 5185, 9889 },
        { "Paladin", "Holy Light", 635, 1042 }, { "Shaman", "Healing Wave", 331, 25357 },
    }) do
        local class, name, lower, higher = unpack(case)
        local w = manaWorld({ announceOutOfMana = true, heal = lower }, {
            { spellID = higher, name = name, cost = 100 },
            { spellID = lower, name = name, cost = 25, lowRank = true },
        }, class)
        assert(w.api.HoldThePullDB.watchedSpell == name and w.api.HoldThePullDB.heal == nil, class)
        w:manaError(insufficientMana, higher)
        expect(w.chat, "PARTY " .. outOfMana)
    end
end)

test("out of mana follows only the exact spell name when several heals are known", function()
    local w = manaWorld({ announceOutOfMana = true }, {
        { spellID = 2050, name = "Lesser Heal", cost = 30, lowRank = true },
        { spellID = 2053, name = "Lesser Heal", cost = 75 },
        { spellID = 6064, name = "Heal", cost = 305 },
        { spellID = 10965, name = "Greater Heal", cost = 655 },
    })
    w:set("watchedSpell", "Lesser Heal")
    w:manaError(affordable, 2053)
    w:set("watchedSpell", "Heal")
    w:manaError(insufficientMana, 6064)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana with Any Spell needs only the mana error, including after reload", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    w:manaError(affordable, 2050)
    expect(w.chat)
    w:set("watchedSpell", "")
    w:event("UI_ERROR_MESSAGE", "OTHER", "Not enough mana")
    expect(w.chat)
    assert(w:manaError(affordable) == nil)
    expect(w.chat, "PARTY " .. outOfMana)
    w = manaWorld(client.copySave(w.api.HoldThePullDB), {})
    assert(w.option.settings.announceOutOfMana:GetValue() and w.option.settings.watchedSpell:GetValue() == "")
    assert(w:manaError(affordable) == nil)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana stays quiet for a cooldown or a missing spell", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    w:manaError(affordable, 2050)
    w:manaError(unavailable, 2050)
    expect(w.chat)
    client.setSpellBook(w, { { spellID = 139, name = "Renew", cost = 30 } })
    w:event("SPELLS_CHANGED")
    assert(w:manaError(insufficientMana) == nil)
    expect(w.chat)
end)

test("out of mana stays quiet when a druid's form prevents Healing Touch", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Healing Touch" }, {
        { spellID = 5185, name = "Healing Touch", cost = 25 },
    }, "Druid")
    w:manaError(unavailable, 5185)
    expect(w.chat)
    w:manaError(insufficientMana, 5185)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana stays quiet on warriors and rogues without erasing saved choices", function()
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = manaWorld({ watchedSpell = "Lesser Heal", announceOutOfMana = true }, {}, class)
        assert(w.option.settings.announceOutOfMana:GetValue() == false, class)
        local db = w.api.HoldThePullDB
        assert(db.announceOutOfMana == true and db.watchedSpell == "Lesser Heal", class)
        assert(w:manaError(insufficientMana) == nil)
        expect(w.chat)
    end
end)

test("out of mana respects a saved opt-out until the player turns it on", function()
    local w = manaWorld({ watchedSpell = "Lesser Heal", announceOutOfMana = false, ownMana = false, shareMana = false })
    w:manaError(insufficientMana)
    expect(w.chat)
    w:set("announceOutOfMana", true)
    w:manaError(insufficientMana)
    expect(w.chat, "PARTY " .. outOfMana)
end)

local function setChatRestriction(w, state)
    w.api.Enum.AddOnRestrictionType = { Chat = 5 }
    w.api.C_RestrictedActions = {
        GetAddOnRestrictionState = function(kind)
            assert(kind == w.api.Enum.AddOnRestrictionType.Chat)
            return state
        end,
    }
    if state == 0 then w:event("ADDON_RESTRICTION_STATE_CHANGED", w.api.Enum.AddOnRestrictionType.Chat, state) end
end

local blockedManaNotice = noticePrefix .. "Your Out of mana warning was blocked and didn't go out.|r"

test("out of mana waits for the boss fight to end and posts once if still short", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    setCombat(w, true)
    w.locked = true
    w:manaError(insufficientMana)
    expect(w.chat)
    assert(w.blockedCalls == 0)
    w.locked = false
    setCombat(w, false)
    expect(w.chat, "PARTY " .. outOfMana)
    w:advance(1)
    expect(w.chat, "PARTY " .. outOfMana)
    expect(w.printed)
end)

test("Any Spell rechecks the rank closest to 30% when chat opens without another cast", function()
    local book = {
        { spellID = 2050, name = "Lesser Heal", cost = 40, lowRank = true },
        { spellID = 2052, name = "Lesser Heal", cost = 58, lowRank = true },
        { spellID = 2053, name = "Lesser Heal", cost = 70 },
    }
    for _, mana in ipairs({ 55, 60 }) do
        local w = manaWorld({ announceOutOfMana = true }, book)
        w.mana, w.manaMax = secret, 200
        setCombat(w, true)
        setChatRestriction(w, 2)
        w:manaError(insufficientMana)
        expect(w.chat)
        expect(w.markers)
        expect(w.warnings, "Mira is out of mana.")
        expect(w.printed)
        w.api.C_Spell.IsSpellUsable = function(id)
            for _, spell in ipairs(book) do
                if id == spell.spellID then return mana >= spell.cost, mana < spell.cost end
            end
        end
        setChatRestriction(w, 0)
        expect(w.chat, mana == 55 and "PARTY " .. outOfMana or nil)
        assert(#w.markers == (mana == 55 and 1 or 0))
        if mana == 55 then assert(w.markers[1]:match("^PARTY M1:%x+$")) end
        setCombat(w, false)
        expect(w.chat, mana == 55 and "PARTY " .. outOfMana or nil)
        assert(#w.markers == (mana == 55 and 1 or 0))
        expect(w.warnings, "Mira is out of mana.")
        expect(w.printed, mana == 60 and blockedManaNotice or nil)
    end
end)

test("blocked mana sharing rechecks the picked spell without repeating chat or the local banner", function()
    for _, state in ipairs({ insufficientMana, affordable }) do
        local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
        w.addonRestricted = true
        w:manaError(insufficientMana)
        expect(w.markers)
        w.addonRestricted, w.usability = false, state
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, "PARTY " .. outOfMana)
        expect(w.warnings, "Mira is out of mana.")
        assert(#w.markers == (state == insufficientMana and 1 or 0))
        expect(w.printed)
    end
end)

test("out of mana drops a held alert when the player dies before chat opens", function()
    for _, revived in ipairs({ false, true }) do
        local w = manaWorld({ announceOutOfMana = true })
        setCombat(w, true)
        w.locked = true
        w:manaError(insufficientMana)
        expect(w.chat)
        w.dead = true
        w:event("PLAYER_DEAD")
        expect(w.printed, blockedManaNotice)
        if revived then w.dead = false end
        w.locked = false
        setCombat(w, false)
        expect(w.chat)
        expect(w.printed, blockedManaNotice)
        assert(w.blockedCalls == 0)
    end
end)

test("out of mana reports a blocked warning privately if the chosen spell is affordable again", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    setCombat(w, true)
    w.locked = true
    w:manaError(insufficientMana)
    expect(w.chat)
    w.usability = affordable
    w.locked = false
    setCombat(w, false)
    w:advance(1)
    expect(w.chat)
    expect(w.printed, blockedManaNotice)
    assert(w.blockedCalls == 0)
end)

test("out of mana reports a lost chat warning once on a drink, a new fight or group loss", function()
    for _, reason in ipairs({ "drink", "fight", "leave", "changed audience" }) do
        local w = manaWorld({ announceOutOfMana = true, shareMana = false, meals = false, shareHold = false })
        setChatRestriction(w, 1)
        w:manaError(insufficientMana)
        expect(w.printed)
        if reason == "drink" then w:buffs(w:drink())
        elseif reason == "fight" then setCombat(w, true)
        elseif reason == "leave" then w.group = nil w:event("GROUP_LEFT", 1)
        else w.roster.party1 = { "Kai" } end
        expect(w.printed, reason ~= "changed audience" and blockedManaNotice or nil)
        setChatRestriction(w, 0)
        expect(w.printed, blockedManaNotice)
        expect(w.chat)
    end
end)

test("out of mana drops a disabled, muted, reset or changed spell warning silently", function()
    for _, key in ipairs({ "enabled", "shareMana", "reset", "watchedSpell" }) do
        local w = manaWorld()
        w.locked = true
        w:manaError(insufficientMana)
        if key == "reset" then settings.findRow(w.option, resetLabel).buttonClick()
        elseif key == "watchedSpell" then w:set(key, "Lesser Heal")
        else w:set(key, false) end
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.printed)
        expect(w.markers)
    end
end)

test("out of mana reports a lost warning only on UI reload and never resends it", function()
    for _, path in ipairs({ "reload", "login", "chat sent" }) do
        local w = manaWorld({ announceOutOfMana = true })
        w.locked, w.addonRestricted = path ~= "chat sent", true
        w:manaError(insufficientMana)
        w:event("PLAYER_LOGOUT")
        expect(w.printed)
        expect(w.chat, path == "chat sent" and "PARTY " .. outOfMana or nil)
        w = manaWorld(client.copySave(w.api.HoldThePullDB), nil, nil, path ~= "login")
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.printed, path == "reload" and blockedManaNotice or nil)
        expect(w.chat)
        expect(w.markers)
        expect(reloadUpgrade(w).printed)
    end
end)

test("out of mana uses the custom line and each group's chat toggle", function()
    for channel, toggle in pairs({ PARTY = "partyChat", RAID = "raidChat" }) do
        local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal",
            ownMana = false, shareMana = false })
        w.group = channel
        w:set("outOfManaMessage", "Need mana.")
        w:set(toggle, false)
        w:manaError(insufficientMana)
        expect(w.chat)
        w:set(toggle, true)
        w:manaError(insufficientMana)
        expect(w.chat, channel .. " Need mana.")
    end
end)

test("out of mana stays quiet when solo", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    w.group = nil
    w:manaError(insufficientMana)
    expect(w.chat)
    assert(w.blockedCalls == 0)
end)

test("the retired Key Heal filter no longer blocks drink announcements", function()
    local w = new({ needMana = true, heal = 2061, announceOutOfMana = true })
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. hold)
end)

local zoneCases = {
    { "party", "dungeons", "PARTY", "manaDungeons", "bannerDungeons" },
    { "raid", "raids", "RAID", "manaRaids", "bannerRaids" },
    { "none", "openWorld", "PARTY", "manaOpenWorld", "bannerOpenWorld" },
}

test("mana follows Breaks locations and keeps earlier mutes until that location changes", function()
    for _, row in ipairs(zoneCases) do
        local zone, toggle, channel, manaToggle = unpack(row)
        local w = manaWorld({ announceOutOfMana = true, [manaToggle] = false, ownMana = false, shareMana = false })
        w.zone, w.group = zone, channel
        w:manaError(affordable)
        expect(w.chat)
        w:set(toggle, false)
        w:manaError(affordable)
        expect(w.chat)
        w:set(toggle, true)
        w:manaError(affordable)
        expect(w.chat, channel .. " " .. outOfMana)
    end
end)

test("changing mana alerts or Breaks clears old mana exclusions", function()
    local upgraded = new({ announceOutOfMana = false, manaRaids = false })
    assert(upgraded.api.HoldThePullDB.manaRaids ~= false)
    for _, key in ipairs({ "announceOutOfMana", "breaksEnabled" }) do
        local w = manaWorld({ announceOutOfMana = true, manaRaids = false, ownMana = false, shareMana = false })
        w.zone, w.group = "raid", "RAID"
        w:set("openWorld", false)
        w:manaError(affordable)
        w:set(key, false)
        w:manaError(affordable)
        expect(w.chat)
        w:set(key, true)
        w:manaError(affordable)
        expect(w.chat, "RAID " .. outOfMana)
    end
end)

test("the zone toggles control Hold and PvP is always quiet", function()
    for _, row in ipairs(zoneCases) do
        local zone, toggle, channel = unpack(row)
        local w = new({ [toggle] = false }, function(world) world.zone, world.group = zone, channel end)
        w:buffs(w:drink())
        expect(w.chat)
        expect(w.markers)
        expect(w.printed)
    end
    local w = new(nil, function(clientWorld) clientWorld.zone = "pvp" end)
    w:buffs(w:drink())
    w:receive("D3:a1", "Lin")
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
end)

for _, row in ipairs(zoneCases) do
    local zone, toggle, channel, _, bannerToggle = unpack(row)
    test("zone " .. toggle .. " gates outgoing chat Hold and Done", function()
        local w = new({ [bannerToggle] = false }, function(world)
            world.zone, world.group = zone, channel
        end)
        w:buffs(w:drink())
        expect(w.chat, channel .. " " .. hold)
        w:nextFrame()
        w:set(toggle, false)
        w:buffs()
        w:advance(10)
        expect(w.chat, channel .. " " .. hold)
        w:set(toggle, true)
        w:nextFrame()
        local first = channel .. " " .. hold
        expect(w.chat, first)
        w:buffs(w:drink(12))
        w:nextFrame()
        w:buffs()
        expect(w.chat, first, first, channel .. " " .. done)
        expect(w.markers)
        expect(w.warnings)
        expect(w.printed)
    end)

    test("zone " .. bannerToggle .. " drops a muted Done and pairs the next meal", function()
        local function location(world) world.zone, world.group = zone, channel end
        local sender = new({ [toggle] = false, [bannerToggle] = true }, location)
        local peer = new(nil, location)
        sender:set(bannerToggle, false)
        sender:buffs(sender:drink(11))
        sender:buffs()
        expect(sender.markers)
        expect(sender.warnings)

        sender:set(bannerToggle, true)
        sender:buffs(sender:drink(12))
        local id = assert(sender.markers[1] and sender.markers[1]:match("^" .. channel .. " D3:(%x+):0$"))
        local start = "D3:" .. id .. ":0"
        local warning = "Hold the pull, Lin is eating/drinking."
        expect(sender.warnings, ownBanner)
        peer:receive(start, "Lin")
        expect(peer.warnings, warning)
        expect(peer.sounds, 8959)

        sender:nextFrame()
        sender:set(bannerToggle, false)
        sender:buffs()
        sender:advance(10)
        expect(sender.markers, channel .. " " .. start)

        sender:set(bannerToggle, true)
        sender:nextFrame()
        expect(sender.markers, channel .. " " .. start)
        sender:buffs(sender:drink(13))
        local nextID = assert(sender.markers[2]:match("^" .. channel .. " D3:(%x+):0$"))
        local nextStart, finish = "D3:" .. nextID .. ":0", "F1:" .. nextID
        peer:advance(11)
        peer:receive(nextStart, "Lin")
        sender:nextFrame()
        sender:buffs()
        expect(sender.markers, channel .. " " .. start, channel .. " " .. nextStart, channel .. " " .. finish)
        peer:receive(finish, "Lin")
        peer:receive(finish, "Lin")
        expect(peer.warnings, warning, warning, linDone)
        expect(peer.sounds, 8959, 8959)
        expect(sender.chat)
        expect(sender.printed)
    end)
end

test("turning new alerts off by slash command still lets an announced break finish", function()
    local w = new({ sendBanner = false })
    w:buffs(w:drink(81))
    w:nextFrame()
    w.api.SlashCmdList.HTP("toggle")
    expect(w.chat, "PARTY " .. hold)
    w:buffs()
    w:advance(2)
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    w:buffs(w:drink(83))
    w:advance(2)
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
end)

test("a blocked raid Done stays dropped across a location change and reload", function()
    local function raid(w)
        w.zone, w.group = "raid", "RAID"
    end
    local w = new({ openWorld = false, bannersEnabled = false }, raid)
    w:set("raids", false)
    w:buffs(w:drink(11))
    w:buffs()
    expect(w.chat)
    w:set("raids", true)
    w:buffs(w:drink())
    w:nextFrame()
    w.locked = true
    w:buffs()
    expect(w.chat, "RAID " .. hold)
    w:event("PLAYER_LEAVING_WORLD")
    w:event("LOADING_SCREEN_ENABLED")
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("LOADING_SCREEN_DISABLED")
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "RAID " .. hold)
    w:event("PLAYER_LOGOUT")

    w = new(w.api.HoldThePullDB, function(world)
        raid(world)
        world.zone, world.reloading, world.serverNow = "none", true, w.serverNow
    end)
    expect(w.chat)
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "raid"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(8)
    expect(w.chat)
    expect(w.markers)
    expect(w.sounds)
end)

test("a blocked Done stays dropped on return to the same zone and party", function()
    local w = new({ dungeons = false, partyChat = false })
    w:event("GROUP_JOINED", 1, "original")
    w:buffs(w:drink(11))
    local id = assert(w.markers[1] and w.markers[1]:match("^PARTY D3:(%x+):0$"))
    local start = "PARTY D3:" .. id .. ":0"
    w:nextFrame()
    w.locked = true
    w:buffs()
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "party"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:buffs(w:drink(12))
    w.locked = false
    w:buffs()
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.markers, start)

    w:event("GROUP_LEFT", 1, "original")
    w:event("GROUP_JOINED", 1, "visiting")
    w:event("GROUP_LEFT", 1, "visiting")
    w:event("GROUP_JOINED", 1, "original")
    expect(w.markers, start)
    w:event("GROUP_LEFT", 1, "original")
    w:event("GROUP_JOINED", 1, "visiting")
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    expect(w.markers, start)
    w:event("GROUP_LEFT", 1, "visiting")
    w:event("GROUP_JOINED", 1, "original")
    expect(w.markers, start)
    w:advance(10)
    expect(w.markers, start)
    expect(w.chat)
end)

test("instance group text follows party or raid configuration and sends no addon messages", function()
    for _, raid in ipairs({ false, true }) do
        local w = new({ partyChat = not raid, raidChat = raid }, function(clientWorld)
            clientWorld.group, clientWorld.instanceRaid = "INSTANCE_CHAT", raid
        end)
        w:buffs(w:drink())
        w:nextFrame()
        w:buffs()
        expect(w.chat, "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done)
        expect(w.markers)
        w = new({ partyChat = raid, raidChat = not raid }, function(clientWorld)
            clientWorld.group, clientWorld.instanceRaid = "INSTANCE_CHAT", raid
        end)
        w:buffs(w:drink())
        expect(w.chat)
        expect(w.markers)
    end
end)

local function instanceParty(w)
    w.group, w.zone = "INSTANCE_CHAT", "party"
end

local function instanceBreak(phase, groupID)
    local w = new(nil, instanceParty)
    if groupID then w:event("GROUP_JOINED", 2, groupID) end
    w:buffs(w:drink(1, 30))
    expect(w.chat, "INSTANCE_CHAT " .. hold)
    w:nextFrame()
    if phase == "pending" then
        w.locked = secret
        w:buffs()
    end
    return w
end

local function rejoinWithDoneMuted(setting)
    local w = instanceBreak("active", "A")
    local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
    w.group = nil
    w:event("GROUP_LEFT", 2, "A")
    w:set(setting, false)
    w:buffs()
    w:set(setting, true)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0")
    expect(w.warnings, ownBanner)
    instanceParty(w)
    w:event("GROUP_JOINED", 2, "A")
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, "INSTANCE_CHAT " .. hold)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0")
    expect(w.warnings, ownBanner)
end

test("rejoining an instance group skips Done banners even when only chat was muted", function()
    rejoinWithDoneMuted("ready")
end)

test("rejoining an instance group skips Done chat muted by Breaks or its location", function()
    rejoinWithDoneMuted("breaksEnabled")
    rejoinWithDoneMuted("dungeons")
end)

for _, phase in ipairs({ "active", "pending" }) do
    for _, roster in ipairs({ "solo", "home", "home after unnamed Hold" }) do
        test(("instance party %s roster before named departure with %s Done"):format(roster, phase), function()
            local w = instanceBreak(phase, roster ~= "home after unnamed Hold" and "A")
            local first = "INSTANCE_CHAT " .. hold
            w.group = roster ~= "solo" and "PARTY" or nil
            w:event("GROUP_ROSTER_UPDATE")
            w:buffs()
            instanceParty(w)
            w.locked = false
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, first)
            w:event("GROUP_LEFT", 2, "A")
            w:event("GROUP_JOINED", 2, "B")
            expect(w.chat, first)
        end)
    end

    for _, path in ipairs({ "live", "join during reload", "reload after join" }) do
        test(("original instance party joins before readable roster (%s, %s)"):format(phase, path),
            function()
                local w = instanceBreak(phase, "A")
                w.group = nil
                w:event("GROUP_LEFT", 2, "A")
                w:buffs()
                if path ~= "live" then
                    if path == "reload after join" then w:event("GROUP_JOINED", 2, "A") end
                    w:event("PLAYER_LOGOUT")
                    w = new(w.api.HoldThePullDB, function(world) world.group = nil end, function(world, loaded)
                        loaded()
                        if path == "join during reload" then world:event("GROUP_JOINED", 2, "A") end
                        world:event("GROUP_ROSTER_UPDATE")
                        world:event("PLAYER_ENTERING_WORLD", false, true)
                    end)
                    expect(w.chat)
                else
                    w:event("GROUP_JOINED", 2, "A")
                    w:event("GROUP_ROSTER_UPDATE")
                    expect(w.chat, "INSTANCE_CHAT " .. hold)
                end
                w.locked = false
                instanceParty(w)
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(4)
                if path ~= "live" then expect(w.chat)
                else expect(w.chat, "INSTANCE_CHAT " .. hold) end
            end)
    end

    test("instance party replacement discards " .. phase .. " Done", function()
        local w = instanceBreak(phase, "A")
        local first, last = "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done
        w.group = nil
        w:event("GROUP_LEFT", 2, "A")
        w:buffs()
        instanceParty(w)
        w.locked = false
        w:event("GROUP_JOINED", 2, "B")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, first)

        w:buffs(w:drink(2, 30))
        w:event("GROUP_LEFT", 2, "A")
        expect(w.chat, first, first)
        w:nextFrame()
        w:buffs()
        expect(w.chat, first, first, last)
    end)

    for _, party in ipairs({ "A", "B" }) do
        test("instance party " .. party .. " at reload with " .. phase .. " Done", function()
            local w = new(nil, instanceParty, function(world, loaded)
                world:event("GROUP_FORMED", 2, "A")
                loaded()
                world:event("PLAYER_ENTERING_WORLD", true, false)
            end)
            w:buffs(w:drink(1, 30))
            expect(w.chat, "INSTANCE_CHAT " .. hold)
            if phase == "pending" then
                w.locked = secret
                w:nextFrame()
                w:buffs()
            end
            w:event("PLAYER_LOGOUT")

            w = new(w.api.HoldThePullDB, function(world)
                instanceParty(world)
                if phase == "active" then world.auras = { world:drink(1, 30) } end
            end, function(world, loaded)
                loaded()
                world:event("GROUP_JOINED", 2, party)
                world:event("GROUP_ROSTER_UPDATE")
                world:event("PLAYER_ENTERING_WORLD", false, true)
            end)
            if phase == "active" then expect(w.chat) end
            w:nextFrame()
            w:buffs()
            w:advance(30)
            if party == "A" then expect(w.chat, "INSTANCE_CHAT " .. done) else expect(w.chat) end
        end)
    end
end

test("returning to the instance party in an excluded zone cannot revive Done", function()
    local w = new(nil, instanceParty)
    w:event("GROUP_JOINED", 2, "A")
    w:buffs(w:drink())
    expect(w.chat, "INSTANCE_CHAT " .. hold)
    w:nextFrame()
    w.group = nil
    w:event("GROUP_LEFT", 2, "A")
    w:buffs()
    w:set("dungeons", false)
    w:set("bannerDungeons", false)
    w:event("PLAYER_LOGOUT")

    w = new(w.api.HoldThePullDB, function(world)
        instanceParty(world)
        world.reloading = true
    end)
    w:advance(4)
    expect(w.chat)
    w:event("GROUP_JOINED", 2, "B")
    expect(w.chat)
    w:event("GROUP_LEFT", 2, "B")
    w:event("GROUP_JOINED", 2, "A")
    expect(w.chat)
    w:set("dungeons", true)
    w:advance(4)
    expect(w.chat)
end)

for _, path in ipairs({ "live", "after reload" }) do
    test("1231788 no stale instance Done after a home break " .. path, function()
        local random = generator()
        local instance = "Instance-" .. random(10000)
        local auraID = random(65535)
        local w = new({ sendBanner = false }, instanceParty)
        local lines = { "INSTANCE_CHAT " .. hold }
        w:event("GROUP_JOINED", 2, instance)
        w:buffs(w:drink(auraID, 30))
        expect(w.chat, unpack(lines))
        w:nextFrame()
        w.locked = secret
        w:buffs()
        w.group = nil
        w:event("GROUP_LEFT", 2, instance)
        w.group, w.zone, w.locked = "PARTY", "none", false
        w:event("GROUP_JOINED", 1, "Home-H")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, unpack(lines))

        w:buffs(w:drink(auraID + 1, 30))
        lines[#lines + 1] = "PARTY " .. hold
        expect(w.chat, unpack(lines))
        w:nextFrame()
        w:buffs()
        lines[#lines + 1] = "PARTY " .. done
        expect(w.chat, unpack(lines))
        if path == "after reload" then
            w:event("PLAYER_LOGOUT")
            w = new(w.api.HoldThePullDB, function(world)
                world.reloading, world.serverNow = true, w.serverNow
            end)
            lines = {}
            expect(w.chat)
        end

        w.group = nil
        w:event("GROUP_LEFT", 1, "Home-H")
        instanceParty(w)
        w:event("GROUP_JOINED", 2, "Instance-X")
        w:event("GROUP_ROSTER_UPDATE")
        w:advance(5 + random(10))
        expect(w.chat, unpack(lines))
        w.group = nil
        w:event("GROUP_LEFT", 2, "Instance-X")
        instanceParty(w)
        w:event("GROUP_JOINED", 2, instance)
        expect(w.chat, unpack(lines))
        w:event("GROUP_ROSTER_UPDATE")
        w:advance(30)
        expect(w.chat, unpack(lines))
        expect(w.markers)
    end)
end

for _, departed in ipairs({ false, true }) do
    test("legacy instance party reload with observed departure " .. tostring(departed), function()
        local w = new({ resumeBreak = { finished = true, route = "INSTANCE_CHAT" } }, instanceParty,
            function(world, loaded)
                loaded()
                if departed then
                    world.group = nil
                    world:event("GROUP_LEFT", 2, "A")
                    instanceParty(world)
                end
                world:event("GROUP_ROSTER_UPDATE")
                world:event("PLAYER_ENTERING_WORLD", false, true)
            end)
        w:advance(4)
        if departed then expect(w.chat) else expect(w.chat, "INSTANCE_CHAT " .. done) end
    end)
end

for _, home in ipairs({ "PARTY", "RAID" }) do
    for _, startup in ipairs({ "live", "late roster", "LWR", "LRW", "WLR", "WRL", "RLW", "RWL" }) do
        test(("a3b6bb5 drop departed home Done (%s, %s)"):format(home, startup), function()
            local random = generator()
            local id, groupID = random(65535), "Home-" .. random(10000)
            local db = { sendBanner = false }
            local w = new(db, function(world) world.group = home end)
            w:event("GROUP_JOINED", 1, groupID)
            w:buffs(w:drink(id, 30))
            local expected = { home .. " " .. hold }
            expect(w.chat, unpack(expected))
            w:nextFrame()

            if startup == "late roster" then
                w.locked = secret
                w:buffs()
                expect(w.chat, unpack(expected))
            end
            w.group, w.zone, w.locked = "INSTANCE_CHAT", "party", false
            if startup ~= "late roster" then
                w:event("GROUP_ROSTER_UPDATE")
                expect(w.chat, unpack(expected))
                w:buffs()
                expect(w.chat, unpack(expected))
            end
            if startup ~= "live" and startup ~= "late roster" then
                w:event("PLAYER_LOGOUT")
                w = new(w.api.HoldThePullDB, function(world)
                    world.group, world.zone, world.reloading = "INSTANCE_CHAT", "party", true
                end, function(world, loaded)
                    for step in startup:gmatch(".") do
                        if step == "L" then loaded()
                        elseif step == "W" then world:event("PLAYER_ENTERING_WORLD", false, true)
                        else world:event("GROUP_ROSTER_UPDATE") end
                    end
                end)
                expected = {}
                expect(w.chat)
            end

            w:buffs(w:drink(id + 1, 30))
            expected[#expected + 1] = "INSTANCE_CHAT " .. hold
            expect(w.chat, unpack(expected))
            w:nextFrame()
            if startup == "late roster" then w:event("GROUP_ROSTER_UPDATE") end
            w:buffs()
            expected[#expected + 1] = "INSTANCE_CHAT " .. done
            expect(w.chat, unpack(expected))

            w.group, w.zone = home, "none"
            w:event("GROUP_JOINED", 1, groupID)
            w:event("GROUP_ROSTER_UPDATE")
            w:advance(4)
            expect(w.chat, unpack(expected))
            expect(w.markers)
            assert(w.blockedCalls == 0)
        end)
    end
end

for _, home in ipairs({ "PARTY", "RAID" }) do
    for _, returnPath in ipairs({
        { suffix = "", overlap = true },
        { suffix = " after unlock in overlap", overlap = true, locked = true },
        { suffix = " after unlock outside overlap", locked = true },
    }) do
        test(home .. " return skips the previous Done" .. returnPath.suffix, function()
            local w = new({ sendBanner = false }, function(world)
                world.group = home
            end)
            local homeHold = home .. " " .. hold
            local instanceHold, instanceDone = "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done
            w:event("GROUP_JOINED", 1, "Home-A")
            w:buffs(w:drink(1, 30))
            w:nextFrame()
            w.group, w.zone = "INSTANCE_CHAT", "party"
            if not returnPath.overlap then w:event("GROUP_JOINED", 2, "Instance-A") end
            w:event("GROUP_ROSTER_UPDATE")
            w:buffs()
            w:buffs(w:drink(2, 30))
            expect(w.chat, homeHold, instanceHold)
            w:nextFrame()

            if returnPath.overlap then
                local isInGroup = w.api.IsInGroup
                w.api.IsInGroup = function(category)
                    if category == 2 then return true end
                    return isInGroup(category)
                end
            end
            w.group, w.zone, w.locked = home, "none", returnPath.locked
            w:event("GROUP_JOINED", 1, "Home-A")
            w:event("GROUP_ROSTER_UPDATE")
            if returnPath.locked then
                expect(w.chat, homeHold, instanceHold)
                w.locked = false
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
            end
            expect(w.chat, homeHold, instanceHold)
            w:buffs()
            expect(w.chat, homeHold, instanceHold)
            w:advance(30)
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, homeHold, instanceHold)

            w.group, w.zone = "INSTANCE_CHAT", "party"
            if not returnPath.overlap then w:event("GROUP_JOINED", 2, "Instance-A") end
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, homeHold, instanceHold, returnPath.overlap and instanceDone or nil)
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, homeHold, instanceHold, returnPath.overlap and instanceDone or nil)
            assert(w.blockedCalls == 0)
        end)
    end
end

local function categoryClient(home, instance, db, change, startup)
    return new(db, function(w)
        w.group = home or (instance and "INSTANCE_CHAT")
        local groups = { [1] = home, [2] = instance }
        w.groups = groups
        w.api.IsInGroup = function(category) return groups[category or 1] ~= nil end
        w.api.IsInRaid = function(category) return groups[category or 1] == "RAID" end
        w.api.GetNumGroupMembers = function(category)
            assert(category == 1 or category == 2, "missing roster category")
            return groups[category] == "RAID" and 12 or groups[category] and 2 or 0
        end
        if change then change(w) end
    end, startup)
end

test("out of mana waits for remaining home chat when a separate instance banner is lost", function()
    for _, chat in ipairs({ true, false }) do
        local w = categoryClient("PARTY", "PARTY", { announceOutOfMana = chat }, function(world)
            world.zone, world.insufficient = "party", true
            client.setSpellBook(world, { { spellID = 2050, name = "Lesser Heal", cost = 30 } })
        end)
        w:event("GROUP_JOINED", 1, "Home")
        w:event("GROUP_JOINED", 2, "Instance")
        setChatRestriction(w, 2)
        w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA)
        w.groups[2] = nil
        w:event("GROUP_LEFT", 2, "Instance")
        expect(w.printed, not chat and blockedManaNotice or nil)
        setChatRestriction(w, 0)
        expect(w.printed, not chat and blockedManaNotice or nil)
        expect(w.chat, chat and "PARTY " .. outOfMana or nil)
        expect(w.markers)
    end
end)

test("instance banner finishes after a reload with the same instance audience", function()
    for _, home in ipairs({ false, "PARTY" }) do
        for _, interrupted in ipairs({ false, true }) do
            for _, audience in ipairs({ "same roster", "changed roster", "different group", "unreadable at Hold",
                "departed during reload", "departed before reload", "no join", "no join then left",
                "no join then replaced", "no join changed roster" }) do
                local w = categoryClient(home or nil, "PARTY", { partyChat = home ~= false }, function(world)
                    world.zone = "party"
                    if audience == "unreadable at Hold" then world.roster.party1 = { secret } end
                end)
                if home then w:event("GROUP_JOINED", 1, "Home") end
                if not audience:match("^no join") then w:event("GROUP_JOINED", 2, "Instance-A") end
                w:buffs(w:drink())
                local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
                w:nextFrame()
                if interrupted then
                    w.locked = true
                    setCombat(w, true)
                    w:buffs()
                end
                if audience == "departed before reload" or audience == "no join then left" then
                    w:event("GROUP_LEFT", 2, "Instance-A")
                end
                w:event("PLAYER_LOGOUT")

                w = categoryClient(home or nil, "PARTY", w.api.HoldThePullDB, function(world)
                    world.zone = "party"
                    if not interrupted then world.auras = { world:drink() } end
                    if audience == "changed roster" or audience == "no join changed roster" then
                        world.roster.party1 = { "Nox" }
                    end
                end, function(world, loaded)
                    loaded()
                    if audience == "different group" or audience == "no join then replaced" then
                        world:event("GROUP_JOINED", 2, "Instance-B")
                    end
                    if audience == "departed during reload" then world:event("GROUP_LEFT", 2, "Instance-A") end
                    world:event("GROUP_ROSTER_UPDATE")
                    world:event("PLAYER_ENTERING_WORLD", false, true)
                end)
                w:nextFrame()
                if not interrupted then w:event("PLAYER_STARTED_MOVING") end
                w:advance(2)
                if not interrupted and (audience == "same roster" or audience == "no join") then
                    expect(w.markers, "INSTANCE_CHAT F1:" .. id)
                else
                    expect(w.markers)
                end
                if home and not interrupted then expect(w.chat, home .. " " .. done) else expect(w.chat) end
                assert(w.blockedCalls == 0)
            end
        end
    end
end)

test("leaving the home party before reload preserves the instance finish", function()
    for _, interrupted in ipairs({ false, true }) do
        local w = categoryClient("PARTY", "PARTY", nil, function(world) world.zone = "party" end)
        w:event("GROUP_JOINED", 1, "Home")
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:buffs(w:drink())
        local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
        w:nextFrame()
        w.groups[1], w.group = nil, "INSTANCE_CHAT"
        w:event("GROUP_LEFT", 1, "Home")
        w:event("GROUP_ROSTER_UPDATE")
        w:event("PLAYER_LOGOUT")
        w = categoryClient(nil, "PARTY", w.api.HoldThePullDB, function(world)
            world.zone, world.reloading, world.auras = "party", true, { world:drink() }
        end)
        w:nextFrame()
        if interrupted then setCombat(w, true) end
        w:buffs()
        if interrupted then setCombat(w, false) end
        w:advance(2)
        expect(w.markers, "INSTANCE_CHAT " .. (interrupted and "I1:" or "F1:") .. id)
        expect(w.chat)
    end
end)

test("inside an instance, public Hold and Done stay at home and the banners go to the instance", function()
    local w = categoryClient("PARTY", "PARTY")
    w.zone = "party"
    w:event("GROUP_JOINED", 1, "Home")
    w:event("GROUP_JOINED", 2, "Instance")
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0", "INSTANCE_CHAT F1:" .. id)
    expect(w.warnings, ownBanner, miraDone)
end)

for _, first in ipairs({ "drink", "food" }) do
    for _, second in ipairs({ "drink", "food" }) do
        test("a new " .. second .. " discards the previous instance Done for " .. first, function()
            local w = categoryClient("PARTY", "PARTY")
            w.zone = "party"
            w:buffs(w[first](w, 1))
            local start = assert(w.markers[1]:match("^INSTANCE_CHAT D3:%x+:0$"))
            w:nextFrame()
            w.addonRestricted = true
            w:buffs()
            expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
            w:buffs(w[second](w, 2))
            w:nextFrame()
            w.addonRestricted = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            local id = assert(w.markers[2]:match("^INSTANCE_CHAT D3:(%x+):0$"))
            local nextStart = "INSTANCE_CHAT D3:" .. id .. ":0"
            assert(start ~= nextStart)
            expect(w.markers, start, nextStart)
            w:buffs()
            w:advance(2)
            expect(w.chat, "PARTY " .. hold, "PARTY " .. done, "PARTY " .. hold, "PARTY " .. done)
            expect(w.markers, start, nextStart, "INSTANCE_CHAT F1:" .. id)
        end)
    end
end

test("a blocked instance Done banner expires without affecting home chat", function()
    for _, path in ipairs({ "restriction event", "lockdown result", "reload", "different instance", "next break",
        "reload during next break", "roster becomes readable" }) do
        local w = categoryClient("PARTY", "PARTY", nil, function(world) world.zone = "party" end)
        w:event("GROUP_JOINED", 1, "Home")
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:buffs(w:drink())
        local start = assert(w.markers[1])
        local id = assert(start:match("^INSTANCE_CHAT D3:(%x+):0$"))
        w:nextFrame()
        if path == "lockdown result" then
            w.api.Enum.SendAddonMessageResult.AddOnMessageLockdown = 11
            w.markerFailure = function(payload)
                assert(payload == "F1:" .. id)
                return 11
            end
        else
            w.addonRestricted = true
        end
        w:buffs()
        local lines, markers = { "PARTY " .. hold, "PARTY " .. done }, { start }
        expect(w.chat, unpack(lines))
        expect(w.markers, unpack(markers))
        local nextBreak = path == "next break" or path == "reload during next break"
        if nextBreak then
            w:buffs(w:drink(2))
            lines[#lines + 1] = "PARTY " .. hold
            w:nextFrame()
        end
        if path == "reload" or path == "reload during next break" or path == "roster becomes readable" then
            w:event("PLAYER_LOGOUT")
            w = categoryClient("PARTY", "PARTY", w.api.HoldThePullDB, function(world)
                world.zone, world.reloading, world.addonRestricted = "party", true, true
                if path == "roster becomes readable" then world.roster.party1 = { secret } end
                if nextBreak then world.auras = { world:drink(2) } end
            end)
            lines, markers = {}, {}
        elseif path == "different instance" then
            w:event("GROUP_JOINED", 2, "Instance-B")
        end
        if nextBreak then
            w:buffs()
            lines[#lines + 1] = "PARTY " .. done
        end
        expect(w.chat, unpack(lines))
        expect(w.markers, unpack(markers))
        w.addonRestricted, w.markerFailure = false, nil
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        if path == "roster becomes readable" then
            expect(w.markers)
            w.roster.party1 = { "Lin" }
            w:event("GROUP_ROSTER_UPDATE")
        end
        w:advance(2)
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, unpack(lines))
        expect(w.markers, unpack(markers))
        assert(w.blockedCalls == 0)
    end
end)

test("a locked interruption skips both home chat and the instance banner", function()
    local w = categoryClient("PARTY", "PARTY")
    w.zone = "party"
    w:event("GROUP_JOINED", 1, "Home")
    w:event("GROUP_JOINED", 2, "Instance")
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
    w:nextFrame()
    w.locked = true
    setCombat(w, true)
    w:buffs()
    expect(w.chat, "PARTY " .. hold)
    assert(w.blockedCalls == 0)
    w.locked, w.addonRestricted = false, true
    setCombat(w, false)
    w:advance(2)
    expect(w.chat, "PARTY " .. hold)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0")
    w.addonRestricted = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "PARTY " .. hold)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0")
end)

test("a banner-only instance break never announces an interruption to the home party", function()
    local w = categoryClient("PARTY", "PARTY", { partyChat = false }, function(world) world.zone = "party" end)
    w:buffs(w:drink())
    local start = assert(w.markers[1])
    local id = assert(start:match("^INSTANCE_CHAT D3:(%x+):0$"))
    w:nextFrame()
    w:set("partyChat", true)
    setCombat(w, true)
    w:buffs()
    setCombat(w, false)
    expect(w.chat)
    expect(w.markers, start, "INSTANCE_CHAT I1:" .. id)
end)

test("while outside an instance, a home group gets both messages even with instance membership", function()
    local w = categoryClient("RAID", "PARTY")
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^RAID D3:(%x+):0$"))
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, "RAID " .. hold, "RAID " .. done)
    expect(w.markers, "RAID D3:" .. id .. ":0", "RAID F1:" .. id)
end)

test("an instance-only group can use banners with public chat disabled", function()
    local w = categoryClient(nil, "PARTY", { partyChat = false })
    w.zone = "party"
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0", "INSTANCE_CHAT F1:" .. id)
end)

test("replacing the instance group keeps home Done and drops the old instance finish", function()
    local w = categoryClient("PARTY", "PARTY")
    w.zone = "party"
    w:event("GROUP_JOINED", 1, "Home")
    w:event("GROUP_JOINED", 2, "Instance-A")
    w:buffs(w:drink())
    local marker = assert(w.markers[1])
    assert(marker:match("^INSTANCE_CHAT D3:%x+:0$"))
    w:nextFrame()
    w:event("GROUP_JOINED", 2, "Instance-B")
    w:event("PLAYER_STARTED_MOVING")
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    expect(w.markers, marker)
end)

test("HOME and INSTANCE membership select chat for Hold and Done", function()
    for _, row in ipairs({
        { "PARTY", nil, "PARTY" }, { "RAID", nil, "RAID" }, { nil, "PARTY", "INSTANCE_CHAT" },
        { "PARTY", "RAID", "PARTY" }, { "RAID", "PARTY", "RAID" },
    }) do
        local w = categoryClient(row[1], row[2])
        w:buffs(w:drink())
        w:nextFrame()
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, row[3] .. " " .. hold, row[3] .. " " .. done)
        assert(w.blockedCalls == 0)
    end
end)

test("roster observations count INSTANCE first and HOME otherwise", function()
    for _, row in ipairs({ { "PARTY", nil, 2 }, { nil, "RAID", 12 }, { "PARTY", "RAID", 12 },
        { "RAID", "PARTY", 2 } }) do
        local w = categoryClient(row[1], row[2])
        local channel = w.addon.channels.route()
        local roster = w.addon.channels.observeRoster(channel)
        assert(roster and roster.count == row[3], "wrong count for " .. tostring(row[1]) .. " home group")
        if row[2] then
            local _, changed = w.addon.channels.observeRoster(channel, { count = row[3] })
            assert(not changed, "the same count alone cannot prove a roster change")
        end
    end
    local w = categoryClient(nil, nil)
    assert(w.addon.channels.observeRoster(w.addon.channels.route()) == nil)
end)

test("overlapping groups recognize only the roster for the incoming banner channel", function()
    for _, channel in ipairs({ "PARTY", "RAID" }) do
        local w = categoryClient(channel, channel)
        w.zone = "party"
        w.homeNames = { "Nox" }
        w.api.GetNumGroupMembers = function() return 2 end
        w:receive("D3:a1", "Lin", channel)
        w:receive("D3:a1", "Nox", "INSTANCE_CHAT")
        w:receive("D3:a1", "Mira", "INSTANCE_CHAT")
        expect(w.warnings)
        w:receive("D3:a1", "Nox", channel)
        w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
        w:receive("D3:a1", "LIN", "INSTANCE_CHAT")
        w:receive("F1:a1", "Lin", channel)
        w:receive("F1:a1", "Nox", "INSTANCE_CHAT")
        expect(w.warnings, "Hold the pull, Nox is eating/drinking.", "Hold the pull, Lin is eating/drinking.")
        w:receive("F1:a1", "Lin", "INSTANCE_CHAT")
        expect(w.warnings,
            "Hold the pull, Nox is eating/drinking.", "Hold the pull, Lin is eating/drinking.", linDone)
    end
end)

test("an unavailable group roster never authorizes a banner from the other group's slots", function()
    local w = categoryClient("PARTY", "PARTY")
    w.zone = "party"
    w.instanceTokens = {}
    w:receive("D3:a1", "Lin", "PARTY")
    w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
    expect(w.warnings)
    w.homeNames = { secret }
    w:receive("D3:a1", "Lin", "PARTY")
    w.api.C_PartyInfo = nil
    w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
    expect(w.warnings)
end)

test("a replaced instance group ignores a previous group's finish and replay", function()
    local w = categoryClient(nil, "PARTY")
    w.zone = "party"
    w:event("GROUP_JOINED", 2, "Instance-A")
    w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
    w:event("GROUP_JOINED", 2, "Instance-B")
    w:receive("F1:a1", "Lin", "INSTANCE_CHAT")
    w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.")
    w:advance(11)
    w:receive("D3:a2", "Lin", "INSTANCE_CHAT")
    w:receive("F1:a2", "Lin", "INSTANCE_CHAT")
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.", "Hold the pull, Lin is eating/drinking.", linDone)
end)

local function expectRaidBanner(w)
    assert(#w.markers == 1)
    return assert(w.markers[1]:match("^RAID D3:(%x+):0$"))
end

test("the Chat restriction delays an active Hold but drops Done", function()
    local w = new(nil, function(world) world.group = "RAID" end)
    setChatRestriction(w, 2)
    w:buffs(w:drink())
    expect(w.chat)
    expect(w.markers)
    setChatRestriction(w, 0)
    w:nextFrame()
    expect(w.chat, "RAID " .. hold)
    local id = expectRaidBanner(w)
    setChatRestriction(w, 2)
    w:buffs()
    expect(w.chat, "RAID " .. hold)
    setChatRestriction(w, 0)
    expect(w.chat, "RAID " .. hold)
    expect(w.markers, "RAID D3:" .. id .. ":0")
end)

test("raid Hold sends ordinary RAID chat and a banner regardless of the saved raid warning setting", function()
    for _, rank in ipairs({ "leader", "assist", "member" }) do
        for _, saved in ipairs({ true, false }) do
            local w = new({ raidWarning = saved }, function(world)
                world.group, world.leader, world.assist = "RAID", rank == "leader", rank == "assist"
            end)
            w:buffs(w:drink())
            expect(w.chat, "RAID " .. hold)
            local id = expectRaidBanner(w)
            w:nextFrame()
            w:buffs()
            expect(w.chat, "RAID " .. hold, "RAID " .. done)
            expect(w.markers, "RAID D3:" .. id .. ":0", "RAID F1:" .. id)
            assert(w.blockedCalls == 0)
        end
    end
end)

test("a saved raid warning setting cannot bypass disabled raid chat", function()
    local w = new({ raidWarning = true, raidChat = false }, function(world)
        world.group, world.leader = "RAID", true
    end)
    w:buffs(w:drink())
    expect(w.chat)
    expectRaidBanner(w)
    w:nextFrame()
    w:buffs()
    expect(w.chat)
    assert(w.blockedCalls == 0)
end)

test("hiding my own banners keeps group delivery and incoming banners", function()
    local sender = new()
    sender:set("showOwnBanner", false)
    sender:buffs(sender:drink())
    local start = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
    sender:receive(start, "Mira")
    expect(sender.warnings)
    expect(sender.sounds)
    expect(sender.chat, "PARTY " .. hold)

    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    peer:receive(start, "Mira")
    expect(peer.warnings, "Hold the pull, Mira is eating/drinking.")
    expect(peer.sounds, 8959)

    sender:receive("D3:a1", "Lin")
    expect(sender.warnings, "Hold the pull, Lin is eating/drinking.")
    expect(sender.sounds, 8959)
end)

test("changing the Hold sound clears a saved mute for group banners", function()
    local w = reloadUpgrade(new({ ownBannerSound = true, otherBannerSound = false }))
    w:receive("D3:a1", "Lin")
    local incoming = "Hold the pull, Lin is eating/drinking."
    local own = "Hold the pull, Mira is eating/drinking."
    expect(w.warnings, incoming)
    expect(w.sounds)
    w:buffs(w:drink())
    expect(w.warnings, incoming, own)
    expect(w.sounds, 8959)
    settings.findRow(w.option, "Preview Banner").buttonClick()
    expect(w.warnings, incoming, own, own)
    expect(w.sounds, 8959, 8959)
    w:nextFrame()
    w:buffs()
    w:set("holdSound", false)
    w:set("holdSound", true)
    w = reloadUpgrade(w)
    w:receive("D3:a2", "Lin")
    expect(w.warnings, incoming)
    expect(w.sounds, 8959)
end)

test("Reset clears a saved mute for my own banners", function()
    local w = reloadUpgrade(new({ ownBannerSound = false, otherBannerSound = true }))
    w:buffs(w:drink())
    local own = "Hold the pull, Mira is eating/drinking."
    expect(w.warnings, own)
    expect(w.sounds)
    w:receive("D3:a1", "Lin")
    expect(w.warnings, own, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds, 8959)
    w:nextFrame()
    w:buffs()
    settings.findRow(w.option, resetLabel).buttonClick()
    w = reloadUpgrade(w)
    w:buffs(w:drink(2))
    w:receive("D3:a2", "Lin")
    expect(w.warnings, own, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds, 8959, 8959)
end)

test("own banners appear once per grouped meal without chat or a group send", function()
    for _, route in ipairs({ { "PARTY", "none" }, { "RAID", "raid" }, { "INSTANCE_CHAT", "party" } }) do
        local w = new({ breaksEnabled = false, sendBanner = false }, function(world)
            world.group, world.zone = unpack(route)
        end)
        w:buffs(w:drink())
        w:nextFrame()
        w:buffs(w:drink())
        w:buffs()
        expect(w.warnings, ownBanner, miraDone)
        expect(w.sounds, 8959)
        w:buffs(w:food())
        w:nextFrame()
        w:buffs()
        expect(w.warnings, ownBanner, miraDone, ownBanner, miraDone)
        expect(w.sounds, 8959, 8959)
        expect(w.chat)
        expect(w.markers)
    end
    local solo = new(nil, function(w) w.group = nil end)
    solo:buffs(solo:drink())
    expect(solo.warnings)
    expect(solo.sounds)
end)

test("resuming during a drink does not repeat a local-only banner or its sound", function()
    local w = new({ breaksEnabled = false, sendBanner = false })
    w:buffs(w:drink())
    w.api.SlashCmdList.HTP("toggle")
    w.api.SlashCmdList.HTP("toggle")
    w:power(75)
    expect(w.warnings, ownBanner)
    expect(w.sounds, 8959)
    w:nextFrame()
    w:buffs()
    w:buffs(w:food())
    expect(w.warnings, ownBanner, miraDone, ownBanner)
    expect(w.sounds, 8959, 8959)
end)

test("others' banners still appear with both own display and sending off", function()
    local w = new({ showOwnBanner = false, sendBanner = false, breaksEnabled = false })
    w:buffs(w:drink())
    w:receive("D3:a1", "Lin")
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds, 8959)
    expect(w.chat)
    expect(w.markers)
end)

test("a banner-only meal cannot create finish chat when Breaks comes back on", function()
    local w = new({ breaksEnabled = false, showOwnBanner = false })
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    w:nextFrame()
    w:set("breaksEnabled", true)
    w:buffs()
    expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
    expect(w.chat)
    expect(w.warnings)
end)

test("disabling Banners leaves Breaks chat independent of incoming and outgoing banners", function()
    local w = new({ bannersEnabled = false })
    w:receive("D3:a1", "Lin")
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    expect(w.markers)
    expect(w.warnings)
    expect(w.sounds)
end)

test("the PARTY sender sees one local banner independently of sending to the group", function()
    local warning = "Hold the pull, Mira is eating/drinking."
    local sender = new({ partyChat = false, showBanners = false })
    sender:buffs(sender:drink())
    local start = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
    expect(sender.warnings, warning)
    expect(sender.sounds, 8959)
    expect(sender.chat)

    sender:set("showBanners", true)
    sender:receive(start, "Mira")
    sender:nextFrame()
    sender:buffs(sender:drink())
    expect(sender.warnings, warning)
    expect(sender.sounds, 8959)
    expect(sender.markers, "PARTY " .. start)

    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    peer:receive(start, "Mira")
    peer:receive(start, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)

    local disabled = new({ sendBanner = false })
    disabled:buffs(disabled:drink())
    expect(disabled.chat, "PARTY " .. hold)
    expect(disabled.markers)
    expect(disabled.warnings, warning)
    expect(disabled.sounds, 8959)
end)

test("a party leader with a saved raid warning setting uses party chat", function()
    local w = new({ raidWarning = true }, function(clientWorld) clientWorld.leader = true end)
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. hold)
end)

for _, identical in ipairs({ false, true }) do
    local text = identical and "identical Hold and Done text" or "default text"
    test("rapid raid breaks each send one Hold and Done with " .. text, function()
        local message = identical and holdPrefix .. "Mana break." or nil
        local db = { message = message, doneMessage = message }
        local w = new(db, function(world) world.group = "RAID" end)
        local raidHold, raidDone = "RAID " .. (message or hold), "RAID " .. (message or done)
        local expected, markers = {}, {}
        for id = 1, 3 do
            local drink = w:drink(id, w.now + 30)
            w:buffs(drink)
            local marker = assert(w.markers[#markers + 1]:match("^RAID D3:(%x+):0$"))
            markers[#markers + 1] = "RAID D3:" .. marker .. ":0"
            expect(w.markers, unpack(markers))
            expected[#expected + 1] = raidHold
            expect(w.chat, unpack(expected))
            w:buffs(drink)
            w:advance(0.25)
            expect(w.chat, unpack(expected))
            w:buffs()
            w:advance(1)
            markers[#markers + 1] = "RAID F1:" .. marker
            expected[#expected + 1] = raidDone
            expect(w.chat, unpack(expected))
            w:buffs()
            expect(w.chat, unpack(expected))
        end
        w:advance(6)
        expect(w.chat, unpack(expected))
        expect(w.markers, unpack(markers))
        expect(w.warnings, ownBanner, miraDone, ownBanner, miraDone, ownBanner, miraDone)
        expect(w.sounds, 8959, 8959, 8959)
    end)
end

test("a blocked raid Hold retries when its route opens", function()
    local w = new({ sendBanner = false }, function(clientWorld)
        clientWorld.group, clientWorld.locked = "RAID", true
    end)
    w:buffs(w:drink())
    w:advance(0.5)
    expect(w.chat)
    assert(w.blockedCalls == 0)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "RAID " .. hold)
    expect(w.markers)
end)

test("reload cannot revive a raid Done blocked by a chat lock", function()
    local function raid(world)
        world.group = "RAID"
    end
    local w = new(nil, raid)
    w:buffs(w:drink())
    expectRaidBanner(w)
    w:nextFrame()
    w.locked = true
    w:buffs()
    expect(w.chat, "RAID " .. hold)
    w:event("PLAYER_LOGOUT")

    local reloaded = new(client.copySave(w.api.HoldThePullDB), function(world)
        raid(world)
        world.serverNow, world.reloading, world.locked = w.serverNow, true, true
    end)
    reloaded:nextFrame()
    expect(reloaded.chat)
    reloaded.locked = false
    reloaded:event("ADDON_RESTRICTION_STATE_CHANGED")
    reloaded:advance(1)
    expect(reloaded.chat)
    reloaded:buffs()
    reloaded:advance(6)
    expect(reloaded.chat)
    expect(reloaded.markers)
    assert(w.blockedCalls == 0 and reloaded.blockedCalls == 0)
end)

test("upgrading clears legacy raid warning timestamps", function()
    local db = { lastRaidWarningAt = 999, lastRaidWarningServerAt = 999, alertDedup = { warningAt = 999 } }
    new(db)
    assert(db.lastRaidWarningServerAt == nil and db.lastRaidWarningAt == nil and db.alertDedup == nil)
end)

test("an unchanged PARTY roster cannot start or finish a Drink alert", function()
    local w = new({ sendBanner = false }, function(world)
        world.roster.party2 = nil
        world.api.GetNumGroupMembers = function() return 2 end
    end)
    w.auras = { w:drink() }
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat)
    w:event("UNIT_AURA", "player")
    expect(w.chat, "PARTY " .. hold)
    w:nextFrame()
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, "PARTY " .. hold)
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
end)

for _, origin in ipairs({ "PARTY", "RAID" }) do
    for _, converted in ipairs({ true, false }) do
        local scenario = converted and " banner-only break stays out of chat after conversion"
            or " Hold gets a silent same-route Done"
        test(origin .. scenario, function()
            local sender = new({ partyChat = false, raidChat = false },
                function(w) w.group = origin end)
            local peer = new(nil, function(w)
                w.group = origin
                w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
                w.roster.raid1, w.roster.raid2 = { "Lin" }, { "Mira" }
            end)
            local warning = "Hold the pull, Mira is eating/drinking."
            sender:buffs(sender:drink(1, 60))
            local first, id = sender.markers[1]:match("^" .. origin .. " (D3:(%x+):0)$")
            assert(first)
            peer:receive(first, "Mira", origin)
            expect(peer.warnings, warning)
            expect(peer.sounds, 8959)
            sender:advance(1)
            peer:advance(1)

            local destination = converted and (origin == "PARTY" and "RAID" or "PARTY") or origin
            sender.group, sender.leader, peer.group = destination, true, destination
            peer:event("GROUP_ROSTER_UPDATE")
            sender:event("GROUP_ROSTER_UPDATE")
            expect(sender.chat)
            if converted then
                expect(sender.markers, origin .. " " .. first)
                sender:set("dungeons", false)
                sender:buffs()
                sender:advance(6)
                expect(sender.chat)
                expect(sender.markers, origin .. " " .. first)
                expect(peer.warnings, warning)
            else
                local finish = "F1:" .. id
                sender:advance(9)
                peer:advance(9)
                expect(sender.markers, origin .. " " .. first)
                sender:buffs()
                expect(sender.markers, origin .. " " .. first, origin .. " " .. finish)
                peer:receive(finish, "Mira", origin)
                expect(peer.warnings, warning, miraDone)
                sender:buffs()
                sender:advance(6)
                expect(sender.markers, origin .. " " .. first, origin .. " " .. finish)
                expect(sender.chat)
            end
            expect(peer.sounds, 8959)
            assert(sender.blockedCalls == 0)
        end)
    end
end

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test(channel .. " Hold and Done use ordinary chat independently of Thank Buffers", function()
        local w = new({ sendBanner = false }, function(w)
            w.group = channel
            w.roster.party1, w.roster.party2 = { "Lin", "Vale" }, nil
            w.roster.raid1, w.roster.raid2, w.roster.raid3 = w.roster.player, w.roster.party1, nil
            w.playerUnits.party1, w.playerUnits.raid2 = true, true
            w.api.GetNumGroupMembers = function() return 2 end
        end)
        local buff = buffFrom(channel == "PARTY" and "party1" or "raid2")
        addedBuffs(w, buff)
        expect(w.emotes)
        w:buffs(w:drink())
        w:nextFrame()
        w:buffs()
        w:advance(6)
        expect(w.chat, channel .. " " .. hold, channel .. " " .. done)
        w:set(channel == "PARTY" and "partyChat" or "raidChat", false)
        w:buffs(w:drink(2))
        w:nextFrame()
        w:buffs()
        w:set("thankBuffers", true)
        addedBuffs(w, buff)
        expect(w.emotes, channel == "PARTY" and "THANK party1" or "THANK raid2")
        expect(w.chat, channel .. " " .. hold, channel .. " " .. done)
        expect(w.markers)
        assert(w.blockedCalls == 0)
    end)
end

test("custom Hold equal to Done sends two identical chat lines and one recipient Hold", function()
    local message = holdPrefix .. "Ready to pull."
    local sender = new({ message = message, doneMessage = message })
    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull, Mira is eating/drinking."
    sender:buffs(sender:drink())
    expect(sender.chat, "PARTY " .. message)
    local start, id = sender.markers[1]:match("^PARTY (D3:(%x+):0)$")
    assert(start)
    expect(sender.markers, "PARTY " .. start)
    peer:receive(start, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)

    sender:nextFrame()
    sender:buffs()
    expect(sender.chat, "PARTY " .. message, "PARTY " .. message)
    local finish = "F1:" .. id
    expect(sender.markers, "PARTY " .. start, "PARTY " .. finish)
    peer:receive(finish, "Mira")
    expect(peer.warnings, warning, miraDone)
    expect(peer.sounds, 8959)
end)

test("turning sharing back on skips a Done that happened with banner sharing off", function()
    local sender = new({ partyChat = false })
    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull, Mira is eating/drinking."
    sender:buffs(sender:drink(1, 60))
    local start = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
    peer:receive(start, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)

    sender:set("sendBanner", false)
    sender:nextFrame()
    sender:buffs()
    sender:advance(10)
    expect(sender.chat)
    expect(sender.markers, "PARTY " .. start)

    sender:set("sendBanner", true)
    sender:event("ADDON_RESTRICTION_STATE_CHANGED")
    sender:buffs()
    sender:advance(60)
    expect(sender.chat)
    expect(sender.markers, "PARTY " .. start)
    expect(sender.warnings, ownBanner, miraDone)
end)

test("rejoining the same party never replays a Done from while away", function()
    for _, enabledAtEnd in ipairs({ true, false }) do
        local w = new()
        w:event("GROUP_JOINED", 1, "A")
        w:buffs(w:drink())
        local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
        w:nextFrame()
        w.group = nil
        w:event("GROUP_LEFT", 1, "A")
        w:set("ready", enabledAtEnd)
        w:set("bannersEnabled", enabledAtEnd)
        w:buffs()
        w:set("ready", true)
        w:set("bannersEnabled", true)
        expect(w.chat, "PARTY " .. hold)
        expect(w.markers, "PARTY D3:" .. id .. ":0")
        expect(w.warnings, ownBanner)

        w.group = "PARTY"
        w:event("GROUP_JOINED", 1, "A")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, "PARTY " .. hold)
        expect(w.markers, "PARTY D3:" .. id .. ":0")
        expect(w.warnings, ownBanner)
    end
end)

test("rejoining the same party never replays an interruption", function()
    for _, enabled in ipairs({ true, false }) do
        local w = new()
        w:event("GROUP_JOINED", 1, "A")
        w:buffs(w:drink())
        local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
        w:nextFrame()
        w.group = nil
        w:event("GROUP_LEFT", 1, "A")
        w:set("bannersEnabled", enabled)
        setCombat(w, true)
        w:buffs()
        setCombat(w, false)
        w:set("bannersEnabled", true)
        expect(w.markers, "PARTY D3:" .. id .. ":0")
        expect(w.warnings, ownBanner)
        w.group = "PARTY"
        w:event("GROUP_JOINED", 1, "A")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, "PARTY " .. hold)
        expect(w.markers, "PARTY D3:" .. id .. ":0")
        expect(w.warnings, ownBanner)
    end
end)

test("Done expires when group text and banners are off after a mixed Hold", function()
    local w = new()
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    w:set("partyChat", false)
    w:set("sendBanner", false)
    w:nextFrame()
    w:buffs()
    w:advance(8)
    expect(w.chat, "PARTY " .. hold)
    expect(w.markers, "PARTY D3:" .. id .. ":0")
    w:set("sendBanner", true)
    expect(w.markers, "PARTY D3:" .. id .. ":0")
    w:set("partyChat", true)
    w:advance(8)
    expect(w.chat, "PARTY " .. hold)
    assert(#w.markers == 1)
end)

for _, locked in ipairs({ true, secret }) do
    local state = locked == true and "locked" or "unreadable"
    test("ordinary Done distinguishes a chat route that is " .. state, function()
        local w = new()
        w:buffs(w:drink())
        local first = w.markers[1]
        local id = assert(first:match("^PARTY D3:(%x+):0$"))
        w.locked = locked
        w:nextFrame()
        w:buffs()
        expect(w.chat, "PARTY " .. hold)
        expect(w.markers, first)
        assert(w.blockedCalls == 0)

        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, "PARTY " .. hold, locked == secret and w.group .. " " .. done or nil)
        expect(w.markers, first, locked == secret and "PARTY F1:" .. id or nil)
        assert(w.blockedCalls == 0)
    end)
end

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test(channel .. " keeps a secret finish payload out of addon chat", function()
        local restrictedPayload
        local w = new({ partyChat = false, raidChat = false }, function(world)
            world.group = channel
            local isSecret = world.api.issecretvalue
            world.api.issecretvalue = function(value)
                return isSecret(value) or (restrictedPayload ~= nil and value == restrictedPayload)
            end
        end)
        w:buffs(w:drink())
        local first = assert(w.markers[1])
        local id = assert(first:match(" D3:(%x+):0$"))
        restrictedPayload = "F1:" .. id
        local attempts = 0
        w.markerFailure = function()
            attempts = attempts + 1
            return w.api.Enum.SendAddonMessageResult.GeneralError
        end

        w:nextFrame()
        w:buffs()
        assert(attempts == 0)
        expect(w.markers, first)
        expect(w.chat)

        w:set("dungeons", false)
        expect(w.chat)
        assert(attempts == 0)
    end)

    test(channel .. " keeps ordinary chat when an addon send fails", function()
        for _, rejected in ipairs({ "D3", "F1" }) do
            local message = holdPrefix .. "Ready to pull."
            local w = new({ message = message, doneMessage = message, shareDone = rejected == "F1" },
                function(world) world.group = channel end)
            local failure = w.api.Enum.SendAddonMessageResult.GeneralError
            local attempts = client.captureSends(w, rejected == "D3" and { failure } or { 0, failure })

            w:buffs(w:drink())
            w:nextFrame()
            w:buffs()
            expect(w.chat, channel .. " " .. message, channel .. " " .. message)
            expect(w.warnings, ownBanner, miraDone)
            expect(w.sounds, 8959)
            local id = assert(attempts[1]:match("^" .. channel .. " D3:(%x+):0$"))
            if rejected == "D3" then
                expect(attempts, channel .. " D3:" .. id .. ":0")
                expect(w.markers)
            else
                expect(attempts, channel .. " D3:" .. id .. ":0", channel .. " F1:" .. id)
                expect(w.markers, attempts[1])
            end
        end
    end)

    for _, code in ipairs({ 3, 8, 9, 11, 999 }) do
        test(channel .. " handles addon send result " .. code .. " on Hold and Done", function()
            local w = new({ partyChat = false, raidChat = false }, function(world) world.group = channel end)
            local comms = w.addon.comms
            local expected = code ~= w.api.Enum.SendAddonMessageResult.AddOnMessageLockdown and code or nil
            w.markerFailure = function() return code end
            local delivery, result = comms.hold(channel)
            assert(result == expected and (not delivery or not delivery.marker))
            w.markerFailure = nil
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            delivery, result = comms.hold(channel)
            assert(delivery.marker and result == 0)
            w.markerFailure = function() return code end
            local sent
            sent, result = comms.done(delivery, channel)
            assert(not sent and result == code)
            expect(w.chat)
        end)

        test(channel .. " retries eligible Holds but never Done for send result " .. code, function()
            for _, kind in ipairs({ "D3", "F1" }) do
                local w = new({ partyChat = false, raidChat = false, ownDone = false, shareDone = kind == "F1" },
                    function(world) world.group = channel end)
                local attempts = client.captureSends(w, kind == "D3" and { code, code } or { 0, code, code })
                w:buffs(w:drink())
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                w:nextFrame()
                w:buffs()
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                w:advance(10)
                local id = assert(attempts[1]:match("^" .. channel .. " D3:(%x+):0$"))
                local start, finish = channel .. " D3:" .. id .. ":0", channel .. " F1:" .. id
                if kind == "D3" then
                    expect(attempts, start, (code == 3 or code == 8 or code == 11) and start or nil)
                else
                    expect(attempts, start, finish)
                end
                expect(w.chat)
                expect(w.warnings, ownBanner)
            end
        end)
    end
end

test("throttled public Holds retry the same marker next frame without repeating chat or the local banner", function()
    for _, code in ipairs({ 3, 8 }) do
        local w = new()
        local attempts = client.captureSends(w, { code })
        w:buffs(w:drink())
        local payload = assert(attempts[1])
        local id = assert(payload:match("^PARTY D3:(%x+):0$"))
        expect(attempts, payload)
        expect(w.markers)
        w:nextFrame()
        expect(attempts, payload, payload)
        expect(attempts.times, 0, w.now)
        expect(w.chat, "PARTY " .. hold)
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
        expect(w.sounds, 8959)
        w:event("PLAYER_STARTED_MOVING")
        expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
        expect(w.markers, payload, "PARTY F1:" .. id)
    end
end)

test("a successful instance banner-only retry retains the same finish ID", function()
    local w = categoryClient(nil, "PARTY", { partyChat = false })
    w.zone = "party"
    w:event("GROUP_JOINED", 2, "Instance")
    local attempts = client.captureSends(w, { 8 })
    w:buffs(w:drink())
    local id = assert(attempts[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
    expect(w.warnings, ownBanner)
    w:advance(1)
    expect(w.warnings, ownBanner)
    w:nextFrame()
    w:event("PLAYER_STARTED_MOVING")
    local first, finish = "INSTANCE_CHAT D3:" .. id .. ":0", "INSTANCE_CHAT F1:" .. id
    expect(attempts, first, first, finish)
    expect(w.markers, first, finish)
    expect(w.chat)
end)

test("a failed Hold stops after at most one throttle retry", function()
    for _, code in ipairs({ 3, 8, 2, 5, 9, 11, 999 }) do
        local w = new({ partyChat = false, ownDone = false, shareDone = false })
        local attempts = client.captureSends(w, { code, code })
        w:buffs(w:drink())
        w:advance(4)
        assert(#attempts == ((code == 3 or code == 8) and 2 or 1))
        w:event("PLAYER_STARTED_MOVING")
        w:advance(4)
        assert(#attempts == ((code == 3 or code == 8) and 2 or 1))
        expect(w.markers)
        expect(w.chat)
        expect(w.warnings, ownBanner)
    end
end)

test("a throttled Hold cannot retry after the meal ends or the audience changes", function()
    for _, cancel in ipairs({
        function(w) w:buffs() end,
        function(w) w.auras = {} end,
        function(w)
            w.roster.party1 = { "Nox" }
            w:event("GROUP_ROSTER_UPDATE")
            w.roster.party1 = { "Lin" }
        end,
        function(w)
            w:event("GROUP_LEFT", 1, "Home-A")
            w:event("GROUP_JOINED", 1, "Home-B")
        end,
        function(w) w.locked = true end,
        function(w) w:event("LOADING_SCREEN_ENABLED") end,
    }) do
        for _, code in ipairs({ 3, 8 }) do
            local w = new({ partyChat = false, ownDone = false, shareDone = false })
            local attempts = client.captureSends(w, { code })
            w:event("GROUP_JOINED", 1, "Home-A")
            w:buffs(w:drink())
            cancel(w)
            w:advance(2)
            assert(#attempts == 1)
            expect(w.markers)
            expect(w.warnings, ownBanner)
        end
    end
end)

test("only incoming Holds use the sender interval through its expiry", function()
    local w = new()
    local warning = "Hold the pull, Lin is eating/drinking."
    w:receive("D3:a1", "Lin")
    w:advance(9.5)
    w:receive("F1:a1", "Lin")
    w:receive("D3:a2", "Lin")
    expect(w.warnings, warning, linDone)
    w:advance(0.5)
    w:receive("F1:a1", "Lin")
    w:receive("D3:a2", "Lin")
    expect(w.warnings, warning, linDone, warning)
    w:advance(10)
    w:receive("F1:a2", "Lin")
    w:receive("D3:a3", "Lin")
    expect(w.warnings, warning, linDone, warning, linDone, warning)
    expect(w.sounds, 8959, 8959, 8959)
end)

test("incoming Done shows once and silently at 2 and 9.5 seconds after Hold", function()
    local warning = "Hold the pull, Lin is eating/drinking."
    for _, elapsed in ipairs({ 2, 9.5 }) do
        local w = new(nil, function(world)
            world.api.C_EventUtils.IsEventValid = function(event)
                return event ~= "CHAT_MSG_PARTY" and event ~= "CHAT_MSG_RAID"
            end
        end)
        assert(not w.frame.events.CHAT_MSG_PARTY and not w.frame.events.CHAT_MSG_RAID)
        w:receive("D3:a1", "Lin")
        expect(w.warnings, warning)
        w:advance(elapsed)
        w:receive("F1:a1", "LIN")
        expect(w.warnings, warning, linDone)
        w:receive("F1:a1", "Lin")
        expect(w.warnings, warning, linDone)
        expect(w.sounds, 8959)
    end
end)

test("an incoming Done inside the Hold interval displays once during combat", function()
    local w = new()
    local warning = "Hold the pull, Lin is eating/drinking."
    w:receive("D3:a1", "Lin")
    w:advance(2)
    setCombat(w, true)
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning, linDone)
    setCombat(w, false)
    expect(w.warnings, warning, linDone)
    w:receive("F1:a1", "Lin")
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, warning, linDone)

    w:advance(8)
    w:receive("D3:a2", "Lin")
    w:advance(10)
    setCombat(w, true)
    w:receive("F1:a2", "Lin")
    setCombat(w, false)
    w:receive("D3:a3", "Lin")
    expect(w.warnings, warning, linDone, warning, linDone, warning)
    expect(w.sounds, 8959, 8959, 8959)
end)

test("current and legacy Hold markers show the same plain banner", function()
    for _, payload in ipairs({ "D3:a1", "D2:a1:0", "D2:a1:5", "D3:a1:0", "D3:a1:3600" }) do
        local w = new()
        w:receive(payload, "Lin")
        expect(w.warnings, "Hold the pull, Lin is eating/drinking.")
        expect(w.sounds, 8959)
        expect(w.printed)
    end
end)

test("Done, Interrupted and Out of mana banners follow the viewer's surname preference", function()
    for _, showSurname in ipairs({ false, true }) do
        local w = new()
        w.regionalNames, w.showSurname = true, showSurname
        local name = showSurname and "Paz Other" or "Paz"
        w:receive("F2:a1", "Paz Other")
        w:receive("I2:a2", "Paz Other")
        w:receive("M1:a3", "Paz Other")
        expect(w.warnings, name .. " is done eating/drinking, ready.",
            name .. "'s break was interrupted, back in the fight.", name .. " is out of mana.")
    end
end)

test("ineligible incoming payloads leave the sender interval available", function()
    local w = new()
    w:receive("D3:a1:3601", "Lin")
    w:receive("F1:a1", "Lin")
    w:receive("D3:a1", "Lin", "RAID")
    expect(w.warnings)
    expect(w.sounds)
    w:receive("D3:a1", "Lin")
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds, 8959)
end)

for _, row in ipairs(zoneCases) do
    local zone, _, channel, _, toggle = unpack(row)
    test("recipient zone " .. toggle .. " gates incoming Hold and Done", function()
        local warning = "Hold the pull, Lin is eating/drinking."
        for _, renderer in ipairs({ true, false }) do
            local w = new(nil, function(world)
                world.zone, world.group = zone, channel
                if not renderer then world.api.RaidWarningUtil = nil end
            end)
            local messages = renderer and w.warnings or w.printed
            local unused = renderer and w.printed or w.warnings
            local line = renderer and "%s" or noticePrefix .. "%s|r"
            w:receive("D3:a1", "Lin")
            w:advance(10)
            w:receive("F1:a1", "Lin")
            expect(messages, line:format(warning), line:format(linDone))
            expect(w.sounds, 8959)

            w:advance(10)
            w:receive("D3:a2", "Lin")
            expect(messages, line:format(warning), line:format(linDone), line:format(warning))
            w:set(toggle, false)
            w:receive("F1:a2", "Lin")
            w:advance(10)
            w:receive("D3:a3", "Lin")
            w:receive("F1:a3", "Lin")
            expect(messages, line:format(warning), line:format(linDone), line:format(warning))
            expect(unused)
            expect(w.sounds, 8959, 8959)
        end
    end)
end

test("recipient discards a Done received in a disabled zone during combat", function()
    local w = new({ bannerDungeons = false })
    local warning = "Hold the pull, Lin is eating/drinking."
    w:receive("D3:a1", "Lin")
    setCombat(w, true)
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "party"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)
    setCombat(w, false)
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)
    expect(w.sounds, 8959)
end)

test("recipient Done requires the displayed Hold's sender, route and ID", function()
    local w = new()
    local warning = "Hold the pull, Lin is eating/drinking."
    w:receive("F1:a1", "Lin")
    expect(w.warnings)
    w:receive("D3:A1", "LIN")
    w:advance(61)
    w:receive("F1:a1", "Paz Other")
    w:receive("F1:b1", "Lin")
    w.group = "RAID"
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)
    w.group = "PARTY"
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning, linDone)
    expect(w.sounds, 8959)
end)

test("a new Hold in combat replaces the previous Hold and only its Done displays", function()
    local w = new()
    local warning = "Hold the pull, Lin is eating/drinking."
    w:receive("D3:a1", "Lin")
    w:advance(10)
    setCombat(w, true)
    w:receive("D3:b1", "Lin")
    expect(w.warnings, warning, warning)
    w:receive("F1:b1", "Lin")
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning, warning, linDone)
    setCombat(w, false)
    expect(w.warnings, warning, warning, linDone)
    expect(w.sounds, 8959, 8959)
    w:advance(10)
    w:receive("D3:b2", "Lin")
    w:advance(10)
    w:receive("F1:b2", "Lin")
    expect(w.warnings, warning, warning, linDone, warning, linDone)
    expect(w.sounds, 8959, 8959, 8959)
end)

test("recipient fallback arms Done only when it prints the Hold", function()
    local w = new()
    local printMessage = w.api.print
    w.api.RaidWarningUtil, w.api.print = nil, false
    w:receive("D3:a1", "Lin")
    expect(w.sounds)
    w.api.print = printMessage
    w:receive("F1:a1", "Lin")
    expect(w.printed)
    w:receive("D3:a1", "Lin")
    w:advance(10)
    w:receive("F1:a1", "Lin")
    expect(w.printed, noticePrefix .. "Hold the pull, Lin is eating/drinking.|r", noticePrefix .. linDone .. "|r")
    expect(w.sounds, 8959)
end)

test("recipients see each sender's Done once during combat", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    w:advance(10)
    w.combat = true
    w:receive("F1:a1", "Lin")
    w.combat = false
    w:advance(3)
    w:receive("D3:b1", "LIN")
    w:receive("D3:b1", "Paz Other")
    w:advance(10)
    w.combat = true
    w:receive("F1:b1", "LIN")
    w:receive("F1:b1", "Paz Other")
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    w:receive("F1:b1", "Lin")
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.", linDone, "Hold the pull, Lin is eating/drinking.",
        "Hold the pull, Paz Other is eating/drinking.", linDone, "Paz Other is done eating/drinking, ready.")
    expect(w.sounds, 8959, 8959, 8959)
end)

local function prepareCombatDone(channel)
    local function join(w)
        w.group, w.zone = channel, channel == "RAID" and "raid" or "party"
    end
    local sender = new({ partyChat = false, raidChat = false }, join)
    local peer = new({ partyChat = false, raidChat = false }, function(w)
        join(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull, Mira is eating/drinking."
    sender:buffs(sender:drink())
    local start, id = sender.markers[1]:match("^" .. channel .. " (D3:(%x+):0)$")
    assert(start)
    peer:receive(start, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)

    peer:advance(10)
    sender:advance(10)
    peer.combat = true
    peer:event("PLAYER_REGEN_DISABLED")
    sender:buffs()
    sender.combat = true
    sender:event("PLAYER_REGEN_DISABLED")
    local finish = "F1:" .. id
    expect(sender.markers, channel .. " " .. start, channel .. " " .. finish)
    expect(sender.chat)
    peer:receive("F1:bad", "Outsider")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)
    return peer, warning, finish, sender
end

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test("a new " .. channel .. " break during combat ignores a repeated Done", function()
        local peer, warning, finish, sender = prepareCombatDone(channel)
        peer:receive(finish, "Mira")
        expect(peer.warnings, warning, miraDone)
        setCombat(sender, false)
        sender:nextFrame()
        sender:buffs(sender:drink(2))
        local nextHold = assert(sender.markers[3]:match("^" .. channel .. " (D3:%x+:0)$"))
        peer:receive(nextHold, "Mira")
        peer:receive(finish, "Mira")
        expect(peer.warnings, warning, miraDone, warning)
        setCombat(peer, false)
        expect(peer.warnings, warning, miraDone, warning)
        expect(peer.sounds, 8959, 8959)
    end)

    test("recipient combat " .. channel .. " shows Done once before combat ends", function()
        local peer, warning, finish = prepareCombatDone(channel)
        peer:receive(finish, "Mira")
        expect(peer.warnings, warning, miraDone)
        local senderWarning = "Hold the pull, Lin is eating/drinking."
        peer:buffs(peer:drink())
        expect(peer.markers)
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning, miraDone, senderWarning)
        assert(#peer.markers == 1 and peer.markers[1]:match("^" .. channel .. " D3:%x+:0$"))

        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning, miraDone, senderWarning)
        expect(peer.sounds, 8959, 8959)
        expect(peer.printed)
    end)
end

test("recipient combat honors current settings when Done arrives", function()
    for _, toggle in ipairs({ "enabled", "bannersEnabled", "showBanners", "bannerDungeons", "bannerOpenWorld" }) do
        local peer, warning, finish = prepareCombatDone("PARTY")
        if toggle == "bannerOpenWorld" then peer.zone = "none" end
        peer:set(toggle, false)
        peer:receive(finish, "Mira")
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        peer:set(toggle, true)
        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning)
        expect(peer.sounds, 8959)
        expect(peer.printed)
    end
end)

test("recipient combat discards Done when the sender or route changes before delivery", function()
    for _, change in ipairs({ "roster", "route" }) do
        local peer, warning, finish = prepareCombatDone("PARTY")
        if change == "roster" then peer.roster.party1 = { "Nox" } else peer.group = "RAID" end
        peer:receive(finish, "Mira")
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        peer.roster.party1, peer.group = { "Mira" }, "PARTY"
        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning)
        expect(peer.sounds, 8959)
    end
end)

test("unknown sender identities and malformed markers stay quiet", function()
    local w = new(nil, function(clientWorld) clientWorld.prefixResult = 1 end)
    local placeholder = w.api.UNKNOWNOBJECT
    for _, sender in ipairs({ "Mira", "Outsider", "Lin-Elsewhere", placeholder, "", " " }) do
        w:receive("D3:ab:5", sender)
    end
    for _, payload in ipairs({ "D4:ab:5", "D2:ab", "D2:ab:3601", "D3:ab:3601", "D3:ab:00001",
        "D3:ab:", "D3:ab:-1", "D3:ab:5:1", "F3:ab", "D3:zz", "D3:zz:5", secret }) do
        w:receive(payload, "Lin")
    end
    w:receive("D3:ab:5", "Lin", "RAID")
    w:receive("D3:ab:5", "Lin", "PARTY", "WrongPrefix")
    w.roster.party1 = { placeholder }
    w:receive("D3:ab:5", placeholder)
    w.roster.party1 = {}
    w:receive("D3:ab:5", "Lin")
    expect(w.warnings)
    expect(w.sounds)
    w.roster.party1 = { "Unknown", "" }
    w:receive("D3:ab:5", "Unknown")
    assert(#w.warnings == 1 and #w.sounds == 1)
end)

test("a new drink during lockdown replaces a pending raid Done with its own Hold", function()
    local w = new({ sendBanner = false }, function(clientWorld)
        clientWorld.group = "RAID"
    end)
    w:buffs(w:drink())
    w:advance(1)
    w.locked = true
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    w:advance(1)
    w:buffs(w:drink(7))
    expect(w.chat, "RAID " .. hold)
    assert(w.blockedCalls == 0)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "RAID " .. hold, "RAID " .. hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, "RAID " .. hold, "RAID " .. hold, "RAID " .. done)
    w:buffs()
    w:advance(6)
    expect(w.chat, "RAID " .. hold, "RAID " .. hold, "RAID " .. done)
    expect(w.markers)
end)

test("raid Hold and Done both send when their configured text matches across reload", function()
    local text = holdPrefix .. "Meal update."
    local message = "RAID " .. text
    local db = { sendBanner = false, message = text, doneMessage = text }
    local w = new(db, function(world) world.group = "RAID" end)
    w:buffs(w:drink(1, 30))
    w:buffs(w:drink(1, 30))
    w:advance(0.25)
    expect(w.chat, message)
    w:event("PLAYER_LOGOUT")

    local serverNow = w.serverNow
    w = new(client.copySave(db), function(world)
        world.group = "RAID"
        world.now, world.serverNow, world.reloading = 0.25, serverNow, true
        world.auras = { world:drink(1, 30) }
    end)
    w:event("UNIT_AURA", "player", { isFullUpdate = true })
    expect(w.chat)
    w:nextFrame()
    w:buffs()
    expect(w.chat, message)
    w:buffs()
    w:advance(6)
    expect(w.chat, message)
    expect(w.markers)
end)


test("minimap hover ends after combat when another addon uses its own tooltip", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local launcher = w.api.LibStub("LibDataBroker-1.1"):GetDataObjectByName("HoldThePull")
    icon:GetScript("OnEnter")(icon)
    assert(minimap.tooltip:IsOwned(icon) and minimap.tooltip:IsShown())
    launcher.OnTooltipShow({ AddLine = function() end, IsOwned = function() return false end })
    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    assert(minimap.tooltip:IsShown())
    setCombat(w, false)
    assert(not minimap.tooltip:IsShown())
end)

test("default alerts send Hold and both banners immediately and announce the finish once", function()
    for _, finish in ipairs({ "expiry", "early loss", "combat" }) do
        local w = client.new()
        local attempts = client.captureSends(w, {})
        w:buffs(w:drink(1, 5))
        expect(w.chat, "PARTY " .. hold)
        expect(w.chatSentAt, 0)
        expect(attempts.times, 0)
        assert(attempts[1]:match("^PARTY D3:%x+:0$"))
        expect(w.warnings, "Hold the pull, Mira is eating/drinking.")
        local at = finish == "expiry" and 5 or 2
        w:advance(at)
        if finish == "combat" then
            w.aurasSecret = true
            setCombat(w, true)
        elseif finish == "early loss" then
            w:buffs()
        end
        local message = finish == "combat" and "Break interrupted, back in the fight." or done
        expect(w.chat, "PARTY " .. hold, "PARTY " .. message)
        expect(w.chatSentAt, 0, at)
        w:buffs()
        w:advance(3)
        expect(w.chatSentAt, 0, at)
        expect(w.warnings, ownBanner, finish == "combat" and miraInterrupted or miraDone)
    end
end)

local function installPartyFrames(w)
    local function noop() end
    local function visible() return true end
    local members, buttons, driver = {}, {}
    w.roles = { player = "HEALER", party1 = "TANK", party2 = "HEALER" }
    local function occupied(self) return w.roster[self.unit] ~= nil end
    for i, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
        members[i] = { unit = unit, IsVisible = occupied }
        members[i].roleIcon = members[i]
    end
    w.api.CompactPartyFrame = { memberUnitFrames = members, HookScript = noop, IsVisible = visible }
    w.api.EditModeManagerFrame = { ArePartyFramesForcedShown = function() return false end }
    w.api.hooksecurefunc = function(frame, method, after) frame[method] = after end
    w.api.RegisterStateDriver = function(frame, state, condition)
        assert(not driver and frame.template == "SecureFrameTemplate")
        assert(state == "visibility" and condition == "[combat] hide; show")
        driver = frame
    end
    w.api.UnitGroupRolesAssigned = function(unit) return w.roles[unit] end
    w.api.MenuUtil = { CreateContextMenu = function(owner, build)
        w.menu = {}
        build(owner, { CreateTitle = noop, CreateButton = function(_, label, choose) w.menu[label] = choose end })
    end }
    local function show(self) self.shown = true end
    local function hide(self) self.shown = false end
    local function isVisible(self) return self.shown and not (driver and self.parent == driver and w.combat) end
    local function setTexture(self, texture) self.texture = texture end
    function w:marker(row)
        local member = self.api.CompactPartyFrame.memberUnitFrames[row]
        local icon = member.picture or member.button
        return icon and isVisible(icon) and tonumber(icon.texture:match("UI%-RaidTargetingIcon_(%d+)$"))
    end
    w.api.CreateFrame = function(kind, _, parent, template)
        if kind == "Frame" then
            return { template = template, SetFrameStrata = noop, SetAllPoints = noop,
                CreateTexture = function(layer)
                    return { parent = layer, SetTexture = setTexture, Show = show, Hide = hide,
                        SetSize = function(self, width, height) self.width, self.height = width, height end,
                        SetPoint = function(self, point, roleIcon, ...)
                            roleIcon.picture = self
                            self.anchor = { point, ... }
                        end }
                end }
        end
        assert(kind == "Button" and template == "SecureActionButtonTemplate")
        local attributes, clicks = {}, {}
        return {
            SetPoint = function(self, _, member) buttons[member.unit], member.button = self, self end,
            parent = parent, SetFrameStrata = noop, SetSize = noop, SetNormalTexture = setTexture,
            RegisterForClicks = function(_, ...)
                for _, click in ipairs({ ... }) do clicks[click] = true end
            end,
            SetScript = function(self, name, fn) self[name] = fn end,
            Click = function(self, mouseButton)
                if not isVisible(self) then return false end
                assert(clicks[mouseButton .. "Up"] or clicks.AnyUp)
                self:PostClick(mouseButton)
                return true
            end,
            Show = show, Hide = hide,
            IsShown = function(self) return self.shown end,
            SetAttribute = function(_, key, value) attributes[key] = value end,
            GetAttribute = function(_, key) return attributes[key] end,
        }
    end
    return buttons
end

local function markedParty()
    local w = new()
    local buttons = installPartyFrames(w)
    w:set("tankHealerMarks", true)
    return w, buttons
end

test("party marks offer both healers and the tank a left click that replaces an existing mark", function()
    local _, icons = markedParty()
    for unit, marker in pairs({ player = 4, party1 = 6, party2 = 4 }) do
        local icon = icons[unit]
        assert(icon.shown and icon:GetAttribute("unit") == unit and icon:GetAttribute("marker") == marker)
        assert(icon:GetAttribute("type1") == "raidtarget" and icon:GetAttribute("action") == "set")
    end
    icons.party1:Click("LeftButton")
    assert(not icons.party1.shown and icons.player.shown and icons.party2.shown)
end)

test("party markers use their own locations and can stay visible after a click", function()
    local w, icons = markedParty()
    w:set("breaksEnabled", false)
    w:set("bannersEnabled", false)
    w:set("markOpenWorld", false)
    assert(not icons.player.shown and not icons.party1.shown)
    w.zone = "party"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    assert(icons.player.shown and icons.party1.shown)
    w:set("markDungeons", false)
    assert(not icons.player.shown and not icons.party1.shown)
    w:set("markDungeons", true)
    w:set("keepMarkIcons", true)
    assert(icons.party1:Click("LeftButton"))
    assert(icons.party1.shown and w:marker(2) == 6)
end)

test("party marks stay hidden when a member leaves and return after leaving and rejoining", function()
    local w, icons = markedParty()
    icons.player:Click("RightButton")
    assert(icons.player.shown)
    w.menu["Hide this icon"]()
    assert(not icons.player.shown and not w:marker(1) and icons.party1.shown and icons.party2.shown)
    local healer = w.roster.party2
    w.roster.party2, w.roles.party2 = nil, nil
    w:event("GROUP_ROSTER_UPDATE")
    assert(not icons.player.shown and icons.party1.shown and not icons.party2.shown)
    icons.party1:Click("RightButton")
    w.menu["Hide all icons"]()
    assert(not icons.player.shown and not icons.party1.shown)
    w.group = nil
    w:event("GROUP_LEFT", w.api.LE_PARTY_CATEGORY_HOME)
    w.group, w.roster.party2, w.roles.party2 = "PARTY", healer, "HEALER"
    w:event("GROUP_JOINED", w.api.LE_PARTY_CATEGORY_HOME)
    w:event("GROUP_ROSTER_UPDATE")
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
end)

test("party marks toggle with /htp marks and return with Show in Settings", function()
    local w, icons = markedParty()
    local slash = w.api.SlashCmdList.HTP
    slash("marks")
    assert(not icons.player.shown and not icons.party1.shown and not icons.party2.shown)
    slash("marks")
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
    icons.party2:Click("RightButton")
    w.menu["Hide all icons"]()
    assert(not icons.player.shown and not icons.party1.shown and not icons.party2.shown)
    settings.findRow(w.option, restoreLabel).buttonClick()
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
    icons.player:Click("LeftButton")
    for _, icon in ipairs({ icons.party1, icons.party2 }) do
        icon:Click("RightButton")
        w.menu["Hide this icon"]()
    end
    assert(not icons.player.shown and not icons.party1.shown and not icons.party2.shown)
    slash("marks")
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
end)

test("party marks tell players to enable the feature before using /htp marks", function()
    local w = new()
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed, noticePrefix .. "Turn on Tank & Healer Markers in Settings first.|r")
    local party, icons = markedParty()
    party:set("enabled", false)
    party.api.SlashCmdList.HTP("marks")
    expect(party.printed, noticePrefix .. "Type /htp toggle to resume first.|r")
    party.group = nil
    party:set("enabled", true)
    party.api.SlashCmdList.HTP("marks")
    assert(party.printed[2] == noticePrefix .. "/htp marks works only in a party. In raids, icons show roles.|r")
    party.group = "PARTY"
    party:event("GROUP_ROSTER_UPDATE")
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
end)

test("a clicked party marker stays hidden through role and roster updates until combat ends", function()
    local w, icons = markedParty()
    assert(icons.party1:Click("LeftButton"))
    assert(not w:marker(2))
    setCombat(w, true)
    w.roles.party2 = "DAMAGER"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(not w:marker(2))
    assert(not w:marker(3))
    w:event("GROUP_ROSTER_UPDATE")
    assert(not w:marker(2))
    setCombat(w, false)
    assert(w:marker(2) == 6 and icons.party1.shown)
end)

test("party marks update when roles change during combat", function()
    local w, icons = markedParty()
    setCombat(w, true)
    w.roles.party1, w.roles.party2 = "HEALER", "DAMAGER"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(w:marker(2) == 4 and not w:marker(3))
    assert(not icons.party1:Click("LeftButton"))
    setCombat(w, false)
    assert(icons.player.shown and icons.party1.shown and not icons.party2.shown)
    assert(icons.party1:GetAttribute("marker") == 4 and w:marker(2) == 4 and not w:marker(3))
end)

test("party marks are ready for the first dungeon fight with open world markers off", function()
    local w = new({ tankHealerMarks = true, markOpenWorld = false }, nil, function(world, loaded)
        installPartyFrames(world)
        loaded()
    end)
    local members = w.api.CompactPartyFrame.memberUnitFrames
    for _, member in ipairs(members) do
        local picture = member.picture
        assert(picture and not picture.shown and picture.width > 0 and picture.height == picture.width)
        expect(picture.anchor, "TOP", "BOTTOM", 0, -2)
    end
    w:event("PLAYER_LOGIN")
    w:event("PLAYER_ENTERING_WORLD", true, false)
    w.zone = "party"
    setCombat(w, true)
    w:event("PLAYER_ENTERING_WORLD", false, false)
    assert(w:marker(2) == 6 and w:marker(3) == 4)
    setCombat(w, false)
    assert(members[2].button:Click("LeftButton"))
end)

test("party marks show a healer who joins during combat", function()
    local w = markedParty()
    local slot = w.api.CompactPartyFrame.memberUnitFrames[4]
    local picture = slot.roleIcon.picture
    assert(not slot:IsVisible() and picture and not picture.shown)
    expect(picture.anchor, "TOP", "BOTTOM", 0, -2)
    setCombat(w, true)
    assert(not w:marker(4))
    w.roster.party3, w.roles.party3 = { "Kai" }, "HEALER"
    w.api.CompactPartyFrame:RefreshMembers()
    assert(picture.shown and w:marker(4) == 4)
end)

test("party marks follow the new rows after a reshuffle during combat", function()
    local w = markedParty()
    local party = w.api.CompactPartyFrame
    local rows = party.memberUnitFrames
    setCombat(w, true)
    w:event("GROUP_ROSTER_UPDATE")
    rows[2].unit, rows[3].unit = "party2", "party1"
    party:RefreshMembers()
    assert(w:marker(2) == 4 and w:marker(3) == 6)
    setCombat(w, false)
    assert(rows[2].button:GetAttribute("unit") == "party2" and rows[2].button:GetAttribute("marker") == 4)
end)

test("party marks pause clicks and /htp marks during combat and accept clicks again afterward", function()
    local w, icons = markedParty()
    setCombat(w, true)
    assert(w:marker(2) == 6)
    assert(not icons.party1:Click("LeftButton"))
    assert(not icons.party1:Click("RightButton"))
    assert(not w.menu)
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed, noticePrefix .. "Wait until combat ends, then try again.|r")
    setCombat(w, false)
    assert(w:marker(2) == 6 and icons.party1:Click("LeftButton"))
    assert(not w:marker(2) and not icons.party1.shown)
end)

test("party marks use the assigned role of each party token", function()
    local w = new()
    local roles = { player = "HEALER", party1 = "TANK", party2 = "NONE", party3 = "TANK", party4 = "HEALER" }
    w.api.UnitGroupRolesAssigned = function(unit) return assert(roles[unit]) end
    local markerFor = w.addon.partyMarks.markerFor
    assert(markerFor("player") == 4 and markerFor("party4") == 4)
    assert(markerFor("party1") == 6 and markerFor("party3") == 6)
    assert(markerFor("party2") == nil)
    for id = 1, 8 do
        w:set("tankMarker", id)
        w:set("healerMarker", 9 - id)
        assert(markerFor("party1") == id and markerFor("player") == 9 - id)
    end
    w:event("PLAYER_LOGOUT")
    local reloaded = new(client.copySave(w.api.HoldThePullDB), function(world) world.reloading = true end)
    reloaded.api.UnitGroupRolesAssigned = w.api.UnitGroupRolesAssigned
    local saved = reloaded.option.settings
    assert(saved.tankMarker:GetValue() == 8 and saved.healerMarker:GetValue() == 1)
    markerFor = reloaded.addon.partyMarks.markerFor
    assert(markerFor("party1") == 8 and markerFor("player") == 1)
end)

test("raid icons follow the current assigned roles of all tanks and healers", function()
    local w = new()
    local roles = { raid1 = "TANK", raid2 = "NONE", raid3 = "HEALER", raid19 = "TANK", raid40 = "HEALER" }
    w.api.UnitGroupRolesAssigned = function(unit) return assert(roles[unit]) end
    local markerFor = w.addon.partyMarks.markerFor
    assert(markerFor("raid1", true) == 6 and markerFor("raid19", true) == 6)
    assert(markerFor("raid3", true) == 4 and markerFor("raid40", true) == 4)
    assert(markerFor("raid2", true) == nil)
    roles.raid1, roles.raid3 = roles.raid3, roles.raid1
    assert(markerFor("raid1", true) == 4 and markerFor("raid3", true) == 6)
    w:set("tankMarker", 2)
    assert(markerFor("raid3", true) == 2 and markerFor("raid1", true) == 4)
    w:set("healerMarker", 2)
    assert(markerFor("raid3", true) == 2 and markerFor("raid1", true) == 2)
end)

local function raidFrame(w, roles)
    local function noop() end
    local function visible() return true end
    local member = { unit = "raid2", groupType = 1, IsVisible = visible }
    local icon = { SetPoint = noop, SetSize = noop, Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetTexture = function(self, texture) self.texture = texture end }
    local layer = {
        CreateTexture = function() return icon end,
        SetAllPoints = noop, SetFrameStrata = noop, SetFrameLevel = noop,
        SetShown = function(self, shown) self.shown = shown end,
        IsShown = function(self) return self.shown end,
        Hide = function(self) self.shown = false end,
    }
    w.api.CreateFrame = function(kind) assert(kind == "Frame") return layer end
    w.api.hooksecurefunc = function(frame, method, after) frame[method] = after end
    w.api.CompactRaidGroupTypeEnum = { Raid = 1 }
    w.api.UnitGroupRolesAssigned = function(unit) return assert(roles[unit]) end
    w.api.CompactRaidFrameContainer = {
        GetFrameStrata = function() return "MEDIUM" end, GetFrameLevel = function() return 1 end,
        IsVisible = visible, HookScript = noop,
        ApplyToFrames = function(_, kind, apply) assert(kind == "normal") apply(member) end,
    }
    w.group, w.zone = "RAID", "raid"
    w:event("GROUP_ROSTER_UPDATE")
    return layer, icon, member
end

test("raid frame markers follow the location even in an open world raid group", function()
    local w = new({ tankHealerMarks = true, showMarksInRaids = false })
    local layer, icon = raidFrame(w, { raid2 = "TANK" })
    assert(not layer.shown)
    w:set("markRaids", true)
    assert(layer.shown and icon.shown and icon.texture:match("UI%-RaidTargetingIcon_6$"))
    w:set("markOpenWorld", false)
    assert(layer.shown)
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    assert(not layer.shown)
    w:set("markOpenWorld", true)
    assert(layer.shown)
end)

test("raid icons follow new occupants of the same frame during combat", function()
    local w = new({ tankHealerMarks = true })
    local layer, icon, member = raidFrame(w, { raid2 = "DAMAGER", raid3 = "TANK", raid4 = "HEALER" })
    setCombat(w, true)
    member.unit = "raid3"
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(layer.shown and icon.shown and icon.texture:match("UI%-RaidTargetingIcon_6$"))
    member.unit = "raid4"
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(icon.shown and icon.texture:match("UI%-RaidTargetingIcon_4$"))
    member.unit = "raid2"
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(not icon.shown)
end)

test("party marks and raid icons wait until combat ends before accessing compact frames", function()
    local w = new({ tankHealerMarks = true, showMarksInRaids = true })
    local party, raid = false, false
    getmetatable(w.api).__index = function(_, key)
        if key == "CompactPartyFrame" then party = true end
        if key == "CompactRaidFrameContainer" then raid = true end
        return _G[key]
    end
    setCombat(w, true)
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(not party and not raid)
    setCombat(w, false)
    assert(party and raid)
end)

test("a 1.3.0 break reaches the 1.2.2 banner reader without a countdown", function()
    local sender = new()
    sender:buffs(sender:drink())
    local payload = assert(sender.markers[1]:match("^PARTY (.+)$"))
    -- 1.2.2 Comms.lua requires seconds and treats zero as an untimed banner.
    local version, id, seconds = payload:match("^D([23]):(%x+):(%d%d?%d?%d?)$")
    assert(version == "3" and #id <= 32 and seconds == "0")
    local peer = new()
    peer:receive(payload, "Lin")
    expect(peer.warnings, "Hold the pull, Lin is eating/drinking.")
end)

test("combat banners use the chat triggers even with both chat lines off", function()
    local w = new({ announceInterrupted = false, announceOutOfMana = false,
        interruptedSound = true, manaSound = true, holdSound = false })
    w:buffs(w:drink())
    w:nextFrame()
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    setCombat(w, true)
    expect(w.warnings, ownBanner, miraInterrupted)
    assert(w.markers[2] == "PARTY I1:" .. id)
    w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA)
    expect(w.chat, "PARTY " .. hold)
    expect(w.warnings, ownBanner, miraInterrupted, "Mira is out of mana.")
    expect(w.sounds, 8959, 8959)
    assert(#w.markers == 3 and w.markers[3]:match("^PARTY M1:%x+$"))

    local peer = new({ groupHold = false })
    setCombat(peer, true)
    for _, packet in ipairs(w.markers) do peer:receive(packet:match("^PARTY (.+)$"), "Lin") end
    expect(peer.warnings, "Lin's break was interrupted, back in the fight.", "Lin is out of mana.")
    expect(peer.sounds)
end)

test("combat banners can share an interruption without sharing the start", function()
    local w = new({ breaksEnabled = false, shareHold = false, showOwnBanner = false })
    w:buffs(w:drink())
    w:nextFrame()
    setChatRestriction(w, 2)
    setCombat(w, true)
    expect(w.markers)
    w:buffs()
    setCombat(w, false)
    setChatRestriction(w, 0)
    expect(w.markers)
    w:buffs(w:drink(2))
    w:nextFrame()
    setCombat(w, true)
    local payload = assert(w.markers[1]:match("^PARTY (I2:%x+)$"))
    local peer = new()
    setCombat(peer, true)
    peer:receive(payload, "Lin")
    expect(peer.warnings, "Lin's break was interrupted, back in the fight.")
    setCombat(w, false)
    expect(w.chat)
    expect(w.warnings)
    expect(w.markers, "PARTY " .. payload)
    assert(w.blockedCalls == 0)
end)

test("only Out of mana retries a lockdown result without repeating chat or the local banner", function()
    for _, mana in ipairs({ false, true }) do
        local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
        local blocked = w.api.Enum.SendAddonMessageResult.AddOnMessageLockdown
        local attempts = client.captureSends(w, mana and { blocked } or { 0, blocked })
        if not mana then w:buffs(w:drink()) w:nextFrame() end
        setCombat(w, true)
        if mana then w:manaError(insufficientMana) end
        local sent = mana and 0 or 1
        assert(#w.markers == sent and #attempts == sent + 1)
        setChatRestriction(w, 0)
        setCombat(w, false)
        assert(#w.markers == 1 and #attempts == 2)
        if mana then
            assert(w.markers[1]:match("^PARTY M1:%x+$"))
            expect(w.chat, "PARTY " .. outOfMana)
            expect(w.warnings, "Mira is out of mana.")
        else
            expect(w.chat, "PARTY " .. hold, "PARTY Break interrupted, back in the fight.")
            expect(w.warnings, ownBanner, miraInterrupted)
        end
    end
end)

report("Settings and messaging scenarios", 316)
