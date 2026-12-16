![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/9efd1e050454b79ee07e8ce57b7373601830e5ca/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink, finish a break, get interrupted or run out of mana. Everyone in your group can read chat. Only players with Hold the Pull can see banners.

## Break alerts

Under **Breaks**, use **Enable Breaks** for group chat. Choose where to post under **Works In**. **Dungeons**, **Raids** and **Open World** start on. The addon stays quiet about breaks when you're solo or in a battleground.

- **Announce When Eating or Drinking** tells your group when you start a meal the addon recognizes between fights. If you set **Only Announce Below Mana %** to 0%, the new switch follows your old eating setting. Otherwise, it stays on if either announcement was on.
- **Announce When Done** posts when your food or drink runs out or you move away.
- **Announce When Interrupted** posts once when combat interrupts your break. If the game blocks chat, the addon skips this message.

All three start on. Done and Interrupted only post for breaks you announced in chat.

## Out of Mana

If your class uses mana, turn on **Announce When Out of Mana** under **Breaks**. Your group gets a chat message when a spell fails for lack of mana. The **Out of mana** banner works even with this message off.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Turn on **Announce When Out of Mana** to choose a **Mana Check Spell**. You'll get an alert only if you also lack mana for that spell. The choice still applies to banners if you turn chat back off.
- **Highest Rank** follows trained ranks. Pick a specific rank to keep checking it.
- Your spell choice is shared by all your characters. **Previous spell unavailable** means this character can't use the saved spell or rank. Learn it, pick another spell or choose **Any Spell** to get alerts.
- After a mana alert, you won't send another until you drink or start a new fight. You won't send one while dead or a ghost. Dying cancels a waiting alert.
- Mana chat starts off and uses **Works In** under **Breaks**. If you had mana chat on, each place you muted stays muted until you change that location. Changing **Enable Breaks** or **Announce When Out of Mana** clears all old mana mutes.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/cd9e17e3107c6ffea5c1430c4849d859a0e20a14/docs/images/hold-the-pull-chat.png)

Group chat goes to your regular group, or to instance chat if that's your only group. Old party and raid chat mutes stay in place until you change **Enable Breaks**, change a **Breaks** location or reset.

Banners look like raid warnings, but the addon never sends a raid warning. Only players with Hold the Pull see them. Banners follow your game's surname setting.

| Banner | When it appears | Example |
| --- | --- | --- |
| Hold the pull | You start eating or drinking between fights. | Hold the pull, Elowen is eating/drinking. |
| Done | Your food or drink runs out or you move away. | Elowen is done eating/drinking, ready. |
| Interrupted | A fight cuts your break short. | Elowen's break was interrupted, back in the fight. |
| Out of mana | A spell fails because you lack mana. | Elowen is out of mana. |

**Enable Banners** works only in a party or raid, even with group chat off. It has its own **Works In** settings. Choose which of the four banners you want under each switch. All start on.

- **See my own banners** shows your alerts on your screen, even if you share nothing.
- **Share my banners with my group** sends your alerts to other players with Hold the Pull. Inside an instance, your instance group gets them if you have one. Otherwise, they go to your regular group.
- **See my group's banners** shows alerts other players share with you.

Under **Banner sounds**, turn sound on or off for each type. This applies to your banners and your group's. Only **Hold the pull** starts with sound on. If you muted your own or your group's banners before updating, that mute applies only to **Hold the pull** until you change its sound setting or reset.

Click **Preview Banner** for a sample only you can see. It uses the **Hold the pull** sound setting, even solo, paused or with banners off. The preview waits until combat ends.

### During a fight

You can share and see banners in ordinary fights. Your own banners appear right away. Forever blocked automatic party messages in seven 5-player dungeon boss fights. Interrupted and Out of mana banners may arrive after the fight. Raid boss fights haven't been tested.

- When chat reopens, the addon retries **Hold the pull** only if you're still on break. It skips any **Done** message or shared **Done** banner it couldn't send when the break ended.
- The addon skips blocked **Interrupted** chat. The **Out of Mana** message waits for chat to reopen. You must still be alive and in the same group. If you picked a spell, you must still lack mana for it.

## Make the chat lines yours

Under **Breaks**, turn on an announcement to edit its chat line. Eating and drinking share one line. Your edits don't change banners.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter to save. Edits made during a fight take effect after combat. Outside combat, **Reset** restores just that line.

The addon updates the old defaults for **Break Chat Line** and **Done Chat Line** once. If you type the old wording back in, it stays.

## Tank & Healer Markers

Under **Extras**, **Enable Tank & Healer Markers** starts off. If you use raid frames for your party, turn it on to see an icon beside the health bar of every assigned tank and healer. Tanks get a square and healers get a triangle. You can change both icons in Settings.

The icons show assigned roles. They can't tell you which marks are already on players. You choose who to mark by clicking. If roles change during a fight, the icons update afterward.

