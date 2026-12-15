![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/9efd1e050454b79ee07e8ce57b7373601830e5ca/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink and when your break ends. Your group can read the chat alerts without the addon. Players with the addon can also see your banner.

## Break alerts

- Between fights, **Announce When Eating** and **Announce When Drinking** tell your party or raid when you start a meal the addon recognizes. Both start on. If you set the old 'Only Announce Below Mana %' slider to 0% in 1.2.2, drinking announcements stay off after the update.
- **Announce When Done** starts on. It tells your group when your food or drink runs out or you move away. If your group got only a banner, this switch allows a silent finish banner instead of chat.
- **Announce When Interrupted** starts on. It tells your group when combat interrupts your break. If you announced the break in chat, the addon tries once when the fight starts. If the game blocks chat then, it skips the message.
- **Enable Breaks** controls break messages and mana alerts. Under **Works In**, **Dungeons**, **Raids** and **Open World** start on. Break alerts stay quiet when you're solo or in a battleground.

## Out of Mana

Under **Breaks**, turn on **Announce When Out of Mana** to tell your party or raid when a spell fails for lack of mana, even during a fight. This alert uses group chat only and works on classes that use mana.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Choose a **Mana Check Spell** to warn only if you also lack mana for that spell. **Highest Rank** follows trained ranks. Pick a specific rank to keep checking it.
- Your spell choice is shared by all your characters. **Previous spell unavailable** means this character can't use the saved spell or rank. Learn it, pick another spell or choose **Any Spell** to get alerts.
- Once the alert goes out, it stays quiet until you drink or start a new fight. You won't send an alert while dead or a ghost. Dying cancels a waiting alert. If the game blocks chat during a fight, Hold the Pull tries again afterward with the same group. If you chose a spell, you must still lack mana for it.
- Mana alerts start off and use **Works In** under **Breaks**. If you had alerts on before the update, each place you muted stays muted until you change that location under **Breaks**. Changing **Enable Breaks** or **Announce When Out of Mana** clears all old mana mutes.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/a0b49f4f5b7a4eab003bc6ca34f86569f98def3b/docs/images/hold-the-pull-chat.png)

We removed Raid Warning because the game doesn't tell the addon whether the warning reached your raid. Sending a banner as well could show the same break twice.

- Messages go to your regular group, or to instance chat if that's your only group. Party or raid chat you muted stays muted until you change **Enable Breaks**, change a **Breaks** location or reset.
- **Enable Banners** has its own **Works In** settings. When **Enable Breaks** is off, banners still use your saved Drinking, Eating and Done choices. Turn Breaks on to change those choices.
- **Send My Banner to Group** and **Show Others' Banners** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular group. During a fight, the addon skips new break banners from other players.
- **Show My Own Banner** starts on. In any group, you can see your own banner even when you send no banner or chat message.
- **Show My Own Banner** and **Show Others' Banners** each have a **Play Sound** switch. Both start on and inherit your old sound choice on upgrade. Turn on the matching display switch to change its sound. Banners at the end of a break are silent.
- Click **Preview Banner** to see a sample even when you're solo, paused or have banners off. It uses your own banner sound setting and sends nothing to the group. In a fight, the preview waits until combat ends.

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

The icons show assigned roles. They can't tell you which marks are already on players. You choose who to mark by clicking. If roles change during a fight, the icons update afterward.

- Left-click an icon to ask the game to mark that player, even during a fight. If the game allows it, the new mark replaces a different one. Outside combat, the icon disappears after you click unless **Always Show Markers on Frames** is on.
- Between fights, right-click an icon and choose **Hide this icon** or **Hide all icons**. The icons stay hidden even if someone else leaves or changes roles. Leaving the group completely or reloading your interface clears your choices.
- Where markers are on, type `/htp marks` to hide all party icons. If none are showing, it brings them back. During a fight, you'll see a reminder to try again afterward. To restore all hidden icons between fights, click **Show** beside **Bring Back Hidden Markers on Frames** in Settings.
- In a raid group, icons for assigned tanks and healers are for display only. Clicking them does nothing. **Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Shortcuts and extras

