-- luacheck: read globals AddonCompartmentFrame
local addonName, addon = ...
local access, L = addon.access, addon.strings.enUS
local broker = LibStub("LibDataBroker-1.1")
local icon = LibStub("LibDBIcon-1.0")
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local launcher, creating, iconDB
local compartmentRegistered, guardedVersion, wrappedVersion, loadedVersion, seenVersion, guardedCallbacks
local libraryStart, libraryStop, libraryLeave
local pendingRelease, pendingLeave, hovered, settlingLeave, dragging, dragAborted, ownDrag, stoppingOwnDrag
local inMouseDown, inDragStart, foreignUpdate
local hookedButton, rawSetScript, upgradeSeen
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

local function setScript(button, script, handler)
    if button == hookedButton and rawSetScript then
        rawSetScript(button, script, handler)
    else
        button:SetScript(script, handler)
    end
end

-- LibDBIcon can put its own scripts back, so only skip the ones that are still ours.
local function wrap(button, script, create)
    local handler = button:GetScript(script)
    if not handler or handler == wrappers[script] then return end
    wrappers[script] = create(handler)
    setScript(button, script, wrappers[script])
end

local function finiteNumber(value)
    return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

local function moveButton(frame)
    if access.inCombat() then return end
    local x, y = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not (finiteNumber(x) and finiteNumber(y) and finiteNumber(cursorX) and finiteNumber(cursorY)
        and finiteNumber(scale) and scale > 0) then
        return
    end
    local scaledX, scaledY = cursorX / scale, cursorY / scale
    if not (finiteNumber(scaledX) and finiteNumber(scaledY)) then return end
    local position = math.deg(math.atan2(scaledY - y, scaledX - x)) % 360
    if not finiteNumber(position) then return end
    local db = frame.db or frame
    db.minimapPos = position
    -- Another addon can refresh the button with its own table.
    HoldThePullDB.minimap.minimapPos = position
    icon:SetButtonToPosition(frame, position)
end
local dragUpdate = moveButton

-- LibDBIcon's own drag blocks hover on every other button until it ends, so a fight could leave them stuck.
local function startDrag(frame)
    hovered = nil
    hideTooltip(frame)
    for _, button in next, icon.objects do
        if button.showOnMouseover then
            button.fadeOut:Stop()
            button:SetAlpha(1)
        end
    end
    frame:LockHighlight()
    frame.isMouseDown = true
    frame.icon:UpdateCoord()
    dragUpdate, dragging, ownDrag, foreignUpdate = moveButton, true, true, nil
    setScript(frame, "OnUpdate", dragUpdate)
end

local function overMinimapButton()
    if Minimap:IsMouseOver() then return true end
    for _, button in next, icon.objects do
        if button:IsMouseOver() then return true end
    end
end

-- LibDBIcon's own stop fades every button even while the mouse is still on one. Leaving that one fades them later.
local function stopDrag(frame)
    ownDrag, stoppingOwnDrag, hovered = nil, nil, frame:IsMouseOver()
    frame.isMouseDown = false
    frame.icon:UpdateCoord()
    if overMinimapButton() then return end
    for _, button in next, icon.objects do
        if button.showOnMouseover then button.fadeOut:Play() end
    end
end

local function runLibraryStop(frame, stop, ...)
    local update = frame:GetScript("OnUpdate")
    local restore = update and update == foreignUpdate and update or nil
    local ok, problem = pcall(stop, frame, ...)
    if restore and not frame:GetScript("OnUpdate") then
        foreignUpdate = restore
        setScript(frame, "OnUpdate", restore)
    end
    if not ok then error(problem, 0) end
end

local function leaveDataObject(frame)
    local data = frame.dataObject
    local onLeave = data and data.OnLeave
    if type(onLeave) == "function" then onLeave(frame) end
end

