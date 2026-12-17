![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/9efd1e050454b79ee07e8ce57b7373601830e5ca/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink, finish a break, get interrupted or run out of mana. Everyone in your group can read chat. Only players with Hold the Pull can see banners.

**Upgrading to 1.3.0? Copy your custom chat lines before you update.** The new layout resets everyone's settings to the defaults once per account, including your minimap button position. Type `/htp` to set up your alerts again. Changes you make in 1.3.0 stay saved.

## Break alerts

Break and mana alerts work in a party or raid. They stay quiet when you're solo or in a battleground.

Type `/htp` and select **Breaks** under **HoldThePull**. **Enable Breaks** controls group chat and starts on. Use **Works In** to choose where to post.

- **Announce When Eating or Drinking** tells your group when you start a meal the addon recognizes between fights. Your mana level doesn't matter.
- **Announce When Done** posts when your food or drink runs out or you move away, even if you still need mana.
- **Announce When Interrupted** posts once when combat interrupts your break. **Done** won't follow.

All three start on. **Done** and **Interrupted** only post in chat if you announced the break there. If your break ends while you're out of the group, rejoining won't send a late alert.

## Out of Mana

If your class uses mana, the **Out of mana** banner appears when a spell fails for lack of mana, even in a fight. The banner starts on and the chat message starts off.

For group chat, turn on **Announce When Out of Mana** under **Breaks**. It uses the same **Works In** choices as break chat.

On the **Breaks** page, **Mana Check Spell** applies to chat and banners. You can change it even with **Enable Breaks** off.

- **Any Spell** is the default. The game's "Not enough mana" message triggers the alert.
- Pick a spell to limit alerts to times when you also lack mana for that spell.
- **Highest Rank** follows new ranks as you learn them. Pick a specific rank to keep checking it.
- Your spell choice is shared by all your characters. **Previous spell unavailable** means this character can't use the saved spell or rank. Learn it, pick another spell or choose **Any Spell** to get alerts.

After a mana alert, you won't send another until you drink or start a new fight. You won't send one while dead or a ghost.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/cd9e17e3107c6ffea5c1430c4849d859a0e20a14/docs/images/hold-the-pull-chat.png)

Chat messages go to your regular party or raid, or to instance chat if that's your only group. Everyone there can read them, even without Hold the Pull.

Banners look like raid warnings, but the addon never sends a raid warning. Only players with Hold the Pull see them. Banners follow your game's surname setting.

| Banner | When it appears | Example |
| --- | --- | --- |
| Hold the pull | You start eating or drinking between fights. | Hold the pull, Elowen is eating/drinking. |
| Done | Your food or drink runs out or you move away. | Elowen is done eating/drinking, ready. |
| Interrupted | A fight cuts your break short. | Elowen's break was interrupted, back in the fight. |
| Out of mana | A spell fails because you lack mana. | Elowen is out of mana. |

**Enable Banners** starts on and works in a party or raid even with **Enable Breaks** off. The **Banners** page has its own **Works In** row, so you can choose different places for chat and banners.

Find the event on the left and check the boxes you want in its row. The first three boxes in each row start checked. You can share **Done** or **Interrupted** even if you don't share **Hold the pull**.

- **Show to me** displays your own banners right away, even in combat or with sharing off. Your **Hold the pull** banner disappears when you finish your break or a fight cuts it short. Leaving the group or dying clears it too. Pausing clears it if the addon hasn't sent it to your group yet.
- **Send to group** shares your banners with other players who use Hold the Pull. Inside an instance, your instance group gets them if you have one. Otherwise, they go to your regular group.
- **Show from group** displays banners other players share with you. When a player's **Done** or **Interrupted** banner arrives, it clears their **Hold the pull** banner.
- **Sound** applies to both your banners and your group's. Only **Hold the pull** starts with sound on.

Click **Preview Banner** for a sample only you can see. It uses the **Hold the pull** banner sound setting, even solo, paused or with banners off. During a fight, you'll see a reminder to try again afterward.

### During a fight

In ordinary fights, group chat messages and shared banners go out right away. During a dungeon or raid boss fight, Forever may block both until the boss dies. You still see your own banners right away.

- The addon skips blocked **Done** and **Interrupted** messages and shared banners. It won't send them later.
- When the block ends, the addon retries **Hold the pull** only if you're still eating or drinking.
- **Out of mana** goes to the same group only if you still lack mana for your chosen spell. With **Any Spell**, the addon uses a spell from your spellbook to check whether you're still under about 30% mana. If it can't find a suitable spell, it skips the alert. Drinking, dying, leaving the group or starting another fight cancels it.

If a blocked alert never goes out in chat or as a shared banner, you get one private chat notice. It starts with `HoldThePull:` in gold and can appear even while Forever blocks group messages. There's no notice if either goes out later.

