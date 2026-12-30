![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/9efd1e050454b79ee07e8ce57b7373601830e5ca/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink, finish a break, get interrupted or run out of mana. Everyone in your group can read chat. Only players with Hold the Pull can see banners.

**Version 1.3.0 gives everyone a fresh start with clean defaults.** Hold the Pull clears all data saved by earlier versions, including custom chat lines, shortcut settings, minimap button position and What's New history. From 1.3.0 onward, your settings and profiles carry forward. Type `/htp` to check your alerts.

## Break alerts

Break and mana alerts work in a party or raid. They stay quiet when you're solo or in a battleground.

Type `/htp` and select **Breaks** under **HoldThePull**. **Enable Breaks** controls group chat and starts on. Use **Works In** to choose where to post.

- **Announce When Eating or Drinking** tells your group when you start a meal the addon recognizes between fights. Your mana level doesn't matter.
- **Announce When Done** posts when your meal ends or you move away, even if you still need mana. If you eat and drink together, **Done** waits until both have finished or you move away.
- **Announce When Interrupted** posts once when combat interrupts your break. **Done** won't follow.

If you reload into a fight or combat starts during a loading screen, HoldThePull skips **Interrupted**. Your group won't get a late **Done** if the fight ends your meal. If you're still eating or drinking after the fight, **Done** goes out when you finish.

All three start on. **Done** and **Interrupted** only post in chat if you announced the break there. If your break ends while you're out of the group, rejoining won't send a late alert. If you switch parties mid-break and the game identifies both parties, each hears **Hold the Pull** once, even if you switch back. The party you're with when you finish gets **Done**. If your party becomes a raid, the raid gets the **Done** message and the shared **Done** banner. If you go solo mid-break and you're in a group when it ends, the addon may skip both group messages when it can't tell who heard **Hold the Pull**. If it skips them, you can still see your own Done or Interrupted banner on your screen.

## Out of Mana

If your class uses mana, the **Out of Mana** banner appears when a spell fails for lack of mana, even in a fight. Between fights, a failed spell won't trigger a new alert during a meal HoldThePull recognizes. Both the banner and the chat message start on.

To turn off the chat message, uncheck **Announce When Out of Mana** under **Breaks**. It uses the same **Works In** choices as break chat.

On **Breaks**, **Mana Check Spell** applies to chat and banners. To change it, enable a mana alert in at least one location for chat, **Show to Me** or **Send to Group**. Warriors and Rogues can still see and hear mana alerts from their group.

- **Any Spell** is the default. The game's "Not enough mana" message triggers the alert.
- Pick a spell to limit alerts to times when you also lack mana for that spell.
- **Highest Rank** follows new ranks as you learn them. Pick a specific rank to keep checking it.
- **Mana Check Spell** is saved separately for each character. If your class uses mana and you see **Previous Spell Unavailable**, learn the missing spell or rank, choose another spell or select **Any Spell** to get alerts again.

Reloading your interface or switching profiles won't repeat a mana alert. You can send another after you drink, start a new fight, reset your active profile or log in again. You won't send one while dead or a ghost.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/cd9e17e3107c6ffea5c1430c4849d859a0e20a14/docs/images/hold-the-pull-chat.png)

Chat messages go to your regular party or raid, or to instance chat if that's your only group. Everyone there can read them, even without Hold the Pull.

Banners look like raid warnings, but the addon never sends a raid warning. Only players with Hold the Pull see them. Banners follow your game's surname setting. Up to four banners fit in Hold the Pull's own area near the top of your screen. When all four slots are full, the next banner appears in private chat. You still hear the banner sound if it's on. The area stays in one spot and is separate from Blizzard's raid warnings, so banners never push out your leader's warning. The two can overlap unless you move raid warnings in Edit Mode.

| Banner | When it appears | Example |
| --- | --- | --- |
| Hold the Pull | You start eating or drinking between fights. | Hold the pull, Elowen is eating/drinking. |
| Done | You move away or the last food or drink effect ends. | Elowen is done eating/drinking, ready. |
| Interrupted | A fight cuts your break short. | Elowen's break was interrupted, back in the fight. |
| Out of Mana | A spell fails because you lack mana. | Elowen is out of mana. |

**Enable Banners** starts on and works in a party or raid even with **Enable Breaks** off. The **Banners** page has its own **Works In** row, so you can choose different places for chat and banners.

