![Hold the Pull. Let healers drink.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.2.0

Tell your WoW Forever group when you stop to eat or drink and when your break ends. Anyone in the group can read the chat alerts. Groupmates who also use Hold the Pull can see a banner with your name.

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

- Your group gets a message when you stop to eat or drink. Food can trigger a message at full health. Drinks normally trigger one below 60% mana. A cutoff of 0% turns off drink alerts.
- When you finish a break normally, the same group can hear that you're done. You can also finish while seated if the meal fills the bars it tracks.
- If a fight starts during a break you announced, your first move or spell cast while you're still in combat can tell the same group you were interrupted. Food and drink spells don't count. The matching break banner can close quietly.

**Announce When Done** and **Announce When Interrupted** start on for new installs. On upgrade, **Announce When Interrupted** takes your existing **Announce When Done** setting. You can then change them independently.

**Include Time to Full** adds a wait estimate to the chat line if it fits and the meal can fill the bar before the buff wears off. **Banner Countdown** shows a fixed number on the banner, capped at the time left on the buff.

- Chat goes to your regular party or raid if you have one. If your only group is an instance group, the matching party or raid setting controls instance chat.
- Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular party or raid.
- Break alerts stay quiet while solo and in battlegrounds.

**Where It's Active** controls your alerts and the addon banners you see in each zone. **Open World**, **Dungeons**, and **Raids** start on. In your regular raid, **Raid Warning When Lead or Assist** lets a leader or assistant send your break message as a raid warning in place of the ordinary chat line and addon banner.

<details>
<summary>Meal tracking and alert delivery</summary>

If WoW hides your mana, a drink can still qualify with a cutoff above 0%. To also require a mana check for a spell, select a **Key Heal** and turn on **Only When Low on a Key Heal**. WoW must confirm you're short on mana for that spell.

If your message or banner can show an estimate, the addon waits up to one second for it. After that it announces your break with the information it has. Another bite or drink during the same break counts as one break. After `/reload`, the addon can recognize the same break and avoid announcing it twice.

A full bar at the start doesn't count as a refill. If a biscuit is replenishing both tracked bars, both must be full and at least one must have risen. Outside combat, the addon normally waits one second after the last buff runs out on its own before announcing the end. It can wait longer if WoW hides your mana or you start another drink.

Gains during combat do not count as a refill. Staying still without casting leaves the Interrupted line quiet, even if a food or drink buff wears off. After the last known meal time runs out, the addon skips Interrupted unless WoW still shows an active food or drink.

The addon tries once, on your first move or cast in combat. It skips food and drink spells. If group chat is off or WoW blocks chat at that moment, the message stays quiet for the rest of the break, even after a reload.

The addon checks incoming banners against the group they were sent to, even when you're in two groups. If WoW asks the addon to slow down, it can try sending your break banner once more about a second later. The retry follows WoW's restrictions on addon messages.

Incoming break banners stay quiet and hidden during combat. A break banner can clear quietly after an interruption. If group chat is off, a normal finish can use the same banner or raid warning as the start. A groupmate can see a silent finish banner if their addon remembers the break. That banner can wait until combat ends.

If you switch groups, the addon can remember up to 40 pending finishes from earlier breaks. If the addon can’t identify your original party or raid, its finish stays quiet once it recognizes 41 other regular parties or raids you’ve joined.

If you leave before your break ends, the normal Done message can wait until you rejoin the group in a zone with alerts on. Each group you told about the break can hear when it ends normally. If a party becomes a raid or a raid becomes a party, turn on chat for the new group type to send that message.

</details>

## Settings and commands

Use `/htp` or `/holdthepull` to open Settings. Both accept the same commands. Opening Settings, previewing the banner, and toggling alerts wait until combat ends if needed.

| Command | What it does |
| --- | --- |
| `/htp help` | Lists the commands in your chat. |
| `/htp test` | Runs **Preview Banner** on your screen with your chosen sound setting. |
| `/htp toggle` | Toggles **Enable HoldThePull** and prints `New alerts are on.` or `New alerts are off.` in your chat. |
| `/htp whatsnew` | Opens the notes for your installed version, even in combat or an instance. |

Under **Chat**, edit the words after the fixed `Hold the pull.` prefix in **Group Chat Line**. The default full line is `Hold the pull. Eating or drinking.` Press Enter or leave the box to save. An edit made during combat takes effect when combat ends or you reload your UI. Outside combat, **Reset** restores the default for that line. An empty box leaves just the opening and any time estimate. A blank **Done Chat Line** or **Interrupted Chat Line** restores its default. Your full custom text stays saved, even when only the first 255 bytes fit in chat.

Left-click the minimap button or Addon Compartment shortcut to open Settings. Right-click either to toggle new alerts. The Addon Compartment is the numbered list below the minimap's day/night icon. When you turn off its shortcut, it stays available until `/reload`.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Allows new alerts, incoming banners, and Thank Buffers if enabled. Your group can still hear when an announced break ends. |
| General | **Show What's New** | On | Opens unread notes automatically after an update. Fresh installs skip the pop-up. |
| Announcements | **Announce When Drinking** | On | Announces drinks that meet your mana settings. |
| Announcements | **Announce When Eating** | On | Announces food the addon recognizes. |
| Announcements | **Announce When Done** | On | Tells your group when an announced break ends normally. |
| Announcements | **Announce When Interrupted** | On | If a fight starts during your break, tells your group the first time you move or cast a spell while you're still in combat. Food and drink spells don't count. On upgrade, starts with your existing Announce When Done setting. |
| Announcements | **Include Time to Full** | On | Adds the estimated wait to your break message when it fits and the meal can fill the bar. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the drink cutoff from 0% to 100%, in steps of 5 percentage points. |
| Announcements | **Only When Low on a Key Heal** | Off | Checks whether WoW says you need more mana for your chosen heal. |
| Announcements | **Key Heal** | None Selected | Picks a learned spell for the check. |
| Chat | **Party Chat Line** | On | Sends break alerts to your regular party. If your only group is an instance party, uses instance chat. |
| Chat | **Raid Chat in Raids** | On | Sends break alerts to your regular raid. If your only group is an instance raid, uses instance chat. |
| Chat | **Raid Warning When Lead or Assist** | Off | Allows WoW raid warnings when you lead or assist your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull. Eating or drinking.` | Edits the `Eating or drinking.` portion of the default line. |
| Chat | **Done Chat Line** | `Done eating/drinking.` | Sets the chat text for a normal finish. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | Sets the text that Announce When Interrupted sends. |
| Banners | **Send Banner to Group** | On | Shares break banners with addon users in your instance group when you're inside an instance. Otherwise, uses your regular party or raid. |
| Banners | **Show Banners From Others** | On | Shows break banners from groupmates in enabled zones. |
| Banners | **Banner Countdown** | On | Includes the estimate in break banners you send or see. The number stays the same. |
| Banners | **Play Sound With Banner** | On | Plays a sound for each new break banner and for the preview. |
| Banners | **Preview Banner** | Button | Shows a break banner on your screen. |
| Where It's Active | **Dungeons** | On | Allows alerts while grouped in dungeons. |
| Where It's Active | **Raids** | On | Allows alerts while grouped in raid instances. |
| Where It's Active | **Open World** | On | Allows alerts while grouped outside instances. |
| Access | **Show Minimap Button** | On | Shows the button beside the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut in the numbered list below the minimap's day/night icon. |
| Extras | **Thank Buffers** | Off | Tries `/thank` when another player buffs you, even while solo. Skips nearby auras, totem buffs, and battlegrounds. |

</details>

## Thank Buffers

Turn on **Thank Buffers** under **Extras** to try `/thank` when another player buffs you. It can run with break alerts off for the zone. If `/thank` returns without an error, the addon waits at least five minutes before trying again for that player. During combat it can remember a caster for up to 30 seconds and try again when combat ends.

If Thank Buffers gets an error, it can try again the next time that player buffs you.
Thank Buffers can look up the caster when a buff doesn't name the player directly. It needs the caster's full name to try `/thank`.

## See your Fortitude on raid-style frames

To see your own Fortitude, open **Edit Mode** > **Cooldown Settings** > **Group Buffs**. Right-click Fortitude under **Not Displayed** and move it to **Group Frame Buffs**.

## Preview

![Illustration of Elowen's break banner above the party chat line](docs/images/hold-the-pull-preview.png)

*The illustration uses AI-assisted art and a simplified game interface.*

## What's new in 1.2.0

- On upgrade, “Hold the pull—Quick drink.” and “Hold the pullQuick drink.” both become “Hold the pull. Quick drink.” If your old message repeats the opening, the upgrade keeps it once.
- Groupmates in dungeon finder groups can now see your break banner when WoW allows addon messages.
- If a fight starts during your break, your group can now get your Interrupted message the first time you move or cast a spell while you're still in combat. Food and drink spells don't count.
- With Send Banner to Group on, you see your own banner when you announce a break in a regular party.

Type `/htp whatsnew` for the installed version's notes. Automatic notes open after an update once loading is finished and you're outside combat and instances, with Settings and the game menu closed. Turning off **Show What's New** skips the current version. [Full 1.2.0 changelog](CHANGELOG.md#v120)

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Test runner](scripts/check.sh) · [Publishing a release](docs/curseforge.md)
