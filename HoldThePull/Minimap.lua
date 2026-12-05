-- luacheck: read globals AddonCompartmentFrame C_GameRules.IsGameRuleActive Enum.GameRule.UserAddonsDisabled
local addonName, addon = ...
local access, L = addon.access, addon.strings.enUS
local broker = LibStub("LibDataBroker-1.1")
local icon = LibStub("LibDBIcon-1.0")
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local launcherTooltip
local compartmentRegistered
local pendingRelease, pendingTooltipLeave

local function click(_, button)
    if button == "LeftButton" then
        access.openOptions()
    elseif button == "RightButton" then
        access.toggle()
    end
end

local function tooltip(tip)
    launcherTooltip = tip
    tip:AddLine(L.title)
    tip:AddLine(L.minimapOpen, 1, 1, 1)
    tip:AddLine(L.minimapToggle, 1, 1, 1)
end

local function guardHover(button)
    local enter, leave = button:GetScript("OnEnter"), button:GetScript("OnLeave")
    button:SetScript("OnEnter", function(frame)
        if access.inCombat() then return end
        pendingTooltipLeave = nil
        enter(frame)
    end)
    button:SetScript("OnLeave", function(frame)
        local tip = launcherTooltip
        if not tip or not tip:IsOwned(frame) or not tip:IsShown() then return end
        if access.inCombat() then
            pendingTooltipLeave = function()
                if tip:IsOwned(frame) and tip:IsShown() then tip:Hide() end
            end
        else
            leave(frame)
        end
    end)
end

local function release(frame, handler)
    if pendingRelease then return end
    if access.inCombat() then
        pendingRelease = function() handler(frame) end
    else
        handler(frame)
    end
end

local function guardButton(button)
    guardHover(button)
    local down = button:GetScript("OnMouseDown")
    local up = button:GetScript("OnMouseUp")
    local start = button:GetScript("OnDragStart")
    local stop = button:GetScript("OnDragStop")
    button:SetScript("OnMouseDown", function(frame)
        if not pendingRelease and not access.inCombat() then down(frame) end
    end)
    button:SetScript("OnMouseUp", function(frame)
        if frame.isMouseDown and not frame:GetScript("OnUpdate") then release(frame, up) end
    end)
    button:SetScript("OnDragStart", function(frame)
        if pendingRelease or access.inCombat() or frame:GetScript("OnUpdate") then return end
        start(frame)
        local move = frame:GetScript("OnUpdate")
        frame:SetScript("OnUpdate", function(self)
            if not pendingRelease and not access.inCombat() then move(self) end
        end)
    end)
    button:SetScript("OnDragStop", function(frame)
        if frame:GetScript("OnUpdate") then release(frame, stop) end
    end)
end

local function refresh()
    if access.inCombat() then return end
    local db = HoldThePullDB.minimap
    local button = icon:GetMinimapButton(addonName)
    if not button then
        local launcher = broker:NewDataObject(addonName, {
            type = "launcher",
            label = L.title,
            icon = media .. "icon",
            OnClick = click,
            OnTooltipShow = tooltip,
        })
        local iconDB = setmetatable({}, {
            __index = function(_, key)
                if key == "hide" or key == "minimapPos" then return db[key] end
            end,
            __newindex = function(t, key, value)
                if key == "minimapPos" then
                    db.minimapPos = value
                else
                    rawset(t, key, value)
                end
            end,
        })
        icon:Register(addonName, launcher, iconDB)
        button = icon:GetMinimapButton(addonName)
        guardButton(button)
    end
    if db.hide and button:IsShown() then
        icon:Hide(addonName)
    elseif not db.hide and not button:IsShown() then
        icon:Show(addonName)
    end
    local compartment = AddonCompartmentFrame
    if compartmentRegistered or not HoldThePullDB.showCompartment or not compartment
        or C_GameRules.IsGameRuleActive(Enum.GameRule.UserAddonsDisabled) then
        return
    end
    -- Allow registration with an empty list even when the compartment reports hidden.
    if not compartment:IsShown() and (not compartment.registeredAddons or #compartment.registeredAddons ~= 0) then
        return
    end
    compartment:RegisterAddon({
        text = addonName,
        icon = media .. "compartment-icon",
        func = function(_, input)
            if HoldThePullDB.showCompartment then click(nil, input.buttonName) end
        end,
        funcOnEnter = function(frame)
            if not HoldThePullDB.showCompartment then return end
            local tip = icon.tooltip
            tip:SetOwner(frame, "ANCHOR_LEFT")
            tooltip(tip)
            tip:Show()
        end,
        funcOnLeave = function(frame)
            local tip = icon.tooltip
            if tip:IsOwned(frame) then tip:Hide() end
        end,
    })
    compartmentRegistered = true
end

local function afterCombat()
    if access.inCombat() then return end
    local settleRelease, settleTooltip = pendingRelease, pendingTooltipLeave
    pendingRelease, pendingTooltipLeave = nil, nil
    if settleRelease then settleRelease() end
    if settleTooltip then settleTooltip() end
    refresh()
end

addon.minimap = { refresh = refresh, afterCombat = afterCombat }
