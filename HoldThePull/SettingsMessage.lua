local _, addon = ...
local strings, inCombat = addon.strings, addon.access.inCombat
local L = strings.enUS
local activeEditor
local draftEpoch = 0
local pendingDrafts = {}
local staleEditorText = {}
local dirtyEditor = {}

local function readEditorDraft(row)
    if not dirtyEditor[row] then return end
    local text = row.Editor:GetText() or ""
    if text ~= staleEditorText[row] then return text end
end

local function editorText(key, value)
    return key == "message" and value:sub(#strings.holdPrefix + 1) or value
end

local function hasDraft(row)
    local key = row.data.messageKey
    if pendingDrafts[key] then return true end
    local text = activeEditor == row and readEditorDraft(row)
    return text and text ~= editorText(key, row.committedValue)
end

local function cleanEditorDraft(row, text)
    local key = row.data.messageKey
    if key == "message" then
        local value = row:GetSetting():GetValue()
        if text == editorText(key, value) then return value end
    end
    return strings.cleanMessage(key, text, "editor")
end

local function showPrefix(prefix, message)
    prefix:SetText(message:sub(1, #strings.holdPrefix - 1))
    prefix:Show()
end

local function showEditorValue(row, key, value)
    if key == "message" then showPrefix(row.HoldPrefix, value) end
    row.Editor:SetText(editorText(key, value))
end

local function layoutEditor(row, groupLine)
    local prefix, editor = row.HoldPrefix, row.Editor
    if groupLine then
        local text = prefix:GetText()
        prefix:SetText(strings.holdPrefix:sub(1, -2))
        local wComma = prefix:GetUnboundedStringWidth()
        prefix:SetText("Hold the pull.")
        local wPeriod = prefix:GetUnboundedStringWidth()
        prefix:SetText(text)
        local width = math.ceil(math.max(wComma, wPeriod))
        if width > 0 then
            prefix:SetWidth(width)
            editor:SetPoint("LEFT", prefix, "RIGHT", 10, 0)
            editor:SetSize(336 - width - 10, 22)
            return
        end
    else
        prefix:Hide()
        prefix:SetText("")
    end
    editor:SetPoint("LEFT", row, "LEFT", 203, 0)
    editor:SetSize(336, 22)
end

local messageControl = CreateFromMixins(SettingsControlMixin)

local function createEditor(row)
    Mixin(row, messageControl)
    row:OnLoad()

    local reset = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.Reset = reset
    reset:SetSize(65, 22)
    Mixin(reset, DefaultTooltipMixin)
    reset:OnLoad()
    reset:SetScript("OnClick", function() row:ResetMessage() end)

    local prefix = row:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
    row.HoldPrefix = prefix
    prefix:SetWordWrap(false)
    prefix:SetJustifyH("LEFT")
    prefix:SetPoint("LEFT", row, "LEFT", 203, 0)

    local editor = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    row.Editor = editor
    editor:SetAutoFocus(false)
    editor.Left:SetPoint("LEFT", -6, 0)
    reset:SetPoint("LEFT", editor, "RIGHT", 10, 0)
    editor:SetJustifyH("LEFT")
    editor:HookScript("OnShow", function()
        editor:SetJustifyH("LEFT")
        layoutEditor(row, row.data and row.data.messageKey == "message")
    end)
    editor:SetScript("OnEditFocusGained", function() row:OnEditorFocus() end)
    editor:SetScript("OnEditFocusLost", function() row:OnEditorBlur() end)
    editor:HookScript("OnTextChanged", function(_, userInput) row:OnEditorTextChanged(userInput) end)
    editor:SetScript("OnEnterPressed", function() editor:ClearFocus() end)
end

function addon.messageInitializer(data)
    local initializer = Settings.CreateSettingInitializer("SettingsListElementTemplate", data)
    function initializer.GetExtent() return 35 end
    function initializer:InitFrame(row)
        if not row.Editor then createEditor(row) end
        row:Init(self)
    end
    return initializer
end

function messageControl:Init(initializer)
    SettingsControlMixin.Init(self, initializer)
    self.Text:SetFontObject("GameFontNormalSmall")
    self.Text:SetPoint("LEFT", self, "LEFT", 20, 0)
    self.Text:SetPoint("RIGHT", self, "LEFT", 187, 0)
    self.Tooltip:SetPoint("BOTTOMRIGHT", self, "BOTTOMLEFT", 197, 0)
    local key = self.data.messageKey
    self.Editor:SetMaxBytes(strings.chatVisibleBytes)
    self:SetTooltipFunc(function()
        local label, description = unpack(L.options[key])
        local text = addon.readPendingMessage(key) or self:GetSetting():GetValue()
        local preview = strings.visibleChatLine(text)
        if preview ~= text then description = description .. " " .. L.longMessageHint end
        Settings.InitTooltip(label, description .. "\n\n" .. preview)
    end)
    self.Reset:SetText(L.resetMessage)
    self.Reset:SetTooltipFunc(function()
        Settings.InitTooltip(L.resetMessage, L.resetMessageTooltip)
    end)
    local current = strings.cleanMessage(key, self:GetSetting():GetValue())
    self.committedValue = current
    showEditorValue(self, key, pendingDrafts[key] or current)
    dirtyEditor[self] = nil
    staleEditorText[self] = inCombat() and (self.Editor:GetText() or "") or nil
    layoutEditor(self, key == "message")
    self:EvaluateState()
    self.Editor:Show()
    self.Reset:Show()
end

function messageControl:EvaluateState()
    SettingsControlMixin.EvaluateState(self)
    local enabled = self:IsEnabled()
    if not enabled then self.Editor:ClearFocus() end
    self.Editor:SetEnabled(enabled)
    self.Reset:SetEnabled(enabled)
    local color = enabled and HIGHLIGHT_FONT_COLOR or GRAY_FONT_COLOR
    self.HoldPrefix:SetTextColor(color:GetRGB())
    self:DisplayEnabled(enabled)
end

function messageControl:SetValue()
    local key = self.data.messageKey
    -- Always read the setting so cleaned, rejected or pre-switch notifications never show stale text.
    local value = strings.cleanMessage(key, self:GetSetting():GetValue())
    if value == self.committedValue and hasDraft(self) then return end
    self.committedValue = value
    dirtyEditor[self] = nil
    if not inCombat() or activeEditor ~= self then showEditorValue(self, key, value) end
    staleEditorText[self] = inCombat() and (self.Editor:GetText() or "") or nil
end

function messageControl:OnEditorFocus()
    if self.data then activeEditor = self end
end

function messageControl:OnEditorTextChanged(userInput)
    if not userInput or activeEditor ~= self then return end
    local key = self.data.messageKey
    dirtyEditor[self], staleEditorText[self], pendingDrafts[key] = true, nil, nil
    if key == "message" then
        local text = self.Editor:GetText() or ""
        if strings.holdSuffix((text:gsub("^%s+", ""))) then
            self.HoldPrefix:Hide()
        else
            showPrefix(self.HoldPrefix, cleanEditorDraft(self, text))
        end
    end
end

function messageControl:OnEditorBlur()
    if activeEditor ~= self then return end
    activeEditor = nil
    local text = readEditorDraft(self)
    dirtyEditor[self] = nil
    if not text then
        if not inCombat() then self:SetValue() end
        return
    end
    local key = self.data.messageKey
    local value = cleanEditorDraft(self, text)
    if inCombat() then
        pendingDrafts[key] = value
        staleEditorText[self] = text
    else
        pendingDrafts[key] = nil
        local setting = self:GetSetting()
        if value == setting:GetValue() then self:SetValue() else setting:SetValue(value) end
    end
end

function messageControl:ResetMessage()
    if inCombat() then return strings.localMessage(L.marksCombat) end
    local key = self.data.messageKey
    if not addon.profiles.available(key) then return end
    if activeEditor == self then activeEditor = nil end
    pendingDrafts[key], staleEditorText[self], dirtyEditor[self] = nil, nil, nil
    self.Editor:ClearFocus()
    local value, setting = strings.messageDefaults[key], self:GetSetting()
    if value == setting:GetValue() then self:SetValue() else setting:SetValue(value) end
end

function messageControl:Release()
    self.Editor:ClearFocus()
    self.Editor:Hide()
    self.Reset:Hide()
    layoutEditor(self, false)
    staleEditorText[self], dirtyEditor[self] = nil, nil
    SettingsControlMixin.Release(self)
end

function addon.discardPendingMessage(key)
    pendingDrafts[key] = nil
end

function addon.discardMessageDrafts()
    local editor = activeEditor
    activeEditor = nil
    draftEpoch = draftEpoch + 1
    pendingDrafts, staleEditorText, dirtyEditor = {}, {}, {}
    if editor then editor.Editor:ClearFocus() end
end

function addon.readPendingMessage(key)
    if activeEditor and activeEditor.data.messageKey == key then
        local draft = readEditorDraft(activeEditor)
        if draft then return cleanEditorDraft(activeEditor, draft) end
    end
    return pendingDrafts[key]
end

function addon.applyPendingMessage()
    if inCombat() then return end
    local epoch = draftEpoch
    local editor = activeEditor
    if editor and staleEditorText[editor] and readEditorDraft(editor) then
        pendingDrafts[editor.data.messageKey] = nil
        staleEditorText[editor] = nil
    end
    while epoch == draftEpoch and not inCombat() do
        local key, draft = next(pendingDrafts)
        if not key then break end
        pendingDrafts[key] = nil
        addon.settings.set(key, draft)
    end
    while epoch == draftEpoch and not inCombat() do
        local row = next(staleEditorText)
        if not row then break end
        staleEditorText[row] = nil
        row:SetValue()
    end
end
