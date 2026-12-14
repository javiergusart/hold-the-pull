![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/2ce0fb49a3d3b9a0de70a68fa0ba5a8c5d597099/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink and when your break ends. Your group can read the chat alerts without the addon. Players with the addon can also see your banner.

## Break alerts

- **Announce When Eating** and **Announce When Drinking** announce food and drinks the addon recognizes. Both start on. If you set the old mana cutoff to 0%, drinking stays off after the update.
- **Announce When Done** starts on. It tells your group when your food or drink runs out or you move away.
- **Announce When Interrupted** starts on. It tells your group when combat interrupts your break. The message goes out once as you enter combat. If chat is locked, the addon skips it.
- **Use In (Breaks and Banners)** controls break messages and the banners you send and receive. **Dungeons**, **Raids** and **World** start on. Break alerts stay quiet when you're solo or in a battleground.

## Out of Mana

Turn on **Enable** under **Out of Mana** to tell your group when a spell fails for lack of mana. This optional alert works on mana-using classes, independently of break announcements.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Choose a **Mana Check Spell** to warn only if you also lack mana for that spell. **Highest Rank** follows trained ranks. Pick a specific rank to keep checking it.
- Your spell choice is shared by all your characters. If this character hasn't learned it, mana alerts stay quiet until you pick another spell.
- Once the alert goes out, it stays quiet until you drink or start a new fight. If combat blocks chat, **Any Spell** sends once after the fight. For a chosen spell, you must still lack mana for it.
- **Use In (Out of Mana)** starts with **Dungeons** and **World** on and **Raids** off. On upgrade, existing mana alerts keep your previous locations.

## Chat and banners

![A banner asks the group to wait. Party chat shows when a break starts, ends or gets interrupted.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/2ce0fb49a3d3b9a0de70a68fa0ba5a8c5d597099/docs/images/hold-the-pull-chat.png)

- **Party Chat** and **Raid** control all four chat lines. Both start on. Messages go to your regular group, or to instance chat if that's your only group.
- **Send Banner to Group** and **Show Others' Banners** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular group.
- **Show My Own Banner** starts on. In a regular party, you see your own break banner when **Send Banner to Group** is on. Turn off **Show My Own Banner** to hide it and mute its sound just for you.
- **Play Sound for My Banner** and **Play Sound for Others' Banners** let you mute either sound separately. Both start on and inherit your old sound choice on upgrade.
- Click **Test** next to **Preview Banner** to see your banner. **Play Sound for My Banner** controls the preview sound even when your own banner is hidden.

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

![Type /htp or /holdthepull to choose when to announce breaks, show banners and check mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/2ce0fb49a3d3b9a0de70a68fa0ba5a8c5d597099/docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner.
- **Enable Hold the Pull** starts on. `/htp toggle` turns new alerts on or off. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle new alerts. Reload your UI after hiding the compartment shortcut.
- **What's New** starts on. After an update, the notes appear outside combat and instances. Read them any time with `/htp whatsnew`.
- **Thank Buffers** starts off. It tries to `/thank` players who buff you, even solo. It skips short buffs, Battle Shout and most nearby auras. It waits five minutes before thanking the same player again. **Use In (Thank Buffers)** starts on for dungeons, raids and the world. Thanks stay off in battlegrounds.

## Get started

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Dungeons, raids and the world.** The game identifies your location. Breaks and banners share **Use In** settings. Mana alerts and thanks each have their own. All stay off in battlegrounds.
- **Food and drink.** The addon can see your buffs between fights. Combat can hide them, so a missing buff doesn't prove your break ended.
- **Combat.** The game reports when a fight starts. During an announced break, the addon sends Interrupted once if chat is open. Out of Mana can also post.
- **Dungeon bosses.** Party chat worked against ordinary enemies but locked on seven tested bosses. When chat locks, the addon skips Interrupted and delays the mana alert.
- **Mana.** The game reports "Not enough mana" but always hides your current mana. The addon can't warn at a percentage or predict when you'll be full.
- **After combat.** When chat reopens, **Any Spell** sends a missed mana alert once. For a chosen spell, the game must still report too little mana.
- **Group chat.** Group members can read chat without the addon, but the addon can't confirm delivery or predict chat locks in raids or the world. Banners need Hold the Pull on both sides.
- **Marks.** The addon sees assigned roles but can't read existing marks. You can left-click a party icon mid-fight. The addon waits until combat ends to show, hide or move icons. Raid icons are for display only.
- **Thank Buffers** can identify the caster outside combat, even when you're solo. Combat hides the caster. Afterward it checks remaining buffs and skips anyone it can't identify.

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

See the [changelog](https://github.com/javiergusart/hold-the-pull/blob/main/CHANGELOG.md) for all changes.

## Feedback, credits, and license

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
