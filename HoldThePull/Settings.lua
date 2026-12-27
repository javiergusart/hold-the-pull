local _, addon = ...
local strings, access = addon.strings, addon.access
local L = strings.enUS

local registered, previous, retry, pendingRevert, revertScheduled, liveWrite = {}, {}, {}, {}, {}, {}
local profiles = addon.profiles
local refreshingKey, deferMarkerUpdate, selectingProfile, registrationAttempted
local pausedNotice
local markerSettings = profiles.markerSettings

local function refreshPausedNotice()
    if pausedNotice then pausedNotice:SetShown(not addon.character.enabled) end
end

local function changed(key, deferMarks)
    if key == "watchedSpell" then return addon.comms.cancelPendingMana(false) end
    if key == "announceOutOfMana" then
        if not addon.profile.announceOutOfMana then addon.comms.cancelManaChat() end
        return
    end
    if key == "profileID" then return end
    if key == "keepMarkIcons" then return addon.partyMarks.updateParty() end
    if markerSettings[key] or key == "tankHealerMarks"
        or key == "markDungeons" or key == "markRaids" or key == "markOpenWorld" then
        addon.partyMarks.update()
        return
    end
    if key == "enabled" then
        refreshPausedNotice()
        addon.comms.notifyBannerFailure()
        addon.runtime.update(key)
        if not deferMarks then addon.partyMarks.update() end
        return
    end
    if key == "showWhatsNew" then
        if not HoldThePullDB.showWhatsNew then addon.whatsNew.skipAutomatic() end
        return
    end
    if key == "minimap" or key == "showCompartment" then
        addon.minimap.refresh()
    elseif strings.messageDefaults[key] then
        addon.discardPendingMessage(key)
    else
        addon.comms.notifyBannerFailure()
        addon.runtime.update(key)
    end
end

local manaCheckboxes = { "announceOutOfMana", "ownMana", "shareMana" }
local isManaCheckbox = { announceOutOfMana = true, ownMana = true, shareMana = true }
local sentCanWatch = {}
local function tryNotify(key)
    local setting = registered[key]
    if not setting then return true end
    previous[key], retry[key], pendingRevert[key] = setting:GetValue(), nil, nil
    if isManaCheckbox[key] then sentCanWatch[key] = addon.power.canWatch() end
    local before = refreshingKey
    refreshingKey = key
    local ok, problem = pcall(Settings.NotifyUpdate, setting:GetVariable())
    refreshingKey = before
    if not ok then retry[key] = true end
    return ok, problem
end

local function notify(key)
    local ok, problem = tryNotify(key)
    if not ok then error(problem, 0) end
end

local function deferRevert(key)
    pendingRevert[key] = true
    if revertScheduled[key] then return end
    revertScheduled[key] = true
    C_Timer.After(0, function()
        revertScheduled[key] = nil
        if pendingRevert[key] and not profiles.available(key) then
            pendingRevert[key] = nil
            addon.protect(notify, key)
        end
    end)
end

local function refreshProfileList()
    notify("profileID")
end

local function notifySpells()
    -- Notifying an unchanged checkbox plays its click sound.
    local canWatch, failed, firstError = addon.power.canWatch(), false, nil
    local function deliver(key)
        local ok, problem = tryNotify(key)
        if not ok and not failed then failed, firstError = true, problem end
    end
    for _, key in ipairs(manaCheckboxes) do
        if retry[key] or sentCanWatch[key] ~= canWatch then
            sentCanWatch[key] = canWatch
            deliver(key)
        end
    end
    deliver("watchedSpell")
    if failed then error(firstError, 0) end
end

local function refreshSpells()
    notifySpells()
end

local function notifySettings(tab)
    local failed, firstError = false, nil
    local function deliver(key)
        local ok, problem = tryNotify(key)
        if not ok and not failed then failed, firstError = true, problem end
    end
    -- Settings updates the profile dropdown itself after a selection.
    if not tab and selectingProfile ~= addon.character.profileID then deliver("profileID") end
    for key, tabOwner in pairs(profiles.tabs) do
        if not tab or tab == tabOwner then
            local setting, last = registered[key], previous[key]
            if setting and (type(last) ~= "boolean" or retry[key] or setting:GetValue() ~= last) then
                deliver(key)
            end
        end
    end
    if tab ~= "extras" then deliver("watchedSpell") end
    if failed then error(firstError, 0) end
end

local function refreshSettings(tab)
    local failed, firstError = false, nil
    local function run(fn, ...)
        local ok, problem = pcall(fn, ...)
        if not ok and not failed then failed, firstError = true, problem end
    end
    run(notifySettings, tab)
    run(refreshPausedNotice)
    run(addon.comms.notifyBannerFailure)
    if not tab or tab == "extras" then
        pcall(addon.thankBuffers.onEvent, "SETTINGS")
        run(addon.partyMarks.update)
    end
    if failed then error(firstError, 0) end
