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
    if access.inCombat() then return true end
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

-- Forever adds nine units between list elements.
local function rowHeight() return 35 end

local function dropdown(category, setting, choices, tooltip)
    local initializer = Settings.CreateDropdown(category, setting, choices, tooltip)
    initializer.GetExtent = rowHeight
    function initializer:InitFrame(row)
        row:Init(self)
        row.Control:SetPoint("LEFT", row, "LEFT", 197, 3)
        row.Text:SetPoint("LEFT", 20, 0)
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

local function checkbox(layout, initializer, first)
    function initializer.GetExtent() return first and 40 or 35 end
    function initializer:InitFrame(row)
        row:Init(self)
        local indent, offset = row:GetIndent(), first and -2 or 0
        row.Checkbox:SetPoint("LEFT", indent + 2, offset)
        row.Text:SetPoint("LEFT", indent + 37, offset)
        row.Text:SetPoint("RIGHT", -6, offset)
        row.Tooltip:SetPoint("BOTTOMRIGHT", -6, 0)
    end
    function initializer.Resetter(_, row)
        row.Checkbox:SetPoint("LEFT", row, "CENTER", -80, 0)
        row.Tooltip:SetPoint("BOTTOMRIGHT", row, "BOTTOM", -80, 0)
        row:Release()
    end
    layout:AddInitializer(initializer)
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

    if key == "watchedSpell" or markerSettings[key] then
        return dropdown(category, setting, markerSettings[key] and markerChoices or spellChoices, tooltip), setting
    elseif strings.messageDefaults[key] then
        local data = Settings.CreateSettingInitializerData(setting, {}, tooltip)
        data.messageKey = key
        local initializer = addon.messageInitializer(data)
        layout:AddInitializer(initializer)
        return initializer, setting
    end
    return Settings.CreateCheckboxInitializer(setting, nil, tooltip), setting
end

local bannerColumns = {
    { master = "showOwnBanner", "ownHold", "ownDone", "ownInterrupted", "ownMana" },
    { master = "sendBanner", "shareHold", "shareDone", "shareInterrupted", "shareMana" },
    { master = "showBanners", "groupHold", "groupDone", "groupInterrupted", "groupMana" },
    { "holdSound", "doneSound", "interruptedSound", "manaSound" },
}

local function linkControls(rows)
    local function link(parent, keys)
        local function enabled()
            return registered[parent]:GetValue()
        end
        for _, key in ipairs(keys) do
            rows[key]:SetParentInitializer(rows[parent], enabled)
        end
    end

    local function requireFeature(feature, keys)
        local setting = registered[feature]
        local function enabled() return setting:GetValue() end
        for _, key in ipairs(keys) do
            rows[key]:AddModifyPredicate(enabled)
            rows[key]:AddEvaluateStateCVar(setting:GetVariable())
        end
    end

    link("breaksEnabled", { "dungeons", "raids", "openWorld" })
    requireFeature("breaksEnabled", { "meals", "message", "ready", "doneMessage", "announceInterrupted",
        "interruptedMessage", "announceOutOfMana", "outOfManaMessage" })
    link("meals", { "message" })
    link("ready", { "doneMessage" })
    link("announceInterrupted", { "interruptedMessage" })
    rows.announceOutOfMana:AddModifyPredicate(addon.power.canWatch)
    link("announceOutOfMana", { "outOfManaMessage" })
    rows.watchedSpell:AddModifyPredicate(addon.power.canWatch)

    link("bannersEnabled", { "bannerDungeons", "bannerRaids", "bannerOpenWorld" })
    for _, column in ipairs(bannerColumns) do
        requireFeature("bannersEnabled", column)
    end
    link("thankBuffers", { "thankDungeons", "thankRaids", "thankOpenWorld" })
    link("tankHealerMarks", { "markDungeons", "markRaids", "markOpenWorld", "tankMarker", "healerMarker",
        "keepMarkIcons", "restoreMarks" })
end

local function divider(frame, y, right)
    local rule = frame:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", 4, y)
    rule:SetPoint("TOPRIGHT", right, y)
    rule:SetHeight(1)
    rule:SetColorTexture(1, 1, 1, 0.25)
    return rule
