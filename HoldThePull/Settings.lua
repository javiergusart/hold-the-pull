local _, addon = ...
local strings, access = addon.strings, addon.access
local L, isSecret = strings.enUS, addon.isSecret

local registered = {}
local markerSettings = { tankMarker = true, healerMarker = true }
local legacyHeal

local function resolveLegacyHeal(spell)
    if not spell or spell == "" then return end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(tonumber(spell) or spell)
    if info and addon.isPositiveInteger(info.spellID) then return info.spellID end
end

local function load()
    if type(HoldThePullDB) ~= "table" then HoldThePullDB = {} end
    local db = HoldThePullDB
    local freshInstall = next(db) == nil
    local messageSource = db.announceInterrupted == nil and "legacy" or nil
    db.onlyGrouped = nil
    db.lastRaidWarningServerAt, db.lastRaidWarningAt, db.alertDedup = nil, nil, nil
    db.food, db.foodCounts = nil, nil
    db.fortitude = nil
    if type(db.announceInterrupted) ~= "boolean" and type(db.ready) == "boolean" then
        db.announceInterrupted = db.ready
    end
    for _, section in ipairs(L.sections) do
        for _, option in ipairs(section) do
            local key, default = unpack(option)
            if markerSettings[key] then
                if not addon.isPositiveInteger(db[key]) or db[key] > 8 then db[key] = default end
            elseif type(default) == "boolean" and key ~= "minimap" and type(db[key]) ~= "boolean" then
                db[key] = default
            end
        end
    end
    if not db.upgradedChatDefaults then
        if db.message == strings.previousHold or db.message == "Eating or drinking."
            or db.message == "Hold the pull, eating/drinking (food/mana break)." then
            db.message = L.defaultHold
        end
        if db.doneMessage == "Done eating/drinking." then db.doneMessage = L.finishMessage end
        db.upgradedChatDefaults = true
    end
    for key in pairs(strings.messageDefaults) do
        db[key] = strings.cleanMessage(key, db[key], messageSource)
    end
    local mana = db.manaPercent
    if type(mana) ~= "number" or mana ~= mana or mana < 0 or mana > 100 then mana = 60 end
    db.manaPercent = math.floor(mana / 5 + 0.5) * 5

    if not addon.isPositiveInteger(db.heal) then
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
    if markerSettings[key] or key == "keepMarkIcons" or key == "showMarksInRaids" then
        addon.partyMarks.update()
        return
    end
    if key == "enabled" or key == "tankHealerMarks" then
        addon.partyMarks.update(true)
        if key ~= "enabled" then return end
    end
    if key == "showWhatsNew" then
        if not HoldThePullDB.showWhatsNew then addon.whatsNew.skipAutomatic() end
        return
    end
    if key == "enabled" and HoldThePullDB.enabled then
        addon.thankBuffers.onEvent("SETTINGS")
        return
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
    for key in pairs(strings.messageDefaults) do
        HoldThePullDB[key] = addon.readPendingMessage(key) or strings.cleanMessage(key, HoldThePullDB[key])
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
                    and addon.isPositiveInteger(item.spellID) and not added[item.spellID] and not isSecret(item.name)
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

local function markerChoices()
    local container = Settings.CreateControlTextContainer()
    for index = 1, 8 do
        local icon = "|T" .. addon.partyMarks.iconPath .. index .. ":16|t"
        container:Add(index, icon .. " " .. _G["RAID_TARGET_" .. index])
    end
    return container:GetData()
end

local function registerControl(category, layout, key, default, label, tooltip)
    local variable = "HoldThePull" .. key:sub(1, 1):upper() .. key:sub(2)
    local setting
    if key == "minimap" then
        setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.Boolean, label, default,
            function() return not HoldThePullDB.minimap.hide end,
            function(show) HoldThePullDB.minimap.hide = not show end)
    else
        setting = Settings.RegisterAddOnSetting(category, variable, key, HoldThePullDB, type(default), label, default)
    end
    setting:SetValueChangedCallback(function() changed(key) end)

    if key == "manaPercent" then
        local slider = Settings.CreateSliderOptions(0, 100, 5)
        slider:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return L.manaPercent:format(value)
        end)
        return Settings.CreateSlider(category, setting, slider, tooltip), setting
    elseif key == "heal" then
        return Settings.CreateDropdown(category, setting, spellChoices, tooltip), setting
    elseif markerSettings[key] then
        return Settings.CreateDropdown(category, setting, markerChoices, tooltip), setting
    elseif strings.messageDefaults[key] then
        local data = Settings.CreateSettingInitializerData(setting, {}, tooltip)
        data.messageKey = key
        local initializer = Settings.CreateSettingInitializer("HoldThePullMessageControlTemplate", data)
        initializer:AddSearchTags(label)
        layout:AddInitializer(initializer)
        return initializer, setting
    end
    return Settings.CreateCheckbox(category, setting, tooltip), setting
end

local function linkControls(rows)
    local function link(parent, keys, alternative)
        local setting = registered[parent]
        local function enabled()
            if not registered.enabled:GetValue() then return false end
            if alternative and alternative() then return true end
            return setting:GetValue()
        end
        for _, key in ipairs(keys) do
            rows[key]:SetParentInitializer(rows[parent], enabled)
            if parent ~= "enabled" then rows[key]:AddEvaluateStateCVar(registered.enabled:GetVariable()) end
        end
    end

    link("enabled", { "drinks", "foods", "ready", "announceInterrupted", "chatTime",
        "partyChat", "raidChat", "raidWarning", "message", "sendBanner", "showBanners",
        "dungeons", "raids", "openWorld", "tankHealerMarks", "thankBuffers" })
    link("drinks", { "manaPercent", "needMana", "heal" })
    link("ready", { "doneMessage" })
    link("announceInterrupted", { "interruptedMessage" })
    link("tankHealerMarks", { "tankMarker", "healerMarker", "keepMarkIcons", "showMarksInRaids" })
    link("thankBuffers", { "thankDungeons", "thankRaids", "thankOpenWorld" })
    link("sendBanner", { "showOwnBanner" })
    link("showBanners", { "bannerCountdown" }, function() return registered.sendBanner:GetValue() end)
    link("showBanners", { "sound" }, function()
        return registered.sendBanner:GetValue() and registered.showOwnBanner:GetValue()
    end)
    rows.bannerCountdown:AddEvaluateStateCVar(registered.sendBanner:GetVariable())
    rows.sound:AddEvaluateStateCVar(registered.sendBanner:GetVariable())
    rows.sound:AddEvaluateStateCVar(registered.showOwnBanner:GetVariable())
end

local function register()
    if not Settings or addon.settings.category then return end
    if access.inCombat() then return end
    local category, layout = Settings.RegisterVerticalLayoutCategory(L.title)
    local rows = {}
    for _, section in ipairs(L.sections) do
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.name))
        for _, option in ipairs(section) do
            local key = option[1]
            rows[key], registered[key] = registerControl(category, layout, unpack(option))
        end
        if section.preview then
            layout:AddInitializer(CreateSettingsButtonInitializer(
                L.preview, L.previewButton, access.preview, L.previewTooltip, true))
        end
    end
    linkControls(rows)
    Settings.RegisterAddOnCategory(category)
    addon.settings.category = category
end

addon.settings = { load = load, save = save, finishMigration = finishMigration, register = register, set = set }
