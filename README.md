![Hold the Pull. Let healers drink.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.1.0

Give your WoW Forever party or raid a heads-up when you stop to eat or drink. Your group can read the alert in chat, even without the addon. Players in your regular party or raid who use Hold the Pull can also see a banner with your name.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install and try it

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**. [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner on your screen. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your WoW Forever installation's `Interface/AddOns` folder. The addon folder should be `Interface/AddOns/HoldThePull`. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## When your group gets Hold

Food and drink alerts start on. Food can send Hold even at full health. Drinks normally qualify below 60% mana. Under **Announcements**, set **Only Announce Below Mana %** to 0% to turn off drink alerts. At a higher cutoff, a drink can still qualify when WoW keeps your mana reading private. Pick a **Key Heal** and turn on **Only When Low on a Key Heal** to also require WoW to confirm you're short on mana for that spell.

Hold can include an estimate of how long you need, up to the time left on the buff. Use **Include Time to Full** for chat and **Banner Countdown** for banners. Hold can go out without an estimate. If the alert has nowhere to show an estimate, it skips the wait.

Another bite or drink during the same break still counts as one break. A new break can get its own Hold after your food and drink buffs have cleared. The addon can pick up an existing break after `/reload` without repeating Hold.

## When your group gets Done or Interrupted

With **Announce When Done** on, a break you announced can send a finish to the same group. The setting starts on under **Announcements**.

Outside combat, standing up or canceling early can send Done right away, even with health or mana still missing. If WoW temporarily hides part of your meal, Done can wait until the addon can tell the break ended. A refill also counts when a bar actually fills during the break. If a biscuit is refilling both bars, both must be full and at least one must have risen during that break. A fresh drink needs its own refill.

When your last food or drink buff runs out on its own, Done normally waits one second. A drink can wait longer if WoW keeps your mana reading private. Starting another drink while Done is waiting can postpone the message until the break ends.

Your break continues if you enter combat while a food or drink buff is still active. Health or mana changes during the fight won't count as a refill. If the addon confirms the last food or drink buff is gone while you're still in combat, the original group can get Interrupted in its enabled chat. That applies after `/reload` too. If the loss is first confirmed outside combat, the usual Done rules apply. Interrupted never uses a raid warning.

Groupmates on 1.1.0 can see the matching Hold banner disappear without a new banner or sound when their addon receives the interruption.

## Who sees the alerts

| Where you are | What players see |
| --- | --- |
| Regular party or raid | Chat uses the matching party or raid setting. Groupmates with the addon can see a Hold banner when WoW allows it. |
| Instance group | Chat goes to your regular party or raid if you have one. Otherwise, the addon uses instance chat and the matching party or raid setting. |
| Solo | Break alerts stay quiet. Commands still work. |
| Battleground or arena | Break alerts stay quiet. |

**Where It's Active** controls your break alerts and the addon banners you see in each zone. **Open World**, **Dungeons**, and **Raids** all start on. WoW controls the group chat and raid warnings you see from others.

In a regular raid, **Raid Warning When Lead or Assist** lets an officer send Hold as a WoW raid warning when one is available. That Hold skips the addon banner. If a warning is unavailable, Hold can use your enabled raid chat or addon banner.

If you receive Hold during combat, the addon skips its banner and sound. If you saw Hold earlier, you can still get a silent Done banner after combat. With ordinary chat off, Done can use its original addon banner or raid warning if available. A Done banner needs a matching Hold that your addon still remembers. After `/reload`, the banner can still appear if the addon recognizes the original group and sender in time. Moving into a zone with alerts off can clear the remembered Hold.

If you leave a group before Done can go out, it can still reach that group when you return in a zone with alerts on. If your regular group and instance group each got a Hold, each can get a Done. After a party becomes a raid or a raid becomes a party, a chat finish needs chat enabled for the new group type.

## Settings and commands

Use `/htp` or `/holdthepull` to open Settings. Both accept the same commands. Opening Settings, previewing the banner, and toggling alerts wait until combat ends if needed. Your alert and shortcut choices are saved through `/reload` and logout.

| Command | What it does |
| --- | --- |
| `/htp help` | Lists the commands in your chat. |
| `/htp test` | Runs **Preview Banner** on your screen with your chosen sound setting. |
| `/htp toggle` | Toggles **Enable HoldThePull** and prints `New alerts are on.` or `New alerts are off.` in your chat. |
| `/htp whatsnew` | Opens the notes for your installed version, even in combat or an instance. |

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Allows new alerts, incoming banners, and the Extras you turned on. A break you already announced can still send its finish with this off. |
| General | **Show What's New** | On | Opens unread update notes automatically after an update. |
| Announcements | **Announce When Drinking** | On | Sends Hold for drinks that meet your settings. |
| Announcements | **Announce When Eating** | On | Sends Hold for food the addon recognizes. |
| Announcements | **Announce When Done** | On | Sends Done or Interrupted at the end of an announced break. |
| Announcements | **Include Time to Full** | On | Adds the estimated wait to the Hold chat line when it fits. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the drink cutoff from 0% to 100%, in steps of 5 percentage points. |
| Announcements | **Only When Low on a Key Heal** | Off | Checks whether the game says you need more mana for your chosen heal. |
| Announcements | **Key Heal** | None Selected | Picks a learned spell for the check. |
| Chat | **Party Chat Line** | On | Sends break alerts in party chat, or in instance chat for an instance party. |
| Chat | **Raid Chat in Raids** | On | Sends break alerts in raid chat, or in instance chat for an instance raid. |
| Chat | **Raid Warning When Lead or Assist** | Off | Allows WoW raid warnings when you lead or assist your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking (food/mana break).` | Sets the Hold text. |
| Chat | **Done Chat Line** | `Done eating/drinking.` | Sets the chat text for a normal finish. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | Sets the chat text for a break cut short in combat. |
| Banners | **Send Banner to Group** | On | Shares Hold banners with addon users in your regular party or raid. |
| Banners | **Show Banners From Others** | On | Shows Hold banners from groupmates in enabled zones. |
| Banners | **Banner Countdown** | On | Includes the estimate in Hold banners you send or see. The number stays as it was when Hold went out. |
| Banners | **Play Sound With Banner** | On | Plays a sound for each distinct Hold banner and for the preview. |
| Where It's Active | **Dungeons** | On | Allows alerts while grouped in dungeons. |
| Where It's Active | **Raids** | On | Allows alerts while grouped in raid instances. |
| Where It's Active | **Open World** | On | Allows alerts while grouped outside instances. |
| Access | **Show Minimap Button** | On | Shows the button beside the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut in the numbered list under the minimap's day/night icon. |

Under **Chat**, press Enter or leave the box to save your line. The addon keeps the text and drops colors, icons, and line breaks. If there's no text left, the line uses its default. Click **Reset** to restore the default for that line alone.

Left-click the minimap button or the shortcut to open Settings. Right-click either to toggle the addon. When you switch off **Show in Addon Compartment**, the existing shortcut works until `/reload`.

## Preview

https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d

![Illustration of Elowen's Hold banner above the party chat line](docs/images/hold-the-pull-preview.png)

*The video and image use AI-assisted illustrations and a simplified recreation of the game interface.*

## What's new in 1.1.0

Type `/htp whatsnew` for the full notes. A fresh install skips the pop-up. After an update, the notes wait at least five seconds after you enter the world. They open outside combat and instances once loading is done and Settings and the game menu are closed. You can turn off automatic notes with **Show What's New** under **General**. [Full 1.1.0 changelog](CHANGELOG.md#v110)

### New

- An interruption can dismiss a matching Hold banner after you turn off **Send Banner to Group**.
- An interruption can dismiss a matching Hold banner if the same group switches between party and raid.
- Edit the normal finish message with **Done Chat Line** under **Chat**.
- Edit the interruption message with **Interrupted Chat Line** under **Chat**.
- Drag the update notes by the title bar to move them. Your position is saved.
- Drag the lower-right corner to resize the update notes. Your size is saved.
- The notes fit on your screen if you change the resolution or UI scale.
- Read the notes for five uninterrupted seconds outside combat to mark them read across your characters.
- Click either close button outside combat to mark the notes read.
- Press Escape to dismiss the notes. Unread notes can appear the next time you enter the world.

### Improved

- Solo break messages stop even if you turned off **Only When Grouped** in 1.0.0. The setting was on by default under **General** and has been removed.
- Banners follow your WoW surname setting, including in **Preview Banner** and `/htp test`.
- Two separate breaks close together can each show a Hold banner and play a sound.
- The chat boxes give your text more room beside **Reset**.
- Hover over a chat row to read the full draft.
- `/htp help` lists each command on its own line.
- HoldThePull can now join the Addon Compartment list if it already has shortcuts and Blizzard has hidden it.

### Fixed

- Starting combat used to end an announced break early. You can now finish it as usual if the buff lasts through combat.
- Sitting down at full health no longer sends Done as if you had refilled your health.
- A drop in your maximum health or mana no longer counts as a refill.
- Dying no longer ends a break on its own.
- A loading screen no longer ends a break on its own.
- Changing groups no longer ends a break on its own.
- Changing settings no longer ends a break on its own.
- A repeat of a finished Hold stays quiet for ten seconds, even after `/reload` in the same group if the addon can identify the sender.

### Extras

Both options start off. Find them under **Extras** at the bottom of Settings.

- **Show Fortitude Icon** shows who has **Power Word: Fortitude** or **Prayer of Fortitude** on Blizzard's raid-style party frames.
- The Fortitude icon follows your party layout.
- The Fortitude icon stays clear of role icons.
- The Fortitude icon updates when a party member comes back into range.
- The Fortitude icon can update when WoW lets the addon check your groupmate's buffs again.
- The icon can clear when Fortitude ends even if the game can't check the party member's range.
- **Thank Buffers** now checks refreshed buffs as well as newly applied buffs.
- Thank Buffers can thank groupmates whose buffs it used to mistake for your own.
- Thank Buffers uses full names for `/thank`, so it can thank players with the same first name and different surnames separately.
- Thank Buffers can try again after combat if the buff is still active and the addon can tell who cast it.

Your existing **Thank Buffers** choice carries over. It can thank players while you're solo or with break alerts off for that zone. It skips battlegrounds and arenas.

## Feedback, credits and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Testing and WoW Forever compatibility](tests/README.md) · [Publishing a release](docs/curseforge.md)