end

local function set(key, value, deferMarks)
    if registered[key] then
        local before = deferMarkerUpdate
        deferMarkerUpdate = deferMarks
        local ok, problem = pcall(registered[key].SetValue, registered[key], value)
        deferMarkerUpdate = before
        if not ok then error(problem, 0) end
    elseif key == "enabled" then
        addon.character.enabled = value
        changed(key, deferMarks)
    end
end

local function save()
    for key in pairs(strings.messageDefaults) do
        if profiles.available(key) then
            addon.profile[key] = addon.readPendingMessage(key) or strings.cleanMessage(key, addon.profile[key])
        end
    end
end

local function spellChoices()
    local container = Settings.CreateControlTextContainer()
    container:Add("", L.anySpell)
    local selected = addon.power.canWatch() and addon.character.watchedSpell or ""
    local choices, listed = addon.spellBook.choices(), selected == ""
    for _, choice in ipairs(choices) do listed = listed or choice.key == selected end
    -- A rank can load after its spell, so a spell you know may not be in the list yet.
    if not listed then container:Add(selected, addon.spellBook.name(selected) or L.unavailableSpell) end
    for _, choice in ipairs(choices) do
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

local function owner(key)
    if profiles.tabs[key] then return addon.profile end
    if key == "enabled" or key == "watchedSpell" or key == "profileID" then return addon.character end
    return HoldThePullDB
end

local function proxy(category, key, default, label)
    local variable = "HoldThePull" .. key:sub(1, 1):upper() .. key:sub(2)
    local function get()
        if key == "minimap" then return not HoldThePullDB.minimap.hide end
        if key == "watchedSpell" and not addon.power.canWatch() then return "" end
        if type(default) == "boolean" and not profiles.available(key) then return false end
        return owner(key)[key]
    end
    local function write(value)
        if key == "profileID" then return profiles.switch(value) end
        if markerSettings[key] and not profiles.validMarker(value) then return false end
        if key == "minimap" then
            HoldThePullDB.minimap.hide = not value
            return true
        end
        if not profiles.available(key) or key == "watchedSpell" and not addon.power.canWatch() then
            if isManaCheckbox[key] then deferRevert(key) end
            return not strings.messageDefaults[key]
        end
        local saved = strings.messageDefaults[key] and strings.cleanMessage(key, value) or value
        owner(key)[key] = saved
        return saved == value
    end
    -- Forever locks a setting while it writes. An error that escapes here would keep it locked until a reload.
    local function put(value)
        local before = selectingProfile
        if key == "profileID" then selectingProfile = value end
        local ok, accepted = addon.protect(write, value)
        selectingProfile = before
        if ok and key ~= "profileID" then liveWrite[key] = true end
        if not ok or not accepted then addon.protect(Settings.NotifyUpdate, variable) end
    end
    -- Blizzard runs its own default writes before the category event. Handle the whole reset there.
    local setting = Settings.RegisterProxySetting(category, variable, type(default), label,
        Settings.CannotDefault, get, put)
    registered[key] = setting
    previous[key] = setting:GetValue()
    setting:SetValueChangedCallback(function(_, value)
        -- Settings also sends notifications when reverting an unchanged value.
        local live = liveWrite[key]
        liveWrite[key] = nil
        local current = setting:GetValue()
        if value == current then
            pendingRevert[key], retry[key] = nil, nil
            if isManaCheckbox[key] then sentCanWatch[key] = addon.power.canWatch() end
        end
        if previous[key] == current then return end
        previous[key] = current
        if refreshingKey ~= key or live then changed(key, deferMarkerUpdate) end
    end)
    return setting
end

