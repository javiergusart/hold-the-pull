local _, addon = ...
local strings, access = addon.strings, addon.access
local L = strings.enUS

local registered = {}
local resetting = false
local markerSettings = { tankMarker = true, healerMarker = true }
local manaZones = { dungeons = "manaDungeons", raids = "manaRaids", openWorld = "manaOpenWorld" }
local soundKeys = { Hold = "holdSound", Done = "doneSound", Interrupted = "interruptedSound", Mana = "manaSound" }

local function migrateBannerSounds(db)
    if type(db.holdSound) ~= "boolean" then
        local own, group = db.ownBannerSound ~= false, db.otherBannerSound ~= false
        if type(db.sound) == "boolean" then own, group = db.sound, db.sound end
        db.holdSound = own or group
        if own ~= group then db.mutedHoldSource = own and "group" or "own" end
    end
    db.sound, db.ownBannerSound, db.otherBannerSound = nil, nil, nil
end

local function bannerSound(kind, own)
    local db = HoldThePullDB
    if kind == "Hold" and db.mutedHoldSource == (own and "own" or "group") then return false end
    return db[soundKeys[kind]]
end

local function migrateLocations(db)
    if db.bannerDungeons == nil then db.bannerDungeons = db.dungeons end
    if db.bannerRaids == nil then db.bannerRaids = db.raids end
    if db.bannerOpenWorld == nil then db.bannerOpenWorld = db.openWorld end
    if db.markRaids == nil then db.markRaids = db.showMarksInRaids end
    db.showMarksInRaids = nil

    -- Only explicit exclusions from the old controls still affect routing.
    if db.partyChat ~= false then db.partyChat = nil end
    if db.raidChat ~= false then db.raidChat = nil end
    for _, key in pairs(manaZones) do
        if db.announceOutOfMana ~= true or db[key] ~= false then db[key] = nil end
    end
end

local function load()
    if type(HoldThePullDB) ~= "table" then HoldThePullDB = {} end
    local db = HoldThePullDB
    local freshInstall = next(db) == nil
    local messageSource = db.announceInterrupted == nil and "legacy" or nil
    db.onlyGrouped = nil
    db.lastRaidWarningServerAt, db.lastRaidWarningAt, db.alertDedup = nil, nil, nil
    db.food, db.foodCounts = nil, nil
    db.chatTime, db.bannerCountdown = nil, nil
    if db.manaPercent == 0 then db.drinks = false end
    if type(db.meals) ~= "boolean" then db.meals = db.foods ~= false or db.drinks ~= false end
    db.foods, db.drinks = nil, nil
    db.manaPercent, db.needMana = nil, nil
    db.fortitude = nil
    if type(db.announceInterrupted) ~= "boolean" and type(db.ready) == "boolean" then
        db.announceInterrupted = db.ready
    end
    db.enabled = db.enabled ~= false
    migrateLocations(db)
    migrateBannerSounds(db)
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

    local legacy = db.heal
    if type(legacy) == "string" then
        legacy = tonumber(legacy) or legacy:match("^%s*(.-)%s*$")
    end
    if type(db.watchedSpell) ~= "string" then
        db.watchedSpell = type(legacy) == "string" and legacy or ""
    end
    -- Keep an old ID until the corresponding spell appears in the player's book.
    db.heal = db.watchedSpell == "" and addon.isPositiveInteger(legacy) and legacy or nil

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
    local db = HoldThePullDB
    if key == "holdSound" then db.mutedHoldSource = nil end
    if key == "breaksEnabled" or manaZones[key] then
        db.partyChat, db.raidChat = nil, nil
    end
    if key == "breaksEnabled" or key == "announceOutOfMana" then
        db.manaDungeons, db.manaRaids, db.manaOpenWorld = nil, nil, nil
    elseif manaZones[key] then
        db[manaZones[key]] = nil
    end
    if key == "announceOutOfMana" or key == "watchedSpell" then return end
    if markerSettings[key] or key == "keepMarkIcons"
        or key == "markDungeons" or key == "markRaids" or key == "markOpenWorld" then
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
    if key == "minimap" or key == "showCompartment" then
        addon.minimap.refresh()
    elseif strings.messageDefaults[key] then
        addon.discardPendingMessage(key)
    else
        addon.runtime.update(key)
    end