Find the event on the left and check the boxes you want in its row. All available boxes start checked. On Warriors and Rogues, **Show to Me** and **Send to Group** are off for **Out of Mana**. You can share **Done** or **Interrupted** even if you don't share **Hold the Pull**.

- **Show to Me** lets you see your own banners even with sharing off. Banners normally last five seconds. Your **Hold the Pull** banner clears sooner if you finish, enter combat, die or leave the group. Pausing clears it if HoldThePull hasn't told your group yet.
- **Send to Group** shares your banners with other players who use Hold the Pull. Inside an instance, your instance group gets them if you have one. Otherwise, they go to your regular group. If you switch regular parties in the same dungeon group, the dungeon group still gets just one **Hold the Pull** banner.
- **Show from Group** displays banners other players share with you. A matching **Done** or **Interrupted** alert clears that player's break banner if it's still on screen. You can see their **Done** even if you missed their **Hold the Pull**.
- **Sound** applies to both your banners and your group's. You can mute each alert separately.

Click **Preview Banner** for a demo only you can see. It works even when you're solo, the addon is paused, banners are off or all three locations are unchecked. It uses the **Hold the Pull** sound setting. During a fight, you'll see a reminder to try again afterward.

### During a fight

In ordinary fights, group chat messages and shared banners go out right away. During a dungeon or raid boss fight, Forever may block both. You can still see your own banners, including **Done** and **Interrupted**, even if sharing was blocked before you started your break.

- The addon skips blocked **Done** and **Interrupted** messages and shared banners. It won't send them later.
- When the block ends, the addon retries **Hold the Pull** only if you're still eating or drinking.
- A blocked **Out of Mana** alert goes to the same group only if you still lack mana for your chosen spell. With **Any Spell**, the addon checks whether you still lack mana for the spell in your spellbook with a cost closest to 30% of your maximum mana, from 10% to 36%. If it can't find a suitable spell, it skips the alert. Drinking, pausing, dying, reloading your interface, leaving the group or starting another fight cancels the alert.

Changing **Mana Check Spell** cancels a waiting mana alert and its private notice. Switching profiles, **Reset Active Profile**, **All Settings** and **Defaults** on **Breaks** or **Banners** cancel all waiting alerts and their notices.

If a blocked alert never goes out in chat or as a shared banner, you get one private notice. The alert must still be on when HoldThePull checks. The notice starts with `HoldThePull:` in gold and can appear even while Forever blocks group messages.

`HoldThePull: Your Out of mana alert was blocked and didn't go out.`

## Make the chat lines yours

On **Breaks**, turn on **Enable Breaks**, choose at least one location and turn on the announcement you want to edit. Done and Interrupted also require Announce When Eating or Drinking. Change the chat line below it. Eating and drinking share one line. Your edits don't change banners.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` The opening words `Hold the pull` stay fixed. Edit the rest or clear it to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter or click away to save. Hover over any **chat-line label** to see what fits in chat. Edits made during a fight take effect after combat. Between fights, click **Reset** beside a chat line to restore just that line without a confirmation.

Switching profiles saves your edits to the profile you're leaving. **New** saves them before copying the profile. Renaming a profile keeps your drafts. Confirming a reset or deletion discards the affected drafts.

## Thank Buffers

**Enable Thank Buffers** starts off. Turn it on and choose locations under **Works In**. Solo or grouped, the addon tries to `/thank` players who give you new buffs.

If you're fighting, casting or channeling, the addon waits until you finish. It skips the thank if it can't identify the player or none of their new buffs are still active.

The addon skips most buffs under 30 seconds, Battle Shout and most buffs you get just by standing nearby. It spaces thanks at least a second apart and waits five minutes before thanking the same player again.

## Tank & Healer Markers

**Enable Tank & Healer Markers** starts off. Turn it on to see a square for each assigned tank and a triangle for each assigned healer. Use **Tank Marker** and **Healer Marker** to change the markers. They show assigned roles, even if a player has a different mark.

In parties and raids, markers appear only on Blizzard's raid frames, just below the role icons. They follow players who join, change roles or move in the list. For party markers, turn on **Use Raid-Style Party Frames** in Edit Mode. During a fight, markers already set up can still appear, but you can't click them. If your markers aren't set up yet, HoldThePull waits until combat ends to create them.

