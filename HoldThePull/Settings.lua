local _, addon = ...
local strings, access = addon.strings, addon.access
local L = strings.enUS

local registered = {}
local resetting = false
local pausedNotice
local markerSettings = { tankMarker = true, healerMarker = true }

-- The first 1.3.0 load resets preferences, but a reload can still owe a group a finish.
local runtimeKeys = {
    resumeBreak = true, midBreak = true, midDrinkChannels = true,
    midDrinkWarning = true, midDrinkBannerChannels = true,
    peerHolds = true, blockedMana = true, manaSent = true, thankBufferServerCooldowns = true,
    lastSeenVersion = true, seenVersions = true,
}

local function load()
    if type(HoldThePullDB) ~= "table" then HoldThePullDB = {} end
    local db = HoldThePullDB
    local freshInstall = next(db) == nil
    if db.settingsVersion ~= 130 then
        for key in pairs(db) do
            if not runtimeKeys[key] then db[key] = nil end
        end
    end
    db.enabled = db.enabled ~= false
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
    for key in pairs(strings.messageDefaults) do
        db[key] = strings.cleanMessage(key, db[key])
    end
    if type(db.watchedSpell) ~= "string" then db.watchedSpell = "" end

    if type(db.minimap) ~= "table" then db.minimap = {} end
    local minimap = db.minimap
    if type(minimap.hide) ~= "boolean" then minimap.hide = false end
    local position = minimap.minimapPos
    if type(position) ~= "number" or position ~= position or math.abs(position) == math.huge then
        minimap.minimapPos = nil
    end
    db.settingsVersion = 130
    return freshInstall
end

local function refreshPausedNotice()
    if pausedNotice then pausedNotice:SetShown(not HoldThePullDB.enabled) end
end

local function changed(key, deferMarks)
    if key == "announceOutOfMana" or key == "watchedSpell" then return end
    if markerSettings[key] or key == "keepMarkIcons"
        or key == "markDungeons" or key == "markRaids" or key == "markOpenWorld" then
        addon.partyMarks.update()
        return
    end
    if key == "enabled" or key == "tankHealerMarks" then
        if not deferMarks then addon.partyMarks.update(true) end
        if key ~= "enabled" then return end
        refreshPausedNotice()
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

local function resetBlocked()
    if not access.inCombat() then return false end
    strings.localMessage(L.resetInCombat)
    return true
end

local function resetSettings()
    if resetBlocked() then return true end
    resetting = true
    addon.discardMessageDrafts()
    local db = HoldThePullDB
    db.enabled = true
    refreshPausedNotice()
    -- On a non-mana class the proxy can't write the shared preference.
    db.announceOutOfMana = true
    for _, setting in pairs(registered) do setting:SetValueToDefault() end
    resetting = false
    addon.minimap.refresh()
    addon.partyMarks.update(true)
    addon.runtime.update("reset")
end

local function confirmReset()
    if resetBlocked() then return end
    StaticPopupDialogs.HOLDTHEPULL_RESET = {
        text = L.resetConfirm, button1 = L.resetMessage, button2 = CANCEL,
        OnAccept = resetSettings, hideOnEscape = true, whileDead = true, fullScreenCover = true,
    }
    StaticPopup_Show("HOLDTHEPULL_RESET")
end

local function set(key, value, deferMarks)
    if registered[key] then
        registered[key]:SetValue(value)
    else
        HoldThePullDB[key] = value
        changed(key, deferMarks)
    end
end

local function save()
    for key in pairs(strings.messageDefaults) do
        HoldThePullDB[key] = addon.readPendingMessage(key) or strings.cleanMessage(key, HoldThePullDB[key])
    end
end

