local _, addon = ...
local strings, access = addon.strings, addon.access
local L, isSecret = strings.enUS, addon.isSecret

local sections = {
    { name = L.sections.general,
        { "enabled", true },
        { "showWhatsNew", true },
    },
    { name = L.sections.announcements,
        { "drinks", true },
        { "foods", true },
        { "ready", true },
        { "chatTime", true },
        { "manaPercent", 60 },
        { "needMana", false },
        { "heal", 0 },
    },
    { name = L.sections.chat,
        { "partyChat", true },
        { "raidChat", true },
        { "raidWarning", false },
        { "message", L.defaultHold },
        { "doneMessage", L.finishMessage },
        { "interruptedMessage", L.interruptedMessage },
    },
    { name = L.sections.banners, preview = true,
        { "sendBanner", true },
        { "showBanners", true },
        { "bannerCountdown", true },
        { "sound", true },
    },
    { name = L.sections.zones,
        { "dungeons", true },
        { "raids", true },
        { "openWorld", true },
    },
    { name = L.sections.access,
        { "minimap", false },
        { "showCompartment", true },
    },
    { name = L.sections.extras,
        { "thankBuffers", false },
        { "fortitude", false },
    },
}
local registered = {}
local legacyHeal

local function validSpellID(id)
    return not isSecret(id) and type(id) == "number" and id > 0 and id < math.huge and id % 1 == 0
end

local function resolveLegacyHeal(spell)
    if not spell or spell == "" then return end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(tonumber(spell) or spell)
    if info and validSpellID(info.spellID) then return info.spellID end
end

local function load()
    if type(HoldThePullDB) ~= "table" then HoldThePullDB = {} end
    local db = HoldThePullDB
    local freshInstall = next(db) == nil
    db.onlyGrouped = nil
    db.lastRaidWarningServerAt, db.lastRaidWarningAt, db.alertDedup = nil, nil, nil
    db.food, db.foodCounts = nil, nil
    for _, section in ipairs(sections) do
        for _, option in ipairs(section) do
            local key, default = unpack(option)
            if type(default) == "boolean" and key ~= "minimap" and type(db[key]) ~= "boolean" then
                db[key] = default
            end
        end
    end
    for key, default in pairs(strings.messageDefaults) do
        db[key] = strings.cleanMessage(db[key], default)
    end
    local mana = db.manaPercent
    if type(mana) ~= "number" or mana ~= mana or mana < 0 or mana > 100 then mana = 60 end
    db.manaPercent = math.floor(mana / 5 + 0.5) * 5

    if not validSpellID(db.heal) then
        legacyHeal = type(db.heal) == "string" and db.heal:match("^%s*(.-)%s*$") or nil
        if legacyHeal == "" and not db.needMana then legacyHeal = nil end
        local migrated = resolveLegacyHeal(legacyHeal)
        db.heal = migrated or 0
        if migrated then legacyHeal = nil end
    end

    if type(db.minimap) ~= "table" then db.minimap = {} end
    local minimap = db.minimap
    minimap.showInCompartment = nil
    if type(minimap.hide) ~= "boolean" then minimap.hide = false end
    local position = minimap.minimapPos
    if type(position) ~= "number" or position ~= position or math.abs(position) == math.huge then
        minimap.minimapPos = nil
    end
    return freshInstall
end

local function changed(key)
    if key == "showWhatsNew" then
        if not HoldThePullDB.showWhatsNew then addon.whatsNew.skipAutomatic() end
        return
    end
    if key == "fortitude" or key == "enabled" then
        addon.fortitude.refresh()
        if key == "fortitude" or HoldThePullDB.enabled then return end
    end
    if key == "heal" then legacyHeal = nil end
    if key == "minimap" or key == "showCompartment" then
        addon.minimap.refresh()
    elseif strings.messageDefaults[key] then
        addon.discardPendingMessage(key)
    else
        addon.runtime.update(key)
    end
end

local function set(key, value)
    if registered[key] then
        registered[key]:SetValue(value)
    else
        HoldThePullDB[key] = value
        changed(key)
    end