- Left-click an icon to ask the game to mark that player, even during a fight. If the game allows it, the new mark replaces a different one. Outside combat, the icon disappears after you click unless **Always Show Markers on Frames** is on.
- Between fights, right-click an icon and choose **Hide this icon** or **Hide all icons**. The icons stay hidden even if someone else leaves or changes roles. Leaving the group completely or reloading your interface clears your choices.
- Where markers are on, type `/htp marks` to hide all party icons. If none are showing, it brings them back. During a fight, you'll see a reminder to try again afterward. To restore all hidden icons between fights, click **Show** beside **Bring Back Hidden Markers on Frames** in Settings.
- In a raid group, icons for assigned tanks and healers are for display only. Clicking them does nothing. **Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Shortcuts and extras

![Settings with all features turned on. Mana chat, thanks and markers start off.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/919f8579a26ef41985c9d83252a611276f93eda3/docs/images/hold-the-pull-settings.png)

*These are the main settings in 1.3.0, shown with every feature turned on.*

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
- **Finishing a break.** Hold the Pull treats your break as over when your food or drink runs out or you move away. A buff hidden during a fight doesn't tell the addon that your meal ended.
- **Group chat.** Everyone in your group can read your messages, even without Hold the Pull. The addon can't confirm delivery.
- **Banners.** Only players with Hold the Pull see these alerts. They look like raid warnings. Each player chooses which banners to see, share and hear.
- **Combat.** You can send and receive banners during ordinary fights. You see your own banners right away, even when the game blocks sending.
- **Dungeon and raid bosses.** Forever blocked automatic party messages in seven 5-player dungeon boss fights. The addon skips blocked Done messages, shared Done banners and Interrupted chat. Raid boss fights haven't been tested.
- **Mana.** The game reports "Not enough mana" even in a fight. It hides your current mana and health, so the addon can't tell when either bar fills.
- **When chat reopens.** The addon retries blocked mana chat if you're alive, still in the same group and still eligible. If you picked a spell, you must still lack mana for it.
- **Tank & Healer Markers.** Icons show assigned roles. Left-click a party icon to ask for a mark, even in a fight. The addon can't tell whether it landed. Icons update after combat. Raid icons only show roles.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. After a fight it checks the buffs you still have.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when your menus are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** Updates keep your saved choices, including muted chat. Outside combat, the reset at the bottom restores the defaults and resumes the addon. Your minimap button stays in place.

## What's new

Version 1.3.0 · **New**

- In a party or raid, you can use chat, banners or both.
- Hold the pull shows who starts eating or drinking. Done tells you who's ready. Interrupted means a fight cut the break short.
- Out of mana shows whose spell failed for lack of mana. For a chat message too, turn on Announce When Out of Mana under Breaks.
- Any Spell listens for the game's 'Not enough mana' message. Pick a spell and rank to warn only when you also lack mana for that spell.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- Mana chat starts off and uses the locations you choose under Breaks.
- Choose which banners you see for yourself, share with your group or see from others. All four start on for each choice.
- Banners use your surname setting.
- Under Banner sounds, only Hold the pull starts with sound on. Your old mutes carry over.

**Improved**

- Break messages now post right away without the one-second wait.
- Your group gets one mana alert until you drink or start a new fight.
- If the game blocks a mana message, the addon waits for chat to reopen in the same group. Dying cancels the alert. If you picked a spell, you must still lack mana for it.
- Raid Warning When Lead or Assist is gone. Banners look like raid warnings. Only players with Hold the Pull see them. Everyone can read group chat.
- You can share and see banners during ordinary fights. Your own banners appear right away.
- Forever blocked automatic party messages in seven 5-player dungeon boss fights. The addon skips blocked Done messages and shared Done banners. Raid boss fights haven't been tested.
- Banner Countdown is gone. Break banners now show who is eating or drinking without a timer.
- Include Time to Full is gone. Your break message no longer estimates how long you'll need.
- Announce When Eating or Drinking replaces two switches. If either was on, the new switch is on for both.
- Only Announce Below Mana % is gone. If you set it to 0%, the new switch follows your old eating setting.
- Only When Low on a Key Heal is gone. Drink announcements no longer check whether you can cast a spell.
- Mana Check Spell replaces Key Heal for mana alerts. Your saved spell carries over. None Selected becomes Any Spell.
- Settings now fit on one scrolling page under General and Extras.
- Use /htp toggle or right-click the minimap button to pause or resume. Breaks you already announced can still send a final message.
- Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own Works In settings.
- Breaks and Banners start on in all three locations. You can turn either one off without changing the other.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group where you allow them.
- Old chat mutes carry over until you change Enable Breaks or a Breaks location. Changing a location also clears its old mana mute.
- Group Chat Line is now Break Chat Line.
- Turn on an announcement to edit its chat line. Eating and drinking share the same line.
- Between fights, click Reset Hold the Pull to Default Settings at the bottom of Settings. This also resets your chat lines and spell choice.
- The README and CurseForge page explain what Hold the Pull can do in WoW Forever.

**Fixed**

- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Announce When Done tells your group when your meal ends or you move away. It no longer waits for full mana, which the game hides.
- If a fight starts during a break you announced in chat, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Preview Banner shows a sample only to you. It uses the Hold the pull sound setting even when you hide your own banners.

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