`HoldThePull: Your Out of mana warning was blocked and didn't go out.`

## Make the chat lines yours

On the **Breaks** page, turn on **Enable Breaks** and the announcement you want to edit. Change the chat line below it. Eating and drinking share one line. Your edits don't change banners.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` The opening words `Hold the pull` stay fixed. Edit the rest or clear it to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter to save. If your break line is too long, the tooltip shows how much your group will see. Edits made during a fight take effect after combat. Between fights, click **Reset** beside a chat line to restore just that line without a confirmation.

## Thank Buffers

**Enable Thank Buffers** starts off. Turn it on and choose locations under **Works In**. Solo or grouped, the addon tries to `/thank` players who give you new buffs.

If you're fighting, casting or channeling, the addon waits until you finish. It skips the thank if it can't identify the player or none of their new buffs are still active.

The addon skips buffs under 30 seconds, Battle Shout and most buffs you get just by standing nearby. It spaces thanks at least a second apart and waits five minutes before thanking the same player again.

## Tank & Healer Markers

**Enable Tank & Healer Markers** starts off. Turn it on to see a square for each assigned tank and a triangle for each assigned healer. Use **Tank Marker** and **Healer Marker** to change the icons. They show assigned roles, even if a player has a different mark.

**In a party**, use raid frames to see the markers just below the role icons at any frame size. They stay visible up close and update during a fight when someone joins, changes roles or moves in the party list. You can click them only between fights.

- Left-click an icon to ask the game to mark that player. If the game allows it, the new mark replaces a different one. The icon hides after you click unless **Always Show Markers on Frames** is on. The addon can't tell whether the mark took effect.
- Right-click an icon and choose **Hide this icon** or **Hide all icons**. The icons stay hidden even if someone else leaves or changes roles. Leaving the group completely or reloading your interface clears your choices.
- Type `/htp marks` to hide all party icons or bring them back if none are showing. This works only where you've enabled markers. During a fight, you'll see a reminder to try again afterward.
- To restore all hidden party icons between fights, click **Show** beside **Bring Back Hidden Markers on Frames** on the **Tank & Healer Markers** page.

**In a raid**, icons follow players as they change places during a fight. You can't click raid icons. **Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Settings and shortcuts

![Settings with all features turned on. Mana chat, thanks and markers start off.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/919f8579a26ef41985c9d83252a611276f93eda3/docs/images/hold-the-pull-settings.png)

*This illustration shows every feature turned on. Mana chat, thanks and markers start off. In 1.3.0, Thank Buffers and Tank & Healer Markers each have their own page.*

Type `/htp` or `/holdthepull` to open the main **HoldThePull** page. Choose **Breaks**, **Banners**, **Thank Buffers** or **Tank & Healer Markers** from the list on the left. Each feature has its own **Works In** row. **Dungeons**, **Raids** and **Open World** all start checked. None of these features run in battlegrounds.

- `/htp help` lists the commands. `/htp test` previews the banner between fights. In combat, it asks you to try again afterward. Requests to open Settings or use `/htp toggle` wait until the fight ends.
- `/htp toggle` pauses or resumes alerts, banners, thanks and markers together. If you already announced a break in chat, **Announce When Done** and **Announce When Interrupted** can still send a final chat line while paused.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click either shortcut for Settings or right-click to pause or resume. In combat, both actions wait until the fight ends. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. On a fresh install, the notes stay closed. After an update, they appear in the open world between fights with Settings and the game menu closed. Turning this off skips the current update. Read the notes any time with `/htp whatsnew`.

Only you see chat notices with the gold `HoldThePull:` prefix and salmon text. When you resume, you'll see `HoldThePull: Back on.`

### Reset all settings

Between fights, open the main **HoldThePull** page and click **Reset HoldThePull to Default Settings**.

If a fight starts while you're deciding, you can still confirm the reset after the fight.

- Click **Reset** between fights to restore all defaults, including your chat lines, spell and marker choices. This discards drafts, cancels any pending mana alert and resumes the addon. Your minimap button stays in place.
- Click **Cancel** or press Escape to keep your settings.

