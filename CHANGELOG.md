# Changelog

## v1.3.0

- This is a big update! I've spent a lot of time ironing out the details. To everyone who's downloaded HoldThePull so far, thank you so much for your support. Feedback is always appreciated.

### New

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

### Improved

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

### Fixed

- You can read the full Announce When Eating or Drinking label. Checkboxes sit to the left of their labels, with chat lines and spell choices underneath.
- When you reopen Settings, the chat fields reset their alignment to the left. Break Chat Line reserves space for the fixed opening.
- If you scroll through chat lines during a fight, each box shows its own text or draft. Your edits still take effect after combat.
- Announce When Done tells your group when your meal ends or you move away, even if your mana isn't full. It still works if you stay seated, without the extra one-second wait.
- Done and Interrupted only post in chat for breaks you announced there. You can still see and share banners without sending a chat line.
- If combat cuts your break short, the addon tries to post Interrupted once when the fight starts, without waiting for the food or drink buff to disappear. It skips blocked chat and won't also send Done.
- If your break ends while you're away, you and your group won't get a late Done message or banner when you rejoin. Interrupted banners won't show up later if you rejoin, die or reload your interface. Done chat and the Done and Interrupted banners stay quiet if you had them off when the break ended.
- Preview Banner replaces the Test button. It shows a sample only to you, even solo, paused or with banners off. It uses the Hold the pull banner sound setting even when you hide your own banners.

### Extras

- If you use raid frames for your party, turn on Enable Tank & Healer Markers. Tanks get a square and healers get a triangle. You can change both icons. Markers start off.
- The party marker now sits just below the role icon on every frame size. It stays visible when you get close to a party member. It shows their role even if they have a different mark.
- Party markers used to update only after a fight. Now they follow tanks and healers during the fight, even when someone joins, changes roles or moves in the party list. Click to mark between fights.
- Left-click a party icon to request a mark. If the game allows it, the new mark replaces the old one. Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.
- Between fights, right-click to hide one or all party icons until you leave the group or reload your interface.
- Between fights, /htp marks hides all party icons or brings them back if none are showing. It leaves hidden icons alone where markers are off. Click Show on the Tank & Healer Markers page to restore them all.
- In a raid group, icons for assigned tanks and healers are for display only.
- Thank Buffers is now Enable Thank Buffers. It still starts off. You can now choose where to use /thank, solo or grouped. It skips Battle Shout and only thanks players whose new buffs are still active.
- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon. It waits until it can tell who gave you a new buff.

## v1.2.2

### Improved

- Thank Buffers skips buffs that last less than 30 seconds.
- It waits until you finish casting or channeling and spaces out thanks to different players.
- Your done message posts when your drink or food runs out, even if you stay seated.
- Interrupted now posts whenever combat ends your break, never while you're still eating or drinking.

### Fixed

- After combat, Thank Buffers checks for buffs that are still active, even in longer fights.
- You no longer thank someone again just because the same buff is still active.
- If What's New opens automatically, it closes when you open Settings or the game menu.
- A delayed Done message no longer appears during your next break.

## v1.2.1

### New

- Group Chat Line now starts with "Hold the pull" and you edit the words after it.

### Improved

- Group Chat Line now defaults to "Hold the pull, eating/drinking."
- Clear the words after the opening to send "Hold the pull."
- Done Chat Line now defaults to "Done eating/drinking, ready."
- Break banners now start with "Hold the pull," followed by your name, "is eating/drinking" and any time estimate.
- The AddOns list, minimap and addon compartment have a new blue flask icon.

### Fixed

- When you update, chat lines that match an old default switch to the new wording.
- Done no longer posts while you're dead or a ghost. After a full refill, it checks that your mana or health is still full before posting.

## v1.2.0

### New

- Turn Announce When Interrupted on or off separately from Announce When Done.
- When you upgrade, Announce When Interrupted starts with the same setting as Announce When Done. Both are on for new installs.

### Improved

- Your break message now starts with "Hold the pull." Edit the words after it in Group Chat Line. The default is "Hold the pull. Eating or drinking."
- Settings and /htp help use clearer wording. The Show in Addon Compartment tooltip tells you where to find the shortcut.

### Fixed

- If you wrote your own break message before 1.2.0, the upgrade removes repeated "Hold the pull" openings it finds. You can edit the remaining words in Group Chat Line.
- Players in your group who use Hold the Pull can now see your break banner when WoW allows addon messages.
- If WoW asks Hold the Pull to slow down, it can try to send your break banner once more about a second later.
- If a fight starts during a break you've announced, your group can see your Interrupted Chat Line the first time you move or start casting during that fight. Food and drink spells don't count. If your break ends without either action, the message stays quiet.
- If WoW blocks your Interrupted Chat Line, your group won't see it after the fight.
- With Send Banner to Group on, you see your own banner when you announce a break in a regular party.
- If your food or drink would wear off too soon to fill your health or mana, Include Time to Full leaves the estimate out of your break message.

### Extras

- Removed Show Fortitude Icon. To see your own Fortitude on raid-style frames, open Cooldown Settings in Edit Mode. On the Group Buffs tab, right-click Fortitude under Not Displayed and move it to Group Frame Buffs.
- The Thank Buffers tooltip puts the battleground reminder before the list of buffs it ignores.
- If an automatic /thank gives an error, Thank Buffers can try again the next time that player buffs you.
- Thank Buffers can still try to thank a player if the buff doesn't show who cast it.
- Thank Buffers needs the player's first and last name to try a /thank. Players who share a first name have separate cooldowns.

## v1.1.0

- Added a separate chat message for breaks that end in combat. Players could edit both the normal and interrupted messages.
- Added What's New and improved how the addon follows breaks through combat, group changes and UI reloads.
- Improved banner delivery, estimates, minimap shortcuts and Thank Buffers. Added the Fortitude icon that was later removed in 1.2.0.

[Full 1.1.0 release notes](https://github.com/javiergusart/hold-the-pull/blob/v1.1.0/CHANGELOG.md#v110)

## v1.0.0 — 5 December 2026

First public release for WoW Forever.

- Announced food and drink breaks in group chat, with optional raid warnings, banners, time estimates and a message when the break ended.
- Added mana and zone settings, minimap and addon compartment shortcuts, and the optional Thank Buffers emote.

[Full 1.0.0 release notes](https://github.com/javiergusart/hold-the-pull/blob/v1.0.0/CHANGELOG.md)
