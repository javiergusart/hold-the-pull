# Changelog

## v1.2.0

### New

- Turn Announce When Interrupted on or off separately from Announce When Done.
- On upgrade, Announce When Interrupted starts with your Announce When Done setting. Both start on for new installs.

### Improved

- Your break message now starts with “Hold the pull.” Edit the words after it in Group Chat Line. The default is “Hold the pull. Eating or drinking.”
- Settings and slash help use clearer wording. The Show in Addon Compartment tooltip tells you where to find the shortcut.

### Fixed

- On upgrade, “Hold the pull—Quick drink.” and “Hold the pullQuick drink.” both become “Hold the pull. Quick drink.” If your old message repeats the opening, the upgrade keeps it once.
- Groupmates in dungeon finder groups can now see your break banner when WoW allows addon messages.
- If WoW asks the addon to slow down, it can try sending your break banner once more about a second later.
- If a fight starts during your break, your group can now get your Interrupted message the first time you move or cast a spell while you're still in combat. Food and drink spells don't count.
- If WoW blocks your Interrupted message, it stays quiet after the fight.
- Pending finish messages could build up as you switched groups. The addon now remembers up to 40 finishes from earlier breaks.
- If the addon can’t identify your original party or raid, its finish stays quiet once it recognizes 41 other regular parties or raids you’ve joined.
- With Send Banner to Group on, you see your own banner when you announce a break in a regular party.
- Break banners leave out any vertical bars in the displayed player name.
- Include Time to Full could give the time left on your buff even when you needed longer to reach full. Your group now gets the usual break message without an estimate in that case.

### Extras

- Removed Show Fortitude Icon. To see your own Fortitude on raid-style frames, open Edit Mode, then Cooldown Settings. On the Group Buffs tab, right-click Fortitude under Not Displayed and move it to Group Frame Buffs.
- The Thank Buffers tooltip puts the battleground reminder before the list of buffs it ignores.
- If Thank Buffers gets an error, it can try again the next time that player buffs you.
- Thank Buffers can look up the caster when a buff doesn't name the player directly.
- Thank Buffers requires the caster's full name. Players who share a first name have separate cooldowns.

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