local function spellChoices()
    local container = Settings.CreateControlTextContainer()
    container:Add("", L.anySpell)
    local selected = HoldThePullDB.watchedSpell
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
        if row.Button then
            row.Button:SetPoint("LEFT", row, "LEFT", 197, offset)
            row.Text:SetPoint("RIGHT", row.Button, "LEFT", -6, 0)
            row.Tooltip:SetPoint("BOTTOMRIGHT", row.Button, "BOTTOMLEFT", -6, 0)
            if not row.HoldThePullPaused then
                row.HoldThePullPaused = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
                row.HoldThePullPaused:SetPoint("RIGHT", -20, offset)
                row.HoldThePullPaused:SetText(L.paused)
            end
            pausedNotice = row.HoldThePullPaused
            refreshPausedNotice()
        else
            row.Text:SetPoint("RIGHT", -6, offset)
            row.Tooltip:SetPoint("BOTTOMRIGHT", -6, 0)
        end
    end
    function initializer.Resetter(_, row)
        row.Checkbox:SetPoint("LEFT", row, "CENTER", -80, 0)
        if row.Button then
            row.HoldThePullPaused:Hide()
            pausedNotice = nil
            row.Button:SetPoint("LEFT", row.Checkbox, "RIGHT", 5, 0)
        end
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
    elseif key == "announceOutOfMana" then
        -- The saved preference is shared. Other classes show it as off without changing it.
        setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.Boolean, label,
            addon.power.canWatch,
            function() return addon.power.canWatch() and HoldThePullDB.announceOutOfMana end,
            function(value) if addon.power.canWatch() then HoldThePullDB.announceOutOfMana = value end end)
    else
        setting = Settings.RegisterAddOnSetting(category, variable, key, HoldThePullDB, type(default), label, default)
    end
    local previous = setting:GetValue()
    setting:SetValueChangedCallback(function()
        -- Settings also sends notifications when reverting an unchanged value.
        local current = setting:GetValue()
        if previous == current then return end
        previous = current
        if not resetting then changed(key) end
    end)

    if key == "showWhatsNew" then
        return CreateSettingsCheckboxWithButtonInitializer(setting, L.viewChangelog, addon.whatsNew.show,
            nil, false, tooltip), setting
    elseif key == "watchedSpell" or markerSettings[key] then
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
    { heading = "own", "ownHold", "ownDone", "ownInterrupted", "ownMana" },
    { heading = "share", "shareHold", "shareDone", "shareInterrupted", "shareMana" },
    { heading = "group", "groupHold", "groupDone", "groupInterrupted", "groupMana" },
    { "holdSound", "doneSound", "interruptedSound", "manaSound" },
}

local function hasLocation(section)
    for i = 2, 4 do
        if registered[section[i][1]]:GetValue() then return true end
    end
    return false
end

local function linkControls(rows)
    local active = {}
    local spell = rows.watchedSpell
    local function link(parent, key)
        rows[key]:SetParentInitializer(rows[parent], function() return registered[parent]:GetValue() end)
    end

    local function linkSection(section)
        local feature = section[1][1]
        local function enabled() return registered[feature]:GetValue() and hasLocation(section) end
        local function watch(row)
            for i = 1, 4 do row:AddEvaluateStateCVar(registered[section[i][1]]:GetVariable()) end
        end
        active[feature] = enabled
        if feature == "breaksEnabled" or feature == "bannersEnabled" then watch(spell) end
        for i = 2, 4 do link(feature, section[i][1]) end
        for i = 5, #section do
            local key = section[i][1]
            if key ~= "watchedSpell" then
                local row = rows[key]
                if section.extra then row:SetParentInitializer(rows[feature]) end
                row:AddModifyPredicate(enabled)
                watch(row)
            end
        end
    end

    for _, section in ipairs(L.sections) do
        if not section.heading then linkSection(section) end
    end
    link("meals", "message")
    link("ready", "doneMessage")
    link("announceInterrupted", "interruptedMessage")
    link("announceOutOfMana", "outOfManaMessage")
    link("tankHealerMarks", "restoreMarks")

    for _, key in ipairs({ "announceOutOfMana", "ownMana", "shareMana" }) do
        rows[key]:AddModifyPredicate(addon.power.canWatch)
        spell:AddEvaluateStateCVar(registered[key]:GetVariable())
    end
    spell:AddModifyPredicate(addon.power.canWatch)
    spell:AddModifyPredicate(function()
        return active.breaksEnabled() and registered.announceOutOfMana:GetValue()
            or active.bannersEnabled() and (registered.ownMana:GetValue() or registered.shareMana:GetValue())
    end)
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
local function checkGroup(name, section, height, requireLocation)
    local group = Settings.CreateElementInitializer("BackdropTemplate", { name = name })
    local cells, labels, callbacks = {}, {}, {}
    local panel
    group:AddSearchTags(name)
    function group.GetExtent() return height end

    function group.addBox(initializer, x, y, width)
        local cell = CreateFrame("Frame", nil, panel, "SettingsCheckboxControlTemplate")
        function cell.GetElementData() return initializer end
        cell:SetSize(width or 30, 35)
        cell:SetPoint("TOPLEFT", x, -y)
        cell.Checkbox:SetPoint("LEFT", 0, 0)
        cell.Tooltip:SetPoint("BOTTOMRIGHT")
        if not width then cell.Text:Hide() end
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
        local enabled = registered[section[1][1]]:GetValue() and (not requireLocation or hasLocation(section))
        local color = enabled and NORMAL_FONT_COLOR or GRAY_FONT_COLOR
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
            if cell.Text:IsShown() then
                cell.Text:SetPoint("LEFT", 34, 0)
                cell.Text:SetPoint("RIGHT", 0, 0)
            end
        end
        refresh()
        for i = 1, requireLocation and 4 or 1 do
            local variable = registered[section[i][1]]:GetVariable()
            callbacks[i] = Settings.SetOnValueChangedCallback(variable, refresh)
        end
        panel:Show()
    end
    function group.Resetter()
        for _, callback in ipairs(callbacks) do callback:Unregister() end
        for _, cell in ipairs(cells) do cell:Release() end
        panel:Hide()
        panel:ClearAllPoints()
    end
    return group