end

local function setSpell(value)
    HoldThePullDB.watchedSpell, HoldThePullDB.heal = value, nil
end

local function resetSettings()
    if access.inCombat() then return end
    resetting = true
    addon.discardMessageDrafts()
    local db = HoldThePullDB
    db.enabled = true
    db.mutedHoldSource = nil
    db.partyChat, db.raidChat = nil, nil
    db.manaDungeons, db.manaRaids, db.manaOpenWorld = nil, nil, nil
    -- On a non-mana class the proxy already reads false, even for a saved true.
    db.announceOutOfMana = false
    for _, setting in pairs(registered) do setting:SetValueToDefault() end
    resetting = false
    addon.minimap.refresh()
    addon.partyMarks.update(true)
    addon.runtime.update("reset")
end

local function confirmReset()
    if access.inCombat() then return end
    StaticPopupDialogs.HOLDTHEPULL_RESET = {
        text = L.resetConfirm, button1 = L.resetMessage, button2 = CANCEL,
        OnAccept = resetSettings, hideOnEscape = true, whileDead = true, fullScreenCover = true,
    }
    StaticPopup_Show("HOLDTHEPULL_RESET")
end

local function set(key, value)
    if registered[key] then
        registered[key]:SetValue(value)
    elseif key == "watchedSpell" then
        setSpell(value)
    else
        HoldThePullDB[key] = value
        changed(key)
    end
end

local function save()
    for key in pairs(strings.messageDefaults) do
        HoldThePullDB[key] = addon.readPendingMessage(key) or strings.cleanMessage(key, HoldThePullDB[key])
    end
end

local function selectedSpell()
    local db = HoldThePullDB
    return db.heal and tostring(db.heal) or db.watchedSpell
end

local function spellChoices()
    local container = Settings.CreateControlTextContainer()
    container:Add("", L.anySpell)
    local selected = selectedSpell()
    if selected ~= "" and not addon.spellBook.id(selected) then
        container:Add(selected, L.unavailableSpell)
    end
    for _, choice in ipairs(addon.spellBook.choices()) do
        container:Add(choice.key, L.spellWithRank:format(choice.name, choice.rank or L.highestRank))
    end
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

local function markerDropdown(category, setting, tooltip)
    local initializer = Settings.CreateDropdown(category, setting, markerChoices, tooltip)
    function initializer:InitFrame(row)
        row:Init(self)
        row.Control:SetPoint("LEFT", row, "LEFT", row:GetIndent() + 150, 3)
        row.Text:SetPoint("RIGHT", row.Control, "LEFT", -6, 0)
        row.Tooltip:SetPoint("BOTTOMRIGHT", row.Control, "BOTTOMLEFT", -6, 0)
    end
    function initializer.Resetter(_, row)
        row.Control:SetPoint("LEFT", row, "CENTER", -48, 3)
        row.Tooltip:SetPoint("BOTTOMRIGHT", row, "BOTTOM", -80, 0)
        row:Release()
    end
    return initializer
end

