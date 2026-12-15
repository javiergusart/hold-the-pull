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

- **Announce When Eating** and **Announce When Drinking** announce food and drinks the addon recognizes. Both start on. If you set the old 'Only Announce Below Mana %' slider to 0% in 1.2.2, drinking announcements stay off after the update.
- **Announce When Done** starts on. It tells your group when your food or drink runs out or you move away.
- **Announce When Interrupted** starts on. It tells your group when combat interrupts your break. Your interrupted message posts once when the fight starts. If the game blocks chat during the fight, the addon skips that message.
- **Enable Breaks** controls break messages and mana alerts. Under **Works In**, **Dungeons**, **Raids** and **Open World** start on. Break alerts stay quiet when you're solo or in a battleground.

## Out of Mana

Under **Breaks**, turn on **Announce When Out of Mana** to tell your group when a spell fails for lack of mana. This optional alert works on mana-using classes.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Choose a **Mana Check Spell** to warn only if you also lack mana for that spell. **Highest Rank** follows trained ranks. Pick a specific rank to keep checking it.
- Your spell choice is shared by all your characters. **Previous spell unavailable** means this character can't use the saved spell or rank. Learn it, pick another spell or choose **Any Spell** to get alerts.
- Once the alert goes out, it stays quiet until you drink or start a new fight. You won't send an alert while dead or a ghost. Dying cancels a waiting alert. If the game blocks chat during a fight, Hold the Pull tries again afterward with the same group. If you chose a spell, you must still lack mana for it.
- Mana alerts start off. When you turn them on, they use the locations you chose under **Breaks**. If you had mana alerts on before the update, places you muted stay muted until you change their **Breaks** setting. Changing **Enable Breaks** or **Announce When Out of Mana** clears all old mana exclusions.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](docs/images/hold-the-pull-chat.png)

We removed Raid Warning because the game doesn't tell the addon whether the warning reached your raid. Sending a banner as well could show the same break twice.

- Messages go to your regular group, or to instance chat if that's your only group. Party or raid chat you muted stays muted until you change **Enable Breaks**, change a **Breaks** location or reset.
- **Enable Banners** has its own **Works In** settings. You can keep banners on even with **Enable Breaks** off. **Announce When Drinking** and **Announce When Eating** choose which of your breaks can start a banner.
- **Send My Banner to Group** and **Show Others' Banners** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular group.
- **Show My Own Banner** starts on. In any group, you can see your own banner even when you send no banner or chat message.
- **Show My Own Banner** and **Show Others' Banners** each have a **Play Sound** switch. Both start on and inherit your old sound choice on upgrade. Turn on the matching display switch to change its sound. Banners at the end of a break are silent.
- Click **Preview Banner** to see a sample only on your screen. It uses your own banner sound setting and sends nothing to the group.

## Make the chat lines yours

Under **Breaks**, turn on an announcement to edit its chat line. Eating and drinking share the same line. Either switch lets you edit it.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter to save. Edits made during a fight take effect after combat. Outside combat, **Reset** restores just that line.

When you update, chat lines that match an old default switch to the new wording.

## Tank & Healer Markers

Under **Extras**, **Enable Tank & Healer Markers** starts off. If you use raid frames for your party, turn it on to see an icon beside the health bar of every assigned tank and healer. Tanks get a square and healers get a triangle. You can change both icons in Settings.

You click to mark a player because the game won't let addons do it automatically. The game locks the icons during combat, so they update after the fight.

- Left-click an icon to ask the game to mark that player, even during a fight. If the game allows it, the new mark replaces a different one. Outside combat, the icon disappears after you click unless **Always Show Markers on Frames** is on.
- Outside combat, right-click an icon and choose **Hide this icon** or **Hide all icons**. Icons you hide this way stay hidden until you leave the group completely, even if someone else leaves or changes roles.
- Type `/htp marks` to hide all party icons. If none are showing, the command brings them all back. In combat, you'll see a reminder to try again after the fight. You can also click **Show** beside **Bring Back Hidden Markers on Frames** in Settings outside combat.
- In a raid group, icons for assigned tanks and healers are for display only. Clicking them does nothing. **Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Shortcuts and extras

