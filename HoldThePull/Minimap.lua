-- luacheck: read globals AddonCompartmentFrame
local addonName, addon = ...
local access, L = addon.access, addon.strings.enUS
local broker = LibStub("LibDataBroker-1.1")
local icon = LibStub("LibDBIcon-1.0")
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local compartmentRegistered
local pendingRelease, pendingLeave, hovered
local wrappers, dragStop = {}

local function click(_, button)
    if button == "LeftButton" then
        access.openOptions()
    elseif button == "RightButton" then
        access.toggle()
    end
end

local function tooltip(tip)
    tip:AddLine(L.title)
    tip:AddLine(L.minimapOpen, 1, 1, 1)
    tip:AddLine(L.minimapToggle, 1, 1, 1)
end

local function hideTooltip(owner)
    if icon.tooltip:IsOwned(owner) then icon.tooltip:Hide() end
end

-- LibDBIcon can put its own scripts back, so only skip the ones that are still ours.
local function wrap(button, script, create)
    local handler = button:GetScript(script)
    if not handler or handler == wrappers[script] then return end
    wrappers[script] = create(handler)
    button:SetScript(script, wrappers[script])
end

local function guardHover(button)
    wrap(button, "OnEnter", function(enter)
        return function(frame)
            pendingLeave = nil
            if access.inCombat() then return end
            hovered = true
            enter(frame)
        end
    end)
    wrap(button, "OnLeave", function(leave)
        return function(frame)
            local tip = icon.tooltip
            if not hovered and not tip:IsOwned(frame) then return end
            local function settle()
                hovered = nil
                if tip:IsOwned(frame) or not tip:IsShown() then leave(frame) end
            end
            if access.inCombat() then
                hideTooltip(frame)
                pendingLeave = settle
            else
                settle()
            end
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

local function endDrag(frame, stop)
    frame:SetScript("OnUpdate", nil)
    frame:UnlockHighlight()
    release(frame, stop)
end

local function guardButton(button)
    guardHover(button)
    wrap(button, "OnMouseDown", function(down)
        return function(frame)
            if not pendingRelease and not access.inCombat() then down(frame) end
        end
    end)
    wrap(button, "OnMouseUp", function(up)
        return function(frame)
            if not frame.isMouseDown then return end
            if not frame:GetScript("OnUpdate") then
                release(frame, up)
            elseif not frame:GetScript("OnDragStop") then
                -- Locking the button during a drag removes the script that ends it.
                endDrag(frame, dragStop or up)
            end
        end
    end)
    wrap(button, "OnDragStart", function(start)
        return function(frame)
            if pendingRelease or access.inCombat() or frame:GetScript("OnUpdate") then return end
            hovered = nil
            start(frame)
            local move = frame:GetScript("OnUpdate")
            if not move then return end
            frame:SetScript("OnUpdate", function(self)
                if not pendingRelease and not access.inCombat() then move(self) end
            end)
        end
    end)
    wrap(button, "OnDragStop", function(stop)
        dragStop = stop
        return function(frame)
            if frame.isMouseDown then endDrag(frame, stop) end
        end
    end)
end

local function createButton(db)
    local launcher = broker:GetDataObjectByName(addonName) or broker:NewDataObject(addonName, {
        type = "launcher",
        label = L.title,
        icon = media .. "icon",
        OnClick = click,
        OnTooltipShow = tooltip,
    })
    -- Another addon can register the button when it hears about the new launcher.
    if not launcher or icon:IsRegistered(addonName) then return end
    icon:Register(addonName, launcher, setmetatable({}, {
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
    }))
end

local function refresh()
    if access.inCombat() then return end
    local db = HoldThePullDB.minimap
    if not icon:IsRegistered(addonName) then createButton(db) end
    local button = icon:GetMinimapButton(addonName)
    if button then
        guardButton(button)
        if db.hide and button:IsShown() then
            icon:Hide(addonName)
        elseif not db.hide and not button:IsShown() then
            icon:Show(addonName)
        end
    end
    local compartment = AddonCompartmentFrame
    if compartmentRegistered or not HoldThePullDB.showCompartment or not compartment then return end
    compartment:RegisterAddon({
        text = addonName,
        icon = media .. "compartment-icon",
        func = function(_, input)
            click(nil, input.buttonName)
        end,
        funcOnEnter = function(frame)
            if access.inCombat() then return end
            local tip = icon.tooltip
            tip:SetOwner(frame, "ANCHOR_LEFT")
            tooltip(tip)
            tip:Show()
        end,
        funcOnLeave = hideTooltip,
    })
    compartmentRegistered = true
end

local function afterCombat()
    if access.inCombat() then return end
    local settleRelease, settleLeave = pendingRelease, pendingLeave
    pendingRelease, pendingLeave = nil, nil
    if settleRelease then settleRelease() end
    if settleLeave then settleLeave() end
    refresh()
end

-- LibDBIcon keeps every button visible while you hover the minimap and fades them when you leave it.
Minimap:HookScript("OnEnter", function() hovered, pendingLeave = nil, nil end)

addon.minimap = { refresh = refresh, afterCombat = afterCombat }