local function registerControl(category, layout, key, default, label, tooltip)
    local variable = "HoldThePull" .. key:sub(1, 1):upper() .. key:sub(2)
    local setting
    if key == "minimap" then
        setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.Boolean, label, default,
            function() return not HoldThePullDB.minimap.hide end,
            function(show) HoldThePullDB.minimap.hide = not show end)
    elseif key == "watchedSpell" then
        setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.String, label, default,
            selectedSpell, setSpell)
    elseif key == "announceOutOfMana" then
        -- The saved preference is shared. Other classes show it as off without changing it.
        setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.Boolean, label, default,
            function() return addon.power.canWatch() and HoldThePullDB.announceOutOfMana end,
            function(value) if addon.power.canWatch() then HoldThePullDB.announceOutOfMana = value end end)
    else
        setting = Settings.RegisterAddOnSetting(category, variable, key, HoldThePullDB, type(default), label, default)
    end
    local previous = HoldThePullDB[key]
    setting:SetValueChangedCallback(function()
        -- Settings also sends notifications when reverting an unchanged value.
        if key == "breaksEnabled" or manaZones[key] or key == "announceOutOfMana" or key == "holdSound" then
            if previous == HoldThePullDB[key] then return end
            previous = HoldThePullDB[key]
        end
        if not resetting then changed(key) end
    end)

    if key == "watchedSpell" then
        return Settings.CreateDropdown(category, setting, spellChoices, tooltip), setting
    elseif markerSettings[key] then
        return markerDropdown(category, setting, tooltip), setting
    elseif strings.messageDefaults[key] then
        local data = Settings.CreateSettingInitializerData(setting, {}, tooltip)
        data.messageKey = key
        local initializer = addon.messageInitializer(data)
        initializer:AddSearchTags(label)
        layout:AddInitializer(initializer)
        return initializer, setting
    end
    return Settings.CreateCheckbox(category, setting, tooltip), setting
end

local function linkControls(rows)
    local function link(parent, keys)
        local function enabled()
            return registered[parent]:GetValue()
        end
        for _, key in ipairs(keys) do
            rows[key]:SetParentInitializer(rows[parent], enabled)
        end
    end

    local function requireFeature(feature, keys, parent)
        if parent then link(parent, keys) end
        local setting = registered[feature]
        local function enabled() return setting:GetValue() end
        for _, key in ipairs(keys) do
            rows[key]:AddModifyPredicate(enabled)
            rows[key]:AddEvaluateStateCVar(setting:GetVariable())
        end
    end

    link("breaksEnabled", { "dungeons", "raids", "openWorld" })
    requireFeature("breaksEnabled", { "meals", "message", "ready", "doneMessage", "announceInterrupted",
        "interruptedMessage", "announceOutOfMana", "outOfManaMessage", "watchedSpell" })
    link("meals", { "message" })
    link("ready", { "doneMessage" })
    link("announceInterrupted", { "interruptedMessage" })
    rows.announceOutOfMana:AddModifyPredicate(addon.power.canWatch)
    link("announceOutOfMana", { "outOfManaMessage", "watchedSpell" })

    link("bannersEnabled", { "bannerDungeons", "bannerRaids", "bannerOpenWorld" })
    requireFeature("bannersEnabled", { "showOwnBanner", "sendBanner", "showBanners",
        "holdSound", "doneSound", "interruptedSound", "manaSound" })
    requireFeature("bannersEnabled", { "ownHold", "ownDone", "ownInterrupted", "ownMana" }, "showOwnBanner")
    requireFeature("bannersEnabled", { "shareHold", "shareDone", "shareInterrupted", "shareMana" }, "sendBanner")
    requireFeature("bannersEnabled", { "groupHold", "groupDone", "groupInterrupted", "groupMana" }, "showBanners")
    link("thankBuffers", { "thankDungeons", "thankRaids", "thankOpenWorld" })
    link("tankHealerMarks", { "markDungeons", "markRaids", "markOpenWorld", "tankMarker", "healerMarker",
        "keepMarkIcons", "restoreMarks" })
end

local function heading(name)
    local initializer = CreateSettingsListSectionHeaderInitializer(name)
    local separator = name == ""
    function initializer.GetExtent() return separator and 12 or 48 end
    function initializer:InitFrame(row)
        row:Init(self)
        if not row.HoldThePullRule then
            local rule = row:CreateTexture(nil, "ARTWORK")
            rule:SetPoint("BOTTOMLEFT", 7, 0)
            rule:SetPoint("BOTTOMRIGHT", -6, 0)
            rule:SetHeight(1)
            row.HoldThePullRule = rule
        end
        if separator then
            row.HoldThePullRule:SetColorTexture(1, 1, 1, 0.4)
        else
            row.Title:SetScale(1.35)
            row.Title:SetText("|cffFF5C33" .. name .. "|r")
            row.HoldThePullRule:SetColorTexture(1, 0.36, 0.2)
        end
        row.HoldThePullRule:Show()
    end
    function initializer.Resetter(_, row)
        row.HoldThePullRule:Hide()
        row.Title:SetScale(1)
    end
    return initializer
