# Changelog

## v1.3.0

### New

- In a party or raid, you can use chat, banners or both.
- Hold the pull shows who starts eating or drinking. Done tells you who's ready. Interrupted means a fight cut the break short.
- Out of mana shows whose spell failed for lack of mana. For a chat message too, turn on Announce When Out of Mana under Breaks.
- Any Spell listens for the game's 'Not enough mana' message. Pick a spell and rank to warn only when you also lack mana for that spell.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- Mana chat starts off and uses the locations you choose under Breaks.
- Choose which banners you see for yourself, share with your group or see from others. All four start on for each choice.
- Banners use your surname setting.
- Under Banner sounds, only Hold the pull starts with sound on. Your old mutes carry over.

### Improved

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

### Fixed

- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Announce When Done tells your group when your meal ends or you move away. It no longer waits for full mana, which the game hides.
- If a fight starts during a break you announced in chat, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Preview Banner shows a sample only to you. It uses the Hold the pull sound setting even when you hide your own banners.

### Extras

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
- Players in your Dungeon Finder group who use Hold the Pull can now see your break banner when WoW allows addon messages.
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