local function createLeaveWrapper(leave)
    -- A newer LibDBIcon can load before a leave from combat is settled.
    local fromLibrary = leave == libraryLeave
    return function(frame, ...)
        -- Another addon's script can hand the leave back to an older wrapper of ours.
        if settlingLeave then
            if fromLibrary and settlingLeave == "skip" then
                settlingLeave = "skipped"
                leaveDataObject(frame)
                return
            end
            if fromLibrary and settlingLeave == "skipped" then return end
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
                if not suppressLib then
                    leave(frame, unpack(args, 1, count))
                else
                    leaveDataObject(frame)
                end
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
    wrap(button, "OnLeave", createLeaveWrapper)
end

local function release(frame, handler, owned, ...)
    if pendingRelease then return end
    local args, count = { ... }, select("#", ...)
    local function settle()
        if owned then stoppingOwnDrag = true end
        local ok, problem = pcall(handler, frame, unpack(args, 1, count))
        stoppingOwnDrag = nil
        if not ok then error(problem, 0) end
    end
    if access.inCombat() then pendingRelease = settle else settle() end
end

local function endDrag(frame, stop, ...)
    local owned = ownDrag
    dragging, dragAborted, ownDrag = nil, nil, nil
    if frame:GetScript("OnUpdate") == dragUpdate then setScript(frame, "OnUpdate", nil) end
    frame:UnlockHighlight()
    if stop == libraryStop then
        if owned then
            stop = stopDrag
        else
            local rawStop = stop
            stop = function(target, ...) runLibraryStop(target, rawStop, ...) end
        end
    end
    release(frame, stop, owned, ...)
end

local makeDragStartShim, makeDragStopShim, guardLibrary, hookButton

local function guardButton(button)
    hookButton(button)
    libraryLeave = libraryLeave or button:GetScript("OnLeave")
    guardHover(button)
    wrap(button, "OnMouseDown", function(down)
        return function(frame, ...)
            if pendingRelease or access.inCombat() then return end
            -- A drag can end without our stop script, and the next click is not part of it.
            if not frame.isMouseDown then dragging, dragAborted, ownDrag = nil, nil, nil end
            inMouseDown = true
            local ok, problem = pcall(down, frame, ...)
            inMouseDown = nil
            if not ok then error(problem, 0) end
        end
    end)
    wrap(button, "OnMouseUp", function(up)
        return function(frame, ...)
            if dragging then
                if dragAborted or not frame:GetScript("OnUpdate") or not frame:GetScript("OnDragStop") then
                    -- Another addon can clear the drag's OnUpdate, and locking the button removes OnDragStop.
                    endDrag(frame, dragStop or up, ...)
                end
            elseif frame.isMouseDown then
                release(frame, up, false, ...)
            end
        end
    end)
    wrap(button, "OnDragStart", function(start)
        return function(frame, ...)
            if pendingRelease or access.inCombat() or frame:GetScript("OnUpdate") then return end
            if start == libraryStart then start = startDrag end
            -- Only startDrag marks the drag as ours, even from inside another addon's wrapper.
            ownDrag, dragAborted = nil, nil
            inDragStart = true
            local ok, problem = pcall(start, frame, ...)
            inDragStart = nil
            hovered = nil
            local move = frame:GetScript("OnUpdate")
            dragging = move ~= nil or ownDrag == true
            dragAborted = not ok and dragging or nil
            if move and move ~= dragUpdate then
                dragUpdate = function(self, ...)
                    if not access.inCombat() then move(self, ...) end
                end
                setScript(frame, "OnUpdate", dragUpdate)
            end
            if not ok then error(problem, 0) end
        end
    end)
    wrap(button, "OnDragStop", function(stop)
        dragStop = stop
        return function(frame, ...)
            if dragging or frame.isMouseDown then endDrag(frame, stop, ...) end
        end
    end)
end

local function ownButton()
    local button = icon:GetMinimapButton(addonName)
    if button and button.dataObject == launcher then return button end
end

function makeDragStartShim(start)
    return function(frame, ...)
        if libraryStart then startDrag(frame) else start(frame, ...) end
    end
end

function makeDragStopShim(stop)
    return function(frame, ...)
        if stoppingOwnDrag or ownDrag then
            stopDrag(frame)
        else
            runLibraryStop(frame, libraryStop or stop, ...)
        end
    end