local function registerControl(category, layout, key, default, label, tooltip)
    local setting = proxy(category, key, default, label)
    if key == "showWhatsNew" then
        return CreateSettingsCheckboxWithButtonInitializer(setting, L.viewChangelog, addon.whatsNew.show,
            nil, false, tooltip)
    elseif key == "watchedSpell" or markerSettings[key] then
        return dropdown(category, setting, markerSettings[key] and markerChoices or spellChoices, tooltip)
    elseif strings.messageDefaults[key] then
        local data = Settings.CreateSettingInitializerData(setting, {}, tooltip)
        data.messageKey = key
        local initializer = addon.messageInitializer(data)
        layout:AddInitializer(initializer)
        return initializer
    end
    local initializer = Settings.CreateCheckboxInitializer(setting, nil, tooltip)
    if isManaCheckbox[key] and initializer.SetSettingIntercept then
        initializer:SetSettingIntercept(function(value)
            return value == true and not profiles.available(key)
        end)
    end
    return initializer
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
    rows.restoreMarks:SetParentInitializer(rows.tankHealerMarks, active.tankHealerMarks)

    local function mealsEnabled() return registered.meals:GetValue() end
    for _, key in ipairs({ "ready", "announceInterrupted", "doneMessage", "interruptedMessage" }) do
        rows[key]:AddModifyPredicate(mealsEnabled)
        rows[key]:AddEvaluateStateCVar(registered.meals:GetVariable())
    end

    for _, kind in ipairs({ "Done", "Interrupted", "Mana" }) do
        local sound = rows[kind:lower() .. "Sound"]
        local own, group = registered["own" .. kind], registered["group" .. kind]
        sound:AddModifyPredicate(function() return own:GetValue() or group:GetValue() end)
        sound:AddEvaluateStateCVar(own:GetVariable())
        sound:AddEvaluateStateCVar(group:GetVariable())
    end

    for _, key in ipairs(manaCheckboxes) do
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
        row.Button:ClearAllPoints()
        if label then
            row.Text:ClearAllPoints()
            row.Text:SetPoint("LEFT", 20, 0)
            row.Button:SetPoint("LEFT", row.Text, "RIGHT", 18, 0)
            row.Tooltip:SetPoint("BOTTOMRIGHT", row.Button, "BOTTOMLEFT", -6, 0)
            local function refresh()
                row:EvaluateState()
                row:DisplayEnabled(self:EvaluateModifyPredicates())
            end
            refresh()
            -- One owner keeps one callback, so this replaces the row's own parent callback.
            for _, key in ipairs({ "tankHealerMarks", "markDungeons", "markRaids", "markOpenWorld" }) do
                row.cbrHandles:SetOnValueChangedCallback(registered[key]:GetVariable(), refresh, row)
            end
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
        if label then row.Text:ClearAllPoints() end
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
                    if page.category == category then return end
                    if access.inCombat() then return strings.localMessage(L.marksCombat) end
                    Settings.OpenToCategory(page.category:GetID())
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

