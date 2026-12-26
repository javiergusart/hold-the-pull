-- luacheck: read globals AddonCompartmentFrame
local addonName, addon = ...
local access, L = addon.access, addon.strings.enUS
local broker = LibStub("LibDataBroker-1.1")
local icon = LibStub("LibDBIcon-1.0")
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local launcher, creating, iconDB
local compartmentRegistered, guardedVersion, wrappedVersion, guardedCallbacks
local libraryStart, libraryStop, libraryLeave
local pendingRelease, pendingLeave, hovered, settlingLeave, dragging, ownDrag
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

local function moveButton(frame)
    if access.inCombat() then return end
    local x, y = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local position = math.deg(math.atan2(cursorY / scale - y, cursorX / scale - x)) % 360
    local db = frame.db or frame
    db.minimapPos = position
    -- Another addon can refresh the button with its own table.
    HoldThePullDB.minimap.minimapPos = position
    icon:SetButtonToPosition(frame, position)
end
local dragUpdate = moveButton

-- LibDBIcon's own drag blocks hover on every other button until it ends, so a fight could leave them stuck.
local function startDrag(frame)
    -- After an earlier drag or a hover that began in combat, the faded buttons need showing again.
    local enter = frame:GetScript("OnEnter")
    if enter and hovered ~= true then enter(frame) end
    hovered = nil
    icon.tooltip:Hide()
    frame:LockHighlight()
    frame.isMouseDown = true
    frame.icon:UpdateCoord()
    dragUpdate, ownDrag = moveButton, true
    frame:SetScript("OnUpdate", dragUpdate)
end

local function overMinimapButton()
    if Minimap:IsMouseOver() then return true end
    for _, button in next, icon.objects do
        if button:IsMouseOver() then return true end
    end
end

-- LibDBIcon's own stop fades every button even while the mouse is still on one. Leaving that one fades them later.
local function stopDrag(frame)
    ownDrag, hovered = nil, frame:IsMouseOver()
    frame.isMouseDown = false
    frame.icon:UpdateCoord()
    if overMinimapButton() then return end
    for _, button in next, icon.objects do
        if button.showOnMouseover then button.fadeOut:Play() end
    end
end

local function guardHover(button)
    wrap(button, "OnEnter", function(enter)
        return function(frame, ...)
            pendingLeave, settlingLeave = nil, nil
            if access.inCombat() or frame:GetScript("OnUpdate") == dragUpdate then return end
            hovered = true
            enter(frame, ...)
        end
    end)
    wrap(button, "OnLeave", function(leave)
        -- A newer LibDBIcon can load before a leave from combat is settled.
        local fromLibrary = leave == libraryLeave
        return function(frame, ...)
            -- Another addon's script can hand the leave back to an older wrapper of ours.
            if settlingLeave then
                if fromLibrary and settlingLeave == "skip" then return end
                return leave(frame, ...)
            end
            local tip = icon.tooltip
            if not hovered and not tip:IsOwned(frame) then return end
            local fight, args, count = access.inCombat(), { ... }, select("#", ...)
            local function settle()
                local suppressLib = hovered == "faded" or (fight and overMinimapButton())
                    or (tip:IsShown() and not tip:IsOwned(frame))
                hovered = nil
                if fromLibrary then
                    if not suppressLib then leave(frame, unpack(args, 1, count)) end
                    return
                end
                -- Other addons still get to clean up when LibDBIcon's own fade has to be skipped.
                settlingLeave = suppressLib and "skip" or "run"
                local ok, problem = pcall(leave, frame, unpack(args, 1, count))
                settlingLeave = nil
                if not ok then error(problem, 0) end
            end
            if fight then
                hideTooltip(frame)
                pendingLeave = settle
            else
                settle()
            end
        end
    end)
end

