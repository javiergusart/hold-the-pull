local client = dofile("tests/client.lua")
local settings = dofile("tests/settings-api.lua")
local test, report = client.suite(arg and arg[1])
local assert = client.assert
local new, expect, hold, done, secret = client.new, client.expect, client.hold, client.done, client.secret

local setCombat = client.setCombat

test("the Camelot TOC keeps its interface, title, metadata, and saved variable", function()
    local toc = assert(io.open("HoldThePull/HoldThePull_Camelot.toc"))
    local body = toc:read("*a")
    toc:close()
    assert(body:match("^## Interface: 16001\n"))
    assert(body:match("\n## Title: HoldThePull\n") and body:match("\n## Notes: %S"))
    assert(body:match("\n## Version: 1%.1%.0\n") and body:match("\n## Category: Chat\n"))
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
    local defaults = {}
    for _, setting in pairs(option.settings) do defaults[setting.label] = setting.default end
    local expected, section = {}, nil
    for _, row in ipairs(option.rows) do
        local label = settings.rowName(row)
        if row.kind == "header" then
            section = label
        else
            local default = defaults[label]
            local shown
            if row.buttonText then
                shown = "Button"
            elseif row.kind == "checkbox" then
                shown = default and "On" or "Off"
            elseif row.kind == "slider" then
                shown = row.choices.Right(default)
            elseif row.kind == "dropdown" then
                for _, choice in ipairs(row.choices()) do
                    if choice.id == default then shown = choice.label end
                end
            else
                shown = "`" .. default .. "`"
            end
            expected[#expected + 1] = section .. " | " .. label .. " | " .. assert(shown, label)
        end
    end
    local documented, inTable = {}, false
    for line in io.lines("README.md") do
        if line:match("^| Section | Option | Default |") then
            inTable = true
        elseif inTable then
            if not line:match("^|") then break end
            local group, label, value = line:match("^| ([^|]+) | %*%*(.-)%*%* | (.-) |")
            if group then documented[#documented + 1] = group .. " | " .. label .. " | " .. value end
        end
    end
    expect(documented, unpack(expected))
end)

test("native settings are in their approved sections with their labels and defaults", function()
    local w = new()
    local approved = {
        { "enabled", "Enable HoldThePull", true },
        { "showWhatsNew", "Show What's New", true },
        { "drinks", "Announce When Drinking", true }, { "foods", "Announce When Eating", true },
        { "ready", "Announce When Done", true }, { "chatTime", "Include Time to Full", true },
        { "manaPercent", "Only Announce Below Mana %", 60 }, { "needMana", "Only When Low on a Key Heal", false },
        { "heal", "Key Heal", 0 }, { "partyChat", "Party Chat Line", true }, { "raidChat", "Raid Chat in Raids", true },
        { "raidWarning", "Raid Warning When Lead or Assist", false }, { "message", "Group Chat Line", hold },
        { "doneMessage", "Done Chat Line", done },
        { "interruptedMessage", "Interrupted Chat Line", "Break interrupted, back in the fight." },
        { "sendBanner", "Send Banner to Group", true }, { "showBanners", "Show Banners From Others", true },
        { "bannerCountdown", "Banner Countdown", true }, { "sound", "Play Sound With Banner", true },
        { "dungeons", "Dungeons", true }, { "raids", "Raids", true }, { "openWorld", "Open World", true },
        { "minimap", "Show Minimap Button", true }, { "showCompartment", "Show in Addon Compartment", true },
        { "thankBuffers", "Thank Buffers", false }, { "fortitude", "Show Fortitude Icon", false },
    }
    local option = w.option
    expect(w.registeredCategories, "HoldThePull")
    local names = {}
    for _, row in ipairs(option.rows) do
        names[#names + 1] = row.kind == "header" and "[" .. row.name .. "]" or settings.rowName(row)
    end
    expect(names,
        "[General]", "Enable HoldThePull", "Show What's New",
        "[Announcements]", "Announce When Drinking", "Announce When Eating", "Announce When Done",
        "Include Time to Full", "Only Announce Below Mana %", "Only When Low on a Key Heal", "Key Heal",
        "[Chat]", "Party Chat Line", "Raid Chat in Raids", "Raid Warning When Lead or Assist", "Group Chat Line",
        "Done Chat Line", "Interrupted Chat Line",
        "[Banners]", "Send Banner to Group", "Show Banners From Others", "Banner Countdown", "Play Sound With Banner",
        "Preview Banner", "[Where It's Active]", "Dungeons", "Raids", "Open World",
        "[Access]", "Show Minimap Button", "Show in Addon Compartment",
        "[Extras]", "Thank Buffers", "Show Fortitude Icon")
    local count = 0
    for _ in pairs(option.settings) do count = count + 1 end
    assert(count == #approved)
    for _, expected in ipairs(approved) do
        local key, label, default = unpack(expected)
        local setting = option.settings[key]
        assert(setting and setting.label == label and setting.default == default and setting:GetValue() == default, key)
        local control = settings.findRow(option, label)
        local tooltip = control.tooltip or control.data.tooltip
        assert(type(tooltip) == "string" and tooltip:find("%S"), key)
        if key == "manaPercent" then
            local slider = control.choices
            assert(control.kind == "slider" and slider.min == 0 and slider.max == 100 and slider.step == 5)
            assert(slider.Right(60) == "60%")
            assert(tooltip:lower():find("drinks below this mana", 1, true), tooltip)
        elseif key == "heal" then
            local entries = control.choices()
            assert(control.kind == "dropdown" and #entries == 1 and entries[1].label == "None Selected")
        elseif type(default) == "string" then
            assert(control.template == "HoldThePullMessageControlTemplate")
        else
            assert(control.kind == "checkbox")
        end
    end
    assert(settings.findRow(option, "Preview Banner").buttonText == "Test")
    local notes = settings.findRow(option, "Show What's New").tooltip
    assert(notes:find("/htp whatsnew", 1, true) and notes:find("skips the current version", 1, true)
        and notes:find("next unread update", 1, true))
    assert(settings.findRow(option, "Thank Buffers").tooltip:find("/thank", 1, true))
    local compartment = settings.findRow(option, "Show in Addon Compartment").tooltip
    assert(compartment:find("below the minimap's day/night icon", 1, true)
        and compartment:find("Turning this off takes effect after you reload your UI.", 1, true))
    local fortitude = settings.findRow(option, "Show Fortitude Icon").tooltip
    assert(fortitude:find("Power Word: Fortitude or Prayer of Fortitude", 1, true)
        and fortitude:find("inside the top-right corner", 1, true)
        and fortitude:find("Blizzard raid-style party frame", 1, true)
        and fortitude:find("WoW's buff tooltip, with time left when available.", 1, true)
        and fortitude:find("The icon can stay visible if WoW can't show the tooltip in combat.", 1, true))
end)

test("Key Heal lists sorted spells with readable names and ranks", function()
    local w = new(nil, function(world)
        local spell = world.api.Enum.SpellBookItemType.Spell
        local items = {
            { itemType = spell, spellID = 2061, name = "Flash Heal" },
            { itemType = spell, spellID = 139, name = "Renew", subName = "" },
            { itemType = spell, spellID = 2050, name = "Lesser Heal", subName = "Rank 1" },
            { itemType = spell, spellID = 17, name = "Power Word: Shield", subName = 12 },
            { itemType = spell, spellID = 2054, subName = "Rank 1" },
            { itemType = spell, spellID = 2060, name = 123, subName = "Rank 1" },
        }
        world.api.C_SpellBook = {
            GetNumSpellBookSkillLines = function() return 1 end,
            GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #items } end,
            GetSpellBookItemInfo = function(slot) return items[slot] end,
        }
    end)
    local labels, ids = {}, {}
    for index, entry in ipairs(settings.findRow(w.option, "Key Heal").choices()) do
        labels[index], ids[index] = entry.label, entry.id
    end
    expect(labels, "None Selected", "Flash Heal", "Lesser Heal (Rank 1)", "Power Word: Shield", "Renew")
    expect(ids, 0, 2061, 2050, 17, 139)
end)


test("Key Heal accepts readable spells after nil counts, lines and slots", function()
    local w = new()
    local choices = settings.findRow(w.option, "Key Heal").choices
    local book = w.api.C_SpellBook
    local lineCount
    book.GetNumSpellBookSkillLines = function() return lineCount end
    book.GetSpellBookSkillLineInfo = function(index)
        if index == 2 then return { itemIndexOffset = 0 } end
        if index == 3 then return { numSpellBookItems = 1 } end
        if index == 4 then return { itemIndexOffset = 1, numSpellBookItems = 2 } end
    end
    book.GetSpellBookItemInfo = function(slot, bank)
        assert(bank == 0)
        if slot == 3 then return { itemType = 1, spellID = 139, name = "Renew" } end
    end
    local entries = choices()
    assert(#entries == 1 and entries[1].id == 0)
    lineCount = 4
    entries = choices()
    assert(#entries == 2 and entries[1].id == 0 and entries[2].id == 139 and entries[2].label == "Renew")
end)

local function thankWorld(db, change)
    return new(db, function(w)
        w.roster.target, w.roster.focus = { "Lin" }, { "Paz", "Other" }
        w.playerUnits.target, w.playerUnits.focus = true, true
        if change then change(w) end
    end)
end

local function buffFrom(source, fromPlayerOrPet)
    return { isHelpful = true, sourceUnit = source, isFromPlayerOrPlayerPet = fromPlayerOrPet ~= false }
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
    w:event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 2 } })
    w:event("UNIT_AURA", "target", { addedAuras = { buff } })
    expect(w.emotes)
    addedBuffs(w, buff)
    expect(w.emotes, "THANK Lin")
end)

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
    expect(w.emotes, "THANK Lin")
end)

test("Thank Buffers skips unusable names and addresses a caster by first name and surname", function()
    local w = thankWorld({ thankBuffers = true })
    for _, fields in ipairs({ {}, { "" }, { w.api.UNKNOWNOBJECT }, { secret }, { "Lin", secret } }) do
        w.roster.target = fields
        addedBuffs(w, buffFrom("target"))
    end
    expect(w.emotes)
    w.roster.target = { "Unknown" }
    addedBuffs(w, buffFrom("target"))
    expect(w.emotes, "THANK Unknown")

    w:advance(2)
    w.api.UNKNOWNOBJECT = nil
    addedBuffs(w, buffFrom("focus"))
    expect(w.emotes, "THANK Unknown", "THANK Paz Other")
end)

test("editor applies a custom Hold, saves an open draft on logout, and Reset restores the default", function()
    local w = new()
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Group Chat Line"))
    assert(row.Reset.text == "Reset" and row.Editor.maxBytes == 255)
    row.Editor:SetFocus()
    local fullLine = string.rep("Wait for mana. ", 17)
    row.Editor:TypeText(fullLine)
    local tooltip
    w.api.Settings.InitTooltip = function(_, body) tooltip = body end
    row.tooltipFunc()
    assert(tooltip:sub(-#fullLine) == fullLine and #fullLine == 255)
    row.Editor:TypeText("|cffffffffWait for mana.|r")
    row.Editor:ClearFocus()
    assert(w.api.HoldThePullDB.message == "Wait for mana.", "blur did not save the cleaned draft")
    assert(row.Editor:GetText() == "Wait for mana.")
    w:buffs(w:drink())
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY Wait for mana.", "PARTY " .. done)

    row.Editor:SetFocus()
    row.Editor:TypeText("Wait for the healer.")
    w:set("manaPercent", 45)
    w:set("drinks", false)
    w:event("PLAYER_LOGOUT")

    w = new(w.api.HoldThePullDB, function(clientWorld) clientWorld.reloading = true end)
    row = settings.createMessageRow(w.api, settings.findRow(w.option, "Group Chat Line"))
    assert(row.Editor:GetText() == "Wait for the healer.")
    assert(w.option.settings.manaPercent:GetValue() == 45 and not w.option.settings.drinks:GetValue())
    row.Reset:Click()
    assert(w.api.HoldThePullDB.message == hold, "Reset click did not save the default message")
    assert(row.Editor:GetText() == hold)
    w.option.settings.manaPercent:SetValueToDefault()
    w.option.settings.drinks:SetValueToDefault()
    assert(w.option.settings.manaPercent:GetValue() == 60)
    assert(w.option.settings.drinks:GetValue())
end)

-- Captured on PLAYER_LOGOUT after editing Settings and dragging the minimap button in v1.0.0 (a8832e6).
local v100Save = {
    bannerCountdown = false,
    chatTime = false,
    drinks = true,
    dungeons = false,
    enabled = true,
    foods = false,
    heal = 2061,
    manaPercent = 35,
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
        if key ~= "minimap" and key ~= "showCompartment" and key ~= "onlyGrouped" then
            assert(options[key]:GetValue() == value, key)
        end
    end
    assert(db.onlyGrouped == nil and options.onlyGrouped == nil)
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
        ["Group Chat Line"] = v100Save.message,
        ["Done Chat Line"] = doneText,
        ["Interrupted Chat Line"] = interruptedText,
    }) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, label))
        assert(row.Editor:GetText() == text, label)
    end
end

local function reloadUpgrade(w)
    w:event("PLAYER_LOGOUT")
    return new(client.copySave(w.api.HoldThePullDB), function(world)
        world.reloading, world.insufficient = true, true
    end)
end

test("v1.0.0 upgrade preserves Settings and gives new controls their defaults on repeat load", function()
    local w = new(client.copySave(v100Save), function(world)
        world.group, world.insufficient = nil, true
    end)
    local function checkSettings(world)
        expectUpgradedSettings(world, false, false)
        expectUpgradeChatEditors(world, done, "Break interrupted, back in the fight.")
        assert(settings.findRow(world.option, "Show What's New").kind == "checkbox")
        assert(settings.findRow(world.option, "Show Fortitude Icon").kind == "checkbox")
        assert(world.option.settings.showWhatsNew:GetValue() == true)
        assert(world.option.settings.fortitude:GetValue() == false)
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
    expect(w.chat, "PARTY " .. v100Save.message, "PARTY " .. done)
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
    w:set("fortitude", true)
    w:set("minimap", true)

    w = reloadUpgrade(w)
    expectUpgradedSettings(w, true, false)
    w:set("minimap", false)
    w:set("showCompartment", true)

    w = reloadUpgrade(w)
    expectUpgradedSettings(w, false, true)
    expectUpgradeChatEditors(w, doneText, interruptedText)
    assert(w.option.settings.showWhatsNew:GetValue() == false)
    assert(w.option.settings.fortitude:GetValue() == true)

    w:buffs(w:drink(1, 30))
    w:nextFrame()
    w:buffs()
    w:advance(6)
    w:buffs(w:drink(2, 30))
    w:nextFrame()
    setCombat(w, true)
    w:buffs()
    expect(w.chat, "PARTY " .. v100Save.message, "PARTY " .. doneText,
        "PARTY " .. v100Save.message, "PARTY " .. interruptedText)
end)

test("all three chat editors clean, preview and reset only their own line", function()
    local w = new({ message = "Old Hold", doneMessage = false, interruptedMessage = "|cffffffff|r" })
    local lines = {
        { "Group Chat Line", "Old Hold", hold },
        { "Done Chat Line", done, done },
        { "Interrupted Chat Line", "Break interrupted, back in the fight.", "Break interrupted, back in the fight." },
    }
    local rows = {}
    for i, line in ipairs(lines) do
        local row = settings.createMessageRow(w.api, settings.findRow(w.option, line[1]))
        rows[i] = row
        assert(row.Reset.text == "Reset" and row.Editor.maxBytes == 255 and row.Editor:GetText() == line[2])
        row.Editor:SetFocus()
        row.Editor:TypeText("|cffffffffLine " .. i .. "|r")
        local preview
        w.api.Settings.InitTooltip = function(_, body) preview = body end
        row.tooltipFunc()
        assert(preview:match("\n\nLine " .. i .. "$"))
        row.Editor:ClearFocus()
        assert(row:GetSetting():GetValue() == "Line " .. i)
    end
    for i, row in ipairs(rows) do
        for j = i, #rows do assert(rows[j]:GetSetting():GetValue() == "Line " .. j) end
        row.Reset:Click()
        assert(row.Editor:GetText() == lines[i][3])
        row.Editor:SetFocus()
        row.Editor:TypeText(" |Ticon|t ")
        row.Editor:ClearFocus()
        assert(row:GetSetting():GetValue() == lines[i][3])
    end
end)

test("combat drafts for different chat lines survive logout and save independently", function()
    local w = new()
    local rows = {}
    for i, label in ipairs({ "Group Chat Line", "Done Chat Line", "Interrupted Chat Line" }) do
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
    assert(db.message == "Draft 1" and db.doneMessage == "Draft 2" and db.interruptedMessage == "Draft 3")
    rows[3].Editor:ClearFocus()
    setCombat(w, false)
    for i, row in ipairs(rows) do assert(row.Editor:GetText() == "Draft " .. i) end
    local loaded = new(db)
    for i, key in ipairs({ "message", "doneMessage", "interruptedMessage" }) do
        assert(loaded.option.settings[key]:GetValue() == "Draft " .. i)
    end
end)

test("stray bars preserve adjacent text in the saved and outgoing chat line", function()
    local w = new()
    local editor = settings.createMessageRow(w.api, settings.findRow(w.option, "Group Chat Line")).Editor
    editor:SetFocus()
    editor:TypeText("|cffffffff|Hitem:1|hHello|World|h|r")
    editor:ClearFocus()
    w:buffs(w:drink())
    expect(w.chat, "PARTY HelloWorld")
    assert(editor:GetText() == "HelloWorld" and w.api.HoldThePullDB.message == "HelloWorld")

    local prefix = string.rep("x", 253)
    w = new({ message = prefix .. "|7é" })
    assert(w.api.HoldThePullDB.message == prefix .. "7")
    w:buffs(w:drink(1, 60))
    w:advance(0.5)
    w:power(30)
    w:advance(1)
    w:power(35)
    expect(w.chat, "PARTY " .. prefix .. "7")
end)

test("combat UI previews the saved chat line and current or pending drafts on hover", function()
    local w = new({ message = "Wait here." })
    local initializer = settings.findRow(w.option, "Group Chat Line")
    local function expectPreview(row, message)
        local tooltip
        w.api.Settings.InitTooltip = function(_, body) tooltip = body end
        row.tooltipFunc()
        expect({ tooltip }, initializer.data.tooltip .. "\n\n" .. message)
    end

    local recycled = settings.createMessageRow(w.api, initializer)
    recycled:Release()
    w:set("message", "Wait for mana.")
    setCombat(w, true)
    local fresh = settings.createMessageRow(w.api, initializer)
    expectPreview(fresh, "Wait for mana.")
    fresh:Release()

    recycled:Init(initializer)
    recycled.Editor:SetFocus()
    expectPreview(recycled, "Wait for mana.")
    recycled.Editor:TypeText("|cffffffffWait for the healer.|r")
    expectPreview(recycled, "Wait for the healer.")
    recycled:Release()

    fresh:Init(initializer)
    expectPreview(fresh, "Wait for the healer.")
    setCombat(w, false)
    expectPreview(fresh, "Wait for the healer.")
end)

test("combat UI ignores Reset and saves a blurred chat draft once after combat", function()
    local w = new({ message = "Wait here." })
    local setting = w.option.settings.message
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Group Chat Line"))
    local editor = row.Editor
    local writes = editor.textWrites
    local draft = "|cffffffffWait for mana.|r"
    editor:SetFocus()
    setCombat(w, true)
    editor:TypeText(draft)
    row.Reset:Click()
    assert(editor.focused and editor:GetText() == draft)
    assert(setting:GetValue() == "Wait here." and not setting.notifications)

    editor:ClearFocus()
    assert(not editor.focused and editor:GetText() == draft and editor.textWrites == writes)
    assert(setting:GetValue() == "Wait here." and not setting.notifications)

    setCombat(w, false)
    assert(setting:GetValue() == "Wait for mana." and setting.notifications == 1)
    assert(editor:GetText() == "Wait for mana." and editor.textWrites == writes + 1)
    setCombat(w, true)
    setCombat(w, false)
    assert(setting:GetValue() == "Wait for mana." and setting.notifications == 1)
    assert(editor:GetText() == "Wait for mana." and editor.textWrites == writes + 1)

    row.Reset:Click()
    assert(setting:GetValue() == hold and setting.notifications == 2)
    assert(editor:GetText() == hold)
end)

test("combat UI preserves an active chat draft when the setting changes", function()
    local w = new({ message = "Wait here." })
    local setting = w.option.settings.message
    local row = settings.createMessageRow(w.api, settings.findRow(w.option, "Group Chat Line"))
    local editor = row.Editor
    local writes = editor.textWrites
    editor:SetFocus()
    setCombat(w, true)
    setting:SetValue("Hold a moment.")
    assert(editor.focused and editor:GetText() == "Wait here." and editor.textWrites == writes)

    editor:TypeText("Wait for the healer.")
    setCombat(w, false)
    assert(editor.focused and editor:GetText() == "Wait for the healer." and editor.textWrites == writes)
    assert(setting:GetValue() == "Hold a moment." and setting.notifications == 1)

    editor:ClearFocus()
    assert(setting:GetValue() == "Wait for the healer." and setting.notifications == 2)
    assert(editor:GetText() == "Wait for the healer." and editor.textWrites == writes + 1)
end)

test("solo slash and Settings previews use the raid-warning color with Open World off", function()
    local red, green, blue = 0.13, 0.42, 0.88
    local w = new({ openWorld = false }, function(world)
        world.group = nil
        world.api.ChatTypeInfo = { RAID_WARNING = { r = red, g = green, b = blue } }
        world.api.RaidWarningUtil.AddMessage = function(message, color)
            expect({ color.r, color.g, color.b }, red, green, blue)
            world.warnings[#world.warnings + 1] = message
        end
    end)
    w.api.SlashCmdList.HTP("test")
    settings.findRow(w.option, "Preview Banner").buttonClick()
    expect(w.warnings, "Hold the pull. Mira is eating/drinking.", "Hold the pull. Mira is eating/drinking.")
    expect(w.sounds, 8959, 8959)
    expect(w.chat)
    expect(w.markers)
    expect(w.printed)
end)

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
    assert(w.option.settings.enabled:GetValue() == false)
    w:set("showCompartment", true)
    w:set("showCompartment", true)
    assert(#entries == 1 and entries[1] == entry)
    entry.func(nil, { buttonName = "LeftButton" }, menu)
    expect(w.openedCategories, w.option.id, w.option.id, w.option.id)
    slash("help")
    slash("toggle")
    assert(w.option.settings.enabled:GetValue() == true)
    expect(w.printed, "[HoldThePull] New alerts are off.",
        "[HoldThePull] - /htp opens Settings.\n- /htp test previews the Hold banner on your screen."
            .. "\n- /htp toggle turns new alerts on or off. A break you already announced can still send its finish."
            .. "\n- /htp whatsnew opens What's New."
            .. "\n- /htp help lists these commands. You can also use /holdthepull.",
        "[HoldThePull] New alerts are on.")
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
    local w = new({ chatTime = false, bannerCountdown = false })
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    local click = icon:GetScript("OnClick")
    local entry = w.api.AddonCompartmentFrame.registeredAddons[1]
    click(icon, "LeftButton")
    expect(w.openedCategories, w.option.id)
    entry.func(nil, { buttonName = "LeftButton" })
    expect(w.openedCategories, w.option.id, w.option.id)
    expect(w.printed)

    click(icon, "RightButton")
    assert(w.option.settings.enabled:GetValue() == false)
    w:buffs(w:drink())
    w:power(100)
    w:buffs()
    w:advance(6)
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
    expect(w.sounds)
    expect(w.printed, "[HoldThePull] New alerts are off.")

    click(icon, "RightButton")
    assert(w.option.settings.enabled:GetValue() == true)
    expect(w.openedCategories, w.option.id, w.option.id)
    w:power(25)
    w:buffs(w:drink(2))
    w:nextFrame()
    w:buffs()
    expect(w.chat, "PARTY " .. hold, "PARTY " .. done)
    assert(#w.markers == 1 and w.markers[1]:match("^PARTY D3:%x+:0$"))
end)

test("muted Settings and slash previews show local banners without sound", function()
    local w = new({ sound = false })
    local warning = "Hold the pull. Mira is eating/drinking."
    settings.findRow(w.option, "Preview Banner").buttonClick()
    expect(w.warnings, warning)
    w.api.SlashCmdList.HTP("test")
    expect(w.warnings, warning, warning)
    expect(w.sounds)
    expect(w.chat)
    expect(w.markers)
    expect(w.printed)
end)

test("selected Key Heal, minimap position and shortcut visibility persist after reload and logout", function()
    local function start(db, reloading)
        return new(db, function(w)
            w.reloading = reloading
            local book = w.api.C_SpellBook
            local spell = w.api.Enum.SpellBookItemType.Spell
            book.GetNumSpellBookSkillLines = function() return 1 end
            book.GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 1 } end
            book.GetSpellBookItemInfo = function() return { itemType = spell, spellID = 2061, name = "Flash Heal" } end
        end)
    end

    local w = start()
    local choice = settings.findRow(w.option, "Key Heal").choices()[2]
    w:set("heal", choice.id)
    local icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnUpdate")(icon)
    icon:GetScript("OnDragStop")(icon)
    w:set("minimap", false)
    w:event("PLAYER_LOGOUT")

    w = start(w.api.HoldThePullDB, true)
    icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(w.option.settings.heal:GetValue() == 2061)
    assert(w.api.HoldThePullDB.minimap.minimapPos == 90)
    assert(not icon:IsShown() and #w.api.AddonCompartmentFrame.registeredAddons == 1)

    w:set("minimap", true)
    w:set("showCompartment", false)
    w:event("PLAYER_LOGOUT")

    w = start(w.api.HoldThePullDB, true)
    icon = w.api.LibStub("LibDBIcon-1.0"):GetMinimapButton("HoldThePull")
    assert(w.option.settings.heal:GetValue() == 2061)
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
    expect(w.printed)

    setCombat(w, false)
    local option = w.option
    assert(option.settings.enabled:GetValue() == false and db.enabled == false)
    expect(w.registeredCategories, "HoldThePull")
    expect(w.openedCategories, option.id)
    expect(w.warnings, "Hold the pull. Mira is eating/drinking.")
    expect(w.sounds, 8959)
    expect(w.printed, "[HoldThePull] New alerts are off.")

    setCombat(w, true)
    setCombat(w, false)
    assert(w.option == option and db.enabled == false)
    expect(w.registeredCategories, "HoldThePull")
    expect(w.openedCategories, option.id)
    expect(w.warnings, "Hold the pull. Mira is eating/drinking.")
    expect(w.sounds, 8959)
    expect(w.printed, "[HoldThePull] New alerts are off.")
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

test("a picked heal uses only insufficientPower and an empty selection stays quiet", function()
    local w = new({ needMana = true })
    w.insufficient = true
    w:buffs(w:drink())
    expect(w.chat)
    w:set("heal", 2061)
    w.api.C_Spell.IsSpellUsable = function(id)
        assert(id == 2061)
        return false, w.insufficient
    end
    w.insufficient = false
    w:buffs(w:drink())
    expect(w.chat)
    w.insufficient = true
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. hold)
end)

local zoneCases = { { "party", "dungeons", "PARTY" }, { "raid", "raids", "RAID" },
    { "none", "openWorld", "PARTY" } }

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
    w:receive("D3:a1:5", "Lin")
    expect(w.chat)
    expect(w.markers)
    expect(w.warnings)
end)

for _, row in ipairs(zoneCases) do
    local zone, toggle, channel = unpack(row)
    test("zone " .. toggle .. " gates outgoing chat Hold and Done", function()
        local w = new({ sendBanner = false, chatTime = false }, function(world)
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
        expect(w.chat, channel .. " " .. hold, channel .. " " .. done)
        expect(w.markers)
        expect(w.printed)
    end)

    test("zone " .. toggle .. " gates outgoing banners and keeps the matched Done", function()
        local function location(world) world.zone, world.group = zone, channel end
        local sender = new({ partyChat = false, raidChat = false, bannerCountdown = false }, location)
        local peer = new(nil, location)
        sender:set(toggle, false)
        sender:buffs(sender:drink(11))
        sender:buffs()
        expect(sender.markers)

        sender:set(toggle, true)
        sender:buffs(sender:drink(12))
        local id = assert(sender.markers[1] and sender.markers[1]:match("^" .. channel .. " D3:(%x+):0$"))
        local start = "D3:" .. id .. ":0"
        local warning = "Hold the pull. Lin is eating/drinking."
        peer:receive(start, "Lin")
        expect(peer.warnings, warning)
        expect(peer.sounds, 8959)

        sender:nextFrame()
        sender:set(toggle, false)
        sender:buffs()
        sender:advance(10)
        expect(sender.markers, channel .. " " .. start)

        sender:set(toggle, true)
        sender:nextFrame()
        local finish = "F1:" .. id
        expect(sender.markers, channel .. " " .. start, channel .. " " .. finish)
        peer:receive(finish, "Lin")
        peer:receive(finish, "Lin")
        expect(peer.warnings, warning, done)
        expect(peer.sounds, 8959)
        expect(sender.chat)
        expect(sender.printed)
    end)
end

test("turning new alerts off by slash command still lets an announced break finish", function()
    local w = new({ chatTime = false, sendBanner = false })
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

test("a queued native Done waits through a disabled destination and reload", function()
    local function officer(w)
        w.zone, w.group, w.leader = "raid", "RAID", true
    end
    local w = new({ openWorld = false, raidChat = false, raidWarning = true, sendBanner = false }, officer)
    w:set("raids", false)
    w:buffs(w:drink(11))
    w:buffs()
    expect(w.chat)
    w:set("raids", true)
    w:buffs(w:drink())
    w:advance(1)
    w:buffs()
    expect(w.chat, "RAID_WARNING " .. hold)
    w:event("PLAYER_LEAVING_WORLD")
    w:event("LOADING_SCREEN_ENABLED")
    w.zone = "none"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:event("LOADING_SCREEN_DISABLED")
    w:advance(8)
    expect(w.chat, "RAID_WARNING " .. hold)
    w:event("PLAYER_LOGOUT")

    w = new(w.api.HoldThePullDB, function(world)
        officer(world)
        world.zone, world.reloading, world.serverNow = "none", true, w.serverNow
    end)
    expect(w.chat)
    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "raid"
    w:event("PLAYER_ENTERING_WORLD", false, false)
    w:advance(8)
    expect(w.chat, "RAID_WARNING " .. done)
    expect(w.markers)
    expect(w.sounds)
end)

test("a suspended Done waits for an enabled zone and the party that heard Hold", function()
    local w = new({ dungeons = false, partyChat = false, bannerCountdown = false })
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
    expect(w.markers, start, "PARTY F1:" .. id)
    w:advance(10)
    expect(w.markers, start, "PARTY F1:" .. id)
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

for _, phase in ipairs({ "active", "pending" }) do
    for _, roster in ipairs({ "solo", "home", "home after unnamed Hold", "home on health update" }) do
        test(("instance party %s roster before named departure with %s Done"):format(roster, phase), function()
            local w = new({ chatTime = false, bannerCountdown = false }, instanceParty)
            local first = "INSTANCE_CHAT " .. hold
            if roster ~= "home after unnamed Hold" then w:event("GROUP_JOINED", 2, "A") end
            w:buffs(w:drink(1, 30))
            expect(w.chat, first)
            w:nextFrame()
            if phase == "pending" then
                w.locked = true
                w:buffs()
            end
            w.group = roster ~= "solo" and "PARTY" or nil
            if roster == "home on health update" then w:event("UNIT_HEALTH", "player")
            else w:event("GROUP_ROSTER_UPDATE") end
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
                local w = new({ chatTime = false, bannerCountdown = false }, instanceParty)
                w:event("GROUP_JOINED", 2, "A")
                w:buffs(w:drink(1, 30))
                expect(w.chat, "INSTANCE_CHAT " .. hold)
                w:nextFrame()
                if phase == "pending" then
                    w.locked = true
                    w:buffs()
                end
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
                if path ~= "live" then expect(w.chat, "INSTANCE_CHAT " .. done)
                else expect(w.chat, "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done) end
            end)
    end

    test("instance party replacement discards " .. phase .. " Done", function()
        local w = new({ chatTime = false, bannerCountdown = false }, instanceParty)
        local first, last = "INSTANCE_CHAT " .. hold, "INSTANCE_CHAT " .. done
        w:event("GROUP_JOINED", 2, "A")
        w:buffs(w:drink(1, 30))
        expect(w.chat, first)
        w:nextFrame()
        if phase == "pending" then
            w.locked = true
            w:buffs()
        end
        w.group = nil
        w:event("GROUP_LEFT", 2, "A")
        w:buffs()
        instanceParty(w)
        w.locked = false
        w:event("GROUP_JOINED", 2, "B")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, first)

        w:power(25)
        w:buffs(w:drink(2, 30))
        w:event("GROUP_LEFT", 2, "A")
        expect(w.chat, first, first)
        w:nextFrame()
        w:buffs()
        expect(w.chat, first, first, last)
    end)

    for _, party in ipairs({ "A", "B" }) do
        test("instance party " .. party .. " at reload with " .. phase .. " Done", function()
            local w = new({ chatTime = false, bannerCountdown = false }, instanceParty, function(world, loaded)
                world:event("GROUP_FORMED", 2, "A")
                loaded()
                world:event("PLAYER_ENTERING_WORLD", true, false)
            end)
            w:buffs(w:drink(1, 30))
            expect(w.chat, "INSTANCE_CHAT " .. hold)
            if phase == "pending" then
                w.locked = true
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

test("instance party departure survives reload until its original party returns in an enabled zone", function()
    local w = new({ chatTime = false, bannerCountdown = false }, instanceParty)
    w:event("GROUP_JOINED", 2, "A")
    w:buffs(w:drink())
    expect(w.chat, "INSTANCE_CHAT " .. hold)
    w:nextFrame()
    w.group = nil
    w:event("GROUP_LEFT", 2, "A")
    w:buffs()
    w:set("dungeons", false)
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
    expect(w.chat, "INSTANCE_CHAT " .. done)
end)

for _, path in ipairs({ "live", "after reload" }) do
    test("a home party's finished drink preserves the named instance party's Done " .. path, function()
        local w = new({ chatTime = false, bannerCountdown = false, sendBanner = false }, instanceParty)
        local lines = { "INSTANCE_CHAT " .. hold }
        w:event("GROUP_JOINED", 2, "Instance-I")
        w:buffs(w:drink(1, 30))
        expect(w.chat, unpack(lines))
        w:nextFrame()
        w.locked = true
        w:buffs()
        w.group = nil
        w:event("GROUP_LEFT", 2, "Instance-I")
        w.group, w.zone, w.locked = "PARTY", "none", false
        w:event("GROUP_JOINED", 1, "Home-H")
        w:event("GROUP_ROSTER_UPDATE")
        expect(w.chat, unpack(lines))

        w:buffs(w:drink(2, 30))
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
        w:advance(6)
        expect(w.chat, unpack(lines))
        w.group = nil
        w:event("GROUP_LEFT", 2, "Instance-X")
        instanceParty(w)
        w:event("GROUP_JOINED", 2, "Instance-I")
        lines[#lines + 1] = "INSTANCE_CHAT " .. done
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
    for _, startup in ipairs({ "live", "LWR", "LRW", "WLR", "WRL", "RLW", "RWL" }) do
        for _, first in ipairs({ "UNIT_AURA", "UNIT_POWER_UPDATE" }) do
            test(("instance drink preserves the named home Done (%s, %s, %s)"):format(home, startup, first), function()
                local db = { chatTime = false, bannerCountdown = false, sendBanner = false }
                local w = new(db, function(world) world.group = home end)
                w:event("GROUP_JOINED", 1, "Home-A")
                w:buffs(w:drink(1, 30))
                local expected = { home .. " " .. hold }
                expect(w.chat, unpack(expected))
                w:nextFrame()

                w.group, w.zone = "INSTANCE_CHAT", "party"
                w:event("GROUP_ROSTER_UPDATE")
                expect(w.chat, unpack(expected))
                w:buffs()
                expect(w.chat, unpack(expected))
                if startup ~= "live" then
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

                w.mana = 80
                if first == "UNIT_AURA" then
                    w:buffs(w:drink(2, 30))
                    w:power(25)
                else
                    w:power(25)
                    w:buffs(w:drink(2, 30))
                end
                expected[#expected + 1] = "INSTANCE_CHAT " .. hold
                expect(w.chat, unpack(expected))
                w:nextFrame()
                w:buffs()
                expected[#expected + 1] = "INSTANCE_CHAT " .. done
                expect(w.chat, unpack(expected))

                w.group, w.zone = home, "none"
                w:event("GROUP_JOINED", 1, "Home-A")
                w:event("GROUP_ROSTER_UPDATE")
                w:advance(4)
                expected[#expected + 1] = home .. " " .. done
                expect(w.chat, unpack(expected))
                expect(w.markers)
                assert(w.blockedCalls == 0)
            end)
        end
    end
end

for _, home in ipairs({ "PARTY", "RAID" }) do
    for _, returnPath in ipairs({
        { suffix = "", overlap = true },
        { suffix = " after unlock in overlap", overlap = true, locked = true },
        { suffix = " after unlock outside overlap", locked = true },
    }) do
        test(home .. " return waits for the instance drink to finish" .. returnPath.suffix, function()
            local w = new({ chatTime = false, bannerCountdown = false, sendBanner = false }, function(world)
                world.group = home
            end)
            local homeHold, homeDone = home .. " " .. hold, home .. " " .. done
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
            expect(w.chat, homeHold, instanceHold, homeDone)
            w:advance(30)
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, homeHold, instanceHold, homeDone)

            w.group, w.zone = "INSTANCE_CHAT", "party"
            if not returnPath.overlap then w:event("GROUP_JOINED", 2, "Instance-A") end
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, homeHold, instanceHold, homeDone, instanceDone)
            w:event("GROUP_ROSTER_UPDATE")
            expect(w.chat, homeHold, instanceHold, homeDone, instanceDone)
            assert(w.blockedCalls == 0)
        end)
    end

    test(home .. " instance drink before the roster event preserves the named home Done", function()
        local w = new({ chatTime = false, bannerCountdown = false, sendBanner = false }, function(world)
            world.group = home
        end)
        w:event("GROUP_JOINED", 1, "Home-A")
        w:buffs(w:drink(1, 30))
        w.locked = true
        w:nextFrame()
        w:buffs()
        local expected = { home .. " " .. hold }
        expect(w.chat, unpack(expected))

        w.group, w.zone, w.locked = "INSTANCE_CHAT", "party", false
        w:power(25)
        w:buffs(w:drink(2, 30))
        expected[#expected + 1] = "INSTANCE_CHAT " .. hold
        expect(w.chat, unpack(expected))
        w:nextFrame()
        w:event("GROUP_ROSTER_UPDATE")
        w:buffs()
        expected[#expected + 1] = "INSTANCE_CHAT " .. done
        expect(w.chat, unpack(expected))

        w.group, w.zone = home, "none"
        w:event("GROUP_JOINED", 1, "Home-A")
        w:event("GROUP_ROSTER_UPDATE")
        expected[#expected + 1] = home .. " " .. done
        expect(w.chat, unpack(expected))
        assert(w.blockedCalls == 0)
    end)
end

local function categoryClient(home, instance)
    return new(nil, function(w)
        w.group = home or (instance and "INSTANCE_CHAT")
        local groups = { [1] = home, [2] = instance }
        w.api.IsInGroup = function(category) return groups[category or 1] ~= nil end
        w.api.IsInRaid = function(category) return groups[category or 1] == "RAID" end
        w.api.GetNumGroupMembers = function(category)
            assert(category == 1 or category == 2, "missing roster category")
            return groups[category] == "RAID" and 12 or groups[category] and 2 or 0
        end
    end)
end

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

test("overlap does not use numbered unit tokens to identify a home sender", function()
    for _, channel in ipairs({ "PARTY", "RAID" }) do
        local w = categoryClient(channel, channel)
        local fullName = w.api.GetUnitName
        w.api.GetUnitName = function(unit)
            assert(unit == "player", "uncategorized unit used for HOME identity")
            return fullName(unit)
        end
        w.addon.channels.observeRoster(channel)
        w:receive("D3:a1:0", "Lin", channel)
        w:receive("D3:a2:0", "LIN", channel)
        expect(w.warnings)
        expect(w.sounds)
    end
end)

test("the lead-or-assist setting falls back to ordinary raid chat for members", function()
    for _, rank in ipairs({ "leader", "assist", "member" }) do
        local w = new({ raidWarning = true }, function(clientWorld)
            clientWorld.group, clientWorld[rank] = "RAID", true
        end)
        w:buffs(w:drink())
        w:nextFrame()
        w:buffs()
        local route = rank == "member" and "RAID" or "RAID_WARNING"
        expect(w.chat, route .. " " .. hold, "RAID " .. done)
        assert(#w.markers == (rank == "member" and 1 or 0))
    end
    local w = new({ raidWarning = true }, function(clientWorld) clientWorld.leader = true end)
    w:buffs(w:drink())
    expect(w.chat, "PARTY " .. hold)
end)

test("native Hold gets one Done after the warning cooldown when raid chat is off", function()
    local db = { raidChat = false, raidWarning = true, chatTime = false, bannerCountdown = false }
    local w = new(db, function(clientWorld)
        clientWorld.group, clientWorld.leader = "RAID", true
    end)
    w:buffs(w:drink(1, 30))
    w:advance(1)
    w:power(100)
    w:advance(3.9)
    expect(w.chat, "RAID_WARNING " .. hold)
    w:advance(0.1)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    w:buffs()
    w:advance(8)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.markers)
    expect(w.sounds)
end)

test("a new drink cancels the queued native Done and uses the next warning slot for Hold", function()
    local w = new({ raidChat = false, raidWarning = true, sendBanner = false }, function(clientWorld)
        clientWorld.group, clientWorld.assist = "RAID", true
    end)
    w:buffs(w:drink())
    w:advance(1)
    w:event("PLAYER_STARTED_MOVING")
    w:buffs()
    w:advance(1)
    w:buffs(w:drink(7))
    w:advance(2.75)
    expect(w.chat, "RAID_WARNING " .. hold)
    w:advance(0.25)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. hold)
    w:advance(4.75)
    w:buffs()
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. hold)
    w:advance(0.25)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.markers)
end)

test("a blocked native-only Hold retries when its route opens", function()
    local w = new({ raidChat = false, raidWarning = true, sendBanner = false }, function(clientWorld)
        clientWorld.group, clientWorld.assist, clientWorld.locked = "RAID", true, true
    end)
    w:buffs(w:drink())
    w:advance(0.5)
    expect(w.chat)
    assert(w.blockedCalls == 0)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "RAID_WARNING " .. hold)
    expect(w.markers)
end)

test("reload retains an outstanding native Done and the latest warning cooldown", function()
    local w = new({ raidChat = false, raidWarning = true }, function(clientWorld)
        clientWorld.group, clientWorld.leader = "RAID", true
        clientWorld.now = 1000
    end)
    w:buffs(w:drink())
    w:advance(2)
    w:event("CHAT_MSG_RAID_WARNING", "Pulling.")
    w:buffs()
    w:event("PLAYER_LOGOUT")
    expect(w.chat, "RAID_WARNING " .. hold)

    local reloadServerNow = w.serverNow + 1
    w = new(w.api.HoldThePullDB, function(clientWorld)
        clientWorld.group, clientWorld.leader = "RAID", true
        clientWorld.serverNow, clientWorld.reloading = reloadServerNow, true
    end)
    w:advance(3)
    expect(w.chat)
    w:advance(1)
    expect(w.chat, "RAID_WARNING " .. done)
    expect(w.markers)
end)

test("the incoming raid warning cooldown survives reload without an active break", function()
    local function officer(w) w.group, w.assist = "RAID", true end
    local w = new({ raidWarning = true, sendBanner = false }, officer)
    w.now = 1000
    w:event("CHAT_MSG_RAID_WARNING", "Pulling.")
    w:advance(1)
    w:event("PLAYER_LOGOUT")

    local reloadServerNow = w.serverNow + 1
    w = new(w.api.HoldThePullDB, function(reloaded)
        officer(reloaded)
        reloaded.now, reloaded.serverNow, reloaded.reloading = 50000, reloadServerNow, true
    end)
    w:buffs(w:drink())
    expect(w.chat, "RAID " .. hold)
    w:nextFrame()
    w:buffs()
    expect(w.chat, "RAID " .. hold, "RAID " .. done)
end)

test("reload accepts only recent server-clock warnings", function()
    for _, row in ipairs({
        { 998, true, "RAID" }, { 998, false, "RAID_WARNING" }, { 995, true, "RAID_WARNING" },
        { 994, true, "RAID_WARNING" }, { 1001, true, "RAID_WARNING" }, { -1, true, "RAID_WARNING" },
        { secret, true, "RAID_WARNING" }, { "999", true, "RAID_WARNING" },
        { math.huge, true, "RAID_WARNING" }, { 0 / 0, true, "RAID_WARNING" },
    }) do
        local timestamp, reloading, route = unpack(row)
        local db = { raidWarning = true, sendBanner = false, lastRaidWarningServerAt = timestamp }
        local w = new(db, function(clientWorld)
            clientWorld.group, clientWorld.leader = "RAID", true
            clientWorld.serverNow, clientWorld.reloading = 1000, reloading
        end)
        w:buffs(w:drink())
        expect(w.chat, route .. " " .. hold)
    end
end)

test("legacy warning timestamps expire on upgrade while proven native delivery resumes", function()
    local db = { raidChat = false, raidWarning = true, midBreak = { phase = "active", channel = "RAID" },
        midDrinkChannels = { RAID = true }, midDrinkWarning = "native", lastRaidWarningAt = 999,
        alertDedup = { warningAt = 999 } }
    local w = new(db, function(reloaded)
        reloaded.group, reloaded.leader = "RAID", true
        reloaded.now, reloaded.serverNow, reloaded.reloading = 1000, 1000, true
    end)
    w:nextFrame()
    expect(w.chat, "RAID_WARNING " .. done)
    assert(db.lastRaidWarningAt == nil and db.alertDedup == nil)
end)

test("native Done waits for the matching raid and the lead-or-assist setting", function()
    local w = new({ raidChat = false, raidWarning = true, partyChat = false }, function(clientWorld)
        clientWorld.group, clientWorld.leader = "RAID", true
    end)
    w:event("GROUP_JOINED", 1, "original-raid")
    w:buffs(w:drink())
    w.leader = false
    w:nextFrame()
    w:buffs()
    w:advance(8)
    expect(w.chat, "RAID_WARNING " .. hold)
    w.group, w.assist = "PARTY", true
    w:event("GROUP_ROSTER_UPDATE")
    w.group = "INSTANCE_CHAT"
    w:event("GROUP_ROSTER_UPDATE")
    w:set("raidWarning", false)
    w.group = "RAID"
    w:event("GROUP_JOINED", 1, "original-raid")
    w:event("GROUP_ROSTER_UPDATE")
    expect(w.chat, "RAID_WARNING " .. hold)
    assert(w.blockedCalls == 0)
    w:set("raidWarning", true)
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.markers)
end)

test("native Done retries a lock after waiting out another raid warning", function()
    local w = new({ raidChat = false, raidWarning = true }, function(clientWorld)
        clientWorld.group, clientWorld.assist = "RAID", true
    end)
    w:buffs(w:drink())
    w:advance(3)
    w:event("CHAT_MSG_RAID_WARNING", "Pulling.")
    w.locked = true
    w:buffs()
    w:advance(5)
    expect(w.chat, "RAID_WARNING " .. hold)
    assert(w.blockedCalls == 0)
    w.locked = false
    w:event("ADDON_RESTRICTION_STATE_CHANGED")
    expect(w.chat, "RAID_WARNING " .. hold, "RAID_WARNING " .. done)
    expect(w.markers)
end)

test("a recent native raid warning leaves RAID and a D3 marker available", function()
    local w = new({ raidWarning = true }, function(clientWorld)
        clientWorld.group, clientWorld.leader = "RAID", true
    end)
    w:event("CHAT_MSG_RAID_WARNING", "Pulling soon.")
    w:buffs(w:drink())
    expect(w.chat, "RAID " .. hold)
    assert(w.markers[1]:match("^RAID D3:%x+:0$"))
    w:nextFrame()
    w:buffs()
    expect(w.chat, "RAID " .. hold, "RAID " .. done)
    assert(#w.markers == 1)
end)

test("an unchanged PARTY roster cannot start or finish a Drink alert", function()
    local w = new({ sendBanner = false, chatTime = false }, function(world)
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
        local scenario = converted and " Hold finishes in late group text" or " Hold gets a silent same-route Done"
        test(origin .. scenario, function()
            local sender = new({ partyChat = false, raidChat = false, raidWarning = true,
                chatTime = false, bannerCountdown = false }, function(w) w.group = origin end)
            local peer = new({ sound = true }, function(w)
                w.group = origin
                w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
                w.roster.raid1, w.roster.raid2 = { "Lin" }, { "Mira" }
            end)
            local warning = "Hold the pull. Mira is eating/drinking."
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
                sender:set(destination == "RAID" and "raidChat" or "partyChat", true)
                sender:buffs()
                sender:advance(6)
                expect(sender.chat, destination .. " " .. done)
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
                expect(peer.warnings, warning, done)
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
        local w = new({ sendBanner = false, chatTime = false, bannerCountdown = false }, function(w)
            w.group = channel
            w.roster.party2 = nil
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
        w:power(25)
        w:buffs(w:drink(2))
        w:nextFrame()
        w:buffs()
        w:set("thankBuffers", true)
        addedBuffs(w, buff)
        expect(w.emotes, "THANK Lin")
        expect(w.chat, channel .. " " .. hold, channel .. " " .. done)
        expect(w.markers)
        assert(w.blockedCalls == 0)
    end)
end

test("custom Hold equal to Done sends two identical chat lines and one recipient Hold", function()
    local message = "Done eating/drinking."
    local sender = new({ message = message, chatTime = false, bannerCountdown = false })
    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull. Mira is eating/drinking."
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
    local finish = "C1:" .. id
    expect(sender.markers, "PARTY " .. start, "PARTY " .. finish)
    peer:receive(finish, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)
end)

test("banner-only Hold waits for banner sending to return and gets one silent Done", function()
    local sender = new({ partyChat = false, chatTime = false, bannerCountdown = false })
    local peer = new(nil, function(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull. Mira is eating/drinking."
    sender:buffs(sender:drink(1, 60))
    local start, id = sender.markers[1]:match("^PARTY (D3:(%x+):0)$")
    assert(start)
    peer:receive(start, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)

    sender:set("sendBanner", false)
    sender:nextFrame()
    sender:buffs()
    sender:advance(10)
    peer:advance(10)
    expect(sender.chat)
    expect(sender.markers, "PARTY " .. start)

    sender:set("sendBanner", true)
    local finish = "F1:" .. id
    expect(sender.markers, "PARTY " .. start, "PARTY " .. finish)
    peer:receive(finish, "Mira")
    expect(peer.warnings, warning, done)
    expect(peer.sounds, 8959)

    sender:event("ADDON_RESTRICTION_STATE_CHANGED")
    sender:buffs()
    sender:advance(60)
    expect(sender.chat)
    expect(sender.markers, "PARTY " .. start, "PARTY " .. finish)
end)

test("Done waits while group text and banners are off after a mixed Hold", function()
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
    expect(w.markers, "PARTY D3:" .. id .. ":0", "PARTY F1:" .. id)
    w:set("partyChat", true)
    w:advance(8)
    expect(w.chat, "PARTY " .. hold)
    assert(#w.markers == 2)
end)

for _, locked in ipairs({ true, secret }) do
    local state = locked == true and "locked" or "unreadable"
    test("ordinary Done waits while the chat route is " .. state, function()
        local w = new()
        w:buffs(w:drink())
        local first = w.markers[1]
        w.locked = locked
        w:nextFrame()
        w:buffs()
        expect(w.chat, "PARTY " .. hold)
        expect(w.markers, first)
        assert(w.blockedCalls == 0)

        w.locked = false
        w:event("ADDON_RESTRICTION_STATE_CHANGED")
        expect(w.chat, "PARTY " .. hold, w.group .. " " .. done)
        expect(w.markers, first)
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

        w:set(channel == "PARTY" and "partyChat" or "raidChat", true)
        expect(w.chat, channel .. " " .. done)
    end)

    test(channel .. " keeps ordinary chat when an addon send fails", function()
        for _, rejected in ipairs({ "D3", "C1" }) do
            local attempts = {}
            local w = new({ message = done }, function(world)
                world.group = channel
                local send = world.api.C_ChatInfo.SendAddonMessage
                world.api.C_ChatInfo.SendAddonMessage = function(prefix, payload, route)
                    local kind = payload:sub(1, 2)
                    attempts[#attempts + 1] = kind
                    if kind == rejected then return world.api.Enum.SendAddonMessageResult.GeneralError end
                    return send(prefix, payload, route)
                end
            end)

            w:buffs(w:drink())
            w:nextFrame()
            w:buffs()
            expect(w.chat, channel .. " " .. done, channel .. " " .. done)
            if rejected == "D3" then
                expect(attempts, "D3")
                expect(w.markers)
            else
                expect(attempts, "D3", "C1")
                assert(#w.markers == 1 and w.markers[1]:match("^" .. channel .. " D3:%x+:0$"))
            end
        end
    end)

    for _, code in ipairs({ 3, 8, 9, 999 }) do
        test(channel .. " preserves addon send result " .. code .. " on Hold and Done", function()
            local w = new({ partyChat = false, raidChat = false }, function(world) world.group = channel end)
            local comms = w.addon.comms
            w.markerFailure = function() return code end
            local delivery, result = comms.hold(channel, 0)
            assert(delivery == nil and result == code)
            w.markerFailure = nil
            delivery, result = comms.hold(channel, 0)
            assert(delivery.marker and result == 0)
            w.markerFailure = function() return code end
            local sent
            sent, result = comms.done(delivery, channel)
            assert(not sent and result == code)
            expect(w.chat)
        end)

        test(channel .. " issues each banner once when the addon call returns " .. code, function()
            for _, kind in ipairs({ "D3", "F1" }) do
                local w = new({ partyChat = false, raidChat = false }, function(world) world.group = channel end)
                local attempts = {}
                local send = w.api.C_ChatInfo.SendAddonMessage
                w.api.C_ChatInfo.SendAddonMessage = function(prefix, payload, route)
                    attempts[#attempts + 1] = payload:sub(1, 2)
                    if payload:sub(1, 2) == kind then return code end
                    return send(prefix, payload, route)
                end
                w:buffs(w:drink())
                w:power(50)
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                w:nextFrame()
                w:buffs()
                w:event("ADDON_RESTRICTION_STATE_CHANGED")
                w:advance(10)
                if kind == "D3" then expect(attempts, "D3") else expect(attempts, "D3", "F1") end
                expect(w.chat)
            end
        end)
    end
end

test("100 incoming Holds from one sender show one banner and play one sound", function()
    local w = new()
    for index = 1, 100 do
        local version, sender = "D3", "LIN"
        if index % 2 == 0 then version, sender = "D2", "Lin" end
        w:receive(("%s:%x:0"):format(version, index), sender)
    end
    expect(w.warnings, "Hold the pull. Lin is eating/drinking.")
    expect(w.sounds, 8959)
end)

test("incoming banner intervals are independent for two senders", function()
    local w = new()
    for index = 1, 50 do
        local payload = ("D3:%x:0"):format(index)
        w:receive(payload, "Lin")
        w:receive(payload, "Paz Other")
    end
    expect(w.warnings, "Hold the pull. Lin is eating/drinking.", "Hold the pull. Paz Other is eating/drinking.")
    expect(w.sounds, 8959, 8959)
end)

test("only incoming Holds use the sender interval through its expiry", function()
    local w = new()
    local warning = "Hold the pull. Lin is eating/drinking."
    w:receive("D3:a1:0", "Lin")
    w:advance(9.5)
    w:receive("F1:a1", "Lin")
    w:receive("D3:a2:0", "Lin")
    expect(w.warnings, warning, done)
    w:advance(0.5)
    w:receive("F1:a1", "Lin")
    w:receive("D3:a2:0", "Lin")
    expect(w.warnings, warning, done, warning)
    w:advance(10)
    w:receive("F1:a2", "Lin")
    w:receive("D3:a3:0", "Lin")
    expect(w.warnings, warning, done, warning, done, warning)
    expect(w.sounds, 8959, 8959, 8959)
end)

test("incoming Done shows once and silently at 2 and 9.5 seconds after Hold", function()
    local warning = "Hold the pull. Lin is eating/drinking."
    for _, elapsed in ipairs({ 2, 9.5 }) do
        local w = new(nil, function(world)
            world.api.C_EventUtils.IsEventValid = function(event)
                return event ~= "CHAT_MSG_PARTY" and event ~= "CHAT_MSG_RAID"
            end
        end)
        assert(not w.frame.events.CHAT_MSG_PARTY and not w.frame.events.CHAT_MSG_RAID)
        w:receive("D3:a1:0", "Lin")
        expect(w.warnings, warning)
        w:advance(elapsed)
        w:receive("F1:a1", "LIN")
        expect(w.warnings, warning, done)
        w:receive("F1:a1", "Lin")
        expect(w.warnings, warning, done)
        expect(w.sounds, 8959)
    end
end)

test("an incoming Done inside the Hold interval displays once after combat", function()
    local w = new()
    local warning = "Hold the pull. Lin is eating/drinking."
    w:receive("D3:a1:0", "Lin")
    w:advance(2)
    setCombat(w, true)
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)
    setCombat(w, false)
    expect(w.warnings, warning, done)
    w:receive("F1:a1", "Lin")
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, warning, done)

    w:advance(8)
    w:receive("D3:a2:0", "Lin")
    w:advance(10)
    setCombat(w, true)
    w:receive("F1:a2", "Lin")
    setCombat(w, false)
    w:receive("D3:a3:0", "Lin")
    expect(w.warnings, warning, done, warning, done, warning)
    expect(w.sounds, 8959, 8959, 8959)
end)

test("ineligible incoming payloads leave the sender interval available", function()
    local w = new()
    w:receive("D3:a1:3601", "Lin")
    w:receive("F1:a1", "Lin")
    w:receive("D3:a1:0", "Lin", "RAID")
    expect(w.warnings)
    expect(w.sounds)
    w:receive("D3:a1:0", "Lin")
    expect(w.warnings, "Hold the pull. Lin is eating/drinking.")
    expect(w.sounds, 8959)
end)

test("incoming Hold uses the sender estimate and recipient preferences", function()
    local w = new()
    w:receive("D3:aB:11", "LIN")
    w:receive("D3:ab:9", "Paz Other")
    w:advance(10)
    w:receive("F1:ab", "Lin")
    w:advance(10)
    w:receive("D2:b2:21", "Lin")
    expect(w.warnings,
        "Hold the pull. Lin is eating/drinking, ready in about 11s.",
        "Hold the pull. Paz Other is eating/drinking, ready in about 9s.",
        done, "Hold the pull. Lin is eating/drinking.")
    expect(w.sounds, 8959, 8959, 8959)
    assert(not w.otherAuraRead)

    w:advance(10)
    w:set("showBanners", false)
    w:receive("D3:c3:8", "Lin")
    w:receive("F1:c3", "Lin")
    assert(#w.warnings == 4 and #w.sounds == 3)
    w:set("showBanners", true)
    w:set("sound", false)
    w:set("bannerCountdown", false)
    w:receive("D3:c3:8", "Lin")
    assert(#w.warnings == 5 and w.warnings[5] == "Hold the pull. Lin is eating/drinking.")
    assert(#w.sounds == 3)
    w:advance(10)
    w:set("sound", true)
    w:receive("D3:d4:8", "Lin")
    assert(#w.warnings == 6 and #w.sounds == 4 and not w.otherAuraRead)
end)

test("incoming Hold plays sound with the countdown off", function()
    local w = new({ bannerCountdown = false, sound = true })
    w:receive("D3:ab:11", "Lin")
    expect(w.warnings, "Hold the pull. Lin is eating/drinking.")
    expect(w.sounds, 8959)
end)

test("incoming Hold shows the countdown with sound off", function()
    local w = new({ bannerCountdown = true, sound = false })
    w:receive("D3:ab:11", "Lin")
    expect(w.warnings, "Hold the pull. Lin is eating/drinking, ready in about 11s.")
    expect(w.sounds)
end)

for _, row in ipairs(zoneCases) do
    local zone, toggle, channel = unpack(row)
    test("recipient zone " .. toggle .. " gates incoming Hold and Done", function()
        local warning = "Hold the pull. Lin is eating/drinking, ready in about 5s."
        for _, renderer in ipairs({ true, false }) do
            local w = new(nil, function(world)
                world.zone, world.group = zone, channel
                if not renderer then world.api.RaidWarningUtil = nil end
            end)
            local messages = renderer and w.warnings or w.printed
            local unused = renderer and w.printed or w.warnings
            local prefix = renderer and "" or "[HoldThePull] "
            w:receive("D3:a1:5", "Lin")
            w:advance(10)
            w:receive("F1:a1", "Lin")
            expect(messages, prefix .. warning, prefix .. done)
            expect(w.sounds, 8959)

            w:advance(10)
            w:receive("D3:a2:5", "Lin")
            expect(messages, prefix .. warning, prefix .. done, prefix .. warning)
            w:set(toggle, false)
            w:receive("F1:a2", "Lin")
            w:advance(10)
            w:receive("D3:a3:5", "Lin")
            w:receive("F1:a3", "Lin")
            expect(messages, prefix .. warning, prefix .. done, prefix .. warning)
            expect(unused)
            expect(w.sounds, 8959, 8959)
        end
    end)
end

test("recipient discards a combat-deferred Done on entry to a disabled zone", function()
    local w = new({ dungeons = false })
    local warning = "Hold the pull. Lin is eating/drinking."
    w:receive("D3:a1:0", "Lin")
    setCombat(w, true)
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)

    w:event("PLAYER_LEAVING_WORLD")
    w.zone = "party"
    w:event("PLAYER_ENTERING_WORLD", false, false)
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
    local warning = "Hold the pull. Lin is eating/drinking."
    w:receive("F1:a1", "Lin")
    expect(w.warnings)
    w:receive("D3:A1:0", "LIN")
    w:advance(61)
    w:receive("F1:a1", "Paz Other")
    w:receive("F1:b1", "Lin")
    w.group = "RAID"
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)
    w.group = "PARTY"
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning, done)
    expect(w.sounds, 8959)
end)

test("a finished combat-blocked Hold stays quiet and preserves the displayed Hold's Done", function()
    local w = new()
    local warning = "Hold the pull. Lin is eating/drinking."
    w:receive("D3:a1:0", "Lin")
    w:advance(10)
    w.combat = true
    w:event("PLAYER_REGEN_DISABLED")
    w:receive("D3:b1:0", "Lin")
    w:receive("F1:b1", "Lin")
    w:receive("F1:a1", "Lin")
    expect(w.warnings, warning)
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    expect(w.warnings, warning, done)
    expect(w.sounds, 8959)
    w:advance(10)
    w:receive("D3:b2:0", "Lin")
    w:advance(10)
    w:receive("F1:b2", "Lin")
    expect(w.warnings, warning, done, warning, done)
    expect(w.sounds, 8959, 8959)
end)

test("recipient fallback arms Done only when it prints the Hold", function()
    local w = new()
    local printMessage = w.api.print
    w.api.RaidWarningUtil, w.api.print = nil, false
    w:receive("D3:a1:0", "Lin")
    expect(w.sounds)
    w.api.print = printMessage
    w:receive("F1:a1", "Lin")
    expect(w.printed)
    w:receive("D3:a1:0", "Lin")
    w:advance(10)
    w:receive("F1:a1", "Lin")
    expect(w.printed, "[HoldThePull] Hold the pull. Lin is eating/drinking.", "[HoldThePull] " .. done)
    expect(w.sounds, 8959)
end)

for _, finish in ipairs({ "ordinary chat", "paired banner" }) do
    test("recipient hears two close breaks after " .. finish .. " finishes the first", function()
        local chat = finish == "ordinary chat"
        local sender = new({ partyChat = chat })
        local peer = new(nil, function(w) w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" } end)
        if not chat then
            sender:event("GROUP_JOINED", 1, "Party-A")
            peer:event("GROUP_JOINED", 1, "Party-A")
        end
        local warning = "Hold the pull. Mira is eating/drinking."
        sender:buffs(sender:drink())
        local first, firstId = sender.markers[1]:match("^PARTY (D3:(%x+):0)$")
        assert(first)
        peer:receive(first, "Mira")
        peer:receive(first, "MIRA")
        sender:nextFrame()
        sender:buffs()
        if chat then
            expect(sender.chat, "PARTY " .. hold, "PARTY " .. done)
            expect(sender.markers, "PARTY " .. first)
        else
            expect(sender.markers, "PARTY " .. first, "PARTY F1:" .. firstId)
            peer:receive("F1:" .. firstId, "Mira")
        end
        peer:receive(first, "Mira")
        expect(peer.sounds, 8959)

        sender:advance(2)
        peer:advance(2)
        sender:set("partyChat", false)
        sender:buffs(sender:drink(2))
        local second, secondId = sender.markers[chat and 2 or 3]:match("^PARTY (D3:(%x+):0)$")
        assert(second and firstId ~= secondId)
        peer:receive(second, "Mira")
        expect(peer.sounds, 8959, 8959)
        peer:receive(first, "Mira")
        peer:receive("F1:" .. firstId, "Mira")
        peer:receive(second, "Mira")
        sender:nextFrame()
        sender:buffs()
        local last = sender.markers[#sender.markers]:match("^PARTY (F1:%x+)$")
        assert(last == "F1:" .. secondId)
        peer:receive(last, "Mira")
        peer:receive(second, "Mira")
        peer:receive(last, "Mira")
        if chat then expect(peer.warnings, warning, warning, done)
        else expect(peer.warnings, warning, done, warning, done) end
        expect(peer.sounds, 8959, 8959)
    end)
end

test("recipient rejects a long Hold replayed just after its replacement or paired Done", function()
    local sender = new({ partyChat = false })
    sender:buffs(sender:drink())
    sender:advance(12)
    sender:buffs()
    sender:buffs(sender:drink(2))
    local first = assert(sender.markers[1]:match("^PARTY (D3:%x+:0)$"))
    local finish = assert(sender.markers[2]:match("^PARTY (F1:%x+)$"))
    local second = assert(sender.markers[3]:match("^PARTY (D3:%x+:0)$"))
    local warning = "Hold the pull. Mira is eating/drinking."
    for _, paired in ipairs({ true, false }) do
        local peer = new(nil, function(w) w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" } end)
        peer:receive(first, "Mira")
        peer:advance(12)
        if paired then peer:receive(finish, "Mira") else peer:receive(second, "Mira") end
        peer:receive(first, "Mira")
        if paired then
            expect(peer.sounds, 8959)
            expect(peer.warnings, warning, done)
        else
            expect(peer.sounds, 8959, 8959)
            expect(peer.warnings, warning, warning)
        end
    end
end)

test("recipient deferral keeps one Done per sender and route", function()
    local w = new()
    w:receive("D3:a1:0", "Lin")
    w:advance(10)
    w.combat = true
    w:receive("F1:a1", "Lin")
    w.combat = false
    w:advance(3)
    w:receive("D3:b1:0", "LIN")
    w:receive("D3:b1:0", "Paz Other")
    w:advance(10)
    w.combat = true
    w:receive("F1:b1", "LIN")
    w:receive("F1:b1", "Paz Other")
    w.combat = false
    w:event("PLAYER_REGEN_ENABLED")
    w:receive("F1:b1", "Lin")
    expect(w.warnings, "Hold the pull. Lin is eating/drinking.", "Hold the pull. Lin is eating/drinking.",
        "Hold the pull. Paz Other is eating/drinking.", done, done)
    expect(w.sounds, 8959, 8959, 8959)
end)

local function receiveCombatDone(channel)
    local function join(w)
        w.group, w.zone = channel, channel == "RAID" and "raid" or "party"
    end
    local sender = new({ partyChat = false, raidChat = false }, join)
    local peer = new({ partyChat = false, raidChat = false }, function(w)
        join(w)
        w.roster.player, w.roster.party1 = { "Lin" }, { "Mira" }
    end)
    local warning = "Hold the pull. Mira is eating/drinking."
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
    peer:receive(finish, "Mira")
    expect(peer.warnings, warning)
    expect(peer.sounds, 8959)
    return peer, warning, finish
end

for _, channel in ipairs({ "PARTY", "RAID" }) do
    test("recipient combat " .. channel .. " shows Done once after combat", function()
        local peer, warning = receiveCombatDone(channel)
        peer:buffs(peer:drink())
        expect(peer.markers)
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning, done)
        assert(#peer.markers == 1 and peer.markers[1]:match("^" .. channel .. " D3:%x+:0$"))

        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning, done)
        expect(peer.sounds, 8959)
        expect(peer.printed)
    end)
end

test("recipient combat honors current settings when Done would display", function()
    for _, toggle in ipairs({ "enabled", "showBanners", "dungeons", "openWorld" }) do
        local peer, warning = receiveCombatDone("PARTY")
        if toggle == "openWorld" then peer.zone = "none" end
        peer:set(toggle, false)
        peer.combat = false
        peer:event("PLAYER_REGEN_ENABLED")
        peer:set(toggle, true)
        peer:event("PLAYER_REGEN_ENABLED")
        expect(peer.warnings, warning)
        expect(peer.sounds, 8959)
        expect(peer.printed)
    end
end)

test("recipient combat discards deferred Done when the sender or route changes", function()
    for _, change in ipairs({ "roster", "route" }) do
        local peer, warning = receiveCombatDone("PARTY")
        if change == "roster" then peer.roster.party1 = { "Nox" } else peer.group = "RAID" end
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
    for _, payload in ipairs({ "D4:ab:5", "D3:ab:3601", "D3:ab:00001", "F2:ab", "D3:zz:5", secret }) do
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

report("Settings and messaging scenarios", 172)
