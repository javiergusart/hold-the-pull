# Changelog

## v1.3.0

### Breaks and chat

- If combat starts during an announced break, Interrupted goes out once. If chat is locked, the message is skipped.
- Chat messages and banners no longer show a countdown.
- Drink announcements no longer depend on your mana percentage or a Key Heal.
- If you set the old 'Only Announce Below Mana %' slider to 0% in 1.2.2, drinking announcements stay off after the update.
- Raid groups now use regular raid chat instead of raid warnings, and banners work there just like in a party.
- You can mute your own banner sound separately from other players' banners. The preview follows Play Sound for My Banner even when Show My Own Banner is off.

### Out of Mana

- Turn on Enable Out of Mana Alerts to tell your group when a spell fails for lack of mana. Choose Any Spell or require that you also lack mana for a specific spell and rank.
- Your spell choice is shared by all your characters. If this character hasn't learned it, mana alerts stay quiet until you pick another spell.
- You get one alert until you drink or start a new fight. If chat is locked, the alert waits until combat ends and checks your chosen spell again.
- Choose where mana alerts run. Dungeons and World start on for new users. Raids start off.

### Settings

- Settings are now grouped by feature, with plain explanations for each option.
- Breaks and banners, mana alerts and Thank Buffers each have their own Use In settings.
- You can edit all four chat lines whenever Party Chat or Raid Chat is on.
- Thank Buffers now skips Battle Shout.
- Tank & Healer Marks starts off. Turn it on to see an icon for every assigned tank and healer on visible party frames shown in the raid-frame style.
- Left-click to request a mark, even in combat. If allowed, it replaces a different mark. Outside combat, a left-click hides the icon unless Keep Icons Showing is on.
- Hold the Pull waits until combat ends to show, hide or update party icons after role or group changes.
- Outside combat, right-click and choose Hide this icon or Hide all icons. Your choice lasts until you leave the group completely, even if someone else leaves or roles change.
- Type /htp marks to hide all party icons, or to bring them back if none are showing. In combat, you'll see a reminder to try again after the fight. Bring Back Hidden Icons in Settings also restores them.
- Show Icons on Raid Frames adds an icon for every assigned tank and healer in a raid. Clicking a raid icon does nothing.
- The README and CurseForge page have a new guide to what Hold the Pull can do in WoW Forever.

## v1.2.2

### Improved

- Thank Buffers skips buffs that last less than 30 seconds.
- It waits until you finish casting or channeling and spaces out thanks to different players.
- Done now posts when your mana fills or your drink or food runs out, even if you stay seated.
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
