local client = dofile("tests/client.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local new, expect, hold, done, secret = client.new, client.expect, client.hold, client.done, client.secret
local holdPrefix = "Hold the pull, "
local outOfMana = "Out of mana, need a drink."
local resetLabel = "Reset Active Profile"
local restoreLabel = "Bring Back Hidden Markers on Frames"
local noticePrefix = "|cffFFD100HoldThePull:|r |cffFF9C85"
local retryNotice = noticePrefix .. "Wait until combat ends, then try again.|r"
local editModeNotice = noticePrefix .. "Close Edit Mode, then try again.|r"
local marksPartyOnlyNotice = noticePrefix
    .. "/htp marks works only in a party. In raids, right-click a marker to hide it."
    .. " To bring hidden markers back between fights, click Show on Extras.|r"
local pendingPause = noticePrefix .. "Will pause after combat.|r"
local pausedNotice = noticePrefix
    .. "Paused. If you announced a break in chat, your group can still get a Done or Interrupted chat message.|r"
local ownBanner = "Hold the pull, Mira is eating/drinking."
local miraDone = "Mira is done eating/drinking, ready."
local miraInterrupted = "Mira's break was interrupted, back in the fight."
local linDone = "Lin is done eating/drinking, ready."

local setCombat = client.setCombat
local generator = dofile("tests/generator.lua")
local markerFrames = dofile("tests/marker-frames.lua")(client)
local installPartyFrames, markedParty = markerFrames.party, markerFrames.markedParty
local compactRaidMember, raidFrame = markerFrames.raidMember, markerFrames.raid

test("the Camelot TOC keeps its interface, title, metadata, and saved variable", function()
    local toc = assert(io.open("HoldThePull/HoldThePull_Camelot.toc"))
    local body = toc:read("*a")
    toc:close()
    assert(body:match("^## Interface: 16001\n"))
    assert(body:match("\n## Title: HoldThePull\n") and body:match("\n## Notes: %S"))
    assert(body:match("\n## Author: jeglr\n"))
    assert(body:match("\n## Version: 1%.3%.0\n") and body:match("\n## Category: Chat\n"))
    local iconTextures = {}
    for field, value in body:gmatch("\n[ \t]*##[ \t]*([^:%s]+)[ \t]*:[ \t]*([^\r\n]*)") do
        if field:lower() == "icontexture" then iconTextures[#iconTextures + 1] = value end
    end
    expect(iconTextures, "Interface\\AddOns\\HoldThePull\\Media\\icon")
    assert(body:match("\n## SavedVariables: HoldThePullDB\n") and not body:match("|c%x%x%x%x%x%x%x%x"))
    assert(body:match("\n## SavedVariablesPerCharacter: HoldThePullCharDB\n"))
    assert(body:match("\n## Dependencies: Blizzard_Minimap, Blizzard_Settings_Shared\n"))
    assert(body:match("\nProfiles%.lua\nSettings%.lua\n"))
end)

test("the README lists the registered controls in order with their displayed defaults", function()
    local w = new()
    local option, panels = w.option, settings.trackTabs(w.api)
    local expected, section = {}
    -- These buttons have no tooltip of their own.
    local descriptions = {
        ["HoldThePull | New"] = "Copy the active profile and switch to the copy.",
        ["HoldThePull | Rename"] = "Change a profile's name for everyone using it. You can't rename Default.",
        ["HoldThePull | Delete"] = "Confirm to delete a profile and return its characters to Default."
            .. " You can't delete Default.",
        ["HoldThePull | View Changelog"] = "Open the current update notes.",
    }
    for _, row in ipairs(option.rows) do
        local label = settings.rowName(row)
        if row.kind == "header" then
            if not row.group then section = label end
        elseif row.template == "BackdropTemplate" then
            row:InitFrame({})
            for _, button in ipairs(panels[1].buttons) do
                expected[#expected + 1] = section .. " | " .. button .. " | Button"
            end
            row:Resetter()
        else
            local setting = row.setting or (row.data and row.data.setting)
            local default = setting and setting:GetValue()
            local shown
            if not setting then
                shown = "Button"
            elseif row.kind == "checkbox" then
                shown = default and "On" or "Off"
                if setting == option.settings.announceOutOfMana or setting == option.settings.ownMana
                    or setting == option.settings.shareMana then
                    shown = shown .. " (Off for Warriors and Rogues)"
                end
            elseif row.kind == "dropdown" then
                for _, choice in ipairs(row.choices()) do
                    if choice.id == default then shown = choice.label:gsub("^|T.-|t ", "") end
                end
            else
                shown = "`" .. default .. "`"
            end
            local group = row.group and section .. " / " .. row.group or section
            local control = group .. " | " .. label
            expected[#expected + 1] = control .. " | " .. assert(shown, label)
            local tooltip = row:GetTooltip()
            if row.data and row.data.messageKey then
                local message = settings.createMessageRow(w.api, row)
                w.api.Settings.InitTooltip = function(_, body) tooltip = body:match("^(.-)\n\n") end
                message.tooltipFunc()
                message:Release()
            elseif type(tooltip) == "function" then
                tooltip = tooltip()
            end
            descriptions[control] = assert(tooltip, control)
            if setting and row.buttonText then
                expected[#expected + 1] = group .. " | " .. row.buttonText .. " | Button"
            end
        end
    end
    local documented, mismatches, inTable = {}, {}, false
    for line in io.lines("README.md") do
        if line:match("^| Section | Option | Default |") then
            inTable = true
        elseif inTable and not line:match("^| %-%-%- |") then
            if not line:match("^|") then break end
            local group, label, value, description = line:match("^| ([^|]+) | %*%*(.-)%*%* | (.-) | (.-) |$")
            assert(group, line)
            local control = group .. " | " .. label
            documented[#documented + 1] = control .. " | " .. value
            if description ~= descriptions[control] then mismatches[#mismatches + 1] = control end
        end
    end
    expect(documented, unpack(expected))
    assert(#mismatches == 0, "README descriptions differ for " .. table.concat(mismatches, ", "))
end)

test("native settings are in their approved sections with their labels and defaults", function()
    local w = new()
    local approved = {
        "HoldThePull",
        { "profileID", "Profile", 1 }, { "New" },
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
        { "announceOutOfMana", "Announce When Out of Mana", true },
        { "outOfManaMessage", "Out of Mana Chat Line", outOfMana },
        { "watchedSpell", "Mana Check Spell", "" },
        "Banners",
        { "bannersEnabled", "Enable Banners", true },
        "Works In",
        { "bannerDungeons", "Dungeons", true }, { "bannerRaids", "Raids", true },
        { "bannerOpenWorld", "Open World", true },
        "Show to Me",
        { "ownHold", "Hold the Pull", true }, { "ownDone", "Done", true },
        { "ownInterrupted", "Interrupted", true }, { "ownMana", "Out of Mana", true },
        "Send to Group",
        { "shareHold", "Hold the Pull", true }, { "shareDone", "Done", true },
        { "shareInterrupted", "Interrupted", true }, { "shareMana", "Out of Mana", true },
        "Show from Group",
        { "groupHold", "Hold the Pull", true }, { "groupDone", "Done", true },
        { "groupInterrupted", "Interrupted", true }, { "groupMana", "Out of Mana", true },
        "Sound",
        { "holdSound", "Hold the Pull", true }, { "doneSound", "Done", true },
        { "interruptedSound", "Interrupted", true }, { "manaSound", "Out of Mana", true },
        { "Preview Banner", "Preview Banner" },
        "Extras",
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
        { "keepMarkIcons", "Keep Party Markers After Left-Click", false },
        { restoreLabel, "Show" },
    }
    local option, controls = w.option, {}
    expect(w.registeredCategories, "HoldThePull")
    assert(#option.rows == #approved)
    for index, expected in ipairs(approved) do
        local row = option.rows[index]
        if type(expected) == "string" then
            assert(row.kind == "header" and row.name == expected, expected)
        elseif expected[1] == "New" then
            assert(row.data.name == "New")
        elseif row.buttonText and not row.setting then
            assert(row.name == expected[1] and row.buttonText == expected[2])
        else
            local key, label, default = unpack(expected)
            local setting = option.settings[key]
            assert(setting and setting == (row.setting or row.data.setting), key)
            assert(setting.label == label and setting:GetValue() == default, key)
            controls[key] = row
        end
    end
    for key, setting in pairs(option.settings) do
        assert(setting.default == nil, key)
        if key ~= "enabled" then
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
            elseif key == "profileID" then
                assert(control.choices()[1].label == "Default")
            elseif type(setting:GetValue()) == "string" then
                assert(control.template == "SettingsListElementTemplate")
            else
                assert(control.kind == "checkbox")
            end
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

test("Works In and banner tables draw their checkboxes and dim their labels when disabled", function()
    local w = new()
    local api = w.api
    local labels, boxes, spots, places
    local function noop() end
    api.NORMAL_FONT_COLOR = { GetRGB = function() return 1, 0.82, 0 end }
    api.GRAY_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end }
    api.DefaultTooltipMixin = { OnLoad = noop, SetTooltipFunc = noop }
    function api.Mixin(frame, mixin)
        for key, value in pairs(mixin) do frame[key] = value end
    end
    function api.CreateFrame(_, _, _, template)
        if template then
            assert(template == "SettingsCheckboxControlTemplate")
            local text = { SetPoint = noop }
            function text:Hide() self.hidden = true end
            function text:IsShown() return not self.hidden end
            local cell = { SetSize = noop, Release = noop, Text = text,
                Checkbox = { SetPoint = noop }, Tooltip = { SetPoint = noop } }
            function cell:SetPoint(point, x, y)
                assert(point == "TOPLEFT")
                self.x, self.y = x, y
            end
            function cell:Init(row)
                assert(row.kind == "checkbox" and row:GetName():find("%S"))
                boxes = boxes + 1
                local spot = self.x .. " " .. self.y
                assert(not spots[spot], "two checkboxes share a position")
                spots[spot], places[row.setting:GetVariable()] = true, self
            end
            return cell
        end
        local panel = { SetParent = noop, SetAllPoints = noop, ClearAllPoints = noop, Show = noop, Hide = noop }
        function panel.CreateTexture() return { SetPoint = noop, SetHeight = noop, SetColorTexture = noop } end
        function panel.CreateFontString()
            local label = { SetPoint = noop }
            function label:SetText(text) self.text = text end
            function label:SetTextColor(...) self.color = { ... } end
            labels[#labels + 1] = label
            return label
        end
        return panel
    end
    for _, spec in ipairs({ { "Works In", "breaksEnabled", 1, 3 }, { "Sound", "bannersEnabled", 8, 16 } }) do
        local name, feature, labelCount, boxCount = unpack(spec)
        local group = settings.findRow(w.option, name).initializer
        labels, boxes, spots, places = {}, 0, {}, {}
        group:InitFrame({})
        assert(#labels == labelCount and boxes == boxCount, name)
        for _, kind in ipairs(name == "Sound" and { "Hold", "Done", "Interrupted", "Mana" } or {}) do
            local sound = places["HoldThePull" .. kind .. "Sound"]
            local own = places["HoldThePullOwn" .. kind]
            assert(sound.y == own.y and sound.x > own.x, kind .. " sound must sit in its own row")
            assert(sound.x == places.HoldThePullHoldSound.x, "sounds must share a column")
        end
        for _, label in ipairs(labels) do
            assert(label.text:find("%S"), name)
            expect(label.color, api.NORMAL_FONT_COLOR:GetRGB())
        end
        w:set(feature, false)
        for _, label in ipairs(labels) do expect(label.color, api.GRAY_FONT_COLOR:GetRGB()) end
        group:Resetter()
    end
end)

test("each Settings page starts with native tabs that select and open the matching categories", function()
    local w = new()
    local labels = { "General", "Breaks", "Banners", "Extras" }
    local pages, panels = w.option.pages, settings.trackTabs(w.api)
    local rows, opened = { {}, {} }, {}
    assert(#pages == #labels and pages[1].name == "HoldThePull")
    for index, page in ipairs(pages) do
        if index > 1 then assert(page.name == labels[index]) end
        local initializer = page.layout[1]
        assert(initializer.template == "BackdropTemplate" and initializer:GetExtent() == 40)
        assert(not initializer:GetName() and not next(initializer.tags))
        for pass, row in ipairs(rows) do
            initializer:InitFrame(row)
            expect(w.openedCategories, unpack(opened))
            local panel, x = panels[index], 5
            assert(#panels == index and #panel.tabs == #labels)
            assert(panel.shown and panel.parent == row and panel.points == row)
            for target, tab in ipairs(panel.tabs) do
                assert(tab.Text.text == labels[target] and tab.width == tab.Text:GetStringWidth() + 40)
                assert(tab.side == "LEFT" and tab.y == 0 and tab.x == x)
                x = x + tab.width + 5
                assert(tab.selected == (target == index))
                if pass == 2 then
                    if index == 1 and target == 2 then
                        setCombat(w, true)
                        tab:Click()
                        expect(w.openedCategories)
                        expect(w.printed, retryNotice)
                        setCombat(w, false)
                    end
                    tab:Click()
                    if target ~= index then opened[#opened + 1] = pages[target]:GetID() end
                    expect(w.openedCategories, unpack(opened))
                end
            end
            initializer:Resetter(row)
            assert(not panel.shown and not panel.points)
        end
    end
    assert(#opened == 12)
end)

test("Extras defaults reset both sections only", function()
    local w = new({ thankBuffers = true, thankRaids = false, tankHealerMarks = true, markDungeons = false,
        tankMarker = 8, healerMarker = 1, keepMarkIcons = true, breaksEnabled = false, holdSound = false })
    local pages, options = w.option.pages, w.option.settings
    local extras, groups = pages[4], {}
    for _, row in ipairs(extras.rows) do
        if row.initializer then
            local group = row.initializer
            assert(group.tags.Extras and group.tags[group:GetName()])
            assert(group.parent.setting == (#groups == 0 and options.thankBuffers or options.tankHealerMarks))
            groups[#groups + 1] = group:GetName()
        end
    end
    expect(groups, "Thank Buffers - Works In", "Tank & Healer Markers - Works In")
    w:defaults(extras)
    local fresh = new().option.settings
    for _, key in ipairs({ "thankBuffers", "thankDungeons", "thankRaids", "thankOpenWorld", "tankHealerMarks",
        "markDungeons", "markRaids", "markOpenWorld", "tankMarker", "healerMarker", "keepMarkIcons" }) do
        assert(options[key].category == extras and options[key]:GetValue() == fresh[key]:GetValue(), key)
    end
    assert(not options.breaksEnabled:GetValue() and not options.holdSound:GetValue())
end)

test("released Settings rows restore anchors and hide the profile divider", function()
    local w = new()
    local reset = settings.findRow(w.option, resetLabel)
    local row = settings.createButtonRow(w.api, reset)
    local function anchor(control, point, target, side, x, y)
        local at = row[control][point]
        assert(at[1] == target and at[2] == side and at[3] == x and at[4] == y, control)
    end

    local spell = settings.findRow(w.option, "Mana Check Spell")
    row.Control = { SetPoint = row.Button.SetPoint }
    spell:InitFrame(row)
    spell:Resetter(row)
    anchor("Control", "LEFT", row, "CENTER", -48, 3)
    anchor("Tooltip", "BOTTOMRIGHT", row, "BOTTOM", -80, 0)

    local first = settings.findRow(w.option, "Show What's New")
    local function noop() end
    function row.GetIndent() return 0 end
    function row.CreateFontString() return { SetPoint = noop, SetText = noop, SetShown = noop, Hide = noop } end
    row.Checkbox = { SetPoint = row.Button.SetPoint }
    first:InitFrame(row)
    first:Resetter(row)
    anchor("Checkbox", "LEFT", row, "CENTER", -80, 0)
    anchor("Button", "LEFT", row.Checkbox, "RIGHT", 5, 0)

    local rule = row:CreateTexture()
    function rule:Show() self.shown = true end
    function rule:Hide() self.shown = false end
    function row.CreateTexture() return rule end
    reset:InitFrame(row)
    assert(rule.shown)
    reset:Resetter(row)
    assert(not rule.shown)
end)

test("Extras places Show beside the marker label and clears the layout on reuse", function()
    local w = new()
    local restore = settings.findRow(w.option, restoreLabel)
    local row = settings.createButtonRow(w.api, restore)
    local text, button = row.Text, row.Button
    local function expectEnabled(enabled, message)
        assert(button.enabled == enabled and text.enabled == enabled, message)
    end
    restore:InitFrame(row)
    expectEnabled(false, "Show and its label must start disabled")
    w:set("tankHealerMarks", true)
    expectEnabled(true, "Show and its label must enable together")
    w:set("markDungeons", false)
    w:set("markRaids", false)
    expectEnabled(true)
    w:set("markOpenWorld", false)
    for _, key in ipairs({ "markDungeons", "markRaids", "markOpenWorld" }) do
        w:set(key, true)
        expectEnabled(true, key)
        w:set(key, false)
        expectEnabled(false, key)
    end
    local target, side, gap = unpack(button.LEFT or {})
    assert(target == text and side == "RIGHT" and gap >= 16 and gap <= 20 and not button.RIGHT
        and text.LEFT and not text.RIGHT and not text.wrap, "Show must sit beside the full marker label")
    restore:Resetter(row)
    assert(not text.LEFT and not button.LEFT and button.width == 200
        and row.Tooltip.BOTTOMRIGHT[1] == row and row.Tooltip.BOTTOMRIGHT[2] == "BOTTOM")
end)

test("the Show row ignores settings after release and follows each one once after reuse", function()
    local w = new({ tankHealerMarks = true })
    local restore = settings.findRow(w.option, restoreLabel)
    local row = settings.createButtonRow(w.api, restore)
    for _ = 1, 2 do
        restore:InitFrame(row)
        assert(row.Button.enabled and row.Text.enabled)
        for _, key in ipairs({ "tankHealerMarks", "markDungeons", "markRaids", "markOpenWorld" }) do
            row.evaluations = 0
            w:set(key, false)
            local enabled = key ~= "tankHealerMarks"
            assert(row.evaluations == 1 and row.Button.enabled == enabled and row.Text.enabled == enabled, key)
            w:set(key, true)
            assert(row.evaluations == 2 and row.Button.enabled and row.Text.enabled, key)
        end
        restore:Resetter(row)
        row.evaluations = 0
        for _, key in ipairs({ "tankHealerMarks", "markDungeons", "markRaids", "markOpenWorld" }) do
            w:set(key, false)
            w:set(key, true)
            assert(row.evaluations == 0 and row.Button.enabled, "a released row must stop following " .. key)
        end
    end
end)

test("the Show button brings back hidden markers", function()
    local w, icons = markedParty()
    local restore = settings.findRow(w.option, restoreLabel)
    local row = settings.createButtonRow(w.api, restore)
    for _ = 1, 2 do
        restore:InitFrame(row)
        assert(row.Button.text == "Show")
        icons.party1:Click("RightButton")
        w.menu["Hide this marker"]()
        assert(not w:marker(2))
        row.Button:Click()
        assert(w:marker(2) == 6 and icons.party1.shown)
        restore:Resetter(row)
        assert(not row.Button.OnClick)
    end
end)

test("each line and its Reset button follow Breaks and the matching announcement", function()
    local function check(row, enabled)
        row:EvaluateState()
        assert(row.enabled == enabled and row.Editor.enabled == enabled and row.Reset.enabled == enabled)
        if enabled then row.Editor:SetFocus() else assert(not row.Editor.focused) end
    end
    for key, label in pairs({ meals = "Break Chat Line", ready = "Done Chat Line",
        announceInterrupted = "Interrupted Chat Line", announceOutOfMana = "Out of Mana Chat Line" }) do
        local w = new()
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

test("out of mana starts on with Any Spell for mana classes and stays unavailable for warriors and rogues", function()
    for class, available in pairs({
        Priest = true, Druid = true, Paladin = true, Shaman = true,
        Hunter = true, Mage = true, Rogue = false, Warlock = true, Warrior = false,
    }) do
        local w = new(nil, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        for _, event in ipairs({ "UNIT_AURA", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
            assert(w.frame.events[event] == "player", class .. " " .. event)
        end
        assert(w.frame.events.UNIT_POWER_UPDATE == (available and "player" or nil), class .. " UNIT_POWER_UPDATE")
        local db, options = w.addon.profile, w.option.settings
        assert(db.announceOutOfMana == true and w.addon.character.watchedSpell == "", class)
        assert(options.announceOutOfMana:GetValue() == available and options.watchedSpell:GetValue() == "", class)
        local spell = settings.findRow(w.option, "Mana Check Spell")
        local line = settings.findRow(w.option, "Out of Mana Chat Line")
        local first = spell.choices()[1]
        assert(first.id == "" and first.label == "Any Spell", class)
        assert(line.parent.predicate() == available and line.predicate() == available, class)
        assert(spell.predicate() == available, class)
        if available then
            w:set("announceOutOfMana", false)
            assert(spell.predicate() and not line.predicate(), class)
        end

        local checkbox = { checked = options.announceOutOfMana:GetValue() }
        function checkbox:SetValue(value) self.checked = value end
        options.announceOutOfMana.controls[checkbox] = true
        w:defaults(w.option.pages[2])
        assert(checkbox.checked == available, class)
        assert(db.announceOutOfMana == true, class)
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
    local function checkboxUpdates()
        local s = w.option.settings
        return s.announceOutOfMana.notifications + s.ownMana.notifications + s.shareMana.notifications
    end
    local before = checkboxUpdates()
    w:event("SPELLS_CHANGED")
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    local entries = choices()
    assert(#entries == 2 and entries[2].id == "Lesser Heal" and entries[2].label == "Lesser Heal (Highest Rank)")
    client.setSpellBook(w, { { spellID = 2050, name = "Lesser Heal", subName = "Rank 1", cost = 30 } })
    local notifications = w.option.settings.watchedSpell.notifications
    w:event("SPELL_TEXT_UPDATE", 2050)
    assert(w.option.settings.watchedSpell.notifications > notifications)
    assert(checkboxUpdates() == before, "Unexpected mana checkbox updates: " .. (checkboxUpdates() - before))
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

test("the aura handler skips a secret unit even when called directly", function()
    local hideUnit = true
    local w = thankWorld({ thankBuffers = true }, function(world)
        world.api.issecretvalue = function(value)
            return value == secret or (hideUnit and value == "player")
        end
    end)
    w.auras = { buffFrom("target") }
    w.frame:OnEvent("UNIT_AURA", "player", { addedAuras = w.auras })
    w.frame:OnEvent("UNIT_AURA", secret, { addedAuras = w.auras })
    expect(w.emotes)
    hideUnit = false
    w.frame:OnEvent("UNIT_AURA", "player", { addedAuras = w.auras })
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

    test("a profile switch drops queued thanks and preserves the caster cooldown", function()
        local w = thankWorld({ thankBuffers = true })
        receive(w, timedBuff(w, "target", 1), timedBuff(w, "focus", 2))
        expect(w.emotes, "THANK target")
        assert(w.addon.profiles.create(1, "Raid"))
        w:advance(3)
        w:event("UNIT_AURA", "player", { isFullUpdate = true })
        expect(w.emotes, "THANK target")
        receive(w, timedBuff(w, "target", 3), timedBuff(w, "focus", 4))
        w:advance(3)
        expect(w.emotes, "THANK target", "THANK focus")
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
    assert(w.addon.profile.message == holdPrefix .. "Wait for mana.", "blur did not save the cleaned draft")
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

    w = new(w.api.HoldThePullDB, function(world) world.reloading = true end, nil, w.api.HoldThePullCharDB)
    row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    assert(row.Editor:GetText() == "Wait for the healer.")
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal" and not w.option.settings.meals:GetValue())
    w:set("meals", true)
    assert(w.option.settings.meals:GetValue())
    row.Reset:Click()
    assert(w.addon.profile.message == hold, "Reset click did not save the default message")
    assert(row.Editor:GetText() == "eating/drinking.")
    w:defaults(w.option.pages[2])
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal")
end)

local function reload(w)
    w:event("PLAYER_LOGOUT")
    return client.fromSave(client.copySave(w.api.HoldThePullDB), function(world)
        world.reloading = true
    end, nil, client.copySave(w.api.HoldThePullCharDB))
end

local function sameSave(first, second)
    if type(first) ~= "table" or type(second) ~= "table" then return first == second end
    for key, value in pairs(first) do
        if not sameSave(value, second[key]) then return false end
    end
    for key in pairs(second) do
        if first[key] == nil then return false end
    end
    return true
end

test("unversioned and older accounts start clean, including character and runtime data", function()
    local fresh = client.fromSave()
    for _, version in ipairs({ false, 122, 129 }) do
        local saved = {
            settingsVersion = version or nil, enabled = false, watchedSpell = "Flash Heal",
            message = "Wait.", doneMessage = "Ready!", interruptedMessage = "Fight!", outOfManaMessage = "Mana!",
            minimap = { hide = true, minimapPos = 90 }, showCompartment = false, showWhatsNew = false,
            seenVersions = { ["1.2.2"] = true }, whatsNewWindow = { width = 600 },
            profiles = { [4] = { name = "Old" } }, profilesVersion = 1, nextProfileID = 5,
            resumeBreak = { route = "PARTY", finished = false }, midDrinkChannels = { PARTY = true },
            thankBufferServerCooldowns = { ["lin vale"] = 999900 }, manaSent = true, partyChat = false,
        }
        local w = client.fromSave(saved, function(world) world.reloading = true end, nil,
            { profileID = 4, enabled = false, watchedSpell = "Renew" })
        local db = w.api.HoldThePullDB
        for key, setting in pairs(fresh.option.settings) do
            assert(w.option.settings[key]:GetValue() == setting:GetValue(), key)
        end
        assert(db.settingsVersion == 130 and db.profilesVersion == 1 and db.nextProfileID == 2)
        assert(db.profiles[1].name == "Default" and not db.profiles[4] and not next(db.seenVersions))
        assert(not db.whatsNewWindow and not db.minimap.minimapPos)
        assert(db.partyChat == nil and db.midDrinkChannels == nil)
        assert(not db.thankBufferServerCooldowns and not db.manaSent)
        expect(w.chat)
        expect(w.markers)
    end
end)

test("flat 130 saves move all 43 values once and keep account history", function()
    local saved = { settingsVersion = 130, watchedSpell = "Renew", enabled = false,
        showWhatsNew = false, showCompartment = false, minimap = { hide = true, minimapPos = 90 },
        seenVersions = { ["1.3.0"] = true }, whatsNewWindow = { width = 600 } }
    local expected, count = {}, 0
    for key, value in pairs(new().addon.profile) do
        if type(value) == "boolean" then value = not value
        elseif type(value) == "number" then value = 7
        else value = key == "message" and "Hold the pull, custom." or "Custom " .. key end
        saved[key], expected[key], count = value, value, count + 1
    end
    assert(count == 43)
    local w = client.fromSave(saved)
    for _, world in ipairs({ w, reload(w) }) do
        local db, char = world.api.HoldThePullDB, world.api.HoldThePullCharDB
        assert(char.profileID == 1 and char.enabled and char.watchedSpell == "")
        assert(db.enabled == nil and db.watchedSpell == nil and db.profiles[1].values == world.addon.profile)
        assert(not db.showWhatsNew and not db.showCompartment and db.minimap.hide and db.minimap.minimapPos == 90)
        assert(db.seenVersions["1.3.0"] and db.whatsNewWindow.width == 600)
        for key, value in pairs(expected) do assert(db[key] == nil and world.addon.profile[key] == value, key) end
    end
end)

test("characters share profiles by ID and keep their own spell and Pause after rename and deletion", function()
    local mage = new({ watchedSpell = "Frostbolt", enabled = false, showWhatsNew = false })
    mage:set("holdSound", false)
    local account, character = mage.api.HoldThePullDB, mage.api.HoldThePullCharDB
    local alt = client.fromSave(account)
    assert(not alt.addon.profile.holdSound and not alt.option.settings.showWhatsNew:GetValue())
    assert(alt.addon.character.enabled and alt.addon.character.watchedSpell == "")
    assert(alt.addon.profiles.create(1, "Raid"))
    assert(alt.addon.character.profileID == 2 and not alt.addon.profile.holdSound)
    alt:set("holdSound", true)
    mage:set("profileID", 2)
    assert(mage.option.settings.holdSound:GetValue() and not account.profiles[1].values.holdSound)
    assert(alt.addon.profiles.rename(2, "Quiet"))
    mage = client.fromSave(account, nil, nil, character)
    assert(mage.addon.profile == account.profiles[2].values and account.profiles[2].name == "Quiet")
    assert(alt.addon.profiles.delete(2) and alt.addon.profiles.create(1, "Quiet"))
    assert(alt.addon.character.profileID == 3 and account.nextProfileID == 4)
    mage = client.fromSave(account, nil, nil, character)
    assert(character.profileID == 1 and not character.enabled and character.watchedSpell == "Frostbolt")
    assert(not mage.addon.profile.holdSound)
    expect(mage.printed)
end)

test("profile controls validate names, refresh sorted choices and release pooled rows", function()
    local w = new()
    local panels = settings.trackTabs(w.api)
    local row = settings.findRow(w.option, "New")
    row:InitFrame({})
    local panel = panels[1]
    assert(not panel.Rename.enabled and not panel.Delete.enabled and panel.hint.text:find("Default"))
    panel.New:OnClick()
    local box = w.dialog:GetEditBox()
    assert(box.focused and w.dialog.prompt:find("Default"))
    for _, name in ipairs({ "", "   ", " dEfAuLt ", "a|b", "a\tb", "x\n", "a\0", "\192\128", ("é"):rep(25) }) do
        box:SetText(name)
        box:Enter()
        assert(not w.dialog:GetButton1():IsEnabled() and w.dialog.shown and w.addon.character.profileID == 1)
    end
    box:SetText(("é"):rep(24))
    box:Enter()
    assert(not w.dialog.shown and panel.Rename.enabled and panel.Delete.enabled)
    panel.Rename:OnClick()
    box = w.dialog:GetEditBox()
    assert(box.selected and box:GetText() == ("é"):rep(24))
    box:SetText("  quiet   Raid  ")
    box:Enter()
    panel.New:OnClick()
    box = w.dialog:GetEditBox()
    box:SetText("QUIET Raid")
    assert(not w.dialog:GetButton1():IsEnabled() and w.api.GameTooltip:IsOwned(box))
    box:Escape()
    assert(not w.dialog.shown and not w.api.GameTooltip:IsOwned(box))
    local p = w.addon.profiles
    assert(p.rename(2, "Quiet Raid") and p.create(2, "alpha"))
    assert(not p.rename(3, "quiet raid") and not p.rename(3, "DEFAULT"))
    local choices = settings.findRow(w.option, "Profile").choices()
    expect({ choices[1].label, choices[2].label, choices[3].label }, "Default", "alpha", "Quiet Raid")
    panel.Delete:OnClick()
    assert(w.dialog.shown and w.api.HoldThePullDB.profiles[3])
    w.dialog:GetButton1():Click()
    assert(not w.api.HoldThePullDB.profiles[3] and not panel.Delete.enabled)
    assert(not p.delete(1) and not p.rename(1, "Other"))
    row:Resetter()
    assert(not panel.shown and not panel.points and not next(w.option.settings.profileID.callbacks))
    row:InitFrame({})
    assert(#panels == 1 and panel.shown)
    row:Resetter()
end)

test("profile refresh skips unchanged checkboxes and updates the selector on rename", function()
    local w = new({ ready = false })
    local p, options = w.addon.profiles, w.option.settings
    assert(p.create(1, "Raid"))
    assert(not options.ready.notifications and not options.meals.notifications)
    assert(options.profileID.notifications == 1)
    assert(p.rename(2, "Dungeon"))
    assert(options.profileID.notifications == 2)
    w:defaults(w.option.pages[2])
    assert(options.ready.notifications == 1 and not options.meals.notifications)
end)

test("profile dialogs allow use while dead", function()
    local dialogs = new().api.StaticPopupDialogs
    for _, action in ipairs({ "NEW", "RENAME", "DELETE", "RESET" }) do
        assert(dialogs["HOLDTHEPULL_PROFILE_" .. action].whileDead == true, action)
    end
end)

test("switching profiles closes any open profile dialog", function()
    local w = new()
    w.deferReset = true
    assert(w.addon.profiles.create(1, "Raid"))
    local selector, dialogs = w.option.settings.profileID, {}
    for _, action in ipairs({ "NEW", "RENAME", "DELETE", "RESET" }) do
        dialogs[action] = w.api.StaticPopup_Show("HOLDTHEPULL_PROFILE_" .. action, "Raid", nil, 2)
    end
    for action, dialog in pairs(dialogs) do assert(dialog.shown, action) end
    local before = selector.notifications
    w:set("profileID", 1)
    for action, dialog in pairs(dialogs) do assert(not dialog.shown, action) end
    assert(selector.notifications == before + 1, "a selection refreshes the profile dropdown once")
end)

test("renaming a profile closes every other dialog that shows its old name", function()
    local w = new()
    w.deferReset = true
    assert(w.addon.profiles.create(1, "Raid"))
    local dialogs = {}
    for _, action in ipairs({ "NEW", "DELETE", "RESET" }) do
        dialogs[action] = w.api.StaticPopup_Show("HOLDTHEPULL_PROFILE_" .. action, "Raid", nil, 2)
    end
    for action, dialog in pairs(dialogs) do assert(dialog.shown and dialog.prompt:find("Raid"), action) end
    assert(w.addon.profiles.rename(2, "Dungeon"))
    for action, dialog in pairs(dialogs) do assert(not dialog.shown, action) end
end)

test("profile actions reject combat and stale confirmations without queuing a switch", function()
    local w = new({ ready = false })
    local p, selector = w.addon.profiles, w.option.settings.profileID
    assert(p.create(1, "Raid"))
    local panels = settings.trackTabs(w.api)
    settings.findRow(w.option, "New"):InitFrame({})
    panels[1].Delete:OnClick()
    local stale = w.dialog
    local before = selector.notifications
    setCombat(w, true)
    w:set("profileID", 1)
    assert(selector.notifications > before + 1 and selector:GetValue() == 2)
    assert(not p.create(2, "Other") and not p.rename(2, "Renamed") and not p.delete(2))
    stale:GetButton1():Click()
    w:defaults()
    w:defaults(w.option.pages[2])
    setCombat(w, false)
    assert(selector:GetValue() == 2 and not w.addon.profile.ready and w.api.HoldThePullDB.nextProfileID == 3)
    w:set("profileID", 1)
    stale:GetButton1():Click()
    assert(w.api.HoldThePullDB.profiles[2].name == "Raid" and selector:GetValue() == 1)
end)

test("Enter saves an edited chat line", function()
    local w = new()
    local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line")).Editor
    editor:SetFocus()
    editor:TypeText("Ready!")
    editor:OnEnterPressed()
    assert(not editor.focused and w.addon.profile.doneMessage == "Ready!")
end)

test("a drink behind 40 other buffs announces from idle", function()
    local w, list = new(), {}
    for i = 1, 40 do list[i] = { spellId = 1000 + i, name = "Buff", auraInstanceID = 100 + i } end
    list[41] = w:drink()
    w:buffs(unpack(list))
    expect(w.chat, "PARTY " .. hold)
end)

test("switch saves drafts before cloning and discards deleted edits", function()
    local w = new()
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    local editor, p = row.Editor, w.addon.profiles
    editor:SetFocus()
    editor:TypeText("|cffffffffReady!|r")
    assert(p.create(1, "Raid") and not editor.focused and editor:GetText() == "Ready!")
    editor:SetFocus()
    editor:TypeText("Go!")
    assert(p.rename(2, "Fast") and editor.focused and editor:GetText() == "Go!")
    w:defaults(w.option.pages[3])
    w:defaults(w.option.pages[4])
    assert(editor.focused and editor:GetText() == "Go!")
    w:set("profileID", 1)
    assert(editor:GetText() == "Ready!")
    w:set("profileID", 2)
    assert(editor:GetText() == "Go!")
    editor:SetFocus()
    editor:TypeText("Discard")
    w:defaults(w.option.pages[2])
    assert(not editor.focused and editor:GetText() == done)
    editor:SetFocus()
    editor:TypeText("Gone")
    assert(p.delete(2) and editor:GetText() == "Ready!" and not editor.focused)
    assert(reload(w).addon.profile.doneMessage == "Ready!")
end)

test("native Defaults apply only to the requested part of the active profile", function()
    local factory = new().addon.profile
    for index, count in ipairs({ 0, 12, 20, 11, 43 }) do
        local w = new({ enabled = false, watchedSpell = "Renew", minimap = { hide = true, minimapPos = 75 },
            showCompartment = false, showWhatsNew = false, tankMarker = 8 })
        assert(w.addon.profiles.create(1, "Raid"))
        local profile, options = w.addon.profile, w.option.settings
        for key, default in pairs(factory) do
            if type(default) == "boolean" then w:set(key, not default)
            elseif type(default) == "number" then w:set(key, 1)
            else w:set(key, "Custom") end
        end
        local page, restored = w.option.pages[index], 0
        w:defaults(page)
        local hint = noticePrefix .. "Use Reset Active Profile on General to reset this profile.|r"
        if index == 1 then expect(w.printed, hint) end
        for key, default in pairs(factory) do
            local reset = profile[key] == default
            assert(reset == (not page or options[key].category == page), key)
            if reset then restored = restored + 1 end
        end
        local db, char = w.api.HoldThePullDB, w.api.HoldThePullCharDB
        assert(restored == count and db.profiles[1].values.tankMarker == 8)
        assert(not char.enabled and char.profileID == 2 and char.watchedSpell == "Renew")
        assert(not db.showCompartment and not db.showWhatsNew and db.minimap.hide and db.minimap.minimapPos == 75)
    end
end)

test("profile repair preserves valid preferences and leaves newer schemas untouched", function()
    local db = { settingsVersion = 130, profilesVersion = 1, nextProfileID = -1, profiles = {
        [2] = { name = " Raid ", values = { ready = false, tankMarker = 9 } },
        [4] = { name = "raid", values = { doneMessage = "Go!" } },
        [5] = { name = "|", values = false }, bad = {},
    } }
    local w = client.fromSave(db, nil, nil, { profileID = 2 })
    assert(not db.profiles.bad and db.profiles[1].name == "Default" and db.nextProfileID == 6)
    assert(not w.addon.profile.ready and w.addon.profile.tankMarker == 6 and db.profiles[2].name == "Raid")
    assert(db.profiles[4].name ~= "raid" and db.profiles[4].values.doneMessage == "Go!")
    assert(db.profiles[5].name ~= db.profiles[4].name and db.profiles[5].values.ready)
    for _, versions in ipairs({ { 130, 2 }, { 131 }, { 131, 1 }, { 131, 2 }, { nil, 2 } }) do
        local future = { settingsVersion = versions[1], profilesVersion = versions[2], profiles = "future",
            message = "Wait.", seenVersions = { ["1.4.0"] = "read" }, minimap = { hide = 1 } }
        local character = { profileID = 7, profileGeneration = "3", enabled = false, layout = { 1 } }
        local expected, expectedCharacter = client.copySave(future), client.copySave(character)
        local disabled = client.fromSave(future, nil, function(_, loaded) loaded() end, character)
        local api = disabled.api
        expect(disabled.printed, noticePrefix .. disabled.addon.strings.enUS.newerProfiles .. "|r")
        assert(not disabled.option and not api.SlashCmdList.HTP and not disabled.frame.OnEvent)
        assert(api.HoldThePullDB == future and api.HoldThePullCharDB == character)
        assert(sameSave(future, expected) and sameSave(character, expectedCharacter))
    end
end)

test("a missing or damaged profile version migrates flat settings only when no saved profile survives", function()
    for _, version in ipairs({ false, "1", 0 }) do
        local w = client.fromSave({ settingsVersion = 130, profilesVersion = version or nil, nextProfileID = 5,
            ready = false, profiles = { [1] = { values = { tankMarker = 2 } },
                [4] = { name = "Raid", generation = "7", values = { doneMessage = "Go!" } } } },
            nil, nil, { profileID = 4, profileGeneration = "7" })
        for _ = 1, 2 do
            local db = w.api.HoldThePullDB
            assert(w.addon.character.profileID == 4 and w.addon.profile.doneMessage == "Go!")
            assert(db.profiles[4].name == "Raid" and db.profiles[1].values.tankMarker == 2)
            assert(db.profiles[1].values.ready and db.ready == nil)
            assert(db.profilesVersion == 1 and db.nextProfileID == 5)
            w = reload(w)
        end
        for _, profiles in ipairs({ false, "lost", {}, { [1] = {} }, { [2] = false, bad = { values = {} } } }) do
            w = client.fromSave({ settingsVersion = 130, profilesVersion = version or nil,
                ready = false, doneMessage = "Go!", profiles = profiles or nil })
            for _ = 1, 2 do
                local db = w.api.HoldThePullDB
                assert(not w.addon.profile.ready and w.addon.profile.doneMessage == "Go!")
                assert(db.ready == nil and db.profilesVersion == 1 and next(db.profiles, 1) == nil)
                w = reload(w)
            end
        end
    end
end)

test("profile names reject hidden characters and treat every kind of space the same", function()
    local w = new()
    local p, problem = w.addon.profiles, w.addon.strings.enUS.profileNameInvalid
    assert(p.create(1, "Raid One"))
    local hidden = { "\194\133", "\194\173", "\216\156", "\225\160\142", "\226\128\139",
        "\226\128\143", "\226\128\168", "\226\128\174", "\226\129\160",
        "\226\129\175", "\227\133\164", "\239\187\191", "\239\190\160",
        "\205\143", "\225\133\159", "\225\133\160", "\225\158\180", "\225\158\181", "\225\160\139",
        "\225\160\141", "\225\160\143", "\226\160\128", "\239\184\128", "\239\184\143",
        "\243\160\128\128", "\243\160\135\175", "\243\160\136\128", "\243\160\191\191",
        "\239\191\176", "\239\191\184", "\240\155\178\160", "\240\155\178\163", "\240\157\133\179", "\240\157\133\186" }
    for _, character in ipairs(hidden) do
        for _, name in ipairs({ character, "Raid" .. character .. "Two" }) do
            local created, createProblem = p.create(2, name)
            local renamed, renameProblem = p.rename(2, name)
            assert(not created and not renamed and createProblem == problem and renameProblem == problem)
        end
    end
    local spaces = { "\194\160", "\225\154\128", "\226\128\128", "\226\128\138", "\226\128\175", "\226\129\159",
        "\227\128\128" }
    for _, space in ipairs(spaces) do
        local _, taken = p.create(2, space .. "raid" .. space .. " " .. space .. "ONE" .. space)
        assert(taken == w.addon.strings.enUS.profileNameTaken)
        local _, required = p.create(2, space)
        assert(required == w.addon.strings.enUS.profileNameRequired)
        assert(p.rename(2, "Raid" .. space .. "Two") and w.api.HoldThePullDB.profiles[2].name == "Raid Two")
        assert(p.rename(2, "Raid One"))
    end
    for _, name in ipairs({ "Tank \226\128\148 Heal", "\227\133\161", "Élune", "\240\159\144\159",
        "\205\142", "\225\133\158", "\225\133\161", "\225\160\144", "\226\160\129", "\239\184\144",
        "\239\191\174", "\239\191\188", "\240\157\133\178", "\240\157\133\187" }) do
        assert(p.rename(2, name) and w.api.HoldThePullDB.profiles[2].name == name)
    end
    local profiles = client.fromSave({ settingsVersion = 130, profilesVersion = 1, profiles = {
        [2] = { name = "Raid\194\160One", values = {} }, [3] = { name = "raid one", values = {} },
        [4] = { name = "Ra\226\128\139id", values = {} },
    } }).api.HoldThePullDB.profiles
    expect({ profiles[2].name, profiles[3].name, profiles[4].name }, "Raid One", "Profile 1", "Profile 2")
end)

test("a damaged generation never matches a character and the repaired profile can be chosen again", function()
    for _, damage in ipairs({ 5, "", "01", "x", false, {} }) do
        local function start(profile, character)
            local raid = { name = "Raid", generation = profile, values = { tankMarker = 8 } }
            return client.fromSave({ settingsVersion = 130, profilesVersion = 1, nextProfileID = 3,
                profileGeneration = "9", profiles = { [2] = raid } }, nil, nil,
                { profileID = 2, profileGeneration = character })
        end
        for _, w in ipairs({ start(damage, damage), start(damage, nil), start(damage, "9"), start(nil, damage),
            start("4", damage) }) do
            assert(w.addon.character.profileID == 1 and w.api.HoldThePullDB.profiles[2].values.tankMarker == 8)
            assert(w.addon.profiles.switch(2))
            assert(reload(w).addon.character.profileID == 2)
        end
    end
    local legacy = client.fromSave({ settingsVersion = 130, profilesVersion = 1,
        profiles = { [2] = { name = "Raid", values = {} } } }, nil, nil, { profileID = 2 })
    assert(legacy.addon.character.profileID == 2)
end)

test("losing the profile count still allows new profiles without reviving a deleted one", function()
    for _, exhausted in ipairs({ false, true }) do
        for _, lost in ipairs({ "missing", "x", 4 }) do
            local w = new()
            assert(w.addon.profiles.create(1, "Old"))
            local other = client.copySave(w.api.HoldThePullCharDB)
            assert(w.addon.profiles.delete(2))
            local db = client.copySave(w.api.HoldThePullDB)
            db.profileGeneration = lost ~= "missing" and lost or nil
            db.nextProfileID, db.profileIDsExhausted = nil, exhausted or nil
            w = client.fromSave(db)
            assert(w.addon.profiles.create(1, "New") and w.addon.character.profileID == 2)
            w = reload(w)
            assert(w.addon.character.profileID == 2)
            local returned = client.fromSave(client.copySave(w.api.HoldThePullDB), nil, nil, other)
            assert(returned.addon.character.profileID == 1 and returned.api.HoldThePullDB.profiles[2].name == "New")
            assert(w.addon.profiles.create(2, "Third") and w.addon.character.profileID == 3)
        end
    end
end)

test("an error while deleting a profile never leaves the character on a missing one", function()
    for _, stage in ipairs({ "before", "after" }) do
        local w = new({ ready = false })
        assert(w.addon.profiles.create(1, "Raid"))
        local target = stage == "before" and w.addon.runtime or w.addon.partyMarks
        local method = stage == "before" and "profileChanged" or "update"
        local working = target[method]
        target[method] = function() error("simulated failure") end
        assert(not pcall(w.addon.profiles.delete, 2))
        target[method] = working
        local db, character = w.api.HoldThePullDB, w.addon.character
        assert(character.profileID == (stage == "before" and 2 or 1))
        assert(db.profiles[character.profileID].values == w.addon.profile)
        if stage == "after" then
            assert(not db.profiles[2] and not w.addon.profiles.switch(2))
            assert(w.addon.profiles.create(1, "Raid") and character.profileID == 3)
        end
        local id = character.profileID
        local selector, listed = w.option.settings.profileID, nil
        w.api.Settings.SetOnValueChangedCallback(selector:GetVariable(), function()
            listed = #settings.findRow(w.option, "Profile").choices()
        end)
        assert(w.addon.profiles.delete(id) and not db.profiles[id])
        assert(listed == 1 and selector:GetValue() == 1)
    end
end)

test("deleting a profile sends one selector update and a listener cannot pick the deleted profile again", function()
    local w = new()
    assert(w.addon.profiles.create(1, "Raid"))
    local selector, switched = w.option.settings.profileID, nil
    local notifications = selector.notifications
    w.api.Settings.SetOnValueChangedCallback(selector:GetVariable(), function()
        switched = w.addon.profiles.switch(2)
    end)
    assert(w.addon.profiles.delete(2))
    assert(switched == false and selector.notifications == notifications + 1)
    assert(selector:GetValue() == 1 and w.addon.character.profileID == 1 and not w.api.HoldThePullDB.profiles[2])
    assert(w.addon.profile == w.api.HoldThePullDB.profiles[1].values)
end)

test("an error handler that throws never escapes a protected call", function()
    local w = new()
    local problem, seen = {}, nil
    w.reportError = function(message)
        seen = message
        error("handler joined " .. message)
    end
    local ok, result = w.addon.protect(function() error(problem) end)
    assert(ok == false and result == problem and seen == problem)
    ok, result = w.addon.protect(function(value) return value end, 5)
    assert(ok == true and result == 5)
end)

test("an unexpected addon error ends the test run even when its message cannot be read", function()
    -- Interpreter options sit between the interpreter and the script, so it has the lowest index.
    local first = -1
    while arg[first - 1] ~= nil do first = first - 1 end
    for _, reads in ipairs({ "nil", "{}", "error()" }) do
        local script = 'local w = dofile("tests/client.lua").new() w.addon.protect(error, '
            .. "setmetatable({}, { __tostring = function() return " .. reads .. ' end })) print("survived")'
        local run = assert(io.popen(("%s -e '%s' 2>&1; echo \"exit $?\""):format(arg[first], script)))
        local output = run:read("*a")
        run:close()
        assert(output:find("unexpected addon error: table\n", 1, true) and output:find("\nexit 1\n$")
            and not output:find("survived", 1, true), output)
    end
end)

test("a settings listener error during a refresh leaves later changes working", function()
    for _, method in ipairs({ "refresh", "refreshSpells" }) do
        local w = new()
        local working = w.api.Settings.NotifyUpdate
        w.api.Settings.NotifyUpdate = function() error("simulated failure", 0) end
        local ok, problem = pcall(w.addon.settings[method])
        assert(not ok and problem == "simulated failure", method)
        w.api.Settings.NotifyUpdate = working
        w:set("minimap", false)
        assert(not w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull"):IsShown(), method)
    end
end)

local function failing() error("simulated failure", 0) end

test("a settings update that failed is sent again on the next refresh", function()
    local w = new(nil, nil, function(world, loaded)
        client.recordErrors(world)
        loaded()
        local working, mana = world.api.Settings.NotifyUpdate, world.option.settings.ownMana
        world.api.Settings.NotifyUpdate = failing
        world:event("PLAYER_LOGIN")
        expect(world.errors, "simulated failure")
        world.api.Settings.NotifyUpdate = working
        assert(not mana.notifications)
        world.addon.settings.refreshSpells()
        assert(mana.notifications == 1)
        world.addon.settings.refreshSpells()
        assert(mana.notifications == 1, "an unchanged checkbox was notified")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)

    local setting, working = w.option.settings.openWorld, w.api.Settings.NotifyUpdate
    local notifications = setting.notifications or 0
    w.addon.profile.openWorld = not w.addon.profile.openWorld
    w.api.Settings.NotifyUpdate = function(variable)
        if variable == setting:GetVariable() then failing() end
        working(variable)
    end
    assert(not pcall(w.addon.settings.refresh) and (setting.notifications or 0) == notifications)
    w.api.Settings.NotifyUpdate = working
    w.addon.settings.refresh()
    assert(setting.notifications == notifications + 1)

    local old = w.addon.profile.openWorld
    w.addon.profile.openWorld = not old
    w.api.Settings.NotifyUpdate = function(variable)
        working(variable)
        if variable == setting:GetVariable() then failing() end
    end
    assert(not pcall(w.addon.settings.refresh))
    w.api.Settings.NotifyUpdate = working
    local update, updated = w.addon.runtime.update, 0
    w.addon.runtime.update = function(key)
        if key == "openWorld" then updated = updated + 1 end
        return update(key)
    end
    w:set("openWorld", old)
    assert(updated == 1, "a change after the failed update was ignored")
end)

test("each mana checkbox is updated once at login after a failure or a listener's own refresh", function()
    local keys = { "announceOutOfMana", "ownMana", "shareMana" }
    for _, case in ipairs({ "failure", "listener" }) do
        new(nil, nil, function(world, loaded)
            loaded()
            local options, working = world.option.settings, world.api.Settings.NotifyUpdate
            if case == "failure" then
                client.recordErrors(world)
                world.api.Settings.NotifyUpdate = function(variable)
                    if variable == options.ownMana:GetVariable() then failing() end
                    working(variable)
                end
                world:event("PLAYER_LOGIN")
                expect(world.errors, "simulated failure")
                world.api.Settings.NotifyUpdate = working
            end
            for _, key in ipairs(keys) do
                world.api.Settings.SetOnValueChangedCallback(options[key]:GetVariable(),
                    world.addon.settings.refreshSpells)
            end
            if case == "failure" then world.addon.settings.refreshSpells() else world:event("PLAYER_LOGIN") end
            for _, key in ipairs(keys) do assert(options[key].notifications == 1, case .. " " .. key) end
            world:event("PLAYER_ENTERING_WORLD", true, false)
        end)
    end
end)

test("a full refresh after a failed login update leaves the next spell change quiet", function()
    new(nil, nil, function(world, loaded)
        client.recordErrors(world)
        loaded()
        local options, working = world.option.settings, world.api.Settings.NotifyUpdate
        world.api.Settings.NotifyUpdate = function(variable)
            if variable == options.ownMana:GetVariable() then failing() end
            working(variable)
        end
        world:event("PLAYER_LOGIN")
        expect(world.errors, "simulated failure")
        world.api.Settings.NotifyUpdate = working
        world.addon.settings.refresh()
        assert(options.ownMana.notifications == 1)
        world:event("SPELLS_CHANGED")
        for _, key in ipairs({ "announceOutOfMana", "ownMana", "shareMana" }) do
            assert(options[key].notifications == 1, key)
        end
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
end)

test("a settings refresh started inside another keeps the outer one quiet when it fails", function()
    local w = new()
    local working, updates = w.api.Settings.NotifyUpdate, 0
    local variable = w.option.settings.markRaids:GetVariable()
    w.addon.partyMarks.update = function() updates = updates + 1 end
    w.addon.profile.markRaids = false
    local nested
    w.api.Settings.NotifyUpdate = function(name)
        if name == variable and not nested then
            nested = true
            w.api.Settings.NotifyUpdate = function() error("simulated failure", 0) end
            assert(not pcall(w.addon.settings.refreshSpells))
            w.api.Settings.NotifyUpdate = working
            w.addon.profile.markRaids = true
            working(name)
            assert(updates == 0, "the outer refresh notification was applied early")
            return
        end
        working(name)
    end
    w.addon.settings.refresh()
    assert(nested and updates == 1)
end)

test("a mana checkbox your class can't use sends one update when a change is rejected", function()
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = new(nil, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        for _, key in ipairs({ "announceOutOfMana", "ownMana", "shareMana" }) do
            local setting, saved = w.option.settings[key], w.addon.profile[key]
            local notifications = setting.notifications or 0
            setting:SetValue(true)
            assert(setting:GetValue() == false and w.addon.profile[key] == saved)
            assert(setting.notifications == notifications + 1, key)
        end
    end
end)

test("a chat line your class can't use keeps showing the saved text when a change is rejected", function()
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = new({ outOfManaMessage = "Wait." }, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Out of Mana Chat Line"))
        local setting = w.option.settings.outOfManaMessage
        local notifications = setting.notifications or 0
        assert(row.Editor:GetText() == "Wait." and not row.Editor.enabled)
        w:set("outOfManaMessage", "Changed")
        assert(w.addon.profile.outOfManaMessage == "Wait." and row.Editor:GetText() == "Wait.", class)
        assert(setting.notifications == notifications + 2, "the rejected change was not corrected")
    end
end)

test("a failed profile switch is reported and can be tried again without a reload", function()
    local w = new()
    assert(w.addon.profiles.create(1, "Raid"))
    local selector, errors = w.option.settings.profileID, client.recordErrors(w)
    local profileChanged, shown = w.addon.runtime.profileChanged, {}
    w.api.Settings.SetOnValueChangedCallback(selector:GetVariable(), function(_, _, value)
        shown[#shown + 1] = value
    end)
    w.addon.runtime.profileChanged = function() error("simulated failure", 0) end
    w:set("profileID", 1)
    expect(errors, "simulated failure")
    expect(shown, 2, 1)
    assert(selector:GetValue() == 2)
    w.addon.runtime.profileChanged = profileChanged
    w:set("profileID", 1)
    assert(selector:GetValue() == 1 and w.addon.character.profileID == 1)
    expect(shown, 2, 1, 1)
    expect(errors, "simulated failure")
end)

test("saved and live marker choices accept only the eight markers", function()
    local seeded = { tankMarker = 2, healerMarker = 3 }
    for key, default in pairs({ tankMarker = 6, healerMarker = 4 }) do
        for _, value in ipairs({ 0, -1, 9, 2.5 }) do
            local loaded = new({ [key] = value })
            assert(loaded.addon.profile[key] == default, key)
            local w = new(client.copySave(seeded))
            local setting = w.option.settings[key]
            local sent, dropdown = {}, {}
            function dropdown:SetValue() self.selected = setting:GetValue() end
            setting.controls[dropdown] = true
            w.api.Settings.SetOnValueChangedCallback(setting:GetVariable(), function(_, changed, requested)
                assert(changed == setting)
                sent[#sent + 1] = requested
            end)
            w:set(key, value)
            assert(w.addon.profile.tankMarker == 2 and w.addon.profile.healerMarker == 3, key)
            assert(setting:GetValue() == seeded[key] and dropdown.selected == seeded[key], key)
            expect(sent, seeded[key], value)
        end
        for id = 1, 8 do
            local w = new({ [key] = id })
            assert(w.addon.profile[key] == id, key)
            w:set(key, 9 - id)
            assert(w.addon.profile[key] == 9 - id, key)
        end
    end
    local w = markedParty()
    w:set("tankMarker", 9)
    w:set("healerMarker", 9)
    assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4)
end)

test("new profiles use the first free ID after the counter runs out and survive a reload", function()
    local last = 2 ^ 53 - 1
    for _, counter in ipairs({ last, last + 1 }) do
        local db = { settingsVersion = 130, profilesVersion = 1, nextProfileID = counter, profiles = {
            [2] = { name = "Two", values = {} }, [last] = { name = "Last", values = {} } } }
        local w = client.fromSave(db)
        for _, id in ipairs({ 3, 4 }) do
            assert(w.addon.profiles.create(w.addon.character.profileID, "New " .. id))
            assert(w.addon.character.profileID == id and db.nextProfileID < last + 1)
        end
        assert(db.profiles[2].name == "Two" and db.profiles[last].name == "Last")
        w = reload(w)
        db = w.api.HoldThePullDB
        assert(w.addon.character.profileID == 4 and db.profiles[3].name == "New 3" and db.profiles[4].name == "New 4")
    end
    for _, case in ipairs({ { 5, true }, { last, true }, { last + 1, true }, { last + 1, false } }) do
        local counter, lastTaken = unpack(case)
        local w = client.fromSave({ settingsVersion = 130, profilesVersion = 1, nextProfileID = counter, profiles = {
            [2] = { name = "Two", values = { tankMarker = 1 } }, [4] = { name = "Four", values = { tankMarker = 2 } },
            [last] = lastTaken and { name = "Last", values = { tankMarker = 3 } } or nil } })
        local function create(id, marker)
            local function check()
                local nextID = w.api.HoldThePullDB.nextProfileID
                assert(w.addon.character.profileID == id, "fill the first gap once the counter runs out")
                assert(nextID >= 2 and nextID <= last and nextID % 1 == 0, "profile counter")
            end
            assert(w.addon.profiles.create(w.addon.character.profileID, "New " .. id))
            check()
            w:set("tankMarker", marker)
            w = reload(w)
            check()
        end
        create(3, 7)
        create(5, 8)
        local profiles = w.api.HoldThePullDB.profiles
        for id, marker in pairs({ [2] = 1, [3] = 7, [4] = 2, [5] = 8, [last] = lastTaken and 3 or nil }) do
            assert(profiles[id].values.tankMarker == marker, "keep each profile's settings")
        end
        for _, reloaded in ipairs({ false, true }) do
            assert(w.addon.profiles.switch(2) and w.addon.profiles.delete(2))
            if reloaded then w = reload(w) end
            create(2, 5)
        end
    end
    local db = { settingsVersion = 130, profilesVersion = 1, nextProfileID = last, profiles = {} }
    local w = client.fromSave(db)
    assert(w.addon.profiles.create(1, "Last") and w.addon.character.profileID == last)
    assert(w.addon.profiles.create(last, "Wrapped") and w.addon.character.profileID == 2 and db.nextProfileID == 3)
end)

test("a deleted profile returns other characters to Default even when a new profile takes the first free ID", function()
    local last, nines = 2 ^ 53 - 1, ("9"):rep(20)
    for _, case in ipairs({ { id = 2 }, { id = 2, generation = nines }, { id = last } }) do
        local id, generation, profiles, character = case.id, case.generation, {}, nil
        if id == 2 then
            profiles[2] = { name = "Old", generation = generation, values = { tankMarker = 8 } }
            character = { profileID = 2, profileGeneration = generation }
        end
        local w = client.fromSave({ settingsVersion = 130, profilesVersion = 1, nextProfileID = last,
            profileGeneration = generation and ("1" .. ("0"):rep(20)) or nil,
            profiles = profiles }, nil, nil, character)
        local actions, db = w.addon.profiles, w.api.HoldThePullDB
        assert(w.addon.character.profileID == (id == 2 and 2 or 1))
        assert(actions.create(w.addon.character.profileID, "Last") and w.addon.character.profileID == last)
        if id == 2 then assert(actions.switch(2)) else w:set("tankMarker", 8) end
        local function loadOther(saved)
            return client.fromSave(client.copySave(db), nil, nil, client.copySave(saved))
        end
        local other = client.copySave(w.api.HoldThePullCharDB)
        assert(loadOther(other).addon.character.profileID == id and loadOther(other).addon.profile.tankMarker == 8)

        assert(actions.delete(id) and actions.create(1, "New") and w.addon.character.profileID == 2)
        w:set("tankMarker", 7)
        if generation then assert(db.profiles[2].generation == "1" .. ("0"):rep(19) .. "1") end
        local again = reload(w)
        assert(again.addon.character.profileID == 2 and again.addon.profile.tankMarker == 7)
        local returned = loadOther(other)
        assert(returned.addon.character.profileID == 1 and returned.addon.profile.tankMarker == 6)
        returned = reload(returned)
        assert(returned.addon.character.profileID == 1 and returned.addon.profile.tankMarker == 6)
        local replacement = returned.api.HoldThePullDB.profiles[2]
        assert(replacement.name == "New" and replacement.values.tankMarker == 7)
    end
end)

-- Lays out the first General row and returns its Paused label with the row and initializer.
local function pausedRow(w)
    local first = settings.findRow(w.option.pages[1], "Show What's New")
    local function noop() end
    local control = { SetPoint = noop }
    local notice = { SetPoint = noop }
    function notice:SetText(text) self.text = text end
    function notice:SetShown(shown) self.shown = shown end
    function notice:Hide() self.shown = false end
    local row = {
        Init = noop, Release = noop, GetIndent = function() return 0 end,
        Checkbox = control, Button = control, Text = control, Tooltip = control,
        CreateFontString = function() return notice end,
    }
    first:InitFrame(row)
    return notice, first, row
end

test("General shows Paused through toggles, row reuse and a settings reset", function()
    local w = new({ enabled = false })
    local notice, first, row = pausedRow(w)
    assert(notice.shown and notice.text == "Paused")
    w.api.SlashCmdList.HTP("toggle")
    assert(not notice.shown)
    w.api.SlashCmdList.HTP("toggle")
    assert(notice.shown)
    first:Resetter(row)
    assert(not notice.shown)
    first:InitFrame(row)
    assert(notice.shown)
    settings.findRow(w.option, resetLabel).buttonClick()
    assert(notice.shown)
end)

test("Reset explains in private chat when combat blocks the button or its confirmation", function()
    local w = new({ enabled = false, doneMessage = "Ready." })
    local reset = settings.findRow(w.option, resetLabel).buttonClick
    local note = noticePrefix .. "You can change or reset profiles after combat.|r"
    w.deferReset = true
    setCombat(w, true)
    reset()
    expect(w.printed, note)
    assert(not w.dialog)
    setCombat(w, false)
    reset()
    setCombat(w, true)
    w.dialog:GetButton1():Click()
    expect(w.printed, note, note)
    setCombat(w, false)
    assert(w.dialog.shown and not w.addon.character.enabled and w.addon.profile.doneMessage == "Ready.")
    w.dialog:GetButton1():Click()
    assert(not w.dialog.shown and not w.addon.character.enabled and w.addon.profile.doneMessage == done)
    expect(w.chat)
end)

test("bottom Reset restores the page and discarded edits stay gone after reload", function()
    local w = new({ enabled = false, bannersEnabled = false, holdSound = false, doneSound = false,
        interruptedSound = false, manaSound = false,
        dungeons = false, bannerOpenWorld = false, announceOutOfMana = false, watchedSpell = "Flash Heal",
        message = "Wait.", doneMessage = "Ready.", interruptedMessage = "Fight.", outOfManaMessage = "Mana.",
        thankBuffers = true, thankOpenWorld = false, tankHealerMarks = true, tankMarker = 8, healerMarker = 1,
        markRaids = false, keepMarkIcons = true, minimap = { hide = true, minimapPos = 90 },
        showWhatsNew = false, showCompartment = false, seenVersions = { ["1.2.2"] = true, ["1.3.0"] = true },
        whatsNewWindow = { width = 700, height = 560, x = 12, y = -8 } })
    local reset = settings.findRow(w.option, resetLabel).buttonClick
    setCombat(w, true)
    reset()
    assert(not w.api.HoldThePullCharDB.enabled and w.option.settings.tankMarker:GetValue() == 8)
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
        assert(not w.addon.character.enabled and w.addon.character.watchedSpell == "Flash Heal")
        assert(db.minimap.hide and db.minimap.minimapPos == 90)
        assert(not db.showWhatsNew and not db.showCompartment)
        assert(sameSave(db.seenVersions, { ["1.2.2"] = true, ["1.3.0"] = true }))
        assert(sameSave(db.whatsNewWindow, { width = 700, height = 560, x = 12, y = -8 }))
        for key, value in pairs(new().addon.profile) do assert(w.addon.profile[key] == value, key) end
        if load == 1 then w = reload(w) end
    end
end)

test("bottom Reset skips a meal already in progress and announces the next one", function()
    local w = new({ breaksEnabled = false, bannersEnabled = false })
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

test("break messages keep the full saved suffix and fit the outgoing chat limit", function()
    local nearLimit = string.rep("a", 238)
    local cases = {
        { "HOLD THE PULL. Hold the pull. Quick drink.", "Quick drink.", nil, "Hold the pull. Quick drink." },
        { "HOLD THE PULL. Hold the pull.", "", nil, "HOLD THE PULL. " },
        { "Hold the pull Quick drink.", "Quick drink." },
        { "Hold the pull lever until I get back.", "lever until I get back." },
        { "Hold the pull.", "" },
        { "Hold the pulley.", "Hold the pulley." },
        { "Eating/drinking (food/mana break).", "Eating/drinking (food/mana break)." },
        { "Hold the pull." .. nearLimit .. "é", nearLimit .. "é" },
        { nearLimit .. "é!", nearLimit .. "é!", nearLimit .. "é" },
        { nearLimit .. "xé", nearLimit .. "xé", nearLimit .. "x" },
        { string.rep("x", 255), string.rep("x", 255), string.rep("x", 240) },
    }
    local openings = { "Hold the pull", "HOLD THE PULL", "hold the pull", "HoLd ThE PuLl" }
    local suffixes = { "Quick drink.", "food first!", "Wait.", "Élune waits  15s." }
    for index, separator in ipairs({ ".", ", ", "!", ": ", "\t" }) do
        local pick = (index - 1) % 4 + 1
        cases[#cases + 1] = { openings[pick] .. separator .. suffixes[pick], suffixes[pick] }
    end
    for _, case in ipairs(cases) do
        local w = new({ message = case[1] })
        local expected = case[2] == "" and "Hold the pull." or holdPrefix .. case[2]
        local sent = case[3] and holdPrefix .. case[3] or expected
        assert(w.addon.profile.message == expected, case[1])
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
            w = reload(w)
            assert(w.addon.profile.message == expected, case[1])
        end
    end
end)

test("Done and Interrupted settings stay independent across reloads", function()
    for _, savedReady in ipairs({ false, true }) do
        for _, interrupted in ipairs({ false, true }) do
            local ready = savedReady
            local w = new({ ready = ready, announceInterrupted = interrupted, message = "Hold the pull, short drink." })
            local case = ("Done %s, Interrupted %s"):format(tostring(ready), tostring(interrupted))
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
                if load < 3 then w = reload(w) end
            end
            w:set("announceInterrupted", true)
            assert(w.option.settings.ready:GetValue() == ready
                and w.option.settings.announceInterrupted:GetValue() == true, case)
        end
    end
end)

local function expectChatLines(w, message, suffix, doneText)
    local db = w.addon.profile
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
            assert(row.HoldPrefix.text == message:match("^Hold the pull[.,]"))
        end
        row.Editor:ClearFocus()
    end
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. message, "PARTY " .. doneText)
end

test("saved chat lines keep their punctuation and spacing across reloads", function()
    for _, suffix in ipairs({
        "  Élune  waits?!  休憩  ", "Eating or drinking.", "Eating or drinking. ", "Eating or drinking!",
        "Hold the pull timer until I refill.", "Quick drink.", "",
    }) do
        local message = suffix == "" and "Hold the pull." or "Hold the pull. " .. suffix
        for _, ready in ipairs({
            "Done eating/drinking.", "Done eating/drinking. ", "  Done eating/drinking.  Prêt?!  ",
        }) do
            local w = new({ message = message, doneMessage = ready })
            expectChatLines(w, message, suffix, ready)
            expectChatLines(reload(w), message, suffix, ready)
        end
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

test("chat editors strip pasted icon and name markup and preserve spacing", function()
    local w = new()
    editChatLines(w, "Wait |Aatlas:16:16|a here.", "Ready |Kq1|k now.")
    expectChatLines(w, holdPrefix .. "Wait  here.", "Wait  here.", "Ready  now.")
end)

test("the Hold editor preserves deliberate suffixes across reloads", function()
    for _, text in ipairs({
        "Hold the pulley.", "HOLD THE PULLEY.", "Hold the pullout line.", "Hold the pullquick drink.",
        "Hold the pull-up bar.", "Hold the pull's handle.", "HOLD THE PULL-UP BAR.", "HOLD THE PULL-DOWN MENU.",
        "Hold the Pull-Up Bar.", "Hold the Pull-Down Menu.", "Hold the pull-Quick drink.",
        "Hold the Pull-Hold the pulley.", "Hold the pull’s handle.", "Hold the pull‑up bar.",
        "Hold the pullʼs handle.", "Hold the pull＇s handle.", "Hold the pull‘s handle.", "Hold the pull_up position.",
        "Quick drink?!  HOLD THE PULL.", "Hold the pullQuick drink.", "Hold the pull—Quick drink.",
        "Hold the pull(quick drink)", "Hold the pull timer until I refill.", "eating/drinking (food/mana break).",
    }) do
        local w = new()
        editChatLines(w, text)
        expectChatLines(w, holdPrefix .. text, text, done)
        expectChatLines(reload(w), holdPrefix .. text, text, done)
    end
end)

test("the chat editors keep retyped defaults after reload", function()
    local w = new()
    local message, ready = "Hold the pull. Eating or drinking.", "Done eating/drinking."
    editChatLines(w, message, ready)
    expectChatLines(reload(w), holdPrefix .. "Eating or drinking.", "Eating or drinking.", ready)
end)

test("edits use a comma for a new suffix and a period when cleared", function()
    local w = new({ message = "Hold the pull. Wait for mana.", doneMessage = "Ready!" })
    for _, edit in ipairs({ { "A moment!", "Hold the pull, A moment!" }, { "", "Hold the pull." } }) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
        row.Editor:SetFocus()
        row.Editor:TypeText(edit[1])
        assert(row.HoldPrefix.text == edit[2]:match("^Hold the pull[.,]"))
        w = reload(w)
        expectChatLines(w, edit[2], edit[1], "Ready!")
    end
end)

test("a Break Chat Line with only spaces previews, saves and sends just the opening", function()
    for _, spaces in ipairs({ " ", "   " }) do
        local w = new()
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
        row.Editor:SetFocus()
        row.Editor:TypeText(spaces)
        local preview
        w.api.Settings.InitTooltip = function(_, body) preview = body end
        row.tooltipFunc()
        assert(preview:match("\n\n(.*)$") == "Hold the pull.")
        row.Editor:ClearFocus()
        assert(row.HoldPrefix.text == "Hold the pull." and row.Editor:GetText() == "")
        expectChatLines(reload(w), "Hold the pull.", "", done)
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
    local db = w.addon.profile
    local saved, character = client.copySave(w.api.HoldThePullDB), client.copySave(w.api.HoldThePullCharDB)
    assert(db.message == holdPrefix .. "Draft 1" and db.doneMessage == "Draft 2" and db.interruptedMessage == "Draft 3")
    rows[3].Editor:ClearFocus()
    setCombat(w, false)
    for i, row in ipairs(rows) do assert(row.Editor:GetText() == "Draft " .. i) end
    local loaded = client.fromSave(saved, nil, nil, character)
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
    assert(editor:GetText() == "HelloWorld" and w.addon.profile.message == holdPrefix .. "HelloWorld")

    local prefix = string.rep("x", 239)
    w = new({ message = prefix .. "|7é" })
    assert(w.addon.profile.message == holdPrefix .. prefix .. "7é")
    w:buffs(w:drink(1, 60))
    expect(w.chat, "PARTY " .. holdPrefix .. prefix .. "7")
end)

test("combat UI explains a blocked Reset and saves a blurred chat draft once after combat", function()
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
    expect(w.printed, retryNotice)
    expect(w.chat)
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

test("chat lines set from outside the editor are cleaned before they are saved or shown", function()
    for label, case in pairs({
        ["Break Chat Line"] = { "message", holdPrefix .. "Wait.", hold },
        ["Done Chat Line"] = { "doneMessage", "Wait.", done },
        ["Interrupted Chat Line"] = { "interruptedMessage", "Wait.", "Break interrupted, back in the fight." },
        ["Out of Mana Chat Line"] = { "outOfManaMessage", "Wait.", outOfMana },
    }) do
        local w = new()
        local key, cleaned, default = unpack(case)
        local setting = w.option.settings[key]
        local editor = settings.createMessageRow(w.api, settings.findRow(w.option, label)).Editor
        local function shows(line)
            assert(setting:GetValue() == line and w.addon.profile[key] == line, key)
            assert((key == "message" and holdPrefix or "") .. editor:GetText() == line, key)
        end
        setting:SetValue("|cffffffffWait.|r\n")
        shows(cleaned)
        assert(setting.notifications == 2)
        setting:SetValue(cleaned)
        shows(cleaned)
        assert(setting.notifications == 3)
        setting:SetValue(" \n ")
        shows(default)
    end
end)

test("an unchanged setting notification keeps the draft you are typing", function()
    for _, label in ipairs({ "Break Chat Line", "Done Chat Line" }) do
        local key = label == "Break Chat Line" and "message" or "doneMessage"
        local opening = key == "message" and holdPrefix or ""
        for _, fight in ipairs({ false, true }) do
            local w = new()
            local setting = w.option.settings[key]
            local editor = settings.createMessageRow(w.api, settings.findRow(w.option, label)).Editor
            local function notify() w.api.Settings.NotifyUpdate(setting:GetVariable()) end
            if fight then setCombat(w, true) end
            editor:SetFocus()
            for _, draft in ipairs({ "", "Wait for the healer." }) do
                editor:TypeText(draft)
                notify()
                assert(editor.focused and editor:GetText() == draft)
            end
            if fight then
                editor:ClearFocus()
                notify()
                assert(editor:GetText() == "Wait for the healer.")
                setCombat(w, false)
            else
                editor:ClearFocus()
            end
            assert(setting:GetValue() == opening .. "Wait for the healer.")
            assert(editor:GetText() == "Wait for the healer.")

            editor:SetFocus()
            editor:TypeText("Old draft.")
            setting:SetValue(opening .. "Changed elsewhere.")
            assert(editor:GetText() == "Changed elsewhere.")
        end
    end
end)

local function failUpdate(w, setting, update)
    local working = w.api.Settings.NotifyUpdate
    w.api.Settings.NotifyUpdate = function(variable)
        if variable == setting:GetVariable() then failing() end
        working(variable)
    end
    assert(not pcall(update))
    w.api.Settings.NotifyUpdate = working
end

test("a failed settings update keeps the chat line draft waiting for combat to end", function()
    local w = new()
    local setting = w.option.settings.doneMessage
    local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line")).Editor
    setCombat(w, true)
    editor:SetFocus()
    editor:TypeText("Go!")
    editor:ClearFocus()
    failUpdate(w, setting, w.addon.settings.refresh)
    w.api.Settings.NotifyUpdate(setting:GetVariable())
    setCombat(w, false)
    assert(setting:GetValue() == "Go!")
end)

test("a chat line scrolled away and back in combat keeps its draft through unchanged notifications", function()
    local w = new()
    local setting = w.option.settings.doneMessage
    local initializer = settings.findRow(w.option, "Done Chat Line")
    local row = settings.createMessageRow(w.api, initializer)
    setCombat(w, true)
    row.Editor:SetFocus()
    row.Editor:TypeText("Go!")
    row:Release()
    row:Init(initializer)
    w.api.Settings.NotifyUpdate(setting:GetVariable())
    assert(row.Editor:GetText() == "Go!" and setting:GetValue() == done)
    setCombat(w, false)
    assert(row.Editor:GetText() == "Go!" and setting:GetValue() == "Go!")

    local other = settings.findRow(w.option, "Interrupted Chat Line")
    local draft = w.option.settings.interruptedMessage:GetValue()
    setCombat(w, true)
    row.Editor:SetFocus()
    row.Editor:TypeText(draft)
    row:Release()
    row:Init(other)
    row.Editor:SetFocus()
    row.Editor:TypeText("Fight!")
    row:Release()
    row:Init(initializer)
    assert(row.Editor:GetText() == draft)
    setCombat(w, false)
    assert(setting:GetValue() == draft and w.option.settings.interruptedMessage:GetValue() == "Fight!")
end)

test("Reset clears a draft even when the saved chat line is already the default", function()
    local w = new()
    local setting = w.option.settings.doneMessage
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    row.Editor:SetFocus()
    row.Editor:TypeText("Go!")
    row.Reset:Click()
    assert(row.Editor:GetText() == done and not row.Editor.focused and setting:GetValue() == done)
    assert(not setting.notifications)
    w:event("PLAYER_LOGOUT")
    assert(w.addon.profile.doneMessage == done)
end)

test("chat line rows follow their parent settings and stop after release", function()
    local w = new()
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    for _, key in ipairs({ "ready", "meals", "breaksEnabled" }) do
        w:set(key, false)
        assert(not row.Editor.enabled and not row.Reset.enabled, key)
        w:set(key, true)
        assert(row.Editor.enabled and row.Reset.enabled, key)
    end
    for _, key in ipairs({ "dungeons", "raids", "openWorld" }) do w:set(key, false) end
    assert(not row.Editor.enabled)
    row:Release()
    for _, key in ipairs({ "ready", "meals", "breaksEnabled", "dungeons", "raids", "openWorld", "doneMessage" }) do
        assert(not next(w.option.settings[key].callbacks) and not next(w.option.settings[key].controls), key)
    end
    w:set("dungeons", true)
    w:set("doneMessage", "Go!")
    assert(not row.Editor.enabled and row.Editor:GetText() == done)
    row:Init(settings.findRow(w.option, "Interrupted Chat Line"))
    assert(row.Editor.enabled and row.Editor:GetText() == "Break interrupted, back in the fight.")
end)

test("a saved spell rank stays selected by name until its rank text loads", function()
    local spells = { { spellID = 205, name = "Frostbolt", cost = 35 } }
    local w = new({ watchedSpell = "205" }, function(world) client.setSpellBook(world, spells) end)
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    local function labels()
        local result = {}
        for i, choice in ipairs(choices()) do result[i] = choice.id .. "=" .. choice.label end
        return result
    end
    expect(labels(), "=Any Spell", "205=Frostbolt", "Frostbolt=Frostbolt (Highest Rank)")
    spells[1].subName = "Rank 2"
    w:event("SPELL_TEXT_UPDATE", 205)
    expect(labels(), "=Any Spell", "Frostbolt=Frostbolt (Highest Rank)", "205=Frostbolt (Rank 2)")
end)

for _, sound in ipairs({ false, true }) do
    test("local previews follow raid-warning color and holdSound=" .. tostring(sound), function()
        local random = generator()
        local r, g, b = random(255) / 255, random(255) / 255, random(255) / 255
        local w = new({ holdSound = sound, bannersEnabled = false, ownHold = false }, function(world)
            world.group = nil
            world.api.ChatTypeInfo = { RAID_WARNING = { r = r, g = g, b = b } }
        end)
        local warning = "Hold the pull, Mira is eating/drinking."
        settings.findRow(w.option, "Preview Banner").buttonClick()
        expect(w.warnings, warning)
        w.api.SlashCmdList.HTP("test")
        expect(w.warnings, warning, warning)
        for _, banner in ipairs(w.banners) do expect(banner.color, r, g, b) end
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
    expect(minimap.tooltip.lines, "HoldThePull", w.addon.strings.enUS.minimapOpen, w.addon.strings.enUS.minimapToggle)
    icon:GetScript("OnLeave")(icon)
    assert(not minimap.tooltip:IsShown())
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
    assert(w.api.HoldThePullCharDB.enabled == false)
    w:set("showCompartment", true)
    w:set("showCompartment", true)
    assert(#entries == 1 and entries[1] == entry)
    entry.func(nil, { buttonName = "LeftButton" }, menu)
    expect(w.openedCategories, w.option.id, w.option.id, w.option.id)
    slash("help")
    slash("toggle")
    assert(w.api.HoldThePullCharDB.enabled == true)
    expect(w.printed, pausedNotice,
        noticePrefix .. "- /htp opens Settings.|r"
            .. "\n|cffFF9C85- /htp test previews a banner just for you. Use it between fights.|r"
            .. "\n|cffFF9C85- /htp toggle pauses or resumes breaks, banners, thanks and markers."
            .. " Breaks you already announced in chat can still send a final chat message while paused.|r"
            .. "\n|cffFF9C85  Settings and toggle wait until combat ends."
            .. " Two toggle requests during the same fight cancel each other.|r"
            .. "\n|cffFF9C85- /htp marks hides or restores all party markers outside combat where markers are on."
            .. " If any marker is still showing, the first run hides them all and the next run brings them back.|r"
            .. "\n|cffFF9C85- /htp whatsnew opens What's New, even during a fight.|r"
            .. "\n|cffFF9C85- /htp help lists these commands and prints your active profile and whether"
            .. " HoldThePull is Running or Paused. You can also use /holdthepull.|r",
        noticePrefix .. "Active profile: Default · Paused|r", noticePrefix .. "Back on.|r")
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
    assert(w.api.HoldThePullCharDB.enabled == false)
    w:buffs(w:drink())
    w:buffs()
    w:advance(6)
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
    expect(w.sounds)
    expect(w.printed, pausedNotice)

    click(icon, "RightButton")
    assert(w.api.HoldThePullCharDB.enabled == true)
    expect(w.openedCategories, w.option.id, w.option.id)
    w:buffs(w:drink(2))
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
end)

test("selected spell, minimap position and shortcut visibility persist after reload and logout", function()
    local function start(db, reloading, character)
        return new(db, function(w)
            w.api.HoldThePullCharDB = character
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
    assert(not icon:GetScript("OnUpdate") and not icon.highlightLocked)
    w:set("minimap", false)
    w:event("PLAYER_LOGOUT")

    w = start(w.api.HoldThePullDB, true, w.api.HoldThePullCharDB)
    icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal")
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90)
    assert(not icon:IsShown() and #w.api.AddonCompartmentFrame.registeredAddons == 1)

    w:set("minimap", true)
    w:set("showCompartment", false)
    w:event("PLAYER_LOGOUT")

    w = start(w.api.HoldThePullDB, true, w.api.HoldThePullCharDB)
    icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(w.option.settings.watchedSpell:GetValue() == "Flash Heal")
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90)
    local compartment = w.api.AddonCompartmentFrame
    assert(icon:IsShown() and not compartment:IsShown() and #compartment.registeredAddons == 0)

    w:event("PLAYER_LOGOUT")
    w = start(w.api.HoldThePullDB)
    assert(w.option.settings.showCompartment:GetValue() == false and not w.api.AddonCompartmentFrame:IsShown())
end)

for _, enabled in ipairs({ true, false }) do
    test("slash and minimap toggles share a pending " .. (enabled and "pause" or "resume"), function()
        local w = new({ enabled = enabled })
        local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
        local click = icon:GetScript("OnClick")
        local slash = w.api.SlashCmdList.HTP
        local queued = enabled and pendingPause or noticePrefix .. "Will resume after combat.|r"
        local canceled = noticePrefix .. "Pending toggle canceled.|r"
        local backOn = noticePrefix .. "Back on.|r"
        local applied = enabled and pausedNotice or backOn

        setCombat(w, true)
        slash("toggle")
        expect(w.printed, queued)
        assert(w.api.HoldThePullCharDB.enabled == enabled)
        click(icon, "RightButton")
        expect(w.printed, queued, canceled)
        setCombat(w, false)
        assert(w.api.HoldThePullCharDB.enabled == enabled)
        expect(w.printed, queued, canceled)

        setCombat(w, true)
        click(icon, "RightButton")
        expect(w.printed, queued, canceled, queued)
        assert(w.api.HoldThePullCharDB.enabled == enabled)
        setCombat(w, false)
        assert(w.api.HoldThePullCharDB.enabled == (not enabled))
        expect(w.printed, queued, canceled, queued, applied)
        slash("toggle")
        assert(w.api.HoldThePullCharDB.enabled == enabled)
        expect(w.printed, queued, canceled, queued, applied, enabled and backOn or pausedNotice)
        expect(w.chat)
        expect(w.markers)
        expect(w.warnings)
        expect(w.sounds)
    end)
end

test("combat UI defers startup registration and runs queued slash actions once", function()
    local w = new(nil, function(world) world.combat = true end)
    local slash = w.api.SlashCmdList.HTP
    local db = w.api.HoldThePullCharDB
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
    expect(w.printed, retryNotice, retryNotice, pendingPause)

    setCombat(w, false)
    local option = w.option
    assert(db.enabled == false)
    expect(w.registeredCategories, "HoldThePull")
    expect(w.openedCategories, option.id)
    expect(w.warnings)
    expect(w.sounds)
    expect(w.printed, retryNotice, retryNotice, pendingPause, pausedNotice)

    setCombat(w, true)
    local preview = settings.findRow(option, "Preview Banner").buttonClick
    preview()
    expect(w.printed, retryNotice, retryNotice, pendingPause, pausedNotice, retryNotice)
    setCombat(w, false)
    assert(w.option == option and db.enabled == false)
    expect(w.registeredCategories, "HoldThePull")
    expect(w.openedCategories, option.id)
    expect(w.warnings)
    expect(w.sounds)
    preview()
    expect(w.warnings, ownBanner)
    expect(w.sounds, 8959)
    expect(w.printed, retryNotice, retryNotice, pendingPause, pausedNotice, retryNotice)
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
    assert(not icon:GetScript("OnUpdate") and not icon.highlightLocked and texture.texCoordWrites == writes)
    icon:GetScript("OnMouseUp")(icon)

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
    icon:GetScript("OnMouseDown")(icon)
    icon:GetScript("OnMouseUp")(icon)
    assert(texture.texCoordWrites == writes)
    setCombat(w, false)
    assert(not icon.isMouseDown)
    expect(texture.texCoord, unpack(releasedCoords))
    assert(texture.texCoordWrites == writes + 1)
    setCombat(w, true)
    setCombat(w, false)
    assert(texture.texCoordWrites == writes + 1)
end)

test("combat UI hides an open minimap tooltip as soon as you leave it and blocks new hover", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local entry = w.api.AddonCompartmentFrame.registeredAddons[1]
    local tip = minimap.tooltip
    icon:GetScript("OnEnter")(icon)
    assert(tip:IsOwned(icon) and tip:IsShown())
    local writes = #tip.writes

    setCombat(w, true)
    assert(tip:IsShown() and #tip.writes == writes)
    icon:GetScript("OnLeave")(icon)
    assert(not tip:IsShown() and #tip.writes == writes + 1 and tip.writes[writes + 1] == "Hide")
    icon:GetScript("OnEnter")(icon)
    assert(not tip:IsShown() and #tip.writes == writes + 1)
    setCombat(w, false)
    assert(not tip:IsShown() and #tip.writes == writes + 1)

    local row = {}
    entry.funcOnEnter(row)
    assert(tip:IsOwned(row) and tip:IsShown())
    writes = #tip.writes
    setCombat(w, true)
    entry.funcOnLeave({})
    assert(tip:IsOwned(row) and tip:IsShown() and #tip.writes == writes)
    entry.funcOnLeave(row)
    assert(not tip:IsShown() and #tip.writes == writes + 1 and tip.writes[writes + 1] == "Hide")
    setCombat(w, false)
    assert(not tip:IsShown() and #tip.writes == writes + 1)
end)

local function fadingSibling(minimap)
    local fades = { stops = 0, plays = 0 }
    minimap.objects.Sibling = {
        showOnMouseover = true,
        IsMouseOver = function() return fades.mouseOver == true end,
        SetAlpha = function(_, value) fades.alpha = value end,
        fadeOut = {
            Stop = function() fades.stops = fades.stops + 1 end,
            Play = function() fades.plays = fades.plays + 1 end,
        },
    }
    return fades
end

test("combat UI blocks a new compartment hover without touching the tooltip", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local entry = w.api.AddonCompartmentFrame.registeredAddons[1]
    local tip, fades = minimap.tooltip, fadingSibling(minimap)
    local writes = #tip.writes
    setCombat(w, true)
    entry.funcOnEnter({})
    assert(not tip:IsShown() and #tip.writes == writes)
    setCombat(w, false)

    icon:GetScript("OnEnter")(icon)
    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    writes = #tip.writes
    entry.funcOnEnter({})
    assert(not tip:IsShown() and #tip.writes == writes)
    setCombat(w, false)
    assert(#tip.writes == writes + 1 and tip.writes[writes + 1] == "Hide")
    assert(not tip:IsShown() and fades.plays == 1)
end)

test("leaving the minimap button in combat fades LibDBIcon's other buttons once after combat", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local tip, fades = minimap.tooltip, fadingSibling(minimap)
    icon:GetScript("OnEnter")(icon)
    assert(tip:IsOwned(icon) and tip:IsShown() and fades.alpha == 1 and fades.stops == 1 and fades.plays == 0)

    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    assert(not tip:IsShown() and fades.plays == 0)
    setCombat(w, false)
    assert(not tip:IsShown() and fades.plays == 1)
    setCombat(w, true)
    setCombat(w, false)
    assert(fades.plays == 1)

    icon:GetScript("OnEnter")(icon)
    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    local other = {}
    tip:SetOwner(other, "ANCHOR_LEFT")
    tip:Show()
    setCombat(w, false)
    assert(tip:IsOwned(other) and tip:IsShown() and fades.plays == 1)
end)

test("a newer minimap hover cancels the fade left over from combat", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local fades = fadingSibling(minimap)

    icon:GetScript("OnEnter")(icon)
    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    icon:GetScript("OnEnter")(icon)
    setCombat(w, false)
    assert(fades.plays == 0, "still over the button")
    icon:GetScript("OnLeave")(icon)
    assert(fades.plays == 1)

    icon:GetScript("OnEnter")(icon)
    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    w.api.Minimap:GetScript("OnEnter")(w.api.Minimap)
    setCombat(w, false)
    assert(fades.plays == 1, "still over the minimap")
    w.api.Minimap:GetScript("OnLeave")(w.api.Minimap)
    assert(fades.plays == 2)

    setCombat(w, true)
    icon:GetScript("OnEnter")(icon)
    icon:GetScript("OnLeave")(icon)
    setCombat(w, false)
    assert(fades.plays == 2, "a hover that began in combat showed nothing to fade")

    icon:GetScript("OnEnter")(icon)
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnDragStop")(icon)
    assert(fades.plays == 3)
    icon:GetScript("OnLeave")(icon)
    assert(fades.plays == 3, "the drag already faded them")

    local stops = fades.stops
    icon:GetScript("OnDragStart")(icon)
    assert(fades.stops == stops + 1 and not minimap.tooltip:IsShown(), "a second drag shows them again")
    icon:GetScript("OnLeave")(icon)
    icon:GetScript("OnEnter")(icon)
    assert(fades.plays == 3 and not minimap.tooltip:IsShown(), "the button is still being dragged")
    icon:GetScript("OnDragStop")(icon)
    assert(fades.plays == 4)
end)

test("a minimap fade left over from combat waits while the mouse is on another button or the minimap", function()
    for _, over in ipairs({ "sibling", "minimap", "neither" }) do
        local w = new()
        local minimap = w.api.LibStub("LibDBIcon-1.0")
        local icon = minimap:GetMinimapButton("HoldThePull")
        local fades = fadingSibling(minimap)
        icon:GetScript("OnEnter")(icon)
        setCombat(w, true)
        icon:GetScript("OnLeave")(icon)
        fades.mouseOver, w.api.Minimap.mouseOver = over == "sibling", over == "minimap"
        setCombat(w, false)
        assert(fades.plays == (over == "neither" and 1 or 0), over)
        icon:GetScript("OnLeave")(icon)
        assert(fades.plays == (over == "neither" and 1 or 0), over .. " kept the old hover")

        icon:GetScript("OnEnter")(icon)
        icon:GetScript("OnLeave")(icon)
        assert(not minimap.tooltip:IsShown() and fades.plays == (over == "neither" and 2 or 1), over)
    end
end)

test("another addon's OnLeave wrapper still gets one fade in and out of combat", function()
    for depth = 1, 2 do
        local w = new()
        local minimap = w.api.LibStub("LibDBIcon-1.0")
        local icon = minimap:GetMinimapButton("HoldThePull")
        local fades, forwarded = fadingSibling(minimap), {}
        for level = 1, depth do
            local ours = icon:GetScript("OnLeave")
            icon:SetScript("OnLeave", function(frame, ...)
                forwarded[#forwarded + 1] = level .. " " .. tostring(...)
                ours(frame, ...)
            end)
            w.addon.minimap.refresh()
        end
        for round, fight in ipairs({ true, false, true }) do
            icon:GetScript("OnEnter")(icon)
            if fight then setCombat(w, true) end
            icon:GetScript("OnLeave")(icon, "motion")
            if fight then
                assert(#forwarded == (round - 1) * depth and fades.plays == round - 1)
                setCombat(w, false)
            end
            assert(fades.plays == round and #forwarded == round * depth and not minimap.tooltip:IsShown())
            assert(forwarded[#forwarded] == "1 motion")
        end
        icon:GetScript("OnLeave")(icon)
        assert(fades.plays == 3)
    end
end)

test("a drag interrupted by combat leaves hover working on other minimap buttons", function()
    local w = new({ minimap = { minimapPos = 225 } })
    local icons = w.api.LibStub("LibDBIcon-1.0")
    icons:Register("Sibling", { icon = "sibling", OnTooltipShow = function(tip) tip:AddLine("Sibling") end }, {})
    local icon, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
    icon:GetScript("OnMouseDown")(icon)
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnUpdate")(icon, 0.1)
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90)
    setCombat(w, true)
    icon:GetScript("OnDragStop")(icon)
    sibling:GetScript("OnEnter")(sibling)
    assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown())
    sibling:GetScript("OnLeave")(sibling)
    setCombat(w, false)
    assert(not icon.isMouseDown and w.api.HoldThePullDB.minimap.minimapPos == 90)
end)

for _, case in ipairs({ { "whatsNew", "load" }, { "whatsNew", "onEvent" }, { "settings", "register" },
    { "minimap", "refresh" } }) do
    local module, method = unpack(case)
    test(("an error in %s.%s at login still leaves break alerts working"):format(module, method), function()
        local w = new(nil, nil, function(world, loaded)
            client.recordErrors(world)
            world.addon[module][method] = failing
            loaded()
            world:event("PLAYER_LOGIN")
            world:event("PLAYER_ENTERING_WORLD", true, false)
        end)
        assert(#w.errors > 0 and w.api.SlashCmdList.HTP)
        w:buffs(w:drink())
        setCombat(w, true)
        w:buffs()
        setCombat(w, false)
        w:buffs(w:drink(2))
        expect(w.chat, "PARTY " .. hold, "PARTY Break interrupted, back in the fight.", "PARTY " .. hold)
        for _, message in ipairs(w.errors) do assert(message == "simulated failure") end
    end)
end

test("an error in any step after combat still ends the fight for breaks and runs the other steps", function()
    for _, case in ipairs({ { "settings", "register" }, { "spellBook", "afterCombat" }, { nil, "applyPendingMessage" },
        { "minimap", "afterCombat" }, { "access", "afterCombat" }, { "whatsNew", "onEvent" } }) do
        local module, method = case[1], case[2]
        local w = new()
        local errors = client.recordErrors(w)
        setCombat(w, true)
        w.api.SlashCmdList.HTP("")
        local target = module and w.addon[module] or w.addon
        target[method] = failing
        setCombat(w, false)
        expect(errors, "simulated failure")
        if module ~= "access" then expect(w.openedCategories, w.option.id) end
        w:buffs(w:drink())
        expect(w.chat, "PARTY " .. hold)
    end
end)

test("the minimap shortcut copes with a missing, claimed or late button", function()
    local function start(change)
        local w = new(nil, nil, function(world, loaded)
            client.recordErrors(world)
            local stub = world.api.LibStub
            world.icons, world.broker = stub("LibDBIcon-1.0"), stub("LibDataBroker-1.1")
            change(world)
            loaded()
            world:event("PLAYER_LOGIN")
            world:event("PLAYER_ENTERING_WORLD", true, false)
        end)
        assert(#w.api.AddonCompartmentFrame.registeredAddons == 1)
        return w
    end

    for _, break_ in ipairs({
        function(w) w.broker.NewDataObject = function() end end,
        function(w) w.icons.Register = function() end end,
    }) do
        local w = start(break_)
        expect(w.errors)
        assert(not w.icons:GetMinimapButton("HoldThePull"))
        w:set("minimap", false)
        setCombat(w, true)
        setCombat(w, false)
        expect(w.errors)
    end

    for _, claim in ipairs({ { db = {} }, { db = { lock = true } }, {}, { locked = true } }) do
        local w = start(function(world)
            world.broker.RegisterCallback({}, "LibDataBroker_DataObjectCreated", function(_, name, launcher)
                world.icons:Register(name, launcher, claim.db)
                if claim.locked then world.icons:Lock(name) end
            end)
        end)
        expect(w.errors)
        local button = w.icons:GetMinimapButton("HoldThePull")
        if claim.locked or claim.db and claim.db.lock then
            assert(button.db.lock and not button:GetScript("OnDragStart"))
            w.icons:Unlock("HoldThePull")
        end
        button:GetScript("OnDragStart")(button)
        button:GetScript("OnUpdate")(button)
        button:GetScript("OnDragStop")(button)
        assert(w.api.HoldThePullDB.minimap.minimapPos == 90, "the dragged position was not saved")
        setCombat(w, true)
        button:GetScript("OnDragStart")(button)
        assert(not button:GetScript("OnUpdate"))
        setCombat(w, false)
        w:set("minimap", false)
        assert(not button:IsShown())
        expect(w.errors)
    end

    local foreign
    local w = start(function(world)
        foreign = world.broker:NewDataObject("HoldThePull", { icon = "foreign" })
    end)
    expect(w.errors)
    assert(not w.icons:GetMinimapButton("HoldThePull"))
    w.icons:Register("HoldThePull", foreign, {})
    local claimed = w.icons:GetMinimapButton("HoldThePull")
    local enter = claimed:GetScript("OnEnter")
    w:set("minimap", false)
    assert(claimed:IsShown() and claimed:GetScript("OnEnter") == enter, "another addon's button was changed")
    expect(w.errors)

    w = start(function(world)
        local compartment = world.api.AddonCompartmentFrame
        local working = compartment.RegisterAddon
        compartment.RegisterAddon = function(self, entry)
            compartment.RegisterAddon = failing
            working(self, entry)
            failing()
        end
    end)
    expect(w.errors, "simulated failure")
    assert(w.icons:GetMinimapButton("HoldThePull"):IsShown())
    w:set("minimap", false)
    expect(w.errors, "simulated failure", "simulated failure")
    assert(not w.icons:GetMinimapButton("HoldThePull"):IsShown())

    local register
    w = start(function(world) register, world.icons.Register = world.icons.Register, failing end)
    expect(w.errors, "simulated failure")
    w.icons.Register = register
    setCombat(w, true)
    setCombat(w, false)
    assert(w.icons:GetMinimapButton("HoldThePull"):IsShown())
    assert(#w.api.AddonCompartmentFrame.registeredAddons == 1)
    expect(w.errors, "simulated failure")
end)

test("the minimap button stays guarded when LibDBIcon locks, unlocks or refreshes it", function()
    local w = new()
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    local function script(name) return button:GetScript(name)(button) end

    icons:Lock("HoldThePull")
    w.addon.minimap.refresh()
    assert(not button:GetScript("OnDragStart") and not button:GetScript("OnDragStop"))

    for _, restore in ipairs({ "Unlock", "Refresh" }) do
        icons[restore](icons, "HoldThePull")
        setCombat(w, true)
        script("OnDragStart")
        assert(not button.highlightLocked and not button:GetScript("OnUpdate"), restore)
        setCombat(w, false)
        script("OnMouseDown")
        script("OnDragStart")
        assert(button.highlightLocked and button:GetScript("OnUpdate"))
        setCombat(w, true)
        script("OnDragStop")
        assert(not button.highlightLocked and not button:GetScript("OnUpdate"))
        setCombat(w, false)
        assert(not button.isMouseDown)
        setCombat(w, true)
        script("OnDragStart")
        assert(not button.highlightLocked and not button:GetScript("OnUpdate"))
        setCombat(w, false)
    end

    script("OnMouseDown")
    script("OnDragStart")
    icons:Lock("HoldThePull")
    script("OnMouseUp")
    assert(not button.highlightLocked and not button:GetScript("OnUpdate") and not button.isMouseDown)

    local fades = fadingSibling(icons)
    script("OnEnter")
    assert(icons.tooltip:IsOwned(button) and fades.alpha == 1)
end)

local function loadIcons(w, version)
    local file = assert(io.open("HoldThePull/Libs/LibDBIcon-1.0.lua"))
    local source, bumped = file:read("*a"):gsub("DBICON10_MINOR = %d+", "DBICON10_MINOR = " .. version)
    file:close()
    assert(bumped == 1)
    setfenv(assert(loadstring(source)), w.api)()
end

test("a live LibDBIcon upgrade refreshes every sibling script without adding button keys", function()
    local scripts = { "OnDragStart", "OnDragStop", "OnEnter", "OnLeave", "OnClick", "OnMouseDown", "OnMouseUp" }
    for _, locked in ipairs({ false, true }) do
        local w = new()
        local icons = w.api.LibStub("LibDBIcon-1.0")
        if locked then icons:Lock("HoldThePull") end
        icons:Register("Sibling", { icon = "sibling", OnTooltipShow = function(tip) tip:AddLine("Sibling") end }, {})
        local sibling, before = icons:GetMinimapButton("Sibling"), {}
        for _, script in ipairs(scripts) do before[script] = assert(sibling:GetScript(script), script) end

        -- A new key can skip a button depending on the order of traversal.
        local objects, added = icons.objects, 0
        setmetatable(objects, { __newindex = function(t, key, value)
            added = added + 1
            rawset(t, key, value)
        end })
        loadIcons(w, 1000)
        setmetatable(objects, nil)
        assert(icons.objects == objects)
        local stale = 0
        for script, original in pairs(before) do
            local current = assert(sibling:GetScript(script), script)
            if current == original then stale = stale + 1 end
        end
        assert(added == 0 and stale == 0, ("new keys = %d, stale sibling scripts = %d"):format(added, stale))

        -- The drag guard must already work before ADDON_LOADED.
        local button = icons:GetMinimapButton("HoldThePull")
        if locked then
            assert(not button:GetScript("OnDragStart") and not button:GetScript("OnDragStop"))
            icons:Unlock("HoldThePull")
        end
        button:GetScript("OnDragStart")(button)
        sibling:GetScript("OnEnter")(sibling)
        assert(button:GetScript("OnUpdate") and icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown())
        button:GetScript("OnDragStop")(button)
    end
end)

test("a newer LibDBIcon loaded later gets the same drag guards", function()
    local w = new()
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    icons:Register("Sibling", { icon = "sibling", OnTooltipShow = function(tip) tip:AddLine("Sibling") end }, {})
    local sibling = icons:GetMinimapButton("Sibling")
    loadIcons(w, 1000)
    w:event("ADDON_LOADED", "LaterAddon")
    setCombat(w, true)
    button:GetScript("OnDragStart")(button)
    assert(not button:GetScript("OnUpdate"))
    setCombat(w, false)
    icons:Unlock("HoldThePull")
    setCombat(w, true)
    button:GetScript("OnDragStart")(button)
    assert(not button:GetScript("OnUpdate"))

    loadIcons(w, 1001)
    w:set("minimap", false)
    w:event("ADDON_LOADED", "LaterAddon")
    button:GetScript("OnDragStart")(button)
    assert(not button:GetScript("OnUpdate"), "an upgrade during a fight left the drag unguarded")
    assert(button:IsShown(), "the button was hidden during a fight")
    setCombat(w, false)
    assert(not button:IsShown())
    button:GetScript("OnDragStart")(button)
    setCombat(w, true)
    button:GetScript("OnDragStop")(button)
    sibling:GetScript("OnEnter")(sibling)
    assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown())
end)

test("a LibDBIcon upgrade during a fight keeps a waiting fade off the button under the mouse", function()
    local w = new()
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    button:GetScript("OnEnter")(button)
    setCombat(w, true)
    button:GetScript("OnLeave")(button)
    loadIcons(w, 1000)
    w:event("ADDON_LOADED", "LaterAddon")
    local fades = fadingSibling(icons)
    fades.mouseOver = true
    setCombat(w, false)
    assert(fades.plays == 0)
end)

test("a minimap button keeps another addon's OnUpdate and passes every script argument on", function()
    local seen
    local names = { "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnDragStart", "OnDragStop" }
    local w = new(nil, nil, function(world, loaded)
        world.api.LibStub("LibDBIcon-1.0").RegisterCallback({}, "LibDBIcon_IconCreated", function(_, button)
            for _, name in ipairs(names) do
                local original = button:GetScript(name)
                button:SetScript(name, function(frame, ...)
                    seen[#seen + 1] = name .. " " .. table.concat({ ... }, " ")
                    if name == "OnDragStart" then
                        frame.isMouseDown = true
                        frame:SetScript("OnUpdate", function(_, elapsed) seen[#seen + 1] = "OnUpdate " .. elapsed end)
                    else
                        original(frame, ...)
                    end
                end)
            end
        end)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    local function script(name, ...) button:GetScript(name)(button, ...) end

    for _, fight in ipairs({ false, true }) do
        seen = {}
        script("OnEnter", "a", "b")
        script("OnMouseDown", "LeftButton")
        script("OnDragStart", "LeftButton", "c")
        script("OnUpdate", 0.25)
        if fight then setCombat(w, true) end
        if fight then script("OnUpdate", 0.5) end
        script("OnDragStop", "d")
        setCombat(w, false)
        script("OnEnter", "e")
        if fight then setCombat(w, true) end
        script("OnLeave", "f", "g")
        setCombat(w, false)
        script("OnMouseDown", "RightButton")
        if fight then setCombat(w, true) end
        script("OnMouseUp", "RightButton", "h")
        setCombat(w, false)
        expect(seen, "OnEnter a b", "OnMouseDown LeftButton", "OnDragStart LeftButton c", "OnUpdate 0.25",
            "OnDragStop d", "OnEnter e", "OnLeave f g", "OnMouseDown RightButton", "OnMouseUp RightButton h")
        assert(not button:GetScript("OnUpdate"))
    end

    local function foreign() end
    for _, action in ipairs({ "click", "drag", "locked click" }) do
        for _, fight in ipairs({ false, true }) do
            if action == "locked click" then icons:Lock("HoldThePull") end
            button:SetScript("OnUpdate", foreign)
            script("OnMouseDown", "LeftButton")
            assert(button.isMouseDown)
            if fight then setCombat(w, true) end
            if action == "drag" then script("OnDragStop") end
            script("OnMouseUp", "LeftButton")
            setCombat(w, false)
            assert(not button.isMouseDown and button:GetScript("OnUpdate") == foreign, action)
            button:SetScript("OnUpdate", nil)
        end
    end
end)

test("the minimap button works with scripts another addon removed or replaced", function()
    local moved
    local w = new(nil, nil, function(world, loaded)
        world.api.LibStub("LibDBIcon-1.0").RegisterCallback({}, "LibDBIcon_IconCreated", function(_, button)
            for _, name in ipairs({ "OnMouseDown", "OnMouseUp", "OnDragStop" }) do button:SetScript(name, nil) end
            button:SetScript("OnDragStart", function() moved = true end)
        end)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    for _, name in ipairs({ "OnMouseDown", "OnMouseUp", "OnDragStop" }) do assert(not button:GetScript(name)) end
    button:GetScript("OnDragStart")(button)
    assert(moved and not button:GetScript("OnUpdate"))
end)

test("a drag still ends when another addon wraps the minimap button's drag scripts", function()
    local w = new()
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    for _, name in ipairs({ "OnDragStart", "OnDragStop" }) do
        local ours = button:GetScript(name)
        button:SetScript(name, function(frame) ours(frame) end)
    end
    w.addon.minimap.refresh()
    for _, fight in ipairs({ false, true }) do
        button:GetScript("OnDragStart")(button)
        assert(button.highlightLocked and button:GetScript("OnUpdate"))
        if fight then setCombat(w, true) end
        button:GetScript("OnDragStop")(button)
        assert(not button.highlightLocked and not button:GetScript("OnUpdate"))
        if fight then setCombat(w, false) end
        assert(not button.isMouseDown)
    end
end)

local function startWithIcons(change)
    return new(nil, nil, function(world, loaded)
        change(world.api.LibStub("LibDBIcon-1.0"), world)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
end

local function whenCreated(icons, change)
    icons.RegisterCallback({}, "LibDBIcon_IconCreated", function(_, button) change(button) end)
end

test("reading LibDBIcon's drag scripts leaves every other addon's button alone", function()
    local other, start
    local w = startWithIcons(function(icons)
        icons:Register("HoldThePullStandIn", { icon = "other" }, {})
        other = icons:GetMinimapButton("HoldThePullStandIn")
        start = other:GetScript("OnDragStart")
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    assert(icons:GetMinimapButton("HoldThePullStandIn") == other and other:GetScript("OnDragStart") == start)
    assert(#icons:GetButtonList() == 2)
end)

test("a finished drag fades the other minimap buttons only once the mouse is off them all", function()
    for _, over in ipairs({ "sibling", "minimap", "button", "neither" }) do
        for _, fight in ipairs({ false, true }) do
            local w = new()
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button, fades = icons:GetMinimapButton("HoldThePull"), fadingSibling(icons)
            local coords = button.icon.texCoord[1]
            button:GetScript("OnDragStart")(button)
            fades.mouseOver, w.api.Minimap.mouseOver = over == "sibling", over == "minimap"
            button.mouseOver = over == "button"
            if fight then setCombat(w, true) end
            button:GetScript("OnDragStop")(button)
            if fight then setCombat(w, false) end
            assert(not button.isMouseDown and button.icon.texCoord[1] == coords)
            assert(fades.plays == (over == "neither" and 1 or 0), over)
            button:GetScript("OnLeave")(button)
            assert(fades.plays == ((over == "neither" or over == "button") and 1 or 0), over)
        end
    end
end)

test("a drag that LibDBIcon started for another addon ends without blocking hover", function()
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            local start = button:GetScript("OnDragStart")
            button:SetScript("OnDragStart", function(frame) start(frame) end)
        end)
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    button:GetScript("OnDragStart")(button)
    button:GetScript("OnDragStop")(button)
    button:GetScript("OnEnter")(button)
    assert(icons.tooltip:IsOwned(button) and icons.tooltip:IsShown())
end)

test("another addon's drag stop wrapper keeps the button under the mouse from fading", function()
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            local stop = button:GetScript("OnDragStop")
            button:SetScript("OnDragStop", function(frame, ...) stop(frame, ...) end)
        end)
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button, fades = icons:GetMinimapButton("HoldThePull"), fadingSibling(icons)
    button:GetScript("OnDragStart")(button)
    fades.mouseOver = true
    button:GetScript("OnDragStart")(button)
    button:GetScript("OnDragStop")(button)
    assert(not button.isMouseDown and fades.plays == 0)
end)

test("a drag another addon starts through LibDBIcon ends through LibDBIcon after one of ours was cut short", function()
    local libraryStart, swallowStop
    local w = startWithIcons(function(icons)
        icons:Register("Sibling", { icon = "sibling", OnTooltipShow = function(tip) tip:AddLine("Sibling") end }, {})
        whenCreated(icons, function(button)
            local start, stop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
            button:SetScript("OnDragStart", function(frame) (libraryStart or start)(frame) end)
            button:SetScript("OnDragStop", function(frame)
                if swallowStop then frame.isMouseDown = false else stop(frame) end
            end)
        end)
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
    swallowStop = true
    button:GetScript("OnDragStart")(button)
    button:GetScript("OnDragStop")(button)
    swallowStop, libraryStart = false, sibling:GetScript("OnDragStart")
    button:GetScript("OnDragStart")(button)
    button:GetScript("OnDragStop")(button)
    sibling:GetScript("OnEnter")(sibling)
    assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), "LibDBIcon still thinks a drag is running")
end)

test("releasing the mouse ends a drag that lost its OnUpdate and leaves the next click alone", function()
    local seen = {}
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            for _, name in ipairs({ "OnMouseUp", "OnDragStop" }) do
                local original = button:GetScript(name)
                button:SetScript(name, function(frame)
                    seen[#seen + 1] = name
                    original(frame)
                end)
            end
        end)
    end)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local function script(name) button:GetScript(name)(button) end
    for _, fight in ipairs({ false, true }) do
        seen = {}
        script("OnMouseDown")
        script("OnDragStart")
        button:SetScript("OnUpdate", nil)
        if fight then setCombat(w, true) end
        script("OnMouseUp")
        assert(not button.highlightLocked)
        script("OnDragStop")
        if fight then setCombat(w, false) end
        assert(not button.isMouseDown)
        expect(seen, "OnDragStop")
    end

    script("OnDragStart")
    button:SetScript("OnUpdate", nil)
    button.isMouseDown = false
    script("OnMouseDown")
    script("OnMouseUp")
    expect(seen, "OnDragStop", "OnMouseUp")
end)

local function assertHoverAfterInterruptedDrag(w)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    icons:Register("Sibling", { icon = "sibling", OnTooltipShow = function(tip) tip:AddLine("Sibling") end }, {})
    local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
    button:GetScript("OnMouseDown")(button)
    button:GetScript("OnDragStart")(button)
    assert(button:GetScript("OnUpdate"))
    setCombat(w, true)
    button:GetScript("OnDragStop")(button)
    sibling:GetScript("OnEnter")(sibling)
    assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), "the drag blocked another button's hover")
    setCombat(w, false)
    assert(not button.isMouseDown)
end

test("a drag wrapped when LibDBIcon creates the button leaves other buttons' hover working in combat", function()
    for _, claimed in ipairs({ false, true }) do
        local starts = 0
        local w = startWithIcons(function(icons, world)
            whenCreated(icons, function(button)
                local start = button:GetScript("OnDragStart")
                button:SetScript("OnDragStart", function(frame, ...)
                    starts = starts + 1
                    start(frame, ...)
                end)
            end)
            if not claimed then return end
            world.api.LibStub("LibDataBroker-1.1").RegisterCallback({}, "LibDataBroker_DataObjectCreated",
                function(_, name, launcher) icons:Register(name, launcher, {}) end)
        end)
        assertHoverAfterInterruptedDrag(w)
        assert(starts == 1)
    end
end)

test("another addon's button registered under our name keeps LibDBIcon's own scripts", function()
    for _, copied in ipairs({ false, true }) do
        local foreign
        local w = startWithIcons(function(icons, world)
            local broker = world.api.LibStub("LibDataBroker-1.1")
            if not copied then
                foreign = broker:NewDataObject("HoldThePull", { icon = "foreign" })
                return
            end
            broker.RegisterCallback({}, "LibDataBroker_DataObjectCreated", function(_, name, launcher)
                icons:Register(name, { icon = "copy", OnClick = launcher.OnClick,
                    OnTooltipShow = launcher.OnTooltipShow }, {})
            end)
        end)
        local icons = w.api.LibStub("LibDBIcon-1.0")
        if foreign then icons:Register("HoldThePull", foreign, {}) end
        icons:Register("Sibling", { icon = "sibling" }, {})
        local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
        for _, name in ipairs({ "OnDragStart", "OnDragStop", "OnEnter", "OnLeave" }) do
            assert(button:GetScript(name) and button:GetScript(name) == sibling:GetScript(name), name)
        end
    end
end)

test("LibDBIcon's other callbacks keep every argument, including trailing nils", function()
    local w = new()
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local counts = {}
    icons.RegisterCallback({}, "OtherEvent", function(_, ...) counts[#counts + 1] = select("#", ...) end)
    icons.callbacks:Fire("OtherEvent")
    icons.callbacks:Fire("OtherEvent", 1)
    icons.callbacks:Fire("OtherEvent", 1, nil, nil)
    expect(counts, 0, 1, 3)
end)

test("the minimap drag guards recover when LibDBIcon's drag scripts cannot be read at first", function()
    for _, problem in ipairs({ "error", "no stop script" }) do
        local broken = true
        local w = startWithIcons(function(icons)
            local unlock = icons.Unlock
            icons.Unlock = function(self, name)
                if not broken then return unlock(self, name) end
                if problem == "error" then failing() end
                local button = self.objects[name]
                self.objects[name] = { SetScript = function(_, script, handler)
                    if script == "OnDragStart" then button:SetScript(script, handler) end
                end }
                unlock(self, name)
                self.objects[name] = button
            end
            whenCreated(icons, function(button)
                for _, name in ipairs({ "OnDragStart", "OnDragStop" }) do
                    local original = button:GetScript(name)
                    button:SetScript(name, function(frame, ...) original(frame, ...) end)
                end
            end)
        end)
        local icons = w.api.LibStub("LibDBIcon-1.0")
        local button = icons:GetMinimapButton("HoldThePull")
        button:GetScript("OnDragStart")(button)
        button:GetScript("OnDragStop")(button)
        button:GetScript("OnEnter")(button)
        assert(icons.tooltip:IsOwned(button) and icons.tooltip:IsShown(), "the drag never ended for LibDBIcon")
        button:GetScript("OnLeave")(button)

        local unlock, refresh, fire = icons.Unlock, icons.Refresh, icons.callbacks.Fire
        w.addon.minimap.refresh()
        broken = false
        w.addon.minimap.refresh()
        assert(icons.Unlock == unlock and icons.Refresh == refresh and icons.callbacks.Fire == fire, "wrapped twice")
        assertHoverAfterInterruptedDrag(w)
        icons.objects.Sibling = nil
        icons:Unlock("HoldThePull")
        local fades = fadingSibling(icons)
        button:GetScript("OnDragStart")(button)
        fades.mouseOver = true
        button:GetScript("OnDragStop")(button)
        assert(fades.plays == 0, problem)
        icons.objects.Sibling = nil
        loadIcons(w, 1000)
        w:event("ADDON_LOADED", "LaterAddon")
        assert(icons.callbacks.Fire == fire, "an upgrade wrapped the callbacks twice")
    end
end)

test("a button created while an upgraded LibDBIcon cannot be read keeps other buttons' hover working", function()
    local w = startWithIcons(function(icons) icons.Register = function() end end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    assert(not icons:GetMinimapButton("HoldThePull"))
    -- LibDBIcon keeps the CreateFrame it loads with.
    local createFrame = w.api.CreateFrame
    w.api.CreateFrame = dofile("tests/minimap-api.lua")({})
    loadIcons(w, 1000)
    w.api.CreateFrame = createFrame
    local unlock, broken = icons.Unlock, true
    icons.Unlock = function(...)
        if broken then failing() end
        return unlock(...)
    end
    whenCreated(icons, function(button)
        local start = button:GetScript("OnDragStart")
        button:SetScript("OnDragStart", function(frame, ...) start(frame, ...) end)
    end)
    w:event("ADDON_LOADED", "LaterAddon")
    assert(icons:GetMinimapButton("HoldThePull"))
    broken = false
    w.addon.minimap.refresh()
    assertHoverAfterInterruptedDrag(w)
end)

test("other addons' OnLeave cleanup runs once even when the minimap fade has to wait", function()
    for _, when in ipairs({ "created", "later", "upgraded" }) do
        for depth = 0, 2 do
            local cleaned, broken = {}, false
            local function wrapLeave(button, level)
                local leave = button:GetScript("OnLeave")
                button:SetScript("OnLeave", function(frame, ...)
                    if broken then failing() end
                    cleaned[level] = (cleaned[level] or 0) + 1
                    assert(select("#", ...) == 2 and (...) == "motion")
                    leave(frame, ...)
                end)
            end
            local w = startWithIcons(function(icons)
                if when ~= "created" then return end
                whenCreated(icons, function(button)
                    for level = 1, depth do wrapLeave(button, level) end
                end)
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button = icons:GetMinimapButton("HoldThePull")
            if when == "upgraded" then
                loadIcons(w, 1000)
                w:event("ADDON_LOADED", "LaterAddon")
            end
            if when ~= "created" then
                for level = 1, depth do
                    wrapLeave(button, level)
                    w.addon.minimap.refresh()
                end
            end
            local fades = fadingSibling(icons)
            local function hover() button:GetScript("OnEnter")(button) end
            local function leave() button:GetScript("OnLeave")(button, "motion", nil) end
            local function check(count, plays, reason)
                for level = 1, depth do assert(cleaned[level] == count, reason) end
                assert(fades.plays == plays, reason)
            end

            hover()
            setCombat(w, true)
            leave()
            fades.mouseOver = true
            setCombat(w, false)
            check(1, 0, "over a sibling")
            fades.mouseOver = false

            local other = {}
            for round, fight in ipairs({ true, false }) do
                hover()
                if fight then
                    setCombat(w, true)
                    leave()
                end
                icons.tooltip:SetOwner(other, "ANCHOR_LEFT")
                icons.tooltip:Show()
                if fight then setCombat(w, false) else leave() end
                check(1 + round, 0, "another tooltip is open")
                assert(icons.tooltip:IsOwned(other) and icons.tooltip:IsShown())
            end

            if depth > 0 then
                hover()
                broken = true
                assert(not pcall(leave))
                broken = false
            end
            hover()
            leave()
            check(4, 1, "nothing to wait for")
        end
    end
end)

test("other addons' OnLeave cleanup still runs once when the mouse crosses the minimap before combat ends", function()
    for _, path in ipairs({ "stays", "leaves", "returns" }) do
        local cleaned = 0
        local w = startWithIcons(function(icons)
            whenCreated(icons, function(button)
                local leave = button:GetScript("OnLeave")
                button:SetScript("OnLeave", function(frame)
                    cleaned = cleaned + 1
                    leave(frame)
                end)
            end)
        end)
        local icons, map = w.api.LibStub("LibDBIcon-1.0"), w.api.Minimap
        local button, fades = icons:GetMinimapButton("HoldThePull"), fadingSibling(icons)
        button:GetScript("OnEnter")(button)
        setCombat(w, true)
        button:GetScript("OnLeave")(button)
        map:GetScript("OnEnter")(map)
        if path ~= "stays" then map:GetScript("OnLeave")(map) end
        if path == "returns" then
            button:GetScript("OnEnter")(button)
            button:GetScript("OnLeave")(button)
        end
        local plays = path == "stays" and 0 or 1
        assert(cleaned == 0 and fades.plays == plays)
        setCombat(w, false)
        assert(cleaned == 1 and fades.plays == plays, path)
        setCombat(w, true)
        setCombat(w, false)
        button:GetScript("OnEnter")(button)
        button:GetScript("OnLeave")(button)
        assert(cleaned == 2 and fades.plays == plays + 1, path)
    end
end)

test("an error in another addon's minimap script after combat does not skip the other waiting updates", function()
    local w = startWithIcons(function(icons, world)
        client.recordErrors(world)
        whenCreated(icons, function(button)
            for _, name in ipairs({ "OnMouseUp", "OnLeave" }) do
                button:SetScript(name, function() error(name, 0) end)
            end
        end)
    end)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    button:GetScript("OnEnter")(button)
    button:GetScript("OnMouseDown")(button)
    setCombat(w, true)
    button:GetScript("OnMouseUp")(button)
    button:GetScript("OnLeave")(button)
    w:set("minimap", false)
    assert(button:IsShown())
    setCombat(w, false)
    expect(w.errors, "OnMouseUp", "OnLeave")
    assert(not button:IsShown())
end)

test("releasing the minimap button keeps an OnUpdate that another addon just set", function()
    local function first() end
    local function second() end
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            local up = button:GetScript("OnMouseUp")
            button:SetScript("OnMouseUp", function(frame, ...)
                up(frame, ...)
                frame:SetScript("OnUpdate", second)
            end)
        end)
    end)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    button:SetScript("OnUpdate", first)
    button:GetScript("OnMouseDown")(button)
    button:GetScript("OnMouseUp")(button)
    assert(button:GetScript("OnUpdate") == second)
end)

test("locking the minimap button mid-drag clears its highlight even after another addon sets OnUpdate", function()
    local w = new()
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    local function foreign() end
    button:GetScript("OnDragStart")(button)
    button:SetScript("OnUpdate", foreign)
    icons:Lock("HoldThePull")
    button:GetScript("OnMouseUp")(button)
    assert(not button.highlightLocked and not button.isMouseDown and button:GetScript("OnUpdate") == foreign)
end)

test("locking the minimap button clears its highlight after another addon's drag start removes OnUpdate", function()
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            local start = button:GetScript("OnDragStart")
            button:SetScript("OnDragStart", function(frame)
                start(frame)
                frame:SetScript("OnUpdate", nil)
            end)
        end)
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    button:GetScript("OnMouseDown")(button)
    button:GetScript("OnDragStart")(button)
    assert(button.highlightLocked and not button:GetScript("OnUpdate"))
    icons:Lock("HoldThePull")
    button:GetScript("OnMouseUp")(button)
    assert(not button.highlightLocked and button.isMouseDown == false)
end)

test("a button another addon registered first keeps that addon's drag scripts", function()
    local drags = 0
    local w = startWithIcons(function(icons, world)
        world.api.LibStub("LibDataBroker-1.1").RegisterCallback({}, "LibDataBroker_DataObjectCreated",
            function(_, name, launcher) icons:Register(name, launcher, {}) end)
        whenCreated(icons, function(button)
            local start = button:GetScript("OnDragStart")
            button:SetScript("OnDragStart", function(frame)
                drags = drags + 1
                start(frame)
            end)
        end)
    end)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    button:GetScript("OnDragStart")(button)
    assert(drags == 1 and button:GetScript("OnUpdate"))
end)

test("a drag is saved after another addon refreshes the minimap button with its own table", function()
    local w = new({ minimap = { minimapPos = 225 } })
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    icons:Refresh("HoldThePull", {})
    button:GetScript("OnDragStart")(button)
    button:GetScript("OnUpdate")(button)
    button:GetScript("OnDragStop")(button)
    w.addon.minimap.refresh()
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90 and button.db.minimapPos == 90)
    assert(math.abs(button.point[4]) < 1e-6 and math.abs(button.point[5] - 105) < 1e-6)
end)

test("minimap scripts keep trailing nil arguments and recover after an OnLeave error", function()
    local seen, failure = {}, nil
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            for _, name in ipairs({ "OnLeave", "OnMouseUp" }) do
                local original = button:GetScript(name)
                button:SetScript(name, function(frame, ...)
                    seen[#seen + 1] = name .. " " .. select("#", ...)
                    original(frame, ...)
                    if failure then error(failure, 0) end
                end)
            end
        end)
    end)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    button:GetScript("OnEnter")(button)
    button:GetScript("OnLeave")(button, "motion", nil, nil)
    button:GetScript("OnMouseDown")(button)
    button:GetScript("OnMouseUp")(button, "LeftButton", nil)
    expect(seen, "OnLeave 3", "OnMouseUp 2")

    failure = "simulated failure"
    button:GetScript("OnEnter")(button)
    local ok, problem = pcall(button:GetScript("OnLeave"), button)
    assert(not ok and problem == failure)
    button:GetScript("OnLeave")(button)
    expect(seen, "OnLeave 3", "OnMouseUp 2", "OnLeave 0")
end)

test("LibDBIcon places the saved angle at login and follows the minimap's scale while dragging", function()
    local function at(button, degrees)
        local anchor, relative, side, x, y = unpack(button.point)
        assert(anchor == "CENTER" and relative == button:GetParent() and side == "CENTER")
        assert(math.abs(x - 105 * math.cos(math.rad(degrees))) < 1e-6)
        assert(math.abs(y - 105 * math.sin(math.rad(degrees))) < 1e-6)
    end
    for _, hide in ipairs({ false, true }) do
        for _, saved in ipairs({ false, 0, 37.5, 300 }) do
            local w = new({ minimap = { hide = hide, minimapPos = saved or nil } }, nil, function(world, loaded)
                loaded()
                assert(not world.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull").point)
                world:event("PLAYER_LOGIN")
                world:event("PLAYER_ENTERING_WORLD", true, false)
            end)
            local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
            assert(button:IsShown() == not hide)
            at(button, saved or 225)
            w:set("minimap", true)
            assert(button:IsShown())
            at(button, saved or 225)

            w.api.Minimap.scale = 2
            w.api.GetCursorPosition = function() return 400, 200 end
            button:GetScript("OnDragStart")(button)
            button:GetScript("OnUpdate")(button)
            button:GetScript("OnDragStop")(button)
            at(button, 0)
            assert(w.api.HoldThePullDB.minimap.minimapPos == 0)
            w = reload(w)
            at(w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull"), 0)
        end
    end
end)

local affordable, insufficientMana, unavailable = { true, false }, { false, true }, { false, false }

local function manaWorld(db, items, class, reloading, character, combat, lockdown)
    items = items or { { spellID = 2050, name = "Lesser Heal", cost = 30 } }
    class = class or "Priest"
    return new(db, function(w)
        if character then w.api.HoldThePullCharDB = character end
        local checked
        w.usability = affordable
        w.reloading, w.combat = reloading, combat
        if lockdown ~= nil then w.api.InCombatLockdown = function() return lockdown end end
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

test("out of mana can post immediately after a break interruption in the same fight", function()
    local w = manaWorld()
    w:buffs(w:drink())
    w.aurasSecret = true
    setCombat(w, true)
    local interrupted = "PARTY Break interrupted, back in the fight."
    expect(w.chat, "PARTY " .. hold, interrupted)
    w:manaError(affordable)
    expect(w.chat, "PARTY " .. hold, interrupted, "PARTY " .. outOfMana)
    client.expectAudibleBanners(w, ownBanner, miraInterrupted, "Mira is out of mana.")
end)

test("out of mana posts once for ten failed casts in one fight and resets for the next fight", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    local line = "PARTY " .. outOfMana
    setCombat(w, true)
    for _ = 1, 10 do w:manaError(insufficientMana) end
    expect(w.chat, line)
    expect(w.chatSentAt, 0)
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
    assert(w.api.HoldThePullCharDB.watchedSpell == "Frostbolt")
end)

test("out of mana keeps Frostbolt Rank 2 after learning Rank 3 and reloading", function()
    local w = manaWorld({ announceOutOfMana = true }, frostboltThroughRank2, "Mage")
    local choice = settings.findRow(w.option, "Mana Check Spell").choices()[4]
    assert(choice.id == "205" and choice.label == "Frostbolt (Rank 2)")
    w:set("watchedSpell", choice.id)
    assert(w.api.HoldThePullCharDB.watchedSpell == "205")
    w:manaError(affordable, 205)
    client.setSpellBook(w, frostboltThroughRank3)
    w:event("SPELLS_CHANGED")
    w:manaError(affordable, 205)
    w:event("PLAYER_LOGOUT")
    w = manaWorld(client.copySave(w.api.HoldThePullDB), frostboltThroughRank3, "Mage", true, w.api.HoldThePullCharDB)
    assert(w.option.settings.watchedSpell:GetValue() == "205" and w.api.HoldThePullCharDB.watchedSpell == "205")
    w:manaError(affordable, 205)
end)

test("Mana Check Spell uses the saved exact rank or Highest Rank after a reload in combat", function()
    for _, case in ipairs({ { "205", 205 }, { "Frostbolt", 837 } }) do
        local w = manaWorld({ announceOutOfMana = true }, frostboltThroughRank3, "Mage", true,
            { watchedSpell = case[1] }, true)
        w:manaError(insufficientMana, case[2])
        expect(w.chat, "PARTY " .. outOfMana)
    end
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

test("out of mana stays quiet while eating or drinking and works again in a fight or after the break", function()
    for _, kind in ipairs({ "food", "drink" }) do
        for _, fight in ipairs({ false, true }) do
            local w = manaWorld({ announceOutOfMana = true })
            w:buffs(w[kind](w))
            w:nextFrame()
            w:manaError(insufficientMana)
            expect(w.chat, "PARTY " .. hold)
            expect(w.warnings, ownBanner)
            if fight then setCombat(w, true) else w:buffs() end
            w:manaError(insufficientMana)
            assert(w.chat[3] == "PARTY " .. outOfMana, "the mana alert did not come back")
        end
    end
end)

test("out of mana stays silent when only a lower rank of the selected spell is learned", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "205" }, {
        { spellID = 116, name = "Frostbolt", subName = "Rank 1", cost = 25 },
    }, "Mage")
    local choice = settings.findRow(w.option, "Mana Check Spell").choices()[2]
    assert(choice.id == "205" and choice.label == "Previous Spell Unavailable")
    assert(w:manaError(insufficientMana) == nil)
    expect(w.chat)
end)

test("choosing Any Spell replaces an unavailable spell", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "2061" })
    assert(w:manaError(insufficientMana) == nil)
    expect(w.chat)
    w:set("watchedSpell", "")
    assert(w.api.HoldThePullCharDB.watchedSpell == "")
    w:manaError(insufficientMana)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana retries empty login costs after two seconds without a spell change", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" }, {
        { spellID = 2050, name = "Lesser Heal" },
    })
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    assert(choices()[2].label == "Previous Spell Unavailable")
    client.setSpellBook(w, { { spellID = 2050, name = "Lesser Heal", cost = 30 } })
    w:advance(1.5)
    assert(choices()[2].label == "Previous Spell Unavailable")
    expect(w.chat)
    w:advance(0.5)
    assert(choices()[2].id == "Lesser Heal")
    w:manaError(insufficientMana, 2050)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("Mana Check Spell shows rank text received in combat only after combat ends", function()
    local spell = { spellID = 2050, name = "Lesser Heal", subName = "", cost = 30 }
    local w = manaWorld(nil, { spell })
    local choices = settings.findRow(w.option, "Mana Check Spell").choices
    setCombat(w, true)
    spell.subName = "Rank 1"
    w:event("SPELL_TEXT_UPDATE", 2050)
    assert(#choices() == 2)
    setCombat(w, false)
    local entries = choices()
    assert(#entries == 3 and entries[3].id == "2050" and entries[3].label == "Lesser Heal (Rank 1)")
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
    assert(choices()[2].label == "Previous Spell Unavailable")
    expect(w.chat)
    setCombat(w, false)
    assert(choices()[3].id == "Renew")
    w:manaError(insufficientMana, 139)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana watches the highest rank of a saved spell on each healing class", function()
    for _, case in ipairs({
        { "Priest", "Heal", 2054, 6063 }, { "Druid", "Healing Touch", 5185, 9889 },
        { "Paladin", "Holy Light", 635, 1042 }, { "Shaman", "Healing Wave", 331, 25357 },
    }) do
        local class, name, lower, higher = unpack(case)
        local w = manaWorld({ announceOutOfMana = true, watchedSpell = name }, {
            { spellID = higher, name = name, cost = 100 },
            { spellID = lower, name = name, cost = 25, lowRank = true },
        }, class)
        assert(w.option.settings.watchedSpell:GetValue() == name, class)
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

test("Any Spell remembers a mana alert across reloads until reset or a fresh login", function()
    local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    w:manaError(affordable, 2050)
    expect(w.chat)
    w:set("watchedSpell", "")
    w:event("UI_ERROR_MESSAGE", "OTHER", "Not enough mana")
    expect(w.chat)
    assert(w:manaError(affordable) == nil)
    expect(w.chat, "PARTY " .. outOfMana)
    w:event("PLAYER_LOGOUT")
    local saved = client.copySave(w.api.HoldThePullDB)
    w = manaWorld(client.copySave(saved), {}, nil, true)
    assert(w.option.settings.announceOutOfMana:GetValue() and w.option.settings.watchedSpell:GetValue() == "")
    w:manaError(insufficientMana)
    expect(w.chat)
    expect(w.warnings)
    expect(w.markers)
    settings.findRow(w.option, resetLabel).buttonClick()
    w:manaError(insufficientMana)
    expect(w.chat, "PARTY " .. outOfMana)
    expect(w.warnings, "Mira is out of mana.")

    w = manaWorld(saved, {})
    assert(w:manaError(affordable) == nil)
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("out of mana works again after a reload only if a new fight started", function()
    for _, case in ipairs({
        { before = false, after = true, sends = true },
        { before = false, after = false },
        { before = true, after = true },
    }) do
        local w = manaWorld({ announceOutOfMana = true })
        if case.before then setCombat(w, true) end
        w:manaError(insufficientMana)
        expect(w.chat, "PARTY " .. outOfMana)
        assert(#w.markers == 1)
        w:event("PLAYER_LOGOUT")
        w = manaWorld(client.copySave(w.api.HoldThePullDB), nil, nil, true, nil, case.after)
        w:manaError(insufficientMana)
        w:manaError(insufficientMana)
        expect(w.chat, case.sends and "PARTY " .. outOfMana or nil)
        assert(#w.markers == (case.sends and 1 or 0))
    end
end)

-- After a reload during a fight, Forever 1.60.1 can still report no lockdown at PLAYER_ENTERING_WORLD.
for _, sameFight in ipairs({ false, true }) do
    test("a reload before lockdown reads true " .. (sameFight and "keeps out of mana quiet in the same fight"
        or "lets out of mana post in a new fight"), function()
        local w = manaWorld({ announceOutOfMana = true })
        if sameFight then setCombat(w, true) end
        w:manaError(insufficientMana)
        expect(w.chat, "PARTY " .. outOfMana)
        w:event("PLAYER_LOGOUT")
        local db = client.copySave(w.api.HoldThePullDB)
        assert(db.inCombat == (sameFight or nil))
        w = manaWorld(db, nil, nil, true, nil, true, false)
        w:manaError(insufficientMana)
        w:manaError(insufficientMana)
        expect(w.chat, not sameFight and "PARTY " .. outOfMana or nil)
        assert(#w.markers == (sameFight and 0 or 1))
    end)
end

test("a reload before lockdown reads true skips idle buff scans until the fight ends", function()
    local w = manaWorld(nil, nil, nil, true, nil, true, false)
    local auras, reads = w.api.C_UnitAuras, 0
    for _, name in ipairs({ "GetAuraDataByIndex", "GetAuraDataByAuraInstanceID" }) do
        local read = auras[name]
        auras[name] = function(...)
            reads = reads + 1
            return read(...)
        end
    end
    w:buffs(w:drink())
    w:event("UNIT_AURA", "player", { addedAuras = { w:drink() } })
    assert(reads == 0, "a reloaded fight read " .. reads .. " buffs")
    expect(w.chat)
    setCombat(w, false)
    assert(reads > 0)
    expect(w.chat, "PARTY " .. hold)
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

test("out of mana stays quiet on warriors and rogues without erasing saved choices", function()
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = manaWorld({ watchedSpell = "Lesser Heal", announceOutOfMana = true }, {}, class)
        assert(w.option.settings.announceOutOfMana:GetValue() == false, class)
        local db = w.addon.profile
        assert(db.announceOutOfMana == true and w.addon.character.watchedSpell == "Lesser Heal", class)
        assert(w:manaError(insufficientMana) == nil)
        expect(w.chat)

        assert(#settings.findRow(w.option, "Mana Check Spell").choices() == 1)
        assert(not w.option.settings.ownMana:GetValue() and not w.option.settings.shareMana:GetValue())
        assert(w.addon.profiles.create(1, "Raid"))
        assert(w.addon.profile.announceOutOfMana and w.addon.profile.ownMana and w.addon.profile.shareMana)
        local muted = manaWorld({ announceOutOfMana = false, ownMana = false, shareMana = false,
            outOfManaMessage = "Wait.", manaSound = false, groupMana = false }, {}, class)
        local values = muted.addon.profile
        muted:set("outOfManaMessage", "Changed")
        muted:defaults(muted.option.pages[2])
        muted:defaults(muted.option.pages[3])
        assert(not values.announceOutOfMana and not values.ownMana and not values.shareMana)
        assert(values.outOfManaMessage == "Wait." and values.manaSound and values.groupMana)
        settings.findRow(muted.option, resetLabel).buttonClick()
        assert(not values.announceOutOfMana and not values.ownMana and not values.shareMana)
        assert(values.outOfManaMessage == "Wait.")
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
    w.api.C_RestrictedActions = {
        GetAddOnRestrictionState = function(kind)
            assert(kind == w.api.Enum.AddOnRestrictionType.Chat)
            return state
        end,
    }
    if state == 0 then w:event("ADDON_RESTRICTION_STATE_CHANGED", w.api.Enum.AddOnRestrictionType.Chat, state) end
end

local blockedManaNotice = noticePrefix .. "Your Out of mana alert was blocked and didn't go out.|r"

test("a boss fight holds shared banners but Forever's outgoing message warning doesn't", function()
    for _, locked in ipairs({ false, true }) do
        local w = manaWorld({ breaksEnabled = false, watchedSpell = "Lesser Heal" })
        local function expectShared(...)
            local kinds = {}
            for index, marker in ipairs(w.markers) do kinds[index] = assert(marker:match("^PARTY (%u%d):%x+")) end
            expect(kinds, ...)
        end
        w.locked = locked
        w:manaError(insufficientMana)
        if locked then
            expectShared()
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        expectShared("M1")
        w.locked = locked
        w:buffs(w:drink(1))
        if locked then
            expectShared("M1")
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
        end
        expectShared("M1", "D3")
        w:nextFrame()
        w.locked = locked
        w:buffs()
        if locked then
            expectShared("M1", "D3")
        else
            expectShared("M1", "D3", "F1")
            w:buffs(w:drink(2))
            w:nextFrame()
            setCombat(w, true)
            expectShared("M1", "D3", "F1", "D3", "I1")
        end
        expect(w.chat)
        assert(w.blockedCalls == 0)
    end
end)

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

test("pausing during combat cancels queued thanks and a waiting out of mana alert", function()
    local w = manaWorld({ thankBuffers = true, announceOutOfMana = true, watchedSpell = "Lesser Heal" })
    w.playerUnits.party2, w.casting = true, "Lesser Heal"
    w:advance(1)
    w:buffs(buffFrom("party2"))
    setCombat(w, true)
    w.casting, w.locked = nil, true
    w:manaError(insufficientMana, 2050)
    w.api.SlashCmdList.HTP("toggle")
    assert(w.api.HoldThePullCharDB.enabled)
    w.locked = false
    setCombat(w, false)
    expect(w.printed, pendingPause, pausedNotice)
    expect(w.emotes)
    expect(w.chat)
    expect(w.markers)

    w.api.SlashCmdList.HTP("toggle")
    addedBuffs(w, buffFrom("party2"))
    expect(w.emotes, "THANK party2")
end)

test("pausing and resuming before chat unlocks drops a queued out of mana alert", function()
    local w = manaWorld({ announceOutOfMana = true })
    setCombat(w, true)
    w.locked = true
    w:manaError(insufficientMana)
    expect(w.warnings, "Mira is out of mana.")
    w.api.SlashCmdList.HTP("toggle")
    setCombat(w, false)
    assert(not w.api.HoldThePullCharDB.enabled)
    w.api.SlashCmdList.HTP("toggle")
    assert(w.api.HoldThePullCharDB.enabled)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat)
    expect(w.markers)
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

test("Any Spell ignores spells outside 10% to 36% of maximum mana when chat opens", function()
    for _, cost in ipairs({ 9, 37 }) do
        local w = manaWorld({ announceOutOfMana = true }, { { spellID = 2050, name = "Lesser Heal", cost = cost } })
        w.mana, w.manaMax = secret, 100
        setChatRestriction(w, 2)
        w:manaError(insufficientMana)
        setChatRestriction(w, 0)
        expect(w.chat)
        expect(w.markers)
        expect(w.printed, blockedManaNotice)
    end
end)

test("Any Spell tooltips and blocked alerts agree on retrying only when still low", function()
    local option, rows = new().option, {}
    for _, row in ipairs(option.rows) do
        if row.setting then rows[row.setting] = row end
    end
    for _, key in ipairs({ "announceOutOfMana", "shareMana" }) do
        local tooltip = assert(rows[option.settings[key]], key):GetTooltip()
        if type(tooltip) == "function" then tooltip = tooltip() end
        tooltip = tooltip:lower()
        assert(tooltip:find("any spell checks again later and tells your group if you're still low", 1, true), key)
        assert(not tooltip:find("%d"), key .. " should explain the retry without numbers")
    end

    local min, target, max = 10, 30, 36
    local below, above = target - 1, target + 1
    for _, case in ipairs({
        { send = false, spells = { { min - 1, insufficientMana } } },
        { send = true, spells = { { min, insufficientMana } } },
        { send = true, spells = { { max, insufficientMana } } },
        { send = false, spells = { { max + 1, insufficientMana } } },
        { send = true, spells = { { below, affordable }, { target, insufficientMana }, { above, affordable } } },
        { send = false, spells = { { below, insufficientMana }, { target, affordable }, { above, insufficientMana } } },
        { send = true, spells = { { target, unavailable }, { below, insufficientMana } } },
        { send = true, spells = { { above, affordable }, { below, insufficientMana } } },
    }) do
        local book, states = {}, {}
        for id, spell in ipairs(case.spells) do
            local cost, state = unpack(spell)
            book[id] = { spellID = id, name = "Spell " .. cost, cost = cost }
            states[id] = state
        end
        local w = manaWorld({ announceOutOfMana = true }, book)
        w.mana, w.manaMax = secret, 100
        setChatRestriction(w, 2)
        w:manaError(insufficientMana)
        expect(w.chat)
        expect(w.markers)
        expect(w.warnings, "Mira is out of mana.")

        w.api.C_Spell.IsSpellUsable = function(id) return unpack(states[id]) end
        setChatRestriction(w, 0)
        expect(w.chat, case.send and "PARTY " .. outOfMana or nil)
        assert(#w.markers == (case.send and 1 or 0))
        if case.send then assert(w.markers[1]:match("^PARTY M1:%x+$")) end
        expect(w.warnings, "Mira is out of mana.")
    end
end)

test("blocked mana sharing rechecks the picked spell without repeating chat or the local banner", function()
    for _, state in ipairs({ insufficientMana, affordable }) do
        local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal" })
        client.lockDuringSend(w)
        w:manaError(insufficientMana)
        expect(w.markers)
        w.locked, w.usability = false, state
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

test("a blocked mana alert with an unreadable roster gives one private notice", function()
    local w = manaWorld({ announceOutOfMana = false, ownMana = false, watchedSpell = "Lesser Heal" })
    w.roster.party1 = { secret }
    w.locked = true
    w:manaError(insufficientMana)
    w:manaError(insufficientMana)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.printed, blockedManaNotice)
    expect(w.markers)
end)

test("out of mana drops a disabled, muted, reset or changed spell warning silently", function()
    for _, key in ipairs({ "enabled", "shareMana", "reset", "watchedSpell" }) do
        local w = manaWorld({ announceOutOfMana = key ~= "shareMana" })
        w.locked = true
        w:manaError(insufficientMana)
        if key == "reset" then settings.findRow(w.option, resetLabel).buttonClick()
        elseif key == "watchedSpell" then w:set(key, "Lesser Heal")
        else w:set(key, false) end
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.printed)
        expect(w.chat)
        expect(w.markers)
    end

    for _, toggle in ipairs({ "on", "off then on", "off" }) do
        local w = manaWorld({ announceOutOfMana = toggle ~= "on", watchedSpell = "Lesser Heal" })
        setChatRestriction(w, 2)
        w:manaError(insufficientMana)
        if toggle ~= "on" then w:set("announceOutOfMana", false) end
        if toggle ~= "off" then w:set("announceOutOfMana", true) end
        setChatRestriction(w, 0)
        expect(w.chat)
        expect(w.printed)
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY M1:%x+$"))
    end
end)

test("turning off mana chat keeps only a waiting banner that is still shared", function()
    for _, case in ipairs({ { shared = true }, { shared = false }, { shared = true, mutedLater = true } }) do
        local w = manaWorld({ shareMana = case.shared, watchedSpell = "Lesser Heal" })
        setChatRestriction(w, 2)
        w:manaError(insufficientMana)
        w:set("announceOutOfMana", false)
        if case.mutedLater then w:set("shareMana", false) end
        setChatRestriction(w, 0)
        expect(w.chat)
        expect(w.printed)
        assert(#w.markers == (case.shared and not case.mutedLater and 1 or 0))
        expect(w.warnings, "Mira is out of mana.")
    end
end)

test("your own mana banner shows once while a throttled group banner tries again on later casts", function()
    for _, reloads in ipairs({ false, true }) do
        local w = manaWorld({ announceOutOfMana = false, watchedSpell = "Lesser Heal" })
        local attempts = client.captureSends(w, { 3, 8 })
        w:manaError(insufficientMana)
        w:manaError(insufficientMana)
        assert(#attempts == 2)
        expect(w.markers)
        client.expectAudibleBanners(w, "Mira is out of mana.")
        if reloads then
            w:event("PLAYER_LOGOUT")
            w = manaWorld(client.copySave(w.api.HoldThePullDB), nil, nil, true,
                client.copySave(w.api.HoldThePullCharDB))
            assert(w.addon.character.watchedSpell == "Lesser Heal")
        end
        for _ = 1, 3 do w:manaError(insufficientMana) end
        assert(#w.markers == 1 and w.markers[1]:match("^PARTY M1:%x+$"))
        client.expectAudibleBanners(w, not reloads and "Mira is out of mana." or nil)
        setCombat(w, true)
        w:manaError(insufficientMana)
        assert(#w.markers == 2 and #w.warnings == (reloads and 1 or 2))
    end
end)

test("switching to a profile that shares mana alerts retries only a throttled group banner", function()
    for _, throttled in ipairs({ false, true }) do
        local w = manaWorld({ watchedSpell = "Lesser Heal" })
        assert(w.addon.profiles.create(1, "Personal"))
        w:set("announceOutOfMana", false)
        w:set("shareMana", throttled)
        local attempts = client.captureSends(w, { throttled and 3 or nil })
        w:manaError(insufficientMana)
        assert(#attempts == (throttled and 1 or 0))
        w:set("profileID", 1)
        for _ = 1, 2 do w:manaError(insufficientMana) end
        local line = "PARTY " .. outOfMana
        expect(w.chat, throttled and line or nil)
        assert(#w.markers == (throttled and 1 or 0))
        client.expectAudibleBanners(w, "Mira is out of mana.")
        setCombat(w, true)
        w:manaError(insufficientMana)
        expect(w.chat, line, throttled and line or nil)
        assert(#w.markers == (throttled and 2 or 1))
        client.expectAudibleBanners(w, "Mira is out of mana.", "Mira is out of mana.")
    end
end)

test("out of mana stays quiet for a dead or released player", function()
    for _, state in ipairs({ "dead", "ghost" }) do
        local w = manaWorld({ watchedSpell = "Lesser Heal" })
        w[state] = true
        w:manaError(insufficientMana)
        expect(w.chat)
        expect(w.markers)
        expect(w.warnings)
        w[state] = false
        w:manaError(insufficientMana)
        expect(w.chat, "PARTY " .. outOfMana)
    end
end)

test("a second reload before login settles keeps sent mana alerts and finished breaks", function()
    local finish = "F1:dd36002000abcdef00000002"
    for _, newFight in ipairs({ false, true }) do
        local w = manaWorld({ watchedSpell = "Lesser Heal" })
        w:receive(finish, "Lin")
        w:manaError(insufficientMana)
        expect(w.warnings, linDone, "Mira is out of mana.")
        w:event("PLAYER_LOGOUT")
        local sequence = assert(w.api.HoldThePullDB.markerSequence)
        local function reloadAgain(world, loaded)
            loaded()
            world:event("PLAYER_LOGIN")
            world:event("PLAYER_ENTERING_WORLD", false, true)
            world:event("PLAYER_LOGOUT")
        end
        w = new(client.copySave(w.api.HoldThePullDB), function(world) world.combat = newFight end, reloadAgain,
            client.copySave(w.api.HoldThePullCharDB))
        assert(w.api.HoldThePullDB.markerSequence == sequence)
        w = manaWorld(client.copySave(w.api.HoldThePullDB), nil, nil, true,
            client.copySave(w.api.HoldThePullCharDB), newFight)
        assert(w.addon.character.watchedSpell == "Lesser Heal")
        w:receive(finish, "Lin")
        expect(w.warnings)
        w:manaError(insufficientMana)
        -- The fight seen by the second reload allows one new alert.
        expect(w.chat, newFight and "PARTY " .. outOfMana or nil)
        assert(#w.markers == (newFight and 1 or 0))
    end
end)

test("a waiting mana alert belongs to its profile and exact spell choice", function()
    for _, action in ipairs({ "switch", "new", "delete", "rank", "round trip", "same", "rename", "extras" }) do
        local w = manaWorld({ watchedSpell = "Lesser Heal", ownMana = false })
        local p = w.addon.profiles
        assert(p.create(1, "Raid"))
        w.locked = true
        w:manaError(insufficientMana, 2050)
        expect(w.chat)
        if action == "switch" then w:set("profileID", 1)
        elseif action == "new" then assert(p.create(2, "Quiet"))
        elseif action == "delete" then assert(p.delete(2))
        elseif action == "rank" then w:set("watchedSpell", "2050")
        elseif action == "round trip" then
            w:set("watchedSpell", "")
            w:set("watchedSpell", "Lesser Heal")
        elseif action == "same" then w:set("watchedSpell", "Lesser Heal")
        elseif action == "rename" then assert(p.rename(2, "Quiet"))
        else w:defaults(w.option.pages[4]) end
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        local kept = action == "same" or action == "rename" or action == "extras"
        expect(w.chat, kept and "PARTY " .. outOfMana or nil)
        if not kept then expect(w.markers) end
        expect(w.printed)
    end
end)

test("picking the same spell after a failed settings update keeps a waiting mana alert", function()
    local w = manaWorld({ watchedSpell = "Lesser Heal" })
    w.locked = true
    w:manaError(insufficientMana, 2050)
    expect(w.chat)
    failUpdate(w, w.option.settings.watchedSpell, w.addon.settings.refreshSpells)
    w:set("watchedSpell", "Lesser Heal")
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "PARTY " .. outOfMana)
end)

test("switching profiles and changing a spell cannot rearm a sent mana alert", function()
    local w = manaWorld({ watchedSpell = "Lesser Heal" })
    w:manaError(insufficientMana, 2050)
    assert(w.addon.profiles.create(1, "Raid"))
    w:set("watchedSpell", "")
    w:set("profileID", 1)
    w:defaults()
    w:manaError(insufficientMana)
    expect(w.chat, "PARTY " .. outOfMana)
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    w:manaError(insufficientMana)
    expect(w.chat, "PARTY " .. outOfMana, "PARTY " .. hold, "PARTY " .. done, "PARTY " .. outOfMana)
end)

test("out of mana reports a lost warning only on UI reload and never resends it", function()
    for _, path in ipairs({ "reload", "login", "chat sent" }) do
        local w = manaWorld({ announceOutOfMana = true })
        if path == "chat sent" then client.lockDuringSend(w) else w.locked = true end
        w:manaError(insufficientMana)
        w:event("PLAYER_LOGOUT")
        expect(w.printed)
        expect(w.chat, path == "chat sent" and "PARTY " .. outOfMana or nil)
        w = manaWorld(client.copySave(w.api.HoldThePullDB), nil, nil, path ~= "login")
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.printed, path == "reload" and blockedManaNotice or nil)
        expect(w.chat)
        expect(w.markers)
        expect(reload(w).printed)
    end
end)

test("out of mana uses the custom line when Breaks is enabled in a party or raid", function()
    for _, channel in ipairs({ "PARTY", "RAID" }) do
        local w = manaWorld({ announceOutOfMana = true, watchedSpell = "Lesser Heal",
            ownMana = false, shareMana = false })
        w.group = channel
        w:set("outOfManaMessage", "Need mana.")
        w:set("breaksEnabled", false)
        w:manaError(insufficientMana)
        expect(w.chat)
        w:set("breaksEnabled", true)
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

local zoneCases = {
    { "party", "dungeons", "PARTY", "bannerDungeons" },
    { "raid", "raids", "RAID", "bannerRaids" },
    { "none", "openWorld", "PARTY", "bannerOpenWorld" },
}

test("mana follows Breaks locations", function()
    for _, row in ipairs(zoneCases) do
        local zone, toggle, channel = unpack(row)
        local w = manaWorld({ announceOutOfMana = true, ownMana = false, shareMana = false })
        w.zone, w.group = zone, channel
        w:set(toggle, false)
        w:manaError(affordable)
        expect(w.chat)
        w:set(toggle, true)
        w:manaError(affordable)
        expect(w.chat, channel .. " " .. outOfMana)
    end
end)

test("the zone toggles control Hold and PvP is always quiet", function()
    for _, row in ipairs(zoneCases) do
        local zone, toggle, channel, bannerToggle = unpack(row)
        local w = new({ [toggle] = false, [bannerToggle] = false }, function(world)
            world.zone, world.group = zone, channel
        end)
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
    local zone, toggle, channel, bannerToggle = unpack(row)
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
        client.expectAudibleBanners(peer, warning, warning, linDone)
        expect(sender.chat)
        expect(sender.printed)
    end)
end

test("turning new alerts off by slash command still lets an announced break finish", function()
    local w = new({ shareHold = false, shareDone = false })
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
    local w = new({ breaksEnabled = false, bannerDungeons = false })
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

test("instance party and raid chat follow the meal setting outside the instance", function()
    for _, raid in ipairs({ false, true }) do
        local w = new(nil, function(clientWorld)
            clientWorld.group, clientWorld.instanceRaid = "INSTANCE_CHAT", raid
        end)
        w:buffs(w:drink())
        w:nextFrame()
        w:buffs()
        expect(w.chat, "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done)
        expect(w.markers)
        w:set("meals", false)
        w:buffs(w:drink(2))
        w:nextFrame()
        w:buffs()
        expect(w.chat, "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done)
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
    test("no stale instance Done after a home break " .. path, function()
        local random = generator()
        local instance = "Instance-" .. random(10000)
        local auraID = random(65535)
        local w = new({ shareHold = false, shareDone = false }, instanceParty)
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
        test(("drop departed home Done (%s, %s)"):format(home, startup), function()
            local random = generator()
            local id, groupID = random(65535), "Home-" .. random(10000)
            local db = { shareHold = false, shareDone = false }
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
            local w = new({ shareHold = false, shareDone = false }, function(world)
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
                local w = categoryClient(home or nil, "PARTY", { breaksEnabled = home ~= false }, function(world)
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

test("switching regular parties keeps the same dungeon group's Hold and finish", function()
    for _, interrupted in ipairs({ false, true }) do
        local w = categoryClient("PARTY", "PARTY")
        w.zone = "party"
        w:event("GROUP_JOINED", 1, "A")
        w:event("GROUP_JOINED", 2, "Instance")
        w:buffs(w:drink())
        local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
        w:nextFrame()
        for _, home in ipairs({ "A", "B" }) do
            w:event("GROUP_LEFT", 1, home)
            w:event("GROUP_JOINED", 1, home == "A" and "B" or "A")
            w:event("GROUP_ROSTER_UPDATE")
            w:nextFrame()
        end
        expect(w.chat, "PARTY " .. hold, "PARTY " .. hold)
        if interrupted then setCombat(w, true) else w:buffs() end
        expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0", "INSTANCE_CHAT " .. (interrupted and "I1:" or "F1:") .. id)
    end
end)

test("reloading during a blocked party switch keeps the dungeon Hold only for the same group", function()
    for _, case in ipairs({ { "Instance" }, { "Replacement" }, { false }, { "Instance", "new drink" },
        { false, "no join" }, { "Instance", "between parties" }, { "Replacement", "between parties" } }) do
        local instance, change = unpack(case)
        local w = categoryClient("PARTY", "PARTY", nil, function(world) world.zone = "party" end)
        w:event("GROUP_JOINED", 1, "A")
        w:event("GROUP_JOINED", 2, "Instance")
        w:buffs(w:drink())
        w:nextFrame()
        local id = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
        w.locked = true
        w:event("GROUP_LEFT", 1, "A")
        w:event("GROUP_JOINED", 1, "B")
        w:event("GROUP_ROSTER_UPDATE")
        if change == "between parties" then w:event("GROUP_LEFT", 1, "B") end
        w:event("PLAYER_LOGOUT")
        w = categoryClient("PARTY", "PARTY", client.copySave(w.api.HoldThePullDB), function(world)
            world.zone, world.locked, world.reloading, world.auras = "party", true, true, { world:drink() }
        end)
        if change ~= "no join" then w:event("GROUP_JOINED", 1, "B") end
        if instance then w:event("GROUP_JOINED", 2, instance) end
        if change == "new drink" then w:buffs(w:drink(2)) end
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        w:nextFrame()
        w:buffs()
        expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
        if instance == "Replacement" then
            local other = assert(w.markers[1]:match("^INSTANCE_CHAT D3:(%x+):0$"))
            assert(other ~= id)
            expect(w.markers, w.markers[1], "INSTANCE_CHAT F1:" .. other)
        else
            expect(w.markers, "INSTANCE_CHAT F1:" .. id)
        end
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
            w.locked = true
            w:buffs()
            w:buffs(w[second](w, 2))
            w:nextFrame()
            expect(w.chat, "PARTY " .. hold)
            w.locked = false
            w:event("ADDON_RESTRICTION_STATE_CHANGED")
            local id = assert(w.markers[2]:match("^INSTANCE_CHAT D3:(%x+):0$"))
            local nextStart = "INSTANCE_CHAT D3:" .. id .. ":0"
            assert(start ~= nextStart)
            expect(w.markers, start, nextStart)
            w:buffs()
            w:advance(2)
            expect(w.chat, "PARTY " .. hold, "PARTY " .. hold, "PARTY " .. done)
            expect(w.markers, start, nextStart, "INSTANCE_CHAT F1:" .. id)
        end)
    end
end

test("a blocked instance Done banner never goes out later", function()
    for _, path in ipairs({ "restriction event", "lockdown result", "reload", "different instance", "next break",
        "reload during next break", "roster becomes readable" }) do
        local w = categoryClient("PARTY", "PARTY", nil, function(world) world.zone = "party" end)
        w:event("GROUP_JOINED", 1, "Home")
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:buffs(w:drink())
        local start = assert(w.markers[1])
        local id = assert(start:match("^INSTANCE_CHAT D3:(%x+):0$"))
        w:nextFrame()
        local rejected = {}
        if path == "lockdown result" then
            w.markerFailure = function(payload)
                rejected[#rejected + 1] = payload
                return 11
            end
        else
            w.locked = true
        end
        w:buffs()
        -- The addon catches send errors, so check the payload out here.
        expect(rejected, path == "lockdown result" and "F1:" .. id or nil)
        local lines, markers = { "PARTY " .. hold, path == "lockdown result" and "PARTY " .. done or nil }, { start }
        expect(w.chat, unpack(lines))
        expect(w.markers, unpack(markers))
        local nextBreak = path == "next break" or path == "reload during next break"
        if nextBreak then
            w:buffs(w:drink(2))
            w:nextFrame()
        end
        if path == "reload" or path == "reload during next break" or path == "roster becomes readable" then
            w:event("PLAYER_LOGOUT")
            w = categoryClient("PARTY", "PARTY", w.api.HoldThePullDB, function(world)
                world.zone, world.reloading, world.locked = "party", true, true
                if path == "roster becomes readable" then world.roster.party1 = { secret } end
                if nextBreak then world.auras = { world:drink(2) } end
            end)
            lines, markers = {}, {}
        elseif path == "different instance" then
            w:event("GROUP_JOINED", 2, "Instance-B")
        end
        if nextBreak then w:buffs() end
        expect(w.chat, unpack(lines))
        expect(w.markers, unpack(markers))
        w.locked, w.markerFailure = false, nil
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
    setCombat(w, false)
    w:advance(2)
    expect(w.chat, "PARTY " .. hold)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0")
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "PARTY " .. hold)
    expect(w.markers, "INSTANCE_CHAT D3:" .. id .. ":0")
end)

test("a banner-only instance break never announces an interruption to the home party", function()
    local w = categoryClient("PARTY", "PARTY", { meals = false }, function(world) world.zone = "party" end)
    w:buffs(w:drink())
    local start = assert(w.markers[1])
    local id = assert(start:match("^INSTANCE_CHAT D3:(%x+):0$"))
    w:nextFrame()
    w:set("meals", true)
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
    local w = categoryClient(nil, "PARTY", { breaksEnabled = false })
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
    local warning = "Hold the pull, Lin is eating/drinking."
    for _, rosterFirst in ipairs({ false, true }) do
        local w = categoryClient(nil, "PARTY")
        w.zone = "party"
        w:event("GROUP_JOINED", 2, "Instance-A")
        w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
        if rosterFirst then
            w.roster.party1 = { "Nox" }
            w:event("GROUP_ROSTER_UPDATE")
            w.roster.party1 = { "Lin" }
        end
        w:event("GROUP_JOINED", 2, "Instance-B")
        w:receive("F1:a1", "Lin", "INSTANCE_CHAT")
        w:receive("D3:a1", "Lin", "INSTANCE_CHAT")
        client.expectAudibleBanners(w, warning)
        w:advance(11)
        w:receive("D3:a2", "Lin", "INSTANCE_CHAT")
        w:receive("F1:a2", "Lin", "INSTANCE_CHAT")
        client.expectAudibleBanners(w, warning, warning, linDone)
    end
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

test("raid members can send banners with Breaks off in raids", function()
    local w = new({ raids = false }, function(world)
        world.group, world.zone = "RAID", "raid"
    end)
    w:buffs(w:drink())
    expect(w.chat)
    expectRaidBanner(w)
    w:nextFrame()
    w:buffs()
    expect(w.chat)
    assert(w.blockedCalls == 0)
end)

test("hiding my Hold banner keeps group delivery and incoming banners", function()
    local sender = new()
    sender:set("ownHold", false)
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

test("the Hold sound setting and Reset apply to both personal and group banners", function()
    local w = reload(new({ holdSound = false }))
    w:buffs(w:drink())
    w:receive("D3:a1", "Lin")
    expect(w.warnings, ownBanner, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds)
    w:nextFrame()
    w:buffs()
    settings.findRow(w.option, resetLabel).buttonClick()
    w = reload(w)
    w:buffs(w:drink(2))
    w:receive("D3:a2", "Lin")
    expect(w.warnings, ownBanner, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds, 8959, 8959)
end)

test("own banners appear once per grouped meal without chat or a group send", function()
    for _, route in ipairs({ { "PARTY", "none" }, { "RAID", "raid" }, { "INSTANCE_CHAT", "party" } }) do
        local w = new({ breaksEnabled = false, shareHold = false, shareDone = false }, function(world)
            world.group, world.zone = unpack(route)
        end)
        w:buffs(w:drink())
        w:nextFrame()
        w:buffs(w:drink())
        w:buffs()
        client.expectAudibleBanners(w, ownBanner, miraDone)
        w:buffs(w:food())
        w:nextFrame()
        w:buffs()
        client.expectAudibleBanners(w, ownBanner, miraDone, ownBanner, miraDone)
        expect(w.chat)
        expect(w.markers)
    end
    local solo = new(nil, function(w) w.group = nil end)
    solo:buffs(solo:drink())
    expect(solo.warnings)
    expect(solo.sounds)
end)

test("resuming during a drink does not repeat a local-only banner or its sound", function()
    local w = new({ breaksEnabled = false, shareHold = false, shareDone = false })
    w:buffs(w:drink())
    w.api.SlashCmdList.HTP("toggle")
    w.api.SlashCmdList.HTP("toggle")
    w:power(75)
    expect(w.warnings, ownBanner)
    expect(w.sounds, 8959)
    w:nextFrame()
    w:buffs()
    w:buffs(w:food())
    client.expectAudibleBanners(w, ownBanner, miraDone, ownBanner)
end)

local function resumePausedMeal(change)
    for _, kind in ipairs({ "drink", "food" }) do
        local w = new({ enabled = false })
        if change == "switch" then assert(w.addon.profiles.create(1, "Raid")) end
        w:buffs(w[kind](w))
        w:nextFrame()
        if change then assert(w.addon.profiles[change](1)) end
        expect(w.chat)
        w.api.SlashCmdList.HTP("toggle")
        expect(w.chat, "PARTY " .. client.hold)
        client.expectAudibleBanners(w, ownBanner)
        w:nextFrame()
        w:buffs()
        expect(w.chat, "PARTY " .. client.hold, "PARTY " .. client.done)
        client.expectAudibleBanners(w, ownBanner, miraDone)
        local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
        expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
    end
end

test("resuming during a meal started while paused sends Hold right away and Done when it ends", resumePausedMeal)
for _, change in ipairs({ "switch", "reset" }) do
    test("resuming a meal started while paused after a profile " .. change, function()
        resumePausedMeal(change)
    end)
end

test("a banner-only meal cannot create finish chat when Breaks comes back on", function()
    local w = new({ breaksEnabled = false, ownHold = false, ownDone = false })
    w:buffs(w:drink())
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    w:nextFrame()
    w:set("breaksEnabled", true)
    w:buffs()
    expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
    expect(w.chat)
    expect(w.warnings)
end)

local bannerFailureNotice = "|cffFF9C85Hold the Pull couldn't start group banners."
    .. " You can still use chat and see your own banners.|r"

test("group banner registration failures give one private notice only to players using group banners", function()
    local notice = bannerFailureNotice
    local function start(result, profile, warrior)
        return new(profile, function(w)
            local results = w.api.Enum.RegisterAddonMessagePrefixResult
            results.InvalidPrefix, results.MaxPrefixes = 2, 3
            w.prefixResult = assert(results[result])
            if warrior then w.api.UnitClass = function() return "Warrior", "WARRIOR" end end
        end)
    end
    local w = start("MaxPrefixes")
    expect(w.printed, notice)
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    expect(w.warnings, ownBanner, miraDone)
    expect(w.markers)
    expect(w.printed, notice)

    w = start("MaxPrefixes", { openWorld = false, ownMana = false })
    w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA)
    expect(w.chat)
    w.zone = "party"
    w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA)
    expect(w.chat, "PARTY " .. outOfMana)
    expect(w.markers)
    expect(w.printed, notice)

    w = start("Success")
    w.locked = true
    w:buffs(w:drink())
    expect(w.printed)
    expect(start("DuplicatePrefix").printed)
    w = start("InvalidPrefix", { bannersEnabled = false })
    expect(w.printed)
    w:set("bannersEnabled", true)
    expect(w.printed, notice)
    w:set("bannersEnabled", false)
    w:set("bannersEnabled", true)
    expect(w.printed, notice)

    w = start("MaxPrefixes", { enabled = false })
    expect(w.printed)
    w.api.SlashCmdList.HTP("toggle")
    expect(w.printed, notice, noticePrefix .. "Back on.|r")

    w = start("InvalidPrefix", { profilesVersion = 1, profiles = {
        { values = { bannersEnabled = false } }, { name = "Raid" } } })
    expect(w.printed)
    w:set("profileID", 2)
    expect(w.printed, notice)
    w:set("profileID", 1)
    w:set("profileID", 2)
    expect(w.printed, notice)

    local function choices(shareMana, groupMana)
        return { shareHold = false, shareDone = false, shareInterrupted = false, shareMana = shareMana,
            groupHold = false, groupDone = false, groupInterrupted = false, groupMana = groupMana }
    end
    expect(start("InvalidPrefix", choices(false, false)).printed)
    expect(start("InvalidPrefix", choices(false, true)).printed, notice)
    expect(start("InvalidPrefix", choices(true, false)).printed, notice)
    expect(start("InvalidPrefix", choices(true, false), true).printed)
end)

test("an error in power.login does not abort PLAYER_LOGIN before the prefix-failure notice", function()
    for _, breakStep in ipairs({ "notify", "login" }) do
        local w = new(nil, function(world)
            local results = world.api.Enum.RegisterAddonMessagePrefixResult
            results.MaxPrefixes = 3
            world.prefixResult = results.MaxPrefixes
        end, function(world, loaded)
            client.recordErrors(world)
            loaded()
            local working = world.api.Settings.NotifyUpdate
            if breakStep == "notify" then
                world.api.Settings.NotifyUpdate = failing
            else
                world.addon.power.login = failing
            end
            world:event("PLAYER_LOGIN")
            world.api.Settings.NotifyUpdate = working
            world:event("PLAYER_ENTERING_WORLD", true, false)
        end)
        expect(w.errors, "simulated failure")
        expect(w.printed, bannerFailureNotice)
        w:buffs(w:drink())
        expect(w.chat, "PARTY " .. hold)
    end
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
    local sender = new({ breaksEnabled = false, groupHold = false })
    sender:buffs(sender:drink())
    local start = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
    expect(sender.warnings, warning)
    expect(sender.sounds, 8959)
    expect(sender.chat)

    sender:set("groupHold", true)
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

    local disabled = new({ shareHold = false, shareDone = false })
    disabled:buffs(disabled:drink())
    expect(disabled.chat, "PARTY " .. hold)
    expect(disabled.markers)
    expect(disabled.warnings, warning)
    expect(disabled.sounds, 8959)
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
        client.expectAudibleBanners(w, ownBanner, miraDone, ownBanner, miraDone, ownBanner, miraDone)
    end)
end

test("a blocked raid Hold retries when its route opens", function()
    local w = new({ shareHold = false, shareDone = false }, function(clientWorld)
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

test("an unchanged PARTY roster cannot start or finish a Drink alert", function()
    local w = new({ shareHold = false, shareDone = false }, function(world)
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
        local scenario = converted and " banner-only break shares Done without chat after conversion"
            or " Hold gets a silent same-route Done"
        test(origin .. scenario, function()
            local sender = new({ breaksEnabled = false }, function(w) w.group = origin end)
            local peer = new({ doneSound = false }, function(w)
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
            sender.group, peer.group = destination, destination
            peer:event("GROUP_ROSTER_UPDATE")
            sender:event("GROUP_ROSTER_UPDATE")
            expect(sender.chat)
            if converted then
                expect(sender.markers, origin .. " " .. first)
                sender:buffs()
                sender:advance(6)
                expect(sender.chat)
                expect(sender.markers, origin .. " " .. first, destination .. " F1:" .. id)
                peer:receive("F1:" .. id, "Mira", destination)
                peer:receive("F1:" .. id, "Mira", destination)
                expect(peer.warnings, warning, miraDone)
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
        local w = new({ shareHold = false, shareDone = false }, function(w)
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
        w:set("breaksEnabled", false)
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
    client.expectAudibleBanners(peer, warning, miraDone)
end)

test("turning sharing back on skips a Done that happened with banner sharing off", function()
    local sender = new({ breaksEnabled = false })
    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull, Mira is eating/drinking."
    sender:buffs(sender:drink(1, 60))
    local start = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
    peer:receive(start, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)

    sender:set("shareDone", false)
    sender:nextFrame()
    sender:buffs()
    sender:advance(10)
    expect(sender.chat)
    expect(sender.markers, "PARTY " .. start)

    sender:set("shareDone", true)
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
    w:set("ready", false)
    w:set("shareDone", false)
    w:nextFrame()
    w:buffs()
    w:advance(8)
    expect(w.chat, "PARTY " .. hold)
    expect(w.markers, "PARTY D3:" .. id .. ":0")
    w:set("shareDone", true)
    expect(w.markers, "PARTY D3:" .. id .. ":0")
    w:set("ready", true)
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
            client.expectAudibleBanners(w, ownBanner, miraDone)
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
        test(channel .. " retries eligible Holds but never Done for send result " .. code, function()
            for _, kind in ipairs({ "D3", "F1" }) do
                local w = new({ breaksEnabled = false, ownDone = false, shareDone = kind == "F1" },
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

test("Hold retries follow the client's named throttle results", function()
    for _, name in ipairs({ "AddonMessageThrottle", "ChannelThrottle" }) do
        for _, code in ipairs({ 3, 8, 103 }) do
            local w = new({ breaksEnabled = false })
            local results = w.api.Enum.SendAddonMessageResult
            results.AddonMessageThrottle, results.ChannelThrottle = 101, 102
            results[name] = 103
            local attempts = client.captureSends(w, { code })
            w:buffs(w:drink())
            w:nextFrame()
            assert(#attempts == (code == 103 and 2 or 1) and #w.markers == #attempts - 1)
        end
    end
end)

test("a blocked Hold banner waits through a locked combat exit and drops on a loading screen", function()
    for _, loads in ipairs({ false, true }) do
        local w = new()
        client.lockDuringSend(w)
        local attempts = client.captureSends(w, {})
        w:buffs(w:drink())
        w:nextFrame()
        w:event("PLAYER_REGEN_ENABLED")
        if loads then
            w:event("PLAYER_LEAVING_WORLD")
            w:event("PLAYER_ENTERING_WORLD", false, false)
        end
        assert(#attempts == 1)
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(attempts, attempts[1], not loads and attempts[1] or nil)
        expect(w.markers, not loads and attempts[1] or nil)
        expect(w.chat, "PARTY " .. hold)
    end
end)

test("a finished break's banner retry stops checking the roster", function()
    local bannerOnly = { breaksEnabled = false, ownDone = false, shareDone = false,
        ownInterrupted = false, shareInterrupted = false }
    for _, case in ipairs({ { results = { 11 } }, { results = { 3 }, db = bannerOnly, sameFrame = true },
        { results = { 3, 11 }, db = bannerOnly } }) do
        local w = new(client.copySave(case.db))
        w:event("GROUP_JOINED", 1, "Party-A")
        local attempts = client.captureSends(w, case.results)
        w:buffs(w:drink())
        if not case.sameFrame then w:nextFrame() end
        w:buffs()
        w:nextFrame()
        assert(#attempts >= #case.results)
        local read, reads = w.api.GetUnitName, 0
        w.api.GetUnitName = function(unit)
            if unit:match("^party") then reads = reads + 1 end
            return read(unit)
        end
        w:event("GROUP_JOINED", 1, "Party-A")
        assert(reads == 0, "a retired retry read " .. reads .. " party names")
    end
end)

test("dropping the old group's throttled Hold keeps the new group's retry", function()
    local w = new({ breaksEnabled = false })
    local attempts = client.captureSends(w, { 3, 3 })
    w:event("GROUP_JOINED", 1, "Home-A")
    w:buffs(w:drink())
    w:event("GROUP_LEFT", 1, "Home-A")
    w:event("GROUP_JOINED", 1, "Home-B")
    w:advance(2)
    assert(#attempts == 3 and #w.markers == 1 and attempts[1] ~= attempts[2])
    expect(attempts, attempts[1], attempts[2], attempts[2])
    expect(w.markers, attempts[2])
end)

test("a Done owed to an unnamed party survives forty other parties but not forty-one", function()
    for _, visits in ipairs({ 40, 41 }) do
        local w = new()
        w:buffs(w:drink())
        w:nextFrame()
        w.group = nil
        w:event("GROUP_ROSTER_UPDATE")
        w.locked = true
        w.roster.party1, w.roster.party2 = { "Nox" }, { "Zed" }
        for index = 1, visits do
            w.group = "PARTY"
            w:event("GROUP_JOINED", 1, "Party-" .. index)
            w.group = nil
            w:event("GROUP_LEFT", 1, "Party-" .. index)
        end
        w:event("GROUP_LEFT", 1, "Original")
        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        -- Nox missed the Hold and Paz heard it, so only the party's name can settle who gets Done.
        w.group, w.roster.party2 = "PARTY", { "Paz", "Other" }
        w:event("GROUP_JOINED", 1, "Original")
        w:advance(2)
        w:event("UNIT_AURA", "player")
        w:nextFrame()
        w:buffs()
        expect(w.chat, "PARTY " .. hold, visits == 40 and "PARTY " .. done or nil)
    end
end)

test("a successful instance banner-only retry retains the same finish ID", function()
    local w = categoryClient(nil, "PARTY", { breaksEnabled = false })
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
        local w = new({ breaksEnabled = false, ownDone = false, shareDone = false })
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
        function(w) w.locked = true end,
        function(w) w:event("LOADING_SCREEN_ENABLED") end,
    }) do
        for _, code in ipairs({ 3, 8 }) do
            local w = new({ breaksEnabled = false, ownDone = false, shareDone = false })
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

test("switching groups replaces a throttled Hold with the new group's own", function()
    local w = new({ breaksEnabled = false })
    local attempts = client.captureSends(w, { 3 })
    w:event("GROUP_JOINED", 1, "Home-A")
    w:buffs(w:drink())
    w:event("GROUP_LEFT", 1, "Home-A")
    w:event("GROUP_JOINED", 1, "Home-B")
    w:advance(2)
    assert(#attempts == 2 and attempts[1] ~= attempts[2])
    expect(w.markers, attempts[2])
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
    client.expectAudibleBanners(w, warning, linDone, warning, linDone, warning)
end)

test("incoming Done shows once and silently at 2 and 9.5 seconds after Hold", function()
    local warning = "Hold the pull, Lin is eating/drinking."
    for _, elapsed in ipairs({ 2, 9.5 }) do
        local w = new({ doneSound = false }, function(world)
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

test("Done, Interrupted and Out of Mana banners follow the viewer's surname preference", function()
    for _, showSurname in ipairs({ false, true }) do
        local w = new()
        w.regionalNames, w.showSurname = true, showSurname
        local name = showSurname and "Paz Other" or "Paz"
        w:receive("F2:a1", "Paz Other")
        w:receive("I2:a2", "Paz Other")
        w:receive("M1:a3", "Paz Other")
        client.expectAudibleBanners(w, name .. " is done eating/drinking, ready.",
            name .. "'s break was interrupted, back in the fight.", name .. " is out of mana.")
    end
end)

test("ineligible incoming payloads leave the sender interval available", function()
    local w = new()
    w:receive("D3:a1:3601", "Lin")
    w:receive("D3:a1", "Lin", "RAID")
    expect(w.warnings)
    expect(w.sounds)
    w:receive("D3:a1", "Lin")
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.")
    expect(w.sounds, 8959)
end)

for _, row in ipairs(zoneCases) do
    local zone, _, channel, toggle = unpack(row)
    test("recipient zone " .. toggle .. " gates incoming Hold and Done", function()
        local warning = "Hold the pull, Lin is eating/drinking."
        local w = new(nil, function(world) world.zone, world.group = zone, channel end)
        w:receive("D3:a1", "Lin")
        w:advance(10)
        w:receive("F1:a1", "Lin")
        expect(w.warnings, warning, linDone)
        expect(w.sounds, 8959, 8959)

        w:advance(10)
        w:receive("D3:a2", "Lin")
        expect(w.warnings, warning, linDone, warning)
        w:set(toggle, false)
        w:receive("F1:a2", "Lin")
        w:advance(10)
        w:receive("D3:a3", "Lin")
        w:receive("F1:a3", "Lin")
        expect(w.warnings, warning, linDone, warning)
        expect(w.printed)
        expect(w.sounds, 8959, 8959, 8959)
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
    w:receive("F1:a1", "Paz Other")
    expect(w.warnings, warning)
    setCombat(w, false)
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    for _ = 1, 2 do
        w:receive("F1:a1", "Lin")
        w:receive("F1:a1", "Paz Other")
        w:advance(11)
    end
    expect(w.warnings, warning)
    expect(w.sounds, 8959)
end)

test("only the open Hold's own Done ends it", function()
    local w = new()
    local warning = "Hold the pull, Lin is eating/drinking."
    local pazDone = "Paz Other is done eating/drinking, ready."
    w:receive("D3:A1", "LIN")
    w:advance(61)
    w:receive("F1:a1", "Paz Other")
    w:receive("F1:b1", "Lin")
    w.group = "RAID"
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning, pazDone)
    w.group = "PARTY"
    w:receive("F1:a1", "Lin")
    client.expectAudibleBanners(w, warning, pazDone, linDone)
end)

test("a teammate's Done shows once when their Hold was missed", function()
    for _, channel in ipairs({ "PARTY", "RAID", "INSTANCE_CHAT" }) do
        local w = new(nil, function(world)
            world.group = channel
            if channel == "INSTANCE_CHAT" then world.zone = "party" end
        end)
        w:receive("F1:a1", "Lin")
        w:receive("F1:a1", "Lin")
        w:receive("F1:a1", "Outsider")
        w:advance(30)
        w:receive("F1:a1", "Lin")
        client.expectAudibleBanners(w, linDone)
        w:set("groupDone", false)
        w:receive("F1:a2", "Lin")
        client.expectAudibleBanners(w, linDone)
    end
end)

-- These follow the 1.2.2 format before it knows its group, one second apart after ten hours of uptime.
local function breakID(number)
    return ("dd%d000abcdef%08x"):format(36000 + number, number)
end

test("a missed break's Done ends the sender's older Hold but never a newer one", function()
    local w = new()
    local warning = "Hold the pull, Lin is eating/drinking."
    w:receive("D3:" .. breakID(2), "Lin")
    w:receive("F1:" .. breakID(1), "Lin")
    expect(w.warnings, warning)
    w:receive("F1:" .. breakID(3), "Lin")
    client.expectAudibleBanners(w, warning, linDone)
    w:advance(30)
    for number = 1, 3 do w:receive("F1:" .. breakID(number), "Lin") end
    client.expectAudibleBanners(w, warning, linDone)
end)

test("a teammate's repeated Done stays quiet after you reload", function()
    local w = new()
    for number = 2, 19 do
        w:receive("F1:" .. breakID(number), "Lin")
        w:advance(1)
    end
    assert(#w.warnings + #w.printed == 18 and #w.sounds == 18)
    w:advance(41) -- The unseen first break is exactly one minute old at reload.
    w:event("PLAYER_LOGOUT")
    w = new(client.copySave(w.api.HoldThePullDB), function(world)
        world.reloading, world.serverNow = true, w.serverNow
    end)
    w:receive("F1:" .. breakID(1), "Lin")
    w:advance(601)
    w:receive("F1:" .. breakID(1), "Lin")
    w:receive("D3:" .. breakID(2) .. ":0", "Lin")
    w:receive("F1:" .. breakID(2), "Lin")
    expect(w.warnings)
    w:receive("F1:" .. breakID(20), "Lin")
    client.expectAudibleBanners(w, linDone)
end)

local function legacyIDs(w)
    w:event("PLAYER_LOGOUT")
    local count = 0
    for _, record in pairs(w.api.HoldThePullDB.peerBreaks) do
        for _ in pairs(record.legacy or {}) do count = count + 1 end
    end
    return count
end

test("older 1.2.2 breaks are remembered only for a current teammate with banners on", function()
    for _, case in ipairs({ { ids = 2 }, { ids = 1, left = true }, { ids = 1, toggle = "enabled" },
        { ids = 1, toggle = "bannersEnabled" }, { ids = 1, toggle = "bannerOpenWorld" } }) do
        local w = new()
        w:receive("F1:" .. breakID(2), "Lin")
        if case.left then w.roster.party1 = { "Nox" } end
        if case.toggle then w:set(case.toggle, false) end
        w:receive("F1:" .. breakID(1), "Lin")
        client.expectAudibleBanners(w, linDone)
        assert(legacyIDs(w) == case.ids)
    end
end)

test("a teammate's 1.2.2 history stops at 256 breaks and still remembers the newest", function()
    for _, stale in ipairs({ false, true }) do
        local w = new()
        local newest
        w:receive("F1:" .. breakID(1000), "Lin")
        for number = 1, 300 do
            -- The stale breaks all started one second before the first, on the same computer.
            newest = stale and ("dd36999000%06x000003e7"):format(number) or breakID(1000 + number)
            w:receive("F1:" .. newest, "Lin")
            if not stale then w:advance(1) end
        end
        assert(#w.warnings + #w.printed == (stale and 1 or 301))
        assert(legacyIDs(w) == 256)
        w = new(client.copySave(w.api.HoldThePullDB), function(world)
            world.reloading, world.serverNow = true, w.serverNow + 40000
        end)
        w:receive("F1:" .. newest, "Lin")
        expect(w.warnings)
    end
end)

test("a saved 1.2.2 history of 300 breaks shrinks to 256 on load and on the next break", function()
    local w = new()
    w:receive("F1:" .. breakID(1000), "Lin")
    w:event("PLAYER_LOGOUT")
    local db = w.api.HoldThePullDB
    local _, record = next(db.peerBreaks)
    for number = 1, 299 do record.legacy[breakID(number)] = true end
    for _, reloading in ipairs({ true, false }) do
        for _, another in ipairs({ false, true }) do
            w = new(client.copySave(db), function(world) world.reloading = reloading end)
            w:receive("F1:" .. breakID(1000), "Lin")
            expect(w.warnings)
            if another then w:receive("F1:" .. breakID(1001), "Lin") end
            expect(w.warnings, another and linDone or nil)
            assert(legacyIDs(w) == 256)
        end
    end
end)

test("a full 1.2.2 history never lets the previous Done end a newer Hold", function()
    local warning = "Hold the pull, Lin is eating/drinking."
    local interrupted = "Lin's break was interrupted, back in the fight."
    for number = 1, 64 do
        local previous = breakID(1000 + number)
        local w = new()
        w:receive("F1:" .. previous, "Lin")
        w:event("PLAYER_LOGOUT")
        local db, savedAt = w.api.HoldThePullDB, w.serverNow
        local _, record = next(db.peerBreaks)
        for older = 1, 299 do record.legacy[breakID(older)] = true end
        for _, reloading in ipairs({ true, false }) do
            w = new(client.copySave(db), function(world)
                world.reloading, world.serverNow = reloading, savedAt
            end)
            -- Late packets from missed older breaks also join the full history.
            for late = 1, 8 do w:receive(("F1:dd%d000%06x00000001"):format(36999 + number, late), "Lin") end
            expect(w.warnings)
            w:advance(60)
            -- The sender's computer restarted, so its newer break has a smaller time.
            local newer = ("dd30000abcdef%08x"):format(number)
            w:receive("D3:" .. newer, "Lin")
            w:receive("F1:" .. previous, "Lin")
            expect(w.warnings, warning)
            w:receive("I1:" .. newer, "Lin")
            expect(w.warnings, warning, interrupted)
            assert(legacyIDs(w) == 256)
            _, record = next(w.api.HoldThePullDB.peerBreaks)
            assert(record.legacy[previous] ~= nil and record.legacy[newer])
        end
    end
end)

for _, path in ipairs({ "live", "after reload" }) do
    test("a late older break never lets the previous Done end a newer Hold " .. path, function()
        local warning = "Hold the pull, Lin is eating/drinking."
        local interrupted = "Lin's break was interrupted, back in the fight."
        local random = generator()
        -- Random digits spread the IDs through the history, so trimming can reach any of them.
        local function randomID(milliseconds, number)
            return ("dd%d%06x%08x"):format(milliseconds, random(0xffffff), number)
        end
        local function load(db, reloading, now, serverNow)
            local w = new(client.copySave(db), function(world)
                world.reloading, world.now, world.serverNow = reloading, now, serverNow
            end)
            w:event("GROUP_JOINED", 1, "Home")
            return w
        end
        for number = 1, 64 do
            local previous = randomID(37000000 + number * 1000, number)
            local first = new()
            first:receive("F1:" .. previous, "Lin")
            first:event("PLAYER_LOGOUT")
            local db = first.api.HoldThePullDB
            local _, record = next(db.peerBreaks)
            for older = 1, 299 do record.legacy[randomID(36000000 + older * 1000, older)] = true end
            for _, reloading in ipairs({ true, false }) do
                for _, late in ipairs({ "D3:%s:0", "F1:%s" }) do
                    local w = load(db, reloading, first.now, first.serverNow)
                    w:advance(60)
                    -- The sender's computer restarted, so its newer break has a smaller time.
                    local newer = randomID(30000000, number)
                    w:receive("D3:" .. newer, "Lin")
                    expect(w.warnings, warning)
                    local shown = { warning }
                    if path == "after reload" then
                        w:event("PLAYER_LOGOUT")
                        w, shown = load(w.api.HoldThePullDB, true, w.now, w.serverNow), {}
                    end
                    local function replay()
                        -- Each late break started one second before the newer Hold.
                        for _ = 1, 32 do w:receive(late:format(randomID(29999000, number)), "Lin") end
                        w:receive("F1:" .. previous, "Lin")
                        expect(w.warnings, unpack(shown))
                    end
                    replay()
                    w:receive("I1:" .. newer, "Lin")
                    shown[#shown + 1] = interrupted
                    replay()
                    assert(legacyIDs(w) == 256)
                end
            end
        end
    end)
end

test("a reload keeps the latest break in order even without a saved party roster", function()
    for _, channel in ipairs({ "PARTY", "INSTANCE_CHAT" }) do
        local function setup(w)
            w.group, w.zone = channel, "party"
        end
        local w = new(nil, setup)
        w:receive("D3:" .. breakID(2), "Lin")
        w:event("PLAYER_LOGOUT")
        w = new(client.copySave(w.api.HoldThePullDB), function(world)
            setup(world)
            world.reloading = true
        end)
        w:advance(60)
        w:receive("F1:" .. breakID(1), "Lin")
        client.expectAudibleBanners(w)
        w:receive("F1:" .. breakID(2), "Lin")
        client.expectAudibleBanners(w, linDone)
    end
end)

test("a fresh login remembers a finished break only for the player who heard it", function()
    local w = new()
    w:receive("F1:" .. breakID(2), "Lin")
    w:event("PLAYER_LOGOUT")
    local db = w.api.HoldThePullDB
    local same = new(client.copySave(db))
    same:receive("F1:" .. breakID(2), "Lin")
    client.expectAudibleBanners(same)
    same:receive("F1:" .. breakID(3), "Lin")
    client.expectAudibleBanners(same, linDone)
    local other = new(client.copySave(db), function(world) world.roster.player = { "Nox" } end)
    other:receive("F1:" .. breakID(2), "Lin")
    client.expectAudibleBanners(other, linDone)
end)

local function prepareCombatDone(channel)
    local function join(w)
        w.group, w.zone = channel, channel == "RAID" and "raid" or "party"
    end
    local sender = new({ breaksEnabled = false }, join)
    local peer = new({ breaksEnabled = false }, function(w)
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
        client.expectAudibleBanners(peer, warning, miraDone, warning)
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
        client.expectAudibleBanners(peer, warning, miraDone, senderWarning)
        expect(peer.printed)
    end)
end

test("recipient combat honors current settings when Done arrives", function()
    for _, toggle in ipairs({ "enabled", "bannersEnabled", "groupDone", "bannerDungeons", "bannerOpenWorld" }) do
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

test("a raid Done dropped in lockdown stays dropped when the next drink sends its own Hold and Done", function()
    local w = new({ shareHold = false, shareDone = false }, function(clientWorld)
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
    local db = { shareHold = false, shareDone = false, message = text, doneMessage = text }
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


test("minimap hover ends in combat when another addon uses its own tooltip", function()
    local w = new()
    local minimap = w.api.LibStub("LibDBIcon-1.0")
    local icon = minimap:GetMinimapButton("HoldThePull")
    local launcher = w.api.LibStub("LibDataBroker-1.1"):GetDataObjectByName("HoldThePull")
    icon:GetScript("OnEnter")(icon)
    assert(minimap.tooltip:IsOwned(icon) and minimap.tooltip:IsShown())
    launcher.OnTooltipShow({ AddLine = function() end, IsOwned = function() return false end })
    setCombat(w, true)
    icon:GetScript("OnLeave")(icon)
    assert(not minimap.tooltip:IsShown())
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
        local id = assert(attempts[1]:match("^PARTY D3:(%x+):0$"))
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
        expect(attempts, "PARTY D3:" .. id .. ":0", (finish == "combat" and "PARTY I1:" or "PARTY F1:") .. id)
        expect(attempts.times, 0, at)
        client.expectAudibleBanners(w, ownBanner, finish == "combat" and miraInterrupted or miraDone)
    end
end)

local markerError = {}
local function markerFailure() error(markerError) end

local function expectMarkerError(run, ...)
    local ok, reason = pcall(run, ...)
    assert(not ok and reason == markerError, reason)
end

local function expectAttributes(button, expected)
    for key, value in pairs(expected) do assert(button.attributes[key] == value, key) end
    for key in pairs(button.attributes) do assert(expected[key] ~= nil, key) end
end

test("party marks set up each left click to request that role's marker and hide the icon afterward", function()
    local w, icons = markedParty()
    for unit, marker in pairs({ player = 4, party1 = 6, party2 = 4 }) do
        local icon = icons[unit]
        assert(icon.template == "SecureActionButtonTemplate")
        assert(icon.shown)
        expectAttributes(icon, { ["*type1"] = "raidtarget", action = "set", useOnKeyDown = false,
            unit = unit, marker = marker })
    end
    icons.party1:Click("LeftButton")
    assert(not w:marker(2) and not icons.party1.shown and icons.player.shown and icons.party2.shown)
    w.roster.party2 = nil
    w:event("GROUP_ROSTER_UPDATE")
    assert(w:marker(2) == 6 and icons.party1.shown)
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

test("party markers and click targets show only in a party, even if the party frames stay visible", function()
    local w, icons = markedParty()
    local function expectShown(shown)
        for row, unit in ipairs({ "player", "party1", "party2" }) do
            assert((w:marker(row) or false) == (shown and (unit == "party1" and 6 or 4)), unit .. " marker")
            assert(icons[unit]:Click("RightButton") == shown, unit .. " click target")
        end
    end
    expectShown(true)
    for _, raid in ipairs({ false, true }) do
        w.group = raid and "RAID" or nil
        w:event("GROUP_ROSTER_UPDATE")
        expectShown(false)
        w.group = "PARTY"
        w:event("GROUP_ROSTER_UPDATE")
        expectShown(true)
    end
end)

test("a left-clicked party marker stays hidden through pause, settings and profile changes", function()
    local w, icons = markedParty()
    assert(icons.party1:Click("LeftButton"))
    for _, key in ipairs({ "enabled", "tankHealerMarks" }) do
        w:set(key, false)
        w:set(key, true)
        assert(not w:marker(2) and not icons.party1.shown and icons.party2.shown, key)
    end
    w:set("enabled", false)
    setCombat(w, true)
    w.api.SlashCmdList.HTP("toggle")
    setCombat(w, false)
    assert(not w:marker(2) and not icons.party1.shown and icons.party2.shown)
    assert(w.addon.profiles.create(1, "Dungeon"))
    assert(not w:marker(2) and not icons.party1.shown and icons.party2.shown)
end)

test("party marks stay hidden when a member leaves and return after leaving and rejoining", function()
    local w, icons = markedParty()
    icons.player:Click("RightButton")
    assert(w.menu.title == nil)
    assert(icons.player.shown)
    w.menu["Hide this marker"]()
    assert(not icons.player.shown and not w:marker(1) and icons.party1.shown and icons.party2.shown)
    assert(w.addon.profiles.create(1, "Raid"))
    w:set("tankMarker", 8)
    assert(not icons.player.shown and w:marker(2) == 8)
    w:set("profileID", 1)
    assert(not icons.player.shown and w:marker(2) == 6)
    local healer = w.roster.party2
    w.roster.party2, w.roles.party2 = nil, nil
    w:event("GROUP_ROSTER_UPDATE")
    assert(not icons.player.shown and icons.party1.shown and not icons.party2.shown)
    icons.party1:Click("RightButton")
    w.menu["Hide all markers"]()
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
    w.menu["Hide all markers"]()
    w:set("markDungeons", false)
    w:set("markRaids", false)
    w:set("markOpenWorld", false)
    w:set("markOpenWorld", true)
    assert(not icons.player.shown and not icons.party1.shown and not icons.party2.shown)
    settings.findRow(w.option, restoreLabel).buttonClick()
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
    icons.player:Click("LeftButton")
    for _, icon in ipairs({ icons.party1, icons.party2 }) do
        icon:Click("RightButton")
        w.menu["Hide this marker"]()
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
    assert(party.printed[2] == marksPartyOnlyNotice)
    party.group = "PARTY"
    party:event("GROUP_ROSTER_UPDATE")
    assert(icons.player.shown and icons.party1.shown and icons.party2.shown)
end)

test("/htp marks explains when markers are off in the current zone or a battleground", function()
    local w = new({ tankHealerMarks = true, markOpenWorld = false })
    local note = noticePrefix .. "Tank & Healer Markers are off in this zone.|r"
    w.api.SlashCmdList.HTP("marks")
    w.zone = "pvp"
    w:set("markOpenWorld", true)
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed, note, note)
end)

local compactPartyNote = noticePrefix
    .. "Party markers need Blizzard's Use Raid-Style Party Frames turned on in Edit Mode.|r"

test("/htp marks asks for raid-style party frames when they're missing and keeps manual hides", function()
    local w = new({ tankHealerMarks = true })
    local member, second = compactRaidMember("raid2"), compactRaidMember("raid3")
    raidFrame(w, { raid2 = "TANK", raid3 = "HEALER" }, { member, second })
    assert(member.button:Click("RightButton"))
    w.menu["Hide this marker"]()
    w.group = "PARTY"
    w:event("GROUP_ROSTER_UPDATE")
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed, compactPartyNote)
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    assert(not w:marker(member) and w:marker(second) == 4)
    assert(not member.button:Click("RightButton") and second.button:Click("RightButton"))
end)

test("/htp marks asks for raid-style party frames when they're not visible and keeps manual hides", function()
    local w, icons = markedParty()
    local party = w.api.CompactPartyFrame
    assert(icons.party1:Click("RightButton"))
    w.menu["Hide this marker"]()
    assert(icons.party2:Click("LeftButton"))
    party.hidden = true
    party:OnHide()
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed, compactPartyNote)
    party.hidden = false
    party:OnShow()
    assert(w:marker(1) == 4 and not w:marker(2) and not w:marker(3))
end)

test("/htp marks sets up visible raid-style party frames that HoldThePull hasn't seen yet", function()
    local w = new({ tankHealerMarks = true })
    installPartyFrames(w)
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed)
    assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4)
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

test("a replacement healer gets a marker while the clicked player stays hidden in combat", function()
    local w, icons = markedParty()
    local guids = w.guids
    guids.party1, guids.party2 = "Player-1-00000002", "Player-1-00000003"
    assert(icons.party2:Click("LeftButton"))
    setCombat(w, true)
    w.roles.party1 = "HEALER"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(w:marker(2) == 4 and not w:marker(3))
    guids.party1, guids.party2 = guids.party2, guids.party1
    w:event("GROUP_ROSTER_UPDATE")
    assert(not w:marker(2) and w:marker(3) == 4)
    w.roles.party1 = "TANK"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(not w:marker(2))
    setCombat(w, false)
    assert(w:marker(2) == 6)
end)

test("a party marker changed in Settings stays visible through a roster update in combat", function()
    local w, icons = markedParty()
    assert(icons.party1:Click("LeftButton"))
    assert(not w:marker(2))
    w:set("tankMarker", 8)
    assert(w:marker(2) == 8)
    setCombat(w, true)
    w:event("GROUP_ROSTER_UPDATE")
    assert(w:marker(2) == 8)
end)

test("a replacement party marker stays visible through every kind of refresh in combat", function()
    local w, icons = markedParty()
    local party = w.api.CompactPartyFrame
    assert(icons.party1:Click("LeftButton"))
    w:set("tankMarker", 8)
    setCombat(w, true)
    assert(w:marker(2) == 8)
    party.hidden = true
    party:OnHide()
    assert(not w:marker(2))
    party.hidden = false
    party:OnShow()
    assert(w:marker(2) == 8, "after the frame returns")
    w:set("markDungeons", false)
    w.zone = "party"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    assert(not w:marker(2))
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    assert(w:marker(2) == 8, "after the zone returns")
    w:set("tankMarker", 6)
    assert(w:marker(2) == 6, "after changing back to the clicked marker")
    w.roles.party1 = "HEALER"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(w:marker(2) == 4, "after a role change")
    w.roles.party1 = "TANK"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(w:marker(2) == 6, "after the role returns")
end)

test("a role check alone brings back a clicked marker, after combat if one is underway", function()
    for _, combat in ipairs({ false, true }) do
        for _, assigned in ipairs({ false, true }) do
            local w, icons = markedParty()
            assert(icons.party1:Click("LeftButton") and not w:marker(2))
            if combat then setCombat(w, true) end
            if assigned then w:event("PLAYER_ROLES_ASSIGNED") end
            assert((w:marker(2) or false) == (assigned and not combat and 6 or false))
            if combat then setCombat(w, false) end
            assert((w:marker(2) or false) == (assigned and 6 or false))
        end
    end
end)

test("a click that kept its marker does not hide it after the option or profile changes", function()
    for _, change in ipairs({ "option", "profile" }) do
        local w, icons = markedParty()
        assert(w.addon.profiles.create(1, "Raid"))
        w:set("profileID", 1)
        w:set("keepMarkIcons", true)
        assert(icons.party1:Click("LeftButton") and w:marker(2) == 6)
        if change == "option" then w:set("keepMarkIcons", false) else w:set("profileID", 2) end
        assert(not w.addon.profile.keepMarkIcons and w:marker(2) == 6 and icons.party1.shown, change)
        assert(icons.party1:Click("LeftButton") and not w:marker(2))
    end
end)

test("marker clicks and menus do nothing when their handlers run in combat", function()
    local w, icons = markedParty()
    local raid = new({ tankHealerMarks = true })
    local member = raidFrame(raid, { raid2 = "TANK" })
    icons.party1:Click("RightButton")
    local menu = w.menu
    w.menu = nil
    setCombat(w, true)
    setCombat(raid, true)
    icons.party1:PostClick("LeftButton")
    icons.party1:PostClick("RightButton")
    member.button:OnClick("RightButton")
    assert(not w.menu and not raid.menu)
    menu["Hide this marker"]()
    assert(w:marker(1) == 4 and w:marker(2) == 6)
    menu["Hide all markers"]()
    assert(w:marker(1) == 4 and w:marker(2) == 6)
    setCombat(w, false)
    setCombat(raid, false)
    assert(w:marker(1) == 4 and w:marker(2) == 6 and icons.party1.shown and raid:marker(member) == 6)
end)

test("a hidden party marker follows the player to another slot", function()
    local w, icons = markedParty()
    local guids = w.guids
    guids.party1, guids.party2 = "Player-1-00000002", "Player-1-00000003"
    icons.party1:Click("RightButton")
    w.menu["Hide this marker"]()
    assert(not w:marker(2) and w:marker(3) == 4)
    guids.party1, guids.party2 = guids.party2, guids.party1
    w:event("GROUP_ROSTER_UPDATE")
    assert(w:marker(2) == 6 and not w:marker(3))
end)

test("Hide All also covers party and raid newcomers, and a reload brings every marker back", function()
    local party, icons = markedParty()
    icons.party1:Click("RightButton")
    party.menu["Hide all markers"]()
    party.roster.party3, party.roles.party3 = { "Kai" }, "HEALER"
    party:event("GROUP_ROSTER_UPDATE")
    for row = 1, 4 do assert(not party:marker(row), row) end
    local again = reload(party)
    installPartyFrames(again)
    again.roster.party3, again.roles.party3 = { "Kai" }, "HEALER"
    again.api.PartyFrame:OnShow()
    assert(again:marker(1) == 4 and again:marker(2) == 6 and again:marker(3) == 4 and again:marker(4) == 4)

    local roles = { raid2 = "TANK", raid3 = "HEALER" }
    local members = { compactRaidMember("raid2") }
    local raid = new({ tankHealerMarks = true })
    raidFrame(raid, roles, members)
    members[1].button:Click("RightButton")
    raid.menu["Hide all markers"]()
    members[2] = compactRaidMember("raid3")
    raid:event("GROUP_ROSTER_UPDATE")
    assert(not raid:marker(members[1]) and not raid:marker(members[2]))
    local fresh = { compactRaidMember("raid2"), compactRaidMember("raid3") }
    raid = reload(raid)
    raidFrame(raid, roles, fresh)
    assert(raid:marker(fresh[1]) == 6 and raid:marker(fresh[2]) == 4)
end)

local function countCalls(counts, object, method)
    local original = object[method]
    counts[method] = counts[method] or 0
    object[method] = function(...)
        counts[method] = counts[method] + 1
        return original(...)
    end
end

test("party markers do no work after hiding once while paused, off, hidden, solo or in a raid", function()
    local restore = {
        enabled = function(w) w:set("enabled", true) end,
        tankHealerMarks = function(w) w:set("tankHealerMarks", true) end,
        hideAll = function(w) settings.findRow(w.option, restoreLabel).buttonClick() end,
        solo = function(w) w.group = "PARTY" w:event("GROUP_ROSTER_UPDATE") end,
        raid = function(w) w.group = "PARTY" w:event("GROUP_ROSTER_UPDATE") end,
    }
    local hide = {
        enabled = function(w) w:set("enabled", false) end,
        tankHealerMarks = function(w) w:set("tankHealerMarks", false) end,
        hideAll = function(w, tank) tank.button:Click("RightButton") w.menu["Hide all markers"]() end,
        solo = function(w) w.group = nil w:event("GROUP_ROSTER_UPDATE") end,
        raid = function(w) w.group = "RAID" w:event("GROUP_ROSTER_UPDATE") end,
    }
    for reason in pairs(hide) do
        local w = markedParty()
        local party = w.api.CompactPartyFrame
        local tank = party.memberUnitFrames[2]
        local icon, button, anchor, lookups = {}, {}, {}, {}
        countCalls(icon, tank.picture, "Hide")
        countCalls(button, tank.button, "Hide")
        countCalls(anchor, tank.roleIcon, "GetPoint")
        countCalls(lookups, w.api, "UnitGroupRolesAssigned")
        hide[reason](w, tank)
        party:RefreshMembers()
        w:event("PLAYER_ROLES_ASSIGNED")
        assert(not w:marker(2) and not tank.button.shown, reason)
        expect({ icon.Hide, button.Hide, anchor.GetPoint, lookups.UnitGroupRolesAssigned }, 1, 1, 0, 0)
        restore[reason](w)
        assert(w:marker(2) == 6 and tank.button.shown and anchor.GetPoint > 0, reason)
        assert(lookups.UnitGroupRolesAssigned > 0, reason)
    end
end)

test("a hidden party frame hides only that player's marker without looking up their role", function()
    for _, combat in ipairs({ false, true }) do
        local w = markedParty()
        local party = w.api.CompactPartyFrame
        local tank = party.memberUnitFrames[2]
        if combat then setCombat(w, true) end
        local isVisible, looked = tank.IsVisible, {}
        local assigned = w.api.UnitGroupRolesAssigned
        w.api.UnitGroupRolesAssigned = function(unit)
            looked[unit] = true
            return assigned(unit)
        end
        local button = {}
        countCalls(button, tank.button, "SetPoint")
        countCalls(button, tank.button, "SetSize")
        tank.IsVisible = function() return false end
        party:RefreshMembers()
        expect({ button.SetPoint, button.SetSize }, 0, 0)
        assert(w:marker(1) == 4 and not w:marker(2) and w:marker(3) == 4)
        assert(looked.player and looked.party2 and not looked.party1 and w.roster.party1)
        assert(combat or not tank.button.shown)
        tank.IsVisible = isVisible
        party:RefreshMembers()
        assert(w:marker(2) == 6)
        if combat then setCombat(w, false) end
        assert(tank.button:Click("LeftButton") and not w:marker(2))
    end
end)

test("party click targets hide after combat when markers turned off during the fight", function()
    local w, icons = markedParty()
    setCombat(w, true)
    w:set("tankHealerMarks", false)
    assert(not w:marker(2) and icons.party1.shown)
    setCombat(w, false)
    assert(not icons.party1.shown and not icons.party1:Click("LeftButton"))
end)

test("party markers prepare hidden icons but leave hidden click targets alone", function()
    local w = markedParty()
    local party = w.api.CompactPartyFrame
    local tank = party.memberUnitFrames[2]
    local icon, button = {}, {}
    countCalls(icon, tank.picture, "SetPoint")
    countCalls(button, tank.button, "SetPoint")
    countCalls(button, tank.button, "SetSize")
    w.roles.party1 = "DAMAGER"
    w:event("PLAYER_ROLES_ASSIGNED")
    expect({ icon.SetPoint, button.SetPoint, button.SetSize }, 1, 0, 0)
    party:RefreshMembers()
    expect({ icon.SetPoint, button.SetPoint, button.SetSize }, 2, 0, 0)
end)

local function expectMarkerObjects(w, textures)
    expect({ w.markerLayers, w.markerTextures, w.markerDrivers }, 2, textures, 1)
end

test("party marker setup reuses its layers, textures and visibility driver across three failed attempts", function()
    for _, failure in ipairs({ "icon", "hook error", "OnShow", "OnHide" }) do
        local w = new()
        installPartyFrames(w)
        local party, api = w.api.CompactPartyFrame, w.api
        local createFrame, hook = api.CreateFrame, api.hooksecurefunc
        local attempts = 0
        if failure == "icon" then
            api.CreateFrame = function(...)
                local frame = createFrame(...)
                local createTexture = frame.CreateTexture
                frame.CreateTexture = function(...)
                    if attempts <= 3 and w.markerTextures == attempts then error(markerError) end
                    return createTexture(...)
                end
                return frame
            end
        elseif failure == "hook error" then
            api.hooksecurefunc = markerFailure
        else
            party.rejectHook = failure
        end
        local throws = failure == "icon" or failure == "hook error"
        for attempt = 1, 3 do
            attempts = attempt
            local run = attempt == 1 and w.set or w.event
            local event = attempt == 1 and "tankHealerMarks" or "GROUP_ROSTER_UPDATE"
            if throws then expectMarkerError(run, w, event, true) else run(w, event, true) end
            for row = 1, 3 do assert(not w:marker(row), failure) end
        end
        attempts, api.CreateFrame, api.hooksecurefunc, party.rejectHook = 4, createFrame, hook, nil
        w:event("GROUP_ROSTER_UPDATE")
        expectMarkerObjects(w, 5)
        assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4, failure)
        assert(party.memberUnitFrames[2].button:Click("LeftButton") and not w:marker(2))
        w.roles.party2 = "TANK"
        party:RefreshMembers()
        assert(w:marker(3) == 6, "RefreshMembers must work after a retry")
        party.hidden = true
        party:OnHide()
        assert(not w:marker(3), "OnHide must work after a retry")
        party.hidden = false
        party:OnShow()
        assert(w:marker(3) == 6, "OnShow must work after a retry")
        expectMarkerObjects(w, 5)
    end
end)

test("marker setup reuses its layers and click frame when the visibility driver errors", function()
    for _, group in ipairs({ "party", "raid" }) do
        for _, registered in ipairs({ false, true }) do
            local w = new()
            local member
            if group == "raid" then
                member = raidFrame(w, { raid2 = "TANK" })
            else
                installPartyFrames(w)
                member = w.api.CompactPartyFrame.memberUnitFrames[2]
            end
            local register, fails, driven = w.api.RegisterStateDriver, true, {}
            w.api.RegisterStateDriver = function(frame, ...)
                driven[#driven + 1] = frame
                if registered or not fails then register(frame, ...) end
                if fails then error(markerError) end
            end
            expectMarkerError(w.set, w, "tankHealerMarks", true)
            for _ = 1, 2 do expectMarkerError(w.event, w, "GROUP_ROSTER_UPDATE") end
            assert(#driven == 3 and w.markerLayers == 2 and not w:marker(member), group)
            fails = false
            for _ = 1, 2 do w:event("GROUP_ROSTER_UPDATE") end
            assert(#driven == 4 and w.markerLayers == 2 and w:marker(member) == 6, group)
            for _, frame in ipairs(driven) do assert(frame == member.button.parent, "reuse the click frame") end
            assert(member.button:Click("RightButton"))
            setCombat(w, true)
            assert(w:marker(member) == 6 and not member.button:Click("RightButton"), group)
        end
    end
end)

test("raid marker setup installs the missing hooks after three failed attempts", function()
    for _, failure in ipairs({ "OnShow", "OnHide", "RefreshSize" }) do
        local w = new()
        local roles = { raid2 = "TANK" }
        local member = raidFrame(w, roles)
        local raid, hook = w.api.CompactRaidFrameContainer, w.api.hooksecurefunc
        if failure == "RefreshSize" then w.api.hooksecurefunc = markerFailure else raid.rejectHook = failure end
        for attempt = 1, 3 do
            local run = attempt == 1 and w.set or w.event
            local event = attempt == 1 and "tankHealerMarks" or "GROUP_ROSTER_UPDATE"
            if failure == "RefreshSize" then expectMarkerError(run, w, event, true) else run(w, event, true) end
            assert(not w:marker(member) and not raid.RefreshSize, failure)
        end
        w.api.hooksecurefunc, raid.rejectHook = hook, nil
        w:event("GROUP_ROSTER_UPDATE")
        assert(w:marker(member) == 6 and member.button:Click("RightButton"), failure)
        roles.raid2 = "HEALER"
        raid:RefreshSize()
        assert(w:marker(member) == 4, "RefreshSize must work after a retry")
        raid.hidden = true
        raid:OnHide()
        assert(not w:marker(member), "OnHide must work after a retry")
        raid.hidden = false
        raid:OnShow()
        assert(w:marker(member) == 4, "OnShow must work after a retry")
        expectMarkerObjects(w, 1)
    end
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
        expect(picture.anchor, "TOP", "TOPLEFT", 11.5, -21)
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

test("party marks appear when the party frame first shows, without another roster update", function()
    local w = new({ tankHealerMarks = true })
    installPartyFrames(w)
    w.api.PartyFrame:OnShow()
    local members = w.api.CompactPartyFrame.memberUnitFrames
    assert(w:marker(2) == 6 and w:marker(3) == 4, "missing party marks after the frame shows")
    assert(members[2].button:Click("LeftButton") and not w:marker(2))
    assert(members[3].button:Click("RightButton") and w.menu["Hide this marker"])
end)

test("a rejected party frame hook is retried on the next roster update", function()
    local w = new({ tankHealerMarks = true }, function(world) world.api.PartyFrame.rejectHook = "OnShow" end)
    local parent = w.api.PartyFrame
    w:event("GROUP_ROSTER_UPDATE")
    assert(not parent.OnShow)
    parent.rejectHook = nil
    for _ = 1, 2 do w:event("GROUP_ROSTER_UPDATE") end
    installPartyFrames(w)
    parent:OnShow()
    assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4)
end)

test("party marks wait until combat ends when the party frame first shows in combat", function()
    local w = new()
    w:set("tankHealerMarks", true)
    setCombat(w, true)
    installPartyFrames(w)
    w.api.PartyFrame:OnShow()
    local tank = w.api.CompactPartyFrame.memberUnitFrames[2]
    assert(not tank.picture and not tank.button)
    setCombat(w, false)
    assert(w:marker(2) == 6 and w:marker(3) == 4 and tank.button:Click("LeftButton"))
end)

test("party marks follow frame visibility and reuse the same buttons after re-enabling", function()
    local w, icons = markedParty()
    local party = w.api.CompactPartyFrame
    local tank = icons.party1
    party.hidden = true
    w.api.PartyFrame:OnShow()
    assert(not w:marker(2) and not tank.shown)
    party.hidden = false
    party:OnShow()
    assert(w:marker(2) == 6 and tank.shown)
    party.hidden = true
    party:OnHide()
    assert(not w:marker(2) and not tank.shown)
    party.hidden = false
    party:OnShow()
    w.partyPreview = true
    party:RefreshMembers()
    assert(not w:marker(2) and not tank.shown)
    w.partyPreview = false
    party:RefreshMembers()
    assert(w:marker(2) == 6 and tank.shown)
    for _, key in ipairs({ "tankHealerMarks", "enabled" }) do
        w:set(key, false)
        assert(not w:marker(2) and not tank.shown)
        w:set(key, true)
        assert(icons.party1 == tank and tank.shown and w:marker(2) == 6)
    end
end)

test("party marks skip a missing or secret anchor and keep updating other frames", function()
    local w = markedParty()
    local party = w.api.CompactPartyFrame
    local tank = party.memberUnitFrames[2]
    local role = tank.roleIcon
    for _, missingAnchor in ipairs({
        { GetPoint = function() end, GetHeight = role.GetHeight },
        { GetPoint = function() return "TOPLEFT", tank, "TOPLEFT", secret, -2 end, GetHeight = role.GetHeight },
        { GetPoint = role.GetPoint, GetHeight = function() return secret end },
    }) do
        tank.roleIcon = missingAnchor
        w.roles.party2 = "TANK"
        party:RefreshMembers()
        assert(not w:marker(2) and not tank.button:Click("LeftButton"))
        assert(w:marker(3) == 6)
        tank.roleIcon, w.roles.party2 = role, "HEALER"
        party:RefreshMembers()
        assert(w:marker(2) == 6 and tank.button.shown and w:marker(3) == 4)
    end
end)

test("party marks show a healer who joins during combat", function()
    local w = markedParty()
    local slot = w.api.CompactPartyFrame.memberUnitFrames[4]
    local picture = slot.picture
    assert(not slot:IsVisible() and picture and not picture.shown)
    expect(picture.anchor, "TOP", "TOPLEFT", 11.5, -21)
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

test("a party marker error at combat end or world entry still forgets a replaced player", function()
    for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
        for _, replaced in ipairs({ false, true }) do
            local w = new({ tankHealerMarks = true })
            w:receive("D3:ab:0", "Lin")
            if event == "PLAYER_REGEN_ENABLED" then setCombat(w, true) else w:event("PLAYER_LEAVING_WORLD") end
            if replaced then w.roster.party1 = { "Kai" } end
            w.combat = false
            w.addon.partyMarks.update = markerFailure
            expectMarkerError(w.event, w, event, false, false)
            w.roster.party1 = { "Lin" }
            w:receive("F1:ab", "Lin")
            expect(w.warnings, "Hold the pull, Lin is eating/drinking.", not replaced and linDone or nil)
        end
    end
end)

test("a party marker error at combat end leaves breaks and Thank Buffers working", function()
    local w = thankWorld({ thankBuffers = true, tankHealerMarks = true })
    setCombat(w, true)
    w.addon.partyMarks.update = markerFailure
    expectMarkerError(setCombat, w, false)
    addedBuffs(w, buffFrom("target"))
    expect(w.emotes, "THANK target")
    w:buffs(w:drink())
    w:nextFrame()
    expect(w.chat, "PARTY " .. hold)
end)

test("a party marker error while loading leaves the minimap button and breaks working", function()
    local w = new({ tankHealerMarks = true }, nil, function(world, loaded)
        world.addon.partyMarks.update = markerFailure
        world.auras = { world:drink() }
        world:event("PLAYER_ENTERING_WORLD", true, false)
        expectMarkerError(loaded)
        expect(world.chat, "PARTY " .. hold)
    end)
    assert(w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull"):IsShown())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
end)

test("party markers recover when the party frame shows after an error while loading", function()
    for _, worldFirst in ipairs({ false, true }) do
        local w = new({ tankHealerMarks = true }, nil, function(world, loaded)
            installPartyFrames(world)
            local register = world.api.RegisterStateDriver
            world.api.RegisterStateDriver = markerFailure
            world.auras = { world:drink() }
            if worldFirst then world:event("PLAYER_ENTERING_WORLD", true, false) end
            expectMarkerError(loaded)
            expect(world.chat, worldFirst and "PARTY " .. hold or nil)
            world.api.RegisterStateDriver = register
        end)
        assert(not w:marker(2))
        assert(w.api.PartyFrame.OnShow, "the party frame hook must survive a marker error")
        w.api.PartyFrame:OnShow()
        assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4)
    end
end)

test("party markers set up when Blizzard's raid frames load after the world", function()
    local continue
    local w = new({ tankHealerMarks = true }, nil, function(world, loaded)
        world.api.EventUtil.ContinueOnAddOnLoaded = function(name, callback)
            assert(name == "Blizzard_CompactRaidFrames" and not continue)
            continue = callback
        end
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
    installPartyFrames(w)
    continue()
    assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4 and w.api.PartyFrame.OnShow)
end)

-- Leaves a reload waiting for one more event before it enters the world.
local function unsettledReload(event, ...)
    local fields = { ... }
    return new({ tankHealerMarks = true }, function(world)
        world.combat = event == "UI_ERROR_MESSAGE"
    end, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        world.settle = function() world:event(event, unpack(fields)) end
    end)
end

test("a marker error while a reload settles keeps the message or mana alert that settled it", function()
    local w = unsettledReload("CHAT_MSG_ADDON", "HoldPull", "D3:ab:0", "PARTY", "Lin")
    w.addon.partyMarks.update = markerFailure
    expectMarkerError(w.settle)
    expect(w.warnings, "Hold the pull, Lin is eating/drinking.")

    w = unsettledReload("UI_ERROR_MESSAGE", "OUT_OF_MANA")
    w.addon.partyMarks.update = markerFailure
    expectMarkerError(w.settle)
    expect(w.chat, "PARTY " .. outOfMana)
    expect(w.warnings, "Mira is out of mana.")
end)

test("the event that settles a reload refreshes markers once", function()
    for _, event in ipairs({ "CHAT_MSG_ADDON", "PLAYER_REGEN_ENABLED", "PLAYER_ROLES_ASSIGNED" }) do
        local w = unsettledReload(event)
        local calls = {}
        countCalls(calls, w.addon.partyMarks, "update")
        w.settle()
        expect({ calls.update }, 1)
    end
end)

test("a party marker error while entering the world leaves breaks working", function()
    local w = new({ tankHealerMarks = true })
    w:event("PLAYER_LEAVING_WORLD")
    w.addon.partyMarks.update = markerFailure
    expectMarkerError(w.event, w, "PLAYER_ENTERING_WORLD", false, false)
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. hold)
end)

test("a party marker error on a roster change still tells the new group about a break", function()
    local w = new({ tankHealerMarks = true }, function(world) world.group = nil end)
    w:buffs(w:drink())
    expect(w.chat)
    w.addon.partyMarks.rosterChanged = markerFailure
    w.group = "PARTY"
    expectMarkerError(w.event, w, "GROUP_ROSTER_UPDATE")
    expect(w.chat, "PARTY " .. hold)
end)

test("a party marker error on leaving a group still forgets that group's breaks", function()
    for _, left in ipairs({ false, true }) do
        local w = new({ tankHealerMarks = true })
        w:event("GROUP_JOINED", w.api.LE_PARTY_CATEGORY_HOME, "A")
        w:receive("D3:ab:0", "Lin")
        w.addon.partyMarks.rosterChanged = markerFailure
        if left then expectMarkerError(w.event, w, "GROUP_LEFT", w.api.LE_PARTY_CATEGORY_HOME, "A") end
        w:receive("F1:ab", "Lin")
        expect(w.warnings, "Hold the pull, Lin is eating/drinking.", not left and linDone or nil)
    end
end)

test("a party marker error on leaving a group still tells the next group about your break", function()
    for _, case in ipairs({ { false, true }, { true, true }, { false, false }, { true, false } }) do
        local fails, knownGroup = unpack(case)
        local w = new({ tankHealerMarks = true })
        if knownGroup then w:event("GROUP_JOINED", w.api.LE_PARTY_CATEGORY_HOME, "A") end
        w:buffs(w:drink())
        expect(w.chat, "PARTY " .. hold)
        w.group = nil
        local rosterChanged = w.addon.partyMarks.rosterChanged
        if fails then
            w.addon.partyMarks.rosterChanged = markerFailure
            expectMarkerError(w.event, w, "GROUP_LEFT", w.api.LE_PARTY_CATEGORY_HOME, "A")
            w.addon.partyMarks.rosterChanged = rosterChanged
        else
            w:event("GROUP_LEFT", w.api.LE_PARTY_CATEGORY_HOME, "A")
        end
        w.group = "PARTY"
        w:event("GROUP_JOINED", w.api.LE_PARTY_CATEGORY_HOME, "B")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, "PARTY " .. hold, "PARTY " .. hold)
        w:nextFrame()
        w:buffs()
        w:advance(3)
        expect(w.chat, "PARTY " .. hold, "PARTY " .. hold, "PARTY " .. done)
    end
end)

test("a party marker error on a roster change still forgets a replaced player and hears the new one", function()
    for _, updated in ipairs({ false, true }) do
        local w = new({ tankHealerMarks = true })
        w:receive("D3:ab:0", "Lin")
        w.addon.partyMarks.rosterChanged = markerFailure
        local function replace(name)
            w.roster.party1 = { name }
            if updated then expectMarkerError(w.event, w, "GROUP_ROSTER_UPDATE") end
        end
        replace("Kai")
        if updated then w:receive("D3:cd:0", "Kai") end
        replace("Lin")
        w:receive("F1:ab", "Lin")
        expect(w.warnings, "Hold the pull, Lin is eating/drinking.",
            updated and "Hold the pull, Kai is eating/drinking." or linDone)
    end
end)

test("a party marker error during a profile switch leaves later settings and Thank Buffers working", function()
    local w = thankWorld({ tankHealerMarks = true })
    assert(w.addon.profiles.create(1, "Raid"))
    w:set("thankBuffers", true)
    w:set("profileID", 1)
    local buff = buffFrom("target")
    w.auras = { buff }
    addedBuffs(w, buff)
    w.addon.partyMarks.update = markerFailure
    local errors = client.recordErrors(w)
    w:set("profileID", 2)
    assert(#errors == 1 and errors[1] == markerError and w.addon.character.profileID == 2)
    local fresh = buffFrom("focus")
    w.auras = { buff, fresh }
    addedBuffs(w, fresh)
    w:event("UNIT_AURA", "player", { updatedAuraInstanceIDs = { buff.auraInstanceID } })
    w:advance(2)
    expect(w.emotes, "THANK focus")
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(button:IsShown())
    w:set("minimap", false)
    assert(not button:IsShown(), "later settings must still apply")
end)

test("a Thank Buffers zone error leaves a settings change able to finish the break", function()
    local w = new({ thankBuffers = true })
    w:buffs(w:drink())
    w:nextFrame()
    w.auras = {}
    expect(w.chat, "PARTY " .. hold)
    w.addon.thankBuffers.zoneSetting = function() error("simulated zone failure") end
    w:set("holdSound", false)
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
end)

local function rejectBannerPrefix(world)
    world.api.Enum.RegisterAddonMessagePrefixResult.InvalidPrefix, world.prefixResult = 2, 2
end

test("a party marker error while resuming still clears Paused, warns about banners and announces the break", function()
    local w = new({ enabled = false, tankHealerMarks = true }, rejectBannerPrefix)
    local label = pausedRow(w)
    assert(label.shown)
    w:buffs(w:drink())
    expect(w.chat)
    expect(w.printed)
    w.addon.partyMarks.update = markerFailure
    expectMarkerError(w.set, w, "enabled", true)
    assert(not label.shown)
    expect(w.printed, bannerFailureNotice)
    expect(w.chat, "PARTY " .. hold)
end)

test("a party marker error during a profile switch still reports broken banners first", function()
    local w = new({ profilesVersion = 1, profiles = {
        [1] = { values = { bannersEnabled = false } }, [2] = { name = "Raid", values = {} },
    } }, rejectBannerPrefix)
    expect(w.printed)
    w.addon.partyMarks.update = markerFailure
    local errors = client.recordErrors(w)
    w:set("profileID", 2)
    assert(#errors == 1 and errors[1] == markerError and w.addon.character.profileID == 2)
    expect(w.printed, bannerFailureNotice)
end)

test("a pause or resume queued in combat refreshes markers once when the fight ends", function()
    for _, enabled in ipairs({ true, false }) do
        local w = new({ enabled = enabled, tankHealerMarks = true })
        setCombat(w, true)
        w.api.SlashCmdList.HTP("toggle")
        local calls = {}
        countCalls(calls, w.addon.partyMarks, "update")
        setCombat(w, false)
        assert(w.addon.character.enabled == not enabled)
        expect({ calls.update }, 1)
    end
end)

test("party marks use the assigned role of each party token", function()
    local w = markedParty()
    w.roster.party3, w.roster.party4 = { "Tao" }, { "Nox" }
    w.roles.party3, w.roles.party4 = "TANK", "HEALER"
    w:set("keepMarkIcons", true)
    local units = { "player", "party1", "party2", "party3", "party4" }
    local buttons = {}
    for row in ipairs(units) do buttons[row] = assert(w.api.CompactPartyFrame.memberUnitFrames[row].button) end
    local assigned = { "HEALER", "TANK", "NONE", "TANK", "HEALER" }
    local function expectMarks(tank, healer)
        local markers = { TANK = tank, HEALER = healer, NONE = false }
        for row, unit in ipairs(units) do
            local member, marker = w.api.CompactPartyFrame.memberUnitFrames[row], markers[w.roles[unit]]
            local button = member.button
            assert((w:marker(row) or false) == marker and button.shown == (marker and true or false), row)
            for _, mouseButton in ipairs({ "RightButton", "LeftButton" }) do
                assert(button:Click(mouseButton) == button.shown, row)
            end
            if marker then
                assert(button == buttons[row] and button:GetAttribute("unit") == member.unit
                    and button:GetAttribute("marker") == marker, row)
            end
        end
    end
    for shift = 0, 4 do
        for row, unit in ipairs(units) do w.roles[unit] = assigned[(row + shift - 1) % 5 + 1] end
        w:event("GROUP_ROSTER_UPDATE")
        expectMarks(6, 4)
    end
    for id = 1, 8 do
        w:set("tankMarker", id)
        w:set("healerMarker", 9 - id)
        expectMarks(id, 9 - id)
    end
    local reloaded = reload(w).option.settings
    assert(reloaded.tankMarker:GetValue() == 8 and reloaded.healerMarker:GetValue() == 1)
end)

test("raid icons follow the current assigned roles of all tanks and healers", function()
    local w = new({ tankHealerMarks = true })
    local roles = { raid1 = "TANK", raid2 = "NONE", raid3 = "HEALER", raid19 = "TANK", raid40 = "HEALER" }
    local frames = {}
    for _, unit in ipairs({ "raid1", "raid2", "raid3", "raid19", "raid40" }) do
        frames[#frames + 1] = compactRaidMember(unit)
    end
    raidFrame(w, roles, frames)
    local function expectMarks(...)
        for index, marker in ipairs({ ... }) do
            local member = frames[index]
            local button = member.button
            assert((w:marker(member) or false) == marker, index)
            if marker then
                assert(button.shown and button:GetAttribute("unit") == member.unit, index)
                assert(button:Click("RightButton"), index)
                assert(not button:GetAttribute("marker") and not button:Click("LeftButton"), index)
            else
                assert(not button, "raid members without a role need no click target")
            end
        end
    end
    expectMarks(6, false, 4, 6, 4)
    roles.raid1, roles.raid3 = roles.raid3, roles.raid1
    w:event("GROUP_ROSTER_UPDATE")
    expectMarks(4, false, 6, 6, 4)
    w:set("tankMarker", 2)
    expectMarks(4, false, 2, 2, 4)
    w:set("healerMarker", 2)
    expectMarks(2, false, 2, 2, 2)
end)

test("party and raid markers and click targets stay below the role on both sides at different scales", function()
    local raid = new({ tankHealerMarks = true })
    local raidMember = raidFrame(raid, { raid2 = "TANK" })
    local icon = raidMember.picture
    local group = markedParty()
    local party = group.api.CompactPartyFrame
    local member = party.memberUnitFrames[2]
    for _, marker in ipairs({ icon, raidMember.button, member.picture, member.button }) do
        assert(marker.parent.strata == "MEDIUM")
    end
    local function check(scale, parentScale, ratio)
        raidMember.scale, member.scale = scale, scale
        raid.api.UIParent.GetEffectiveScale = function() return parentScale end
        group.api.UIParent.GetEffectiveScale = raid.api.UIParent.GetEffectiveScale
        for _, right in ipairs({ false, true }) do
            raidMember.right, member.right = right, right
            raid.api.CompactRaidFrameContainer:RefreshSize()
            party:RefreshMembers()
            assert(raidMember.picture == icon and icon.shown and member.picture.shown and member.button.shown)
            assert(raidMember.button.shown)
            local x = (right and -11.5 or 11.5) * ratio
            for _, marker in ipairs({ icon, raidMember.button, member.picture, member.button }) do
                expect(marker.anchor, "TOP", right and "TOPRIGHT" or "TOPLEFT", x, -21 * ratio)
                assert(marker.width == 11 * ratio and marker.height == marker.width)
            end
        end
    end
    for _, ratio in ipairs({ 1, 1.15, 1.5, 2 }) do check(ratio / 2, 0.5, ratio) end
    check(nil, 0.5, 1)
    check(1.5, nil, 1)
    for _, invalid in ipairs({ secret, 0, -1 }) do
        check(invalid, 0.5, 1)
        check(1.5, invalid, 1)
    end
end)

-- Returns a world with one marked tank, its row, the frame that owns it and a role setter.
local function markedTank(group)
    local w, roles, unit, member, frame
    if group == "raid" then
        w, roles, unit = new({ tankHealerMarks = true }), { raid2 = "TANK" }, "raid2"
        member = raidFrame(w, roles)
        frame = w.api.CompactRaidFrameContainer
    else
        w, unit = markedParty(), "party1"
        roles, frame = w.roles, w.api.CompactPartyFrame
        member = frame.memberUnitFrames[2]
    end
    return w, member, frame, function(role)
        roles[unit] = role
        w:event("PLAYER_ROLES_ASSIGNED")
    end
end

local function refreshFrame(frame)
    local refresh = frame.RefreshMembers or frame.RefreshSize
    refresh(frame)
end

test("party and raid markers and click targets fit short frames with 200% buff icons", function()
    for _, group in ipairs({ "party", "raid" }) do
        local _, member, frame = markedTank(group)
        member.GetBuffAuraSize = function() return 22 end
        local function check(height, size)
            member.GetHeight = function() return height end
            refreshFrame(frame)
            assert(member.picture.shown and member.button.shown, group)
            for _, marker in ipairs({ member.picture, member.button }) do
                expect({ marker.width, marker.height, marker.anchor[4] }, size, size, -21 * member.scale)
                if type(height) == "number" then
                    assert(marker.anchor[4] - marker.height >= -height * member.scale)
                end
            end
        end
        check(36, 15)
        check(44, 22)
        check(secret, 22)
        member.scale = 2
        check(36, 30)
    end
end)

test("raid markers pass left clicks through and offer the hide menu only outside combat", function()
    local w = new({ tankHealerMarks = true })
    local member = raidFrame(w, { raid2 = "TANK" })
    local button = assert(member.button)
    assert(not button.template)
    expectAttributes(button, { unit = "raid2" })
    assert(not button:Click("LeftButton"))
    assert(not w.menu and w:marker(member) == 6)
    assert(button:Click("RightButton"))
    local menu = w.menu
    w.menu = nil
    setCombat(w, true)
    assert(w:marker(member) == 6)
    assert(not button:Click("RightButton") and not button:Click("LeftButton") and not w.menu)
    menu["Hide this marker"]()
    menu["Hide all markers"]()
    assert(w:marker(member) == 6)
    setCombat(w, false)
    assert(w:marker(member) == 6 and button:Click("RightButton"))
    w.menu["Hide this marker"]()
    assert(not w:marker(member) and not button:Click("RightButton"))
end)

test("raid hides follow the player and Settings brings all markers back while /htp marks stays party only", function()
    local w = new({ tankHealerMarks = true })
    local first, second = compactRaidMember("raid2"), compactRaidMember("raid3")
    raidFrame(w, { raid2 = "TANK", raid3 = "HEALER" }, { first, second })
    assert(first.button:Click("RightButton"))
    w.menu["Hide this marker"]()
    assert(not w:marker(first) and w:marker(second) == 4)
    first.unit, second.unit = second.unit, first.unit
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(first) == 4 and not w:marker(second))
    assert(first.button:Click("RightButton") and not second.button:Click("RightButton"))
    w.menu["Hide all markers"]()
    w:event("GROUP_ROSTER_UPDATE")
    assert(not w:marker(first) and not w:marker(second))
    w.api.SlashCmdList.HTP("marks")
    expect(w.printed, marksPartyOnlyNotice)
    assert(not w:marker(first) and not w:marker(second))
    local restore = settings.findRow(w.option, restoreLabel).buttonClick
    setCombat(w, true)
    restore()
    setCombat(w, false)
    assert(not w:marker(first) and not w:marker(second))
    restore()
    assert(w:marker(first) == 4 and w:marker(second) == 6)
    assert(first.button:Click("RightButton"))
    w.menu["Hide this marker"]()
    assert(not w:marker(first) and w:marker(second) == 6)
    assert(not first.button:Click("RightButton") and second.button:Click("RightButton"))
    w.group = nil
    w:event("GROUP_LEFT", w.api.LE_PARTY_CATEGORY_HOME)
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    assert(w:marker(first) == 4 and w:marker(second) == 6)
end)

test("raid frame markers follow the location even in an open world raid group", function()
    local w = new({ tankHealerMarks = true, markRaids = false })
    local member = raidFrame(w, { raid2 = "TANK" })
    assert(not w:marker(member))
    w:set("markRaids", true)
    assert(w:marker(member) == 6)
    w:set("markOpenWorld", false)
    assert(w:marker(member) == 6)
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    assert(not w:marker(member))
    w:set("markOpenWorld", true)
    assert(w:marker(member) == 6)
end)

test("raid markers and click targets hide and return with the raid frames", function()
    local w = new({ tankHealerMarks = true })
    local member = raidFrame(w, { raid2 = "TANK" })
    local raid = w.api.CompactRaidFrameContainer
    assert(w:marker(member) == 6 and member.button.shown)
    raid.hidden = true
    raid:OnHide()
    assert(not w:marker(member) and not member.button.shown)
    raid.hidden = false
    raid:OnShow()
    assert(w:marker(member) == 6 and member.button.shown)
end)

test("raid markers draw above the frames and skip duplicates, empty slots and Edit Mode previews", function()
    local w = new({ tankHealerMarks = true })
    local member, flagged = compactRaidMember("raid2"), compactRaidMember("raid2")
    flagged.frameType = "flagged"
    local skipped = { compactRaidMember("player"), compactRaidMember("party1"), compactRaidMember() }
    raidFrame(w, { raid2 = "TANK", player = "HEALER", party1 = "TANK" },
        { skipped[3], member, flagged, unpack(skipped) })
    assert(w:marker(member) == 6 and member.picture.parent.strata == "MEDIUM" and not flagged.picture)
    assert(member.button:Click("RightButton") and not flagged.button)
    assert(w.markerTextures == 1)
    for index = 1, 3 do assert(not skipped[index].picture and not skipped[index].button, index) end
end)

test("combined raid groups show markers on the only visible Main Tank and Main Assist rows", function()
    local w = new({ tankHealerMarks = true })
    local tank, healer = compactRaidMember("raid2"), compactRaidMember("raid3")
    tank.frameType, healer.frameType = "flagged", "flagged"
    local frames = { tank, healer }
    raidFrame(w, { raid2 = "TANK", raid3 = "HEALER" }, frames)
    assert(w:marker(tank) == 6 and tank.button:Click("RightButton"))
    assert(w:marker(healer) == 4 and healer.button:Click("RightButton"))

    local ordinary = compactRaidMember("raid3")
    frames[3] = ordinary
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(ordinary) == 4 and ordinary.button:Click("RightButton"))
    assert(not w:marker(healer) and not healer.button:Click("RightButton"))
    ordinary.IsVisible = function() return false end
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(healer) == 4 and healer.button:Click("RightButton"))
    assert(not w:marker(ordinary) and not ordinary.button:Click("RightButton"))
end)

test("raid markers and click targets stay off frames that aren't raid member frames", function()
    local w = new({ tankHealerMarks = true })
    local member, other = compactRaidMember("raid2"), compactRaidMember("raid2")
    other.groupType = 2
    raidFrame(w, { raid2 = "TANK" }, { member, other })
    assert(w:marker(member) == 6 and member.button:Click("RightButton"))
    assert(not w:marker(other) and not other.button)

    local alone = new({ tankHealerMarks = true })
    raidFrame(alone, { raid2 = "TANK" }, { other })
    assert(alone.markerTextures == 0 and not other.button)
end)

test("raid icons skip an unreadable anchor without losing the next member", function()
    local w = new({ tankHealerMarks = true })
    local tank, healer = compactRaidMember("raid2"), compactRaidMember("raid3")
    local point = tank.roleIcon.GetPoint
    tank.roleIcon.GetPoint = function() end
    raidFrame(w, { raid2 = "TANK", raid3 = "HEALER" }, { tank, healer })
    assert(not w:marker(tank) and w:marker(healer) == 4)
    setCombat(w, true)
    tank.roleIcon.GetPoint = function() return secret, tank, secret, secret, secret end
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(not w:marker(tank) and w:marker(healer) == 4)
    tank.roleIcon.GetPoint = point
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(tank) == 6 and w:marker(healer) == 4)
end)

test("raid markers stop refreshing after disable or Hide All and resume with current roles", function()
    local w = new({ tankHealerMarks = true })
    local roles = { raid2 = "TANK" }
    local member = raidFrame(w, roles)
    local raid, icon, button = w.api.CompactRaidFrameContainer, member.picture, member.button
    local apply, hideIcon, hideButton = raid.ApplyToFrames, icon.Hide, button.Hide
    local walks, iconHides, buttonHides = 0, 0, 0
    raid.ApplyToFrames = function(...) walks = walks + 1 return apply(...) end
    icon.Hide = function(...) iconHides = iconHides + 1 return hideIcon(...) end
    button.Hide = function(...) buttonHides = buttonHides + 1 return hideButton(...) end
    local function refreshWhileOff()
        raid:RefreshSize()
        w:event("GROUP_ROSTER_UPDATE")
        w:event("PLAYER_ROLES_ASSIGNED")
        assert(not w:marker(member) and not button:Click("RightButton"))
    end

    setCombat(w, true)
    w:set("markRaids", false)
    assert(not icon.shown)
    refreshWhileOff()
    expect({ walks, iconHides, buttonHides }, 0, 1, 0)
    setCombat(w, false)
    assert(not button.shown)
    refreshWhileOff()
    expect({ walks, iconHides, buttonHides }, 0, 1, 1)

    w:set("markRaids", true)
    assert(w:marker(member) == 6 and button:Click("RightButton"))
    walks, iconHides, buttonHides = 0, 0, 0
    w.menu["Hide all markers"]()
    roles.raid2 = "HEALER"
    refreshWhileOff()
    expect({ walks, iconHides, buttonHides }, 0, 1, 1)
    settings.findRow(w.option, restoreLabel).buttonClick()
    assert(w:marker(member) == 4 and button:Click("RightButton"))
    roles.raid2 = "TANK"
    raid:RefreshSize()
    assert(w:marker(member) == 6)
    roles.raid2 = "HEALER"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(w:marker(member) == 4)
end)

local function expectPlaced(marker, corner, scale)
    expect(marker.anchor, "TOP", corner, (corner == "TOPRIGHT" and -11.5 or 11.5) * scale, -21 * scale)
    expect({ marker.width, marker.height }, 11 * scale, 11 * scale)
end

test("markers reused in combat follow a frame layout that changed while they were off", function()
    local turn = {
        inactive = function(_, frame, on)
            frame.hidden = not on
            if on then frame:OnShow() else frame:OnHide() end
        end,
        disabled = function(w, _, on) w:set("tankHealerMarks", on) end,
        role = function(_, _, on, setRole) setRole(on and "TANK" or "DAMAGER") end,
    }
    for _, group in ipairs({ "raid", "party" }) do
        for name, switch in pairs(turn) do
            for _, offInCombat in ipairs({ false, true }) do
                local w, member, frame, setRole = markedTank(group)
                local label = group .. " " .. name
                w.api.UIParent.GetEffectiveScale = function() return 1 end
                expectPlaced(member.picture, "TOPLEFT", 1)
                if offInCombat then setCombat(w, true) end
                switch(w, frame, false, setRole)
                assert(not w:marker(member), label)
                if offInCombat then setCombat(w, false) end
                member.right, member.scale = true, 1.5
                w:event("GROUP_ROSTER_UPDATE")
                setCombat(w, true)
                switch(w, frame, true, setRole)
                assert(w:marker(member) == 6, label)
                expectPlaced(member.picture, "TOPRIGHT", 1.5)
                setCombat(w, false)
                assert(w:marker(member) == 6 and member.button.shown, label)
                expectPlaced(member.picture, "TOPRIGHT", 1.5)
                expectPlaced(member.button, "TOPRIGHT", 1.5)
            end
        end
    end
end)

test("markers turned on and off in one fight follow a layout changed before the next fight", function()
    for _, group in ipairs({ "raid", "party" }) do
        local w, member, frame = markedTank(group)
        w.api.UIParent.GetEffectiveScale = function() return 1 end
        w:set("tankHealerMarks", false)
        assert(not w:marker(member) and not member.button.shown, group)
        setCombat(w, true)
        w:set("tankHealerMarks", true)
        assert(w:marker(member) == 6, group)
        w:set("tankHealerMarks", false)
        assert(not w:marker(member), group)
        setCombat(w, false)
        assert(not w:marker(member) and not member.button.shown, group)
        member.right, member.scale = true, 1.5
        refreshFrame(frame)
        setCombat(w, true)
        w:set("tankHealerMarks", true)
        assert(w:marker(member) == 6, group)
        expectPlaced(member.picture, "TOPRIGHT", 1.5)
        setCombat(w, false)
        assert(w:marker(member) == 6 and member.button.shown, group)
        expectPlaced(member.button, "TOPRIGHT", 1.5)
    end
end)

test("a marker with no room under the role icon appears once the frame grows, even in combat", function()
    for _, group in ipairs({ "party", "raid" }) do
        for _, combat in ipairs({ false, true }) do
            local w, member, frame = markedTank(group)
            local height = member.GetHeight
            for _, short in ipairs({ 21, 10 }) do
                member.GetHeight = function() return short end
                refreshFrame(frame)
                assert(not w:marker(member) and not member.button.shown, group)
            end
            if combat then setCombat(w, true) end
            member.GetHeight = height
            refreshFrame(frame)
            assert(w:marker(member) == 6, group)
            expectPlaced(member.picture, "TOPLEFT", 1)
            if combat then setCombat(w, false) end
            assert(member.button.shown, group)
            expectPlaced(member.button, "TOPLEFT", 1)
        end
    end
end)

test("a hidden raid marker follows the player to another slot", function()
    local w = new({ tankHealerMarks = true })
    local first, second = compactRaidMember("raid2"), compactRaidMember("raid3")
    raidFrame(w, { raid2 = "TANK", raid3 = "HEALER" }, { first, second })
    local guids = w.guids
    guids.raid2, guids.raid3 = "Player-1-00000002", "Player-1-00000003"
    first.button:Click("RightButton")
    w.menu["Hide this marker"]()
    assert(not w:marker(first) and w:marker(second) == 4)
    guids.raid2, guids.raid3 = guids.raid3, guids.raid2
    w:event("GROUP_ROSTER_UPDATE")
    assert(w:marker(first) == 6 and not w:marker(second))
end)

test("raid markers skip the frame walk for party-only settings and hidden raid frames", function()
    local w = new({ tankHealerMarks = true })
    local member = raidFrame(w, { raid2 = "TANK" })
    local raid, walks = w.api.CompactRaidFrameContainer, {}
    countCalls(walks, raid, "ApplyToFrames")
    for _, keep in ipairs({ true, false }) do
        w:set("keepMarkIcons", keep)
        assert(w.addon.profile.keepMarkIcons == keep and walks.ApplyToFrames == 0 and w:marker(member) == 6)
    end
    w:set("tankMarker", 8)
    assert(walks.ApplyToFrames == 1 and w:marker(member) == 8)
    raid.hidden = true
    raid:OnHide()
    raid:RefreshSize()
    assert(walks.ApplyToFrames == 1 and not w:marker(member) and not member.button.shown)
    raid.hidden = false
    raid:OnShow()
    assert(walks.ApplyToFrames == 2 and w:marker(member) == 8)
end)

test("turning raid markers back on in combat shows the hidden overlay immediately", function()
    local w = new({ tankHealerMarks = true })
    local member = raidFrame(w, { raid2 = "TANK" })
    assert(w:marker(member) == 6)
    w:set("markRaids", false)
    assert(not w:marker(member))
    setCombat(w, true)
    w:set("markRaids", true)
    assert(w:marker(member) == 6)
end)

test("a raid frame added during combat gets its healer icon on the existing overlay", function()
    local w = new({ tankHealerMarks = true })
    local frames = {}
    raidFrame(w, { raid2 = "HEALER" }, frames)
    local member = compactRaidMember("raid2")
    assert(not w:marker(member))
    setCombat(w, true)
    frames[1] = member
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(member) == 4)
    expectPlaced(member.picture, "TOPLEFT", 1)
    setCombat(w, false)
    assert(member.button:Click("RightButton") and w.menu["Hide this marker"])
    expectPlaced(member.button, "TOPLEFT", 1)
end)

test("a raid frame added during combat loses its marker with its role and gets a click target later", function()
    local w = new({ tankHealerMarks = true })
    local roles, frames = { raid2 = "HEALER" }, {}
    raidFrame(w, roles, frames)
    w.api.UIParent.GetEffectiveScale = function() return 1 end
    local member = compactRaidMember("raid2")
    setCombat(w, true)
    frames[1] = member
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(member) == 4)
    expectPlaced(member.picture, "TOPLEFT", 1)
    roles.raid2 = "DAMAGER"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(not w:marker(member))
    setCombat(w, false)
    assert(not w:marker(member) and not member.button)
    member.right, member.scale = true, 1.5
    setCombat(w, true)
    roles.raid2 = "TANK"
    w:event("PLAYER_ROLES_ASSIGNED")
    assert(w:marker(member) == 6)
    expectPlaced(member.picture, "TOPRIGHT", 1.5)
    setCombat(w, false)
    assert(w:marker(member) == 6 and member.button:Click("RightButton"))
    expectPlaced(member.button, "TOPRIGHT", 1.5)
end)

test("raid icons follow new occupants of the same frame during combat", function()
    local w = new({ tankHealerMarks = true })
    local member = raidFrame(w, { raid2 = "DAMAGER", raid3 = "TANK", raid4 = "HEALER" })
    setCombat(w, true)
    member.unit = "raid3"
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(member) == 6)
    member.unit = "raid4"
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(w:marker(member) == 4)
    member.unit = "raid2"
    w.api.CompactRaidFrameContainer:RefreshSize()
    assert(not w:marker(member))
end)

test("party marks and raid icons wait until combat ends before accessing compact frames", function()
    local w = new({ tankHealerMarks = true })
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

test("the 1.3.0 reader shows a break in the 1.2.2 packet format without a countdown", function()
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
    local w = new({ announceInterrupted = false, announceOutOfMana = false, holdSound = false })
    w:buffs(w:drink())
    w:nextFrame()
    local id = assert(w.markers[1]:match("^PARTY D3:(%x+):0$"))
    setCombat(w, true)
    expect(w.warnings, ownBanner, miraInterrupted)
    expect(w.sounds, 8959)
    assert(w.markers[2] == "PARTY I1:" .. id)
    w:event("UI_ERROR_MESSAGE", w.api.LE_GAME_ERR_OUT_OF_MANA)
    expect(w.chat, "PARTY " .. hold)
    expect(w.warnings, ownBanner, miraInterrupted, "Mira is out of mana.")
    expect(w.sounds, 8959, 8959)
    assert(#w.markers == 3 and w.markers[3]:match("^PARTY M1:%x+$"))

    local peer = new({ groupHold = false, interruptedSound = false, manaSound = false })
    setCombat(peer, true)
    for _, packet in ipairs(w.markers) do peer:receive(packet:match("^PARTY (.+)$"), "Lin") end
    expect(peer.warnings, "Lin's break was interrupted, back in the fight.", "Lin is out of mana.")
    expect(peer.sounds)
end)

test("combat banners can share an interruption without sharing the start", function()
    local w = new({ breaksEnabled = false, shareHold = false, ownHold = false, ownInterrupted = false })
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

test("locked default chat messages, prefix, and break banner text stay exact", function()
    local w = new()
    local strings = w.addon.strings
    local L = strings.enUS
    assert(strings.holdPrefix == "Hold the pull, ")
    assert(L.defaultHold == "Hold the pull, eating/drinking.")
    assert(L.finishMessage == "Done eating/drinking, ready.")
    assert(L.interruptedMessage == "Break interrupted, back in the fight.")
    assert(L.warning == "Hold the pull, %s is eating/drinking.")
    assert(strings.chatHold() == "Hold the pull, eating/drinking.")
    assert(strings.warningMessage("Mira", "Hold") == "Hold the pull, Mira is eating/drinking.")
end)

test("a drawn Preview Banner button works again after its row is recycled", function()
    local w = new()
    local preview, restore = settings.findRow(w.option, "Preview Banner"), settings.findRow(w.option, restoreLabel)
    local row = settings.createButtonRow(w.api, preview)
    for index = 1, 2 do
        preview:InitFrame(row)
        assert(row.Button.text == "Preview Banner" and row.Button.LEFT[1] == row)
        row.Button:Click()
        assert(#w.warnings == index and w.warnings[index] == ownBanner)
        preview:Resetter(row)
        assert(not row.Button.OnClick)
        restore:InitFrame(row)
        row.Button:Click()
        assert(#w.warnings == index, "a recycled row still previews the banner")
        restore:Resetter(row)
    end
end)

local privateLines = { Hold = "Hold the pull, Lin is eating/drinking.", Done = "Lin is done eating/drinking, ready.",
    Interrupted = "Lin's break was interrupted, back in the fight.", Mana = "Lin is out of mana." }
local bannerSounds = { Hold = "holdSound", Done = "doneSound", Interrupted = "interruptedSound", Mana = "manaSound" }

-- Shows one banner of a kind and returns the sounds it played.
local function soundsFrom(w, show)
    local before = #w.sounds
    show()
    for index = before + 1, #w.sounds do assert(w.sounds[index] == 8959) end
    return #w.sounds - before
end

for _, delivery in ipairs({ "personal", "group", "private chat" }) do
    test("muting one banner sound silences only that kind for " .. delivery .. " banners", function()
        for _, muted in ipairs({ false, "Hold", "Done", "Interrupted", "Mana" }) do
            for kind in pairs(bannerSounds) do
                local w = manaWorld(muted and { [bannerSounds[muted]] = false } or nil)
                local show
                if delivery == "personal" then
                    if kind == "Done" or kind == "Interrupted" then
                        w:buffs(w:drink())
                        w:nextFrame()
                    end
                    function show()
                        if kind == "Hold" then w:buffs(w:drink())
                        elseif kind == "Done" then w:buffs()
                        elseif kind == "Interrupted" then setCombat(w, true)
                        else w:manaError(insufficientMana) end
                    end
                else
                    if delivery == "private chat" then
                        for number = 1, 4 do w:receive("M1:b" .. number, "Paz Other") end
                    end
                    local payload = ({ Hold = "D3:a1", Done = "F2:a1", Interrupted = "I2:a1", Mana = "M1:a1" })[kind]
                    function show() w:receive(payload, "Lin") end
                end
                local shown, printed = #w.warnings, #w.printed
                local played = soundsFrom(w, show)
                local fallback = delivery == "private chat"
                assert(#w.warnings == shown + (fallback and 0 or 1) and #w.printed == printed + (fallback and 1 or 0))
                if fallback then
                    assert(w.printed[#w.printed] == "|cffFFD100HoldThePull:|r |cffFF9C85" .. privateLines[kind] .. "|r")
                end
                assert(played == (kind == muted and 0 or 1), kind .. " with " .. tostring(muted) .. " muted")
            end
        end
    end)
end

test("banners use their own color when the raid warning color is missing or hidden", function()
    local fallback = { 1, 72 / 255, 9 / 255 }
    -- A hidden value still reports its real type.
    local hiddenNumber, hiddenInfo = 0.123, { r = 0.5, g = 0.5, b = 0.5 }
    for _, info in ipairs({ hiddenInfo, false, {}, { r = hiddenNumber, g = 0.5, b = 0.5 },
        { r = 0.5, g = hiddenNumber, b = 0.5 }, { r = 0.5, g = 0.5, b = hiddenNumber }, { r = 0.5, g = 0.5 } }) do
        local w = new(nil, function(world)
            world.api.issecretvalue = function(value)
                return value == secret or value == hiddenNumber or value == hiddenInfo
            end
            world.api.ChatTypeInfo = { RAID_WARNING = info }
        end)
        w.api.SlashCmdList.HTP("test")
        expect(w.banners[1].color, unpack(fallback))
    end
    local w = new(nil, function(world)
        world.api.ChatTypeInfo = { RAID_WARNING = { r = 0.25, g = 0.5, b = 0.75 } }
    end)
    w:receive("D3:a1", "Lin")
    expect(w.banners[1].color, 0.25, 0.5, 0.75)
end)

test("a missing or throwing ChatTypeInfo falls back to private chat and releases its banner slot", function()
    local fallbackLine = "|cffFFD100HoldThePull:|r |cffFF9C85Hold the pull, Lin is eating/drinking.|r"
    local throwing = setmetatable({}, { __index = function() error("color unavailable", 0) end })
    for _, broken in ipairs({ false, throwing }) do
        local w = new(nil, function(world)
            world.api.ChatTypeInfo = broken or nil
        end)
        w:receive("D3:a1", "Lin")
        expect(w.warnings)
        expect(w.printed, fallbackLine)
        expect(w.sounds, 8959)
        assert(not w.bannerFrame.OnUpdate)

        w.api.ChatTypeInfo = {}
        for number = 1, 4 do w:receive("M1:b" .. number, "Lin") end
        assert(#client.visibleBanners(w) == 4 and #w.printed == 1)
    end
end)

test("a banner says Player when your name is missing or hidden", function()
    for _, name in ipairs({ false, secret }) do
        local w = new(nil, function(world) world.roster.player = name and { name } or nil end)
        w.api.SlashCmdList.HTP("test")
        expect(w.warnings, "Hold the pull, Player is eating/drinking.")
    end
end)

test("the banner area is a click-through frame fixed to the screen with four stacked lines", function()
    local w = new()
    local frame, ui = w.bannerFrame, w.api.UIParent
    assert(frame.parent == ui and frame.strata == "HIGH" and frame.mouse == false)
    assert(frame.width == 800 and frame.height == 100)
    local function anchored(region, relative, side, offset)
        local point, target, corner, x, y = unpack(region.point)
        return point == "TOP" and target == relative and corner == side and x == 0 and y == offset
    end
    assert(anchored(frame, ui, "TOP", -182))
    assert(#frame.lines == 4)
    for index, line in ipairs(frame.lines) do
        assert(line.font == "GameFontNormalHuge" and line.width == 800 and line.justify == "CENTER")
        local above = frame.lines[index - 1]
        assert(anchored(line, above or frame, above and "BOTTOM" or "TOP", 0))
    end
end)

test("a banner fades in, holds, fades out and then stops the frame updates", function()
    local w = new()
    local frame = w.bannerFrame
    assert(not frame.OnUpdate)
    w:receive("D3:a1", "Lin")
    local first, second = frame.lines[1], frame.lines[2]
    local function expectAlpha(line, alpha)
        assert(math.abs(line.alpha - alpha) < 0.001, ("alpha %s at %s"):format(line.alpha, w.now))
    end
    expectAlpha(first, 0)
    w:advance(0.1)
    expectAlpha(first, 0.5)
    w:advance(0.1)
    expectAlpha(first, 1)
    w:advance(1)
    w:receive("D3:a1", "Paz Other")
    w:advance(1)
    expectAlpha(first, 1)
    expectAlpha(second, 1)
    w:advance(1.5)
    expectAlpha(first, 0.5)
    expectAlpha(second, 0.9)
    w:advance(1.51)
    assert(w.banners[1].hidden and not w.banners[2].hidden and frame.OnUpdate)
    w:advance(1.2)
    assert(w.banners[2].hidden and not frame.OnUpdate)
    w:receive("F1:a1", "Lin")
    assert(frame.OnUpdate and frame.lines[1].text == linDone)
end)

test("banners that ended while the interface was hidden don't fill the next one's slot", function()
    local w = new()
    for number = 1, 4 do w:receive("M1:b" .. number, "Paz Other") end
    function w.drawFrame() end -- A hidden frame gets no OnUpdate.
    w:advance(6)
    w:receive("D3:a1", "Lin")
    expect(client.visibleBanners(w), "Hold the pull, Lin is eating/drinking.")
    expect(w.printed)
end)

test("the preview replaces itself, leaves real banners alone and hides when combat starts", function()
    for _, case in ipairs({ {}, { enabled = false }, { solo = true }, { bannersEnabled = false } }) do
        local w = new({ enabled = case.enabled, bannersEnabled = case.bannersEnabled }, function(world)
            if case.solo then world.group = nil end
        end)
        local slash = w.api.SlashCmdList.HTP
        for _ = 1, 6 do slash("test") end
        expect(client.visibleBanners(w), ownBanner)
        assert(#w.sounds == 6)
        expect(w.printed)
        setCombat(w, true)
        expect(client.visibleBanners(w))
        assert(not w.bannerFrame.OnUpdate)
    end

    local w = new()
    local slash = w.api.SlashCmdList.HTP
    w:receive("D3:a1", "Lin")
    slash("test")
    slash("test")
    setCombat(w, true)
    expect(client.visibleBanners(w), "Hold the pull, Lin is eating/drinking.")
    setCombat(w, false)
    slash("test")
    w:advance(6)
    w:receive("D3:a1", "Paz Other")
    w:receive("M1:b1", "Paz Other")
    setCombat(w, true)
    expect(client.visibleBanners(w), "Hold the pull, Paz Other is eating/drinking.", "Paz Other is out of mana.")
end)

test("a replacement Hold and your own finish take over the old Hold's slot on a full screen", function()
    local w = new()
    w:receive("D3:a1", "Lin")
    for number = 1, 3 do w:receive("M1:b" .. number, "Paz Other") end
    w:receive("D3:dd3000abcdef00000002:0", "Lin")
    expect(w.printed)
    assert(w.banners[1].hidden and w.banners[5].line == w.banners[1].line)

    w = new()
    w:event("GROUP_JOINED", 1, "Party-A")
    w:receive("D3:dd1000abcdef00000001:0", "Lin")
    for number = 1, 3 do w:receive("M1:b" .. number, "Paz Other") end
    w.group = "RAID"
    w:event("GROUP_ROSTER_UPDATE")
    w:receive("D3:dd3000abcdef00000002:0", "Lin")
    expect(w.printed)
    assert(w.banners[1].hidden and w.banners[5].line == w.banners[1].line)

    for _, case in ipairs({ {}, { locked = true }, { combat = true }, { locked = true, combat = true } }) do
        w = new()
        w.locked = case.locked
        w:buffs(w:drink())
        w:nextFrame()
        for number = 1, 3 do w:receive("M1:b" .. number, "Paz Other") end
        if case.combat then setCombat(w, true) else w:buffs() end
        assert(w.banners[1].hidden and #w.banners == 5, "the finish went to private chat")
        assert(w.banners[5].text == (case.combat and miraInterrupted or miraDone))
    end
end)

test("login spellbook retry still runs if refreshSpells throws while preserving budget and combat deferral",
function()
    local items = { { spellID = 2050, name = "Lesser Heal" } }
    new(nil, function(world)
        client.setSpellBook(world, items)
    end, function(world, loaded)
        client.recordErrors(world)
        loaded()
        local working = world.api.Settings.NotifyUpdate
        world.api.Settings.NotifyUpdate = failing
        world:event("PLAYER_LOGIN")
        expect(world.errors, "simulated failure")
        world.api.Settings.NotifyUpdate = working
        items[1].cost = 30
        world:advance(2)
        assert(world.addon.spellBook.id("Lesser Heal") == 2050)
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)

    -- Repeated failures keep the pending-timer guard, respect the 3-retry budget, and defer refresh in combat.
    local empty = { { spellID = 2050, name = "Lesser Heal" } }
    new(nil, function(world)
        client.setSpellBook(world, empty)
    end, function(world, loaded)
        client.recordErrors(world)
        loaded()
        local scheduled = 0
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, callback)
            if delay == 2 then scheduled = scheduled + 1 end
            return after(delay, callback)
        end
        local working, notifies = world.api.Settings.NotifyUpdate, 0
        world.api.Settings.NotifyUpdate = function(variable)
            notifies = notifies + 1
            failing(variable)
        end
        world:event("PLAYER_LOGIN")
        expect(world.errors, "simulated failure")
        assert(scheduled == 1)
        -- Pending timer guard stops a second concurrent retry from being scheduled.
        assert(not pcall(world.event, world, "SPELLS_CHANGED"))
        assert(scheduled == 1)

        -- Combat defers refreshSpells while still consuming retry #2.
        world.combat = true
        local beforeCombat = notifies
        world:advance(2)
        assert(scheduled == 2 and notifies == beforeCombat)

        -- Third and final retry schedules; once exhausted, no 4th retry is scheduled.
        world.combat = false
        world.api.Settings.NotifyUpdate = working
        world:advance(2)
        assert(scheduled == 3)
        world:advance(6)
        assert(scheduled == 3)

        -- Enter the world before checking combat deferral on PLAYER_REGEN_ENABLED.
        world:event("PLAYER_ENTERING_WORLD", true, false)
        local notified, refreshes = {}, 0
        world.api.Settings.NotifyUpdate = function(variable)
            notifies = notifies + 1
            notified[#notified + 1] = variable
            return working(variable)
        end
        local refreshSpells = world.addon.settings.refreshSpells
        world.addon.settings.refreshSpells = function(...)
            refreshes = refreshes + 1
            return refreshSpells(...)
        end

        -- Combat deferral still refreshes once costs arrive and combat ends.
        empty[1].cost = 30
        world.combat = true
        local beforeLeave = notifies
        world:event("SPELLS_CHANGED")
        assert(world.addon.spellBook.id("Lesser Heal") == 2050 and refreshes == 0 and notifies == beforeLeave)
        world.combat = false
        world:event("PLAYER_REGEN_ENABLED")
        assert(world.addon.spellBook.id("Lesser Heal") == 2050 and refreshes == 1 and notifies == beforeLeave + 1)
        expect(notified, "HoldThePullWatchedSpell")
    end)
end)

test("lowMana breaks equal-distance ties deterministically by lower cost then lower spell ID", function()
    local decoys = {
        { spellID = 7001, name = "Decoy Low", cost = 50 },
        { spellID = 7002, name = "Decoy High", cost = 500 },
        { spellID = 7003, name = "Decoy Far", cost = 150 },
    }
    local function checkTie(spells, usableFn, expected)
        local orders = {
            spells,
            { spells[2], spells[1] },
            { decoys[1], spells[2], decoys[2], spells[1], decoys[3] },
            { decoys[3], spells[1], decoys[1], spells[2], decoys[2] },
        }
        for _, list in ipairs(orders) do
            local w = new(nil, function(world)
                world.manaMax = 1000
                client.setSpellBook(world, list)
                world.api.C_Spell.IsSpellUsable = usableFn
            end)
            assert(w.addon.spellBook.lowMana() == expected)
        end
    end

    -- Equal distance (50 from 300): lower cost (250) beats higher cost (350) even when its ID is larger.
    local costTie = {
        { spellID = 9001, name = "Cheap", cost = 250 },
        { spellID = 100, name = "Expensive", cost = 350 },
    }
    checkTie(costTie, function(id) return id ~= 9001, id == 9001 end, true)
    checkTie(costTie, function(id) return id == 9001, id ~= 9001 end, false)

    -- Equal distance and equal cost (300): lower numeric spell ID (105) beats higher ID (905).
    local idTie = {
        { spellID = 105, name = "First", cost = 300 },
        { spellID = 905, name = "Second", cost = 300 },
    }
    checkTie(idTie, function(id) return id ~= 105, id == 105 end, true)
    checkTie(idTie, function(id) return id == 105, id ~= 105 end, false)

    -- An ineligible, secret, or throwing better candidate does not clobber winning cost or ID.
    for _, failure in ipairs({ "throws", "secret usable", "secret insufficient", "unusable" }) do
        local list = {
            { spellID = 105, name = "Broken", cost = 250 },
            { spellID = 500, name = "Mid", cost = 350 },
            { spellID = 905, name = "High", cost = 350 },
        }
        local w = new(nil, function(world)
            world.manaMax = 1000
            client.setSpellBook(world, list)
            world.api.C_Spell.IsSpellUsable = function(id)
                if id == 105 then
                    if failure == "throws" then error("usable failed", 0) end
                    if failure == "secret usable" then return secret, false end
                    if failure == "secret insufficient" then return false, secret end
                    return false, false
                end
                if id == 500 then return false, true end
                return true, false
            end
        end)
        assert(w.addon.spellBook.lowMana() == true, failure)
    end
end)

test("reload startup schedules one bounded confirmation timer for a conflicting laterRoute without looping on nil",
function()
    local before = new()
    before:buffs(before:drink(1, 30))
    before:nextFrame()
    before:event("PLAYER_LOGOUT")
    local savedDB = client.copySave(before.api.HoldThePullDB)
    assert(savedDB.resumeBreak and savedDB.resumeBreak.route == "PARTY")

    -- Conflicting non-nil laterRoute schedules one confirmation timer and completes on the next frame.
    local scheduled = 0
    new(client.copySave(savedDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, fn)
            scheduled = scheduled + 1
            return after(delay, fn)
        end
        world.group = nil
        world:nextFrame()
        assert(scheduled == 1)
        assert(world.api.HoldThePullDB.resumeBreak ~= nil)
        world:nextFrame()
        assert(scheduled == 1)
        assert(world.api.HoldThePullDB.resumeBreak == nil)
    end)

    -- Deduplicated: an event recheck while retry is already pending does not schedule a duplicate timer.
    local dedupScheduled = 0
    new(client.copySave(savedDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, fn)
            dedupScheduled = dedupScheduled + 1
            return after(delay, fn)
        end
        world.group = nil
        world:event("PLAYER_REGEN_ENABLED")
        assert(dedupScheduled == 0)
        assert(world.api.HoldThePullDB.resumeBreak ~= nil)
        world:nextFrame()
        assert(dedupScheduled == 0)
        assert(world.api.HoldThePullDB.resumeBreak == nil)
    end)

    -- Bounded: nil route on recheck schedules zero follow-up timers and does not loop.
    local nilScheduled = 0
    new(client.copySave(savedDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, fn)
            nilScheduled = nilScheduled + 1
            return after(delay, fn)
        end
        local inGroup = world.api.IsInGroup
        world.api.IsInGroup = function() return secret end
        world:advance(5)
        assert(nilScheduled == 0)
        assert(world.api.HoldThePullDB.resumeBreak ~= nil)
        world.api.IsInGroup = inGroup
        world:event("GROUP_ROSTER_UPDATE")
        assert(world.api.HoldThePullDB.resumeBreak == nil)
    end)
end)

test("reload startup bounds alternating conflicting routes to at most one confirmation timer", function()
    local before = new(nil, function(world) world.group = "RAID" end)
    before:buffs(before:drink(1, 30))
    before:nextFrame()
    before:event("PLAYER_LOGOUT")
    local savedDB = client.copySave(before.api.HoldThePullDB)
    assert(savedDB.resumeBreak and savedDB.resumeBreak.route == "RAID")

    -- Alternating PARTY <-> INSTANCE_CHAT on timer rechecks schedules at most one confirmation timer.
    local scheduled = 0
    new(client.copySave(savedDB), function(world) world.group = "RAID" end, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, fn)
            scheduled = scheduled + 1
            return after(delay, fn)
        end
        world.group = "PARTY"
        world:nextFrame()
        assert(scheduled == 1)
        assert(world.api.HoldThePullDB.resumeBreak ~= nil)
        world.group = "INSTANCE_CHAT"
        world:nextFrame()
        assert(scheduled == 1)
        assert(world.api.HoldThePullDB.resumeBreak == nil)
        world.group = "PARTY"
        world:nextFrame()
        assert(scheduled == 1)
    end)

    -- Conflicting initial worldRoute with alternating PARTY <-> INSTANCE_CHAT schedules at most one timer.
    local initialConflictScheduled = 0
    new(client.copySave(savedDB), function(world) world.group = "PARTY" end, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, fn)
            initialConflictScheduled = initialConflictScheduled + 1
            return after(delay, fn)
        end
        world.group = "INSTANCE_CHAT"
        world:nextFrame()
        assert(initialConflictScheduled == 1)
        assert(world.api.HoldThePullDB.resumeBreak ~= nil)
        world.group = "PARTY"
        world:nextFrame()
        assert(initialConflictScheduled == 1)
        assert(world.api.HoldThePullDB.resumeBreak == nil)
    end)

    -- Event recheck with a conflicting route while retry is pending completes on that timer even if route flips.
    local dedupScheduled = 0
    new(client.copySave(savedDB), function(world) world.group = "RAID" end, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        local after = world.api.C_Timer.After
        world.api.C_Timer.After = function(delay, fn)
            dedupScheduled = dedupScheduled + 1
            return after(delay, fn)
        end
        world.group = "PARTY"
        world:event("PLAYER_REGEN_ENABLED")
        assert(dedupScheduled == 0)
        assert(world.api.HoldThePullDB.resumeBreak ~= nil)
        world.group = "INSTANCE_CHAT"
        world:nextFrame()
        assert(dedupScheduled == 0)
        assert(world.api.HoldThePullDB.resumeBreak == nil)
    end)
end)

test("GROUP_LEFT matches LE_PARTY_CATEGORY_HOME explicitly and clears zombie pendingMana on instance leave",
function()
    -- Non-HOME non-INSTANCE category does not cancel HOME pendingMana; explicit HOME category does.
    local w = manaWorld({ announceOutOfMana = true, ownMana = false, shareMana = false })
    w.locked = true
    w:manaError(insufficientMana)
    w:event("GROUP_LEFT", 99, "Other")
    expect(w.printed)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "PARTY " .. outOfMana)

    local homeLeft = manaWorld({ announceOutOfMana = true, ownMana = false, shareMana = false })
    homeLeft.locked = true
    homeLeft:manaError(insufficientMana)
    homeLeft:event("GROUP_LEFT", 1, "Home-A")
    expect(homeLeft.printed, blockedManaNotice)
    homeLeft.locked = false
    homeLeft:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(homeLeft.chat)

    -- Instance leave with pendingMana.text == false clears pendingMana completely so manaPress is not blocked.
    local inInstance = true
    local zombie = manaWorld({ announceOutOfMana = false, ownMana = false, shareMana = true,
        watchedSpell = "Lesser Heal" })
    zombie.zone = "party"
    zombie.homeNames = { "Lin", "Paz Other" }
    local inGroup = zombie.api.IsInGroup
    zombie.api.IsInGroup = function(category)
        if category == 2 then return inInstance end
        return inGroup(category)
    end
    zombie.locked = true
    zombie:manaError(insufficientMana)
    inInstance, zombie.zone = false, "none"
    zombie:event("GROUP_LEFT", 2, "Inst-1")
    expect(zombie.printed, blockedManaNotice)
    zombie.locked = false
    zombie:manaError(insufficientMana)
    assert(#zombie.markers == 1 and zombie.markers[1]:match("^PARTY M1:"))

    -- Instance leave with pendingMana.text == true keeps home chat pending without printing early.
    local keepText = manaWorld({ announceOutOfMana = true, ownMana = false, shareMana = true,
        watchedSpell = "Lesser Heal" })
    local keepInstance = true
    keepText.zone = "party"
    keepText.homeNames = { "Lin", "Paz Other" }
    local keepInGroup = keepText.api.IsInGroup
    keepText.api.IsInGroup = function(category)
        if category == 2 then return keepInstance end
        return keepInGroup(category)
    end
    keepText.locked = true
    keepText:manaError(insufficientMana)
    keepInstance, keepText.zone = false, "none"
    keepText:event("GROUP_LEFT", 2, "Inst-1")
    expect(keepText.printed)
    keepText.locked = false
    keepText:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(keepText.chat, "PARTY " .. outOfMana)
    expect(keepText.markers)
    expect(keepText.printed)
end)

test("logout during reload startup preserves blockedMana without printing and reports it once startup finishes",
function()
    local w = manaWorld({ announceOutOfMana = true, ownMana = false, shareMana = false })
    w.locked = true
    w:manaError(insufficientMana)
    w:event("PLAYER_LOGOUT")
    expect(w.printed)
    assert(w.api.HoldThePullDB.blockedMana == true)

    local midReload = new(client.copySave(w.api.HoldThePullDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        world:event("PLAYER_LOGOUT")
    end)
    expect(midReload.printed)
    assert(midReload.api.HoldThePullDB.blockedMana == true)

    local settled = manaWorld(client.copySave(midReload.api.HoldThePullDB), nil, nil, true)
    expect(settled.printed, blockedManaNotice)
    assert(settled.api.HoldThePullDB.blockedMana == nil)
    expect(reload(settled).printed)

    local loginLogout = new(client.copySave(w.api.HoldThePullDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
        world:event("PLAYER_LOGOUT")
    end)
    expect(loginLogout.printed)
    assert(loginLogout.api.HoldThePullDB.blockedMana == nil)
end)

test("logout during reload startup preserves blockedHold without printing and reports it once startup finishes",
function()
    local blockedHoldNotice = noticePrefix .. "Your Hold the pull alert was blocked and didn't go out.|r"
    local w = new({ meals = false })
    client.lockDuringSend(w)
    w:buffs(w:drink())
    expect(w.chat)
    expect(w.markers)
    w:event("PLAYER_LOGOUT")
    expect(w.printed)
    assert(w.api.HoldThePullDB.resumeBreak and w.api.HoldThePullDB.resumeBreak.blockedHold == true)

    local midReload = client.fromSave(client.copySave(w.api.HoldThePullDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        world:event("PLAYER_LOGOUT")
    end, client.copySave(w.api.HoldThePullCharDB))
    expect(midReload.printed)
    assert(midReload.api.HoldThePullDB.resumeBreak and midReload.api.HoldThePullDB.resumeBreak.blockedHold == true)

    local settled = client.fromSave(client.copySave(midReload.api.HoldThePullDB), function(world)
        world.reloading = true
    end, nil, client.copySave(midReload.api.HoldThePullCharDB))
    expect(settled.printed, blockedHoldNotice)
    assert(not (settled.api.HoldThePullDB.resumeBreak and settled.api.HoldThePullDB.resumeBreak.blockedHold))
    expect(reload(settled).printed)

    local loginLogout = client.fromSave(client.copySave(w.api.HoldThePullDB), nil, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
        world:event("PLAYER_LOGOUT")
    end, client.copySave(w.api.HoldThePullCharDB))
    expect(loginLogout.printed)
    assert(loginLogout.api.HoldThePullDB.resumeBreak == nil)
end)

test("external hide writes on the LibDBIcon proxy cannot shadow the saved minimap preference", function()
    local w = new({ minimap = { hide = true } })
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    assert(not button:IsShown() and button.db.hide == true)

    button.db.hide = true
    w:set("minimap", true)
    assert(button:IsShown() and button.db.hide == false and w.api.HoldThePullDB.minimap.hide == false)
    icons:Refresh("HoldThePull")
    assert(button:IsShown() and button.db.hide == false)

    button.db.hide = true
    icons:Refresh("HoldThePull")
    assert(button:IsShown() and w.api.HoldThePullDB.minimap.hide == false)

    w:set("minimap", false)
    button.db.hide = false
    icons:Refresh("HoldThePull")
    assert(not button:IsShown() and button.db.hide == true and w.api.HoldThePullDB.minimap.hide == true)
end)

test("custom minimap drags without isMouseDown still complete cleanly on drag stop or mouse up", function()
    for _, mode in ipairs({ "stop", "clearUpdate", "lock" }) do
        for _, fight in ipairs({ false, true }) do
            local stops, moves = 0, 0
            local w = startWithIcons(function(icons)
                whenCreated(icons, function(button)
                    button:SetScript("OnDragStart", function(frame)
                        frame:LockHighlight()
                        frame:SetScript("OnUpdate", function() moves = moves + 1 end)
                    end)
                    button:SetScript("OnDragStop", function(frame)
                        stops = stops + 1
                        frame:SetScript("OnUpdate", nil)
                    end)
                end)
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button = icons:GetMinimapButton("HoldThePull")
            button:GetScript("OnDragStart")(button)
            assert(button.isMouseDown == false and button.highlightLocked and button:GetScript("OnUpdate"))
            button:GetScript("OnUpdate")(button)
            assert(moves == 1)

            if mode == "clearUpdate" then button:SetScript("OnUpdate", nil) end
            if mode == "lock" then icons:Lock("HoldThePull") end
            if fight then setCombat(w, true) end
            if mode == "stop" then
                button:GetScript("OnDragStop")(button)
                button:GetScript("OnDragStop")(button)
            else
                button:GetScript("OnMouseUp")(button)
                assert(not button.highlightLocked and not button:GetScript("OnUpdate"), mode)
                if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button) end
            end
            assert(not button.highlightLocked and not button:GetScript("OnUpdate"), mode)
            if fight then
                assert(stops == 0, mode)
                setCombat(w, false)
            end
            assert(stops == 1 and not button.highlightLocked and not button:GetScript("OnUpdate"), mode)
        end
    end
end)

test("a throwing OnDragStart wrapper after startDrag does not strand movement or highlight on mouse up", function()
    for _, case in ipairs({ "inner", "innerLock", "outer", "outerLock", "custom" }) do
        for _, fight in ipairs({ false, true }) do
            local w = startWithIcons(function(icons)
                if case == "outer" or case == "outerLock" then return end
                whenCreated(icons, function(button)
                    local original = button:GetScript("OnDragStart")
                    button:SetScript("OnDragStart", function(frame, ...)
                        if case == "custom" then
                            frame:LockHighlight()
                            frame:SetScript("OnUpdate", function() end)
                        else
                            original(frame, ...)
                        end
                        error("drag start failed", 0)
                    end)
                end)
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button = icons:GetMinimapButton("HoldThePull")
            if case == "outer" or case == "outerLock" then
                local ours = button:GetScript("OnDragStart")
                button:SetScript("OnDragStart", function(frame, ...)
                    ours(frame, ...)
                    error("outer drag start failed", 0)
                end)
            end
            if case ~= "custom" then button:GetScript("OnMouseDown")(button) end
            assert(not pcall(button:GetScript("OnDragStart"), button), case)
            assert(button.highlightLocked and button:GetScript("OnUpdate"), case)
            if case == "innerLock" or case == "outerLock" then icons:Lock("HoldThePull") end
            if fight then setCombat(w, true) end
            button:GetScript("OnMouseUp")(button, "LeftButton")
            assert(not button.highlightLocked and not button:GetScript("OnUpdate"), case)
            if fight then setCombat(w, false) end
            assert(not button.isMouseDown and not button.highlightLocked and not button:GetScript("OnUpdate"), case)
        end
    end

    -- A custom start locking highlight and throwing before OnUpdate still cleans up when isMouseDown is false.
    for _, placement in ipairs({ "inner", "outer" }) do
        for _, releaseMode in ipairs({ "mouseUp", "dragStop", "lock" }) do
            for _, fight in ipairs({ false, true }) do
                local stops = 0
                local w = startWithIcons(function(icons)
                    whenCreated(icons, function(button)
                        if placement == "inner" then
                            button:SetScript("OnDragStart", function(frame)
                                frame:LockHighlight()
                                error("aborted before movement", 0)
                            end)
                        end
                        button:SetScript("OnDragStop", function() stops = stops + 1 end)
                    end)
                end)
                local icons = w.api.LibStub("LibDBIcon-1.0")
                local button = icons:GetMinimapButton("HoldThePull")
                if placement == "outer" then
                    button:SetScript("OnDragStart", function(frame)
                        frame:LockHighlight()
                        error("outer aborted before movement", 0)
                    end)
                end
                assert(not pcall(button:GetScript("OnDragStart"), button), placement .. ":" .. releaseMode)
                assert(button.isMouseDown == false and button.highlightLocked and not button:GetScript("OnUpdate"))
                if releaseMode == "lock" then icons:Lock("HoldThePull") end
                if fight then setCombat(w, true) end
                if releaseMode == "dragStop" then
                    button:GetScript("OnDragStop")(button)
                else
                    button:GetScript("OnMouseUp")(button, "LeftButton")
                    assert(not button.highlightLocked, placement .. ":" .. releaseMode)
                    if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button) end
                end
                assert(not button.highlightLocked and not button:GetScript("OnUpdate"), placement .. ":" .. releaseMode)
                if fight then
                    assert(stops == 0)
                    setCombat(w, false)
                end
                assert(stops == 1 and not button.highlightLocked, placement .. ":" .. releaseMode)
            end
        end
    end

    -- A healthy drag (including an outer wrapper) lets OnDragStop handle release even if OnMouseUp fires first.
    for _, outer in ipairs({ false, true }) do
        local stopArgs = {}
        local w = startWithIcons(function(icons)
            whenCreated(icons, function(button)
                local stop = button:GetScript("OnDragStop")
                button:SetScript("OnDragStop", function(frame, arg)
                    stopArgs[#stopArgs + 1] = tostring(arg)
                    stop(frame, arg)
                end)
            end)
        end)
        local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
        if outer then
            local ours = button:GetScript("OnDragStart")
            button:SetScript("OnDragStart", function(frame, ...) ours(frame, ...) end)
        end
        button:GetScript("OnMouseDown")(button, "LeftButton")
        button:GetScript("OnDragStart")(button, "LeftButton")
        button:GetScript("OnMouseUp")(button, "LeftButton")
        assert(#stopArgs == 0 and button:GetScript("OnUpdate") and button.highlightLocked)
        button:GetScript("OnDragStop")(button, "done")
        expect(stopArgs, "done")
        assert(not button:GetScript("OnUpdate") and not button.highlightLocked and not button.isMouseDown)
    end
end)

test("foreign OnLeave and drag wrappers installed before ADDON_LOADED survive a LibDBIcon upgrade", function()
    for _, upgradeInCombat in ipairs({ false, true }) do
        for depth = 1, 2 do
            local w = new()
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button = icons:GetMinimapButton("HoldThePull")
            local tipShow = function(tip) tip:AddLine("Sibling") end
            icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
            local sibling = icons:GetMinimapButton("Sibling")
            local left, starts, stops = {}, 0, 0

            if upgradeInCombat then setCombat(w, true) end
            loadIcons(w, 1000)
            for level = 1, depth do
                local origLeave = button:GetScript("OnLeave")
                button:SetScript("OnLeave", function(frame, ...)
                    left[level] = (left[level] or 0) + 1
                    origLeave(frame, ...)
                end)
            end
            local origStart, origStop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
            button:SetScript("OnDragStart", function(frame, ...)
                starts = starts + 1
                origStart(frame, ...)
            end)
            button:SetScript("OnDragStop", function(frame, ...)
                stops = stops + 1
                origStop(frame, ...)
            end)
            w:event("ADDON_LOADED", "LaterAddon")
            local fades = fadingSibling(icons)
            if upgradeInCombat then
                button:GetScript("OnDragStart")(button)
                assert(not button:GetScript("OnUpdate"))
                setCombat(w, false)
            end

            -- Foreign OnLeave cleanup runs once while suppressing LibDBIcon fade over sibling or another tooltip.
            button:GetScript("OnEnter")(button)
            setCombat(w, true)
            button:GetScript("OnLeave")(button)
            fades.mouseOver = true
            setCombat(w, false)
            for level = 1, depth do assert(left[level] == 1) end
            assert(fades.plays == 0)
            fades.mouseOver = false

            local other = {}
            button:GetScript("OnEnter")(button)
            icons.tooltip:SetOwner(other, "ANCHOR_LEFT")
            icons.tooltip:Show()
            button:GetScript("OnLeave")(button)
            for level = 1, depth do assert(left[level] == 2) end
            assert(icons.tooltip:IsOwned(other) and icons.tooltip:IsShown() and fades.plays == 0)
            icons.tooltip:Hide()

            button:GetScript("OnEnter")(button)
            button:GetScript("OnLeave")(button)
            for level = 1, depth do assert(left[level] == 3) end
            assert(fades.plays == 1)

            -- Dragging invokes foreign wrappers, keeps sibling hover working in combat, and preserves hover fade.
            button:GetScript("OnMouseDown")(button)
            button:GetScript("OnDragStart")(button)
            assert(starts == 1 and button:GetScript("OnUpdate"))
            fades.mouseOver = true
            setCombat(w, true)
            button:GetScript("OnDragStop")(button)
            sibling:GetScript("OnEnter")(sibling)
            assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), "upgraded drag blocked sibling hover")
            sibling:GetScript("OnLeave")(sibling)
            local beforeRelease = fades.plays
            setCombat(w, false)
            assert(stops == 1 and not button.isMouseDown and fades.plays == beforeRelease)
            fades.mouseOver = false
            button:GetScript("OnMouseDown")(button)
            button:GetScript("OnDragStart")(button)
            button:GetScript("OnDragStop")(button)
            assert(starts == 2 and stops == 2 and fades.plays == beforeRelease + 1)
        end
    end
end)

test("starting our minimap drag does not fire a synthetic OnEnter or hide another owner's tooltip", function()
    local enters, leaves = 0, 0
    local w = startWithIcons(function(icons)
        whenCreated(icons, function(button)
            local origEnter, origLeave = button:GetScript("OnEnter"), button:GetScript("OnLeave")
            button:SetScript("OnEnter", function(frame, ...)
                enters = enters + 1
                origEnter(frame, ...)
            end)
            button:SetScript("OnLeave", function(frame, ...)
                leaves = leaves + 1
                origLeave(frame, ...)
            end)
        end)
    end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button, fades = icons:GetMinimapButton("HoldThePull"), fadingSibling(icons)
    local other = {}
    icons.tooltip:SetOwner(other, "ANCHOR_LEFT")
    icons.tooltip:Show()

    button:GetScript("OnDragStart")(button)
    assert(enters == 0 and leaves == 0)
    assert(icons.tooltip:IsOwned(other) and icons.tooltip:IsShown())
    assert(fades.stops == 1 and fades.alpha == 1)
    button:GetScript("OnDragStop")(button)
    assert(enters == 0 and leaves == 0 and icons.tooltip:IsOwned(other) and icons.tooltip:IsShown())

    button:GetScript("OnEnter")(button)
    assert(enters == 1 and icons.tooltip:IsOwned(button) and icons.tooltip:IsShown())
    button:GetScript("OnDragStart")(button)
    assert(enters == 1 and not icons.tooltip:IsShown())
    button:GetScript("OnDragStop")(button)
end)

test("a replacement raw LibDBIcon drag start after a swallowed stop does not inherit leaked ownDrag", function()
    for _, mode in ipairs({ "direct", "wrapped", "outerSwallow" }) do
        for _, fight in ipairs({ false, true }) do
            local swallowStop = true
            local w = startWithIcons(function(icons)
                local tipShow = function(tip) tip:AddLine("Sibling") end
                icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
                if mode == "outerSwallow" then return end
                whenCreated(icons, function(button)
                    local stop = button:GetScript("OnDragStop")
                    button:SetScript("OnDragStop", function(frame)
                        if swallowStop then frame.isMouseDown = false else stop(frame) end
                    end)
                end)
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
            local rawStart = sibling:GetScript("OnDragStart")
            if mode == "outerSwallow" then
                local ours = button:GetScript("OnDragStop")
                button:SetScript("OnDragStop", function(frame)
                    if swallowStop then
                        frame.isMouseDown = false
                    else
                        ours(frame)
                    end
                end)
            end

            button:GetScript("OnDragStart")(button)
            button:GetScript("OnDragStop")(button)
            if mode == "outerSwallow" then
                assert(not button:GetScript("OnUpdate") and not button.highlightLocked, mode)
            end
            swallowStop = false
            local rawStarts = 0
            if mode == "direct" then
                button:SetScript("OnDragStart", rawStart)
            else
                button:SetScript("OnDragStart", function(frame)
                    rawStarts = rawStarts + 1
                    rawStart(frame)
                end)
            end
            button:GetScript("OnDragStart")(button)
            assert(button.isMouseDown and button.highlightLocked and button:GetScript("OnUpdate"), mode)
            if mode ~= "direct" then
                assert(rawStarts == 1, mode)
                sibling:GetScript("OnEnter")(sibling)
                assert(not icons.tooltip:IsShown(), mode)
            end
            if fight then setCombat(w, true) end
            button:GetScript("OnDragStop")(button)
            assert(not button:GetScript("OnUpdate") and not button.highlightLocked, mode)
            if fight then setCombat(w, false) end
            assert(not button:GetScript("OnUpdate") and not button.isMouseDown, mode)
            sibling:GetScript("OnEnter")(sibling)
            assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), mode)
        end
    end
end)

test("skipping LibDBIcon OnLeave for another tooltip owner still runs dataObject.OnLeave once", function()
    for _, mode in ipairs({ "plain", "wrapped", "upgraded" }) do
        for _, fight in ipairs({ false, true }) do
            local foreignLeaves, dataLeaves = 0, {}
            local w = startWithIcons(function(icons)
                if mode ~= "wrapped" then return end
                whenCreated(icons, function(button)
                    local leave = button:GetScript("OnLeave")
                    button:SetScript("OnLeave", function(frame, ...)
                        foreignLeaves = foreignLeaves + 1
                        leave(frame, ...)
                    end)
                end)
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button = icons:GetMinimapButton("HoldThePull")
            if mode == "upgraded" then
                loadIcons(w, 1000)
                local leave = button:GetScript("OnLeave")
                button:SetScript("OnLeave", function(frame, ...)
                    foreignLeaves = foreignLeaves + 1
                    leave(frame, ...)
                end)
                w:event("ADDON_LOADED", "LaterAddon")
            end
            local fades = fadingSibling(icons)
            button.dataObject.OnLeave = function(frame) dataLeaves[#dataLeaves + 1] = frame end

            local other = {}
            button:GetScript("OnEnter")(button)
            if fight then
                setCombat(w, true)
                button:GetScript("OnLeave")(button)
            end
            icons.tooltip:SetOwner(other, "ANCHOR_LEFT")
            icons.tooltip:Show()
            if fight then setCombat(w, false) else button:GetScript("OnLeave")(button) end
            assert(#dataLeaves == 1 and dataLeaves[1] == button, mode)
            assert(foreignLeaves == (mode == "plain" and 0 or 1), mode)
            assert(icons.tooltip:IsOwned(other) and icons.tooltip:IsShown() and fades.plays == 0, mode)

            icons.tooltip:Hide()
            button:GetScript("OnEnter")(button)
            button:GetScript("OnLeave")(button)
            assert(#dataLeaves == 2 and fades.plays == 1, mode)
        end
    end
end)

test("dragging the minimap button ignores nil center, invalid scale, or non-finite coordinates", function()
    local w = new({ minimap = { minimapPos = 225 } })
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local map = w.api.Minimap
    local defaultCenter, defaultCursor = map.GetCenter, w.api.GetCursorPosition

    button:GetScript("OnDragStart")(button)
    local update = assert(button:GetScript("OnUpdate"))

    local badCases = {
        { center = function() return nil, nil end, scale = 1 },
        { center = function() return 100, nil end, scale = 1 },
        { center = defaultCenter, scale = 0 },
        { center = defaultCenter, scale = -1 },
        { center = defaultCenter, scale = 0 / 0 },
        { center = defaultCenter, scale = math.huge },
        { center = defaultCenter, scale = 1, cursor = function() return nil, 200 end },
        { center = defaultCenter, scale = 1e-308, cursor = function() return 1e308, 1e308 end },
    }
    for index, case in ipairs(badCases) do
        map.GetCenter = case.center
        map.scale = case.scale
        w.api.GetCursorPosition = case.cursor or defaultCursor
        update(button)
        assert(w.api.HoldThePullDB.minimap.minimapPos == 225 and button.db.minimapPos == 225, index)
    end

    map.GetCenter, map.scale, w.api.GetCursorPosition = defaultCenter, 1, defaultCursor
    update(button)
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90 and button.db.minimapPos == 90)
    button:GetScript("OnDragStop")(button)
end)

test("mouse-up and drag stop never resurrect an intentionally cleared foreign OnUpdate", function()
    for _, fight in ipairs({ false, true }) do
        local function foreign() end
        local w = startWithIcons(function(icons)
            whenCreated(icons, function(button)
                local up = button:GetScript("OnMouseUp")
                button:SetScript("OnMouseUp", function(frame, ...)
                    up(frame, ...)
                    frame:SetScript("OnUpdate", nil)
                end)
            end)
        end)
        local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")

        -- Intentionally cleared foreign OnUpdate stays nil on immediate and deferred mouse-up.
        button:SetScript("OnUpdate", foreign)
        button:GetScript("OnMouseDown")(button)
        if fight then setCombat(w, true) end
        button:GetScript("OnMouseUp")(button)
        if fight then setCombat(w, false) end
        assert(not button:GetScript("OnUpdate") and not button.isMouseDown)
    end

    -- Foreign OnDragStop intentionally clearing its own OnUpdate stays cleared; untouched foreign OnUpdate survives.
    for _, clearOrder in ipairs({ "before", "after", "keep" }) do
        for _, fight in ipairs({ false, true }) do
            local function foreign() end
            local w = startWithIcons(function(icons)
                whenCreated(icons, function(button)
                    local stop = button:GetScript("OnDragStop")
                    button:SetScript("OnDragStop", function(frame, ...)
                        if clearOrder == "before" then frame:SetScript("OnUpdate", nil) end
                        stop(frame, ...)
                        if clearOrder == "after" then frame:SetScript("OnUpdate", nil) end
                    end)
                end)
            end)
            local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
            button:SetScript("OnUpdate", foreign)
            button:GetScript("OnMouseDown")(button)
            if fight then setCombat(w, true) end
            button:GetScript("OnDragStop")(button)
            if fight then setCombat(w, false) end
            if clearOrder == "keep" then
                assert(button:GetScript("OnUpdate") == foreign)
            else
                assert(not button:GetScript("OnUpdate"), clearOrder)
            end
        end
    end
end)

test("party and raid marks ignore secret or non-string role readings without breaking other members", function()
    local hideRole = true
    local w = new(nil, function(world)
        world.api.issecretvalue = function(value) return value == secret or (hideRole and value == "TANK") end
    end)
    installPartyFrames(w)
    w:set("tankHealerMarks", true)
    local party = w.api.CompactPartyFrame
    w.roles.player, w.roles.party1, w.roles.party2 = 123, "TANK", "HEALER"
    party:RefreshMembers()
    assert(not w:marker(1) and not w:marker(2) and w:marker(3) == 4)
    hideRole = false
    party:RefreshMembers()
    assert(not w:marker(1) and w:marker(2) == 6 and w:marker(3) == 4)

    local hideRaidRole = true
    local raidWorld = new({ tankHealerMarks = true }, function(world)
        world.api.issecretvalue = function(value) return value == secret or (hideRaidRole and value == "HEALER") end
    end)
    local hiddenRole, tank = compactRaidMember("raid2"), compactRaidMember("raid3")
    raidFrame(raidWorld, { raid2 = "HEALER", raid3 = "TANK" }, { hiddenRole, tank })
    assert(not raidWorld:marker(hiddenRole) and raidWorld:marker(tank) == 6)
    hideRaidRole = false
    raidWorld.api.CompactRaidFrameContainer:RefreshSize()
    assert(raidWorld:marker(hiddenRole) == 4 and raidWorld:marker(tank) == 6)
end)

test("Edit Mode party preview preserves /htp marks hides and raid preview hides raid markers across toggles",
function()
    local w, icons = markedParty()
    local party = w.api.CompactPartyFrame
    local slash = w.api.SlashCmdList.HTP

    -- Preserve individual hide and left-click hide across /htp marks during Edit Mode party preview.
    assert(icons.party1:Click("RightButton"))
    w.menu["Hide this marker"]()
    assert(icons.party2:Click("LeftButton"))
    w.partyPreview = true
    party:RefreshMembers()
    assert(not w:marker(1) and not w:marker(2) and not w:marker(3))
    slash("marks")
    expect(w.printed, editModeNotice)
    w.partyPreview = false
    party:RefreshMembers()
    assert(w:marker(1) == 4 and not w:marker(2) and not w:marker(3))

    -- Preserve /htp marks hideAll across another /htp marks during Edit Mode party preview.
    slash("marks")
    assert(not w:marker(1) and not w:marker(2) and not w:marker(3))
    w.partyPreview = true
    party:RefreshMembers()
    slash("marks")
    expect(w.printed, editModeNotice, editModeNotice)
    w.partyPreview = false
    party:RefreshMembers()
    assert(not w:marker(1) and not w:marker(2) and not w:marker(3))
    slash("marks")
    assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4)

    -- Nil-safe when EditModeManagerFrame or ArePartyFramesForcedShown is absent.
    w.api.EditModeManagerFrame = nil
    party:RefreshMembers()
    assert(w:marker(1) == 4 and w:marker(2) == 6 and w:marker(3) == 4)

    -- Raid markers stay nil-safe without EditModeManagerFrame, and hide during Edit Mode raid preview.
    local raidWorld = new({ tankHealerMarks = true })
    local tank, healer = compactRaidMember("raid2"), compactRaidMember("raid3")
    local editModeActive, raidPreview, forcedChecks = false, true, 0
    local accountSettings = {
        SetRaidFramesShown = function(self, shown, isUserInput)
            if isUserInput then
                raidPreview = shown
                self:RefreshRaidFrames()
            end
        end,
        RefreshRaidFrames = function() end,
        ResetRaidFrames = function() raidPreview = false end,
    }
    raidWorld.api.EditModeManagerFrame = {
        AreRaidFramesForcedShown = function()
            forcedChecks = forcedChecks + 1
            return editModeActive and raidPreview
        end,
        AccountSettings = accountSettings,
    }
    raidFrame(raidWorld, { raid2 = "TANK", raid3 = "HEALER" }, { tank, healer })
    assert(raidWorld:marker(tank) == 6 and tank.button.shown and tank.button:Click("RightButton"))
    raidWorld.menu["Hide this marker"]()
    assert(not raidWorld:marker(tank) and raidWorld:marker(healer) == 4 and healer.button.shown)

    editModeActive = true
    raidWorld.api.EventRegistry:TriggerEvent("EditMode.Enter")
    assert(not raidWorld:marker(healer) and not healer.button.shown and not healer.button:Click("RightButton"))

    forcedChecks = 0
    accountSettings:SetRaidFramesShown(false, true)
    assert(forcedChecks == 1)
    assert(not raidWorld:marker(tank) and raidWorld:marker(healer) == 4 and healer.button.shown)

    forcedChecks = 0
    accountSettings:SetRaidFramesShown(true, false)
    assert(forcedChecks == 0)

    accountSettings:SetRaidFramesShown(true, true)
    assert(forcedChecks == 1)
    assert(not raidWorld:marker(healer) and not healer.button.shown and not healer.button:Click("RightButton"))

    forcedChecks = 0
    accountSettings:ResetRaidFrames()
    assert(forcedChecks == 1)
    assert(not raidWorld:marker(tank) and raidWorld:marker(healer) == 4 and healer.button.shown)

    raidPreview = true
    accountSettings:RefreshRaidFrames()
    assert(not raidWorld:marker(healer) and not healer.button.shown)

    editModeActive = false
    raidWorld.api.EventRegistry:TriggerEvent("EditMode.Exit")
    assert(not raidWorld:marker(tank) and raidWorld:marker(healer) == 4 and healer.button.shown)
    assert(healer.button:Click("RightButton"))

    -- Nil-safe when AreRaidFramesForcedShown is absent on EditModeManagerFrame.
    raidWorld.api.EditModeManagerFrame = {}
    raidWorld.api.CompactRaidFrameContainer:RefreshSize()
    assert(not raidWorld:marker(tank) and raidWorld:marker(healer) == 4 and healer.button.shown)
end)

test("foreign OnUpdate survives stop when installed after mouse down, during a drag, or in combat", function()
    local function foreign() end

    -- Installed after OnMouseDown returns, stopped immediately or after combat.
    for _, fight in ipairs({ false, true }) do
        local w = new()
        local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
        button:GetScript("OnMouseDown")(button)
        button:SetScript("OnUpdate", foreign)
        if fight then setCombat(w, true) end
        button:GetScript("OnDragStop")(button)
        if fight then setCombat(w, false) end
        assert(button:GetScript("OnUpdate") == foreign and not button.isMouseDown)
    end

    -- Installed during an active drag (own or wrapped LibDBIcon), stopped immediately or after combat.
    for _, mode in ipairs({ "own", "wrapped" }) do
        for _, fight in ipairs({ false, true }) do
            local w = startWithIcons(function(icons)
                local tipShow = function(tip) tip:AddLine("Sibling") end
                icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
                if mode == "wrapped" then
                    local rawStart = icons:GetMinimapButton("Sibling"):GetScript("OnDragStart")
                    whenCreated(icons, function(button)
                        button:SetScript("OnDragStart", function(frame) rawStart(frame) end)
                    end)
                end
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
            button:GetScript("OnDragStart")(button)
            button:SetScript("OnUpdate", foreign)
            if fight then setCombat(w, true) end
            button:GetScript("OnDragStop")(button)
            assert(button:GetScript("OnUpdate") == foreign and not button.highlightLocked, mode)
            if fight then setCombat(w, false) end
            assert(button:GetScript("OnUpdate") == foreign and not button.isMouseDown, mode)
            sibling:GetScript("OnEnter")(sibling)
            assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), mode)
        end
    end

    -- Installed during combat before or after stop was deferred, before combat ends.
    for _, kind in ipairs({ "mouseDown", "wrappedDrag" }) do
        for _, when in ipairs({ "beforeStop", "afterStop" }) do
            local w = startWithIcons(function(icons)
                local tipShow = function(tip) tip:AddLine("Sibling") end
                icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
                if kind == "wrappedDrag" then
                    local rawStart = icons:GetMinimapButton("Sibling"):GetScript("OnDragStart")
                    whenCreated(icons, function(button)
                        button:SetScript("OnDragStart", function(frame) rawStart(frame) end)
                    end)
                end
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
            if kind == "wrappedDrag" then
                button:GetScript("OnDragStart")(button)
            else
                button:GetScript("OnMouseDown")(button)
            end
            setCombat(w, true)
            if when == "beforeStop" then button:SetScript("OnUpdate", foreign) end
            button:GetScript("OnDragStop")(button)
            if when == "afterStop" then
                assert(not button:GetScript("OnUpdate"), kind .. ":" .. when)
                button:SetScript("OnUpdate", foreign)
            end
            setCombat(w, false)
            assert(button:GetScript("OnUpdate") == foreign and not button.isMouseDown, kind .. ":" .. when)
            sibling:GetScript("OnEnter")(sibling)
            assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), kind .. ":" .. when)
        end
    end
end)

test("cached LibDBIcon Unlock and Refresh still clean up movement and highlight on drag release", function()
    for _, method in ipairs({ "Unlock", "Refresh" }) do
        for _, order in ipairs({ "upFirst", "stopFirst" }) do
            for _, fight in ipairs({ false, true }) do
                local cached
                local w = startWithIcons(function(icons)
                    cached = icons[method]
                    local tipShow = function(tip) tip:AddLine("Sibling") end
                    icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
                end)
                local icons = w.api.LibStub("LibDBIcon-1.0")
                local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
                local fadePlays = 0
                sibling.showOnMouseover = true
                sibling.SetAlpha = function() end
                sibling.fadeOut = { Stop = function() end, Play = function() fadePlays = fadePlays + 1 end }
                if method == "Unlock" then icons:Lock("HoldThePull") end
                cached(icons, "HoldThePull")

                button:GetScript("OnMouseDown")(button)
                button:GetScript("OnDragStart")(button)
                assert(button.highlightLocked and button:GetScript("OnUpdate"), method)
                sibling.mouseOver = true
                local writes = button.icon.texCoordWrites
                if fight then setCombat(w, true) end
                if order == "upFirst" then
                    button:GetScript("OnMouseUp")(button)
                    button:GetScript("OnDragStop")(button)
                else
                    button:GetScript("OnDragStop")(button)
                    button:GetScript("OnMouseUp")(button)
                end
                assert(not button.highlightLocked and not button:GetScript("OnUpdate"), method .. ":" .. order)
                if fight then
                    assert(button.isMouseDown and button.icon.texCoordWrites == writes, method .. ":" .. order)
                    sibling:GetScript("OnEnter")(sibling)
                    assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), method)
                    setCombat(w, false)
                end
                assert(not button.isMouseDown and not button.highlightLocked and not button:GetScript("OnUpdate"))
                assert(button.icon.texCoordWrites == writes + 1 and fadePlays == 0, method .. ":" .. order)

                if method == "Unlock" then icons:Lock("HoldThePull") end
                cached(icons, "HoldThePull")
                setCombat(w, true)
                button:GetScript("OnDragStart")(button)
                assert(not button.highlightLocked and not button:GetScript("OnUpdate"), method)
                setCombat(w, false)
            end
        end
    end

    -- A cached Unlock from an older LibDBIcon version still keeps drag guards after an upgrade.
    local oldUnlock
    local w = startWithIcons(function(icons) oldUnlock = icons.Unlock end)
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    loadIcons(w, 1000)
    w:event("ADDON_LOADED", "LaterAddon")
    icons:Lock("HoldThePull")
    oldUnlock(icons, "HoldThePull")
    button:GetScript("OnMouseDown")(button)
    button:GetScript("OnDragStart")(button)
    assert(button.highlightLocked and button:GetScript("OnUpdate"))
    button:GetScript("OnMouseUp")(button)
    button:GetScript("OnDragStop")(button)
    assert(not button.highlightLocked and not button:GetScript("OnUpdate") and not button.isMouseDown)

    -- Cached Unlock or Refresh from an earlier version before upgrade and before Hold the Pull initialized
    -- still cleans up movement on stop-first release across all 8 cached x current x combat combinations.
    for _, cachedMethod in ipairs({ "Unlock", "Refresh" }) do
        for _, currentMethod in ipairs({ "Unlock", "Refresh" }) do
            for _, fight in ipairs({ false, true }) do
                local cached
                local pre = new({ minimap = { minimapPos = 225 } }, nil, function(world, loaded)
                    local lib = world.api.LibStub("LibDBIcon-1.0")
                    cached = lib[cachedMethod]
                    local createFrame = world.api.CreateFrame
                    world.api.CreateFrame = dofile("tests/minimap-api.lua")({})
                    loadIcons(world, 1000)
                    world.api.CreateFrame = createFrame
                    loaded()
                    world:event("PLAYER_LOGIN")
                    world:event("PLAYER_ENTERING_WORLD", true, false)
                end)
                local lib = pre.api.LibStub("LibDBIcon-1.0")
                local btn = lib:GetMinimapButton("HoldThePull")
                local label = cachedMethod .. ":" .. currentMethod .. ":" .. tostring(fight)
                if cachedMethod == "Unlock" then lib:Lock("HoldThePull") end
                cached(lib, "HoldThePull")
                btn:GetScript("OnMouseDown")(btn)
                btn:GetScript("OnDragStart")(btn)
                assert(btn.highlightLocked and btn:GetScript("OnUpdate"), label)
                lib[currentMethod](lib, "HoldThePull")
                local writes = btn.icon.texCoordWrites
                if fight then
                    setCombat(pre, true)
                    btn:GetScript("OnUpdate")(btn)
                end
                btn:GetScript("OnDragStop")(btn)
                btn:GetScript("OnMouseUp")(btn)
                local leftover = btn:GetScript("OnUpdate")
                if leftover then leftover(btn) end
                assert(not btn.highlightLocked and not leftover, label)
                if fight then
                    assert(btn.isMouseDown and btn.icon.texCoordWrites == writes, label)
                    setCombat(pre, false)
                end
                leftover = btn:GetScript("OnUpdate")
                if leftover then leftover(btn) end
                assert(not btn.isMouseDown and not btn.highlightLocked and not leftover, label)
                assert(pre.api.HoldThePullDB.minimap.minimapPos == 225 and btn.db.minimapPos == 225, label)
            end
        end
    end
end)

test("wrapped custom OnDragStop still runs when isMouseDown is false including after combat", function()
    for _, mode in ipairs({ "stop", "clearUpdate", "lock" }) do
        for _, fight in ipairs({ false, true }) do
            local stops, wrapperStops, seenArg = 0, 0, nil
            local w = startWithIcons(function(icons)
                whenCreated(icons, function(button)
                    button:SetScript("OnDragStart", function(frame)
                        frame:LockHighlight()
                        frame:SetScript("OnUpdate", function() end)
                    end)
                    button:SetScript("OnDragStop", function(frame, arg)
                        stops = stops + 1
                        seenArg = arg
                        frame:SetScript("OnUpdate", nil)
                    end)
                end)
            end)
            local icons = w.api.LibStub("LibDBIcon-1.0")
            local button = icons:GetMinimapButton("HoldThePull")
            local innerStop = button:GetScript("OnDragStop")
            button:SetScript("OnDragStop", function(frame, ...)
                wrapperStops = wrapperStops + 1
                innerStop(frame, ...)
            end)
            w.addon.minimap.refresh()

            button:GetScript("OnDragStart")(button)
            assert(button.isMouseDown == false and button.highlightLocked and button:GetScript("OnUpdate"))
            if mode == "clearUpdate" then button:SetScript("OnUpdate", nil) end
            if mode == "lock" then icons:Lock("HoldThePull") end
            if fight then setCombat(w, true) end
            if mode == "stop" then
                button:GetScript("OnDragStop")(button, "released")
                button:GetScript("OnDragStop")(button, "duplicate")
            else
                button:GetScript("OnMouseUp")(button, "released")
                if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button, "duplicate") end
            end
            assert(not button.highlightLocked and not button:GetScript("OnUpdate"), mode)
            if fight then
                assert(stops == 0 and wrapperStops == 0, mode)
                setCombat(w, false)
            end
            assert(stops == 1 and wrapperStops == 1 and seenArg == "released", mode)
            if button:GetScript("OnDragStop") then
                button:GetScript("OnDragStop")(button, "spurious")
                assert(stops == 1 and wrapperStops == 1, mode)
            end
        end
    end
end)

test("test EventRegistry replaces callbacks for the same explicit owner and keeps nil owners independent", function()
    local w = new()
    local registry = w.api.EventRegistry
    local seen = {}
    local owner = {}

    registry:RegisterCallback("Test.Replace", function(self, arg)
        assert(self == owner)
        seen[#seen + 1] = "first:" .. arg
    end, owner)
    registry:RegisterCallback("Test.Replace", function(self, arg)
        assert(self == owner)
        seen[#seen + 1] = "second:" .. arg
    end, owner)
    registry:RegisterCallback("Test.Replace", function(self, arg)
        assert(self == false)
        seen[#seen + 1] = "false1:" .. arg
    end, false)
    registry:RegisterCallback("Test.Replace", function(self, arg)
        assert(self == false)
        seen[#seen + 1] = "false2:" .. arg
    end, false)
    registry:RegisterCallback("Test.Other", function(self, arg)
        assert(self == owner)
        seen[#seen + 1] = "other:" .. arg
    end, owner)
    registry:TriggerEvent("Test.Replace", "a")
    registry:TriggerEvent("Test.Other", "b")
    expect(seen, "second:a", "false2:a", "other:b")

    local nilSeen = {}
    local firstToken = registry:RegisterCallback("Test.Nil", function(_, arg) nilSeen[#nilSeen + 1] = "n1:" .. arg end)
    local secondToken = registry:RegisterCallback("Test.Nil", function(_, arg) nilSeen[#nilSeen + 1] = "n2:" .. arg end)
    assert(type(firstToken) == "number" and type(secondToken) == "number" and secondToken == firstToken + 1)
    registry:TriggerEvent("Test.Nil", "x")
    expect(nilSeen, "n1:x", "n2:x")

    -- Numeric owners (including generated tokens) are rejected just like Forever's CallbackRegistryMixin.
    local ok, err = pcall(registry.RegisterCallback, registry, "Test.Nil", function() end, firstToken)
    assert(not ok and tostring(err):find("reserved internally", 1, true))
    ok, err = pcall(registry.RegisterCallback, registry, "Test.Nil", function() end, 42)
    assert(not ok and tostring(err):find("reserved internally", 1, true))
    registry:TriggerEvent("Test.Nil", "y")
    expect(nilSeen, "n1:x", "n2:x", "n1:y", "n2:y")

    -- Distinct owner tables with an __eq metamethod stay independent by raw table identity.
    local eqMeta = { __eq = function() return true end }
    local ownerA, ownerB = setmetatable({}, eqMeta), setmetatable({}, eqMeta)
    assert(ownerA == ownerB and not rawequal(ownerA, ownerB))
    local eqSeen = {}
    registry:RegisterCallback("Test.Eq", function(self, arg)
        assert(rawequal(self, ownerA))
        eqSeen[#eqSeen + 1] = "a1:" .. arg
    end, ownerA)
    registry:RegisterCallback("Test.Eq", function(self, arg)
        assert(rawequal(self, ownerB))
        eqSeen[#eqSeen + 1] = "b:" .. arg
    end, ownerB)
    registry:TriggerEvent("Test.Eq", "1")
    expect(eqSeen, "a1:1", "b:1")
    registry:RegisterCallback("Test.Eq", function(self, arg)
        assert(rawequal(self, ownerA))
        eqSeen[#eqSeen + 1] = "a2:" .. arg
    end, ownerA)
    registry:TriggerEvent("Test.Eq", "2")
    expect(eqSeen, "a1:1", "b:1", "a2:2", "b:2")
end)

test("minimap initialization never invokes re-hooked Unlock OnDragStart handlers or touches siblings", function()
    for _, callOrig in ipairs({ false, true }) do
        local invoked = 0
        local w = startWithIcons(function(icons)
            local tipShow = function(tip) tip:AddLine("Sibling") end
            icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
            local sibling = icons:GetMinimapButton("Sibling")
            local rawStart, rawStop = sibling:GetScript("OnDragStart"), sibling:GetScript("OnDragStop")
            local origUnlock = icons.Unlock
            icons.Unlock = function(self, name)
                if callOrig then origUnlock(self, name) end
                local target = self.objects[name]
                if target then
                    target:SetScript("OnDragStart", function(_, ...)
                        invoked = invoked + 1
                        return rawStart(sibling, ...)
                    end)
                    if not callOrig then target:SetScript("OnDragStop", rawStop) end
                end
            end
        end)
        local icons = w.api.LibStub("LibDBIcon-1.0")
        local sibling = icons:GetMinimapButton("Sibling")
        assert(invoked == 0, tostring(callOrig))
        assert(not sibling.highlightLocked and not sibling:GetScript("OnUpdate") and not sibling.isMouseDown)
        sibling:GetScript("OnEnter")(sibling)
        assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown(), tostring(callOrig))
    end
end)

test("re-hooked OnDragStart using frame methods does not resurrect raw movement or corrupt saved angle", function()
    for _, fight in ipairs({ false, true }) do
        local wrapperRuns = 0
        local w = new({ minimap = { minimapPos = 225 } }, nil, function(world, loaded)
            local icons = world.api.LibStub("LibDBIcon-1.0")
            local tipShow = function(tip) tip:AddLine("Sibling") end
            icons:Register("Sibling", { icon = "sibling", OnTooltipShow = tipShow }, {})
            local sibling = icons:GetMinimapButton("Sibling")
            local rawStart, rawStop = sibling:GetScript("OnDragStart"), sibling:GetScript("OnDragStop")
            icons.Unlock = function(self, name)
                local target = self.objects[name]
                if target then
                    target:SetScript("OnDragStart", function(frame, ...)
                        local x, y = frame:GetCenter()
                        assert(x and y)
                        wrapperRuns = wrapperRuns + 1
                        return rawStart(frame, ...)
                    end)
                    target:SetScript("OnDragStop", rawStop)
                end
            end
            loaded()
            world:event("PLAYER_LOGIN")
            world:event("PLAYER_ENTERING_WORLD", true, false)
        end)
        local icons = w.api.LibStub("LibDBIcon-1.0")
        local button, sibling = icons:GetMinimapButton("HoldThePull"), icons:GetMinimapButton("Sibling")
        icons:Unlock("HoldThePull")

        button:GetScript("OnMouseDown")(button)
        button:GetScript("OnDragStart")(button)
        assert(wrapperRuns == 1 and button:GetScript("OnUpdate") and button.highlightLocked)
        if fight then
            setCombat(w, true)
            button:GetScript("OnUpdate")(button)
        end
        button:GetScript("OnDragStop")(button)
        assert(not button:GetScript("OnUpdate") and not button.highlightLocked)
        if fight then setCombat(w, false) end
        local leftover = button:GetScript("OnUpdate")
        if leftover then leftover(button) end
        assert(not leftover and not button.isMouseDown and not button.highlightLocked)
        assert(w.api.HoldThePullDB.minimap.minimapPos == 225 and button.db.minimapPos == 225)
        sibling:GetScript("OnEnter")(sibling)
        assert(icons.tooltip:IsOwned(sibling) and icons.tooltip:IsShown())
    end
end)

test("aborted drag release clears isMouseDown after OnMouseDown so a later stop does not run twice", function()
    for _, placement in ipairs({ "inner", "outer" }) do
        for _, releaseMode in ipairs({ "mouseUp", "lock" }) do
            for _, fight in ipairs({ false, true }) do
                local stops = 0
                local w = startWithIcons(function(icons)
                    whenCreated(icons, function(button)
                        if placement == "inner" then
                            button:SetScript("OnDragStart", function(frame)
                                frame:LockHighlight()
                                error("inner aborted after mouse down", 0)
                            end)
                        end
                        button:SetScript("OnDragStop", function() stops = stops + 1 end)
                    end)
                end)
                local icons = w.api.LibStub("LibDBIcon-1.0")
                local button = icons:GetMinimapButton("HoldThePull")
                if placement == "outer" then
                    button:SetScript("OnDragStart", function(frame)
                        frame:LockHighlight()
                        error("outer aborted after mouse down", 0)
                    end)
                end
                local label = placement .. ":" .. releaseMode .. ":" .. tostring(fight)
                button:GetScript("OnMouseDown")(button, "LeftButton")
                assert(button.isMouseDown, label)
                assert(not pcall(button:GetScript("OnDragStart"), button), label)
                assert(button.highlightLocked, label)
                if releaseMode == "lock" then icons:Lock("HoldThePull") end
                if fight then setCombat(w, true) end
                button:GetScript("OnMouseUp")(button, "LeftButton")
                assert(not button.highlightLocked and not button:GetScript("OnUpdate"), label)
                if not fight then assert(not button.isMouseDown, label) end
                if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button) end
                if fight then
                    assert(stops == 0, label)
                    setCombat(w, false)
                end
                assert(not button.isMouseDown and not button.highlightLocked, label)
                if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button) end
                assert(stops == 1, label)
            end
        end
    end
end)

test("custom OnDragStop installed after init runs once after throwing drag start and mouse up", function()
    for _, stopKind in ipairs({ "standalone", "wrapping" }) do
        for _, placement in ipairs({ "inner", "outer" }) do
            for _, releaseMode in ipairs({ "mouseUp", "lock" }) do
                for _, fight in ipairs({ false, true }) do
                    local stops = 0
                    local w = startWithIcons(function(icons)
                        if placement ~= "inner" then return end
                        whenCreated(icons, function(button)
                            button:SetScript("OnDragStart", function(frame)
                                frame:LockHighlight()
                                error("inner aborted after mouse down", 0)
                            end)
                        end)
                    end)
                    local icons = w.api.LibStub("LibDBIcon-1.0")
                    local button = icons:GetMinimapButton("HoldThePull")
                    if placement == "outer" then
                        button:SetScript("OnDragStart", function(frame)
                            frame:LockHighlight()
                            error("outer aborted after mouse down", 0)
                        end)
                    end
                    local prevStop = button:GetScript("OnDragStop")
                    button:SetScript("OnDragStop", function(frame, ...)
                        stops = stops + 1
                        if stopKind == "wrapping" then prevStop(frame, ...) end
                    end)
                    local label = stopKind .. ":" .. placement .. ":" .. releaseMode .. ":" .. tostring(fight)
                    button:GetScript("OnMouseDown")(button, "LeftButton")
                    assert(button.isMouseDown, label)
                    assert(not pcall(button:GetScript("OnDragStart"), button), label)
                    assert(button.highlightLocked, label)
                    if releaseMode == "lock" then icons:Lock("HoldThePull") end
                    if fight then setCombat(w, true) end
                    button:GetScript("OnMouseUp")(button, "LeftButton")
                    assert(not button.highlightLocked and not button:GetScript("OnUpdate"), label)
                    if not fight then assert(not button.isMouseDown, label) end
                    if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button) end
                    if fight then
                        assert(stops == 0, label)
                        setCombat(w, false)
                    end
                    assert(not button.isMouseDown and not button.highlightLocked, label)
                    if button:GetScript("OnDragStop") then button:GetScript("OnDragStop")(button) end
                    assert(stops == 1, label)
                end
            end
        end
    end
end)

test("nested start and stop inside a custom OnDragStop wrapper clear movement and highlight cleanly", function()
    for _, kind in ipairs({ "library", "custom" }) do
        for _, order in ipairs({ "before", "after" }) do
            for _, fight in ipairs({ false, true }) do
                local stops, nestedRuns = 0, 0
                local w = startWithIcons(function(icons)
                    whenCreated(icons, function(button)
                        if kind == "custom" then
                            button:SetScript("OnDragStart", function(frame)
                                frame:LockHighlight()
                                frame:SetScript("OnUpdate", function() end)
                            end)
                            button:SetScript("OnDragStop", function()
                                stops = stops + 1
                            end)
                        end
                        local origStop = button:GetScript("OnDragStop")
                        local doNested = true
                        button:SetScript("OnDragStop", function(frame, ...)
                            if order == "before" and doNested then
                                doNested = false
                                nestedRuns = nestedRuns + 1
                                frame:GetScript("OnDragStart")(frame)
                                frame:GetScript("OnDragStop")(frame)
                            end
                            origStop(frame, ...)
                            if kind == "library" then stops = stops + 1 end
                            if order == "after" and doNested then
                                doNested = false
                                nestedRuns = nestedRuns + 1
                                frame:GetScript("OnDragStart")(frame)
                                frame:GetScript("OnDragStop")(frame)
                            end
                        end)
                    end)
                end)
                local icons = w.api.LibStub("LibDBIcon-1.0")
                local button = icons:GetMinimapButton("HoldThePull")
                local label = kind .. ":" .. order .. ":" .. tostring(fight)
                if kind == "library" then button:GetScript("OnMouseDown")(button) end
                button:GetScript("OnDragStart")(button)
                assert(button.highlightLocked and button:GetScript("OnUpdate"), label)
                if fight then setCombat(w, true) end
                button:GetScript("OnDragStop")(button)
                assert(not button.highlightLocked and not button:GetScript("OnUpdate"), label)
                if fight then setCombat(w, false) end
                assert(nestedRuns == 1 and stops == 2, label)
                assert(not button:GetScript("OnUpdate") and not button.highlightLocked
                    and not button.isMouseDown, label)
                button:GetScript("OnDragStop")(button)
                assert(stops == 2, label)
            end
        end
    end
end)

test("custom OnDragStart preserves return values including trailing nils", function()
    for _, placement in ipairs({ "inner", "outer", "outerRefreshed" }) do
        local w = startWithIcons(function(icons)
            if placement ~= "inner" then return end
            whenCreated(icons, function(button)
                local orig = button:GetScript("OnDragStart")
                button:SetScript("OnDragStart", function(frame, ...)
                    orig(frame, ...)
                    return "ok", nil, 42, nil
                end)
            end)
        end)
        local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
        if placement ~= "inner" then
            local orig = button:GetScript("OnDragStart")
            button:SetScript("OnDragStart", function(frame, ...)
                orig(frame, ...)
                return "ok", nil, 42, nil
            end)
            if placement == "outerRefreshed" then w.addon.minimap.refresh() end
        end
        local function capture(...) return select("#", ...), { ... } end
        local count, values = capture(button:GetScript("OnDragStart")(button))
        assert(count == 4 and values[1] == "ok" and values[2] == nil and values[3] == 42 and values[4] == nil,
            placement)
        button:GetScript("OnDragStop")(button)
    end
end)

test("outer OnDragStart highlight and coord updates do not remove a subsequent foreign OnUpdate", function()
    for _, shouldThrow in ipairs({ false, true }) do
        for _, releaseMode in ipairs({ "mouseUp", "dragStop" }) do
            for _, fight in ipairs({ false, true }) do
                local function foreign() end
                local w = new()
                local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
                button:SetScript("OnDragStart", function(frame)
                    frame:LockHighlight()
                    frame.icon:UpdateCoord()
                    if shouldThrow then error("outer start failed after highlight", 0) end
                end)
                local label = tostring(shouldThrow) .. ":" .. releaseMode .. ":" .. tostring(fight)
                button:GetScript("OnMouseDown")(button, "LeftButton")
                local ok = pcall(button:GetScript("OnDragStart"), button)
                assert(ok == not shouldThrow and button.highlightLocked, label)
                button:SetScript("OnUpdate", foreign)
                assert(button:GetScript("OnUpdate") == foreign, label)
                if fight then setCombat(w, true) end
                if releaseMode == "mouseUp" then
                    button:GetScript("OnMouseUp")(button, "LeftButton")
                    button:GetScript("OnDragStop")(button)
                else
                    button:GetScript("OnDragStop")(button)
                    button:GetScript("OnMouseUp")(button, "LeftButton")
                end
                assert(button:GetScript("OnUpdate") == foreign, label)
                if fight then setCombat(w, false) end
                assert(button:GetScript("OnUpdate") == foreign and not button.isMouseDown, label)
                if shouldThrow or releaseMode == "dragStop" then
                    assert(not button.highlightLocked, label)
                end
            end
        end
    end

    -- Mouse-down plus LockHighlight and UpdateCoord outside OnDragStart does not misclassify a foreign OnUpdate.
    for _, fight in ipairs({ false, true }) do
        local function foreign() end
        local w = new()
        local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
        button:GetScript("OnMouseDown")(button, "LeftButton")
        button:LockHighlight()
        button.icon:UpdateCoord()
        button:SetScript("OnUpdate", foreign)
        assert(button:GetScript("OnUpdate") == foreign)
        if fight then setCombat(w, true) end
        button:GetScript("OnDragStop")(button)
        button:GetScript("OnMouseUp")(button, "LeftButton")
        assert(button:GetScript("OnUpdate") == foreign)
        if fight then setCombat(w, false) end
        assert(button:GetScript("OnUpdate") == foreign and not button.isMouseDown)
    end
end)

test("restoring cached OnDragStart and OnDragStop wrappers across Refresh cycles does not stack wrappers", function()
    local w = new()
    local icons = w.api.LibStub("LibDBIcon-1.0")
    local button = icons:GetMinimapButton("HoldThePull")
    local origStart, origStop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")

    for _ = 1, 256 do
        local cachedStart, cachedStop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
        icons:Refresh("HoldThePull")
        button:SetScript("OnDragStart", cachedStart)
        button:SetScript("OnDragStop", cachedStop)
        assert(button:GetScript("OnDragStart") == origStart and button:GetScript("OnDragStop") == origStop)
    end
    w.addon.minimap.refresh()
    assert(button:GetScript("OnDragStart") == origStart and button:GetScript("OnDragStop") == origStop)

    button:GetScript("OnDragStart")(button)
    assert(button.highlightLocked and button:GetScript("OnUpdate"))
    button:GetScript("OnUpdate")(button)
    button:GetScript("OnDragStop")(button)
    assert(not button.highlightLocked and not button:GetScript("OnUpdate") and not button.isMouseDown)

    local starts, stops = 0, 0
    button:SetScript("OnDragStart", function(frame)
        starts = starts + 1
        frame:LockHighlight()
        frame:SetScript("OnUpdate", function() end)
    end)
    button:SetScript("OnDragStop", function(frame)
        stops = stops + 1
        frame:SetScript("OnUpdate", nil)
    end)
    local customStart, customStop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")

    for _ = 1, 256 do
        local cachedStart, cachedStop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
        icons:Refresh("HoldThePull")
        button:SetScript("OnDragStart", cachedStart)
        button:SetScript("OnDragStop", cachedStop)
        assert(button:GetScript("OnDragStart") == customStart and button:GetScript("OnDragStop") == customStop)
    end
    w.addon.minimap.refresh()
    assert(button:GetScript("OnDragStart") == customStart and button:GetScript("OnDragStop") == customStop)

    button:GetScript("OnDragStart")(button)
    assert(starts == 1 and button.highlightLocked and button:GetScript("OnUpdate"))
    button:GetScript("OnDragStop")(button)
    assert(stops == 1 and not button.highlightLocked and not button:GetScript("OnUpdate"))

    -- Restoring a recognized OnDragStop wrapper also restores the lock-mid-drag fallback.
    button:GetScript("OnDragStart")(button)
    assert(starts == 2 and button.highlightLocked and button:GetScript("OnUpdate"))
    icons:Lock("HoldThePull")
    button:GetScript("OnMouseUp")(button)
    assert(stops == 2 and not button.highlightLocked and not button:GetScript("OnUpdate"))

    -- Restoring an even older cached wrapper also passes through without re-wrapping.
    icons:Unlock("HoldThePull")
    button:SetScript("OnDragStart", origStart)
    button:SetScript("OnDragStop", origStop)
    assert(button:GetScript("OnDragStart") == origStart and button:GetScript("OnDragStop") == origStop)
end)

-- 1. Unavailable mana checkboxes revert displayed state on the next frame without extra sounds.
test("unavailable mana checkboxes revert displayed state without duplicate reverts or dropdown notifications",
function()
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = new(nil, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        for _, key in ipairs({ "announceOutOfMana", "ownMana", "shareMana" }) do
            local setting, saved = w.option.settings[key], w.addon.profile[key]
            local checkbox = { checked = false, calls = 0 }
            function checkbox:SetValue(value)
                self.checked = value
                self.calls = self.calls + 1
            end
            setting.controls[checkbox] = true
            local before = setting.notifications or 0
            setting:SetValue(true)
            assert(setting:GetValue() == false and w.addon.profile[key] == saved)
            assert(setting.notifications == before + 1 and checkbox.checked == true)
            w:nextFrame()
            assert(checkbox.checked == false and checkbox.calls == 2 and setting.notifications == before + 2, key)
            -- Repeated rejected writes in the same frame coalesce into a single deferred revert.
            setting:SetValue(true)
            setting:SetValue(true)
            w:nextFrame()
            assert(checkbox.checked == false and setting.notifications == before + 5, key)
            -- A live write back to false cancels the pending deferred revert (no extra checkbox sound).
            local mid = setting.notifications
            setting:SetValue(true)
            setting:SetValue(false)
            w:nextFrame()
            assert(checkbox.checked == false and setting.notifications == mid + 2, key)
        end
        -- Unavailable watchedSpell relies on native dropdown getter rereads and schedules no deferred revert.
        local watched = w.option.settings.watchedSpell
        local before = watched.notifications or 0
        watched:SetValue("Flash Heal")
        w:nextFrame()
        assert(watched:GetValue() == "" and watched.notifications == before + 1, class)
    end
end)

-- 2. Fallible runtime cleanup runs before profile mutations, saves, deletions, and focused draft discards.
test("runtime cleanup failure leaves profiles, counters, saved messages, and focused drafts untouched", function()
    local w = new()
    local p, db = w.addon.profiles, w.api.HoldThePullDB
    assert(p.create(1, "Raid") and w.addon.character.profileID == 2)
    w:set("doneMessage", "Saved Raid.")
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    local editor = row.Editor
    editor:SetFocus()
    editor:TypeText("Unsaved draft")
    local origChanged = w.addon.runtime.profileChanged
    w.addon.runtime.profileChanged = function() error("runtime failed", 0) end

    local nextID, generation = db.nextProfileID, db.profileGeneration
    assert(not pcall(p.switch, 1))
    assert(w.addon.character.profileID == 2 and db.profiles[2].values.doneMessage == "Saved Raid.")
    assert(editor.focused and editor:GetText() == "Unsaved draft")

    assert(not pcall(p.create, 2, "Orphan"))
    assert(not db.profiles[3] and db.nextProfileID == nextID and db.profileGeneration == generation)
    assert(w.addon.character.profileID == 2 and db.profiles[2].values.doneMessage == "Saved Raid.")
    assert(editor.focused and editor:GetText() == "Unsaved draft")

    assert(not pcall(p.delete, 2))
    assert(db.profiles[2] and w.addon.character.profileID == 2)
    assert(editor.focused and editor:GetText() == "Unsaved draft")

    assert(not pcall(p.reset, 2))
    assert(db.profiles[2].values.doneMessage == "Saved Raid.")
    assert(editor.focused and editor:GetText() == "Unsaved draft")

    assert(not pcall(p.reset, 2, "breaks"))
    assert(db.profiles[2].values.doneMessage == "Saved Raid.")
    assert(editor.focused and editor:GetText() == "Unsaved draft")

    w.addon.runtime.profileChanged = origChanged
    assert(p.switch(1) and w.addon.character.profileID == 1)
    assert(db.profiles[2].values.doneMessage == "Unsaved draft" and not editor.focused)
end)

-- 3. Notification failures still complete independent deliveries and runtime sync before propagating the first error.
test("notification failures finish independent deliveries, markers, and buffer sync before throwing first error",
function()
    local w = new()
    local working = w.api.Settings.NotifyUpdate
    local profileVar = w.option.settings.profileID:GetVariable()
    local openWorldVar = w.option.settings.openWorld:GetVariable()
    local readyNotified, bannerCalls, bufferEvents, markCalls = false, 0, 0, 0
    local secondFailed = false
    local readyVar = w.option.settings.ready:GetVariable()
    local notice = pausedRow(w)
    w.addon.comms.notifyBannerFailure = function() bannerCalls = bannerCalls + 1 end
    w.addon.thankBuffers.onEvent = function(event)
        if event == "SETTINGS" then bufferEvents = bufferEvents + 1 end
    end
    w.addon.partyMarks.update = function() markCalls = markCalls + 1 end
    w.addon.character.enabled = false
    w.addon.profile.openWorld = false
    w.addon.profile.ready = false
    w.api.Settings.NotifyUpdate = function(variable)
        if variable == profileVar then error("first failure", 0) end
        if variable == openWorldVar then
            secondFailed = true
            error("second failure", 0)
        end
        if variable == readyVar then readyNotified = true end
        working(variable)
    end
    local ok, err = pcall(w.addon.settings.refresh)
    w.api.Settings.NotifyUpdate = working
    assert(not ok and err == "first failure")
    assert(secondFailed and readyNotified and notice.shown)
    assert(bannerCalls == 1 and bufferEvents == 1 and markCalls == 1)

    -- Same guarantee for refreshSpells: failing on announceOutOfMana still delivers ownMana, shareMana, watchedSpell.
    local priest = new(nil, nil, function(_, loaded)
        loaded()
    end)
    local manaWorking = priest.api.Settings.NotifyUpdate
    local seen = {}
    local oomVar = priest.option.settings.announceOutOfMana:GetVariable()
    priest.api.Settings.NotifyUpdate = function(variable)
        if variable == oomVar then error("mana failure", 0) end
        seen[variable] = true
        manaWorking(variable)
    end
    local okSpells, spellErr = pcall(priest.addon.settings.refreshSpells)
    priest.api.Settings.NotifyUpdate = manaWorking
    assert(not okSpells and spellErr == "mana failure")
    for _, key in ipairs({ "ownMana", "shareMana", "watchedSpell" }) do
        assert(seen[priest.option.settings[key]:GetVariable()], key)
    end
end)

-- 4. A successful live change clears any queued failed notification so unchanged refreshes send no extra update.
test("a live setting change clears a prior failed notification retry", function()
    local w = new()
    local working = w.api.Settings.NotifyUpdate
    local openWorld = w.option.settings.openWorld
    w.addon.profile.openWorld = false
    w.api.Settings.NotifyUpdate = function(variable)
        if variable == openWorld:GetVariable() then error("simulated failure", 0) end
        working(variable)
    end
    assert(not pcall(w.addon.settings.refresh))
    w.api.Settings.NotifyUpdate = working
    w:set("openWorld", true)
    local afterLive = openWorld.notifications
    w.addon.settings.refresh()
    assert(openWorld.notifications == afterLive)

    local ownMana = w.option.settings.ownMana
    w.addon.profile.ownMana = false
    w.api.Settings.NotifyUpdate = function(variable)
        if variable == ownMana:GetVariable() then error("simulated failure", 0) end
        working(variable)
    end
    assert(not pcall(w.addon.settings.refresh))
    w.api.Settings.NotifyUpdate = working
    w:set("ownMana", true)
    local afterManaLive = ownMana.notifications
    w.addon.settings.refreshSpells()
    w.addon.settings.refresh()
    assert(ownMana.notifications == afterManaLive)
end)

-- 5. Marker deferral restores on failure/nesting and profile suppression scopes to the selected profile target.
test("marker deferral restores on failure and profile suppression emits nested create or switch targets", function()
    local w = new()
    local markCalls = 0
    local origRuntime = w.addon.runtime.update
    w.addon.partyMarks.update = function() markCalls = markCalls + 1 end
    w.addon.runtime.update = function(key)
        if key == "enabled" then error("runtime boom", 0) end
        origRuntime(key)
    end
    assert(not pcall(w.addon.settings.set, "enabled", false, true))
    assert(markCalls == 0)
    w.addon.runtime.update = origRuntime
    -- Direct setting write bypasses addon.settings.set so a leaked deferMarks = true fails this check.
    w.option.settings.enabled:SetValue(true)
    assert(markCalls == 1)

    -- Nested set without deferMarks runs its own marker update and restores outer deferMarks afterwards.
    local nestedCalls = 0
    w.api.Settings.SetOnValueChangedCallback(w.option.settings.openWorld:GetVariable(), function()
        if nestedCalls == 0 then
            nestedCalls = 1
            w.addon.settings.set("enabled", false)
            assert(markCalls == 2)
            w.option.settings.enabled:SetValue(true)
            assert(markCalls == 2)
        end
    end, {})
    w.addon.settings.set("openWorld", false, true)
    assert(nestedCalls == 1 and markCalls == 2)
    w.option.settings.enabled:SetValue(false)
    assert(markCalls == 3)
    w.option.settings.enabled:SetValue(true)
    assert(markCalls == 4)

    -- Scoped profile suppression: nested create/switch during profileID selection emits the active profile.
    local p, options = w.addon.profiles, w.option.settings
    assert(p.create(1, "Raid"))
    w:set("ready", false)
    assert(p.switch(1))
    local emitted, stage = {}, "create"
    w.api.Settings.SetOnValueChangedCallback(options.profileID:GetVariable(), function(_, _, value)
        emitted[#emitted + 1] = value
    end, {})
    w.api.Settings.SetOnValueChangedCallback(options.ready:GetVariable(), function()
        if stage == "create" then
            stage = "done-create"
            assert(p.create(2, "Nested"))
        elseif stage == "switch" then
            stage = "done-switch"
            assert(p.switch(1))
        end
    end, {})
    w:set("profileID", 2)
    assert(w.addon.character.profileID == 3 and options.profileID:GetValue() == 3)
    local sawThree = false
    for _, v in ipairs(emitted) do if v == 3 then sawThree = true end end
    assert(sawThree, "nested create did not emit active profile 3")

    assert(p.switch(1))
    emitted, stage = {}, "switch"
    w:set("profileID", 2)
    assert(w.addon.character.profileID == 1 and options.profileID:GetValue() == 1)
    local sawOne = false
    for _, v in ipairs(emitted) do if v == 1 then sawOne = true end end
    assert(sawOne, "nested switch did not emit active profile 1")
end)

-- 6. Profile button callbacks use a stable owner so double InitFrame followed by Resetter leaks zero callbacks.
test("profile buttons do not leak a profileID callback when initialized twice before reset", function()
    local w = new()
    local panels = settings.trackTabs(w.api)
    local row = settings.findRow(w.option, "New")
    row:InitFrame({})
    row:InitFrame({})
    assert(#panels == 1)
    row:Resetter()
    assert(not next(w.option.settings.profileID.callbacks))
end)

-- 7. Partial registration failure does not replay full registration on combat exit; combat-deferred retry still works.
test("partial registration failure does not replay after combat while combat-deferred registration still retries",
function()
    local categoryCalls = 0
    local failed = new(nil, nil, function(world, loaded)
        client.recordErrors(world)
        local origCategory = world.api.Settings.RegisterVerticalLayoutCategory
        world.api.Settings.RegisterVerticalLayoutCategory = function(name)
            categoryCalls = categoryCalls + 1
            return origCategory(name)
        end
        world.api.Settings.RegisterAddOnCategory = function() error("partial register failure", 0) end
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
    expect(failed.errors, "partial register failure")
    assert(not failed.addon.settings.category and categoryCalls == 1)
    setCombat(failed, true)
    setCombat(failed, false)
    setCombat(failed, true)
    setCombat(failed, false)
    expect(failed.errors, "partial register failure")
    assert(categoryCalls == 1)

    local deferred = new(nil, nil, function(world, loaded)
        client.recordErrors(world)
        world.combat = true
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", true, false)
    end)
    expect(deferred.errors)
    assert(not deferred.addon.settings.category)
    setCombat(deferred, false)
    expect(deferred.errors)
    assert(deferred.addon.settings.category)
    deferred.api.SlashCmdList.HTP("")
    expect(deferred.openedCategories, deferred.option.id)
end)

-- 8. Damaged profile metadata or profileIDsExhausted prevents resetting profileGeneration to "1".
test("damaged profile metadata or exhausted IDs do not reset profileGeneration back to one", function()
    local cases = {
        { settingsVersion = 130, profileIDsExhausted = true },
        { settingsVersion = 130, profiles = {} },
        { settingsVersion = 130, profiles = "damaged" },
        { settingsVersion = 130, profiles = false },
        { settingsVersion = 130, profilesVersion = false },
    }
    for index, save in ipairs(cases) do
        local alone = client.fromSave(client.copySave(save)).api.HoldThePullDB
        assert(alone.profileGeneration ~= "1", "case " .. index .. " reset profileGeneration without a character")
        local w = client.fromSave(save, nil, nil, { profileID = 2, profileGeneration = "1" })
        local db = w.api.HoldThePullDB
        assert(db.profileGeneration ~= "1", "case " .. index .. " reset profileGeneration to 1")
        assert(w.addon.character.profileID == 1)
        assert(w.addon.profiles.create(1, "New"))
        assert(db.profiles[2].generation ~= "1", "case " .. index .. " reused generation 1")
        local alt = client.fromSave(client.copySave(db), nil, nil, { profileID = 2, profileGeneration = "1" })
        assert(alt.addon.character.profileID == 1, "case " .. index .. " revived deleted generation 1")
    end
    local fresh = client.fromSave({ settingsVersion = 130, ready = false })
    assert(fresh.api.HoldThePullDB.profileGeneration == "1")
end)

-- 9. Invisible Unicode interlinear annotation controls U+FFF9-U+FFFB are rejected while U+FFFC stays allowed.
test("profile names reject Unicode interlinear annotation controls U+FFF9 through U+FFFB while allowing U+FFFC",
function()
    local w = new()
    local p = w.addon.profiles
    for _, hidden in ipairs({ "\239\191\185", "\239\191\186", "\239\191\187" }) do
        assert(not p.create(1, hidden) and not p.create(1, "Raid" .. hidden .. "One"))
    end
    assert(p.create(1, "Obj\239\191\188One"))
    assert(w.api.HoldThePullDB.profiles[2].name == "Obj\239\191\188One")
    for _, hidden in ipairs({ "\239\191\185", "\239\191\186", "\239\191\187" }) do
        assert(not p.rename(2, "Bad" .. hidden .. "Name"))
    end
    local repaired = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        nextProfileID = 3,
        profileGeneration = "5",
        profiles = {
            [1] = { name = "Default", values = {} },
            [2] = { name = "Bad\239\191\185Name", generation = "2", values = {} },
        },
    })
    assert(repaired.api.HoldThePullDB.profiles[2].name == "Profile 1")
end)

-- 10. Clicking the already-selected Settings tab in combat is a quiet no-op.
test("clicking the already-selected Settings tab in combat prints no warning", function()
    local w = new()
    local pages, panels = w.option.pages, settings.trackTabs(w.api)
    setCombat(w, true)
    for index, page in ipairs(pages) do
        local row = {}
        page.layout[1]:InitFrame(row)
        panels[index].tabs[index]:Click()
        page.layout[1]:Resetter(row)
    end
    expect(w.printed)
    expect(w.openedCategories)
    local row = {}
    pages[1].layout[1]:InitFrame(row)
    panels[1].tabs[2]:Click()
    pages[1].layout[1]:Resetter(row)
    expect(w.printed, retryNotice)
    expect(w.openedCategories)
end)

-- 11. Settings refreshes do not suppress unrelated nested setting writes.
test("settings refresh does not suppress unrelated nested setting writes", function()
    local w = new()
    local markCalls, runtimeEnabled = 0, 0
    local origRuntime = w.addon.runtime.update
    w.addon.partyMarks.update = function() markCalls = markCalls + 1 end
    w.addon.runtime.update = function(key)
        if key == "enabled" then runtimeEnabled = runtimeEnabled + 1 end
        origRuntime(key)
    end
    local notice = pausedRow(w)
    local fired = false
    w.api.Settings.SetOnValueChangedCallback(w.option.settings.openWorld:GetVariable(), function()
        if not fired then
            fired = true
            w:set("minimap", false)
            w:set("enabled", false)
        end
    end, {})
    w.addon.profile.openWorld = false
    w.addon.settings.refresh()
    assert(fired and w.api.HoldThePullDB.minimap.hide and runtimeEnabled == 1 and notice.shown)
    assert(markCalls >= 2)

    -- Same during refreshSpells: a nested write to markRaids is applied immediately.
    local spellWorld = new(nil, nil, function(_, loaded)
        loaded()
    end)
    local spellMarks, spellFired = 0, false
    spellWorld.addon.partyMarks.update = function() spellMarks = spellMarks + 1 end
    spellWorld.api.Settings.SetOnValueChangedCallback(spellWorld.option.settings.watchedSpell:GetVariable(), function()
        if not spellFired then
            spellFired = true
            spellWorld:set("markRaids", false)
        end
    end, {})
    spellWorld.addon.settings.refreshSpells()
    assert(spellFired and spellMarks == 1 and not spellWorld.addon.profile.markRaids)
end)

-- 12. Combat-draft flush stops if a listener switches profiles or resets the active profile.
test("combat-draft flush stops on profile switch or reset without overwriting destination or restoring drafts",
function()
    local w = new({ message = "P1 hold.", doneMessage = "P1 done." })
    local p = w.addon.profiles
    assert(p.create(1, "Raid"))
    w:set("message", "Raid hold.")
    w:set("doneMessage", "Raid done.")
    assert(p.switch(1))
    local breakRow = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local doneRow = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    setCombat(w, true)
    breakRow.Editor:SetFocus()
    breakRow.Editor:TypeText("Draft hold.")
    breakRow.Editor:ClearFocus()
    doneRow.Editor:SetFocus()
    doneRow.Editor:TypeText("Draft done.")
    doneRow.Editor:ClearFocus()
    local switched = false
    local function switchOnce()
        if not switched then
            switched = true
            assert(p.switch(2))
        end
    end
    w.api.Settings.SetOnValueChangedCallback(w.option.settings.message:GetVariable(), switchOnce, {})
    w.api.Settings.SetOnValueChangedCallback(w.option.settings.doneMessage:GetVariable(), switchOnce, {})
    setCombat(w, false)
    assert(switched and w.addon.character.profileID == 2)
    assert(w.addon.profile.message == holdPrefix .. "Raid hold." and w.addon.profile.doneMessage == "Raid done.")
    assert(breakRow.Editor:GetText() == "Raid hold." and doneRow.Editor:GetText() == "Raid done.")

    -- Reset during combat-draft flush must not restore discarded drafts over defaults.
    local resetRuns = 0
    for _, tab in ipairs({ "breaks", false }) do
        local resetTab = tab or nil
        resetRuns = resetRuns + 1
        local rw = new({ message = "Custom hold.", doneMessage = "Custom done." })
        local rBreak = settings.createMessageRow(rw.api, settings.findRow(rw.option, "Break Chat Line"))
        local rDone = settings.createMessageRow(rw.api, settings.findRow(rw.option, "Done Chat Line"))
        setCombat(rw, true)
        rBreak.Editor:SetFocus()
        rBreak.Editor:TypeText("Draft hold.")
        rBreak.Editor:ClearFocus()
        rDone.Editor:SetFocus()
        rDone.Editor:TypeText("Draft done.")
        rDone.Editor:ClearFocus()
        local resetDone = false
        local function resetOnce()
            if not resetDone then
                resetDone = true
                assert(rw.addon.profiles.reset(1, resetTab))
            end
        end
        rw.api.Settings.SetOnValueChangedCallback(rw.option.settings.message:GetVariable(), resetOnce, {})
        rw.api.Settings.SetOnValueChangedCallback(rw.option.settings.doneMessage:GetVariable(), resetOnce, {})
        setCombat(rw, false)
        assert(resetDone and rw.addon.profile.message == hold and rw.addon.profile.doneMessage == done)
        assert(rBreak.Editor:GetText() == "eating/drinking." and rDone.Editor:GetText() == done)
    end
    assert(resetRuns == 2)
end)

-- 13. Stale editor notification after a callback profile switch never overwrites the destination profile.
test("stale editor notification after a callback switches profiles never overwrites destination profile", function()
    local w = new({ doneMessage = "P1 done." })
    local p = w.addon.profiles
    assert(p.create(1, "Raid"))
    w:set("doneMessage", "Raid done.")
    assert(p.switch(1))
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    local switched = false
    w.api.Settings.SetOnValueChangedCallback(w.option.settings.doneMessage:GetVariable(), function()
        if not switched then
            switched = true
            assert(p.switch(2))
        end
    end, {})
    row.Editor:SetFocus()
    row.Editor:TypeText("From P1.")
    row.Editor:ClearFocus()
    assert(switched and w.addon.character.profileID == 2)
    assert(row.Editor:GetText() == "Raid done." and w.addon.profile.doneMessage == "Raid done.")
    row.Editor:SetFocus()
    row.Editor:ClearFocus()
    assert(w.addon.profile.doneMessage == "Raid done." and row.Editor:GetText() == "Raid done.")
end)

-- 14. Generation recovery with exhausted IDs and intact profiles does not reuse deleted generations.
test("generation recovery with exhausted IDs never reuses deleted profile identities", function()
    local serverTime = 1000000
    local function timeSetup(world)
        world.api.GetServerTime = function() return serverTime end
    end
    local nines = ("9"):rep(20)
    local deletedGen = "1" .. ("0"):rep(20)
    local w = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        profileIDsExhausted = true,
        nextProfileID = 3,
        profiles = {
            [1] = { name = "Default", values = {} },
            [2] = { name = "Keep", generation = nines, values = {} },
        },
    }, timeSetup)
    assert(w.addon.profiles.create(1, "Replacement") and w.addon.character.profileID == 3)
    local db = w.api.HoldThePullDB
    assert(db.profiles[3].generation ~= deletedGen)
    local altA = client.fromSave(client.copySave(db), timeSetup, nil, {
        profileID = 3, profileGeneration = deletedGen,
    })
    assert(altA.addon.character.profileID == 1)

    -- Repeated loss across increasing timestamps with an intact profile still avoids the deleted generation.
    local savedGen = db.profiles[3].generation
    assert(w.addon.profiles.delete(3))
    local damagedAgain = client.copySave(db)
    damagedAgain.profileGeneration = nil
    serverTime = 1000001
    local w2 = client.fromSave(damagedAgain, timeSetup)
    assert(w2.addon.profiles.create(1, "Third") and w2.addon.character.profileID == 3)
    assert(w2.api.HoldThePullDB.profiles[3].generation ~= savedGen)
    local altB = client.fromSave(client.copySave(w2.api.HoldThePullDB), timeSetup, nil, {
        profileID = 3, profileGeneration = savedGen,
    })
    assert(altB.addon.character.profileID == 1)

    -- Exhausted via intact lastID slot with bare timestamp surviving also avoids bare next timestamp.
    local last = 9007199254740991
    serverTime = 1000002
    local w3 = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        nextProfileID = 2,
        profiles = {
            [1] = { name = "Default", values = {} },
            [last] = { name = "Max", generation = "1000001", values = {} },
        },
    }, timeSetup)
    assert(w3.addon.profiles.create(1, "Reused") and w3.addon.character.profileID == 2)
    assert(w3.api.HoldThePullDB.profiles[2].generation ~= "1000002")
    local altC = client.fromSave(client.copySave(w3.api.HoldThePullDB), timeSetup, nil, {
        profileID = 2, profileGeneration = "1000002",
    })
    assert(altC.addon.character.profileID == 1)
end)

-- 15. Deliberately retyping the original text after an external combat update commits instead of discarding as stale.
test("deliberately retyping original text after an external combat update commits instead of being discarded",
function()
    for _, enterInCombat in ipairs({ true, false }) do
        local w = new({ doneMessage = "Wait here." })
        local setting = w.option.settings.doneMessage
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
        local editor = row.Editor
        editor:SetFocus()
        setCombat(w, true)
        setting:SetValue("Hold a moment.")
        assert(editor:GetText() == "Wait here.")
        editor:TypeText("Wait here")
        editor:TypeText("Wait here.")
        if enterInCombat then
            editor:OnEnterPressed()
            setCombat(w, false)
        else
            setCombat(w, false)
            assert(editor:GetText() == "Wait here.")
            editor:OnEnterPressed()
        end
        assert(setting:GetValue() == "Wait here." and editor:GetText() == "Wait here.")
    end

    -- Contrast: blurring without editing still discards the untouched stale text.
    local untouched = new({ doneMessage = "Wait here." })
    local row = settings.createMessageRow(untouched.api, settings.findRow(untouched.option, "Done Chat Line"))
    row.Editor:SetFocus()
    setCombat(untouched, true)
    untouched.option.settings.doneMessage:SetValue("Hold a moment.")
    row.Editor:ClearFocus()
    setCombat(untouched, false)
    assert(untouched.option.settings.doneMessage:GetValue() == "Hold a moment.")
    assert(row.Editor:GetText() == "Hold a moment.")
end)

-- 16. Action button rows clear incoming pooled anchors (including CENTER) in both Preview/Reset and Restore branches.
test("pooled action button rows clear stale CENTER anchors in both Preview/Reset and Restore layouts", function()
    local w = new()
    local preview = settings.findRow(w.option, "Preview Banner")
    local resetRow = settings.findRow(w.option, resetLabel)
    local restore = settings.findRow(w.option, restoreLabel)
    local row = settings.createButtonRow(w.api, preview)

    for _, item in ipairs({ preview, resetRow, restore }) do
        row.Button:SetPoint("CENTER", row, "CENTER", 0, 0)
        item:InitFrame(row)
        assert(row.Button.CENTER == nil, item:GetName() .. " kept stale CENTER anchor")
        assert(row.Button.LEFT and row.Button.LEFT[1] == (item == restore and row.Text or row))
        row:Release()
    end
end)

-- 17. 50,000-character runs of spaces and nines each finish within half a second.
test("profile name trimming and generation increment handle long runs linearly", function()
    local spaces = (" "):rep(50000)
    local w = new()
    local start = os.clock()
    assert(w.addon.profiles.create(1, spaces .. "Raid" .. spaces))
    assert(w.api.HoldThePullDB.profiles[2].name == "Raid")
    assert(w.addon.profiles.create(2, "A" .. spaces .. "B"))
    assert(w.api.HoldThePullDB.profiles[3].name == "A B")
    assert(os.clock() - start < 0.5)

    local ninesOne = ("9"):rep(50000) .. "1"
    local allNines = ("9"):rep(50000)
    local stamped = "1000000:" .. ninesOne
    for _, case in ipairs({
        { gen = ninesOne, expected = ("9"):rep(50000) .. "2" },
        { gen = allNines, expected = "1" .. ("0"):rep(50000) },
        { gen = stamped, expected = "1000000:" .. ("9"):rep(50000) .. "2" },
    }) do
        local t0 = os.clock()
        local loaded = client.fromSave({
            settingsVersion = 130,
            profilesVersion = 1,
            nextProfileID = 3,
            profileGeneration = case.gen,
            profiles = {
                [1] = { name = "Default", values = {} },
            },
        })
        assert(loaded.addon.profiles.create(1, "Next"))
        assert(loaded.api.HoldThePullDB.profileGeneration == case.expected)
        assert(os.clock() - t0 < 0.5)
    end
    local t0 = os.clock()
    local recovered = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        nextProfileID = 3,
        profiles = {
            [1] = { name = "Default", values = {} },
            [2] = { name = "Existing", generation = "1000000:" .. allNines, values = {} },
        },
    })
    assert(recovered.api.HoldThePullDB.profileGeneration == "1000000:1" .. ("0"):rep(50000))
    assert(os.clock() - t0 < 0.5)
end)

-- 18. Unavailable mana checkbox clicks intercept synchronously while programmatic SetValue still reverts cleanly.
test("unavailable mana checkbox clicks are intercepted without flash, sounds, or deferred revert", function()
    local function findBySetting(option, setting)
        for _, row in ipairs(option.rows) do
            if row.setting == setting then return row end
        end
        error("missing initializer for " .. setting:GetVariable())
    end
    for _, class in ipairs({ "Warrior", "Rogue" }) do
        local w = new(nil, function(world)
            world.api.UnitClass = function() return class, class:upper() end
        end)
        for _, key in ipairs({ "announceOutOfMana", "ownMana", "shareMana" }) do
            local setting, saved = w.option.settings[key], w.addon.profile[key]
            local initializer = findBySetting(w.option, setting)
            local intercept = assert(initializer:GetSettingIntercept(), key)
            assert(intercept(false) == false, key)
            local box = settings.createCheckboxRow(initializer)
            local setValueCalls, origSetValue = 0, setting.SetValue
            function setting:SetValue(value)
                setValueCalls = setValueCalls + 1
                return origSetValue(self, value)
            end
            local before = setting.notifications or 0
            assert(box:Click() == false)
            assert(box.intercepted == 1 and box.checked == false and box.calls == 0 and box.sounds == 0, key)
            assert(setValueCalls == 0 and (setting.notifications or 0) == before, key)
            w:nextFrame()
            assert(box.checked == false and box.calls == 0 and (setting.notifications or 0) == before, key)
            assert(w.addon.profile[key] == saved, key)

            -- Programmatic Settings.SetValue bypasses SetSettingIntercept and still reverts cleanly next frame.
            setting:SetValue(true)
            assert(setValueCalls == 1 and setting:GetValue() == false and w.addon.profile[key] == saved, key)
            assert(box.checked == true and setting.notifications == before + 1, key)
            w:nextFrame()
            assert(box.checked == false and box.calls == 2 and setting.notifications == before + 2, key)
            assert(w.addon.profile[key] == saved, key)
            box:Release()
        end
        assert(not findBySetting(w.option, w.option.settings.ready):GetSettingIntercept())
    end

    -- Available mana checkboxes return false from the intercept and toggle normally on UI clicks.
    local priest = new(nil, function(world)
        world.api.UnitClass = function() return "Priest", "PRIEST" end
    end)
    for _, key in ipairs({ "announceOutOfMana", "ownMana", "shareMana" }) do
        local setting = priest.option.settings[key]
        local box = settings.createCheckboxRow(findBySetting(priest.option, setting))
        assert(box:Click() == true and box.intercepted == 0 and box.checked == false and box.sounds == 1, key)
        assert(priest.addon.profile[key] == false, key)
        assert(box:Click() == true and box.intercepted == 0 and box.checked == true and box.sounds == 2, key)
        assert(priest.addon.profile[key] == true, key)
        box:Release()
    end

    -- Mock enforces Blizzard's non-nil boolean requirement on SetSettingIntercept.
    local badRow = findBySetting(priest.option, priest.option.settings.ready)
    badRow:SetSettingIntercept(function() return nil end)
    local badBox = settings.createCheckboxRow(badRow)
    assert(not pcall(badBox.Click, badBox))
    badBox:Release()
end)

-- 19. Lost account profile metadata with surviving HoldThePullCharDB never resets profileGeneration to "1".
test("lost account profile metadata with surviving character profile fields does not reset generation to one",
function()
    local charCases = {
        { profileID = 2, profileGeneration = "1" },
        { profileID = 2 },
        { profileGeneration = "1" },
    }
    for index, charDB in ipairs(charCases) do
        for _, account in ipairs({ { settingsVersion = 130, ready = false }, false }) do
            local w = client.fromSave(account and client.copySave(account) or nil, nil, nil, client.copySave(charDB))
            local db = w.api.HoldThePullDB
            assert(db.profileGeneration ~= "1" and db.profileGeneration:find("^%d+:1$") ~= nil, index)
            assert(w.addon.character.profileID == 1)
            assert(w.addon.profiles.create(1, "Replacement") and w.addon.character.profileID == 2)
            assert(db.profiles[2].generation ~= "1")
            local alt = client.fromSave(client.copySave(db), nil, nil,
                { profileID = 2, profileGeneration = "1" })
            assert(alt.addon.character.profileID == 1)
        end
    end
    local cleanFlat = client.fromSave({ settingsVersion = 130, ready = false }, nil, nil,
        { enabled = false, watchedSpell = "" })
    assert(cleanFlat.api.HoldThePullDB.profileGeneration == "1")
end)

-- 20. Exhausted IDs with a stale generation counter stamp a fresh epoch instead of recreating deleted identities.
test("exhausted IDs with a stale generation counter stamp a fresh epoch instead of recreating deleted identities",
function()
    local serverTime = 1000000
    local function timeSetup(world)
        world.api.GetServerTime = function() return serverTime end
    end
    local w = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        profileIDsExhausted = true,
        nextProfileID = 3,
        profileGeneration = "1",
        profiles = {
            [1] = { name = "Default", values = {} },
            [2] = { name = "Keep", generation = "1", values = {} },
        },
    }, timeSetup)
    local db = w.api.HoldThePullDB
    assert(db.profileGeneration == "1000000:1")
    assert(w.addon.profiles.create(1, "Replacement") and w.addon.character.profileID == 3)
    assert(db.profiles[3].generation == "1000000:1")
    local alt = client.fromSave(client.copySave(db), timeSetup, nil, { profileID = 3, profileGeneration = "2" })
    assert(alt.addon.character.profileID == 1)

    -- Stale counter with a same-second surviving epoch still advances strictly past every surviving profile.
    local sameSecond = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        profileIDsExhausted = true,
        nextProfileID = 3,
        profileGeneration = "1",
        profiles = {
            [1] = { name = "Default", values = {} },
            [2] = { name = "Keep", generation = "1000000:5", values = {} },
        },
    }, timeSetup)
    assert(sameSecond.api.HoldThePullDB.profileGeneration == "1000000:6")
end)

-- 21. Lost generation counter right before lastID stamps a fresh epoch so subsequent reuse avoids deleted identities.
test("lost generation counter right before lastID stamps a fresh epoch so reuse never revives deleted identities",
function()
    local last, serverTime = 2 ^ 53 - 1, 1000000
    local function timeSetup(world)
        world.api.GetServerTime = function() return serverTime end
    end
    local initial = client.fromSave({
        settingsVersion = 130,
        profilesVersion = 1,
        nextProfileID = 3,
        profileGeneration = "1000002",
        profiles = {
            [1] = { name = "Default", values = {} },
            [2] = { name = "Keep", generation = "1", values = {} },
        },
    }, timeSetup)
    assert(initial.addon.profiles.create(1, "OldThird") and initial.addon.character.profileID == 3)
    local deletedAlt = client.copySave(initial.api.HoldThePullCharDB)
    assert(deletedAlt.profileID == 3 and deletedAlt.profileGeneration == "1000002")
    assert(initial.addon.profiles.delete(3))

    local damaged = client.copySave(initial.api.HoldThePullDB)
    damaged.nextProfileID, damaged.profileGeneration = last, nil
    serverTime = 1000001
    local w = client.fromSave(damaged, timeSetup)
    local db = w.api.HoldThePullDB
    assert(db.profileGeneration == "1000001:1")
    assert(w.addon.profiles.create(1, "Last") and w.addon.character.profileID == last)
    assert(w.addon.profiles.create(last, "Reused") and w.addon.character.profileID == 3)
    assert(db.profiles[3].generation == "1000001:2")
    local returned = client.fromSave(client.copySave(db), timeSetup, nil, deletedAlt)
    assert(returned.addon.character.profileID == 1)

    local secondAlt = client.copySave(w.api.HoldThePullCharDB)
    assert(w.addon.profiles.delete(3))
    local damagedAgain = client.copySave(db)
    damagedAgain.profileGeneration = nil
    serverTime = 1000002
    local w2 = client.fromSave(damagedAgain, timeSetup)
    assert(w2.addon.profiles.create(1, "ReusedAgain") and w2.addon.character.profileID == 3)
    assert(w2.api.HoldThePullDB.profiles[3].generation == "1000002:1")
    local returnedSecond = client.fromSave(client.copySave(w2.api.HoldThePullDB), timeSetup, nil, secondAlt)
    assert(returnedSecond.addon.character.profileID == 1)
end)

-- 22. Direct notification failure during profile switch leaves stale draft uncommittable on focus and blur.
test("failed message notification during profile switch never lets focus and blur commit stale draft text", function()
    -- Combat-draft path: notification fails during profile switch triggered in combat-exit flush.
    local w = new({ message = "P1 hold.", doneMessage = "P1 done." })
    local p = w.addon.profiles
    assert(p.create(1, "Raid"))
    w:set("message", "Raid hold.")
    w:set("doneMessage", "Raid done.")
    assert(p.switch(1))
    local breakRow = settings.createMessageRow(w.api, settings.findRow(w.option, "Break Chat Line"))
    local doneRow = settings.createMessageRow(w.api, settings.findRow(w.option, "Done Chat Line"))
    setCombat(w, true)
    breakRow.Editor:SetFocus()
    breakRow.Editor:TypeText("Combat hold.")
    breakRow.Editor:ClearFocus()
    doneRow.Editor:SetFocus()
    doneRow.Editor:TypeText("Combat done.")
    doneRow.Editor:ClearFocus()
    local msgVar = w.option.settings.message:GetVariable()
    local doneVar = w.option.settings.doneMessage:GetVariable()
    local switched, working = false, w.api.Settings.NotifyUpdate
    local function switchWithBrokenNotify()
        if not switched then
            switched = true
            w.api.Settings.NotifyUpdate = function(variable)
                if variable == msgVar or variable == doneVar then error("notify failed", 0) end
                working(variable)
            end
            assert(not pcall(p.switch, 2))
            w.api.Settings.NotifyUpdate = working
        end
    end
    w.api.Settings.SetOnValueChangedCallback(msgVar, switchWithBrokenNotify, {})
    w.api.Settings.SetOnValueChangedCallback(doneVar, switchWithBrokenNotify, {})
    setCombat(w, false)
    assert(switched and w.addon.character.profileID == 2)
    assert(breakRow.Editor:GetText() == "Combat hold." or doneRow.Editor:GetText() == "Combat done.")
    breakRow.Editor:SetFocus()
    breakRow.Editor:ClearFocus()
    doneRow.Editor:SetFocus()
    doneRow.Editor:ClearFocus()
    assert(w.addon.profile.message == holdPrefix .. "Raid hold." and w.addon.profile.doneMessage == "Raid done.")
    assert(breakRow.Editor:GetText() == "Raid hold." and doneRow.Editor:GetText() == "Raid done.")

    -- Direct switch path: focused draft before switch + failed NotifyUpdate + focus/blur without typing.
    local direct = new({ doneMessage = "P1 done." })
    local dp = direct.addon.profiles
    assert(dp.create(1, "Raid"))
    direct:set("doneMessage", "Raid done.")
    assert(dp.switch(1))
    local row = settings.createMessageRow(direct.api, settings.findRow(direct.option, "Done Chat Line"))
    row.Editor:SetFocus()
    row.Editor:TypeText("Outgoing draft.")
    local directVar, directWorking = direct.option.settings.doneMessage:GetVariable(), direct.api.Settings.NotifyUpdate
    direct.api.Settings.NotifyUpdate = function(variable)
        if variable == directVar then error("notify failed", 0) end
        directWorking(variable)
    end
    assert(not pcall(dp.switch, 2))
    direct.api.Settings.NotifyUpdate = directWorking
    assert(direct.addon.character.profileID == 2 and row.Editor:GetText() == "Outgoing draft.")
    row.Editor:SetFocus()
    assert(direct.addon.readPendingMessage("doneMessage") == nil)
    row.Editor:ClearFocus()
    assert(direct.addon.profile.doneMessage == "Raid done." and row.Editor:GetText() == "Raid done.")

    -- Typing after focusing still commits normally to the destination profile.
    row.Editor:SetFocus()
    row.Editor:TypeText("Updated Raid.")
    row.Editor:ClearFocus()
    assert(direct.addon.profile.doneMessage == "Updated Raid." and row.Editor:GetText() == "Updated Raid.")
end)

test("equal-deadline C_Timer.After callbacks run in deterministic FIFO registration order", function()
    local w = new()
    local order = {}
    for i = 1, 6 do
        w.api.C_Timer.After(1, function() order[#order + 1] = i end)
    end
    w.api.C_Timer.After(0.5, function()
        order[#order + 1] = 0
        w.api.C_Timer.After(0.5, function() order[#order + 1] = 7 end)
    end)
    w.api.C_Timer.After(2, function() order[#order + 1] = 8 end)
    w:advance(2)
    expect(order, 0, 1, 2, 3, 4, 5, 6, 7, 8)

    local frameOrder = {}
    for i = 1, 5 do
        w.api.C_Timer.After(0, function() frameOrder[#frameOrder + 1] = i end)
    end
    w:nextFrame()
    expect(frameOrder, 1, 2, 3, 4, 5)
end)

local function minimapShown(w)
    local button = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    return button ~= nil and button:IsShown() == true
end

-- Combat ends after the addon loads but before startup settles.
local function fightEndsWaiting(world, loaded, reloading)
    world.combat = true
    loaded()
    world:event("PLAYER_LOGIN")
    if reloading then
        world.readGroup = world.api.IsInGroup
        world.api.IsInGroup = function() return secret end
        world:event("PLAYER_ENTERING_WORLD", false, true)
    end
    setCombat(world, false)
    assert(not world.addon.settings.category and not minimapShown(world))
end

test("combat ending before the world loads finishes the setup it delayed", function()
    new(nil, nil, function(world, loaded)
        world.auras = { world:drink() }
        fightEndsWaiting(world, loaded)
        expect(world.chat)
        world:event("PLAYER_ENTERING_WORLD", true, false)
        assert(world.addon.settings.category and minimapShown(world))
        expect(world.chat, "PARTY " .. hold)
        world:nextFrame()
        world:buffs()
        expect(world.chat, "PARTY " .. hold, "PARTY " .. done)
    end)
end)

test("combat ending while a reload waits for its group finishes the setup it delayed", function()
    for _, settledBy in ipairs({ "timer", "CHAT_MSG_ADDON" }) do
        new(nil, nil, function(world, loaded)
            fightEndsWaiting(world, loaded, true)
            world.api.IsInGroup = world.readGroup
            if settledBy == "timer" then
                world:nextFrame()
            else
                world:receive("D3:ab:0", "Lin")
                expect(world.warnings, "Hold the pull, Lin is eating/drinking.")
            end
            assert(world.addon.settings.category and minimapShown(world), settledBy)
        end)
    end
end)

test("combat ending during a conflicting reload route finishes setup on the confirmation timer", function()
    local before = new()
    before:buffs(before:drink(1, 30))
    before:nextFrame()
    before:event("PLAYER_LOGOUT")
    new(client.copySave(before.api.HoldThePullDB), function(world) world.combat = true end, function(world, loaded)
        loaded()
        world:event("PLAYER_LOGIN")
        world:event("PLAYER_ENTERING_WORLD", false, true)
        world.group = nil
        setCombat(world, false)
        assert(world.api.HoldThePullDB.resumeBreak and not world.addon.settings.category)
        world:nextFrame()
        assert(not world.api.HoldThePullDB.resumeBreak)
        assert(world.addon.settings.category and minimapShown(world))
        expect(world.chat)
    end)
end)

test("a new fight before startup settles keeps setup waiting for that fight to end", function()
    for _, reloading in ipairs({ false, true }) do
        new(nil, nil, function(world, loaded)
            fightEndsWaiting(world, loaded, reloading)
            setCombat(world, true)
            if reloading then
                world.api.IsInGroup = world.readGroup
                world:nextFrame()
            else
                world:event("PLAYER_ENTERING_WORLD", true, false)
            end
            assert(not world.addon.settings.category and not minimapShown(world))
            setCombat(world, false)
            assert(world.addon.settings.category and minimapShown(world))
        end)
    end
end)

test("combat cleanup runs once when combat ends during startup and never without a fight", function()
    for _, path in ipairs({ "no fight", "before the world", "settles the reload", "settles after an earlier fight" }) do
        new(nil, nil, function(world, loaded)
            local calls = {}
            countCalls(calls, world.addon.minimap, "afterCombat")
            if path == "no fight" then
                loaded()
                world:event("PLAYER_LOGIN")
                world:event("PLAYER_ENTERING_WORLD", true, false)
            elseif path == "before the world" then
                fightEndsWaiting(world, loaded)
                world:event("PLAYER_ENTERING_WORLD", true, false)
            elseif path == "settles the reload" then
                world.combat = true
                loaded()
                world:event("PLAYER_LOGIN")
                world:event("PLAYER_ENTERING_WORLD", false, true)
                setCombat(world, false)
            else
                fightEndsWaiting(world, loaded, true)
                setCombat(world, true)
                world.api.IsInGroup = world.readGroup
                setCombat(world, false)
            end
            world:nextFrame()
            expect({ calls.afterCombat }, path == "no fight" and 0 or 1)
            assert(world.addon.settings.category and minimapShown(world), path)
        end)
    end
end)

report("Settings and messaging scenarios", 504)
