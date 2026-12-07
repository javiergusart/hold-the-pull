local _, addon = ...
local strings, inCombat = addon.strings, addon.access.inCombat
local L = strings.enUS
local activeEditor, pendingDraft
local staleEditorText = {}

local function readEditorDraft(row)
    local text = row.Editor:GetText() or ""
    if text ~= staleEditorText[row] then return text end
end

HoldThePullMessageControlMixin = CreateFromMixins(SettingsControlMixin)

function HoldThePullMessageControlMixin:Init(initializer)
    SettingsControlMixin.Init(self, initializer)
    self.Editor:SetMaxBytes(strings.chatVisibleBytes)
    self:SetTooltipFunc(function()
        local label, description = unpack(L.options.message)
        local message = addon.readPendingMessage() or self:GetSetting():GetValue()
        Settings.InitTooltip(label, description .. "\n\n" .. strings.cleanMessage(message))
    end)
    self.Reset:SetText(L.resetMessage)
    self.Reset:SetTooltipFunc(function()
        Settings.InitTooltip(L.resetMessage, L.resetMessageTooltip)
    end)
    self:SetValue(self:GetSetting():GetValue())
    self:EvaluateState()
end

function HoldThePullMessageControlMixin:SetValue(value)
    if inCombat() then
        staleEditorText[self] = self.Editor:GetText() or ""
    else
        staleEditorText[self] = nil
        self.Editor:SetText(value)
    end
end

function HoldThePullMessageControlMixin:OnEditorFocus()
    if self.data then activeEditor = self end
end

function HoldThePullMessageControlMixin:OnEditorTextChanged(userInput)
    if userInput and activeEditor == self and not staleEditorText[self] then
        pendingDraft = nil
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
    local value = strings.cleanMessage(text)
    if inCombat() then
        pendingDraft = value
    else
        self:GetSetting():SetValue(value)
    end
end

function HoldThePullMessageControlMixin:ResetMessage()
    if inCombat() then return end
    self:GetSetting():SetValueToDefault()
    self.Editor:ClearFocus()
end

function HoldThePullMessageControlMixin:Release()
    self.Editor:ClearFocus()
    staleEditorText[self] = nil
    SettingsControlMixin.Release(self)
end

function addon.discardPendingMessage()
    pendingDraft = nil
end

function addon.readPendingMessage()
    return activeEditor and readEditorDraft(activeEditor) or pendingDraft
end

function addon.applyPendingMessage()
    if inCombat() then return end
    local editor = activeEditor
    local draft = pendingDraft
    pendingDraft = nil
    if editor and staleEditorText[editor] and readEditorDraft(editor) then
        staleEditorText[editor] = nil
    elseif draft then
        addon.settings.set("message", draft)
    end
    for row in pairs(staleEditorText) do
        row:SetValue(row:GetSetting():GetValue())
    end
end
