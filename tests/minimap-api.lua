return function(env)
    local noop = function() end
    local listeners = {}
    local widgetMethods = {}
    local widgetMeta = { __index = widgetMethods }
    local function widget(parent)
        return setmetatable({ parent = parent, shown = true, scripts = {}, scale = 1 }, widgetMeta)
    end
    function widgetMethods:GetParent() return self.parent end
    function widgetMethods:GetScript(name) return self.scripts[name] end
    function widgetMethods:SetScript(name, fn) self.scripts[name] = fn end
    function widgetMethods:HookScript(name, fn)
        local previous = self.scripts[name]
        self.scripts[name] = function(...)
            if previous then previous(...) end
            fn(...)
        end
    end
    function widgetMethods:RegisterEvent(event)
        listeners[event] = listeners[event] or {}
        listeners[event][self] = true
    end
    function widgetMethods:SetPoint(...) self.point = { ... } end
    function widgetMethods:SetSize(width, height) self.width, self.height = width, height end
    function widgetMethods:GetWidth() return self.width end
    function widgetMethods:GetHeight() return self.height end
    function widgetMethods:Show() self.shown = true end
    function widgetMethods:Hide() self.shown = false end
    function widgetMethods:IsShown() return self.shown end
    function widgetMethods:IsMouseOver() return self.mouseOver == true end
    function widgetMethods:CreateTexture() return widget(self) end
    function widgetMethods:CreateAnimationGroup() return widget(self) end
    function widgetMethods:CreateAnimation() return widget(self) end
    function widgetMethods:SetTexCoord(...)
        self.texCoord = { ... }
        self.texCoordWrites = (self.texCoordWrites or 0) + 1
    end
    function widgetMethods:LockHighlight() self.highlightLocked = true end
    function widgetMethods:UnlockHighlight() self.highlightLocked = false end
    function widgetMethods.GetCenter() return 100, 100 end
    function widgetMethods:GetEffectiveScale() return self.scale end
    function widgetMethods.GetVertexColor() return 1, 1, 1 end
    local ignoredMethods = {
        "SetFrameStrata", "SetFixedFrameStrata", "SetFrameLevel", "SetFixedFrameLevel",
        "RegisterForClicks", "RegisterForDrag", "SetHighlightTexture", "ClearAllPoints",
        "SetTexture", "SetVertexColor", "SetOrder", "SetDuration", "SetFromAlpha",
        "SetToAlpha", "SetStartDelay", "SetToFinalAlpha",
    }
    for _, method in ipairs(ignoredMethods) do widgetMethods[method] = noop end
    env.securecallfunction = function(fn, ...) return fn(...) end
    if not env.UIParent then
        env.UIParent = widget()
        env.UIParent:SetSize(800, 600)
    end
    env.Minimap = widget(env.UIParent)
    env.Minimap:SetSize(200, 200)
    env.GetCursorPosition = function() return 100, 200 end
    local compartment = widget(env.Minimap)
    compartment.registeredAddons = {}
    function compartment:UpdateDisplay()
        self.shown = #self.registeredAddons > 0 and (self.isTestBuild or not self.userAddonsDisabled)
    end
    -- luacheck: push ignore 631
    -- Registration fields: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Minimap/Mainline/AddonCompartment.lua#L152-L164
    -- Click input: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Minimap/Mainline/AddonCompartment.lua#L127-L129
    -- luacheck: pop
    function compartment:RegisterAddon(entry)
        self.registeredAddons[#self.registeredAddons + 1] = entry
        self:UpdateDisplay()
    end
    compartment:UpdateDisplay()
    env.AddonCompartmentFrame = compartment
    local function createFrame(kind, _, parent)
        local frame = widget(parent)
        if kind == "GameTooltip" then
            frame.shown, frame.lines, frame.writes = false, {}, {}
            function frame:SetOwner(owner)
                self.owner, self.lines = owner, {}
            end
            function frame:IsOwned(owner) return self.owner == owner end
            function frame:AddLine(line) self.lines[#self.lines + 1] = line end
            function frame:Hide() self.shown, self.owner = false, nil end
            for _, method in ipairs({ "SetOwner", "SetPoint", "AddLine", "Show", "Hide" }) do
                local apply = frame[method]
                frame[method] = function(self, ...)
                    self.writes[#self.writes + 1] = method
                    apply(self, ...)
                end
            end
        end
        return frame
    end
    return createFrame, function(event, ...)
        for frame in pairs(listeners[event] or {}) do
            local handler = frame:GetScript("OnEvent")
            if handler then handler(frame, event, ...) end
        end
    end
end
