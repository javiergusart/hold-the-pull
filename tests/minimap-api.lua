return function(env)
    local noop = function() end
    local listeners = {}
    local function widget(parent)
        local frame = { parent = parent, shown = true, scripts = {}, scale = 1 }
        function frame:GetParent() return self.parent end
        function frame:GetScript(name) return self.scripts[name] end
        function frame:SetScript(name, fn) self.scripts[name] = fn end
        function frame:HookScript(name, fn)
            local previous = self.scripts[name]
            self.scripts[name] = function(...)
                if previous then previous(...) end
                fn(...)
            end
        end
        function frame:RegisterEvent(event)
            listeners[event] = listeners[event] or {}
            listeners[event][self] = true
        end
        function frame:SetPoint(...) self.point = { ... } end
        function frame:SetSize(width, height) self.width, self.height = width, height end
        function frame:GetWidth() return self.width end
        function frame:GetHeight() return self.height end
        function frame:Show() self.shown = true end
        function frame:Hide() self.shown = false end
        function frame:IsShown() return self.shown end
        function frame:IsMouseOver() return self.mouseOver == true end
        function frame:CreateTexture() return widget(self) end
        function frame:CreateAnimationGroup() return widget(self) end
        function frame:CreateAnimation() return widget(self) end
        function frame:SetTexCoord(...)
            self.texCoord = { ... }
            self.texCoordWrites = (self.texCoordWrites or 0) + 1
        end
        function frame:LockHighlight() self.highlightLocked = true end
        function frame:UnlockHighlight() self.highlightLocked = false end
        function frame.GetCenter() return 100, 100 end
        function frame:GetEffectiveScale() return self.scale end
        function frame.GetVertexColor() return 1, 1, 1 end
        local ignoredMethods = {
            "SetFrameStrata", "SetFixedFrameStrata", "SetFrameLevel", "SetFixedFrameLevel",
            "RegisterForClicks", "RegisterForDrag", "SetHighlightTexture", "ClearAllPoints",
            "SetTexture", "SetVertexColor", "SetOrder", "SetDuration", "SetFromAlpha",
            "SetToAlpha", "SetStartDelay", "SetToFinalAlpha",
        }
        for _, method in ipairs(ignoredMethods) do frame[method] = noop end
        return frame
    end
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