end

-- The list pools the outer frame. Each group keeps its own native controls.
local function checkGroup(name, feature, height)
    local group = Settings.CreateElementInitializer("BackdropTemplate", { name = name })
    local cells, labels = {}, {}
    local panel, callback
    group:AddSearchTags(name)
    function group.GetExtent() return height end

    function group.addBox(initializer, x, y, width, column)
        local cell = CreateFrame("Frame", nil, panel, "SettingsCheckboxControlTemplate")
        function cell.GetElementData() return initializer end
        cell:SetSize(width or 30, 35)
        cell:SetPoint("TOPLEFT", x, -y)
        cell.Checkbox:SetPoint("LEFT", 0, 0)
        cell.Tooltip:SetPoint("BOTTOMRIGHT")
        if not width then cell.Text:Hide() end
        if column and column.master and not HoldThePullDB[column.master] then
            -- Keep a saved column mute until the player picks an individual event.
            cell.mutedBy = column.master
            local change = cell.OnCheckboxValueChanged
            function cell:OnCheckboxValueChanged(value)
                if not HoldThePullDB[self.mutedBy] then
                    for _, key in ipairs(column) do HoldThePullDB[key] = false end
                    HoldThePullDB[self.mutedBy] = true
                end
                change(self, value)
            end
        end
        cells[#cells + 1] = cell
    end

    function group.addLabel(text, x, y, font, tooltip)
        local label = panel:CreateFontString(nil, "ARTWORK", font)
        label:SetText(text)
        label:SetPoint(tooltip and "CENTER" or "LEFT", panel, "TOPLEFT", x, -y)
        if tooltip then
            local hover = CreateFrame("Frame", nil, panel)
            hover:SetAllPoints(label)
            Mixin(hover, DefaultTooltipMixin)
            hover:OnLoad()
            hover:SetTooltipFunc(function() Settings.InitTooltip(text, tooltip) end)
        end
        labels[#labels + 1] = label
    end

    local function refresh()
        local color = feature:GetValue() and NORMAL_FONT_COLOR or GRAY_FONT_COLOR
        for _, label in ipairs(labels) do label:SetTextColor(color:GetRGB()) end
    end

    function group:InitFrame(row)
        if not panel then
            panel = CreateFrame("Frame", nil, row)
            self:populate(panel)
        end
        panel:SetParent(row)
        panel:SetAllPoints(row)
        for _, cell in ipairs(cells) do
            cell:Init(cell:GetElementData())
            if cell.mutedBy and not HoldThePullDB[cell.mutedBy] then cell.Checkbox:SetChecked(false) end
            if cell.Text:IsShown() then
                cell.Text:SetPoint("LEFT", 34, 0)
                cell.Text:SetPoint("RIGHT", 0, 0)
            end
        end
        refresh()
        callback = Settings.SetOnValueChangedCallback(feature:GetVariable(), refresh)
        panel:Show()
    end
    function group.Resetter()
        callback:Unregister()
        for _, cell in ipairs(cells) do cell:Release() end
        panel:Hide()
        panel:ClearAllPoints()
    end
    return group
end

local function locations(rows, section)
    local padding = section.preview and 16 or 0
    local group = checkGroup(L.worksIn, registered[section[1][1]], 35 + 2 * padding)
    group:AddSearchTags(section.name)
    for i = 2, 4 do group:AddSearchTags(section[i][3]) end
    function group:populate()
        self.addLabel(L.worksIn, 20, 17.5 + padding, "GameFontNormalSmall")
        for i = 2, 4 do
            self.addBox(rows[section[i][1]], 122 + (i - 2) * 160, padding, 160)
        end
    end
    return group
end

local function bannerGrid(rows, section)
    local group = checkGroup(L.bannerSounds, registered.bannersEnabled, 226)
    group:AddSearchTags(section.name)
    for _, column in ipairs(bannerColumns) do
        if column.master then group:AddSearchTags(registered[column.master]:GetName()) end
    end
    for _, key in ipairs(bannerColumns[1]) do group:AddSearchTags(registered[key]:GetName()) end
    function group:populate(panel)
        divider(panel, -40, 0)
        for i, key in ipairs(bannerColumns[1]) do
            self.addLabel(registered[key]:GetName(), 37, 18 + i * 44, "GameFontNormal")
        end
        for index, column in ipairs(bannerColumns) do
            local x = 182 + (index - 1) * 128
            local heading = rows[column.master]
            self.addLabel(heading and heading:GetName() or L.bannerSounds, x, 18, "GameFontNormal",
                heading and heading:GetTooltip() or L.bannerSoundsTooltip)
            for i, key in ipairs(column) do self.addBox(rows[key], x - 15, i * 44, nil, column) end
        end
    end
    return group
end

local function actionButton(name, click, tooltip, label)
    local initializer = CreateSettingsButtonInitializer(label or name, name, click, tooltip, true)
    initializer.GetExtent = rowHeight
    function initializer:InitFrame(row)
        row:Init(self)
        local width = label and 65 or (name == L.resetSettings and 250 or 125)
        row.Button:SetWidth(math.max(width, row.Button:GetFontString():GetUnboundedStringWidth() + 24))
        row.Button:SetPoint("LEFT", row, "LEFT", label and 197 or 5, 0)
        if label then
            row.Text:SetWordWrap(true)
            row.Text:SetPoint("LEFT", 20, 0)
            row.Text:SetPoint("RIGHT", row.Button, "LEFT", -60, 0)
            row.Tooltip:SetPoint("BOTTOMRIGHT", row.Button, "BOTTOMLEFT", -6, 0)
            local function refresh()
                row:DisplayEnabled(registered.tankHealerMarks:GetValue())
            end
            refresh()
            row.cbrHandles:SetOnValueChangedCallback(registered.tankHealerMarks:GetVariable(), refresh)
        else
            row.Text:SetText("")
            row.Tooltip:Hide()
            if name == L.resetSettings then
                row.HoldThePullRule = row.HoldThePullRule or divider(row, 4.5, -20)
                row.HoldThePullRule:Show()
            end
        end
    end
    function initializer.Resetter(_, row)
        if row.HoldThePullRule then row.HoldThePullRule:Hide() end
        row.Text:SetWordWrap(false)
        row.Tooltip:SetPoint("BOTTOMRIGHT", row, "BOTTOM", -80, 0)
        row.Button:ClearAllPoints()
        row.Button:SetWidth(200)
        row:Release()
    end
    return initializer
end

local function register()
    if not Settings or addon.settings.category then return end
    if access.inCombat() then return end
    local parent, main = Settings.RegisterVerticalLayoutCategory(L.title)
    local rows, extraTag = {}
    for _, section in ipairs(L.sections) do
        local category, layout = parent, main
        if not section.heading then
            category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, section.name)
        elseif not section[1] then
            extraTag = section.name
        end
        for index, option in ipairs(section) do
            local key, default = unpack(option)
            local initializer, setting = registerControl(category, layout, unpack(option))
            rows[key], registered[key] = initializer, setting
            if type(default) == "boolean" and (section.heading or index == 1 or index > 4 and not section.preview) then
                checkbox(layout, initializer, index == 1)
            end
            if not section.heading and index == 4 then layout:AddInitializer(locations(rows, section)) end
        end
        if section.preview then
            layout:AddInitializer(bannerGrid(rows, section))
            layout:AddInitializer(actionButton(L.preview, access.preview, L.previewTooltip))
        elseif section.restoreMarks then
            rows.restoreMarks = actionButton(L.restoreMarksButton, addon.partyMarks.restore,
                L.restoreMarksTooltip, L.restoreMarks)
            layout:AddInitializer(rows.restoreMarks)
        elseif section.heading and section[1] then
            layout:AddInitializer(actionButton(L.resetSettings, confirmReset, L.resetSettingsTooltip))
        end
        if extraTag and section[1] then
            for _, initializer in layout:EnumerateInitializers() do initializer:AddSearchTags(extraTag) end
        end
    end
    linkControls(rows)
    Settings.RegisterAddOnCategory(parent)
    addon.settings.category = parent
end

addon.settings = { load = load, save = save, register = register, set = set, bannerSound = bannerSound }
