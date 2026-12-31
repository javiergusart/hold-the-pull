![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.3.0

Hold the Pull tells your WoW Forever group when you stop to eat or drink, finish a break, get interrupted or run out of mana. Everyone in your group can read chat. Only players with Hold the Pull can see banners.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install

**Version 1.3.0 gives everyone a fresh start with clean defaults.** Hold the Pull clears all data saved by earlier versions, including custom chat lines, shortcut settings, minimap button position and What's New history. From 1.3.0 onward, your settings and profiles carry forward. Type `/htp` to check your alerts.

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**. [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)
2. At character select, open **AddOns** and enable **HoldThePull**.
3. Between fights, type `/htp test` to preview your banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## Break alerts

Break and mana alerts work in a party or raid. They stay quiet when you're solo or in a battleground.

Type `/htp` and select **Breaks** under **HoldThePull**. **Enable Breaks** controls group chat and starts on. Use **Works In** to choose where to post.

- **Announce When Eating or Drinking** tells your group when you start a meal the addon recognizes between fights. Your mana level doesn't matter.
- **Announce When Done** posts when your meal ends or you move away, even if you still need mana. If you eat and drink together, **Done** waits until both have finished or you move away.
- **Announce When Interrupted** posts once when combat interrupts your break. **Done** won't follow.

If you reload into a fight or combat starts during a loading screen, HoldThePull skips **Interrupted**. Your group won't get a late **Done** if the fight ends your meal. If you're still eating or drinking after the fight, **Done** goes out when you finish.

All three start on. **Done** and **Interrupted** only post in chat if you announced the break there. If your break ends while you're out of the group, rejoining won't send a late alert. If you switch parties mid-break and the game identifies both parties, each hears **Hold the Pull** once, even if you switch back. The party you're with when you finish gets **Done**. If your party becomes a raid, the raid gets the **Done** message and the shared **Done** banner. If you go solo mid-break and rejoin a group before it ends, the addon may not know who heard **Hold the Pull**. That group may miss both the new **Hold the Pull** and the final **Done** or **Interrupted** alert in chat and on banners. You can still see your own **Done** or **Interrupted** banner on your screen.

## Out of Mana

If your class uses mana, the **Out of Mana** banner appears when a spell fails for lack of mana, even in a fight. Between fights, a failed spell won't trigger a new alert during a meal HoldThePull recognizes. Both the banner and the chat message start on.

To turn off the chat message, uncheck **Announce When Out of Mana** under **Breaks**. It uses the same **Works In** choices as break chat.

On **Breaks**, **Mana Check Spell** applies to chat and banners. To change it, enable a mana alert in at least one location for chat, **Show to Me** or **Send to Group**. Warriors and Rogues can still see and hear mana alerts from their group.

- **Any Spell** is the default. The game's "Not enough mana" message triggers the alert.
- Pick a spell to limit alerts to times when you also lack mana for that spell.
- **Highest Rank** follows new ranks as you learn them. Pick a specific rank to keep checking it.
- **Mana Check Spell** is saved separately for each character. If your class uses mana and you see **Previous Spell Unavailable**, learn the missing spell or rank, choose another spell or select **Any Spell** to get alerts again.

Reloading your interface or switching profiles won't repeat a mana alert. You can send another after you drink, start a new fight, use Reset Active Profile or log in again. You won't send one while dead or a ghost.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](docs/images/hold-the-pull-chat.png)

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
- A blocked **Out of Mana** alert goes to the same group only if you still lack mana for your chosen spell. If the alert can't go out, **Any Spell** checks again later and tells your group if you're still low. Drinking, pausing, dying, reloading your interface, leaving the group or starting another fight cancels the alert.

Changing **Mana Check Spell** cancels a waiting mana alert and its private notice. Switching profiles, **Reset Active Profile**, **All Settings** and **Defaults** on **Breaks** or **Banners** cancel all waiting alerts and their notices.

If HoldThePull detects a block and neither the chat line nor the shared banner goes out, you get one private notice. The alert must still be on when HoldThePull checks. The notice starts with `HoldThePull:` in gold and can appear even while Forever blocks group messages.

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

