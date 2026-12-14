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

Under **Use In**, choose **Dungeons**, **Raids** and **World** separately for breaks and banners, Out of Mana, and Thank Buffers. Group messages go out only where the game allows chat and you've enabled the channel.

Forever hides your current mana from addons, even between fights. Hold the Pull uses the game's "Not enough mana" message. It can't calculate a percentage or estimate how long a drink will take.

Combat can hide your food and drink buffs, so Hold the Pull sends Interrupted when a fight starts during an announced break. Interrupted and Out of Mana can both post in the same fight. If a boss blocks chat, the addon skips Interrupted. After the fight, **Any Spell** sends the missed mana alert once. If you chose a spell, you must still lack mana for it.

Outside combat, **Thank Buffers** can see who gave you a buff and tries to thank that player by name. It checks again after a fight for buffs that are still there. If it can't identify the player, it skips the thank-you.

Anyone in the group can read the chat lines. Banners need Hold the Pull on both sides.

You can left-click a party icon to mark someone during a fight. Hold the Pull sets up those buttons before combat and waits until the fight ends to show, hide or move them. That's when role changes appear. Raid icons are for display only.

### For addon makers

**CONFIRMED in WoW Forever**

- **Combat and buffs.** [Combat entry and exit](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L3885-L3895) fire as `PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED`. [UNIT_AURA](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L645-L655) can still fire with hidden data. [Some spells have exceptions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L80-L88). Missing buff data alone cannot prove a meal ended.
- **Mana and health.** The player’s [maximum mana](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L145-L148) is readable. [Current mana](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2732-L2735) is secret [even outside combat](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L2251-L2256). [Current health](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1526-L1541) also has secret returns. Addons cannot compare these values or do arithmetic with them.
- **Mana errors.** [UI_ERROR_MESSAGE](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua#L226-L236) gives the error type and text. Compare the type to [LE_GAME_ERR_OUT_OF_MANA](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua#L52-L60). Any Spell stops there. For a chosen rank, Hold the Pull also requires [C_Spell.IsSpellUsable(spellID)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L980-L995) to return `false, true`. The error itself doesn't identify the attempted spell.
- **Chat.** [Full Mana Forever’s field notes](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/CURSEFORGE.md#L119-L123) report open chat on ordinary enemies and locked chat on seven dungeon bosses. Check [InChatMessagingLockdown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L293-L300) and require the [Chat restriction](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsConstantsDocumentation.lua#L13-L31) to be inactive. [SendChatMessage](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L564-L577) gives no delivery receipt. [SendAddonMessage](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L516-L532) returns a [result code](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua#L147-L166) for the send.
- **Party marks.** Hold the Pull uses Forever's [secure `raidtarget` action](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L582-L603) with `action="set"`. The game calls `SetRaidTarget` if the player has no mark or a different mark. A matching mark stays in place. The addon never reads the [hidden marker index](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L55-L69).
- **Party buttons.** [SecureActionButtonTemplate](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.xml#L3-L10) inherits the [protected SecureFrameTemplate](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplatesBase.xml#L3-L4). Hold the Pull sets the unit and marker outside combat and refreshes the buttons on `PLAYER_REGEN_ENABLED`.
- **Groups and roles.** [GROUP_FORMED, GROUP_JOINED and GROUP_LEFT](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L638-L682) include the group category and ID. A `GROUP_ROSTER_UPDATE` alone doesn't mean you left the group. [PLAYER_ROLES_ASSIGNED](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L826-L831) tells the addon to check [UnitGroupRolesAssigned](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1317-L1332) again. Hold the Pull remembers which icons you hid until you leave the group completely or restore them yourself.
- **Thanks.** Thank Buffers needs a readable player name and can try the [buff caster ID](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L171-L187) when the source is missing.

**UNCONFIRMED in WoW Forever**

- Which meal buffs stay visible in each fight, and which failed casts report a mana error while seated or in another form? Compare buff visibility and error events on a live client.
- Which raid and outdoor fights lock chat, and who can mark in each group? Check on two clients with different group roles. Automatic raid warning delivery also remains unverified. Hold the Pull uses regular group chat.
- Does a thank-you reach the intended player when the caster is out of sight? Compare the emote on both players' screens.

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