end

local function compactHeading(name, setting)
    local initializer = CreateSettingsListSectionHeaderInitializer(name)
    function initializer.GetExtent() return 24 end
    function initializer:InitFrame(row)
        row:Init(self)
        row.Title:SetScale(0.82)
        row.Title:SetPoint("TOPLEFT", 7, -4)
        local function refresh()
            row.Title:SetAlpha(setting:GetValue() and 1 or 0.5)
        end
        refresh()
        self.callback = Settings.SetOnValueChangedCallback(setting:GetVariable(), refresh)
    end
    function initializer:Resetter(row)
        self.callback:Unregister()
        self.callback = nil
        row.Title:SetPoint("TOPLEFT", 7, -16)
        row.Title:SetScale(1)
        row.Title:SetAlpha(1)
    end
    return initializer
end

local function actionButton(name, click, tooltip, label)
    local initializer = CreateSettingsButtonInitializer(label or name, name, click, tooltip, true)
    function initializer:InitFrame(row)
        row:Init(self)
        row.Button:SetWidth(row.Button:GetFontString():GetUnboundedStringWidth() + 32)
        if label then
            row.Text:ClearAllPoints()
            row.Text:SetPoint("LEFT", row, "LEFT", row:GetIndent() + 37, 0)
            row.Button:SetPoint("LEFT", row.Text, "RIGHT", 12, 0)
            local function refresh()
                row.Text:SetAlpha(registered.tankHealerMarks:GetValue() and 1 or 0.5)
            end
            refresh()
            row.cbrHandles:SetOnValueChangedCallback(registered.tankHealerMarks:GetVariable(), refresh)
        else
            row.Text:SetText("")
            row.Tooltip:Hide()
            row.Button:SetPoint("LEFT", row, "LEFT", 7, 0)
        end
    end
    function initializer.Resetter(_, row)
        row.Text:SetAlpha(1)
        row.Button:ClearAllPoints()
        row.Button:SetWidth(200)
        row:Release()
    end
    return initializer
end

local function register()
    if not Settings or addon.settings.category then return end
    if access.inCombat() then return end
    local category, layout = Settings.RegisterVerticalLayoutCategory(L.title)
    local rows = {}
    for _, section in ipairs(L.sections) do
        layout:AddInitializer(section.heading and heading(section.name)
            or CreateSettingsListSectionHeaderInitializer("|cffFF9C85" .. section.name .. "|r"))
        for index, option in ipairs(section) do
            local key = option[1]
            if key == "holdSound" then
                layout:AddInitializer(compactHeading(L.bannerSounds, registered.bannersEnabled))
            end
            rows[key], registered[key] = registerControl(category, layout, unpack(option))
            if index == 1 and not section.heading then
                layout:AddInitializer(compactHeading(L.worksIn, registered[key]))
            end
        end
        if section.preview then
            layout:AddInitializer(actionButton(L.preview, access.preview, L.previewTooltip))
        elseif section.restoreMarks then
            rows.restoreMarks = actionButton(L.restoreMarksButton, addon.partyMarks.restore,
                L.restoreMarksTooltip, L.restoreMarks)
            layout:AddInitializer(rows.restoreMarks)
        end
    end
    layout:AddInitializer(heading(""))
    layout:AddInitializer(actionButton(L.resetSettings, confirmReset, L.resetSettingsTooltip))
    linkControls(rows)
    Settings.RegisterAddOnCategory(category)
    addon.settings.category = category
end

addon.settings = { load = load, save = save, register = register, set = set, bannerSound = bannerSound }