end

local function locations(rows, section)
    local padding = section.preview and 16 or 0
    local name = section.extra and section.name .. " - " .. L.worksIn or L.worksIn
    local group = checkGroup(name, section, 35 + 2 * padding)
    if section.extra then group:SetParentInitializer(rows[section[1][1]]) end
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
    local group = checkGroup(L.bannerSounds, section, 226, true)
    group:AddSearchTags(section.name)
    for _, column in ipairs(bannerColumns) do
        if column.heading then group:AddSearchTags(section[column.heading][1]) end
    end
    for _, key in ipairs(bannerColumns[1]) do group:AddSearchTags(registered[key]:GetName()) end
    function group:populate(panel)
        divider(panel, -40, 0)
        for i, key in ipairs(bannerColumns[1]) do
            self.addLabel(registered[key]:GetName(), 37, 18 + i * 44, "GameFontNormal")
        end
        for index, column in ipairs(bannerColumns) do
            local x = 182 + (index - 1) * 128
            local heading = section[column.heading]
            self.addLabel(heading and heading[1] or L.bannerSounds, x, 18, "GameFontNormal",
                heading and heading[2] or L.bannerSoundsTooltip)
            for i, key in ipairs(column) do self.addBox(rows[key], x - 15, i * 44) end
        end
    end
    return group
end

local function actionButton(name, click, tooltip, label)
    local initializer = CreateSettingsButtonInitializer(label or name, name, click, tooltip, tooltip ~= nil)
    initializer.GetExtent = rowHeight
    function initializer:InitFrame(row)
        row:Init(self)
        local width = label and 65 or (name == L.resetSettings and 250 or 125)
        row.Button:SetWidth(math.max(width, row.Button:GetFontString():GetUnboundedStringWidth() + 24))
        if label then
            row.Button:ClearAllPoints()
            row.Button:SetPoint("RIGHT", row, "RIGHT", -20, 0)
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
            row.Button:SetPoint("LEFT", row, "LEFT", 5, 0)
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

-- Each layout keeps its own tabs when the list reuses the outer row.
local function addTabs(pages, layout, category, name)
    pages[#pages + 1] = { category = category, name = name }
    local initializer = Settings.CreateElementInitializer("BackdropTemplate", {})
    local tabs, panel = {}
    function initializer.GetExtent() return 40 end
    function initializer.InitFrame(_, row)
        if not panel then
            panel = CreateFrame("Frame", nil, row)
            local x = 5
            for index, page in ipairs(pages) do
                local tab = CreateFrame("Button", nil, panel, "MinimalTabTemplate")
                tab.Text:SetText(page.name)
                local width = tab.Text:GetStringWidth() + 40
                tab:SetWidth(width)
                tab:SetPoint("LEFT", x, 0)
                x = x + width + 5
                tab:SetScript("OnClick", function()
                    if page.category ~= category then Settings.OpenToCategory(page.category:GetID()) end
                end)
                tabs[index] = tab
            end
        end
        panel:SetParent(row)
        panel:SetAllPoints(row)
        for index, tab in ipairs(tabs) do tab:SetSelected(pages[index].category == category) end
        panel:Show()
    end
    function initializer.Resetter()
        panel:Hide()
        panel:ClearAllPoints()
    end
    layout:AddInitializer(initializer)
end

local function register()
    if not Settings or addon.settings.category then return end
    if access.inCombat() then return end
    local parent, main = Settings.RegisterVerticalLayoutCategory(L.title)
    local rows, pages, extras, extraLayout = {}, {}
    addTabs(pages, main, parent, L.general)
    for _, section in ipairs(L.sections) do
        local category, layout = parent, main
        if section.extra and extras then
            category, layout = extras, extraLayout
        elseif not section.heading then
            local name = section.extra and L.extras or section.name
            category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, name)
            addTabs(pages, layout, category, name)
            if section.extra then extras, extraLayout = category, layout end
        end
        if section.extra then layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.name)) end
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
        end
    end
    for index, initializer in extraLayout:EnumerateInitializers() do
        if index > 1 then initializer:AddSearchTags(L.extras) end
    end
    main:AddInitializer(actionButton(L.resetSettings, confirmReset, L.resetSettingsTooltip))
    linkControls(rows)
    Settings.RegisterAddOnCategory(parent)
    addon.settings.category = parent
end

addon.settings = { load = load, save = save, register = register, set = set }
