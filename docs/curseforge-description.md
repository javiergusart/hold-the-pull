![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/2ce0fb49a3d3b9a0de70a68fa0ba5a8c5d597099/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink and when your break ends. Your group can read the chat alerts without the addon. Players with the addon can also see your banner.

## Break alerts

- **Announce When Eating** and **Announce When Drinking** announce food and drinks the addon recognizes. Both start on.
- Drink alerts default to below 60% mana. They can still appear if WoW hides your mana. Set **Only Announce Below Mana %** to 0% to disable them.
- **Only When Low on a Key Heal** starts off. Choose a **Key Heal** first. Turn this on to announce drinks only when you lack the mana or other resource to cast it.
- **Include Time to Full** starts on. Chat shows an estimate only if it's ready when the message goes out, it fits and your food or drink can get you to full.
- **Announce When Done** starts on. Done posts when your food or drink runs out or you stand up.
- **Announce When Interrupted** starts on. It tells your group when combat interrupts your break.

## Chat and banners

![A banner asks the group to wait. Party chat shows when a break starts, ends or gets interrupted.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/2ce0fb49a3d3b9a0de70a68fa0ba5a8c5d597099/docs/images/hold-the-pull-chat.png)

- **Party Chat Line** and **Raid Chat in Raids** start on. Alerts use your regular group chat, or instance chat if you have no regular group.
- **Raid Warning When Lead or Assist** starts off. When you lead or assist a regular raid, a raid warning replaces both raid chat and the banner at the start of your break.
- **Send Banner to Group** and **Show Banners From Others** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular group.
- **Show My Own Banner** starts on. In a regular party, you see your own break banner when **Send Banner to Group** is on. Turn off **Show My Own Banner** to hide it and mute its sound just for you.
- Break banners start with "Hold the pull," followed by your name, "is eating/drinking" and any time estimate.
- **Banner Countdown** shows the estimated wait when available. The number stays the same. **Play Sound With Banner** plays a sound for new break banners. Both start on.
- Click **Test** next to **Preview Banner** to see your banner.
- **Where It's Active** lets you pick **Open World**, **Dungeons** and **Raids**. All three start on. Break alerts stay quiet when you're solo or in a battleground.

## Make the chat lines yours

- **Group Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.` Any time estimate still appears.
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`

Press Enter to save. Outside combat, **Reset** restores that line's default.

When you update, chat lines that match an old default switch to the new wording.

## Shortcuts and extras

![Type /htp or /holdthepull to choose when to announce breaks, show banners and check mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/2ce0fb49a3d3b9a0de70a68fa0ba5a8c5d597099/docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner.
- **Enable HoldThePull** starts on. `/htp toggle` turns new alerts on or off. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle new alerts. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. After an update, the notes appear outside combat and instances. Read them any time with `/htp whatsnew`.
- **Thank Buffers** starts off. It tries to `/thank` players who buff you, even solo. It skips buffs shorter than 30 seconds and waits five minutes before thanking the same player again. It doesn't send thanks in battlegrounds. It skips buffs like those from nearby auras, totems and battle standards.
- Under **Thank Buffers**, use **Where It's Active** to choose **Dungeons**, **Raids** and **Open World**. All three start checked. These choices don't affect break alerts.

## Get started

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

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
- Tank & Healer Marks leaves existing marks alone. The tooltip shows your chosen markers.
- Upgrading from a 0% mana cutoff keeps drink announcements off.

See the [changelog](https://github.com/javiergusart/hold-the-pull/blob/main/CHANGELOG.md) for all changes.

## Feedback, credits, and license

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
