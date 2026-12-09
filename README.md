![Hold the Pull. Let healers drink.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.1.0

Hold the Pull can tell your WoW Forever party or raid when you sit down to eat or drink and when your break ends. Anyone in the group can read the chat line. Players in your regular party or raid who also use the addon can see a banner with your name.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install and try it

1. In the CurseForge app, select your WoW Forever installation and install [HoldThePull](https://www.curseforge.com/wow/addons/hold-the-pull). For a manual install, extract the packaged Forever ZIP from [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases) into your Forever client's `Interface/AddOns` folder. The file should land at `Interface/AddOns/HoldThePull/HoldThePull_Camelot.toc`.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the Hold banner on your own screen. Type `/htp` to open Settings.

### What's New

A fresh install skips the notes. After an update, automatic notes open at least five seconds after you enter the world. They wait for loading to finish, for you to be outside instances and combat, and for Settings and the game menu to close.

Use `/htp whatsnew` to open the notes in an instance, during combat, or with **Show What's New** turned off under **General**. A request during loading waits for the UI to return.

Entering combat closes the window. The addon marks the version as read across your characters after the notes stay visible for five uninterrupted seconds outside combat. Clicking either Close button on the notes outside combat also marks them as read. Escape dismisses the window and allows unread notes to return the next time you enter the world. If combat or closing Blizzard Settings interrupts your reading, the notes can return when the conditions for automatic opening are met again.

Drag the title bar to move the window or the lower-right grip to resize it. The addon saves the size and position and fits the window to your screen when the display size or UI scale changes. [Full changelog](CHANGELOG.md)

## When your group gets Hold

The addon watches for a recognized food or drink buff. Food can trigger Hold even if you sit down at full health. For a drink, the default cutoff is **below 60% mana**. A recognized drink can still qualify if WoW hides your mana. Set the cutoff to 0% to disable drink alerts, or select a **Key Heal** and turn on **Only When Low on a Key Heal** to also require WoW to report too little mana for that spell.

The default chat line is `Hold the pull, eating/drinking (food/mana break).` When it can measure your health or mana gains, the addon can add a one-time estimate to chat or the banner, up to the time left on the buff. Hold can go out without an estimate. If neither chat nor the banner can show one, the addon skips the wait to measure it.

More food or water during the same break won't send a second Hold. After a gap with no recognized buff, the next qualifying break can send its own Hold. A UI reload rechecks the break you were already taking.

## When your group gets Done

With **Announce When Done** on, your group can get your Done line (by default, `Done eating/drinking.`) when the addon confirms one of these happened outside combat.

- **You start moving.** You can end the break with health or mana still missing. If WoW hid your buff when you moved, the addon can count that move once it confirms it was the same meal.
- **You finish refilling.** A full bar when you sit down doesn't count as a refill. If a biscuit break tracks both health and mana, both bars must be full and at least one must have risen from below full during that meal. This still applies if you turn off new food or drink alerts mid-meal. A refreshed or replacement drink needs its own refill.
- **Your last recognized food or drink buff ends.** Natural expiry normally adds a one-second wait. If plain water runs out while WoW hides your mana, Done can wait for a readable mana value. If another buff could still be part of the meal, the addon waits until it can tell.

**If a fight starts during your break,** Hold stays active while your food or drink buff is still on you. Changes to your health or mana during combat do not finish the break. If the addon can confirm that your last meal buff ended in combat, it uses the Interrupted line in the original group’s enabled chat. The default is `Break interrupted, back in the fight.` Groupmates using the updated addon can clear the matching Hold silently. It never sends this line as a raid warning. If combat ends while you still have the buff, the usual Done rules resume. Standing up out of combat can send Done immediately, even with mana still missing.

Death, a loading screen, or a change of group or settings won't end a meal on its own. If you start another drink while Done is waiting, the addon holds the message until the new break ends. Changing zone settings or disabling the addon can leave a Done pending for a Hold already sent. A pending Done needs an enabled zone and an eligible route to the original group. Turn off **Announce When Done** to suppress the usual finish announcement.

## Who sees the alerts

| Where you are | What players see |
| --- | --- |
| Regular (home) party or raid | Hold and Done use enabled party or raid chat. Hold can also show a raid-warning-style banner for groupmates running the addon when the realm allows addon messages. |
| Instance group | If you also have a regular group, the addon prefers that group. With only an instance group, it uses instance chat and the matching party or raid chat setting. Addon banners are for regular groups only. |
| Solo | Hold and Done stay quiet. You can still use the commands and turn on optional Extras. |
| PvP instance | Break alerts stay silent. |

Use **Where It's Active** to choose where breaks can announce while you're grouped. **Open World**, **Dungeons**, and **Raids** start on. In each enabled zone, Hold uses the chat, raid warning, or banner your group type and settings allow. Your zone settings also control incoming addon banners. Other players’ group chat and native raid warnings follow WoW’s own settings.

If you lead or assist a regular raid, you can enable **Raid Warning When Lead or Assist**. When your rank and the five-second warning interval allow it, Hold uses WoW's native raid warning and skips the addon banner. Otherwise it can use the enabled raid chat line or addon banner.

Each distinct addon Hold banner can play the raid-warning sound, even for two breaks close together. A repeat of the currently displayed Hold stays quiet. If a Hold arrives while you're in combat, your addon skips that banner and its sound. A matching Done for a Hold you saw earlier can still appear silently after combat. Banners and previews follow your WoW surname display setting. If WoW's banner display is unavailable, an incoming banner can print in your own chat.

Done goes to the group that got Hold. For an uninterrupted break, Done prefers ordinary chat. If chat is off, Done can use the original banner with **Send Banner to Group** on, or the original raid warning if your rank, settings and the warning interval allow it. A **Done banner is silent** and needs a matching Hold still remembered by the recipient. Entering a zone with alerts off can clear that Hold. If your party converts to a raid or back, a chat Done needs chat enabled for the new group type.

If your regular group and instance group each got a Hold, each can get its own Done when you return. After `/reload`, you can still see a matching Done banner if the addon recognizes the original group and sender before Done arrives. Once your addon matches Done to that Hold, it ignores repeats of the same Hold for ten seconds.

## Settings and commands

Both `/htp` and `/holdthepull` open Settings and accept the same commands. Opening Settings, previewing the banner, and toggling the addon wait until after combat if needed. If you enabled solo break messages in 1.0.0, they stop when you update. Your other alert and shortcut preferences carry over from 1.0.0 and persist through UI reloads and logouts.

| Command | What it does |
| --- | --- |
| `/htp help` | Prints command help in your chat. |
| `/htp test` | Runs **Preview Banner**, using your banner sound setting. |
| `/htp toggle` | Switches **Enable HoldThePull** on or off. A break already announced can still send Done. |
| `/htp whatsnew` | Opens the notes for the installed version. |

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Enables new Holds, incoming banners and your selected Extras. Turning it off lets an already announced break finish. |
| General | **Show What's New** | On | Opens unread update notes automatically once the conditions above are met. |
| Announcements | **Announce When Drinking** | On | Sends Hold for a qualifying drink. |
| Announcements | **Announce When Eating** | On | Sends Hold for recognized food. |
| Announcements | **Announce When Done** | On | Announces the end of a break with Done or, if the last buff ends in combat, Interrupted. |
| Announcements | **Include Time to Full** | On | Adds the estimate to the Hold chat line when it fits. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the drink cutoff from 0% to 100% in steps of 5 percentage points. |
| Announcements | **Only When Low on a Key Heal** | Off | Adds a mana check for the selected spell. |
| Announcements | **Key Heal** | None Selected | Chooses a learned spell for that check. |
| Chat | **Party Chat Line** | On | Sends the chat line in parties. |
| Chat | **Raid Chat in Raids** | On | Sends the chat line in raids. |
| Chat | **Raid Warning When Lead or Assist** | Off | Allows native raid warnings in your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking (food/mana break).` | Sets the Hold text. Each chat line lets you hover to read your draft, press Enter or leave the field to save, and click **Reset** to restore that line’s default. |
| Chat | **Done Chat Line** | `Done eating/drinking.` | Sets the message for a break that ends normally. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | Sets the message for losing your last meal buff in combat. |
| Banners | **Send Banner to Group** | On | Sends a banner to other addon users in your regular party or raid. |
| Banners | **Show Banners From Others** | On | Shows Hold banners from recognized groupmates in enabled zones. |
| Banners | **Banner Countdown** | On | Includes the time estimate in outgoing and incoming banners when available. |
| Banners | **Play Sound With Banner** | On | Plays the sound for distinct Hold banners and the local preview. |
| Where It's Active | **Dungeons** | On | Allows break alerts while grouped in dungeon instances. |
| Where It's Active | **Raids** | On | Allows break alerts while grouped in raid instances. |
| Where It's Active | **Open World** | On | Allows break alerts while grouped outside instances. |
| Access | **Show Minimap Button** | On | Shows the minimap button. Left-click for Settings or right-click to toggle the addon. |
| Access | **Show in Addon Compartment** | On | Adds one shortcut during play to the numbered addon list button under the minimap's day/night icon. Left-click the entry for Settings or right-click to toggle the addon. Turning this setting off takes effect after `/reload`. |

## Optional Extras

Both options start **off**. Find them under **Extras** at the bottom of Settings.

- **Thank Buffers** tries `/thank` when another player applies or refreshes a helpful buff on you. The old check could mistake a groupmate's buff for one you or your pet cast. Version 1.1.0 checks who cast it and thanks them by their full character name, including their surname when present. If combat hides the caster, the addon can remember up to 12 buffs to check after combat. It needs the buff to still be active and the caster identifiable. This works solo and with zone alerts off, and skips PvP instances.
- **Show Fortitude Icon** adds a small icon beside each party member who has **Power Word: Fortitude** or **Prayer of Fortitude**, so you can see who still needs the buff. It requires Blizzard's raid-style party frames. The icon follows the party layout and updates when a member comes back into range or their buffs become readable again.

## Preview

https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d

![Illustration of Elowen's Hold banner above the party chat line](docs/images/hold-the-pull-preview.png)

*The video and image use AI-assisted illustrations and a simplified recreation of the game interface.*

## Feedback, credits and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change on [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) or the [CurseForge page](https://www.curseforge.com/wow/addons/hold-the-pull). You can support jeglr on [Ko-fi](https://ko-fi.com/jeglr).

**AI disclosure.** AI wrote most of the code, tests and documentation and assisted with the art. jeglr directed, reviewed and play-tested the project.

The code and original artwork are [All Rights Reserved](LICENSE). Bundled libraries have their own licenses. [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Testing and WoW Forever compatibility](tests/README.md) · [Publishing a release](docs/curseforge.md)