- Between fights, left-click a **party** marker to ask the game to mark that player. If the game allows it, the new mark replaces a different one. The addon can't tell whether the mark took effect. With **Keep Party Markers After Left-Click** off, the marker hides after you click. A party roster or role update can bring it back. If that happens during a fight, the marker reappears after combat.
- Between fights, right-click a **party or raid** marker. **Hide this marker** keeps that player's marker hidden even if someone joins, leaves or changes roles. **Hide all markers** also hides markers for players who join later.
- Type `/htp marks` to hide all party markers or bring them back if none are showing. This works only where you've enabled markers. During a fight, you'll see a reminder to try again afterward.
- Leaving the group completely or reloading your interface brings hidden markers back. On **Extras**, find **Bring Back Hidden Markers on Frames**. Between fights, click **Show** to bring back hidden party and raid markers wherever markers are on.

**Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Settings and shortcuts

![Settings with all features turned on. Thanks and markers start off.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/bb86a3dd258f2b793edb90ded5cca13f6e2c9e17/docs/images/hold-the-pull-settings.png)

*This illustration shows every feature turned on. Thanks and markers start off.*

Type `/htp` or `/holdthepull` to open **HoldThePull**. Use the tabs at the top of any page to switch between **General**, **Breaks**, **Banners** and **Extras**. **Extras** contains **Thank Buffers** and **Tank & Healer Markers**.

Each feature has its own **Works In** row. **Dungeons**, **Raids** and **Open World** all start checked. Uncheck all three to turn that feature off everywhere. You can still preview a banner. None of these features run in battlegrounds.

### Profiles

Every character starts on **Default**. Changes to a profile apply to every character using it.

For a different setup, open **General**, click **New** and give your profile a name. New copies your current settings. Each character remembers the profile you select.

**Mana Check Spell** and **Pause** stay with each character. **What's New**, the minimap button and the Addon Compartment shortcut are shared across your account.

A profile includes your chat lines, alerts, banners, sounds, automatic thanks and markers.

- **New** accepts a unique name of up to 24 characters. Click **Create** to switch to the copy immediately. Use the **Profile** menu to switch back.
- **Rename** changes the name for everyone using that profile. Each character keeps the same settings.
- **Delete** asks you to confirm, then switches you to **Default**. Other characters using the deleted profile return to **Default** at their next login, even if you reuse the name.
- You can edit **Default**, but you can't rename or delete it.

Manage profiles between fights. Switching profiles cancels waiting alerts and ends any break HoldThePull is currently announcing. HoldThePull won't send **Done** or **Interrupted** for that break later.

### Shortcuts

- `/htp help` lists the commands and shows your active profile and Pause state. `/htp test` previews the banner between fights. In combat, it asks you to try again afterward.
- `/htp toggle` pauses or resumes alerts, banners, thanks and markers for this character. While paused, no new automatic banners appear or go out. If you announced a break in chat, your group can still get a **Done** or **Interrupted** chat message. If you resume during a meal you started while paused, HoldThePull tells your group right away. You can still edit settings while **General** shows **Paused**.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click either shortcut for Settings or right-click to pause or resume. To hide the compartment shortcut, turn off **Show in Addon Compartment**, then reload your interface.
- Both clicks, `/htp` and `/htp toggle` wait until combat ends. Two toggle requests during the same fight cancel each other. Reloading your interface during combat clears any pending request to open Settings, pause, or resume.
- **Show What's New** starts on. On a fresh install, the notes stay closed. After an update, they appear in the open world between fights when Options and the Game Menu are closed. Turning this off skips the current update. Click **View Changelog** or type `/htp whatsnew` to read the notes any time.

When you resume, only you see `HoldThePull: Back on.` in chat. Private notices about blocked alerts start with `HoldThePull:` in gold, followed by salmon text. The one-time notice that Hold the Pull couldn't start group banners is all salmon.

### Reset profile settings

Between fights, open **General** and click **Reset Active Profile**. Check the profile name before you confirm. The reset replaces settings and custom chat lines for every character using that profile. Click **Cancel** or press Escape to keep them.

