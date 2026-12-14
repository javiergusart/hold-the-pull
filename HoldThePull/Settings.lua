local _, addon = ...
local strings, access = addon.strings, addon.access
local L = strings.enUS

local registered = {}
local markerSettings = { tankMarker = true, healerMarker = true }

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
    db.manaPercent, db.needMana = nil, nil
    db.fortitude = nil
    if type(db.sound) == "boolean" then
        db.ownBannerSound, db.otherBannerSound = db.sound, db.sound
    end
    db.sound = nil
    if type(db.announceInterrupted) ~= "boolean" and type(db.ready) == "boolean" then
        db.announceInterrupted = db.ready
    end
    if db.manaDungeons == nil then db.manaDungeons = db.dungeons end
    if db.manaOpenWorld == nil then db.manaOpenWorld = db.openWorld end
    if db.manaRaids == nil and db.announceOutOfMana == true then db.manaRaids = db.raids ~= false end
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
    if key == "announceOutOfMana" or key == "watchedSpell" then return end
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
    setting:SetValueChangedCallback(function() changed(key) end)

    if key == "watchedSpell" then
        return Settings.CreateDropdown(category, setting, spellChoices, tooltip), setting
    elseif markerSettings[key] then
        return Settings.CreateDropdown(category, setting, markerChoices, tooltip), setting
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
    -- Parent links also indent a row. Reserve them for a feature's own options.
    local function requireAlerts(row, predicate)
        row:AddModifyPredicate(function()
            return registered.enabled:GetValue() and (not predicate or predicate())
        end)
        row:AddEvaluateStateCVar(registered.enabled:GetVariable())
    end
    local function link(parent, keys, grandparent)
        local function enabled()
            return registered[parent]:GetValue() and (not grandparent or registered[grandparent]:GetValue())
        end
        for _, key in ipairs(keys) do
            rows[key]:SetParentInitializer(rows[parent], enabled)
            requireAlerts(rows[key])
            if grandparent then rows[key]:AddEvaluateStateCVar(registered[grandparent]:GetVariable()) end
        end
    end

    for _, key in ipairs({ "partyChat", "raidChat", "drinks", "foods", "ready", "announceInterrupted",
        "dungeons", "raids", "openWorld", "sendBanner", "showBanners", "thankBuffers", "tankHealerMarks" }) do
        requireAlerts(rows[key])
    end
    local function chatEnabled()
        return registered.partyChat:GetValue() or registered.raidChat:GetValue()
    end
    for key in pairs(strings.messageDefaults) do
        rows[key]:AddModifyPredicate(chatEnabled)
        rows[key]:AddEvaluateStateCVar(registered.partyChat:GetVariable())
        rows[key]:AddEvaluateStateCVar(registered.raidChat:GetVariable())
    end
    requireAlerts(rows.announceOutOfMana, addon.power.canWatch)
    link("announceOutOfMana", { "watchedSpell", "manaDungeons", "manaRaids", "manaOpenWorld" })
    requireAlerts(rows.showOwnBanner, function() return registered.sendBanner:GetValue() end)
    rows.showOwnBanner:AddEvaluateStateCVar(registered.sendBanner:GetVariable())
    link("showOwnBanner", { "ownBannerSound" }, "sendBanner")
    link("showBanners", { "otherBannerSound" })
    link("thankBuffers", { "thankDungeons", "thankRaids", "thankOpenWorld" })
    link("tankHealerMarks", { "tankMarker", "healerMarker", "keepMarkIcons", "showMarksInRaids", "restoreMarks" })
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
        elseif section.restoreMarks then
            rows.restoreMarks = CreateSettingsButtonInitializer(
                L.restoreMarks, L.restoreMarksButton, addon.partyMarks.restore, L.restoreMarksTooltip, true)
            layout:AddInitializer(rows.restoreMarks)
        end
    end
    linkControls(rows)
    Settings.RegisterAddOnCategory(category)
    addon.settings.category = category
end

addon.settings = { load = load, save = save, register = register, set = set }
