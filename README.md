![Hold the Pull. Let healers drink.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.2.0

Tell your WoW Forever group when you stop to eat or drink and when your break ends. Anyone in the group can read the chat alerts. Players in your regular party or raid who also use Hold the Pull can see a banner with your name.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install and try it

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**. [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner on your screen. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. The addon folder should be `Interface/AddOns/HoldThePull`. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## When your group gets an alert

- **Hold** announces the start of a break. Food can qualify at full health. Drinks normally qualify below 60% mana. A cutoff of 0% turns off drink alerts.
- **Done** can go to the group that got Hold when you end a break outside combat. It can also go out while you're seated if the meal fills your health or mana.
- **Interrupted** can go to the group that got Hold if the addon confirms your last food or drink buff is gone while you're still in combat. It uses enabled group chat and can quietly clear a matching Hold banner.

**Announce When Done** and **Announce When Interrupted** start on for new installs. On upgrade, **Announce When Interrupted** takes your existing **Announce When Done** setting. You can then change them independently.

**Include Time to Full** adds a wait estimate to the chat line if it fits and the meal can fill the bar before the buff wears off. **Banner Countdown** shows a fixed number on the banner, capped at the time left on the buff.

| Where you are | What players see |
| --- | --- |
| Regular party or raid | Hold can use enabled group chat and show a banner to addon users. |
| Instance group | Chat goes to your regular party or raid if you have one. Otherwise, Hold uses instance chat and the matching party or raid setting. |
| Solo or in a battleground | Break alerts stay quiet. |

**Where It's Active** controls your alerts and the addon banners you see in each zone. **Open World**, **Dungeons**, and **Raids** start on. In your regular raid, **Raid Warning When Lead or Assist** lets a leader or assistant send Hold as a raid warning in place of the ordinary chat line and addon banner.

<details>
<summary>Meal tracking and alert delivery</summary>

If WoW hides your mana, a drink can still qualify with a cutoff above 0%. To also require a mana check for a spell, select a **Key Heal** and turn on **Only When Low on a Key Heal**. WoW must confirm you're short on mana for that spell.

Hold can wait up to one second for an estimate if the alert can display it. If there is no reliable estimate in time, Hold goes out without one. Another bite or drink during the same break still counts as one break. A new break can get its own Hold after your food and drink buffs clear. The addon can pick up an existing break after `/reload` without repeating Hold.

A full bar at the start doesn't count as a refill. If a biscuit is replenishing both tracked bars, both must be full and at least one must have risen. When the last buff runs out on its own, Done normally waits one second. It can wait longer if WoW hides your mana or you start another drink.

Entering combat keeps the break active while a meal buff lasts. Gains during combat do not count as a refill. If the addon first confirms the buff loss outside combat, the normal Done rules apply. Interrupted can still go out if you reload in combat. It skips raid warnings.

A Hold received in combat skips the addon banner and sound. When ordinary group chat is off, Done can use the original banner or raid warning if it is still available. A Done banner is silent and needs a Hold the receiving addon still remembers. It can wait until combat ends.

A finish can wait until you return to the original group in a zone with alerts on. Each group that got its own Hold can get its own finish. If a party becomes a raid or a raid becomes a party, a chat finish requires chat enabled for the new group type.

</details>

## Settings and commands

Use `/htp` or `/holdthepull` to open Settings. Both accept the same commands. Opening Settings, previewing the banner, and toggling alerts wait until combat ends if needed.

| Command | What it does |
| --- | --- |
| `/htp help` | Lists the commands in your chat. |
| `/htp test` | Runs **Preview Banner** on your screen with your chosen sound setting. |
| `/htp toggle` | Toggles **Enable HoldThePull** and prints `New alerts are on.` or `New alerts are off.` in your chat. |
| `/htp whatsnew` | Opens the notes for your installed version, even in combat or an instance. |

Under **Chat**, edit the words after the fixed `Hold the pull.` prefix in **Group Chat Line**. The default full line is `Hold the pull. Eating or drinking.` Press Enter or leave the box to save. An edit made during combat takes effect when combat ends or you reload your UI. Outside combat, **Reset** restores the default for that line. A blank line also restores the default.

Left-click the minimap button or Addon Compartment shortcut to open Settings. Right-click either to toggle new alerts. The Addon Compartment is the numbered list below the minimap's day/night icon. When you turn off its shortcut, it stays available until `/reload`.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Allows new alerts, incoming banners, and Thank Buffers if enabled. A break you already announced can still send its finish. |
| General | **Show What's New** | On | Opens unread notes automatically after an update. Fresh installs skip the pop-up. |
| Announcements | **Announce When Drinking** | On | Sends Hold for drinks that meet your settings. |
| Announcements | **Announce When Eating** | On | Sends Hold for food the addon recognizes. |
| Announcements | **Announce When Done** | On | Sends Done at the normal end of an announced break. |
| Announcements | **Announce When Interrupted** | On | Sends Interrupted when the last meal buff ends in combat. On upgrade, starts with your existing Announce When Done setting. |
| Announcements | **Include Time to Full** | On | Adds the estimated wait to the Hold chat line when it fits and the meal can fill the bar. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the drink cutoff from 0% to 100%, in steps of 5 percentage points. |
| Announcements | **Only When Low on a Key Heal** | Off | Checks whether WoW says you need more mana for your chosen heal. |
| Announcements | **Key Heal** | None Selected | Picks a learned spell for the check. |
| Chat | **Party Chat Line** | On | Sends break alerts in party chat, or in instance chat for an instance party. |
| Chat | **Raid Chat in Raids** | On | Sends break alerts in raid chat, or in instance chat for an instance raid. |
| Chat | **Raid Warning When Lead or Assist** | Off | Allows WoW raid warnings when you lead or assist your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull. Eating or drinking.` | Edits the `Eating or drinking.` portion of the default line. |
| Chat | **Done Chat Line** | `Done eating/drinking.` | Sets the chat text for a normal finish. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | Sets the chat text for a break cut short in combat. |
| Banners | **Send Banner to Group** | On | Shares Hold banners with addon users in your regular party or raid. |
| Banners | **Show Banners From Others** | On | Shows Hold banners from groupmates in enabled zones. |
| Banners | **Banner Countdown** | On | Includes the estimate in Hold banners you send or see. The number stays as it was when Hold went out. |
| Banners | **Play Sound With Banner** | On | Plays a sound for each distinct Hold banner and for the preview. |
| Banners | **Preview Banner** | Button | Shows a Hold banner on your screen. |
| Where It's Active | **Dungeons** | On | Allows alerts while grouped in dungeons. |
| Where It's Active | **Raids** | On | Allows alerts while grouped in raid instances. |
| Where It's Active | **Open World** | On | Allows alerts while grouped outside instances. |
| Access | **Show Minimap Button** | On | Shows the button beside the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut in the numbered list below the minimap's day/night icon. |
| Extras | **Thank Buffers** | Off | Tries `/thank` when another player buffs you, even while solo. Skips nearby auras, totem buffs, and battlegrounds. |

</details>

## Thank Buffers

Turn on **Thank Buffers** under **Extras** to try `/thank` when another player buffs you. It can run with break alerts off for the zone. After each attempt, it waits at least five minutes before trying again for that player. During combat it can remember a caster for up to 30 seconds and try again when combat ends.

## See your Fortitude on raid-style frames

In WoW, open **Edit Mode** > **Cooldown Settings** > **Group Buffs** and choose **Group Frame Buffs** for your Fortitude. The **Not Displayed** option hides it.

## Preview

https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d

![Illustration of Elowen's Hold banner above the party chat line](docs/images/hold-the-pull-preview.png)

*The video and image use AI-assisted illustrations and a simplified recreation of the game interface.*

## What's new in 1.2.0

Type `/htp whatsnew` for the installed version's notes. Automatic notes open after an update once loading is finished and you're outside combat and instances, with Settings and the game menu closed. Turning off **Show What's New** skips the current version. [Full 1.2.0 changelog](CHANGELOG.md#v120)

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Testing and WoW Forever compatibility](tests/README.md) · [Publishing a release](docs/curseforge.md)
