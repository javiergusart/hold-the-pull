# Changelog

## v1.2.0

### New

- Turn Announce When Interrupted on or off separately from Announce When Done.
- On upgrade, Announce When Interrupted starts with your Announce When Done setting. Both start on for new installs.

### Improved

- Your break message always starts with “Hold the pull.” Edit the rest under Group Chat Line. Your custom wording carries over without repeating the opening.
- Settings and slash help use clearer wording. The Show in Addon Compartment tooltip tells you where to find the shortcut.

### Fixed

- Groupmates in dungeon finder groups can now see your break banner when WoW allows addon messages.
- Once combat starts during an announced food or drink break, your first move or spell cast apart from the meal can send one Interrupted message. Announce When Interrupted and group chat must be on, and WoW must allow chat at that moment.
- With Send Banner to Group on, you see your own banner when you announce a break in a regular party.
- Include Time to Full could give the time left on your buff even when you needed longer to reach full. Your group now gets the usual break message without an estimate in that case.

### Extras

- Removed Show Fortitude Icon. To see your own Fortitude on raid-style frames, open Edit Mode, then Cooldown Settings. On the Group Buffs tab, right-click Fortitude under Not Displayed and move it to Group Frame Buffs.
- The Thank Buffers tooltip now says it skips battlegrounds.
- If /thank gives an error, Thank Buffers can try again on the next buff from that player.
- Thank Buffers can look up the caster when a buff doesn't name the player directly.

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
