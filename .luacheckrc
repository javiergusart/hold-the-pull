std = "lua51"

exclude_files = { "HoldThePull/Libs/*.lua" }

files["HoldThePull/HoldThePull.lua"].read_globals = {
    "CreateFrame", "EventUtil.ContinueOnAddOnLoaded", "C_EventUtils.IsEventValid", "C_Timer.After",
}
files["HoldThePull/HoldThePull.lua"].globals = { "SLASH_HTP1", "SLASH_HTP2", "SlashCmdList.HTP" }
files["HoldThePull/SecretValues.lua"].read_globals = { "issecretvalue" }
files["HoldThePull/Profiles.lua"].globals = { "HoldThePullDB", "HoldThePullCharDB" }
files["HoldThePull/Profiles.lua"].read_globals = { "StaticPopup_Hide" }
files["HoldThePull/WhatsNew.lua"].globals = { "HoldThePullDB.lastSeenVersion", "HoldThePullDB.seenVersions", "HoldThePullDB.whatsNewWindow" }
files["HoldThePull/WhatsNew.lua"].read_globals = {
    "C_AddOns.GetAddOnMetadata", "HoldThePullDB", "CreateFrame", "UIParent", "UISpecialFrames", "CLOSE",
    "C_Timer.After", "GetTime", "InCombatLockdown", "UnitAffectingCombat", "IsInInstance",
    "EventRegistry.RegisterCallback", "SettingsPanel.IsVisible", "SettingsPanel.HookScript",
    "GameMenuFrame.IsVisible", "GameMenuFrame.HookScript",
}
files["HoldThePull/Channels.lua"].read_globals = {
    "GetNumGroupMembers", "IsInGroup", "IsInInstance", "IsInRaid", "LE_PARTY_CATEGORY_INSTANCE",
    "GetHomePartyInfo", "GetUnitName", "NameUtil.FormatUnitNameForDisplay", "NameUtil.GetUnitFirstName", "Ambiguate",
    "UnitGUID", "C_PartyInfo.IsGUIDInGroup",
    "RegionalUniqueNamesEnabled", "C_PlayerInfo.ShouldDisplaySurname",
    "Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR",
    "UNKNOWNOBJECT",
}
files["HoldThePull/Banner.lua"].read_globals = {
    "ChatTypeInfo.RAID_WARNING", "RaidWarningUtil.AddMessage", "PlaySound", "SOUNDKIT",
}
files["HoldThePull/Auras.lua"].read_globals = {
    "C_Secrets.ShouldAurasBeSecret", "C_Secrets.ShouldSpellAuraBeSecret", "C_Secrets.ShouldUnitAuraIndexBeSecret",
    "C_Secrets.ShouldUnitAuraInstanceBeSecret", "C_UnitAuras.GetAuraDataByAuraInstanceID",
    "C_UnitAuras.GetAuraDataByIndex",
    "C_UnitAuras.GetAuraDuration",
}
files["HoldThePull/SpellBook.lua"].read_globals = {
    "C_SpellBook", "C_Spell.GetSpellPowerCost", "C_Spell.IsSpellUsable",
    "UnitPowerMax", "C_Timer.After",
    "Enum.PowerType.Mana", "Enum.SpellBookSpellBank.Player", "Enum.SpellBookItemType.Spell",
}
files["HoldThePull/Power.lua"].read_globals = {
    "C_Spell.IsSpellUsable", "UnitClass",
}
files["HoldThePull/Comms.lua"].globals = {
    "HoldThePullDB.peerHolds", "HoldThePullDB.blockedMana", "HoldThePullDB.manaSent",
}
files["HoldThePull/Comms.lua"].read_globals = {
    "HoldThePullDB", "GetTime", "GetServerTime", "C_ChatInfo.InChatMessagingLockdown", "Enum",
    "C_RestrictedActions.GetAddOnRestrictionState", "UnitIsDeadOrGhost",
    "C_ChatInfo.RegisterAddonMessagePrefix", "C_ChatInfo.SendAddonMessage", "C_ChatInfo.SendChatMessage",
    "C_ChatInfo.AreOutgoingAddonChatMessagesRestricted", "LE_PARTY_CATEGORY_INSTANCE",
}
files["HoldThePull/ThankBuffers.lua"].globals = { "HoldThePullDB.thankBufferCooldowns", "HoldThePullDB.thankBufferServerCooldowns" }
files["HoldThePull/ThankBuffers.lua"].read_globals = {
    "HoldThePullDB", "GetTime", "GetServerTime", "UnitName", "UnitIsUnit",
    "UnitIsPlayer", "UnitIsOwnerOrControllerOfUnit", "C_ChatInfo.PerformEmote", "C_UnitAuras.GetAuraDataByAuraInstanceID",
    "C_UnitAuras.GetAuraCasterGUID", "C_PlayerInfo.GUIDIsPlayer", "UnitGUID", "GetPlayerInfoByGUID", "UnitNameFromGUID",
    "UnitCastingInfo", "UnitChannelInfo", "UnitIsDead", "UnitIsGhost", "IsInRaid", "GetNumGroupMembers",
    "C_Secrets.ShouldAurasBeSecret", "C_Secrets.ShouldUnitAuraInstanceBeSecret", "C_Secrets.ShouldUnitAuraIndexBeSecret",
    "C_UnitAuras.GetAuraDataByIndex",
}
files["HoldThePull/Runtime.lua"].globals = { "HoldThePullDB.resumeBreak", "HoldThePullDB.midBreak",
    "HoldThePullDB.midDrink", "HoldThePullDB.midDrinkChannels", "HoldThePullDB.midDrinkWarning",
    "HoldThePullDB.midDrinkBannerChannels",
    "HoldThePullDB.retiredAuraIDs", "HoldThePullDB.exactAuraRetirements" }