![Settings preview with all features turned on. Mana alerts, thanks and markers start off.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/a0b49f4f5b7a4eab003bc6ca34f86569f98def3b/docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner. During combat, requests to open Settings, preview a banner or use `/htp toggle` wait until the fight ends.
- `/htp toggle` pauses or resumes alerts, banners, thanks and marks together. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle alerts, banners, thanks and marks. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. After an update, the notes appear in the open world between fights with Settings and the game menu closed. Turning this off skips the current update. Read the notes any time with `/htp whatsnew`.
- **Enable Thank Buffers** starts off. Solo or grouped, it tries to `/thank` players for new buffs in the places you choose. It waits until you finish fighting or casting. It skips buffs under 30 seconds, Battle Shout and most buffs you get just by standing nearby. It waits five minutes before thanking the same player again.
- Outside combat, click **Reset Hold the Pull to Default Settings** at the bottom of Settings. It restores all switches, chat lines, spell and marker choices, clears old mutes and resumes the addon. Your minimap button stays in place.

## Get started

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Dungeons, raids and the world.** The game identifies your location. Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own **Works In** settings. All stay off in battlegrounds.
- **Food and drink.** Between fights, Hold the Pull can tell your party or raid when you start a food or drink it recognizes. It stays quiet when you're solo.
- **Finishing a break.** With **Announce When Done** on, your group hears when your meal ends or you move away. A buff the game hides during a fight doesn't tell the addon that your meal ended.
- **Combat.** If a fight starts during a break you announced in chat, **Announce When Interrupted** sends one message if the game allows it. You can still send a mana alert in the same fight.
- **Dungeon bosses.** In tests, the game allowed party chat against ordinary enemies and blocked it during seven boss fights. If the game blocks chat, Hold the Pull skips the interrupted message and saves an eligible mana alert for after the fight.
- **Mana.** The game reports “Not enough mana” even in a fight. **Announce When Out of Mana** uses group chat only. The game hides your current mana and health, so the addon can't tell when either bar fills.
- **After combat.** When chat reopens, Hold the Pull tries your mana alert once more if you're alive, still in the same group and still eligible for alerts. If you picked a spell, you must still lack mana for it.
- **Group chat.** Your group can read your messages without the addon. Hold the Pull can't confirm delivery or predict when the game will block chat in raids or the open world.
- **Banners.** You can see your own break banner in a group even with break chat off. Other players need Hold the Pull to see it. During a fight, the addon skips new break banners and waits to show a matching finish banner.
- **Tank & Healer Markers.** Icons show assigned roles. Left-click a party icon to ask for a mark, even in a fight. The addon can't tell whether it landed. Icons update after combat. Raid icons only show roles.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. After a fight it checks the buffs you still have.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when your menus are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** Updates keep your saved choices, including muted chat. Outside combat, the reset at the bottom restores the defaults and resumes the addon. Your minimap button stays in place.

## What's new

Version 1.3.0 · **New**

- Turn on Announce When Out of Mana under Breaks to tell your group in chat when a spell fails for lack of mana, even during a fight.
- Any Spell listens for the game's 'Not enough mana' message. Pick a spell and rank to warn only when you also lack mana for that spell.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- Mana alerts start off and use the locations you choose under Breaks.
- In any group, you can see your own banner even when you send no banner or chat message.
- Play Sound With Banner is now two Play Sound switches, one for your banner and one for others' banners. Both keep your old setting.

**Improved**

- Break messages now post right away without the one-second wait.
- Your group gets one mana alert until you drink or start a new fight.
- If the game blocks chat during a fight, the addon tries again afterward with the same group. Dying cancels the alert. If you picked a spell, you must still lack mana for it.
- Raid Warning When Lead or Assist is gone. Use Enable Breaks for chat and Send My Banner to Group for banners.
- Banner Countdown is gone. Break banners now show who is eating or drinking without a timer.
- Include Time to Full is gone. Your break message no longer estimates how long you'll need.
- Only Announce Below Mana % is gone. Announce When Drinking now covers every drink the addon recognizes.
- Only When Low on a Key Heal is gone. Drink announcements no longer check whether you can cast a spell.
- Mana Check Spell replaces Key Heal for mana alerts. Your saved spell carries over. None Selected becomes Any Spell.
- Settings now fit on one scrolling page under General and Extras.
- Use /htp toggle or right-click the minimap button to pause or resume. Breaks you already announced can still send a final message.
- Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own Works In settings.
- Breaks and Banners start on in all three locations. With Breaks off, banners still use your Drinking, Eating and Done choices.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group where you allow them.
- Old chat mutes carry over until you change Enable Breaks or a Breaks location. Changing a location also clears its old mana mute.
- Group Chat Line is now Break Chat Line.
- Send Banner to Group is now Send My Banner to Group.
- Show Banners From Others is now Show Others' Banners.
- Turn on an announcement to edit its chat line. Eating and drinking share the same line.
- Between fights, click Reset Hold the Pull to Default Settings at the bottom of Settings. This also resets your chat lines and spell choice.
- The README and CurseForge page explain what Hold the Pull can do in WoW Forever.

**Fixed**

- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Announce When Done tells your group when your meal ends or you move away. It no longer waits for full mana, which the game hides.
- If a fight starts during a break you announced in chat, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Drinking announcements stay off if you set Only Announce Below Mana % to 0% in 1.2.2.
- Preview Banner shows a sample only to you. It uses your own sound setting even when Show My Own Banner is off.

**Extras**

- Thank Buffers is now Enable Thank Buffers. It works solo or grouped and checks the buffs you still have after a fight.
- Thank Buffers skips Battle Shout.
- Under Extras, turn on Enable Tank & Healer Markers to see role icons if you use raid frames for your party. It starts off.
- Left-click a party icon to request a mark, even during a fight. If the game allows it, the new mark replaces the old one.
- Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.
- Between fights, right-click to hide one or all icons until you leave the group or reload your interface.
- Between fights, use /htp marks where markers are on. It hides all party icons or brings them back if none are showing. Click Show in Settings to restore them all.
- Party icons update after the fight if roles or group members change during combat.
- In a raid, icons for assigned tanks and healers are for display only.
- The minimap and addon compartment tooltips now explain what a right-click turns on or off.

See the [changelog](https://github.com/javiergusart/hold-the-pull/blob/main/CHANGELOG.md) for all changes.

## Feedback, credits, and license

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
