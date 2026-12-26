-- Compact party and raid frames shared by the marker scenarios and the marker proof.
return function(client)
    local assert, new = client.assert, client.new

    local function compactMember(unit, visible)
        local member = { unit = unit, IsVisible = visible, scale = 1, GetBuffAuraSize = function() return 11 end }
        function member.GetHeight() return 36 end
        function member:GetEffectiveScale() return self.scale end
        member.roleIcon = {
            GetHeight = function() return 17 end,
            GetPoint = function()
                if member.right then return "TOPRIGHT", member, "TOPRIGHT", -3, -2 end
                return "TOPLEFT", member, "TOPLEFT", 3, -2
            end,
        }
        return member
    end

    local function sizeMarker(self, width, height)
        self.width, self.height = width, height
    end

    local function anchorPicture(self, point, member, ...)
        member.picture = self
        self.anchor = { point, ... }
    end

    local function installMarkerFrames(w)
        local function noop() end
        local buttons = {}
        w.markerLayers, w.markerDrivers, w.markerTextures = 0, 0, 0
        w.api.RegisterStateDriver = function(frame, state, condition)
            assert(not w.combat and frame.template == "SecureFrameTemplate")
            assert(state == "visibility" and condition == "[combat] hide; show")
            frame.hideInCombat = true
            w.markerDrivers = w.markerDrivers + 1
        end
        w.api.UnitGroupRolesAssigned = function(unit) return w.roles[unit] end
        w.api.MenuUtil = { CreateContextMenu = function(owner, build)
            w.menu = {}
            build(owner, {
                CreateTitle = function(_, title) w.menu.title = title end,
                CreateButton = function(_, label, choose) w.menu[label] = choose end,
            })
        end }
        local function show(self) self.shown = true end
        local function hide(self) self.shown = false end
        local function isVisible(self)
            return self.shown and self.parent.shown ~= false and not (self.parent.hideInCombat and w.combat)
        end
        local iconPattern = "^Interface\\TargetingFrame\\UI%-RaidTargetingIcon_([1-8])$"
        local function setTexture(self, texture) self.texture = texture end
        function w:marker(row)
            local member = type(row) == "number" and self.api.CompactPartyFrame.memberUnitFrames[row] or row
            local icon = member.picture
            return icon and isVisible(icon) and assert(tonumber(icon.texture:match(iconPattern)), icon.texture)
        end
        w.api.CreateFrame = function(kind, _, parent, template)
            assert(not w.combat, "Cannot create marker frames or buttons in combat")
            if kind == "Frame" then
                w.markerLayers = w.markerLayers + 1
                return { template = template, SetAllPoints = noop,
                    SetFrameStrata = function(self, strata) self.strata = strata end,
                    SetShown = function(self, shown) self.shown = shown end,
                    CreateTexture = function(layer)
                        w.markerTextures = w.markerTextures + 1
                        return { parent = layer, SetTexture = setTexture, Show = show, Hide = hide,
                            SetSize = sizeMarker, SetPoint = anchorPicture }
                    end }
            end
            assert(kind == "Button" and (not template or template == "SecureActionButtonTemplate"))
            local attributes, clicks, passThrough = {}, {}, {}
            return {
                SetPoint = function(self, point, member, ...)
                    assert(not w.combat)
                    assert(member.unit, "Cannot anchor protected frames to regions")
                    buttons[member.unit], member.button = self, self
                    self.anchor = { point, ... }
                end,
                parent = parent, template = template, attributes = attributes,
                SetSize = function(...) assert(not w.combat) sizeMarker(...) end,
                SetPassThroughButtons = function(_, ...)
                    assert(not w.combat)
                    for _, button in ipairs({ ... }) do passThrough[button] = true end
                end,
                RegisterForClicks = function(_, ...)
                    for _, click in ipairs({ ... }) do clicks[click] = true end
                end,
                SetScript = function(self, name, fn) self[name] = fn end,
                Click = function(self, mouseButton)
                    if not isVisible(self) or passThrough[mouseButton] then return false end
                    assert(clicks[mouseButton .. "Up"] or clicks.AnyUp)
                    if self.OnClick then self:OnClick(mouseButton) end
                    if self.PostClick then self:PostClick(mouseButton) end
                    return true
                end,
                Show = function(self) assert(not w.combat) show(self) end,
                Hide = function(self) assert(not w.combat) hide(self) end,
                IsShown = function(self) return self.shown end,
                SetAttribute = function(_, key, value) assert(not w.combat) attributes[key] = value end,
                GetAttribute = function(_, key) return attributes[key] end,
            }
        end
        return buttons
    end

    local function installPartyFrames(w)
        local members = {}
        w.roles = { player = "HEALER", party1 = "TANK", party2 = "HEALER" }
        local function occupied(self) return w.roster[self.unit] ~= nil end
        for i, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
            members[i] = compactMember(unit, occupied)
        end
        w.api.CompactPartyFrame = { memberUnitFrames = members, HookScript = w.api.PartyFrame.HookScript,
            IsVisible = function(self) return not self.hidden end }
        w.api.EditModeManagerFrame = { ArePartyFramesForcedShown = function() return w.partyPreview == true end }
        w.markerButtons = installMarkerFrames(w)
    end

    local function markedParty()
        local w = new()
        installPartyFrames(w)
        w:set("tankHealerMarks", true)
        return w, w.markerButtons
    end

    local function compactRaidMember(unit)
        local member = compactMember(unit, function() return true end)
        member.groupType = 1
        return member
    end

    local function raidFrame(w, roles, frames)
        installMarkerFrames(w)
        frames = frames or { compactRaidMember("raid2") }
        w.api.CompactRaidGroupTypeEnum = { Raid = 1 }
        w.api.UnitGroupRolesAssigned = function(unit) return assert(roles[unit]) end
        w.api.CompactRaidFrameContainer = {
            IsVisible = function(self) return not self.hidden end, HookScript = w.api.PartyFrame.HookScript,
            ApplyToFrames = function(_, kind, apply)
                assert(kind == "normal")
                for _, frame in ipairs(frames) do apply(frame) end
            end,
        }
        w.group, w.zone = "RAID", "raid"
        w:event("GROUP_ROSTER_UPDATE")
        return frames[1]
    end

    return { party = installPartyFrames, markedParty = markedParty, raidMember = compactRaidMember, raid = raidFrame }
end
