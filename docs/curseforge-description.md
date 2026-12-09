![Hold the Pull. Let healers drink.](https://media.forgecdn.net/attachments/description/null/description_536ceac3-39cc-436b-82c9-7c6e740116da.png)

# Let healers drink.

Hold the Pull 1.1.0 lets your WoW Forever group know when you stop to eat or drink and when your break ends. Anyone in the group can read the chat alerts. Groupmates with the addon can also see a Hold banner with your name in a regular party or raid.

![A healer drinks while the party waits.](https://media.forgecdn.net/attachments/description/null/description_bc667693-707e-4926-b68f-16615adef3ec.gif)

*The video and interface images are AI-assisted illustrations.* [Watch the full video](https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d)

## Getting started

1. Install **HoldThePull** for your WoW Forever installation with the CurseForge app.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. Type `/htp test` in game for a private banner preview. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your installation's `Interface/AddOns` folder. The addon folder should be `Interface/AddOns/HoldThePull`. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How a break works

**Hold.** Food and drink alerts start on under **Announcements**. Drinks normally qualify below 60% mana. Set **Only Announce Below Mana %** to 0% to turn off drink alerts. At a higher cutoff, drinks can still qualify when WoW keeps your mana reading private. Select a **Key Heal** and turn on **Only When Low on a Key Heal** if you also want the game to confirm you're short on mana for that spell.

**How long to wait.** Hold can show an estimated wait, up to the time left on the buff. **Include Time to Full** controls the chat estimate. **Banner Countdown** controls the estimate in banners. Hold can go out without a time.

**Done.** Outside combat, standing up or canceling early can send Done right away, even with health or mana still missing. Done can also go out when you finish refilling or lose your last food or drink buff. Sitting down with a full bar doesn't count as a refill. If a biscuit tracks both bars, both must be full and at least one must have risen during that break. When the last buff runs out on its own, Done normally waits one second. A drink can wait longer when WoW keeps your mana reading private.

**Interrupted.** Entering combat leaves your break active while a food or drink buff lasts. If the addon confirms the last buff is gone while you're still in combat, Interrupted can go to the group's enabled chat, even after `/reload`. It never uses a raid warning. If the loss is first confirmed outside combat, the usual Done rules apply.

Groupmates on 1.1.0 can see the matching Hold banner disappear without a new banner or sound when their addon receives the interruption.

**Announce When Done** starts on under **Announcements** and controls both kinds of finish. A finish goes to the group that got Hold. It can wait until you can reach that group again in a zone with alerts on. Turning off new alerts with `/htp toggle` still lets an announced break send its finish.

## Who sees the alert

Hold uses party or raid chat for your regular group. It uses instance chat when that's your only group. Under **Where It's Active**, **Open World**, **Dungeons**, and **Raids** start on. They control the alerts you send and the addon banners you see in each zone. Break alerts stay quiet in battlegrounds and arenas.

If WoW allows it, groupmates with the addon can see a Hold banner in your regular party or raid. Under **Banners**, **Send Banner to Group**, **Show Banners From Others**, **Banner Countdown**, and **Play Sound With Banner** start on. A Hold that reaches you during combat skips the banner and sound. If you saw the Hold earlier, a matching Done banner can appear silently after combat when the sender has ordinary group chat off and uses banners for Done.

Under **Chat**, **Party Chat Line** and **Raid Chat in Raids** start on. **Raid Warning When Lead or Assist** starts off. Turn it on to use an available raid warning if you lead or assist a regular raid.

![An illustrated Hold banner above the party chat message.](https://media.forgecdn.net/attachments/description/null/description_4d901122-316d-40b7-925a-323cd0939f02.png)

## Set your chat messages and shortcuts

Under **Chat**, you can set each of the three lines.

| Setting | Default chat line |
| --- | --- |
| **Group Chat Line** | `Hold the pull, eating/drinking (food/mana break).` |
| **Done Chat Line** | `Done eating/drinking.` |
| **Interrupted Chat Line** | `Break interrupted, back in the fight.` |

Press Enter or leave the box to save. The addon keeps the text and drops colors, icons, and line breaks. If there's no text left, the line uses its default. Click **Reset** to restore the default for that line alone.

Under **Access**, **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click either shortcut for Settings or right-click to toggle the addon. The Addon Compartment is the numbered list below the minimap's day/night icon. Turning off its shortcut takes effect after `/reload`.

Both `/htp` and `/holdthepull` open Settings and accept `help`, `test`, `toggle`, and `whatsnew`.

## What's new in 1.1.0

Type `/htp whatsnew` for the full notes, even in combat or an instance. After an update, **Show What's New** under **General** opens unread notes once loading is finished and you're out of combat and instances, with Settings and the game menu closed. The setting starts on. A fresh install skips the pop-up.

### New

- An interruption can dismiss a matching Hold banner after you turn off **Send Banner to Group**.
- An interruption can dismiss a matching Hold banner if the same group switches between party and raid.
- Set your normal finish message with **Done Chat Line** under **Chat**.
- Set your interruption message with **Interrupted Chat Line** under **Chat**.
- Drag the update notes by the title bar to move them. Your position is saved.
- Drag the lower-right corner to resize the update notes. Your size is saved.

### Improved

- Solo break messages stop even if you turned off **Only When Grouped** in 1.0.0. The setting was on by default under **General** and has been removed.
- Banners and previews follow your WoW surname setting.
- Each distinct Hold banner can play a sound, even for two breaks close together.
- Hover over a chat row to read the full draft.
- `/htp help` lists each command on its own line.

### Fixed

- Entering combat no longer ends a break while your food or drink buff is still active.
- Changes to health or mana during combat no longer count as a refill.
- Eating at full health no longer sends Done as soon as you sit down.
- Turning off **Show in Addon Compartment** leaves the visible shortcut usable until you reload.

### Extras

Both options start off. Find them under **Extras** at the bottom of Settings.

- **Show Fortitude Icon** shows who has **Power Word: Fortitude** or **Prayer of Fortitude** on Blizzard's raid-style party frames.
- The Fortitude icon follows your party layout.
- The Fortitude icon stays clear of role icons.
- The Fortitude icon updates when a party member comes back into range.
- **Thank Buffers** now checks refreshed buffs as well as newly applied buffs.
- Thank Buffers can thank groupmates whose buffs it used to mistake for your own.
- Thank Buffers uses full names for `/thank`, so it can thank players with the same first name and different surnames separately.
- Thank Buffers can try again after combat if the buff is still active and the addon can tell who cast it.

Your existing **Thank Buffers** choice carries over. It can thank players while you're solo or with break alerts off for that zone. It skips battlegrounds and arenas.

## Feedback, credits and license

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
