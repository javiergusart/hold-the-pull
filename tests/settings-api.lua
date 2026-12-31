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
    local events, variables, nextOwnerID = {}, {}, 0
    env.EventRegistry = {
        RegisterCallback = function(_, event, callback, owner)
            if owner == nil then
                nextOwnerID = nextOwnerID + 1
                owner = nextOwnerID
            elseif type(owner) == "number" then
                error("CallbackRegistryMixin:RegisterCallback 'owner' as number is reserved internally.")
            end
            local bucket = events[event]
            if not bucket then
                bucket = { list = {}, byOwner = {} }
                events[event] = bucket
            end
            local registered = bucket.byOwner[owner]
            if registered then
                registered.callback = callback
                return owner
            end
            registered = { owner = owner, callback = callback }
            bucket.byOwner[owner] = registered
            bucket.list[#bucket.list + 1] = registered
            return owner
        end,
        TriggerEvent = function(_, event, ...)
            local bucket = events[event]
            if not bucket then return end
            for _, registered in ipairs(bucket.list) do
                registered.callback(registered.owner, ...)
            end
        end,
    }
    function world.defaults(_, page)
        env.EventRegistry:TriggerEvent(page and "Settings.CategoryDefaulted" or "Settings.Defaulted", page)
    end

    env.GameTooltip = {
        SetOwner = function(self, box) self.owner = box end,
        IsOwned = function(self, box) return self.owner == box end,
        SetText = function(self, text) self.text = text end, Show = noop,
        Hide = function(self) self.owner = nil end,
    }
    env.StaticPopup_StandardNonEmptyTextHandler = function(box)
        box:GetParent():GetButton1().enabled = box:GetText() ~= ""
    end
    env.StaticPopup_StandardEditBoxOnEscapePressed = function(box) box:GetParent():Hide() end
    local dialogs = {}
    env.StaticPopup_Hide = function(name)
        local dialog = dialogs[name]
        if dialog and dialog.shown then dialog:Hide() end
    end
    env.StaticPopup_Show = function(name, label, _, id)
        local definition = assert(env.StaticPopupDialogs[name])
        env.StaticPopup_Hide(name)
        local dialog = { which = name, data = id, prompt = definition.text:format(label), shown = true }
        local box, button = {}, { enabled = true }
        function dialog.GetEditBox() return box end
        function dialog.GetButton1() return button end
        function dialog:Hide()
            if definition.OnHide then definition.OnHide(self) end
            self.shown = false
        end
        function box.GetParent() return dialog end
        function box:GetText() return self.text end
        function box:SetText(text)
            self.text = text
            definition.EditBoxOnTextChanged(self)
        end
        function box:SetFocus() self.focused = true end
        function box:ClearFocus() self.focused = false end
        function box:HighlightText() self.selected = true end
        function box:Enter() definition.EditBoxOnEnterPressed(self) end
        function box:Escape() definition.EditBoxOnEscapePressed(self) end
        function button:Disable() self.enabled = false end
        function button:IsEnabled() return self.enabled end
        function button:Click()
            if self.enabled and not definition.OnAccept(dialog, id) then dialog:Hide() end
        end
        world.dialog, dialogs[name] = dialog, dialog
        if definition.OnShow then definition.OnShow(dialog) end
        if name == "HOLDTHEPULL_PROFILE_RESET" and not world.deferReset then button:Click() end
        return dialog
    end
    env.SettingsControlMixin = {
        OnLoad = function() end,
        Init = function(self, initializer)
            self.data = initializer.data
            self.IsEnabled = initializer.predicate
            self.data.setting.controls[self] = true
            assert(not self.handles, "a pooled control was reused before its release")
            self.handles = {}
            local function watch(variable)
                self.handles[#self.handles + 1] = env.Settings.SetOnValueChangedCallback(variable, function()
                    self:EvaluateState()
                end)
            end
            if initializer.parent then watch(initializer.parent.setting:GetVariable()) end
            for variable in pairs(initializer.evaluateOn or {}) do watch(variable) end
        end,
        GetSetting = function(self) return self.data.setting end,
        SetTooltipFunc = function(self, func) self.tooltipFunc = func end,
        EvaluateState = function() end,
        DisplayEnabled = setEnabled,
        Release = function(self)
            self.data.setting.controls[self] = nil
            for _, handle in ipairs(self.handles) do handle:Unregister() end
            self.data, self.handles = nil, nil
        end,
    }

    local settingMethods = {}
    local settingMeta = { __index = settingMethods }
    function settingMethods:GetVariable() return self.variable end
    function settingMethods:GetName() return self.label end
    function settingMethods:SetValue(value)
        assert(type(value) == self.varType)
        if self.locked then return end
        if value ~= self:GetValue() then
            self.locked = true
            self.set(value)
            self.locked = false
        end
        self:Emit(value)
    end
    function settingMethods:Notify() self:Emit(self:GetValue()) end
    -- Forever sends the requested value after a write, even when the setter rejected it.
    function settingMethods:Emit(value)
        self.notifications = (self.notifications or 0) + 1
        if self.changed then self.changed(self, value) end
        for owner, callback in pairs(self.callbacks) do callback(owner, self, value) end
        for control in pairs(self.controls) do control:SetValue(value) end
    end
    function settingMethods:SetValueChangedCallback(fn) self.changed = fn end

    local function makeSetting(page, variable, key, varType, label, default, get, set)
        local setting = setmetatable({ category = page, variable = variable, varType = varType, label = label,
            GetValue = get, set = set, controls = {} }, settingMeta)
        setting.default, setting.callbacks = default, {}
        assert(default == nil and type(get()) == varType)
        assert(not variables[variable], "Setting variable '" .. variable .. "' was previously registered.")
        variables[variable] = setting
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
        function row:AddEvaluateStateCVar(variable)
            assert(type(variable) == "string")
            self.evaluateOn = self.evaluateOn or {}
            self.evaluateOn[variable] = true
        end
        function row:SetSettingIntercept(fn)
            self.settingIntercept = fn
        end
        function row:GetSettingIntercept()
            return self.settingIntercept
        end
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
            if not row:GetName() then return end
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
        RegisterVerticalLayoutCategory = function(name)
            world.option = { settings = {}, rows = {}, pages = {}, id = 41 }
            category = createPage(name)
            return category, category.layout
        end,
        RegisterVerticalLayoutSubcategory = function(parent, name)
            assert(parent == category)
            return createPage(name)
        end,
        RegisterProxySetting = function(parent, variable, varType, label, default, get, set)
            local key = variable:match("^HoldThePull(.+)$"):gsub("^%u", string.lower)
            return makeSetting(parent, variable, key, varType, label, default, get, set)
        end,
        NotifyUpdate = function(variable) variables[variable]:Notify() end,
        SetOnValueChangedCallback = function(variable, callback, owner)
            local callbacks = variables[variable].callbacks
            if owner == nil then owner = {} end
            callbacks[owner] = callback
            return { Unregister = function() callbacks[owner] = nil end }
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

local function trackTabs(env)
    local panels = {}
    function env.CreateFrame(kind, name, parent, template)
        assert(name == nil)
        if kind == "Frame" then
            local panel = { parent = parent, tabs = {}, buttons = {}, shown = true }
            function panel:SetParent(row) self.parent = row end
            function panel:SetAllPoints(row) self.points = row end
            function panel:ClearAllPoints() self.points = nil end
            function panel:Show() self.shown = true end
            function panel:Hide() self.shown = false end
            function panel:CreateFontString()
                self.hint = { SetPoint = noop, SetJustifyH = noop }
                function self.hint.SetText(label, text) label.text = text end
                return self.hint
            end
            panels[#panels + 1] = panel
            return panel
        end
        if template == "UIPanelButtonTemplate" then
            local button = { SetPoint = noop, SetSize = noop, SetEnabled = setEnabled }
            function button.SetText(_, label)
                parent[label] = button
                parent.buttons[#parent.buttons + 1] = label
            end
            function button:GetFontString() return self end
            function button.GetUnboundedStringWidth() return 40 end
            function button:SetScript(script, handler) self[script] = handler end
            return button
        end
        assert(kind == "Button" and template == "MinimalTabTemplate")
        local tab = { Text = { width = #parent.tabs + 1 } }
        function tab.Text:SetText(text) self.text = text end
        function tab.Text:GetStringWidth() return self.width end
        function tab:SetWidth(width) self.width = width end
        function tab:SetPoint(side, x, y) self.side, self.x, self.y = side, x, y end
        function tab:SetSelected(selected) self.selected = selected end
        function tab:SetScript(script, handler) self[script] = handler end
        function tab:Click() self:OnClick() end
        parent.tabs[#parent.tabs + 1] = tab
        return tab
    end
    return panels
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

local function createMessageRow(env, initializer, widths)
    assert(initializer.template == "SettingsListElementTemplate" and initializer:GetExtent() > 0)
    env.HIGHLIGHT_FONT_COLOR = { GetRGB = function() return 1, 1, 1 end }
    env.GRAY_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end }
    local function setPoint(self, point, ...) self[point] = { ... } end
    local function setSize(self, width, height) self.width, self.height = width, height end
    local function setWidth(self, width) self.width = width end
    local function setScript(self, name, handler) self[name] = handler end
    local function show(self) self.shown = true end
    local function hide(self) self.shown = false end
    local row = { Text = { SetFontObject = noop, SetPoint = setPoint }, Tooltip = { SetPoint = setPoint } }
    function row.CreateFontString(_, _, layer, font)
        local label = { layer = layer, font = font, SetPoint = setPoint, SetWidth = setWidth }
        function label:SetWordWrap(wrap) self.wrap = wrap end
        function label:SetJustifyH(justify) self.justify = justify end
        function label:SetTextColor(...) self.color = { ... } end
        function label:SetText(text) self.text = text end
        function label:GetText() return self.text end
        function label:GetUnboundedStringWidth() return widths and widths[self.text] or #self.text * 6 end
        label.Show, label.Hide = show, hide
        return label
    end
    local editor = {
        shown = true, Show = show, Hide = hide,
        SetEnabled = setEnabled,
        SetPoint = setPoint, SetSize = setSize,
        SetAutoFocus = noop, SetJustifyH = noop, Left = { SetPoint = noop },
        SetScript = setScript, HookScript = setScript,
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
        shown = true, Show = show, Hide = hide,
        SetEnabled = setEnabled, SetPoint = setPoint, SetSize = setSize, SetScript = setScript,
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

local function createButtonRow(env, initializer)
    local function setPoint(self, point, ...) self[point] = { ... } end
    local function clear(self) self.LEFT, self.RIGHT, self.CENTER = nil, nil, nil end
    local text = { SetPoint = setPoint, ClearAllPoints = clear, RIGHT = true }
    local button = { SetPoint = setPoint, ClearAllPoints = clear }
    function text:SetWordWrap(wrap) self.wrap = wrap end
    function text:SetText(value) self.text = value end
    function button:GetFontString() return self end
    function button.GetUnboundedStringWidth() return 36 end
    function button:SetWidth(width) self.width = width end
    function button:Click() self:OnClick("LeftButton") end
    local handles = {}
    local tooltip = { SetPoint = setPoint, Hide = noop }
    local row = { Text = text, Button = button, Tooltip = tooltip, cbrHandles = {}, evaluations = 0 }
    function row.CreateTexture()
        return { SetPoint = noop, SetHeight = noop, SetColorTexture = noop, Show = noop, Hide = noop }
    end
    function row.cbrHandles.SetOnValueChangedCallback(_, variable, callback, owner)
        handles[#handles + 1] = env.Settings.SetOnValueChangedCallback(variable, callback, owner)
    end
    function row:EvaluateState()
        self.evaluations = self.evaluations + 1
        self.Button.enabled = initializer:EvaluateModifyPredicates()
    end
    function row:DisplayEnabled(enabled) self.Text.enabled = enabled end
    -- Settings lists hand one row to different initializers.
    function row:Init(data)
        initializer = data
        initializer.EvaluateModifyPredicates = initializer.predicate
        if data.parent then
            self.cbrHandles:SetOnValueChangedCallback(data.parent.setting:GetVariable(), self.EvaluateState, self)
        end
        self.Button.text, self.Button.OnClick = data.buttonText, data.buttonClick
    end
    function row:Release()
        self.Button.OnClick = nil
        for _, handle in ipairs(handles) do handle:Unregister() end
        handles = {}
    end
    return row
end

local function createCheckboxRow(initializer)
    assert(initializer.kind == "checkbox")
    local setting = initializer.setting
    local row = { checked = setting:GetValue(), calls = 0, sounds = 0, intercepted = 0 }
    function row:SetValue(value)
        self.checked = value
        self.calls = self.calls + 1
    end
    function row:Click()
        local value = not self.checked
        local intercept = initializer:GetSettingIntercept()
        if intercept then
            local result = intercept(value)
            assert(type(result) == "boolean", "SetSettingIntercept must return a non-nil boolean")
            if result then
                self.intercepted = self.intercepted + 1
                return false
            end
        end
        self.sounds = self.sounds + 1
        setting:SetValue(value)
        return true
    end
    function row:Release()
        setting.controls[self] = nil
    end
    setting.controls[row] = true
    return row
end

return { install = install, trackTabs = trackTabs, createMessageRow = createMessageRow, rowName = rowName,
    findRow = findRow, createButtonRow = createButtonRow, createCheckboxRow = createCheckboxRow }