| Action | What changes in HoldThePull |
| --- | --- |
| **Reset Active Profile** or Blizzard's **All Settings** | Restores the active profile's defaults, including its chat lines. If you've already sent a mana alert, **Reset Active Profile** lets you send another right away. With **All Settings**, you still need to drink, start a new fight or log in again first. |
| **Defaults** on **General** | Leaves all HoldThePull settings alone. |
| **Defaults** on **Breaks** | Resets break and mana announcements, chat locations and all four chat lines. |
| **Defaults** on **Banners** | Resets banner locations, display, sharing and sounds. |
| **Defaults** on **Extras** | Resets both **Thank Buffers** and **Tank & Healer Markers**. |
| **Reset** beside a chat line | Restores just that line. |

Every reset keeps your selected profile, **Mana Check Spell**, **Pause** state, account settings and other profiles. On Warriors and Rogues, resets preserve the profile's Out of Mana chat line and its choices for chat, Show to Me and Send to Group.

Resetting the whole profile, **Breaks** or **Banners** cancels waiting alerts and ends the current break announcement. Resetting **Extras** leaves those alerts alone.

## Get started

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. Between fights, type `/htp test` to preview your banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Where it works.** Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own **Works In** settings. All four stay off in battlegrounds.
- **Food and drink.** Between fights, Hold the Pull can tell your party or raid when you start a food or drink it recognizes. It stays quiet when you're solo.
- **Finishing a break.** Hold the Pull can tell your group when you finish eating or drinking or move away. If you eat and drink together, **Done** waits until both have finished or you move away. You don't need full health or mana.
- **Group chat.** Everyone in your group can read your messages, even without Hold the Pull. The addon can't confirm delivery.
- **Banners.** Only players with Hold the Pull see these alerts. They look like raid warnings. Each player chooses which banners to see, share and hear.
- **Combat.** In ordinary fights, chat messages and shared banners go out right away. You can still see your own banners, including **Done** and **Interrupted**, even if sharing was blocked before you started your break.
- **Dungeon and raid bosses.** Forever can block group chat and shared banners during a dungeon or raid boss fight. Hold the Pull skips blocked **Done** and **Interrupted** messages and shared banners. If a blocked alert is still on but never goes out, you get a private chat notice.
- **Mana.** A spell has to fail for lack of mana to trigger an alert. Picking a **Mana Check Spell** adds a second check. You must also lack mana for that spell.
- **When chat reopens.** The addon retries Hold the Pull only if you're still eating or drinking. It sends Out of Mana only if you still lack mana for your chosen spell. With Any Spell, it checks the spell with a cost closest to 30% of your maximum mana, from 10% to 36%. If it can't find one, it skips the alert.
- **Tank & Healer Markers.** Markers show assigned roles. Between fights, right-click a party or raid marker to hide it. Only party markers let you left-click to request a mark. The addon can't tell whether it landed.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. It skips the thank if none of that player's new buffs are left.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when Options and the Game Menu are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** Characters can share a profile. Each character keeps its own profile choice, **Mana Check Spell** and **Pause** state. **Reset Active Profile** leaves those choices, your shortcuts and your **What's New** settings in place.

## What's new

Version 1.3.0 · This is a big update! Thanks for your patience while I worked on it. You can now save different setups in profiles, see who needs mana, choose which alerts to share and spot your tank and healer during a fight.

**Profiles and a fresh start**

- Version 1.3.0 gives everyone a fresh start with clean defaults. HoldThePull clears all data saved by earlier versions, including custom chat lines, shortcut settings, minimap button position and What's New history. From 1.3.0 onward, your settings and profiles carry forward.
- Break messages, banners and sounds start on, even if you muted them before. All four banners use the raid warning sound by default. Mana messages start on for classes that use mana. Automatic thanks and markers start off.
- Type /htp toggle to pause HoldThePull for this character.
- Every character starts on Default. Changes apply to every character using that profile. Type /htp and open General to choose a profile. New copies your current profile and selects the copy.
- Rename keeps everyone on the same profile. Delete switches you to Default. Other characters using the deleted profile return to Default at their next login. You can edit Default, but you can't rename or delete it.
- Each character starts with HoldThePull running and Mana Check Spell set to Any Spell. Your profile choice, spell and Pause state stay with that character. Your shortcuts and What's New settings apply to all characters.
- Change profiles between fights. Switching profiles cancels waiting alerts and ends any break HoldThePull is currently announcing.

**Where to find your settings**

