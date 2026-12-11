Hold the Pull lets your WoW Forever group know when you stop to eat or drink and when your break ends. Everyone can read the alerts in group chat. Groupmates who also use the addon can see a banner with your name.

## Break alerts

- **Announce When Eating** and **Announce When Drinking** tell your group when you start a break. Both start on.
- Drinks normally announce below 60% mana. Set **Only Announce Below Mana %** to 0% to silence drinks.
- Pick a **Key Heal** and turn on **Only When Low on a Key Heal** to announce drinks only when you're also short on mana for that spell. This check starts off.
- **Include Time to Full** adds a chat estimate if it fits in the message and your current food or drink can get you to full. The setting starts on.
- **Banner Countdown** starts on. It shows a fixed number on the banner, up to the time left on the buff.
- **Announce When Done** tells the same group when you finish a break normally. You can finish while seated if the meal fills the bars it tracks.
- If you switch groups, the addon can remember up to 40 pending finishes from earlier breaks. If the addon can’t identify your original party or raid, its finish stays quiet once it recognizes 41 other regular parties or raids you’ve joined.
- If a fight starts during your break, your group can now get your Interrupted message the first time you move or cast a spell while you're still in combat. Food and drink spells don't count. Turn on **Announce When Interrupted** and group chat to use it. If WoW blocks your Interrupted message, it stays quiet after the fight. A matching banner can still close quietly.
- Both finish settings start on for new installs. When you upgrade, **Announce When Interrupted** starts with your existing **Announce When Done** choice. You can then set each one on its own.

## Chat and banners

- **Party Chat Line** and **Raid Chat in Raids** start on. Chat goes to your regular party or raid if you have one. Otherwise, the matching setting uses instance chat.
- **Raid Warning When Lead or Assist** starts off. In your regular raid, it lets a leader or assistant send your break message as a raid warning in place of the chat line and addon banner. Interruptions use group chat when enabled.
- Groupmates in dungeon finder groups can now see your break banner when WoW allows addon messages. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular party or raid.
- If WoW asks the addon to slow down, it can try sending your break banner once more about a second later.
- **Send Banner to Group** and **Show Banners From Others** start on.
- With Send Banner to Group on, you see your own banner when you announce a break in a regular party.
- **Play Sound With Banner** starts on. Incoming break banners and their sounds are muted during combat. **Preview Banner** lets you try both on your own screen.
- **Where It's Active** lets you choose **Open World**, **Dungeons**, and **Raids**. All three start on. Break alerts stay quiet while solo and in battlegrounds.
- **Enable HoldThePull** starts on. If you turn it off mid-break, your group can still hear when that break ends.

## Make the chat lines yours

- **Group Chat Line** edits the words after the fixed `Hold the pull.` prefix. The default line is `Hold the pull. Eating or drinking.` An empty box leaves just the opening and any time estimate.
- On upgrade, “Hold the pull—Quick drink.” and “Hold the pullQuick drink.” both become “Hold the pull. Quick drink.” If your old message repeats the opening, the upgrade keeps it once.
- **Done Chat Line** starts as `Done eating/drinking.`
- **Interrupted Chat Line** starts as `Break interrupted, back in the fight.`
- Press Enter or click away to save. In combat, changes take effect after combat ends or you reload.
- Hover over a long break message to see what fits in chat. Your full wording stays in Settings.
- Outside combat, **Reset** restores the default for that line. Leaving the Done or Interrupted chat line blank also restores its default.

## Shortcuts and extras

- `/htp` and `/holdthepull` both open Settings. Add `help` to list commands, `test` to preview the banner, `toggle` to toggle new alerts, or `whatsnew` to read the update notes.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Find the addon compartment under the minimap's day/night icon. Left-click either shortcut for Settings. Right-click to toggle new alerts.
- **Show What's New** starts on and opens unread notes after an update. A fresh install skips the pop-up.
- **Thank Buffers** starts off. Turn it on to try `/thank` when another player buffs you, even when you're solo. It skips nearby auras, totem buffs, and battlegrounds.
- If Thank Buffers gets an error, it can try again the next time that player buffs you.
- Thank Buffers can look up the caster when a buff doesn't name the player directly. It needs the caster's full name to try `/thank`.

## See your Fortitude on raid-style frames

Version 1.2.0 removes the addon's Fortitude icon. To see your own Fortitude, open **Edit Mode** > **Cooldown Settings** > **Group Buffs**. Right-click Fortitude under **Not Displayed** and move it to **Group Frame Buffs**.

## Get started

1. Install **HoldThePull** for WoW Forever in the CurseForge app.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## Preview

![Illustration of Elowen's break banner above the party chat line](https://raw.githubusercontent.com/javiergusart/hold-the-pull/06c4d33985b3bcc946967a84ddc9029ae6b930ed/docs/images/hold-the-pull-preview.png)

*The illustration uses AI-assisted art and a simplified game interface.*

## Feedback, credits, and license

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
