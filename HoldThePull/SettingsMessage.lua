local _, addon = ...
local strings, inCombat = addon.strings, addon.access.inCombat
local L = strings.enUS
local activeEditor
local pendingDrafts = {}
local staleEditorText = {}

local function readEditorDraft(row)
    local text = row.Editor:GetText() or ""
    if text ~= staleEditorText[row] then return text end
end

local function cleanEditorDraft(row, text)
    local key = row.data.messageKey
    if key == "message" then
        local value = row:GetSetting():GetValue()
        if text == value:sub(#strings.holdPrefix + 1) then return value end
    end
    return strings.cleanMessage(key, text, "editor")
end

local function layoutEditor(editor, message)
    local prefix = editor.HoldPrefix
    if not message then
        if prefix then prefix:SetText("") end
        editor:SetTextInsets(0, 0, 0, 0)
        return
    end
    if not prefix then
        prefix = editor:CreateFontString(nil, "ARTWORK", "ChatFontNormal")
        prefix:SetPoint("LEFT")
        editor.HoldPrefix = prefix
    end
    prefix:SetText(message:sub(1, #strings.holdPrefix - 1))
    prefix:SetWidth(0)
    editor:SetTextInsets(prefix:GetStringWidth() + 4, 0, 0, 0)
end

HoldThePullMessageControlMixin = CreateFromMixins(SettingsControlMixin)

function HoldThePullMessageControlMixin:Init(initializer)
    SettingsControlMixin.Init(self, initializer)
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
    self:SetValue(self:GetSetting():GetValue())
    self:EvaluateState()
end

function HoldThePullMessageControlMixin:EvaluateState()
    SettingsControlMixin.EvaluateState(self)
    local enabled = self:IsEnabled()
    if not enabled then self.Editor:ClearFocus() end
    self.Editor:SetEnabled(enabled)
    self.Reset:SetEnabled(enabled)
    self:DisplayEnabled(enabled)
end

function HoldThePullMessageControlMixin:SetValue(value)
    local groupLine = self.data.messageKey == "message"
    layoutEditor(self.Editor, groupLine and value)
    if inCombat() then
        staleEditorText[self] = self.Editor:GetText() or ""
    else
        staleEditorText[self] = nil
        if groupLine then value = value:sub(#strings.holdPrefix + 1) end
        self.Editor:SetText(value)
    end
end

function HoldThePullMessageControlMixin:OnEditorFocus()
    if self.data then activeEditor = self end
end

function HoldThePullMessageControlMixin:OnEditorTextChanged(userInput)
    if not userInput or activeEditor ~= self then return end
    local key = self.data.messageKey
    if not staleEditorText[self] then pendingDrafts[key] = nil end
    if key == "message" then
        layoutEditor(self.Editor, cleanEditorDraft(self, self.Editor:GetText()))
    end
end

function HoldThePullMessageControlMixin:OnEditorBlur()
    if activeEditor ~= self then return end
    activeEditor = nil
    local text = readEditorDraft(self)
    if not text then
        if not inCombat() then self:SetValue(self:GetSetting():GetValue()) end
        return
    end
    local key = self.data.messageKey
    local value = cleanEditorDraft(self, text)
    if inCombat() then
        pendingDrafts[key] = value
    else
        self:GetSetting():SetValue(value)
    end
end

function HoldThePullMessageControlMixin:ResetMessage()
    if inCombat() then return end
    self.Editor:ClearFocus()
    self:GetSetting():SetValueToDefault()
end

function HoldThePullMessageControlMixin:Release()
    self.Editor:ClearFocus()
    staleEditorText[self] = nil
    SettingsControlMixin.Release(self)
end

function addon.discardPendingMessage(key)
    pendingDrafts[key] = nil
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
    local editor = activeEditor
    if editor and staleEditorText[editor] and readEditorDraft(editor) then
        pendingDrafts[editor.data.messageKey] = nil
        staleEditorText[editor] = nil
    end
    for key, draft in pairs(pendingDrafts) do
        pendingDrafts[key] = nil
        addon.settings.set(key, draft)
    end
    for row in pairs(staleEditorText) do
        row:SetValue(row:GetSetting():GetValue())
    end
end