local function release(frame, handler, ...)
    if pendingRelease then return end
    local args, count = { ... }, select("#", ...)
    local function settle()
        local update = frame:GetScript("OnUpdate")
        handler(frame, unpack(args, 1, count))
        -- LibDBIcon clears OnUpdate after a drag, even when another addon set it.
        if update and not frame:GetScript("OnUpdate") then frame:SetScript("OnUpdate", update) end
    end
    if access.inCombat() then pendingRelease = settle else settle() end
end

local function endDrag(frame, stop, ...)
    dragging = nil
    if ownDrag and stop == libraryStop then stop = stopDrag end
    if frame:GetScript("OnUpdate") == dragUpdate then frame:SetScript("OnUpdate", nil) end
    frame:UnlockHighlight()
    release(frame, stop, ...)
end

local function guardButton(button)
    libraryLeave = libraryLeave or button:GetScript("OnLeave")
    guardHover(button)
    wrap(button, "OnMouseDown", function(down)
        return function(frame, ...)
            if pendingRelease or access.inCombat() then return end
            -- A drag can end without our stop script, and the next click is not part of it.
            if not frame.isMouseDown then dragging = nil end
            down(frame, ...)
        end
    end)
    wrap(button, "OnMouseUp", function(up)
        return function(frame, ...)
            if not frame.isMouseDown then return end
            if not dragging then
                release(frame, up, ...)
            elseif not frame:GetScript("OnUpdate") or not frame:GetScript("OnDragStop") then
                -- Another addon can clear the drag's OnUpdate, and locking the button removes OnDragStop.
                endDrag(frame, dragStop or up, ...)
            end
        end
    end)
    wrap(button, "OnDragStart", function(start)
        return function(frame, ...)
            if pendingRelease or access.inCombat() or frame:GetScript("OnUpdate") then return end
            if start == libraryStart then start = startDrag end
            -- Only startDrag marks the drag as ours, even from inside another addon's wrapper.
            ownDrag = nil
            start(frame, ...)
            hovered = nil
            local move = frame:GetScript("OnUpdate")
            dragging = move ~= nil or ownDrag == true
            if not move or move == dragUpdate then return end
            dragUpdate = function(self, ...)
                if not access.inCombat() then move(self, ...) end
            end
            frame:SetScript("OnUpdate", dragUpdate)
        end
    end)
    wrap(button, "OnDragStop", function(stop)
        dragStop = stop
        return function(frame, ...)
            if frame.isMouseDown then endDrag(frame, stop, ...) end
        end
    end)
end

local function ownButton()
    local button = icon:GetMinimapButton(addonName)
    if button and button.dataObject == launcher then return button end
end

-- Other addons can keep these inside their own wrappers. LibDBIcon's scripts may only become readable later,
-- so check for them on each drag.
local function guardDrag(button)
    local start, stop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
    if not start or not stop then return end
    if libraryStart and (start ~= libraryStart or stop ~= libraryStop) then return end
    button:SetScript("OnDragStart", function(frame, ...)
        if libraryStart then startDrag(frame) else start(frame, ...) end
    end)
    button:SetScript("OnDragStop", function(frame, ...)
        if ownDrag then stopDrag(frame) else (libraryStop or stop)(frame, ...) end
    end)
end

-- Other addons can wrap a new button's scripts when LibDBIcon announces it, so put ours in first.
local function guardCallbacks()
    local callbacks = icon.callbacks
    local fire = callbacks and callbacks.Fire
    if callbacks == guardedCallbacks or type(fire) ~= "function" then return end
    guardedCallbacks = callbacks
    callbacks.Fire = function(self, event, ...)
        if event == "LibDBIcon_IconCreated" then
            local button, name = ...
            -- Another addon can register our launcher before NewDataObject has returned it.
            local ours = launcher or creating and broker:GetDataObjectByName(addonName)
            if name == addonName and ours and button.dataObject == ours then
                guardDrag(button)
                libraryLeave = button:GetScript("OnLeave")
                guardHover(button)
            end
        end
        return fire(self, event, ...)
    end