![Settings with all features turned on. Thanks and markers start off.](docs/images/hold-the-pull-settings.png)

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

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| HoldThePull | **Profile** | Default | Choose the settings this character uses. New copies your current profile. Mana Check Spell and Pause stay with this character. Your shortcuts and What's New settings apply to all characters. |
| HoldThePull | **New** | Button | Copy the active profile and switch to the copy. |
| HoldThePull | **Rename** | Button | Change a profile's name for everyone using it. You can't rename Default. |
| HoldThePull | **Delete** | Button | Confirm to delete a profile and return its characters to Default. You can't delete Default. |
| HoldThePull | **Show What's New** | On | Show update notes between fights in the open world when Options and the Game Menu are closed. Turning this off skips the current update's notes. Type /htp whatsnew to read them any time. |
| HoldThePull | **View Changelog** | Button | Open the current update notes. |
| HoldThePull | **Show Minimap Button** | On | Left-click the minimap button for Settings or right-click to pause or resume the addon. |
| HoldThePull | **Show in Addon Compartment** | On | List HoldThePull in the numbered menu beside the minimap. If you turn this off, reload your interface to hide it. |
| HoldThePull | **Reset Active Profile** | Button | Between fights, reset the active profile for every character using it. Your Mana Check Spell, Pause state and account settings stay the same. On Warriors and Rogues, resets preserve the profile's Out of Mana chat line and its choices for chat, Show to Me and Send to Group. |
| Breaks | **Enable Breaks** | On | Everyone in your party or raid can read the messages you choose here. Stays off in battlegrounds. Banners work separately. Both stay quiet when you're solo. Messages go out right away in ordinary fights. During a dungeon or raid boss fight, Forever can block them. If HoldThePull detects a block and neither the chat line nor the shared banner goes out, you get one private notice. The alert must still be on when HoldThePull checks. Look for 'HoldThePull:' in gold. Changing Mana Check Spell cancels a waiting mana alert and its private notice. Switching profiles, Reset Active Profile, All Settings and Defaults on Breaks or Banners cancel all waiting alerts and their notices. |
| Breaks / Works In | **Dungeons** | On | Use your selected chat messages in dungeons. |
| Breaks / Works In | **Raids** | On | Use your selected chat messages in raid instances. |
| Breaks / Works In | **Open World** | On | Use your selected chat messages outside instances, even in a raid group. |
| Breaks | **Announce When Eating or Drinking** | On | Tell your group when you start eating or drinking between fights. Both use the same chat line. If chat is blocked, HoldThePull tries again only while you're still on break. |
| Breaks | **Break Chat Line** | `Hold the pull, eating/drinking.` | Edit the words after the fixed opening. Clear them and HoldThePull sends just the opening with a period. |
| Breaks | **Announce When Done** | On | If you announced a break in chat, tell your group when your food or drink runs out or you move away. If you eat and drink together, Done waits until both have finished or you move away. You don't need full mana. HoldThePull skips the message if chat is blocked. |
| Breaks | **Done Chat Line** | `Done eating/drinking, ready.` | Edit the message your group sees when you finish a break. |
| Breaks | **Announce When Interrupted** | On | Tell your group once if a fight starts during a break you announced in chat. If the game blocks chat, HoldThePull skips the message. |
| Breaks | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | Edit the message your group sees when combat interrupts your break. |
| Breaks | **Announce When Out of Mana** | On (Off for Warriors and Rogues) | Tell your group when a spell fails for lack of mana, even in combat. You can send another alert after you drink, start a new fight, use Reset Active Profile or log in again. When chat reopens, HoldThePull sends a blocked alert only if you still lack mana for your chosen spell. If the alert can't go out, Any Spell checks again later and tells your group if you're still low. Banners work even with chat off. |
| Breaks | **Out of Mana Chat Line** | `Out of mana, need a drink.` | Edit the message your group sees when a spell fails for lack of mana. |
| Breaks | **Mana Check Spell** | Any Spell | Any Spell uses the game's "Not enough mana" message. Pick a spell to warn only when you also lack mana for that spell. You don't have to cast the spell you picked. Highest Rank follows new ranks. Mana Check Spell is saved separately for each character. If your class uses mana and you see Previous Spell Unavailable, learn the missing spell or rank, choose another spell or select Any Spell to get alerts again. To change it, enable a mana alert in at least one location for chat, Show to Me or Send to Group. |
| Banners | **Enable Banners** | On | A banner looks like a raid warning but isn't one. Only group members with HoldThePull can see it. Choose what you see and share, even with chat off. Stays off in battlegrounds. When you're solo, try Preview Banner. |
| Banners / Works In | **Dungeons** | On | Use banners in dungeons. |
| Banners / Works In | **Raids** | On | Use banners in raid instances. |
| Banners / Works In | **Open World** | On | Use banners outside instances, even in a raid group. |
| Banners / Show to Me | **Hold the Pull** | On | See a banner when you start eating or drinking. It normally lasts five seconds but clears sooner if you finish, enter combat, die or leave the group. Pausing clears it if HoldThePull hasn't told your group yet. |
| Banners / Show to Me | **Done** | On | See a banner when your meal ends or you move away. |
| Banners / Show to Me | **Interrupted** | On | See a banner when combat interrupts your break. |
| Banners / Show to Me | **Out of Mana** | On (Off for Warriors and Rogues) | See when a spell fails for lack of mana. You can see another banner after you drink, start a new fight, use Reset Active Profile or log in again. Your saved Mana Check Spell applies even with chat off. |
| Banners / Send to Group | **Hold the Pull** | On | Share a banner when you start eating or drinking. If sharing is blocked, HoldThePull tries again only while you're still on break. |
| Banners / Send to Group | **Done** | On | Share a banner when your meal ends or you move away. HoldThePull skips it if sharing is blocked. |
| Banners / Send to Group | **Interrupted** | On | Share a banner when combat interrupts your break. HoldThePull skips it if sharing is blocked. |
| Banners / Send to Group | **Out of Mana** | On (Off for Warriors and Rogues) | Share a banner when a spell fails for lack of mana. You can share another banner after you drink, start a new fight, use Reset Active Profile or log in again. After a block, HoldThePull shares it only if you still lack mana for your chosen spell. If the alert can't go out, Any Spell checks again later and tells your group if you're still low. This works even with chat off. |
| Banners / Show from Group | **Hold the Pull** | On | See when a group member starts eating or drinking. A matching Done or Interrupted alert clears their break banner if it's still on screen. |
| Banners / Show from Group | **Done** | On | See when a group member finishes a break or moves away. |
| Banners / Show from Group | **Interrupted** | On | See when combat interrupts a group member's break. |
| Banners / Show from Group | **Out of Mana** | On | See when a group member lacks the mana to cast a spell. |
| Banners / Sound | **Hold the Pull** | On | Play a sound for every Hold the Pull banner you see, including the preview. |
| Banners / Sound | **Done** | On | Play a sound whenever you see a Done banner. |
| Banners / Sound | **Interrupted** | On | Play a sound whenever you see an Interrupted banner. |
| Banners / Sound | **Out of Mana** | On | Play a sound whenever you see an Out of Mana banner. |
| Banners | **Preview Banner** | Button | Try a demo banner just for you, even when you're solo. It works while paused, with banners off or with no locations checked under Works In. It uses your Hold the Pull sound setting. If you're in combat, try again after the fight. |
| Thank Buffers | **Enable Thank Buffers** | Off | Automatically thank players for new buffs, even solo. HoldThePull uses /thank between fights while the buff is still active. It skips most buffs under 30 seconds, Battle Shout and most buffs from standing nearby. It waits five minutes before thanking the same player again. Stays off in battlegrounds. |
| Thank Buffers / Works In | **Dungeons** | On | Thank players who buff you in dungeons. |
| Thank Buffers / Works In | **Raids** | On | Thank players who buff you in raid instances. |
| Thank Buffers / Works In | **Open World** | On | Thank players who buff you outside instances, even in a raid group. |
| Tank & Healer Markers | **Enable Tank & Healer Markers** | Off | Use Blizzard's raid frames in parties and raids to see Square for tanks and Triangle for healers. In a party, turn on Blizzard's Use Raid-Style Party Frames in Edit Mode. Between fights, right-click a marker to hide it or hide all markers. In a party, you can also left-click to request a mark. If allowed, it replaces the old one. In combat, you can see the markers but can't click them. First-time marker setup waits until combat ends. Stays off in battlegrounds. |
| Tank & Healer Markers / Works In | **Dungeons** | On | Show tank and healer markers in dungeons. |
| Tank & Healer Markers / Works In | **Raids** | On | Show tank and healer markers in raid instances. |
| Tank & Healer Markers / Works In | **Open World** | On | Show tank and healer markers outside instances, even in a raid group. |
| Tank & Healer Markers | **Tank Marker** | Square | Choose the marker for tanks. |
| Tank & Healer Markers | **Healer Marker** | Triangle | Choose the marker for healers. |
| Tank & Healer Markers | **Keep Party Markers After Left-Click** | Off | Turn this on to keep a party marker on the frame after you left-click it. If you leave it off, HoldThePull hides the marker you clicked. You can still hide markers with /htp marks or by right-clicking a marker and choosing "Hide this marker" or "Hide all markers". This setting doesn't affect raid markers. In combat, you can see the markers but can't click them. First-time marker setup waits until combat ends. |
| Tank & Healer Markers | **Bring Back Hidden Markers on Frames** | Button | Between fights, click Show to bring back hidden party and raid markers wherever markers are on. |

