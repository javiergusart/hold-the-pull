# Changelog

## v1.3.0

- This is a big update! I've spent a lot of time ironing out the details. To everyone who's downloaded HoldThePull so far, thank you so much for your support. Feedback is always appreciated.

### New

- Type /htp to open HoldThePull. Choose Breaks, Banners, Thank Buffers or Tank & Healer Markers in the list on the left. Each has its own page.
- On each feature page, check the places you want in the Works In row. Dungeons, Raids and Open World sit side by side. Breaks and Banners start on in all three places.
- In a party or raid, you can use chat, banners or both. Everyone can read group chat. Only players with HoldThePull see banners.
- The Banners page lists four events on the left. Read across each row to choose which banners you see for yourself, share with your group or see from others.
- Use the switches above the first three columns to turn a whole column on or off. All three switches and their boxes start on.
- In the Banner sounds column, turn sound on or off for each event. Only the 'Hold the pull' row starts with sound on. Your old mutes carry over.
- Hold the pull shows who starts eating or drinking. Done tells you who's ready. Interrupted means a fight cut the break short.
- Out of mana shows whose spell failed for lack of mana. To post in chat too, turn on Announce When Out of Mana under Breaks. It starts off and uses the Breaks locations.
- Any Spell listens for the game's 'Not enough mana' message. Choose a Mana Check Spell and rank to get alerts only when you also lack mana for that spell.
- Your characters share one spell choice. If you see Previous spell unavailable, learn that spell or pick another option to get mana alerts.
- If you use raid frames for your party, turn on Enable Tank & Healer Markers. Tanks get a square and healers get a triangle. You can change both icons. Markers start off.
- Left-click a party icon to request a mark, even during a fight. If the game allows it, the new mark replaces the old one.
- Outside combat, the icon hides after a left-click unless Always Show Markers on Frames is on.
- Between fights, right-click to hide one or all party icons until you leave the group or reload your interface.
- Between fights, use /htp marks where markers are on. It hides all party icons or brings them back if none are showing. Click Show on the Tank & Healer Markers page to restore them all.
- If roles or party members change during a fight, the icons update afterward. In a raid group, icons for assigned tanks and healers are for display only.

### Improved

- The main HoldThePull page lets you choose whether to show What's New, the minimap button and the addon compartment shortcut. Between fights, click Reset HoldThePull to Default Settings to reset the whole addon.
- The full reset now asks you to confirm. Reset restores all defaults, including chat lines and your spell choice, and resumes the addon. Click Cancel or press Escape to keep your settings.
- Chat notices only you can see now start with 'HoldThePull:' in gold. The message is salmon. When you resume, you'll see 'HoldThePull: Back on.'
- Use /htp toggle or right-click the minimap button to pause or resume. Breaks you already announced can still send a final message.
- The minimap and addon compartment tooltips now explain what a right-click turns on or off.
- Break messages now post right away without the one-second wait.
- Announce When Eating or Drinking replaces two switches. If you set Only Announce Below Mana % to 0%, the new switch follows your old eating setting. Otherwise, it stays on if either switch was on.
- Only Announce Below Mana % and Only When Low on a Key Heal are gone. Drink announcements no longer depend on how much mana you have or whether you can cast a spell.
- Group Chat Line is now Break Chat Line. Turn on an announcement to edit its chat line. Eating and drinking share the same line.
- Party Chat Line and Raid Chat in Raids are gone. Enable Breaks sends messages to your group in the places you choose.
- Old chat mutes carry over until you change Enable Breaks or a Breaks location. Changing a location also clears its old mana mute.
- Mana Check Spell replaces Key Heal for mana alerts. Your saved spell carries over. None Selected becomes Any Spell.
- Your group gets one mana alert until you drink or start a new fight.
- If the game blocks a mana message, the addon waits for chat to reopen in the same group. Dying cancels the alert. If you picked a spell, you must still lack mana for it.
- Raid Warning When Lead or Assist is gone. Banners look like raid warnings and follow your game's surname setting.
- Banner Countdown and Include Time to Full are gone. Break banners show who's eating or drinking without a timer. Chat no longer estimates how long you'll need.
- You can share and see banners during ordinary fights. Your own banners appear right away.
- Forever blocked automatic party messages in seven 5-player dungeon boss fights. The addon skips blocked Done messages and shared Done banners. Raid boss fights haven't been tested.
- On tall raid-style party frames, the marker now sits just below the role icon to leave more room for the player's name.
- Thank Buffers is now Enable Thank Buffers. It works solo or grouped, skips Battle Shout and checks the buffs you still have after a fight.
- The README and CurseForge page explain which alerts HoldThePull can send in WoW Forever and when the game can block them.

### Fixed

- You can read the full Announce When Eating or Drinking label. Checkboxes sit to the left of their labels, with chat lines and spell choices underneath.
- When you reopen Settings, the chat fields reset their alignment to the left. Break Chat Line reserves space for the fixed opening.
- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Announce When Done tells your group when your meal ends or you move away. It no longer waits for full mana, which the game hides.
- If a fight starts during a break you announced in chat, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Rejoining the same party no longer sends alerts you had turned off when the break ended. This applies to Done chat and the Done and Interrupted banners.
- Preview Banner shows a sample only to you. It uses the HoldThePull sound setting even when you hide your own banners.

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