end

-- A later addon can load a newer LibDBIcon, so do this once for each version.
local function guardLibrary()
    local _, version = LibStub("LibDBIcon-1.0")
    if version == guardedVersion then return end
    -- Scripts from the previous version would make guardDrag skip a new button.
    libraryStart, libraryStop = nil, nil
    guardCallbacks()
    -- LibDBIcon keeps its drag scripts private, so unlock a stand-in button to collect them.
    local standIn, start, stop = {}, nil, nil
    icon.objects[standIn] = { SetScript = function(_, script, handler)
        if script == "OnDragStart" then start = handler elseif script == "OnDragStop" then stop = handler end
    end }
    local ok = pcall(icon.Unlock, icon, standIn)
    icon.objects[standIn] = nil
    if ok and type(start) == "function" and type(stop) == "function" then
        libraryStart, libraryStop, guardedVersion = start, stop, version
    end
    if version == wrappedVersion then return end
    -- A newer LibDBIcon also puts its own OnLeave back, so read that again.
    wrappedVersion, libraryLeave = version, nil
    -- Unlock and Refresh put LibDBIcon's own drag scripts back.
    for _, method in ipairs({ "Unlock", "Refresh" }) do
        local restore = icon[method]
        icon[method] = function(self, name, ...)
            restore(self, name, ...)
            local button = name == addonName and ownButton()
            if button then guardButton(button) end
        end
    end
end

local function makeIconDB(db, lock)
    return setmetatable({ lock = lock }, {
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
end

local function refreshButton()
    local db = HoldThePullDB.minimap
    guardLibrary()
    if not launcher then
        creating = not broker:GetDataObjectByName(addonName)
        launcher = broker:NewDataObject(addonName, {
            type = "launcher",
            label = L.title,
            icon = media .. "icon",
            OnClick = click,
            OnTooltipShow = tooltip,
        })
        creating = nil
    end
    if launcher and not icon:IsRegistered(addonName) then
        iconDB = makeIconDB(db)
        icon:Register(addonName, launcher, iconDB)
    end
    local button = ownButton()
    if not button then return end
    -- Another addon can register the button with its own table when it hears about the new launcher.
    if not iconDB or button.db ~= iconDB then
        iconDB = makeIconDB(db, button.db and button.db.lock or not button:GetScript("OnDragStart"))
        button.db = iconDB
        icon:SetButtonToPosition(button, db.minimapPos)
    end
    guardButton(button)
    if db.hide and button:IsShown() then
        icon:Hide(addonName)
    elseif not db.hide and not button:IsShown() then
        icon:Show(addonName)
    end
end

local function registerCompartment()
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

local function refresh()
    if access.inCombat() then return end
    addon.protect(refreshButton)
    addon.protect(registerCompartment)
end

-- A newer LibDBIcon puts its own scripts back on every button when it loads.
local function addonLoaded()
    local _, version = LibStub("LibDBIcon-1.0")
    if version == guardedVersion then return end
    if not access.inCombat() then return refresh() end
    -- Guard the scripts now. The rest of the refresh waits until combat ends.
    guardLibrary()
    local button = ownButton()
    if button then guardButton(button) end
end

local function afterCombat()
    if access.inCombat() then return end
    local settleRelease, settleLeave = pendingRelease, pendingLeave
    pendingRelease, pendingLeave = nil, nil
    if settleRelease then addon.protect(settleRelease) end
    if settleLeave then addon.protect(settleLeave) end
    refresh()
end

-- LibDBIcon keeps every button visible while you hover the minimap and fades them when you leave it.
-- A leave from combat skips that fade but still reaches other addons.
Minimap:HookScript("OnEnter", function() hovered = pendingLeave and "faded" or nil end)

addon.minimap = { refresh = refresh, addonLoaded = addonLoaded, afterCombat = afterCombat }