</details>

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Where it works.** Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own **Works In** settings. All four stay off in battlegrounds.
- **Food and drink.** Between fights, Hold the Pull can tell your party or raid when you start a food or drink it recognizes. It stays quiet when you're solo.
- **Finishing a break.** Hold the Pull can tell your group when you finish eating or drinking or move away. If you eat and drink together, **Done** waits until both have finished or you move away. You don't need full health or mana.
- **Group chat.** Everyone in your group can read your messages, even without Hold the Pull. The addon can't confirm delivery.
- **Banners.** Only players with Hold the Pull see these alerts. They look like raid warnings. Each player chooses which banners to see, share and hear.
- **Combat.** In ordinary fights, chat messages and shared banners go out right away. You can still see your own banners, including **Done** and **Interrupted**, even if sharing was blocked before you started your break.
- **Dungeon and raid bosses.** Forever can block group chat and shared banners during a dungeon or raid boss fight. Hold the Pull skips blocked **Done** and **Interrupted** messages and shared banners. If HoldThePull detects a block and neither the chat line nor the shared banner goes out, you get one private notice. The alert must still be on when HoldThePull checks.
- **Mana.** A spell has to fail for lack of mana to trigger an alert. Picking a **Mana Check Spell** adds a second check. You must also lack mana for that spell.
- **When chat reopens.** The addon retries Hold the Pull only if you're still eating or drinking. It sends Out of Mana only if you still lack mana for your chosen spell. If the alert can't go out, Any Spell checks again later and tells your group if you're still low.
- **Tank & Healer Markers.** Markers show assigned roles. Between fights, right-click a party or raid marker to hide it. Only party markers let you left-click to request a mark. The addon can't tell whether it landed.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. It skips the thank if none of that player's new buffs are left.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when Options and the Game Menu are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** Characters can share a profile. Each character keeps its own profile choice, **Mana Check Spell** and **Pause** state. **Reset Active Profile** leaves those choices, your shortcuts and your **What's New** settings in place.

### For addon makers

#### CONFIRMED in WoW Forever

