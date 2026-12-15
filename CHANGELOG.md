# Changelog

## v1.3.0

### New

- Turn on Announce When Out of Mana under Breaks to tell your group when a spell fails for lack of mana.
- Any Spell listens for the game's 'Not enough mana' message. Pick a spell and rank to warn only when you also lack mana for that spell.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- Mana alerts start off and use the locations you choose under Breaks.
- In any group, you can see your own banner even when you send no banner or chat message.
- Play Sound With Banner is now two Play Sound switches, one for your banner and one for others' banners. Both keep your old setting.

### Improved

- Break messages now post right away without the one-second wait.
- Your group gets one mana alert until you drink or start a new fight.
- If the game blocks chat during a fight, the alert waits for your group chat to reopen after combat. Dying cancels it. If you picked a spell, you must still lack mana for it.
- Raid Warning When Lead or Assist is gone. Use Enable Breaks for chat and Send My Banner to Group for banners.
- Banner Countdown is gone. Break banners now show who is eating or drinking without a timer.
- Include Time to Full is gone. Your break message no longer estimates how long you'll need.
- Only Announce Below Mana % is gone. Announce When Drinking now covers every drink the addon recognizes.
- Only When Low on a Key Heal is gone. Drink announcements no longer check whether you can cast a spell.
- Mana Check Spell replaces Key Heal for mana alerts. Your saved spell carries over. None Selected becomes Any Spell.
- Settings now fit on one scrolling page under General and Extras.
- Use /htp toggle or right-click the minimap button to pause or resume alerts, banners, thanks and marks.
- Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own Works In settings.
- Enable Breaks and Enable Banners work independently. Both start on in Dungeons, Raids and Open World.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group where you allow them.
- Old chat mutes carry over. If you had mana alerts on, your muted locations carry over too. Change them under Breaks or reset.
- Group Chat Line is now Break Chat Line.
- Send Banner to Group is now Send My Banner to Group.
- Show Banners From Others is now Show Others' Banners.
- Turn on an announcement to edit its chat line. Eating and drinking share the same line.
- Reset Hold the Pull to Default Settings is at the bottom of the page. It also resets chat lines and spell choice.
- The README and CurseForge page explain what Hold the Pull can do in WoW Forever.

### Fixed

- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Your done message posts when your food or drink ends. It no longer waits for full mana, which Forever hides from addons.
- If a fight starts during an announced break, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Drinking announcements stay off if you set Only Announce Below Mana % to 0% in 1.2.2.
- Preview Banner shows a sample only to you. It uses your own sound setting even when Show My Own Banner is off.

### Extras

- Thank Buffers is now Enable Thank Buffers. It has its own section and location settings.
- Thank Buffers skips Battle Shout.
- Under Extras, turn on Enable Tank & Healer Markers to see role icons if you use raid frames for your party. It starts off.
- Left-click a party icon to mark that player, even in combat. If the game allows it, the new mark replaces any previous one.
- Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.
- Outside combat, right-click to hide one icon or all of them until you leave the group.
- Type /htp marks outside combat to hide all party icons or bring them back. You can also click Show beside Bring Back Hidden Markers on Frames in Settings.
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