- Open Options, select AddOns, then choose HoldThePull to see its settings. Use the tabs at the top of any page to switch between General, Breaks, Banners and Extras. General shows Paused when you pause the addon. You can still change your settings.
- General has Show What's New, Show Minimap Button and Show in Addon Compartment. Breaks combines Announcements and Chat. Extras puts Thank Buffers and Tank & Healer Markers on one page.
- Where It's Active is now a separate Works In row for each feature. Dungeons, Raids and Open World all start checked. Raids means raid instances. For a raid group outdoors, choose Open World.
- Search Settings by feature name to find its Works In row. Clear all three boxes to turn off that feature everywhere. You can still preview a banner.
- Click View Changelog beside Show What's New to open the taller notes window, even with automatic notes turned off.

**Breaks and group chat**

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
- If you switch parties mid-break and the game identifies both parties, each hears Hold the Pull once, even if you switch back. The party you're with when you finish gets Done. If you go solo mid-break and you're in a group when it ends, the addon may skip both group messages when it can't tell who heard Hold the Pull. If it skips them, you can still see your own Done or Interrupted banner on your screen. If your party becomes a raid, the raid gets the Done message and the shared Done banner.
- If you rejoin a party that heard Hold the Pull, it can still get Done or Interrupted in chat when your break ends, even while you're paused.
- If you resume during a meal you started while paused, HoldThePull tells your group right away. Done follows when you finish. This also works if you switch or reset your profile while paused.
- If you reload into a fight or combat starts during a loading screen, HoldThePull checks your meal after the fight. If you died or the meal is gone, the break ends without a late Done. Otherwise, Done goes out when you finish.

**Editing your messages**

- Group Chat Line is now Break Chat Line. Food and drink share it. Edit the words after 'Hold the pull' or clear them to send 'Hold the pull.' The three default break messages haven't changed. The addon doesn't add your name to chat.
- Each chat line sits below its announcement. To edit it, turn on Enable Breaks, choose at least one location and turn on the announcement. Done and Interrupted also require Announce When Eating or Drinking. Between fights, click Reset beside a line to restore just that line.
- Checkboxes now sit to the left of their labels so the full names fit. Chat lines stay aligned when you reopen Settings, with room for the fixed opening.
- Scrolling during a fight keeps each draft in the right box. Edits take effect after combat. Hover over any chat-line label to see what fits in chat.
- Switching profiles saves your edits to the profile you're leaving. New saves them before copying that profile.

**Banners and sounds**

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

**Out of Mana**

- When a spell fails for lack of mana, a new banner shows who needs a drink, even during a fight. Between fights, a failed spell won't trigger a new alert during a meal HoldThePull recognizes. To use banners alone, turn off Announce When Out of Mana under Breaks. The new Out of Mana Chat Line defaults to 'Out of mana, need a drink.'
- Mana Check Spell replaces Key Heal. To change it, enable a mana alert in at least one location for chat, Show to Me or Send to Group. Any Spell uses the game's 'Not enough mana' message. Warriors and Rogues can still see and hear their group's mana alerts.
- Pick a spell to limit alerts to times when you also lack mana for that spell. Highest Rank follows new ranks as you learn them. Pick a specific rank to keep checking it.
- Your Mana Check Spell keeps working if you reload your interface during a fight, whether you chose a specific rank or Highest Rank.
- Mana Check Spell is saved separately for each character. If your class uses mana and you see Previous Spell Unavailable, learn the missing spell or rank, choose another spell or select Any Spell to get alerts again.
- Reloading your interface or switching profiles won't repeat a mana alert. You can send another after you drink, start a new fight, reset your active profile or log in again. You won't send one while dead or a ghost.

**Ordinary fights and boss fights**

- In ordinary fights, group chat and shared banners go out right away. During dungeon and raid boss fights, WoW Forever can block them. You can still see your own banners, including Done and Interrupted, even if sharing was blocked before you started your break.
- When the block ends, Hold the Pull goes out only if you're still on break. The addon skips blocked Done and Interrupted messages and shared banners.
- A blocked Out of Mana alert goes to the same group only if you still lack mana for your chosen spell. With Any Spell, the addon checks whether you still lack mana for the spell in your spellbook with a cost closest to 30% of your maximum mana, from 10% to 36%. If it can't find a suitable spell, it skips the alert.
- Drinking, pausing, dying, reloading your interface, leaving the group or starting a new fight cancels a waiting mana alert.
- Changing Mana Check Spell cancels a waiting mana alert and its private notice. Switching profiles, Reset Active Profile, All Settings and Defaults on Breaks or Banners cancel all waiting alerts and their notices.
- If Forever blocks an alert and neither the chat line nor the shared banner goes out, HoldThePull checks whether the alert is still on. If it is, you get one private chat notice. The notice can appear even during the block.
- Blocked alert notices start with a gold 'HoldThePull:' followed by salmon text. For example, 'HoldThePull: Your Out of mana alert was blocked and didn't go out.'