## Get started

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. Between fights, type `/htp test` to preview your banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Where it works.** Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own **Works In** settings. All four stay off in battlegrounds.
- **Food and drink.** Between fights, Hold the Pull can tell your party or raid when you start a food or drink it recognizes. It stays quiet when you're solo.
- **Finishing a break.** Your break ends when your food or drink runs out or you move away. The addon doesn't wait for your health or mana bar to fill.
- **Group chat.** Everyone in your group can read your messages, even without Hold the Pull. The addon can't confirm delivery.
- **Banners.** Only players with Hold the Pull see these alerts. They look like raid warnings. Each player chooses which banners to see, share and hear.
- **Combat.** In ordinary fights, chat messages and shared banners go out right away. You see your own banners right away, even when the game blocks sending.
- **Dungeon and raid bosses.** Forever can block group chat and shared banners until the boss dies. Hold the Pull skips blocked **Done** and **Interrupted** alerts. If a blocked alert never goes out, only you see a line in chat naming it.
- **Mana.** A spell has to fail for lack of mana to trigger an alert. Picking a **Mana Check Spell** adds a second check. You must also lack mana for that spell.
- **When chat reopens.** The addon retries Hold the pull only if you're still eating or drinking. It sends Out of mana only if you still lack mana for your chosen spell. With Any Spell, it sends the alert only if you're still under about 30% mana.
- **Tank & Healer Markers.** Icons show assigned roles. Party icons update during combat. Between fights, left-click a party icon to ask for a mark. The addon can't tell whether it landed. Raid icons only show roles.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. It skips the thank if none of that player's new buffs are left.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when your menus are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** The one-time reset when you upgrade to 1.3.0 includes your minimap button position. A manual reset on the main **HoldThePull** page leaves the button in place.

## What's new

Version 1.3.0 · This is a big update! I've spent a lot of time ironing out the details. To everyone who's downloaded HoldThePull so far, thank you so much for your support. Feedback is always appreciated.

**New**

- When you first load 1.3.0, HoldThePull resets all your settings for the new layout. This happens once per account. Your edited chat lines, spell choice, banner sounds and minimap button position return to their defaults. Break chat and banners turn back on. If you paused the addon, it resumes. HoldThePull saves changes you make in 1.3.0.
- Type /htp to open HoldThePull. Choose Breaks, Banners, Thank Buffers or Tank & Healer Markers in the list on the left. Each has its own page.
- Each feature now has a Works In row with Dungeons, Raids and Open World side by side. All three start checked.
- Search Settings for a feature to find its Works In row. Searching for Banners also brings up the whole table.
- Enable Breaks controls group chat. Enable Banners works separately, even with chat off. Both start on. Break and mana alerts stay quiet when you're solo or in a battleground.
- Everyone in your party or raid can read group chat. Only players with HoldThePull see banners. You can now see your own banners in both parties and raids without sharing them.
- The Banners page lists four events on the left. Read across each row to choose which banners you see for yourself, share with your group or see from others.
- The first three boxes in each row start checked.
- The Sound column replaces Play Sound With Banner. Check the events you want to hear. Each choice covers your banners and your group's. Only 'Hold the pull' starts with sound on.
- Players on 1.2.2 can still see your Hold the pull banner. Update to 1.3.0 to see all four banners with names.
- Hold the pull still shows who starts eating or drinking. Your Hold the pull banner disappears when you finish your break or a fight cuts it short. Leaving the group or dying clears it too. Pausing clears it if the addon hasn't sent it to your group yet. Done now names the player who finished and clears their Hold the pull banner. You can see Done alongside their chat line and share it without sharing Hold the pull.
- When a fight cuts a break short, Interrupted now tells you whose break ended. Before, the start banner just disappeared.
- If a spell fails for lack of mana, the new Out of mana banner shows who needs a drink, even during a fight. The banner starts on. Its chat line starts off and says 'Out of mana, need a drink.'
- On a class that uses mana, turn on Announce When Out of Mana under Breaks to edit the new Out of Mana Chat Line. You can pick a Mana Check Spell for banners even with chat off.
- Any Spell listens for the game's 'Not enough mana' message. Choose a Mana Check Spell and rank to get alerts only when you also lack mana for that spell.
- Highest Rank follows new ranks as you learn them. Pick a specific rank to keep checking just that one.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- After a mana alert, you won't send another until you drink or start a new fight.
- When chat reopens, your group gets the blocked Out of mana message or banner only if you still lack mana for your chosen spell. With Any Spell, it sends the alert only if you're still under about 30% mana. Dying or leaving the group cancels the alert.
- If Forever blocks a group announcement and it never goes out, you get one private chat notice naming it. There's no notice if the chat line or shared banner goes out, even later.

**Improved**

