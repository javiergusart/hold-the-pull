![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/9efd1e050454b79ee07e8ce57b7373601830e5ca/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink, finish a break, get interrupted or run out of mana. Everyone in your group can read chat. Only players with Hold the Pull can see banners.

## Break alerts

Type `/htp` and select **Breaks** under **HoldThePull**. Use **Enable Breaks** for group chat. In the **Works In** row, choose where to post. **Dungeons**, **Raids** and **Open World** all start on. The addon stays quiet about breaks when you're solo or in a battleground.

- **Announce When Eating or Drinking** tells your group when you start a meal the addon recognizes between fights. If you set **Only Announce Below Mana %** to 0%, the new switch follows your old eating setting. Otherwise, it stays on if either announcement was on.
- **Announce When Done** posts when your food or drink runs out or you move away, even if you still need mana. If chat is blocked, the addon skips this message.
- **Announce When Interrupted** posts once when combat interrupts your break. If the game blocks chat, the addon skips this message.

All three start on. Done and Interrupted only post for breaks you announced in chat.

## Out of Mana

If your class uses mana, turn on **Announce When Out of Mana** under **Breaks**. Your group gets a chat message when a spell fails for lack of mana, even in a fight. The **Out of mana** banner works even with this message off.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Choose a **Mana Check Spell** under **Breaks**, even if you only use banners. You'll get an alert only if you also lack mana for that spell.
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

**Enable Banners** works only in a party or raid, even with group chat off. The **Banners** page has its own **Works In** row. When you upgrade from 1.2.2, both **Breaks** and **Banners** keep the places you chose under **Where It's Active**. You can then change them separately.

Find the event on the left and check the boxes you want in its row. The first three boxes in each row start checked. If you turned off **Send Banner to Group** or **Show Banners From Others** in 1.2.2, those boxes stay unchecked until you pick a banner in that column.

- **Show to me** displays your own banners right away, even in combat or with sharing off. Your **Hold the pull** banner disappears when you finish your break or a fight cuts it short. Leaving the group or dying clears it too. Pausing clears it if the addon hasn't sent it to your group yet.
- **Send to group** shares your banners with other players who use Hold the Pull. Inside an instance, your instance group gets them if you have one. Otherwise, they go to your regular group.
- **Show from group** displays banners other players share with you. When someone's **Done** arrives, their **Hold the pull** banner disappears.
- **Sound** applies to both your banners and your group's. Only **Hold the pull** starts with sound on. If you muted your own or your group's banners before updating, that mute applies only to **Hold the pull** until you change its sound setting or reset.

Click **Preview Banner** for a sample only you can see. It uses the **Hold the pull** banner sound setting, even solo, paused or with banners off. During a fight, you'll see a reminder to try again afterward.

### During a fight

In ordinary fights, group chat messages and shared banners go out right away. Your own banners appear right away, too. If Forever blocks sending during a dungeon or raid boss fight, your group may have to wait until the boss dies.

- When chat reopens, the addon retries **Hold the pull** only if you're still on break. It skips any **Done** message or shared **Done** banner it couldn't send when the break ended.
- The addon skips blocked **Interrupted** chat messages and shared banners.
- **Out of mana** goes to the same group only if you still need mana. When chat reopens, the addon checks whether you still lack mana for your chosen spell. With **Any Spell**, it sends the alert only if you're still under about 30% mana. If it can't find a suitable spell to check, it skips the alert. Dying or leaving the group cancels the alert.

If Forever blocks **Hold the pull**, **Done**, **Interrupted** or **Out of mana** and it never goes out, you get one chat notice. Only you see it. There's no notice if the chat line or shared banner goes out, even later.

`HoldThePull: Your Out of mana warning was blocked and didn't go out.`

## Make the chat lines yours

On the **Breaks** page, turn on an announcement to edit the chat line below it. Eating and drinking share one line. Your edits don't change banners.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter to save. Edits made during a fight take effect after combat. Between fights, click **Reset** beside a chat line to restore that line without a confirmation.

The addon updates the old defaults for **Break Chat Line** and **Done Chat Line** once. If you type the old wording back in, it stays.

## Thank Buffers

**Enable Thank Buffers** starts off. On the **Thank Buffers** page, turn it on and choose where it works. Solo or grouped, the addon tries to `/thank` players who give you new buffs. It waits until you finish fighting or casting. It skips the thank if none of that player's new buffs are left.

The addon skips buffs under 30 seconds, Battle Shout and most buffs you get just by standing nearby. It waits five minutes before thanking the same player again.

## Tank & Healer Markers

**Enable Tank & Healer Markers** starts off. If you use raid frames for your party, turn it on to see a square for each assigned tank and a triangle for each assigned healer. The marker sits just below the role icon on every frame size and stays visible when you get close to a party member. You can change both icons on the **Tank & Healer Markers** page.

The icons show assigned roles. They can't tell you which marks are already on players. Party icons update during a fight when someone joins, changes roles or moves in the party list.

- Between fights, left-click an icon to ask the game to mark that player. If the game allows it, the new mark replaces a different one. Outside combat, the icon disappears after you click unless **Always Show Markers on Frames** is on.
- Between fights, right-click an icon and choose **Hide this icon** or **Hide all icons**. The icons stay hidden even if someone else leaves or changes roles. Leaving the group completely or reloading your interface clears your choices.
- Where markers are on, type `/htp marks` to hide all party icons. If none are showing, it brings them back. During a fight, you'll see a reminder to try again afterward. To restore all hidden icons between fights, click **Show** beside **Bring Back Hidden Markers on Frames** on the **Tank & Healer Markers** page.
- In a raid group, icons for assigned tanks and healers are for display only. Clicking them does nothing. **Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Settings and shortcuts

![Settings with all features turned on. Mana chat, thanks and markers start off.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/919f8579a26ef41985c9d83252a611276f93eda3/docs/images/hold-the-pull-settings.png)

*This illustration shows every feature turned on. Mana chat, thanks and markers start off. In 1.3.0, Thank Buffers and Tank & Healer Markers each have their own page.*

Type `/htp` or `/holdthepull` to open the main **HoldThePull** page. Choose **Breaks**, **Banners**, **Thank Buffers** or **Tank & Healer Markers** from the list on the left. Each page has its own **Works In** row with **Dungeons**, **Raids** and **Open World** side by side.

- `/htp help` lists the commands. `/htp test` previews the banner between fights. In combat, it asks you to try again afterward. Requests to open Settings or use `/htp toggle` wait until the fight ends.
- `/htp toggle` replaces the **Enable HoldThePull** checkbox. It pauses or resumes alerts, banners, thanks and marks together. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle alerts, banners, thanks and marks. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. After an update, the notes appear in the open world between fights with Settings and the game menu closed. Turning this off skips the current update. Read the notes any time with `/htp whatsnew`.

Only you see chat notices with the gold `HoldThePull:` prefix and salmon text. If you use `/htp marks` between fights while the addon is paused, you'll see `HoldThePull: Type /htp toggle to resume first.` When you resume, you'll see `HoldThePull: Back on.`

### Reset all settings

Between fights, open the main **HoldThePull** page and click **Reset HoldThePull to Default Settings**.

> Are you sure you want to reset all HoldThePull settings? Your chat lines and spell choice will return to their defaults. HoldThePull will resume.

- Click **Reset** to restore all defaults, including your chat lines, spell and marker choices. This also discards drafts, clears old mutes and resumes the addon. Your minimap button stays in place.
- Click **Cancel** or press Escape to keep your settings.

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
- **Combat.** In ordinary fights, chat messages and shared banners go out right away. You see your own banners right away, even when the game blocks sending.
- **Dungeon and raid bosses.** Forever blocked automatic party messages in seven 5-player dungeon boss fights. The addon skips blocked Done and Interrupted chat messages and shared banners. Raid boss fights haven't been tested.
- **Mana.** The game reports "Not enough mana" even in a fight. It hides your current mana and health, so the addon can't tell when either bar fills.
- **When chat reopens.** The addon retries Hold the pull only if you're still eating or drinking. It sends Out of mana only if you still lack mana for your chosen spell. With Any Spell, it sends the alert only if you're still under about 30% mana.
- **Tank & Healer Markers.** Icons show assigned roles. Party icons update during combat. Between fights, left-click a party icon to ask for a mark. The addon can't tell whether it landed. Raid icons only show roles.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. It skips the thank if none of that player's new buffs are left.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when your menus are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** Updates keep your saved choices, including muted chat. Between fights, you can confirm a full reset on the main **HoldThePull** page. This restores the defaults and resumes the addon. Your minimap button stays in place.

## What's new

Version 1.3.0 · This is a big update! I've spent a lot of time ironing out the details. To everyone who's downloaded HoldThePull so far, thank you so much for your support. Feedback is always appreciated.

**New**

- Type /htp to open HoldThePull. Choose Breaks, Banners, Thank Buffers or Tank & Healer Markers in the list on the left. Each has its own page.
- Each feature now has a Works In row with Dungeons, Raids and Open World side by side. All three start checked. If you used Where It's Active, Breaks and Banners each keep your choices.
- Search Settings for a feature to find its Works In row. Searching for Banners also brings up the whole table.
- Enable Breaks controls group chat. Enable Banners works separately, even with chat off. Both start on. Break and mana alerts stay quiet when you're solo or in a battleground.
- Everyone in your party or raid can read group chat. Only players with HoldThePull see banners. You can now see your own banners in both parties and raids without sharing them.
- The Banners page lists four events on the left. Read across each row to choose which banners you see for yourself, share with your group or see from others.
- The first three boxes in each row start checked. If you turned off Send Banner to Group or Show Banners From Others, that column stays off until you pick a banner.
- The Sound column replaces Play Sound With Banner. Check the events you want to hear. Each choice covers your banners and your group's. Only 'Hold the pull' starts with sound on. Your old mute carries over.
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
- The full reset now asks you to confirm. Reset restores all defaults, including chat lines and your spell choice, and resumes the addon. It keeps your minimap button in place. Click Cancel or press Escape to keep your settings.
- Chat notices only you can see now start with 'HoldThePull:' in gold. The message is salmon. When you resume, you'll see 'HoldThePull: Back on.'
- The Enable HoldThePull checkbox is gone. Use /htp toggle or right-click the minimap button or addon compartment shortcut to pause or resume breaks, banners, thanks and markers. If the addon was off, it stays paused.
- Pausing now tells you that breaks you already announced can still send a final message. The minimap and addon compartment tooltips explain what a right-click turns on or off.
- The /htp help list now includes /htp marks. It explains that /htp and /htp toggle wait until combat ends. If you use /htp test or Preview Banner in combat, you'll see a reminder to try again afterward. You can still use /htp whatsnew during a fight.
- When you start eating or drinking between fights, chat and banners no longer wait up to a second for a time estimate.
- Announce When Eating or Drinking replaces two switches. If you set Only Announce Below Mana % to 0%, the new switch follows your old eating setting. Otherwise, it stays on if either switch was on.
- All three break announcements start on. Your saved Done and Interrupted choices carry over. You can still switch off either final message without muting the other.
- Only Announce Below Mana % and Only When Low on a Key Heal are gone. Drink announcements no longer depend on how much mana you have or whether you can cast a spell.
- Group Chat Line is now Break Chat Line. Eating and drinking still share one line. The opening words 'Hold the pull' stay fixed. Your edits carry over and the three default break messages haven't changed.
- Each chat line now sits under its announcement. Turn the announcement on to edit the line. Reset beside it still restores just that line between fights.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group in the places you choose.
- Old party and raid chat mutes carry over until you change Enable Breaks, change a Breaks location or reset the addon. Changing a location also clears its old mana mute.
- Your messages still go to your regular party or raid, or to instance chat if that's your only group. Inside an instance, shared banners go to your instance group if you have one.
- Mana Check Spell replaces Key Heal. Your saved spell carries over at its highest rank. None Selected becomes Any Spell.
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

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