end

-- Other addons can keep these inside their own wrappers. LibDBIcon's scripts may only become readable later,
-- so check for them on each drag.
local function guardDrag(button)
    local start, stop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
    if not start or not stop then return end
    if libraryStart and (start ~= libraryStart or stop ~= libraryStop) then return end
    setScript(button, "OnDragStart", makeDragStartShim(start))
    setScript(button, "OnDragStop", makeDragStopShim(stop))
end

-- Intercept LibDBIcon's upgrade scripts before another addon can wrap them prior to ADDON_LOADED.
function hookButton(button)
    if button == hookedButton then return end
    local original = button.SetScript
    if type(original) ~= "function" then return end
    hookedButton, rawSetScript = button, original
    button.SetScript = function(self, script, handler)
        if self ~= button then return original(self, script, handler) end
        local _, version = LibStub("LibDBIcon-1.0")
        if version ~= seenVersion then
            seenVersion, upgradeSeen, libraryLeave = version, {}, nil
            guardLibrary()
        end
        if script == "OnUpdate" then
            if handler == nil then
                foreignUpdate = nil
            elseif not inDragStart
                and (inMouseDown or not self.isMouseDown or (ownDrag and self:GetScript("OnUpdate") ~= nil)) then
                foreignUpdate = handler
            else
                foreignUpdate = nil
                if not inDragStart and not self:GetScript("OnUpdate") then ownDrag = nil end
            end
            return original(self, script, handler)
        end
        if type(handler) == "function" then
            if script == "OnDragStart" then
                if libraryStart and handler == libraryStart
                    or not libraryStart and upgradeSeen and not upgradeSeen.OnDragStart then
                    if upgradeSeen then upgradeSeen.OnDragStart = true end
                    return original(self, script, makeDragStartShim(handler))
                end
            elseif script == "OnDragStop" then
                if libraryStop and handler == libraryStop
                    or not libraryStop and upgradeSeen and not upgradeSeen.OnDragStop then
                    if upgradeSeen then upgradeSeen.OnDragStop = true end
                    return original(self, script, makeDragStopShim(handler))
                end
            elseif script == "OnEnter" then
                if upgradeSeen then
                    upgradeSeen.OnDragStart = true
                    upgradeSeen.OnDragStop = true
                end
            elseif script == "OnLeave" then
                if upgradeSeen and not upgradeSeen.OnLeave or libraryLeave and handler == libraryLeave then
                    if upgradeSeen then
                        upgradeSeen.OnDragStart = true
                        upgradeSeen.OnDragStop = true
                        upgradeSeen.OnLeave = true
                    end
                    libraryLeave = handler
                    local wrapped = createLeaveWrapper(handler)
                    wrappers.OnLeave = wrapped
                    return original(self, script, wrapped)
                end
            end
        end
        return original(self, script, handler)
    end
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
                hookButton(button)
            end
        end
        return fire(self, event, ...)
    end
end

-- A later addon can load a newer LibDBIcon, so do this once for each version.
function guardLibrary()
    local _, version = LibStub("LibDBIcon-1.0")
    if version ~= seenVersion then seenVersion, upgradeSeen = version, nil end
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
            elseif key ~= "hide" then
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
    if not button then
        loadedVersion = guardedVersion
        return
    end
    -- Another addon can register the button with its own table when it hears about the new launcher.
    if not iconDB or button.db ~= iconDB then
        iconDB = makeIconDB(db, button.db and button.db.lock or not button:GetScript("OnDragStart"))
        button.db = iconDB
        icon:SetButtonToPosition(button, db.minimapPos)
    end
    guardButton(button)
    loadedVersion = guardedVersion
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
    if version == loadedVersion and version == guardedVersion then return end
    if not access.inCombat() then return refresh() end
    -- Guard the scripts now. The rest of the refresh waits until combat ends.
    guardLibrary()
    local button = ownButton()
    if button then guardButton(button) end
    loadedVersion = guardedVersion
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