- Show What's New, Show Minimap Button and Show in Addon Compartment now share the main HoldThePull page. Between fights, click Reset HoldThePull to Default Settings for a full reset.
- HoldThePull now asks you to confirm a manual reset of all settings. Reset restores all defaults, including chat lines and your spell choice, and resumes the addon. It keeps your minimap button in place. Click Cancel or press Escape to keep your settings.
- Chat notices only you can see now start with 'HoldThePull:' in gold. The message is salmon. When you resume, you'll see 'HoldThePull: Back on.'
- The Enable HoldThePull checkbox is gone. Use /htp toggle or right-click the minimap button or addon compartment shortcut to pause or resume breaks, banners, thanks and markers.
- Pausing now tells you that breaks you already announced can still send a final message. The minimap and addon compartment tooltips explain what a right-click turns on or off.
- The /htp help list now includes /htp marks. It explains that /htp and /htp toggle wait until combat ends. If you use /htp test or Preview Banner in combat, you'll see a reminder to try again afterward. You can still use /htp whatsnew during a fight.
- When you start eating or drinking between fights, chat and banners no longer wait up to a second for a time estimate.
- Announce When Eating or Drinking replaces two switches.
- All three break announcements start on. You can turn off Done and Interrupted separately.
- Only Announce Below Mana % and Only When Low on a Key Heal are gone. Drink announcements no longer depend on how much mana you have or whether you can cast a spell.
- Group Chat Line is now Break Chat Line. Eating and drinking still share one line. The opening words 'Hold the pull' stay fixed. The three default break messages haven't changed.
- Each chat line now sits under its announcement. Turn the announcement on to edit the line. Reset beside it still restores just that line between fights.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group in the places you choose.
- Your messages still go to your regular party or raid, or to instance chat if that's your only group. Inside an instance, shared banners go to your instance group if you have one.
- Mana Check Spell replaces Key Heal and defaults to Any Spell.
- Raid Warning When Lead or Assist is gone. Leaders and assistants now use raid chat like everyone else. Banners look like raid warnings, but the addon never sends a raid warning.
- Banners follow your game's surname setting. The addon doesn't add your name to chat, and editing your chat lines doesn't change banners.
- Banner Countdown and Include Time to Full are gone. Break banners show who's eating or drinking without a timer. Chat no longer estimates how long you'll need.
- In ordinary fights, chat messages and shared banners go out right away. Your own banners appear right away, even when the game blocks sending.
- If Forever blocks sending during a dungeon or raid boss fight, your group may have to wait until the boss dies.
- The addon retries Hold the pull only while you're still on break. It skips blocked Done and Interrupted messages and their shared banners.
- The AddOns list now mentions mana alerts, chat and banners. The README and CurseForge page show all four alerts and explain when the game can block them.

**Fixed**

- You can read the full Announce When Eating or Drinking label. Checkboxes sit to the left of their labels, with chat lines and spell choices underneath.
- When you reopen Settings, the chat fields reset their alignment to the left. Break Chat Line reserves space for the fixed opening.
- If you scroll through chat lines during a fight, each box shows its own text or draft. Your edits still take effect after combat.
- Announce When Done tells your group when your meal ends or you move away, even if your mana isn't full. It still works if you stay seated, without the extra one-second wait.
- Done and Interrupted only post in chat for breaks you announced there. You can still see and share banners without sending a chat line.
- If combat cuts your break short, the addon tries to post Interrupted once when the fight starts, without waiting for the food or drink buff to disappear. It skips blocked chat and won't also send Done.
- If your break ends while you're away, you and your group won't get a late Done message or banner when you rejoin. Interrupted banners won't show up later if you rejoin, die or reload your interface. Done chat and the Done and Interrupted banners stay quiet if you had them off when the break ended.
- Preview Banner replaces the Test button. It shows a sample only to you, even solo, paused or with banners off. It uses the Hold the pull banner sound setting even when you hide your own banners.

**Extras**

- If you use raid frames for your party, turn on Enable Tank & Healer Markers. Tanks get a square and healers get a triangle. You can change both icons. Markers start off.
- The party marker now sits just below the role icon on every frame size. It stays visible when you get close to a party member. It shows their role even if they have a different mark.
- Party markers used to update only after a fight. Now they follow tanks and healers during the fight, even when someone joins, changes roles or moves in the party list. Click to mark between fights.
- Left-click a party icon to request a mark. If the game allows it, the new mark replaces the old one. Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.
- Between fights, right-click to hide one or all party icons until you leave the group or reload your interface.
- Between fights, /htp marks hides all party icons or brings them back if none are showing. It leaves hidden icons alone where markers are off. Click Show on the Tank & Healer Markers page to restore them all.
- In a raid group, icons for assigned tanks and healers are for display only.
- Thank Buffers is now Enable Thank Buffers. It still starts off. You can now choose where to use /thank, solo or grouped. It skips Battle Shout and only thanks players whose new buffs are still active.
- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon. It waits until it can tell who gave you a new buff.

See the [changelog](https://github.com/javiergusart/hold-the-pull/blob/main/CHANGELOG.md) for all changes.

## Feedback, credits, and license

Thanks for playing! Share feedback or report a bug in the [CurseForge comments](https://www.curseforge.com/wow/addons/hold-the-pull) or on [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues).

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