**Tank & Healer Markers**

- Turn on Enable Tank & Healer Markers to see a square for each assigned tank and a triangle for each assigned healer. Change either marker with Tank Marker or Healer Marker.
- In parties and raids, markers appear only on Blizzard's raid frames. In a party, turn on Blizzard's Use Raid-Style Party Frames in Edit Mode. They sit just below the role icons at every frame size and follow players who join, change roles or move in the list. During a fight, you can see the markers but can't click them. First-time marker setup waits until combat ends.
- Between fights, left-click a party marker to request a mark. If the game allows it, the new mark replaces the old one. The marker hides after the click unless Keep Party Markers After Left-Click is on. A left-clicked party marker comes back when the party changes outside combat. If the party changes during a fight, it waits until the fight ends to reappear.
- Between fights, right-click a party or raid marker. 'Hide this marker' keeps it hidden for that player even if someone joins, leaves or changes roles. 'Hide all markers' includes players who join later.
- Leaving the group completely or reloading brings markers back. On Extras, find Bring Back Hidden Markers on Frames. Between fights, click Show to bring back hidden party and raid markers wherever markers are on. In a party, /htp marks hides all enabled markers or brings them back if none are showing.

**Thank Buffers**

- On Extras, turn on Enable Thank Buffers to thank players for new buffs with /thank, solo or grouped. You can now choose where it works.
- You won't thank everyone around you when you log in, reload or leave a dungeon. The addon skips Battle Shout, most buffs under 30 seconds and most buffs you get by standing nearby.
- Thanks wait until you finish fighting, casting or channeling. If the addon can't identify the player or none of their new buffs are left, it skips the thank. Otherwise it tries once and waits five minutes before thanking that player again.

**Shortcuts and reset**

- The Enable HoldThePull checkbox is gone. Use /htp toggle or right-click either shortcut to pause or resume all four features for this character. While paused, no new automatic banners appear or go out. If you announced a break in chat, your group can still get a Done or Interrupted chat message.
- Left-click the minimap button or Addon Compartment shortcut for Settings. Between fights, hover over either shortcut to see what both clicks do. Both clicks, /htp and /htp toggle wait until combat ends. Two toggle requests during the same fight cancel each other. When you resume, you'll see 'HoldThePull: Back on.'
- Type /htp help to see your active profile and all commands, including /htp marks. You can also use /holdthepull. Read the notes any time with /htp whatsnew, even during a fight.
- The AddOns list now mentions mana alerts and both ways to share them. The guides on GitHub and CurseForge show all four alerts and explain boss fights.
- Between fights, choose Reset Active Profile on General and confirm to restore that profile's settings and chat lines for everyone using it. You keep your selected profile, Mana Check Spell, Pause state and account settings. Other profiles stay the same.
- Defaults on Breaks, Banners or Extras resets only that tab's profile settings. Defaults on General changes nothing. For HoldThePull, All Settings resets only the active profile. If you've already sent a mana alert, All Settings won't let you send another right away. On Warriors and Rogues, resets preserve the profile's Out of Mana chat line and its choices for chat, Show to Me and Send to Group.

**Fixed**

- Shared banners now reach other players in your group who have HoldThePull.

**Feedback and bug reports**

- Thanks for playing with Hold the Pull! I'd love to hear what works for your group and what could be better. If you run into a bug, tell me what happened and what you expected.
- GitHub Issues https://github.com/javiergusart/hold-the-pull/issues
- CurseForge https://www.curseforge.com/wow/addons/hold-the-pull

See the [changelog](https://github.com/javiergusart/hold-the-pull/blob/main/CHANGELOG.md) for all changes.

## Feedback, credits, and license

Thanks for playing! Share feedback or report a bug in the [CurseForge comments](https://www.curseforge.com/wow/addons/hold-the-pull) or on [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues).

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