files["HoldThePull/Runtime.lua"].read_globals = {
    "LE_GAME_ERR_OUT_OF_MANA",
    "HoldThePullDB", "GetTime", "GetServerTime", "UnitAffectingCombat", "UnitIsDead", "UnitIsGhost",
    "C_Timer.After",
}
files["HoldThePull/Access.lua"].read_globals = {
    "HoldThePullDB", "Settings", "InCombatLockdown", "RaidWarningUtil.AddMessage",
}
files["HoldThePull/Minimap.lua"].read_globals = { "HoldThePullDB.minimap.hide", "HoldThePullDB.showCompartment", "LibStub" }
files["HoldThePull/Minimap.lua"].globals = { "HoldThePullDB.minimap.minimapPos" }
files["HoldThePull/PartyMarks.lua"].read_globals = {
    "CreateFrame", "UIParent", "CompactPartyFrame", "EditModeManagerFrame.ArePartyFramesForcedShown",
    "CompactRaidFrameContainer", "CompactRaidGroupTypeEnum.Raid", "RegisterStateDriver",
    "hooksecurefunc", "IsInGroup", "IsInRaid", "UnitGroupRolesAssigned", "UnitGUID", "MenuUtil.CreateContextMenu",
}
files["HoldThePull/Settings.lua"].globals = {
    "HoldThePullDB.minimap.hide", "StaticPopupDialogs.HOLDTHEPULL_PROFILE_NEW",
    "StaticPopupDialogs.HOLDTHEPULL_PROFILE_RENAME", "StaticPopupDialogs.HOLDTHEPULL_PROFILE_DELETE",
    "StaticPopupDialogs.HOLDTHEPULL_PROFILE_RESET",
}
files["HoldThePull/Settings.lua"].read_globals = {
    "HoldThePullDB", "EventRegistry.RegisterCallback", "GameTooltip", "StaticPopup_StandardNonEmptyTextHandler",
    "StaticPopup_StandardEditBoxOnEscapePressed",
    "StaticPopup_Show", "CANCEL", "Mixin", "DefaultTooltipMixin",
    "Settings", "CreateSettingsButtonInitializer", "CreateFrame", "NORMAL_FONT_COLOR", "GRAY_FONT_COLOR",
    "CreateSettingsCheckboxWithButtonInitializer", "CreateSettingsListSectionHeaderInitializer",
}
files["HoldThePull/SettingsMessage.lua"].read_globals = {
    "CreateFromMixins", "Mixin", "CreateFrame", "DefaultTooltipMixin", "SettingsControlMixin", "Settings",
    "HIGHLIGHT_FONT_COLOR", "GRAY_FONT_COLOR",
}
