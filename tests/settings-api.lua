local function setEnabled(control, enabled)
    control.enabled = enabled
end

local function noop() end

local function install(env, world)
    world.registeredCategories, world.openedCategories = {}, {}
    local markers = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
    for id, name in ipairs(markers) do env["RAID_TARGET_" .. id] = name end
    local category
    env.StaticPopupDialogs, env.CANCEL = {}, "Cancel"
    -- Existing reset scenarios choose Reset in the confirmation dialog.
    env.StaticPopup_Show = function(name) env.StaticPopupDialogs[name].OnAccept() end
    env.SettingsControlMixin = {
        OnLoad = function() end,
        Init = function(self, initializer)
            self.data = initializer.data
            self.IsEnabled = initializer.predicate
            self.data.setting.controls[self] = true
        end,
        GetSetting = function(self) return self.data.setting end,
        SetTooltipFunc = function(self, func) self.tooltipFunc = func end,
        EvaluateState = function() end,
        DisplayEnabled = setEnabled,
        Release = function(self)
            self.data.setting.controls[self] = nil
            self.data = nil
        end,
    }

    local function makeSetting(page, variable, key, label, default, get, set)
        local setting = { category = page, label = label, default = default, GetValue = get, controls = {} }
        function setting.GetVariable() return variable end
        function setting.GetName() return label end
        function setting:SetValue(value)
            assert(type(value) == type(self.default))
            if value ~= self:GetValue() then set(value) end
            self.notifications = (self.notifications or 0) + 1
            if self.changed then self.changed(self, value) end
            for control in pairs(self.controls) do control:SetValue(value) end
        end
        function setting:SetValueToDefault()
            self:SetValue(self.default)
        end
        function setting:SetValueChangedCallback(fn) self.changed = fn end
        world.option.settings[key] = setting
        return setting
    end

    local function makeInitializer(row)
        row.tags = {}
        function row:AddSearchTags(tag) self.tags[tag] = true end
        function row:GetName() return self.label or self.name or self.data.name end
        function row:GetTooltip() return self.tooltip end
        function row:AddModifyPredicate(predicate)
            local previous = self.predicate
            self.predicate = function() return (not previous or previous()) and predicate() end
        end
        function row:SetParentInitializer(parent, predicate)
            self.parent = assert(parent)
            if predicate then self:AddModifyPredicate(predicate) end
        end
        function row.AddEvaluateStateCVar(_, variable) assert(type(variable) == "string") end
        return row
    end

    local function control(setting, kind, tooltip, choices)
        return makeInitializer({
            setting = setting, label = setting.label, kind = kind, tooltip = tooltip, choices = choices,
        })
    end

    local function createPage(name)
        local pages, rows, layout = world.option.pages, {}, {}
        local id = world.option.id + #pages
        local page = { name = name, layout = layout, rows = rows, GetID = function() return id end }
        pages[#pages + 1] = page
        rows[#rows + 1] = { kind = "header", name = name }
        function layout:EnumerateInitializers() return ipairs(self) end
        function layout:AddInitializer(row)
            self[#self + 1] = row
            if not row.populate then
                rows[#rows + 1] = row
                return
            end
            -- Record the controls the group places on the page without drawing frames.
            local group
            row.populate({
                addLabel = function(text, _, _, _, tooltip)
                    if tooltip or text == "Works In" then
                        group = text
                        rows[#rows + 1] = { kind = "header", name = text, group = group, tooltip = tooltip,
                            initializer = row }
                    end
                end,
                addBox = function(box)
                    box.group = group
                    rows[#rows + 1] = box
                end,
            }, { CreateTexture = function() return { SetPoint = noop, SetHeight = noop, SetColorTexture = noop } end })
        end
        return page, layout
    end

    env.Settings = {
        VarType = { Boolean = "boolean", String = "string" },
        RegisterVerticalLayoutCategory = function(name)
            world.option = { settings = {}, rows = {}, pages = {}, id = 41 }
            category = createPage(name)
            return category, category.layout
        end,
        RegisterVerticalLayoutSubcategory = function(parent, name)
            assert(parent == category)
            return createPage(name)
        end,
        RegisterAddOnSetting = function(parent, variable, key, db, varType, label, default)
            assert(type(default) == varType)
            return makeSetting(parent, variable, key, label, default, function() return db[key] end,
                function(value) db[key] = value end)
        end,
        RegisterProxySetting = function(parent, variable, varType, label, default, get, set)
            local keys = { HoldThePullMinimap = "minimap", HoldThePullAnnounceOutOfMana = "announceOutOfMana" }
            assert(keys[variable] and varType == type(default))
            return makeSetting(parent, variable, keys[variable], label, default, get, set)
        end,
        CreateCheckboxInitializer = function(setting, _, tooltip)
            return control(setting, "checkbox", tooltip)
        end,
        CreateDropdown = function(parent, setting, options, tooltip)
            local row = control(setting, "dropdown", tooltip, options)
            parent.layout:AddInitializer(row)
            return row
        end,
        CreateControlTextContainer = function()
            local entries = {}
            return {
                Add = function(_, id, label) entries[#entries + 1] = { id = id, label = label } end,
                GetData = function() return entries end,
            }
        end,
        CreateSettingInitializerData = function(setting, _, tooltip)
            return { name = setting.label, setting = setting, tooltip = tooltip }
        end,
        CreateElementInitializer = function(template, data)
            return makeInitializer({ template = template, data = data })
        end,
        -- luacheck: push ignore 631
        -- https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L134-L138
        -- luacheck: pop
        RegisterAddOnCategory = function(registered)
            assert(registered and registered == category, "expected the Settings category returned with the layout")
            world.registeredCategories[#world.registeredCategories + 1] = registered.name
            local rows = world.option.rows
            for _, parent in ipairs(world.option.pages) do
                for _, row in ipairs(parent.rows) do rows[#rows + 1] = row end
            end
        end,
        OpenToCategory = function(categoryID)
            world.openedCategories[#world.openedCategories + 1] = categoryID
        end,
    }
    env.Settings.CreateSettingInitializer = env.Settings.CreateElementInitializer
    env.CreateSettingsListSectionHeaderInitializer = function(name)
        return makeInitializer({ kind = "header", name = name })
    end
    env.CreateSettingsCheckboxWithButtonInitializer = function(setting, label, click, _, requiresSet, tooltip)
        local row = control(setting, "checkbox", tooltip)
        row.buttonText, row.buttonClick = label, function()
            if not requiresSet or setting:GetValue() then click() end
        end
        return row
    end
    env.CreateSettingsButtonInitializer = function(name, buttonText, buttonClick, tooltip)
        return makeInitializer({ name = name, buttonText = buttonText, buttonClick = buttonClick, tooltip = tooltip })
    end
end

local function rowName(row)
    return row.name or (row.data and row.data.name) or row.label
end

local function findRow(option, name)
    for _, row in ipairs(option.rows) do
        if rowName(row) == name then return row end
    end
    error("missing Settings row " .. name)
end

local function createMessageRow(env, initializer)
    assert(initializer.template == "SettingsListElementTemplate" and initializer:GetExtent() > 0)
    local row = { Text = { SetFontObject = noop, SetPoint = noop }, Tooltip = { SetPoint = noop } }
    local function setScript(self, name, handler) self[name] = handler end
    local editor = {
        SetEnabled = setEnabled,
        SetPoint = noop, SetSize = noop, SetAutoFocus = noop, SetJustifyH = noop, Left = { SetPoint = noop },
        SetScript = setScript, HookScript = setScript,
        fontStrings = {},
        glyphWidth = 6,
        CreateFontString = function(editor, _, layer, font)
            local label = { layer = layer, font = font }
            function label:SetPoint(point) self.point = point end
            function label:SetText(text) self.text = text end
            function label:SetWidth(width) self.width = width end
            function label:GetStringWidth()
                assert(self.width == 0 and self.font and self.text)
                return #self.text * editor.glyphWidth
            end
            editor.fontStrings[#editor.fontStrings + 1] = label
            return label
        end,
        SetTextInsets = function(self, ...) self.insets = { ... } end,
        SetText = function(self, text)
            self.text = text
            self.textWrites = (self.textWrites or 0) + 1
        end,
        TypeText = function(self, text)
            assert(self.focused)
            self.text = text
            self:OnTextChanged(true)
        end,
        SetMaxBytes = function(self, maxBytes) self.maxBytes = maxBytes end,
        GetText = function(self) return self.text end,
        ClearFocus = function(self)
            if self.focused then
                self.focused = false
                self:OnEditFocusLost()
            end
        end,
        SetFocus = function(self)
            self.focused = true
            self:OnEditFocusGained()
        end,
    }
    local reset = {
        SetEnabled = setEnabled, SetPoint = noop, SetSize = noop, SetScript = setScript,
        SetText = function(self, text) self.text = text end,
        Click = function(self) self:OnClick() end,
    }
    env.Mixin = function(target, mixin)
        for key, value in pairs(mixin) do target[key] = value end
    end
    env.DefaultTooltipMixin = { OnLoad = noop, SetTooltipFunc = noop }
    local create = env.CreateFrame
    env.CreateFrame = function(kind, _, parent)
        assert(parent == row)
        return kind == "EditBox" and editor or reset
    end
    initializer:InitFrame(row)
    env.CreateFrame = create
    return row
end

return { install = install, createMessageRow = createMessageRow, rowName = rowName, findRow = findRow }
