# Changelog
<!-- Use the exact Git tag (## v1.3.0) and ### for subsections. The release script stops at the next ## heading. -->
## v1.3.0

- This is a big update! Thanks for your patience while I worked on it. You can now save different setups in profiles, see who needs mana, choose which alerts to share and spot your tank and healer during a fight.

### Profiles and a fresh start

- Version 1.3.0 gives everyone a fresh start with clean defaults. HoldThePull clears all data saved by earlier versions, including custom chat lines, shortcut settings, minimap button position and What's New history. From 1.3.0 onward, your settings and profiles carry forward.
- Break messages, banners and sounds start on, even if you muted them before. All four banners use the raid warning sound by default. Mana messages start on for classes that use mana. Automatic thanks and markers start off.
- Type /htp toggle to pause HoldThePull for this character.
- Every character starts on Default. Changes apply to every character using that profile. Type /htp and open General to choose a profile. New copies your current profile and selects the copy.
- Rename keeps everyone on the same profile. Delete switches you to Default. Other characters using the deleted profile return to Default at their next login. You can edit Default, but you can't rename or delete it.
- Each character starts with HoldThePull running and Mana Check Spell set to Any Spell. Your profile choice, spell and Pause state stay with that character. Your shortcuts and What's New settings apply to all characters.
- Change profiles between fights. Switching profiles cancels waiting alerts and ends any break HoldThePull is currently announcing.

### Where to find your settings

- Open Options, select AddOns, then choose HoldThePull to see its settings. Use the tabs at the top of any page to switch between General, Breaks, Banners and Extras. General shows Paused when you pause the addon. You can still change your settings.
- General has Show What's New, Show Minimap Button and Show in Addon Compartment. Breaks combines Announcements and Chat. Extras puts Thank Buffers and Tank & Healer Markers on one page.
- Where It's Active is now a separate Works In row for each feature. Dungeons, Raids and Open World all start checked. Raids means raid instances. For a raid group outdoors, choose Open World.
- Search Settings by feature name to find its Works In row. Clear all three boxes to turn off that feature everywhere. You can still preview a banner.
- Click View Changelog beside Show What's New to open the taller notes window, even with automatic notes turned off.

### Breaks and group chat

- In a party or raid, you can use chat, banners or both. Break and mana alerts stay quiet when you're solo or in a battleground.
- Enable Breaks replaces Party Chat Line and Raid Chat in Raids. Messages go to your regular party or raid, or to instance chat if that's your only group. Everyone there can read them, even without the addon.
- Raid Warning When Lead or Assist is gone. Raid leaders and assistants use raid chat like everyone else.
- Announce When Eating or Drinking replaces the separate switches for food and drink. Between fights, Hold the Pull goes out as soon as you start a meal the addon recognizes.
- HoldThePull now recognizes Alterac Spring Water, Blessed Sunfruit Juice, Green Tea, Fizzy Energy Drink and Skum's Bucket. It also recognizes Blessed Sunfruit, Ketharas' Hyjal Stew, Egg Nog, Windblossom Berries, the Dim Sum effect from Festival Dumplings, Refreshing Red Apple and Restorative Bread. It now recognizes Brain Food, the mana buff from Raw Sagefish and Raw Greater Sagefish. Field Rations, Iron Rations and Essence Mango already worked in English and now work in every game language.
- Only Announce Below Mana % and Only When Low on a Key Heal are gone. You can announce a drink at any mana level.
- Include Time to Full and Banner Countdown are gone. Chat and banners no longer show a timer or wait a second for an estimate.
- Announce When Done tells your group when your meal ends or you move away, even if you stay seated or still need mana. If you eat and drink together, Done waits until both have finished or you move away.
- Announce When Interrupted tries once as soon as a fight cuts your break short. It no longer waits for the food or drink buff to disappear. Done won't follow.
- All three break announcements start on. You can turn Done and Interrupted off separately. They only post in chat if you announced the break there, even after a reload.
- If you finish after leaving a group, rejoining won't send a late Done. Interrupted won't replay after death, a group change or a reload. Turning an alert back on won't replay a missed finish.
- If you switch parties mid-break and the game identifies both parties, each hears Hold the Pull once, even if you switch back. The party you're with when you finish gets Done. If you go solo mid-break and rejoin a group before it ends, the addon may not know who heard Hold the Pull. That group may miss both the new Hold the Pull and the final Done or Interrupted alert in chat and on banners. You can still see your own Done or Interrupted banner on your screen. If your party becomes a raid, the raid gets the Done message and the shared Done banner.
- If you rejoin a party that heard Hold the Pull, it can still get Done or Interrupted in chat when your break ends, even while you're paused.
- If you resume during a meal you started while paused, HoldThePull tells your group right away. Done follows when you finish. This also works if you switch or reset your profile while paused.
- If you reload into a fight or combat starts during a loading screen, HoldThePull checks your meal after the fight. If you died or the meal is gone, the break ends without a late Done. Otherwise, Done goes out when you finish.

### Editing your messages

- Group Chat Line is now Break Chat Line. Food and drink share it. Edit the words after 'Hold the pull' or clear them to send 'Hold the pull.' The three default break messages haven't changed. The addon doesn't add your name to chat.
- Each chat line sits below its announcement. To edit it, turn on Enable Breaks, choose at least one location and turn on the announcement. Done and Interrupted also require Announce When Eating or Drinking. Between fights, click Reset beside a line to restore just that line.
- Checkboxes now sit to the left of their labels so the full names fit. Chat lines stay aligned when you reopen Settings, with room for the fixed opening.
- Scrolling during a fight keeps each draft in the right box. Edits take effect after combat. Hover over any chat-line label to see what fits in chat.
- Switching profiles saves your edits to the profile you're leaving. New saves them before copying that profile.

### Banners and sounds

- Enable Banners works even with chat off. Banners look like raid warnings and only players with HoldThePull see them. Names follow your game's surname setting. Editing chat lines doesn't change banners.
- Up to four banners fit in HoldThePull's own area near the top of your screen. When all four slots are full, the next banner appears in private chat. You still hear the banner sound if it's on. The area stays in one spot and is separate from Blizzard's raid warnings, so banners never push out your leader's warning. The two can overlap unless you move raid warnings in Edit Mode.
- Find Hold the Pull, Done, Interrupted or Out of Mana on the left. Read across to choose what you see, share and hear. All available boxes start checked. Hover over a heading for help.
- Show to Me lets you see your own banners in parties and raids without sharing them. Banners normally last five seconds. Your break banner clears sooner if you finish, enter combat, die or leave the group. Pausing clears your break banner if HoldThePull hasn't told your group yet. You see it once per break while you stay in the same group, even if a boss fight blocks sharing and you reload or start another drink before the first one ends.
- If your party becomes a raid as you start a new meal, the old break banner clears. Switching groups while you drink no longer leaves your break banner on screen after you finish.
- Send to Group replaces Send Banner to Group. Inside an instance, banners go to your instance group if you have one. You can share Done or Interrupted without sharing Hold the Pull.
- Show from Group replaces Show Banners From Others. Done and Interrupted name the player whose break ended. A matching alert clears their break banner if it's still on screen. You can see Done even if you missed Hold the Pull. With both players on 1.3.0, late alerts from an earlier break won't clear a newer banner.
- Players on 1.2.2 can still see Hold the Pull. Update to 1.3.0 to see all four banners.
- Sound replaces Play Sound With Banner. Uncheck any alert you want to mute. Your choice covers your banners and your group's.
- Preview Banner replaces Test. Only you see the sample, even solo, paused or with banners off. It uses your Hold the Pull sound setting. During combat, Preview Banner and /htp test ask you to try again after the fight.

### Out of Mana

- When a spell fails for lack of mana, a new banner shows who needs a drink, even during a fight. Between fights, a failed spell won't trigger a new alert during a meal HoldThePull recognizes. To use banners alone, turn off Announce When Out of Mana under Breaks. The new Out of Mana Chat Line defaults to 'Out of mana, need a drink.'
- Mana Check Spell replaces Key Heal. To change it, enable a mana alert in at least one location for chat, Show to Me or Send to Group. Any Spell uses the game's 'Not enough mana' message. Warriors and Rogues can still see and hear their group's mana alerts.
- Pick a spell to limit alerts to times when you also lack mana for that spell. Highest Rank follows new ranks as you learn them. Pick a specific rank to keep checking it.
- Your Mana Check Spell keeps working if you reload your interface during a fight, whether you chose a specific rank or Highest Rank.
- Mana Check Spell is saved separately for each character. If your class uses mana and you see Previous Spell Unavailable, learn the missing spell or rank, choose another spell or select Any Spell to get alerts again.
- Reloading your interface or switching profiles won't repeat a mana alert. You can send another after you drink, start a new fight, use Reset Active Profile or log in again. You won't send one while dead or a ghost.

### Ordinary fights and boss fights

- In ordinary fights, group chat and shared banners go out right away. During dungeon and raid boss fights, WoW Forever can block them. You can still see your own banners, including Done and Interrupted, even if sharing was blocked before you started your break.
- When the block ends, Hold the Pull goes out only if you're still on break. The addon skips blocked Done and Interrupted messages and shared banners.
- A blocked Out of Mana alert goes to the same group only if you still lack mana for your chosen spell. If the alert can't go out, Any Spell checks again later and tells your group if you're still low.
- Drinking, pausing, dying, reloading your interface, leaving the group or starting a new fight cancels a waiting mana alert.
- Changing Mana Check Spell cancels a waiting mana alert and its private notice. Switching profiles, Reset Active Profile, All Settings and Defaults on Breaks or Banners cancel all waiting alerts and their notices.
- If HoldThePull detects a block and neither the chat line nor the shared banner goes out, you get one private notice. The alert must still be on when HoldThePull checks. The notice can appear even during the block.
- Blocked alert notices start with a gold 'HoldThePull:' followed by salmon text. For example, 'HoldThePull: Your Out of mana alert was blocked and didn't go out.'

### Tank & Healer Markers

- Turn on Enable Tank & Healer Markers to see a square for each assigned tank and a triangle for each assigned healer. Change either marker with Tank Marker or Healer Marker.
- In parties and raids, markers appear only on Blizzard's raid frames. In a party, turn on Blizzard's Use Raid-Style Party Frames in Edit Mode. They sit just below the role icons at every frame size and follow players who join, change roles or move in the list. During a fight, you can see the markers but can't click them. First-time marker setup waits until combat ends.
- Between fights, left-click a party marker to request a mark. If the game allows it, the new mark replaces the old one. The marker hides after the click unless Keep Party Markers After Left-Click is on. A left-clicked party marker comes back when the party changes outside combat. If the party changes during a fight, it waits until the fight ends to reappear.
- Between fights, right-click a party or raid marker. 'Hide this marker' keeps it hidden for that player even if someone joins, leaves or changes roles. 'Hide all markers' includes players who join later.
- Leaving the group completely or reloading brings markers back. On Extras, find Bring Back Hidden Markers on Frames. Between fights, click Show to bring back hidden party and raid markers wherever markers are on. In a party, /htp marks hides all enabled markers or brings them back if none are showing.

### Thank Buffers

- On Extras, turn on Enable Thank Buffers to thank players for new buffs with /thank, solo or grouped. You can now choose where it works.
- You won't thank everyone around you when you log in, reload or leave a dungeon. The addon skips Battle Shout, most buffs under 30 seconds and most buffs you get by standing nearby.
- Thanks wait until you finish fighting, casting or channeling. If the addon can't identify the player or none of their new buffs are left, it skips the thank. Otherwise it tries once and waits five minutes before thanking that player again.

### Shortcuts and reset

- The Enable HoldThePull checkbox is gone. Use /htp toggle or right-click either shortcut to pause or resume all four features for this character. While paused, no new automatic banners appear or go out. If you announced a break in chat, your group can still get a Done or Interrupted chat message.
- Left-click the minimap button or Addon Compartment shortcut for Settings. Between fights, hover over either shortcut to see what both clicks do. Both clicks, /htp and /htp toggle wait until combat ends. Two toggle requests during the same fight cancel each other. When you resume, you'll see 'HoldThePull: Back on.'
- Type /htp help to see your active profile and all commands, including /htp marks. You can also use /holdthepull. Read the notes any time with /htp whatsnew, even during a fight.
- The AddOns list now mentions mana alerts and both ways to share them. The guides on GitHub and CurseForge show all four alerts and explain boss fights.
- Between fights, choose Reset Active Profile on General and confirm to restore that profile's settings and chat lines for everyone using it. You keep your selected profile, Mana Check Spell, Pause state and account settings. Other profiles stay the same.
- Defaults on Breaks, Banners or Extras resets only that tab's profile settings. Defaults on General changes nothing. For HoldThePull, All Settings resets only the active profile. If you've already sent a mana alert, All Settings won't let you send another right away. On Warriors and Rogues, resets preserve the profile's Out of Mana chat line and its choices for chat, Show to Me and Send to Group.

### Fixed

- Shared banners now reach other players in your group who have HoldThePull.

### Feedback and bug reports

- Thanks for playing with Hold the Pull! I'd love to hear what works for your group and what could be better. If you run into a bug, tell me what happened and what you expected.
- GitHub Issues https://github.com/javiergusart/hold-the-pull/issues
- CurseForge https://www.curseforge.com/wow/addons/hold-the-pull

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