local function profileChoices()
    local container, ids = Settings.CreateControlTextContainer(), {}
    local saved = HoldThePullDB.profiles
    container:Add(1, saved[1].name)
    for id in pairs(saved) do
        if id ~= 1 then ids[#ids + 1] = id end
    end
    table.sort(ids, function(a, b) return saved[a].name:lower() < saved[b].name:lower() end)
    for _, id in ipairs(ids) do container:Add(id, saved[id].name) end
    return container:GetData()
end

local function nameDialog(prompt, accept, operation)
    local rename = operation == profiles.rename
    local function validate(box)
        local dialog = box:GetParent()
        StaticPopup_StandardNonEmptyTextHandler(box)
        local name, problem = profiles.validateName(box:GetText(), rename and dialog.data or nil)
        if not name then dialog:GetButton1():Disable() end
        if problem and box:GetText() ~= "" then
            GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
            GameTooltip:SetText(problem)
            GameTooltip:Show()
        elseif GameTooltip:IsOwned(box) then
            GameTooltip:Hide()
        end
    end
    return {
        text = prompt, button1 = accept, button2 = CANCEL, hasEditBox = true,
        hideOnEscape = true, whileDead = true, timeout = 0, maxLetters = 0,
        OnShow = function(dialog)
            local box = dialog:GetEditBox()
            box:SetText(rename and HoldThePullDB.profiles[dialog.data].name or "")
            box:SetFocus()
            if rename then box:HighlightText() end
            validate(box)
        end,
        EditBoxOnTextChanged = validate,
        EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
        EditBoxOnEnterPressed = function(box)
            local button = box:GetParent():GetButton1()
            if button:IsEnabled() then button:Click() end
        end,
        OnAccept = function(dialog, id)
            local box = dialog:GetEditBox()
            local accepted, problem = operation(id, box:GetText())
            if problem then validate(box) end
            return not accepted
        end,
        OnHide = function(dialog)
            local box = dialog:GetEditBox()
            if GameTooltip:IsOwned(box) then GameTooltip:Hide() end
            box:ClearFocus()
        end,
    }
end

local function registerDialogs()
    StaticPopupDialogs.HOLDTHEPULL_PROFILE_NEW = nameDialog(L.newPrompt, L.createProfile, profiles.create)
    StaticPopupDialogs.HOLDTHEPULL_PROFILE_RENAME = nameDialog(L.renamePrompt, L.renameProfile, profiles.rename)
    StaticPopupDialogs.HOLDTHEPULL_PROFILE_DELETE = {
        text = L.deletePrompt, button1 = L.deleteProfile, button2 = CANCEL,
        OnAccept = function(_, id) return not profiles.delete(id) end,
        hideOnEscape = true, whileDead = true, timeout = 0,
    }
    StaticPopupDialogs.HOLDTHEPULL_PROFILE_RESET = {
        text = L.resetConfirm, button1 = L.resetMessage, button2 = CANCEL,
        OnAccept = function(_, id) return not profiles.reset(id) end,
        hideOnEscape = true, whileDead = true, timeout = 0,
    }
end

local function prompt(action)
    local id = addon.character.profileID
    if not profiles.allowed(id) then return end
    if id == 1 and (action == "RENAME" or action == "DELETE") then return end
    StaticPopup_Show("HOLDTHEPULL_PROFILE_" .. action, HoldThePullDB.profiles[id].name, nil, id)
end

local function profileButtons()
    local row = Settings.CreateElementInitializer("BackdropTemplate", { name = L.newProfile })
    row:AddSearchTags(L.profile)
    row:AddSearchTags(L.renameProfile)
    row:AddSearchTags(L.deleteProfile)
    local panel, callback
    local buttons = {}
    local function addButton(label, action, x)
        local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        button:SetText(label)
        local width = math.max(85, button:GetFontString():GetUnboundedStringWidth() + 24)
        button:SetSize(width, 24)
        button:SetPoint("TOPLEFT", x, -4)
        button:SetScript("OnClick", function() prompt(action) end)
        buttons[action] = button
        return x + width + 8
    end
    local function refreshButtons()
        local editable = addon.character.profileID ~= 1
        buttons.RENAME:SetEnabled(editable)
        buttons.DELETE:SetEnabled(editable)
    end
    function row.GetExtent() return 72 end
    function row.InitFrame(_, frame)
        if not panel then
            panel = CreateFrame("Frame", nil, frame)
            local x = addButton(L.newProfile, "NEW", 197)
            x = addButton(L.renameProfile, "RENAME", x)
            addButton(L.deleteProfile, "DELETE", x)
            local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            hint:SetPoint("TOPLEFT", 20, -37)
            hint:SetPoint("TOPRIGHT", -20, -37)
            hint:SetJustifyH("LEFT")
            hint:SetText(L.profileHint)
        end
        panel:SetParent(frame)
        panel:SetAllPoints(frame)
        refreshButtons()
        callback = Settings.SetOnValueChangedCallback(registered.profileID:GetVariable(), refreshButtons, panel)
        panel:Show()
    end
    function row.Resetter()
        callback:Unregister()
        panel:Hide()
        panel:ClearAllPoints()
    end
    return row
end

local function register()
    if addon.settings.category or registrationAttempted then return end
    if access.inCombat() then return end
    registrationAttempted = true
    local parent, main = Settings.RegisterVerticalLayoutCategory(L.title)
    local rows, pages, extras, extraLayout = {}, {}
    addTabs(pages, main, parent, L.general)
    registerDialogs()
    local categories = { [parent] = "general" }
    proxy(parent, "enabled", true, L.paused)
    dropdown(parent, proxy(parent, "profileID", 1, L.profile), profileChoices, L.profileTooltip)
    main:AddInitializer(profileButtons())
    for _, section in ipairs(L.sections) do
        local category, layout = parent, main
        if section.extra and extras then
            category, layout = extras, extraLayout
        elseif not section.heading then
            local name = section.extra and L.extras or section.name
            category, layout = Settings.RegisterVerticalLayoutSubcategory(parent, name)
            categories[category] = section.tab
            addTabs(pages, layout, category, name)
            if section.extra then extras, extraLayout = category, layout end
        end
        if section.extra then layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(section.name)) end
        for index, option in ipairs(section) do
            local key, default = unpack(option)
            local initializer = registerControl(category, layout, unpack(option))
            rows[key] = initializer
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
    main:AddInitializer(actionButton(L.resetSettings, function() prompt("RESET") end, L.resetSettingsTooltip))
    linkControls(rows)
    Settings.RegisterAddOnCategory(parent)
    EventRegistry:RegisterCallback("Settings.CategoryDefaulted", function(_, category)
        local tab = categories[category]
        if tab then profiles.reset(addon.character.profileID, tab) end
    end, addon.settings)
    EventRegistry:RegisterCallback("Settings.Defaulted", function()
        profiles.reset(addon.character.profileID, "all")
    end, addon.settings)
    addon.settings.category = parent
end

addon.settings = {
    load = profiles.load, save = save, register = register, set = set,
    refresh = refreshSettings, refreshProfileList = refreshProfileList, refreshSpells = refreshSpells,
}
