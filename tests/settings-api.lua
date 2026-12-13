local function setEnabled(control, enabled)
    control.enabled = enabled
end

local function install(env, world)
    world.registeredCategories, world.openedCategories = {}, {}
    local markers = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
    for id, name in ipairs(markers) do env["RAID_TARGET_" .. id] = name end
    local category
    env.SettingsControlMixin = {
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
    env.MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } }

    local function makeSetting(variable, key, label, default, get, set)
        local setting = { label = label, default = default, GetValue = get, controls = {} }
        function setting.GetVariable() return variable end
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
        function row:SetParentInitializer(parent, predicate)
            self.parent, self.predicate = assert(parent), predicate
        end
        function row.AddEvaluateStateCVar(_, variable) assert(type(variable) == "string") end
        return row
    end

    local function addControl(setting, kind, tooltip, choices)
        local option = world.option
        local row = makeInitializer({
            setting = setting, label = setting.label, kind = kind, tooltip = tooltip, choices = choices,
        })
        option.rows[#option.rows + 1] = row
        return row
    end

    env.Settings = {
        VarType = { Boolean = "boolean" },
        RegisterVerticalLayoutCategory = function(name)
            world.option = { settings = {}, rows = {}, id = 41 }
            category = { name = name, GetID = function() return world.option.id end }
            local layout = { AddInitializer = function(_, initializer)
                local rows = world.option.rows
                rows[#rows + 1] = initializer
            end }
            return category, layout
        end,
        RegisterAddOnSetting = function(_, variable, key, db, varType, label, default)
            assert(type(default) == varType)
            return makeSetting(variable, key, label, default, function() return db[key] end,
                function(value) db[key] = value end)
        end,
        RegisterProxySetting = function(_, variable, varType, label, default, get, set)
            assert(variable == "HoldThePullMinimap" and varType == "boolean")
            return makeSetting(variable, "minimap", label, default, get, set)
        end,
        CreateCheckbox = function(_, setting, tooltip)
            return addControl(setting, "checkbox", tooltip)
        end,
        CreateSliderOptions = function(min, max, step)
            return { min = min, max = max, step = step, SetLabelFormatter = function(self, position, format)
                self[position] = format
            end }
        end,
        CreateSlider = function(_, setting, options, tooltip)
            return addControl(setting, "slider", tooltip, options)
        end,
        CreateDropdown = function(_, setting, options, tooltip)
            return addControl(setting, "dropdown", tooltip, options)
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
        CreateSettingInitializer = function(template, data)
            return makeInitializer({ template = template, data = data, AddSearchTags = function() end })
        end,
        -- luacheck: push ignore 631
        -- https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L134-L138
        -- luacheck: pop
        RegisterAddOnCategory = function(registered)
            assert(registered and registered == category, "expected the Settings category returned with the layout")
            world.registeredCategories[#world.registeredCategories + 1] = registered.name
        end,
        OpenToCategory = function(categoryID)
            world.openedCategories[#world.openedCategories + 1] = categoryID
        end,
    }
    env.CreateSettingsButtonInitializer = function(name, buttonText, buttonClick, tooltip)
        return { name = name, buttonText = buttonText, buttonClick = buttonClick, tooltip = tooltip }
    end
    env.CreateSettingsListSectionHeaderInitializer = function(name)
        return { kind = "header", name = name }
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

local function widgetHandler(env, template, tag, key)
    local element = "<" .. tag .. '%f[%s][^>]-%sparentKey%s*=%s*"' .. key .. '"[^>]*>(.-)</' .. tag .. ">"
    local widget = assert(env[template]:match(element), "missing " .. key)
    local scripts = assert(widget:match("<Scripts>(.-)</Scripts>"), "missing scripts for " .. key)
    return function(event)
        local name = key .. "." .. event
        local body = assert(scripts:match("<" .. event .. "%f[%s>][^>]*>(.-)</" .. event .. ">"), name)
        return setfenv(assert(loadstring("local self, userInput = ...\n" .. body, name)), env)
    end
end

local function createMessageRow(env, initializer)
    assert(initializer.template == "HoldThePullMessageControlTemplate")
    local row = env.CreateFromMixins(env.HoldThePullMessageControlMixin)
    local function getParent() return row end
    local editorHandler = widgetHandler(env, initializer.template, "EditBox", "Editor")
    row.Editor = {
        GetParent = getParent,
        SetEnabled = setEnabled,
        OnEditFocusGained = editorHandler("OnEditFocusGained"),
        OnEditFocusLost = editorHandler("OnEditFocusLost"),
        OnTextChanged = editorHandler("OnTextChanged"),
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
    local resetHandler = widgetHandler(env, initializer.template, "Button", "Reset")
    row.Reset = {
        GetParent = getParent,
        SetEnabled = setEnabled,
        Click = resetHandler("OnClick"),
        SetText = function(self, text) self.text = text end,
        SetTooltipFunc = function() end,
    }
    row:Init(initializer)
    return row
end

return { install = install, createMessageRow = createMessageRow, rowName = rowName, findRow = findRow }