The links point to [Forever UI source](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/version.txt#L1) from build 1.60.1.71309, game data from build 1.60.1.71619, and the named addons' code or field notes. Forever addons declare [interface 16001](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/HoldThePull_Camelot.toc#L1) in their `.toc` files. The UI loads [Camelot files](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings_Shared.toc#L35-L38) where specified.

##### Combat, buffs and thanks

- **Combat boundaries.** [`PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L3885-L3895) signal entry and exit without arguments or secret data. Hold the Pull [remembers an announced break](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L630-L644) and sends your interrupted message once when the fight starts if the game allows chat. It never waits for a removal event or retries the line after combat.
- **Buff visibility.** [Aura queries](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L190-L211) normally work outside combat. [Combat restrictions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L80-L88) hide even your own buffs and debuffs against ordinary enemies. Encounter, challenge and PvP match restrictions also count. A spell flagged always secret or never secret overrides the rule for individual lookups. [`UNIT_AURA`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L645-L655) can fire with hidden data. [`GetPlayerAuraBySpellID`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L397-L401) [returns nothing for a hidden buff](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L28-L31), so an empty result cannot prove it ended.
- **Runtime checks.** [`C_Secrets`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicateAPIDocumentation.lua#L119-L153) provides `ShouldAurasBeSecret()` and `ShouldCooldownsBeSecret()` for general restrictions. Use `ShouldSpellAuraBeSecret(spellID)` to check a single spell, including one flagged never secret. [`C_Spell.GetSpellCooldown`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L309-L313) also has [combat restrictions and spell exceptions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L90-L93). [`C_Timer.After` and `NewTicker`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua#L11-L37) can schedule another check. Neither timer has a secrecy flag.
- **Buff casters.** Outside combat, addons can read a buff's `sourceUnit` when present. Combat hides it along with the buff. Thanks for the Buff [reads the source](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Features/Buff-Tracking.lua#L256-L268) and [skips restricted scans](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Features/Buff-Tracking.lua#L404-L415). Hold the Pull [tries the caster ID](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/ThankBuffers.lua#L496-L501) when the source is missing and [looks up the player](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/ThankBuffers.lua#L158-L181). [`GetAuraCasterGUID`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua#L171-L187) needs a valid, readable buff and can return nothing. [After combat](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/ThankBuffers.lua#L700-L727), the addon checks remaining buffs and needs a player name before using `/thank`.
- **Battle Shout.** Thank Buffers skips the seven player ranks in [Fury skill line 256](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71619&product=wowf), rows 6087–6092 and 13219. The spell IDs are `6673`, `5242`, `6192`, `11549`, `11550`, `11551` and `25289`.

##### Mana, health and spell choice

- **Resource values.** [Current mana (`UnitPower`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2732-L2735) is [secret](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L145-L153) even [between fights](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L2251-L2256). Your [maximum mana (`UnitPowerMax`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2801-L2804) and [power type (`UnitPowerType`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2859-L2874) are readable. [Current health (`UnitHealth`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1526-L1541) is always secret. [Maximum health (`UnitHealthMax`)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L125-L128) is readable for player-controlled units. [OverpowerAlert's live test](https://github.com/theliahh/OverpowerAlert/blob/d1a21b5ac90bc5bcc3c42acd755aac3a2f566b07/docs/forever-client-research.md#L42) also found the player's health and rage hidden.
- **Display and decisions.** An addon can pass a secret value directly to a [bar](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L2592-L2596) or [text field](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1439-L1445). The addon cannot compare the value or do arithmetic with it. Full Mana Forever gives [`UnitPowerPercent`](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L3-L8) a [step curve](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L665-L681) and applies the hidden result directly to a frame's opacity. [`CurveConstants.ScaleTo100`](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1407-L1416) scales the display. Neither method lets an addon send chat when mana drops below 30%.
- **Mana errors.** [`UI_ERROR_MESSAGE(errorType, message)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua#L226-L236) is readable [during combat](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1105-L1132). Compare `errorType` with [`LE_GAME_ERR_OUT_OF_MANA`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua#L52-L60). `ERR_OUT_OF_MANA` is the text "Not enough mana". The event carries no spell ID. For an immediate alert, **Any Spell** needs just this error. For a chosen spell, [Hold the Pull checks its rank ID](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Power.lua#L15-L24) and requires [`C_Spell.IsSpellUsable(spellID)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L980-L995) to report `isUsable = false` and `insufficientPower = true`.
- **Failed casts.** [`UNIT_SPELLCAST_FAILED` and `UNIT_SPELLCAST_FAILED_QUIET`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4714-L4739) include a spell ID but no reason. [Cast details](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L115-L117) are normally readable for the player and pet. Individual spells can override that rule.
- **Class and rank.** [`UnitClass`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L911-L930) is readable for the player and group members. Of [nine classes](https://wago.tools/db2/ChrClasses/csv?build=1.60.1.71619&product=wowf), seven use [mana as their default resource](https://wago.tools/db2/PowerType/csv?build=1.60.1.71619&product=wowf). [Hold the Pull enables the option](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Power.lua#L4-L35) for Paladin, Hunter, Priest, Shaman, Mage, Warlock and Druid. The option is disabled for Warriors and Rogues. The [spell level records](https://wago.tools/db2/SpellLevels/csv?build=1.60.1.71619&product=wowf) list Lesser Heal (2050), Healing Touch (5185), Healing Wave (331) and Holy Light (635) at level 1, and Flash Heal (2061) at 20. The [picker reads the player's spellbook](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/SpellBook.lua#L25-L51).

##### Group chat and banners

- **Field results.** Full Mana Forever [requests a party or raid message without a key press](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/Core.lua#L1090-L1102). Its [dungeon tests](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/CURSEFORGE.md#L119-L123) in a group of five found that the game allowed party chat against ordinary enemies and blocked it during seven boss fights. Hold the Pull skips blocked Done and Interrupted messages.
- **Before sending.** Check that [`C_ChatInfo.InChatMessagingLockdown()`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L293-L301) is false and [`C_RestrictedActions.GetAddOnRestrictionState`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L29-L43) for [Chat (5)](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsConstantsDocumentation.lua#L13-L31) is inactive (0). Activating (1) and active (2) both stop sends. Combat (0) tracks the player taking part in a fight. Encounter (1) tracks participation in an instance encounter. Each is separate from Chat. [`ADDON_RESTRICTION_STATE_CHANGED(type, state)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L97-L107) fires before enforcement starts and after it ends.
- **Text.** [`C_ChatInfo.SendChatMessage`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L564-L577) carries the `HasRestrictions` and `RestrictedForMacroChatMessages` flags. It returns no result and has no dedicated success or failure event. A blocked send can be silent. Incoming chat events such as [`CHAT_MSG_RAID_WARNING`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L2341-L2349) can hide their payload during lockdown. Hold the Pull uses regular group chat.
- **Banners.** [`SendAddonMessage` and `SendAddonMessageLogged`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L516-L552) reject secret arguments and report [`Enum.SendAddonMessageResult`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua#L147-L166). The logged result can be absent. Success is 0, addon throttling 3, channel throttling 8 and lockdown 11. Hold the Pull [checks for chat lockdown and reads the result](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Comms.lua#L170-L191). It ignores `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted()`, which [returned true on two Forever clients while party messages arrived both ways](https://github.com/wnx82/PartyGatherRadar/commit/a69cb930ad5a1d77e2cb191201c89808dd5e9946). Ordinary combat allows sending, receiving and local display. If Chat blocks a send or the result is 11, Hold the Pull drops Done and Interrupted. When `ADDON_RESTRICTION_STATE_CHANGED` reports that Chat is inactive, it can retry a Hold for a break still in progress and recheck your chosen spell for Out of Mana. With Any Spell, the addon checks the eligible spell closest to 30% of your maximum mana. It considers spells costing 10% to 36% that are usable or report insufficient power. It retries only if you still lack the power to cast the selected spell. Local display doesn't wait. A successful send doesn't confirm another player saw the banner.

##### Roles, groups and markers

- **Assigned roles.** [`UnitGroupRolesAssigned(unit)`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1317-L1332) returns a role string. [`UnitGroupRolesAssignedEnum`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1334-L1348) returns a number. [Identity restrictions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicatesDocumentation.lua#L130-L133) leave group members' roles readable in combat. Hold the Pull [uses one configured marker per role](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/PartyMarks.lua#L3-L24) on each visible frame. Two healers can each have a triangle button. The buttons show assignments even if no mark lands. You can hide [raid markers](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/PartyMarks.lua#L81-L103) between fights without requesting a mark.
- **Role selection.** The [raid player menu](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopup/Camelot/UnitPopupMenus.lua#L70-L80) includes a role picker. [`CanShowSetRoleButton`, `InitiateRolePoll` and `UnitGetAvailableRoles`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L20-L55) check whether to show the picker, start a poll and list available roles. [`UnitSetRole` and `UnitSetRoleEnum`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L57-L89) have restrictions.
- **Role changes.** [`ROLE_POLL_BEGIN` and `ROLE_CHANGED_INFORM`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitRoleDocumentation.lua#L95-L116) report a poll and a role change respectively. The change event is synchronous. Its fields `changedName`, `fromName`, `oldRole` and `newRole` have no secrecy flag. [`PLAYER_ROLES_ASSIGNED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L827-L831) and [`GROUP_ROSTER_UPDATE`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L678-L682) are unique events without a payload. Hold the Pull [refreshes on those two events and after combat](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/HoldThePull.lua#L56-L65).
- **Leaving a group.** [`GROUP_FORMED`, `GROUP_JOINED` and `GROUP_LEFT`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L639-L677) include the category and group ID. On `GROUP_LEFT` or `GROUP_ROSTER_UPDATE`, [Hold the Pull clears manual hides](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/PartyMarks.lua#L333-L336) only when `not IsInGroup()`. Blizzard's [PartyUtil](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXMLUtil/PartyUtil.lua#L87-L90) uses that same test. A member leaving or changing roles keeps your choices intact.
- **Left-click.** A left-click on an already visible [secure button](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.xml#L3-L10) can run in combat. The [button suffixes](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L101-L137) are 1 for left and 2 for right. The suffix applies to `type`, `marker` and `action`, so `action1` and `action2` can differ. The game [checks the unit exists](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L719-L727). Hold the Pull [sets up the left button](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/PartyMarks.lua#L105-L122) before combat and [assigns its unit and marker](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/PartyMarks.lua#L149-L177) outside combat. [`SecureUnitButton_OnLoad`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L828-L838) defaults right-click to a menu. Hold the Pull uses its own `PostClick` handler on a `SecureActionButtonTemplate`.
- **Mark actions.** The [`raidtarget` handler](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/SecureTemplates.lua#L582-L603) runs without checking combat or leadership. `set` replaces a different mark and keeps a matching one. `set-unmarked` checks for an empty slot inside secure code. `clear` removes one mark and `clear-all` removes all. `toggle` clears a matching mark or sets the chosen one. The Lua code for `set` only addresses the chosen unit.
- **Changing buttons.** During [`InCombatLockdown()`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L45-L53), treat protected buttons as fixed. Forever flags [Show](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1539-L1541), [Hide](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L687-L689), [SetShown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1484-L1486), [SetPoint](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L135-L137) and [ClearAllPoints](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionResizingAPIDocumentation.lua#L22-L24) as protected. Hold the Pull waits until combat ends to show, hide or move buttons and set the unit and marker. In combat, clicking a marker does nothing and `/htp marks` asks you to try again.
- **Protected calls.** [`C_RestrictedActions.CheckAllowProtectedFunctions`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L11-L27) checks permission to call protected functions on a frame. The [secure environment](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/Blizzard_RestrictedAddOnEnvironment.toc#L3-L12) also provides [`RegisterStateDriver` and `RegisterAttributeDriver`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua#L8-L28) for rules set up before combat. [Secure handlers](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureHandlerTemplates.xml#L13-L35) can [show and hide frames](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua#L394-L408) and [change anchors](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua#L442-L497) through [restricted frame handles](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/RestrictedFrames.lua#L79-L88).
- **Combat example.** [EasyMarks Forever 0.1.11](https://edge.forgecdn.net/files/9368/759/EasyMarksForever-0.1.11.zip) uses secure `set` and `clear` buttons for the current target. It closes the wheel with a secure click handler and hides the cursor wheel on combat entry. See `EasyMarksForever.lua` lines 330–362, 425–432 and 617–618.
- **The game's right-click menu.** The [self, party and raid menus](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopup/Camelot/UnitPopupMenus.lua#L2-L72) include the [raid target option](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedMenus.lua#L43-L46). The [default visibility check](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua#L115-L117) returns true. Its [click path](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitPopupShared/UnitPopupSharedButtonMixins.lua#L2558-L2591) has no combat, encounter or leader check. [Choosing the current mark again clears it](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L697-L703). Right-clicking a Hold the Pull marker opens the hide menu instead.
- **Permissions and results.** Forever loads the [raid frame manager](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Blizzard_CompactRaidFrames.toc#L6-L7) for its UI family. The [raid frame panel](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua#L698-L704) shows marker controls in parties and limits them to [leaders and assistants](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager.lua#L601-L604) in raids. [`UnitIsGroupLeader` and `UnitIsGroupAssistant`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2023-L2054) are readable for the player. [`SetRaidTarget`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L114-L124) has restrictions and no success result or dedicated refusal event. `AllowedWhenUntainted` describes secret arguments. A refusal can be silent. Button visibility alone cannot establish who can mark.
- **Detecting changes.** [`RAID_TARGET_UPDATE`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L84-L88) is synchronous with no payload or restriction flag. It identifies neither the player nor the mark. [`GetRaidTargetIndex`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L55-L69) returns a secret value. Blizzard's [target frame](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L248-L249) [reads the index and hides a cleared mark](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua#L681-L688). Hold the Pull never uses that index to decide which marker to show.
- **Available marks.** The [gamepad controls](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadTargeting/Blizzard_GamepadTargeting.toc#L5-L7) call [`GetNextAvailableRaidTargetMarkerIndex`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RaidMarkersDocumentation.lua#L36-L53). When all marks are in use, [the cycling logic](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadTargeting/TargetLogic.lua#L33-L45) can select the first mark to move it. The [action bar](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GamepadActionBars/TargetActionBars/Shared.lua#L27-L39) uses the same rule.

##### Locations and settings

- **Location.** [`IsInInstance`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L170-L178) and [`GetInstanceInfo`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103-L120) expose the instance type without a secrecy flag. The latter also gives the difficulty ID. Blizzard compares [`party` and `raid`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXML/BossBannerToast.lua#L195-L196) and [`pvp` and `arena`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_FrameXMLUtil/PartyUtil.lua#L100-L103). [Hold the Pull maps](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Channels.lua#L3) `party` to Dungeons, `raid` to Raids and `none` to Open World. Other types have no **Works In** switch.
- **Game data.** [Map records](https://wago.tools/db2/Map/csv?build=1.60.1.71619&product=wowf) include Alterac Valley, Warsong Gulch and Arathi Basin. [Difficulty records](https://wago.tools/db2/Difficulty/csv?build=1.60.1.71619&product=wowf) include dungeon IDs 1, 184, 198, 201 and 213 and raid IDs 9 (40 players), 148 and 185 (20), 197 and 243 (10). This build lists no scenario, delve, timewalking, heroic or mythic difficulty. The [Group Finder manifest](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_GroupFinder/Blizzard_GroupFinder.toc#L6-L10) keeps that whole addon, including the scenario finder, from loading in Forever.
- **Settings layout.** The [vertical list](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingsList.lua#L52-L86) scrolls one row per element. It supports [headers and parent conditions](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L131-L177) and [subcategories](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L154-L168). `SetParentInitializer` with a condition greys out dependent rows. The [indent is 15 pixels](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1). [Further nesting](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L223-L245) adds no extra space.
- **Controls.** A checkbox can share a row with a [button](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1310-L1321), [slider](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1503-L1520), [dropdown](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1694-L1708) or [color picker](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1853-L1863). [Multi-select dropdowns](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L536-L550) store a bitmask. Several checkboxes on one row need a [custom template](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.xml#L107-L169). [Collapsible sections](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_SettingControls.lua#L1865-L1907) need their own sizing and expansion logic. Thanks for the Buff [registers its options](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Options/Options-Kit.lua#L1293-L1308) through AceConfigDialog, which supports [canvas pages](https://github.com/Gogo1951/Thanks-for-the-Buff/blob/732be7f6080ac8032b70bc57bdf82e8ade6b6cbd/Includes/Libraries/AceConfig-3.0/AceConfigDialog-3.0/AceConfigDialog-3.0.lua#L2042-L2057).
- **Game wording.** [English strings](https://wago.tools/db2/GlobalStrings/csv?build=1.60.1.71619&product=wowf) include Party Chat (`PARTY_MESSAGE`, 9975), Interrupted (10075), Raid (13154) and World (24690). "Raid Chat" and "Open World" do not appear as standalone labels. Row 10856 names the mana error text. Use the named error constant for `errorType`, never the string ID.
- **Role and marker wording.** The same string table includes `SET_ROLE` (21100) and `ROLE_CHANGED_INFORM` (21098). `ERR_INVALID_RAID_TARGET` (16177) concerns enemy players. `ERR_NOT_LEADER` (10867) is generic. `ALL_ASSIST_DESCRIPTION` (22412) describes giving everyone assistant permissions. None states a leader requirement for marking.

#### How Hold the Pull uses these checks

- **Breaks.** The [Announce When Eating or Drinking](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Comms.lua#L305-L310) switch controls the start message in group chat. Banners have their own switches. A readable expiration time can prompt a [second look](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L677-L682). The [expiry check](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Auras.lua#L402-L419) needs evidence that the meal ended. A timer alone can't settle it.
- **Groups.** [Chat prefers the regular party or raid](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Channels.lua#L47-L77) and falls back to instance chat. Banners prefer the instance group while inside. Local display of [Hold the Pull](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L1260-L1280) and [Out of Mana](https://github.com/javiergusart/hold-the-pull/blob/cf07a57e30ff502e0aee192ef2dc386da8c595c5/HoldThePull/Comms.lua#L229-L258) is immediate and independent of [chat and outgoing banners](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Comms.lua#L346-L394). Your own Done and Interrupted banners can appear even if sharing was blocked when the break started. The receiver [checks the sender](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Comms.lua#L834-L863) before showing a shared banner. Each viewer's [surname setting](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Channels.lua#L350-L367) applies to [all four banners](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Banner.lua#L101-L115).
- **Finishes.** [Announce When Done](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L154-L162) controls chat when a meal ends. [A banner alone cannot start finish chat](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Comms.lua#L447-L450). Done and Interrupted banners work independently of their chat lines. If you switch regular parties in the same dungeon group, the dungeon group still gets just one Hold the Pull banner.
- **Mana.** The addon [checks the error type](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L1849-L1856) and allows another alert after a [drink](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L362-L376) or [new fight](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L1891-L1897). For blocked chat and shared banners, it rechecks your chosen spell when chat reopens. With Any Spell, the addon checks the eligible spell closest to 30% of your maximum mana. It considers spells costing 10% to 36% that are usable or report insufficient power. It retries only if you still lack the power to cast the selected spell. The Out of Mana banner has its own display and sharing choices.
- **Thanks.** The addon [skips existing and excluded buffs](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/ThankBuffers.lua#L453-L485) and [waits until combat and casting end](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/ThankBuffers.lua#L361-L426). It counts a thank attempt toward the five-minute wait even if it can't confirm receipt.
- **Editing.** [Chat edits](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/SettingsMessage.lua#L185-L204) made during combat wait until the fight ends. Switching profiles saves drafts to the outgoing profile. Resetting one line works outside combat. Hold the Pull limits outgoing lines to 255 bytes, including the fixed opening.
- **Controls.** [Settings and pause](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Access.lua#L27-L52) wait until combat ends. Two toggle requests during the same fight cancel each other. Profile changes and resets require a new request after combat. If you try to preview a banner during a fight, you'll see a reminder to try again afterward. [Manual notes](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/WhatsNew.lua#L420-L439) can open during a fight. [Reset Active Profile](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Profiles.lua#L331-L346) [cancels](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Runtime.lua#L1904-L1905) [all waiting alerts and their notices](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Comms.lua#L142-L168).

#### UNCONFIRMED in WoW Forever

These checks need a live client. For chat and marks, have a second player record what they receive or see.

| Open question | How to check |
| --- | --- |
| Can a boss fight block a mark? | Compare the addon's party marker with the game's unit menu before combat. During ordinary fights and boss fights, test the game's unit menu separately. The addon's marker can't be clicked in combat. |
| Who can mark in a raid or party? | [Forever Target Assist](https://www.curseforge.com/wow/addons/forever-target-assist) and [Simple Raid Target Icons Forever](https://www.curseforge.com/wow/addons/simple-raid-target-icons-forever) describe raid leader or assistant rights. Test both roles and an ordinary member through the game's menu. Repeat with everyone promoted, then as a party leader and member. Check `issecretvalue(IsEveryoneAssistant())` separately. |
| Can one player have two marks, or two players share one mark? | Put a square and then a triangle on one player. Put the triangle on a second player and check both. Repeat with two healers using the same role button. Compare their marks above the characters with their markers on the group frames. |
| Does an unmarked unit return an ordinary `nil`? | Before marking, after marking and after clearing, check `issecretvalue` on the index first. Only test for `nil` on a readable result. Record when `RAID_TARGET_UPDATE` arrives. |
| Can `IsInGroup()` ever be secret? | Check `issecretvalue(IsInGroup())` on group entry, roster updates and exit, inside and outside combat. Include leaving an instance group while still in a regular party. |
| Which events fire on each role change? | Log `ROLE_CHANGED_INFORM`, `PLAYER_ROLES_ASSIGNED` and `GROUP_ROSTER_UPDATE` during manual changes and after `ROLE_POLL_BEGIN`. Compare the assigned role before and after combat. |
| Which frame changes does the client block? | On a test button, compare ordinary show, hide and move calls before and during combat. Record [`ADDON_ACTION_BLOCKED`](https://github.com/Ketho/wow-ui-source-forever/blob/e52e9b10ac9a55e7e3a7956f407da0872bf8a922/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua#L75-L84). Separately test opening an unprotected menu from a secure button's click hook. |
| Which spells stay readable, and who gets thanked? | Check each food, drink or buff with `ShouldSpellAuraBeSecret` before and during a fight. Afterward compare the surviving buff, caster name and `/thank` on both screens. Repeat after the caster moves out of sight. |
| What fires on a rejected mana cast? | Record the named mana constant and error type alongside both failed-cast events. Repeat seated, in another form and in combat. Check the watched rank's usability. The numeric error code and coverage of both failure events remain open. |
| What triggers chat lockdown outside the tested pulls? | Log Chat and Encounter states separately. Compare lockdown and delivery in [raids and raid boss fights](https://github.com/KesaObscura/FullManaForever/blob/5aa52f36fe727c17b2dd770f85442a5470d3da1f/CURSEFORGE.md#L105), in the world, on world bosses if available, and in battlegrounds. Use a separate test addon where Hold the Pull is inactive. |
| Can an addon send `RAID_WARNING` automatically? | Compare a typed warning, a button click and an automatic send under each raid role. Check the other player's screen and incoming event. |
| What location values occur in play? | Record both instance queries and the difficulty ID in each available area. Check whether an arena queue is offered and can be entered. An `arena` comparison alone doesn't establish availability. |
| Did the group see the message and banner? | Compare both screens for a chat-only break, a banner-only break and a break with both. Repeat across a fight. While in both groups, check whether `GetHomePartyInfo` supplies the [regular group's roster](https://github.com/javiergusart/hold-the-pull/blob/fff7aa04d676ec2280bb4f516f7c276ff545e7bc/HoldThePull/Channels.lua#L396-L406). |
| When can a meal be recognized again? | Compare food and drink in each language, renew a meal before it ends, then try standing up, moving, entering combat, dying or reloading. Compare the buff IDs, group and messages on both screens. |
| Which interface changes and message lengths work live? | Compare editing, opening Settings and dragging the minimap button before and during a fight. Scroll through the controls twice. Check short and accented messages near 255 bytes on both screens. |
<!-- Keep this section in sync with CHANGELOG.md. -->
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
- If you switch parties mid-break and the game identifies both parties, each hears Hold the Pull once, even if you switch back. The party you're with when you finish gets Done. If you go solo mid-break and rejoin a group before it ends, the addon may not know who heard Hold the Pull. That group may miss both the new Hold the Pull and the final Done or Interrupted alert in chat and on banners. You can still see your own Done or Interrupted banner on your screen. If your party becomes a raid, the raid gets the Done message and the shared Done banner.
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
- Reloading your interface or switching profiles won't repeat a mana alert. You can send another after you drink, start a new fight, use Reset Active Profile or log in again. You won't send one while dead or a ghost.

**Ordinary fights and boss fights**

- In ordinary fights, group chat and shared banners go out right away. During dungeon and raid boss fights, WoW Forever can block them. You can still see your own banners, including Done and Interrupted, even if sharing was blocked before you started your break.
- When the block ends, Hold the Pull goes out only if you're still on break. The addon skips blocked Done and Interrupted messages and shared banners.
- A blocked Out of Mana alert goes to the same group only if you still lack mana for your chosen spell. If the alert can't go out, Any Spell checks again later and tells your group if you're still low.
- Drinking, pausing, dying, reloading your interface, leaving the group or starting a new fight cancels a waiting mana alert.
- Changing Mana Check Spell cancels a waiting mana alert and its private notice. Switching profiles, Reset Active Profile, All Settings and Defaults on Breaks or Banners cancel all waiting alerts and their notices.
- If HoldThePull detects a block and neither the chat line nor the shared banner goes out, you get one private notice. The alert must still be on when HoldThePull checks. The notice can appear even during the block.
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

See the [changelog](CHANGELOG.md) for all changes.

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Publishing a release](docs/curseforge.md)