![Settings preview with all features turned on. Mana alerts, thanks and markers start off.](docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner. During combat, requests to open Settings, preview a banner or use `/htp toggle` wait until the fight ends.
- `/htp toggle` pauses or resumes alerts, banners, thanks and marks together. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle alerts, banners, thanks and marks. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. After an update, the notes appear when you're out of combat and not inside a dungeon, raid or battleground. Read them any time with `/htp whatsnew`.
- **Enable Thank Buffers** starts off. It tries to `/thank` players who buff you, even solo. It skips short buffs, Battle Shout and most nearby auras. It waits five minutes before thanking the same player again. Thanks stay off in battlegrounds.
- Outside combat, click **Reset Hold the Pull to Default Settings** at the bottom of Settings. This restores all switches, chat lines and your spell choice, clears old exclusions and resumes the addon. Your minimap button stays in place.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Show What's New** | On | Shows what changed after an update. |
| General | **Show Minimap Button** | On | Shows the button on the minimap. |
| General | **Show in Addon Compartment** | On | Adds a shortcut to the numbered menu beside the minimap. |
| Breaks | **Enable Breaks** | On | Allows break messages and mana alerts in group chat. |
| Breaks / Works In | **Dungeons** | On | Allows break messages and mana alerts in dungeons. |
| Breaks / Works In | **Raids** | On | Allows break messages and mana alerts in raid instances. |
| Breaks / Works In | **Open World** | On | Allows break messages and mana alerts outside instances. |
| Breaks | **Announce When Drinking** | On | Announces when you start a drink Hold the Pull recognizes. |
| Breaks | **Announce When Eating** | On | Announces food the addon recognizes. |
| Breaks | **Break Chat Line** | `Hold the pull, eating/drinking.` | The message when you start a break. |
| Breaks | **Announce When Done** | On | Announces a normal end to your break. |
| Breaks | **Done Chat Line** | `Done eating/drinking, ready.` | The message when you finish a break. |
| Breaks | **Announce When Interrupted** | On | Tells your group once when a fight starts during your break, if the game allows chat. |
| Breaks | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | The message when combat interrupts your break. |
| Breaks | **Announce When Out of Mana** | Off | Announces a failed cast when you lack mana. |
| Breaks | **Out of Mana Chat Line** | `Out of mana, need a drink.` | The message when you lack mana. |
| Breaks | **Mana Check Spell** | Any Spell | Optionally checks a particular spell and rank too. |
| Banners | **Enable Banners** | On | Shows or sends break banners independently of chat. |
| Banners / Works In | **Dungeons** | On | Allows banners in dungeons. |
| Banners / Works In | **Raids** | On | Allows banners in raid instances. |
| Banners / Works In | **Open World** | On | Allows banners outside instances. |
| Banners | **Show My Own Banner** | On | Shows your own break banner in any group, even if you send nothing. |
| Banners | **Play Sound** | On | Plays a sound for your own banner and the preview. |
| Banners | **Send My Banner to Group** | On | Shows your banner to groupmates who use the addon. |
| Banners | **Show Others' Banners** | On | Shows banners from groupmates. |
| Banners | **Play Sound** | On | Plays a sound when a banner announces the start of someone else's break. |
| Banners | **Preview Banner** | Button | Shows a sample only to you with your own banner sound setting. |
| Thank Buffers | **Enable Thank Buffers** | Off | Tries to thank players who buff you with `/thank`. |
| Thank Buffers / Works In | **Dungeons** | On | Allows thanks in dungeons. |
| Thank Buffers / Works In | **Raids** | On | Allows thanks in raid instances. |
| Thank Buffers / Works In | **Open World** | On | Allows thanks outside instances. |
| Tank & Healer Markers | **Enable Tank & Healer Markers** | Off | Shows tank and healer icons on group frames. Only party icons are clickable. |
| Tank & Healer Markers / Works In | **Dungeons** | On | Allows tank and healer icons in dungeons. |
| Tank & Healer Markers / Works In | **Raids** | On | Allows tank and healer icons in raid instances. |
| Tank & Healer Markers / Works In | **Open World** | On | Allows tank and healer icons outside instances. |
| Tank & Healer Markers | **Tank Marker** | Square | Chooses the tank icon. |
| Tank & Healer Markers | **Healer Marker** | Triangle | Chooses the healer icon. |
| Tank & Healer Markers | **Always Show Markers on Frames** | Off | Keeps party icons visible after you left-click them outside combat. |
| Tank & Healer Markers | **Bring Back Hidden Markers on Frames** | Button | Click **Show** outside combat to restore hidden party icons. |
| Reset | **Reset Hold the Pull to Default Settings** | Button | Restores the defaults outside combat, including chat lines and spell choice. |

</details>

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Dungeons, raids and the world.** The game identifies your location. Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own **Works In** settings. All stay off in battlegrounds.
- **Food and drink.** The addon can see your buffs between fights. Combat can hide them, so a missing buff doesn't prove your break ended.
- **Combat.** The game reports when a fight starts. If you've announced a break and the game allows chat, your interrupted message posts once. You can still send a mana alert in the same fight.
- **Dungeon bosses.** In tests, the game allowed party chat against ordinary enemies and blocked it during seven boss fights. When the game blocks chat, the addon skips your interrupted message and waits until after the fight to send a mana alert.
- **Mana.** The game reports the "Not enough mana" error. Forever hides your current mana from Hold the Pull, so this version doesn't announce a mana percentage or estimate how long your drink will take. Health is hidden too, so filling either bar won't tell your group you've finished your break.
- **After combat.** When chat reopens, **Any Spell** retries once if you're alive, still in the same group and still eligible for alerts. For a chosen spell, the game must still report too little mana.
- **Group chat.** Group members can read chat without the addon, but the addon can't confirm delivery or predict when the game will block chat in raids or the world. To see another player's banner, you both need Hold the Pull.
- **Tank & Healer Markers.** The addon sees assigned roles but can't read existing marks. You can left-click a party icon mid-fight. The addon waits until combat ends to show, hide or update icons. Raid icons are for display only.
- **Thank Buffers** can identify the caster outside combat, even when you're solo. During combat, Hold the Pull waits until the fight ends, then checks buffs you still have. It skips anyone it can't identify.

### For addon makers

#### CONFIRMED in WoW Forever

The links point to [Forever UI 1.60.1.71309](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/version.txt#L1), game data from build 71346, and the named addons' code or field notes. Forever addons declare [interface 16001](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/HoldThePull_Camelot.toc#L1-L5) in their `.toc` files. The UI loads [Camelot files](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings_Shared.toc#L35-L38) where specified.

##### Combat, buffs and thanks

- **Combat boundaries.** [`PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L3885-L3895) signal entry and exit without arguments or secret data. Hold the Pull [remembers an announced break](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/Runtime.lua#L797-L808) and sends your interrupted message once when the fight starts if the game allows chat. It never waits for a removal event or retries the line after combat.
- **Buff visibility.** [Aura queries](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L190-L211) normally work outside combat. [Combat restrictions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L80-L88) hide even your own buffs and debuffs against ordinary enemies. Encounter, challenge and PvP match restrictions also count. A spell flagged always secret or never secret overrides the rule for individual lookups. [`UNIT_AURA`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L645-L655) can fire with hidden data. [`GetPlayerAuraBySpellID`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L397-L401) [returns nothing for a hidden buff](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L28-L31), so an empty result cannot prove it ended.
- **Runtime checks.** [`C_Secrets`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicateAPIDocumentation.lua#L119-L153) provides `ShouldAurasBeSecret()` and `ShouldCooldownsBeSecret()` for general restrictions. Use `ShouldSpellAuraBeSecret(spellID)` to check a single spell, including one flagged never secret. [`C_Spell.GetSpellCooldown`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L309-L313) also has [combat restrictions and spell exceptions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L90-L93). [`C_Timer.After` and `NewTicker`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua#L11-L37) can schedule another check. Neither timer has a secrecy flag.
- **Buff casters.** Outside combat, addons can read a buff's `sourceUnit` when present. Combat hides it along with the buff. Thanks for the Buff [reads the source](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Features/Buff-Tracking.lua#L256-L268) and [skips restricted scans](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Features/Buff-Tracking.lua#L404-L415). Hold the Pull [tries the caster ID](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/ThankBuffers.lua#L348-L369) when the source is missing. [`GetAuraCasterGUID`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L171-L187) needs a valid, readable buff and can return nothing. [After combat](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/ThankBuffers.lua#L468-L488), the addon checks remaining buffs and needs a player name before using `/thank`.
- **Battle Shout.** Thank Buffers skips the seven player ranks in [Fury skill line 256](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71346&product=wowf), rows 6087–6092 and 13219. The spell IDs are `6673`, `5242`, `6192`, `11549`, `11550`, `11551` and `25289`.

##### Mana, health and spell choice

- **Resource values.** [Current mana (`UnitPower`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2732-L2735) is [secret](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L145-L153) even [between fights](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L2251-L2256). Your [maximum mana (`UnitPowerMax`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2801-L2804) and [power type (`UnitPowerType`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2859-L2874) are readable. [Current health (`UnitHealth`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1526-L1541) is always secret. [Maximum health (`UnitHealthMax`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L125-L128) is readable for player-controlled units. [OverpowerAlert's live test](https://github.com/theliahh/OverpowerAlert/blob/d1a21b5ac90bc5bcc3c42acd755aac3a2f566b07/docs/forever-client-research.md#L42) also found the player's health and rage hidden.
- **Display and decisions.** An addon can pass a secret value directly to a [bar](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L2592-L2596) or [text field](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1439-L1445). The addon cannot compare the value or do arithmetic with it. Full Mana Forever gives [`UnitPowerPercent`](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L3-L8) a [step curve](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L665-L681) and applies the hidden result directly to a frame's opacity. [`CurveConstants.ScaleTo100`](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1407-L1416) scales the display. Neither method lets an addon send chat when mana drops below 30%.
- **Mana errors.** [`UI_ERROR_MESSAGE(errorType, message)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua#L226-L236) is readable [during combat](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1105-L1132). Compare `errorType` with [`LE_GAME_ERR_OUT_OF_MANA`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua#L52-L60). `ERR_OUT_OF_MANA` is the text "Not enough mana". The event carries no spell ID. **Any Spell** needs just this error. For a chosen spell, [Hold the Pull checks its rank ID](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/Power.lua#L13-L23) and requires [`C_Spell.IsSpellUsable(spellID)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L980-L995) to report `isUsable = false` and `insufficientPower = true`.
- **Failed casts.** [`UNIT_SPELLCAST_FAILED` and `UNIT_SPELLCAST_FAILED_QUIET`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4714-L4739) include a spell ID but no reason. [Cast details](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L115-L117) are normally readable for the player and pet. Individual spells can override that rule.
- **Class and rank.** [`UnitClass`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L911-L930) is readable for the player and group members. Of [nine classes](https://wago.tools/db2/ChrClasses/csv?build=1.60.1.71346&product=wowf), seven use [mana as their default resource](https://wago.tools/db2/PowerType/csv?build=1.60.1.71346&product=wowf). [Hold the Pull enables the option](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/Power.lua#L4-L11) for Paladin, Hunter, Priest, Shaman, Mage, Warlock and Druid. The option is disabled for Warriors and Rogues. The [spell level records](https://wago.tools/db2/SpellLevels/csv?build=1.60.1.71346&product=wowf) list Lesser Heal (2050), Healing Touch (5185), Healing Wave (331) and Holy Light (635) at level 1, and Flash Heal (2061) at 20. The [picker reads the player's spellbook](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/SpellBook.lua#L25-L51).

##### Group chat and banners

- **Field results.** Full Mana Forever [requests a party or raid message without a key press](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1090-L1102). Its [dungeon tests](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/CURSEFORGE.md#L119-L123) in a group of five found that the game allowed party chat against ordinary enemies and blocked it during seven boss fights. Hold the Pull skips your interrupted message if the game blocks chat. It [rechecks a pending mana alert](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/Comms.lua#L93-L121) after combat.
- **Before sending.** Check that [`C_ChatInfo.InChatMessagingLockdown()`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L293-L301) is false and [`C_RestrictedActions.GetAddOnRestrictionState`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L29-L43) for [Chat (5)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsConstantsDocumentation.lua#L13-L31) is inactive (0). Activating (1) and active (2) both stop sends. Combat (0) tracks the player taking part in a fight. Encounter (1) tracks participation in an instance encounter. Each is separate from Chat. [`ADDON_RESTRICTION_STATE_CHANGED(type, state)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L97-L107) fires before enforcement starts and after it ends.
- **Text.** [`C_ChatInfo.SendChatMessage`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L564-L577) carries the `HasRestrictions` and `RestrictedForMacroChatMessages` flags. It returns no result and has no dedicated success or failure event. A blocked send can be silent. Incoming chat events such as [`CHAT_MSG_RAID_WARNING`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L2341-L2349) can hide their payload during lockdown. Hold the Pull uses regular group chat.
- **Banners.** [`SendAddonMessage` and `SendAddonMessageLogged`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L516-L552) reject secret arguments and report [`Enum.SendAddonMessageResult`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua#L147-L166). The logged result can be absent. Success is 0, addon throttling 3, channel throttling 8 and lockdown 11. Hold the Pull [checks the outgoing addon restriction and the result](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/Comms.lua#L123-L136). A successful send doesn't confirm another player saw the banner.

##### Roles, groups and icons

- **Assigned roles.** [`UnitGroupRolesAssigned(unit)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1317-L1332) returns a role string. [`UnitGroupRolesAssignedEnum`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1334-L1348) returns a number. [Identity restrictions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L130-L133) leave group members' roles readable in combat. Hold the Pull [uses one configured icon per role](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/PartyMarks.lua#L3-L18) on each visible frame. Two healers can each have a triangle button. The buttons show assignments even if no mark lands. Raid icons are pictures only.
- **Role selection.** The [raid player menu](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopup/Camelot/UnitPopupMenus.lua#L70-L80) includes a role picker. [`CanShowSetRoleButton`, `InitiateRolePoll` and `UnitGetAvailableRoles`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L20-L55) check whether to show the picker, start a poll and list available roles. [`UnitSetRole` and `UnitSetRoleEnum`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L57-L89) have restrictions.
- **Role changes.** [`ROLE_POLL_BEGIN` and `ROLE_CHANGED_INFORM`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L95-L116) report a poll and a role change respectively. The change event is synchronous. Its fields `changedName`, `fromName`, `oldRole` and `newRole` have no secrecy flag. [`PLAYER_ROLES_ASSIGNED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L827-L831) and [`GROUP_ROSTER_UPDATE`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L678-L682) are unique events without a payload. Hold the Pull [refreshes on those two events and after combat](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/HoldThePull.lua#L25-L33).
- **Leaving a group.** [`GROUP_FORMED`, `GROUP_JOINED` and `GROUP_LEFT`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L639-L677) include the category and group ID. On `GROUP_LEFT` or `GROUP_ROSTER_UPDATE`, [Hold the Pull clears manual hides](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/PartyMarks.lua#L160-L163) only when `not IsInGroup()`. Blizzard's [PartyUtil](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXMLUtil/PartyUtil.lua#L87-L90) uses that same test. A member leaving or changing roles keeps your choices intact.
- **Left-click.** A left-click on an already visible [secure button](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.xml#L3-L10) can run in combat. The [button suffixes](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L101-L137) are 1 for left and 2 for right. The suffix applies to `type`, `marker` and `action`, so `action1` and `action2` can differ. The game [checks the unit exists](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L719-L727). Hold the Pull [sets up the left button](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/PartyMarks.lua#L101-L118) before combat. [`SecureUnitButton_OnLoad`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L828-L838) defaults right-click to a menu. Hold the Pull uses its own `PostClick` handler on a `SecureActionButtonTemplate`.
- **Mark actions.** The [`raidtarget` handler](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L582-L603) runs without checking combat or leadership. `set` replaces a different mark and keeps a matching one. `set-unmarked` checks for an empty slot inside secure code. `clear` removes one mark and `clear-all` removes all. `toggle` clears a matching mark or sets the chosen one. The Lua code for `set` only addresses the chosen unit.
- **Changing buttons.** During [`InCombatLockdown()`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L45-L53), treat protected buttons as fixed. Forever flags [Show](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1539-L1541), [Hide](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L687-L689), [SetShown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1484-L1486), [SetPoint](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L135-L137) and [ClearAllPoints](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L22-L24) as protected. Hold the Pull waits until combat ends to show, hide or move buttons and set the unit and marker. In combat, right-click does nothing and `/htp marks` asks you to try again.
- **Protected calls.** [`C_RestrictedActions.CheckAllowProtectedFunctions`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L11-L27) checks permission to call protected functions on a frame. The [secure environment](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/Blizzard_RestrictedAddOnEnvironment.toc#L3-L12) also provides [`RegisterStateDriver` and `RegisterAttributeDriver`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua#L8-L28) for rules set up before combat. [Secure handlers](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureHandlerTemplates.xml#L13-L35) can [show and hide frames](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua#L394-L408) and [change anchors](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua#L442-L497) through [restricted frame handles](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua#L79-L88).
- **Combat example.** [EasyMarks Forever 0.1.11](https://edge.forgecdn.net/files/9368/759/EasyMarksForever-0.1.11.zip) uses secure `set` and `clear` buttons for the current target. It closes the wheel with a secure click handler and hides the cursor wheel on combat entry. See `EasyMarksForever.lua` lines 330–362, 425–432 and 617–618.
- **The game's right-click menu.** The [self, party and raid menus](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopup/Camelot/UnitPopupMenus.lua#L2-L72) include the [raid target option](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedMenus.lua#L43-L46). The [default visibility check](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua#L115-L117) returns true. Its [click path](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua#L2558-L2591) has no combat, encounter or leader check. [Choosing the current mark again clears it](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L697-L703). Right-clicking a Hold the Pull icon opens the hide menu instead.
- **Permissions and results.** Forever loads the [raid frame manager](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Blizzard_CompactRaidFrames.toc#L6-L7) for its UI family. The [raid frame panel](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua#L698-L704) shows marker controls in parties and limits them to [leaders and assistants](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua#L601-L604) in raids. [`UnitIsGroupLeader` and `UnitIsGroupAssistant`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2023-L2054) are readable for the player. [`SetRaidTarget`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L114-L124) has restrictions and no success result or dedicated refusal event. `AllowedWhenUntainted` describes secret arguments. A refusal can be silent. Button visibility alone cannot establish who can mark.
- **Detecting changes.** [`RAID_TARGET_UPDATE`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L84-L88) is synchronous with no payload or restriction flag. It identifies neither the player nor the mark. [`GetRaidTargetIndex`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L55-L69) returns a secret value. Blizzard's [target frame](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L248-L249) [reads the index and hides a cleared mark](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L681-L688). Hold the Pull never uses that index to decide which icon to show.
- **Available marks.** The [gamepad controls](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadTargeting/Blizzard_GamepadTargeting.toc#L5-L7) call [`GetNextAvailableRaidTargetMarkerIndex`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L36-L53). When all marks are in use, [the cycling logic](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadTargeting/TargetLogic.lua#L33-L45) can select the first mark to move it. The [action bar](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadActionBars/TargetActionBars/Shared.lua#L27-L39) uses the same rule.

##### Locations and settings

- **Location.** [`IsInInstance`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L170-L178) and [`GetInstanceInfo`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103-L120) expose the instance type without a secrecy flag. The latter also gives the difficulty ID. Blizzard compares [`party` and `raid`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/BossBannerToast.lua#L195-L196) and [`pvp` and `arena`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXMLUtil/PartyUtil.lua#L100-L103). [Hold the Pull maps](https://github.com/javiergusart/hold-the-pull/blob/b6b35242f351b1bc9610780137d33d563c666ba7/HoldThePull/Channels.lua#L3-L24) `party` to Dungeons, `raid` to Raids and `none` to Open World. Other types have no **Works In** switch.
- **Game data.** [Map records](https://wago.tools/db2/Map/csv?build=1.60.1.71346&product=wowf) include Alterac Valley, Warsong Gulch and Arathi Basin. [Difficulty records](https://wago.tools/db2/Difficulty/csv?build=1.60.1.71346&product=wowf) include dungeon IDs 1, 184, 198, 201 and 213 and raid IDs 9 (40 players), 148 and 185 (20), 197 and 243 (10). This build lists no scenario, delve, timewalking, heroic or mythic difficulty. The [Group Finder manifest](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GroupFinder/Blizzard_GroupFinder.toc#L6-L10) excludes the scenario finder from Forever.
- **Settings layout.** The [vertical list](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingsList.lua#L52-L86) scrolls one row per element. It supports [headers and parent conditions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L131-L177) and [subcategories](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L154-L168). `SetParentInitializer` with a condition greys out dependent rows. The [indent is 15 pixels](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1). [Further nesting](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L223-L245) adds no extra space.
- **Controls.** A checkbox can share a row with a [button](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1310-L1321), [slider](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1503-L1520), [dropdown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1694-L1708) or [color picker](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1853-L1863). [Multi-select dropdowns](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L536-L550) store a bitmask. Several checkboxes on one row need a [custom template](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.xml#L107-L169). [Collapsible sections](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1865-L1907) need their own sizing and expansion logic. Thanks for the Buff [registers its options](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Options/Options-Kit.lua#L1293-L1308) through AceConfigDialog, which supports [canvas pages](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Includes/Libraries/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua#L2042-L2057).
- **Game wording.** [English strings](https://wago.tools/db2/GlobalStrings/csv?build=1.60.1.71346&product=wowf) include Party Chat (`PARTY_MESSAGE`, 9975), Interrupted (10075), Raid (13154) and World (24690). "Raid Chat" and "Open World" do not appear as standalone labels. Row 10856 names the mana error text. Use the named error constant for `errorType`, never the string ID.
- **Role and marker wording.** The same string table includes `SET_ROLE` (21100) and `ROLE_CHANGED_INFORM` (21098). `ERR_INVALID_RAID_TARGET` (16177) concerns enemy players. `ERR_NOT_LEADER` (10867) is generic. `ALL_ASSIST_DESCRIPTION` (22412) describes giving everyone assistant permissions. None states a leader requirement for marking.

#### UNCONFIRMED in WoW Forever

These checks need a live client. For chat and marks, have a second player record what they receive or see.

| Open question | How to check |
| --- | --- |
| Can a boss fight block a mark? | Have the same player mark the same teammate before a pull, against ordinary enemies and during a boss fight. Compare the party button with the game's unit menu to check whether the menu has different permissions. |
| Who can mark in a raid or party? | [Forever Target Assist](https://www.curseforge.com/wow/addons/forever-target-assist) and [Simple Raid Target Icons Forever](https://www.curseforge.com/wow/addons/simple-raid-target-icons-forever) describe raid leader or assistant rights. Test both roles and an ordinary member through the game's menu. Repeat with everyone promoted, then as a party leader and member. Check `issecretvalue(IsEveryoneAssistant())` separately. |
| Can one player have two marks, or two players share one mark? | Put a square and then a triangle on one player. Put the triangle on a second player and check both. Repeat with two healers using the same role button. Compare their marks above the characters with their icons on the group frames. |
| Does an unmarked unit return an ordinary `nil`? | Before marking, after marking and after clearing, check `issecretvalue` on the index first. Only test for `nil` on a readable result. Record when `RAID_TARGET_UPDATE` arrives. |
| Can `IsInGroup()` ever be secret? | Check `issecretvalue(IsInGroup())` on group entry, roster updates and exit, inside and outside combat. Include leaving an instance group while still in a regular party. |
| Which events fire on each role change? | Log `ROLE_CHANGED_INFORM`, `PLAYER_ROLES_ASSIGNED` and `GROUP_ROSTER_UPDATE` during manual changes and after `ROLE_POLL_BEGIN`. Compare the assigned role before and after combat. |
| Which frame changes does the client block? | On a test button, compare ordinary show, hide and move calls before and during combat. Record [`ADDON_ACTION_BLOCKED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L75-L84). Separately test opening an unprotected menu from a secure button's click hook. |
| Which spells stay readable, and who gets thanked? | Check each food, drink or buff with `ShouldSpellAuraBeSecret` before and during a fight. Afterward compare the surviving buff, caster name and `/thank` on both screens. Repeat after the caster moves out of sight. |
| What fires on a rejected mana cast? | Record the named mana constant and error type alongside both failed-cast events. Repeat seated, in another form and in combat. Check the watched rank's usability. The numeric error code and coverage of both failure events remain open. |
| What triggers chat lockdown outside the tested pulls? | Log Chat and Encounter states separately. Compare lockdown and delivery in [raids and raid boss fights](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/CURSEFORGE.md#L105), in the world, on world bosses if available, and in battlegrounds. Use a separate test addon where Hold the Pull is inactive. |
| Can an addon send `RAID_WARNING` automatically? | Compare a typed warning, a button click and an automatic send under each raid role. Check the other player's screen and incoming event. |
| What location values occur in play? | Record both instance queries and the difficulty ID in each available area. Check whether an arena queue is offered and can be entered. An `arena` comparison alone doesn't establish availability. |

## What's new

Version 1.3.0 · **New**

- Turn on Announce When Out of Mana under Breaks to tell your group when a spell fails for lack of mana.
- Any Spell listens for the game's 'Not enough mana' message. Pick a spell and rank to warn only when you also lack mana for that spell.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- Mana alerts start off and use the locations you choose under Breaks.
- In any group, you can see your own banner even when you send no banner or chat message.
- Play Sound With Banner is now two Play Sound switches, one for your banner and one for others' banners. Both keep your old setting.

**Improved**

- Break messages now post right away without the one-second wait.
- Your group gets one mana alert until you drink or start a new fight.
- If the game blocks chat during a fight, the alert waits for your group chat to reopen after combat. Dying cancels it. If you picked a spell, you must still lack mana for it.
- Raid Warning When Lead or Assist is gone. Use Enable Breaks for chat and Send My Banner to Group for banners.
- Banner Countdown is gone. Break banners now show who is eating or drinking without a timer.
- Include Time to Full is gone. Your break message no longer estimates how long you'll need.
- Only Announce Below Mana % is gone. Announce When Drinking now covers every drink the addon recognizes.
- Only When Low on a Key Heal is gone. Drink announcements no longer check whether you can cast a spell.
- Mana Check Spell replaces Key Heal for mana alerts. Your saved spell carries over. None Selected becomes Any Spell.
- Settings now fit on one scrolling page under General and Extras.
- Use /htp toggle or right-click the minimap button to pause or resume alerts, banners, thanks and marks.
- Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own Works In settings.
- Enable Breaks and Enable Banners work independently. Both start on in Dungeons, Raids and Open World.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group where you allow them.
- Old chat mutes carry over. If you had mana alerts on, your muted locations carry over too. Change them under Breaks or reset.
- Group Chat Line is now Break Chat Line.
- Send Banner to Group is now Send My Banner to Group.
- Show Banners From Others is now Show Others' Banners.
- Turn on an announcement to edit its chat line. Eating and drinking share the same line.
- Reset Hold the Pull to Default Settings is at the bottom of the page. It also resets chat lines and spell choice.
- The README and CurseForge page explain what Hold the Pull can do in WoW Forever.

**Fixed**

- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Your done message posts when your food or drink ends. It no longer waits for full mana, which Forever hides from addons.
- If a fight starts during an announced break, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Drinking announcements stay off if you set Only Announce Below Mana % to 0% in 1.2.2.
- Preview Banner shows a sample only to you. It uses your own sound setting even when Show My Own Banner is off.

**Extras**

- Thank Buffers is now Enable Thank Buffers. It has its own section and location settings.
- Thank Buffers skips Battle Shout.
- Under Extras, turn on Enable Tank & Healer Markers to see role icons if you use raid frames for your party. It starts off.
- Left-click a party icon to mark that player, even in combat. If the game allows it, the new mark replaces any previous one.
- Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.
- Outside combat, right-click to hide one icon or all of them until you leave the group.
- Type /htp marks outside combat to hide all party icons or bring them back. You can also click Show beside Bring Back Hidden Markers on Frames in Settings.
- Party icons update after the fight if roles or group members change during combat.
- In a raid, icons for assigned tanks and healers are for display only.
- The minimap and addon compartment tooltips now explain what a right-click turns on or off.

See the [changelog](CHANGELOG.md) for all changes.

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Publishing a release](docs/curseforge.md)