end

local function finishMigration()
    local spell = legacyHeal
    legacyHeal = nil
    if HoldThePullDB.heal ~= 0 then return end
    if spell == "" and HoldThePullDB.needMana then spell = addon.power.defaultHeal() end
    local migrated = resolveLegacyHeal(spell)
    if migrated then set("heal", migrated) end
end

local function save()
    for key, default in pairs(strings.messageDefaults) do
        local text = addon.readPendingMessage(key)
        HoldThePullDB[key] = strings.cleanMessage(text or HoldThePullDB[key], default)
    end
end

local function spellChoices()
    local container = Settings.CreateControlTextContainer()
    container:Add(0, L.noHeal)
    local book = C_SpellBook
    local bank = Enum.SpellBookSpellBank.Player
    local spell = Enum.SpellBookItemType.Spell
    local choices, added = {}, {}
    for index = 1, book.GetNumSpellBookSkillLines() or 0 do
        local line = book.GetSpellBookSkillLineInfo(index)
        if line and not line.shouldHide and type(line.itemIndexOffset) == "number"
            and type(line.numSpellBookItems) == "number" then
            for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                local item = book.GetSpellBookItemInfo(slot, bank)
                if item and item.itemType == spell and not item.isPassive and not item.isOffSpec
                    and validSpellID(item.spellID) and not added[item.spellID] and not isSecret(item.name)
                    and type(item.name) == "string" and item.name ~= "" then
                    local name = item.name
                    if not isSecret(item.subName) and type(item.subName) == "string" and item.subName ~= "" then
                        name = L.rankedSpell:format(name, item.subName)
                    end
                    added[item.spellID] = true
                    choices[#choices + 1] = { id = item.spellID, name = name }
                end
            end
        end
    end
    table.sort(choices, function(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name < b.name
    end)
    for _, choice in ipairs(choices) do container:Add(choice.id, choice.name) end
    return container:GetData()
end

local function registerControl(category, layout, key, default)
    local label, tooltip = unpack(L.options[key])
    local variable = "HoldThePull" .. key:sub(1, 1):upper() .. key:sub(2)
    local setting
    if key == "minimap" then
        setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.Boolean, label, not default,
            function() return not HoldThePullDB.minimap.hide end,
            function(show) HoldThePullDB.minimap.hide = not show end)
    else
        setting = Settings.RegisterAddOnSetting(category, variable, key, HoldThePullDB, type(default), label, default)
    end
    registered[key] = setting
    setting:SetValueChangedCallback(function() changed(key) end)

    if key == "manaPercent" then
        local slider = Settings.CreateSliderOptions(0, 100, 5)
        slider:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return L.manaPercent:format(value)
        end)
        Settings.CreateSlider(category, setting, slider, tooltip)
    elseif key == "heal" then
        Settings.CreateDropdown(category, setting, spellChoices, tooltip)
    elseif strings.messageDefaults[key] then
        local data = Settings.CreateSettingInitializerData(setting, {}, tooltip)
        data.messageKey = key
        local initializer = Settings.CreateSettingInitializer("HoldThePullMessageControlTemplate", data)
        initializer:AddSearchTags(label)
        layout:AddInitializer(initializer)
    else
        if key == "showWhatsNew" then tooltip = tooltip .. " " .. L.skippedNotesHint end
        Settings.CreateCheckbox(category, setting, tooltip)
    end
end

local function register()
    if not Settings or access.options.category then return end
    if access.inCombat() then return end
    local category, layout = Settings.RegisterVerticalLayoutCategory(L.title)
    for _, section in ipairs(sections) do
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.name))
        for _, option in ipairs(section) do registerControl(category, layout, unpack(option)) end
        if section.preview then
            layout:AddInitializer(CreateSettingsButtonInitializer(
                L.preview, L.previewButton, access.preview, L.previewTooltip, true))
        end
    end
    Settings.RegisterAddOnCategory(category)
    access.options.category = category
end

addon.settings = { load = load, save = save, finishMigration = finishMigration, register = register, set = set }
