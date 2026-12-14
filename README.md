![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.3.0

Hold the Pull tells your WoW Forever group when you stop to eat or drink and when your break ends. Your group can read the chat alerts without the addon. Players with the addon can also see your banner.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**. [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## Break alerts

- **Announce When Eating** and **Announce When Drinking** announce food and drinks the addon recognizes. Both start on. If you set the old mana cutoff to 0%, drinking stays off after the update.
- **Announce When Done** starts on. It tells your group when your food or drink runs out or you move away.
- **Announce When Interrupted** starts on. It tells your group when combat interrupts your break. The message goes out once as you enter combat. If chat is locked, the addon skips it.
- **Use In (Breaks and Banners)** controls break messages and the banners you send and receive. **Dungeons**, **Raids** and **World** start on. Break alerts stay quiet when you're solo or in a battleground.

## Out of Mana

Turn on **Enable** under **Out of Mana** to tell your group when a spell fails for lack of mana. This optional alert works on mana-using classes, independently of break announcements.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Choose a **Mana Check Spell** to warn only if you also lack mana for that spell. **Highest Rank** follows trained ranks. Pick a specific rank to keep checking it.
- Once the alert goes out, it stays quiet until you drink or start a new fight. If combat blocks chat, **Any Spell** sends once after the fight. For a chosen spell, you must still lack mana for it.
- **Use In (Out of Mana)** starts with **Dungeons** and **World** on and **Raids** off. On upgrade, existing mana alerts keep your previous locations.

## Chat and banners

![A banner asks the group to wait. Party chat shows when a break starts, ends or gets interrupted.](docs/images/hold-the-pull-chat.png)

- **Party Chat** and **Raid** control all four chat lines. Both start on. Messages go to your regular group, or to instance chat if that's your only group.
- **Send Banner to Group** and **Show Others' Banners** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular group.
- **Show My Own Banner** starts on. In a regular party, you see your own break banner when **Send Banner to Group** is on. Turn off **Show My Own Banner** to hide it and mute its sound just for you.
- **Play Sound for My Banner** and **Play Sound for Others' Banners** let you mute either sound separately. Both start on and inherit your old sound choice on upgrade.
- Click **Test** next to **Preview Banner** to see your banner.

## Make the chat lines yours

You can edit all four lines whenever at least one group chat channel is on.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter to save. Outside combat, **Reset** restores that line's default.

When you update, chat lines that match an old default switch to the new wording.

## Tank & Healer Marks

This option starts off. Turn it on to see an icon for every assigned tank and healer on visible raid-style party frames. Tanks get a square and healers get a triangle. You can change both icons in Settings.

- Left-click an icon to ask the game to mark that player, even during a fight. The new mark replaces a different one. Outside combat, the icon disappears after you click unless **Keep Icons Showing** is on.
- Outside combat, right-click an icon and choose **Hide this icon** or **Hide all icons**. Icons you hide this way stay hidden until you leave the group completely, even if someone else leaves or changes roles.
- Type `/htp marks` to hide all party icons. Type it again to show them. In combat, you'll see a reminder to try again after the fight. You can also click **Bring Back Hidden Icons** in Settings outside combat.
- Turn on **Show Icons on Raid Frames** to see an icon for every assigned tank and healer in a raid. These icons are for display only. Clicking them does nothing.

## Shortcuts and extras

![Type /htp or /holdthepull to choose when to announce breaks, show banners and check mana.](docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner.
- **Enable Hold the Pull** starts on. `/htp toggle` turns new alerts on or off. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle new alerts. Reload your UI after hiding the compartment shortcut.
- **What's New** starts on. After an update, the notes appear outside combat and instances. Read them any time with `/htp whatsnew`.
- **Thank Buffers** starts off. It tries to `/thank` players who buff you, even solo. It skips short buffs, Battle Shout and most nearby auras. It waits five minutes before thanking the same player again. **Use In (Thank Buffers)** starts on for dungeons, raids and the world. Thanks stay off in battlegrounds.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable Hold the Pull** | On | Turns new alerts, incoming banners, thanks and marks on or off. |
| General | **What's New** | On | Shows what changed after an update. |
| Group Chat | **Party Chat** | On | Sends all enabled chat lines to your party. |
| Group Chat | **Raid** | On | Sends all enabled chat lines to your raid. |
| Break Announcements | **Announce When Drinking** | On | Announces drinks that restore mana. |
| Break Announcements | **Announce When Eating** | On | Announces food the addon recognizes. |
| Break Announcements | **Announce When Done** | On | Announces a normal end to your break. |
| Break Announcements | **Announce When Interrupted** | On | Announces combat entry during a break if chat is open. |
| Use In (Breaks and Banners) | **Dungeons** | On | Allows break alerts and banners in dungeons. |
| Use In (Breaks and Banners) | **Raids** | On | Allows break alerts and banners in raid instances. |
| Use In (Breaks and Banners) | **World** | On | Allows break alerts and banners outside instances. |
| Break Announcements | **Break Chat Line** | `Hold the pull, eating/drinking.` | The message when you start a break. |
| Break Announcements | **Done Chat Line** | `Done eating/drinking, ready.` | The message when you finish a break. |
| Break Announcements | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | The message when combat interrupts your break. |
| Out of Mana | **Enable** | Off | Announces a failed cast when you lack mana. |
| Out of Mana | **Mana Check Spell** | Any Spell | Optionally checks a particular spell and rank too. |
| Use In (Out of Mana) | **Dungeons** | On | Allows mana alerts in dungeons. |
| Use In (Out of Mana) | **Raids** | Off | Allows mana alerts in raid instances. |
| Use In (Out of Mana) | **World** | On | Allows mana alerts outside instances. |
| Out of Mana | **Out of Mana Chat Line** | `Out of mana, need a drink.` | The message when you lack mana. |
| Banners | **Send Banner to Group** | On | Shows your banner to groupmates who use the addon. |
| Banners | **Show My Own Banner** | On | Shows your own break banner in a regular party when sending banners. |
| Banners | **Play Sound for My Banner** | On | Plays a sound for your own banner and the preview. |
| Banners | **Show Others' Banners** | On | Shows banners from groupmates. |
| Banners | **Play Sound for Others' Banners** | On | Plays a sound for incoming break banners. |
| Banners | **Preview Banner** | Button | Shows the banner on your screen. |
| Thank Buffers | **Enable** | Off | Tries to thank players who buff you with `/thank`. |
| Use In (Thank Buffers) | **Dungeons** | On | Allows thanks in dungeons. |
| Use In (Thank Buffers) | **Raids** | On | Allows thanks in raid instances. |
| Use In (Thank Buffers) | **World** | On | Allows thanks outside instances. |
| Tank & Healer Marks | **Enable** | Off | Shows a clickable icon for every assigned tank and healer on visible raid-style party frames. |
| Tank & Healer Marks | **Tank Marker** | Square | Chooses the tank icon. |
| Tank & Healer Marks | **Healer Marker** | Triangle | Chooses the healer icon. |
| Tank & Healer Marks | **Keep Icons Showing** | Off | Keeps party icons visible after you left-click them outside combat. |
| Tank & Healer Marks | **Show Icons on Raid Frames** | Off | Shows an icon for every assigned tank and healer in a raid. Clicking it does nothing. |
| Tank & Healer Marks | **Bring Back Hidden Icons** | Button | Restores hidden party icons outside combat. |
| Access | **Show Minimap Button** | On | Shows the button on the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut to the numbered menu beside the minimap. |

</details>

## How WoW Forever works for addons

Each **Use In** list lets you choose **Dungeons**, **Raids** and **World**. Breaks and banners share a list. Out of Mana and Thank Buffers each have their own. Group messages need an enabled channel and open chat.

Forever hides your current mana from addons, even between fights. Hold the Pull uses the game's "Not enough mana" message. It can't calculate a percentage or estimate how long a drink will take.

Combat can hide your food and drink buffs. If a fight starts during an announced break, Hold the Pull sends Interrupted right away. Out of Mana can also post in that fight.

If a boss blocks chat, Hold the Pull skips Interrupted. After the fight, **Any Spell** sends a missed mana alert once. If you chose a spell, you must still lack mana for it.

Outside combat, **Thank Buffers** can see who gave you a buff and tries to thank that player by name. It checks again after a fight for buffs that are still there. If it can't identify the player, it skips the thank-you.

Anyone in the group can read the chat lines. Banners need Hold the Pull on both sides.

You can left-click a party icon to mark someone during a fight. Hold the Pull sets up those buttons before combat and waits until the fight ends to show, hide or move them. That's when role changes appear. Raid icons are for display only.

### For addon makers

#### CONFIRMED in WoW Forever

The links point to [Forever UI 1.60.1.71309](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/version.txt#L1), game data from build 71346, and the named addons' code or field notes. Hold the Pull uses [interface 16001](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/HoldThePull_Camelot.toc#L1-L5). The UI loads [Camelot files](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings_Shared.toc#L35-L38) where specified.

##### Combat, buffs and thanks

- **Combat boundaries.** [`PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L3885-L3895) signal entry and exit without arguments or secret data. Hold the Pull [remembers an announced break](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/Runtime.lua#L1016-L1021) and sends Interrupted once at combat entry if chat is open. It never waits for a removal event or retries the line after combat.
- **Buff visibility.** [Aura queries](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L190-L211) normally work outside combat. [Combat restrictions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L80-L88) hide even your own buffs and debuffs against ordinary enemies. Encounter, challenge and PvP match restrictions also count. Individual spells can override the rule. [`UNIT_AURA`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L645-L655) can fire with hidden data. [`GetPlayerAuraBySpellID`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L397-L401) [returns nothing for a hidden buff](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L28-L31), so an empty result cannot prove it ended.
- **Runtime checks.** [`C_Secrets`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicateAPIDocumentation.lua#L119-L153) exposes `ShouldAurasBeSecret()`, `ShouldSpellAuraBeSecret(spellID)` and `ShouldCooldownsBeSecret()`. [Spell cooldowns](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L309-L313) also have [combat restrictions and spell exceptions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L90-L93). [`C_Timer.After` and `NewTicker`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua#L11-L37) can schedule another check.
- **Buff casters.** Outside combat, addons can read a buff's `sourceUnit` when present. Combat hides it along with the buff. Thanks for the Buff [reads the source](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Features/Buff-Tracking.lua#L256-L268) and [skips restricted scans](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Features/Buff-Tracking.lua#L404-L415). Hold the Pull [tries the caster ID](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/ThankBuffers.lua#L348-L369) when the source is missing. [`GetAuraCasterGUID`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L171-L187) needs a valid, readable buff and can return nothing. [After combat](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/ThankBuffers.lua#L469-L488), the addon checks remaining buffs and needs a player name before using `/thank`.
- **Battle Shout.** Thank Buffers skips the seven player ranks in [Fury skill line 256](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71346&product=wowf), rows 6087–6092 and 13219. The spell IDs are `6673`, `5242`, `6192`, `11549`, `11550`, `11551` and `25289`.

##### Mana, health and spell choice

- **Display and decisions.** [Current mana](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2732-L2735) is [secret](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L145-L153) even [between fights](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L2251-L2256). Your maximum mana (`UnitPowerMax`) and [power type](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2859-L2874) are readable. [Current health (`UnitHealth`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1526-L1541) is always secret. [Maximum health (`UnitHealthMax`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L125-L128) is readable for player-controlled units. An addon can pass secret values to [display widgets](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1439-L1445). It cannot compare them or do arithmetic with them. Full Mana Forever uses a [step curve](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L665-L681) to change visibility without learning the percentage.
- **Mana errors.** [`UI_ERROR_MESSAGE(errorType, message)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua#L226-L236) is readable [during combat](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1105-L1132). Compare `errorType` with [`LE_GAME_ERR_OUT_OF_MANA`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua#L52-L60). `ERR_OUT_OF_MANA` is the text "Not enough mana". The event carries no spell ID. **Any Spell** needs just this error. For a chosen spell, [Hold the Pull checks its rank ID](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/Power.lua#L34-L44) and requires [`C_Spell.IsSpellUsable(spellID)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L980-L995) to report `isUsable = false` and `insufficientPower = true`.
- **Class and rank.** [`UnitClass`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L911-L930) is readable for the player and group members. [Hold the Pull enables the option](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/Power.lua#L25-L31) for Paladin, Hunter, Priest, Shaman, Mage, Warlock and Druid. The [spell level records](https://wago.tools/db2/SpellLevels/csv?build=1.60.1.71346&product=wowf) list Lesser Heal (2050), Healing Touch (5185), Healing Wave (331) and Holy Light (635) at level 1, and Flash Heal (2061) at 20. The [picker reads the player's spellbook](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/SpellBook.lua#L24-L51).

##### Group chat and banners

- **Field results.** Full Mana Forever [can send party and raid chat without a key press](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1090-L1102). Its [dungeon tests](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/CURSEFORGE.md#L119-L123) found party chat open against ordinary enemies and locked on seven bosses. Hold the Pull skips a blocked interruption. It [rechecks a pending mana alert](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/Comms.lua#L93-L119) after combat.
- **Before sending.** Check that [`C_ChatInfo.InChatMessagingLockdown()`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L293-L301) is false and [`C_RestrictedActions.GetAddOnRestrictionState`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L29-L43) for [Chat (5)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsConstantsDocumentation.lua#L13-L31) is inactive (0). Activating (1) and active (2) both stop sends. Combat and Encounter are separate restrictions. [`ADDON_RESTRICTION_STATE_CHANGED(type, state)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L97-L107) fires before enforcement starts and after it ends.
- **Text.** [`C_ChatInfo.SendChatMessage`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L564-L577) has general and macro chat restrictions. It returns no result and has no dedicated success or failure event. A blocked send can be silent. Incoming chat events such as [`CHAT_MSG_RAID_WARNING`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L2341-L2349) can hide their payload during lockdown. Hold the Pull uses regular group chat.
- **Banners.** [`SendAddonMessage` and `SendAddonMessageLogged`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L516-L552) reject secret arguments and report a [send result](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua#L147-L166). The logged result can be absent. Success is 0, addon throttling 3, channel throttling 8 and lockdown 11. Hold the Pull [checks the outgoing addon restriction and the result](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/Comms.lua#L121-L134). A successful send doesn't confirm another player saw the banner.

##### Roles, groups and icons

- **Assigned roles.** [`UnitGroupRolesAssigned(unit)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1317-L1332) returns a role string. [Identity restrictions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L130-L133) leave group members' roles readable in combat. Hold the Pull follows the assignment on each visible frame. Two healers can each have a triangle button. Raid icons are pictures only.
- **Role changes.** Forever supports [role selection and polls](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L20-L92). [`ROLE_POLL_BEGIN` and `ROLE_CHANGED_INFORM`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L95-L116) report a poll and a role change respectively. The latter carries the affected player, who made the change, and the old and new roles. [`PLAYER_ROLES_ASSIGNED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L827-L831) and [`GROUP_ROSTER_UPDATE`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L678-L682) carry no details. Hold the Pull [refreshes on those two events and after combat](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/HoldThePull.lua#L25-L33).
- **Leaving a group.** [`GROUP_FORMED`, `GROUP_JOINED` and `GROUP_LEFT`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L639-L677) include the category and group ID. On `GROUP_LEFT` or `GROUP_ROSTER_UPDATE`, [Hold the Pull clears manual hides](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/PartyMarks.lua#L155-L158) only when `not IsInGroup()`. Blizzard's [PartyUtil](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXMLUtil/PartyUtil.lua#L87-L90) uses that same test. A member leaving or changing roles keeps your choices intact.
- **Left-click.** A left-click on an already visible [secure button](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.xml#L3-L10) can run in combat. The [button suffixes](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L101-L137) are 1 for left and 2 for right. The game [checks the unit exists](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L719-L727). Hold the Pull [sets up the left button](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/PartyMarks.lua#L96-L111) before combat. The [`raidtarget` handler](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L582-L603) runs without checking combat or leadership. `set` replaces a different mark and keeps a matching one. `set-unmarked` fills only an empty slot. Other actions are `clear`, `clear-all` and `toggle`.
- **Changing buttons.** During [combat lockdown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L45-L53), treat protected buttons as fixed. Forever flags [Show](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1539-L1541), [Hide](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L687-L689), [SetShown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1484-L1486), [SetPoint](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L135-L137) and [ClearAllPoints](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L22-L24) as protected. Hold the Pull cannot show, hide or move these buttons during combat. It sets the unit and marker outside combat. In combat, right-click does nothing and `/htp marks` asks you to try again.
- **Protected calls.** [`CheckAllowProtectedFunctions`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L11-L27) tests whether the caller can change a given frame. The [secure environment](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/Blizzard_RestrictedAddOnEnvironment.toc#L3-L12) also provides [`RegisterStateDriver` and `RegisterAttributeDriver`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua#L8-L28) for rules set up before combat.
- **The game's right-click menu.** The [self, party and raid menus](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopup/Camelot/UnitPopupMenus.lua#L2-L72) include the [raid target option](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedMenus.lua#L43-L46). Its [click path](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua#L2558-L2591) has no combat, encounter or leader check. [Choosing the current mark again clears it](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L697-L703). Right-clicking a Hold the Pull icon opens the hide menu instead.
- **Permissions and results.** The [raid frame panel](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua#L698-L704) shows marker controls in parties and limits them to [leaders and assistants](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua#L601-L604) in raids. [`UnitIsGroupLeader` and `UnitIsGroupAssistant`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2023-L2054) are readable for the player. [`SetRaidTarget`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L114-L124) has restrictions and no success result. `AllowedWhenUntainted` describes secret arguments. It doesn't establish who can mark.
- **Detecting changes.** [`RAID_TARGET_UPDATE`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L84-L88) has no payload. It identifies neither the player nor the mark. [`GetRaidTargetIndex`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L55-L69) returns a secret value. Hold the Pull never uses it to decide which icon to show.

##### Locations and settings

- **Location.** [`IsInInstance`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L170-L178) and [`GetInstanceInfo`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103-L120) expose the instance type without a secrecy flag. The latter also gives the difficulty ID. Blizzard compares [`party` and `raid`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/BossBannerToast.lua#L195-L196) and [`pvp` and `arena`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXMLUtil/PartyUtil.lua#L100-L103). [Hold the Pull maps](https://github.com/javiergusart/hold-the-pull/blob/bef5e80d1b826519e44a9b976af85ead30d1ef15/HoldThePull/Channels.lua#L3-L18) `party` to Dungeons, `raid` to Raids and `none` to World. Other types have no **Use In** switch.
- **Game data.** [Map records](https://wago.tools/db2/Map/csv?build=1.60.1.71346&product=wowf) include Alterac Valley, Warsong Gulch and Arathi Basin. [Difficulty records](https://wago.tools/db2/Difficulty/csv?build=1.60.1.71346&product=wowf) include dungeon IDs 1, 184, 198, 201 and 213 and raid IDs 9 (40 players), 148 and 185 (20), 197 and 243 (10). This build lists no scenario, delve, timewalking, heroic or mythic difficulty. The [Group Finder manifest](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GroupFinder/Blizzard_GroupFinder.toc#L6-L10) excludes the scenario finder from Forever.
- **Settings layout.** The [vertical list](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingsList.lua#L52-L86) scrolls one row per element. It supports [headers and parent conditions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L131-L177) and [subcategories](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L154-L168). `SetParentInitializer` with a condition greys out dependent rows. The [indent is 15 pixels](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1). [Further nesting](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L223-L245) adds no extra space.
- **Controls.** A checkbox can share a row with a [button](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1310-L1321), [slider](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1503-L1520), [dropdown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1694-L1708) or [color picker](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1853-L1863). [Multi-select dropdowns](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L536-L550) store a bitmask. Several checkboxes on one row need a [custom template](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.xml#L107-L169). [Collapsible sections](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1865-L1907) need their own sizing and expansion logic.
- **Game wording.** [English strings](https://wago.tools/db2/GlobalStrings/csv?build=1.60.1.71346&product=wowf) include Party Chat (9975), Interrupted (10075), Raid (13154) and World (24690). Row 10856 names the mana error text. It is a string ID, separate from the event's error type.

#### UNCONFIRMED in WoW Forever

These checks need a live client. For chat and marks, have a second player record what they receive or see.

| Open question | How to check |
| --- | --- |
| Can a boss fight block a mark? | Have the same player mark the same teammate before a pull, against ordinary enemies and during a boss fight. Compare the party button with the game's unit menu to check whether the menu has different permissions. |
| Who can mark in a raid or party? | Repeat as raid leader, assistant and ordinary member, then enable everyone as assistant. Compare with a party leader and member. Record whether `IsEveryoneAssistant()` returns a secret value. |
| Can one player have two marks, or two players share one mark? | Put a square and then a triangle on one player. Put the triangle on a second player and check both. [Gamepad cycling](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadTargeting/TargetLogic.lua#L33-L45) looks for an [available mark](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L36-L53) and describes moving one when all are in use. That suggests a rule, but doesn't prove engine enforcement. |
| Does an unmarked unit return an ordinary `nil`? | Before marking, after marking and after clearing, check `issecretvalue` on the index first. Only test for `nil` on a readable result. Record when `RAID_TARGET_UPDATE` arrives. |
| Can `IsInGroup()` ever be secret? | Check `issecretvalue(IsInGroup())` on group entry, roster updates and exit, inside and outside combat. Include leaving an instance group while still in a regular party. |
| Which events fire on each role change? | Log `ROLE_CHANGED_INFORM`, `PLAYER_ROLES_ASSIGNED` and `GROUP_ROSTER_UPDATE` during manual changes and a role poll. Compare the assigned role before and after combat. |
| Which frame changes does the client block? | On a test button, compare ordinary show, hide and move calls before and during combat. Record [`ADDON_ACTION_BLOCKED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L75-L84). Separately test opening an unprotected menu from a secure button's click hook. |
| Which spells stay readable, and who gets thanked? | Check each food, drink or buff with `ShouldSpellAuraBeSecret` before and during a fight. Afterward compare the surviving buff, caster name and `/thank` on both screens. Repeat after the caster moves out of sight. |
| What fires on a rejected mana cast? | Record the named mana constant and error type alongside [`UNIT_SPELLCAST_FAILED` and `UNIT_SPELLCAST_FAILED_QUIET`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4714-L4740). Repeat seated, in another form and in combat. Check the watched rank's usability. The numeric error code and coverage of both failure events remain open. |
| What triggers chat lockdown outside the tested pulls? | Record Chat and Encounter states, lockdown and actual receipt on raid bosses, in the world, on world bosses if available, and in battlegrounds. Use a separate test addon where Hold the Pull is inactive. |
| Can an addon send `RAID_WARNING` automatically? | Compare a typed warning, a button click and an automatic send under each raid role. Check the other player's screen and incoming event. |
| What location values occur in play? | Record both instance queries and the difficulty ID in each available area. Check whether an arena queue is offered and can be entered. An `arena` comparison alone doesn't establish availability. |

## What's new

Version 1.3.0 · **Breaks and chat**

- If combat starts during an announced break, Interrupted goes out once. If chat is locked, the message is skipped.
- Raid groups get regular raid chat and optional banners. You can mute your own banner sound separately from other players' banners.

**Out of Mana**

- Turn on Out of Mana to tell your group when a spell fails for lack of mana. Choose Any Spell or require that you also lack mana for a specific spell and rank.
- You get one alert until you drink or start a new fight. If chat is locked, the alert waits until combat ends and checks your chosen spell again.
- Choose where mana alerts run. Dungeons and World start on for new users. Raids start off.

**Settings**

- Breaks and banners, mana alerts and Thank Buffers each have their own Use In settings. You can edit all four chat lines.
- Tank & Healer Marks starts off. Turn it on to see an icon for every assigned tank and healer on visible raid-style party frames.
- Left-click to request a mark, even in combat. It replaces a different mark. Outside combat, a left-click hides the icon unless Keep Icons Showing is on.
- Hold the Pull can't show, hide or move party icons during combat. Role changes show up after the fight.
- Outside combat, right-click and choose Hide this icon or Hide all icons. Your choice lasts until you leave the group completely, even if someone else leaves or roles change.
- Type /htp marks to hide or show all party icons. In combat, you'll see a reminder to try again after the fight. Bring Back Hidden Icons in Settings also restores them.
- Show Icons on Raid Frames adds an icon for every assigned tank and healer in a raid. Clicking a raid icon does nothing.
- Upgrading from a 0% mana cutoff keeps drink announcements off.

See the [changelog](CHANGELOG.md) for all changes.

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Publishing a release](docs/curseforge.md)
