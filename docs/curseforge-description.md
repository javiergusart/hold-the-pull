![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/9efd1e050454b79ee07e8ce57b7373601830e5ca/docs/images/hold-the-pull-banner.png)

Hold the Pull tells your WoW Forever group when you stop to eat or drink, finish a break, get interrupted or run out of mana. Everyone in your group can read chat. Only players with Hold the Pull can see banners.

## Break alerts

Type `/htp` and select **Breaks** under **HoldThePull**. Use **Enable Breaks** for group chat. In the **Works In** row, choose where to post. **Dungeons**, **Raids** and **Open World** all start on. The addon stays quiet about breaks when you're solo or in a battleground.

- **Announce When Eating or Drinking** tells your group when you start a meal the addon recognizes between fights. If you set **Only Announce Below Mana %** to 0%, the new switch follows your old eating setting. Otherwise, it stays on if either announcement was on.
- **Announce When Done** posts when your food or drink runs out or you move away.
- **Announce When Interrupted** posts once when combat interrupts your break. If the game blocks chat, the addon skips this message.

All three start on. Done and Interrupted only post for breaks you announced in chat.

## Out of Mana

If your class uses mana, turn on **Announce When Out of Mana** under **Breaks**. Your group gets a chat message when a spell fails for lack of mana. The **Out of mana** banner works even with this message off.

- **Any Spell** is the default. The game's “Not enough mana” message triggers the alert.
- Turn on **Announce When Out of Mana** to choose a **Mana Check Spell**. You'll get an alert only if you also lack mana for that spell. The choice still applies to banners if you turn chat back off.
- **Highest Rank** follows trained ranks. Pick a specific rank to keep checking it.
- Your spell choice is shared by all your characters. **Previous spell unavailable** means this character can't use the saved spell or rank. Learn it, pick another spell or choose **Any Spell** to get alerts.
- After a mana alert, you won't send another until you drink or start a new fight. You won't send one while dead or a ghost. Dying cancels a waiting alert.
- Mana chat starts off and uses **Works In** under **Breaks**. If you had mana chat on, each place you muted stays muted until you change that location. Changing **Enable Breaks** or **Announce When Out of Mana** clears all old mana mutes.

## Chat and banners

![Elowen's break banner and four party messages for starting, finishing or interrupting a break and running out of mana.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/cd9e17e3107c6ffea5c1430c4849d859a0e20a14/docs/images/hold-the-pull-chat.png)

Group chat goes to your regular group, or to instance chat if that's your only group. Old party and raid chat mutes stay in place until you change **Enable Breaks**, change a **Breaks** location or reset.

Banners look like raid warnings, but the addon never sends a raid warning. Only players with Hold the Pull see them. Banners follow your game's surname setting.

| Banner | When it appears | Example |
| --- | --- | --- |
| Hold the pull | You start eating or drinking between fights. | Hold the pull, Elowen is eating/drinking. |
| Done | Your food or drink runs out or you move away. | Elowen is done eating/drinking, ready. |
| Interrupted | A fight cuts your break short. | Elowen's break was interrupted, back in the fight. |
| Out of mana | A spell fails because you lack mana. | Elowen is out of mana. |

**Enable Banners** works only in a party or raid, even with group chat off. The **Banners** page has its own **Works In** row.

Find the event on the left and read across its row. The first three columns each have a switch at the top. Use it to turn the whole column on or off. All three switches and the boxes beneath them start on.

- **See my own banners** shows your alerts on your screen, even if you share nothing.
- **Share my banners with my group** sends your alerts to other players with Hold the Pull. Inside an instance, your instance group gets them if you have one. Otherwise, they go to your regular group.
- **See my group's banners** shows alerts other players share with you.

The last column, **Banner sounds**, has one box per event. Sound applies to both your banners and your group's. Only **Hold the pull** starts with sound on. If you muted your own or your group's banners before updating, that mute applies only to **Hold the pull** until you change its sound setting or reset.

Click **Preview Banner** for a sample only you can see. It uses the **Hold the pull** sound setting, even solo, paused or with banners off. The preview waits until combat ends.

### During a fight

You can share and see banners in ordinary fights. Your own banners appear right away. Forever blocked automatic party messages in seven 5-player dungeon boss fights. Interrupted and Out of mana banners may arrive after the fight. Raid boss fights haven't been tested.

- When chat reopens, the addon retries **Hold the pull** only if you're still on break. It skips any **Done** message or shared **Done** banner it couldn't send when the break ended.
- The addon skips blocked **Interrupted** chat. The **Out of Mana** message waits for chat to reopen. You must still be alive and in the same group. If you picked a spell, you must still lack mana for it.

## Make the chat lines yours

On the **Breaks** page, turn on an announcement to edit the chat line below it. Eating and drinking share one line. Your edits don't change banners.

- **Break Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.`
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`
- **Out of Mana Chat Line** defaults to `Out of mana, need a drink.`

Press Enter to save. Edits made during a fight take effect after combat. Between fights, click **Reset** beside a chat line to restore that line without a confirmation.

The addon updates the old defaults for **Break Chat Line** and **Done Chat Line** once. If you type the old wording back in, it stays.

## Thank Buffers

**Enable Thank Buffers** starts off. On the **Thank Buffers** page, turn it on and choose where it works. Solo or grouped, the addon tries to `/thank` players who give you new buffs. It waits until you finish fighting or casting. After a fight, it checks the buffs you still have.

The addon skips buffs under 30 seconds, Battle Shout and most buffs you get just by standing nearby. It waits five minutes before thanking the same player again.

## Tank & Healer Markers

**Enable Tank & Healer Markers** starts off. If you use raid frames for your party, turn it on to see a square for each assigned tank and a triangle for each assigned healer. If the frame is tall enough, the marker sits just below the role icon. You can change both icons on the **Tank & Healer Markers** page.

The icons show assigned roles. They can't tell you which marks are already on players. You choose who to mark by clicking. If roles change during a fight, the icons update afterward.

- Left-click an icon to ask the game to mark that player, even during a fight. If the game allows it, the new mark replaces a different one. Outside combat, the icon disappears after you click unless **Always Show Markers on Frames** is on.
- Between fights, right-click an icon and choose **Hide this icon** or **Hide all icons**. The icons stay hidden even if someone else leaves or changes roles. Leaving the group completely or reloading your interface clears your choices.
- Where markers are on, type `/htp marks` to hide all party icons. If none are showing, it brings them back. During a fight, you'll see a reminder to try again afterward. To restore all hidden icons between fights, click **Show** beside **Bring Back Hidden Markers on Frames** on the **Tank & Healer Markers** page.
- In a raid group, icons for assigned tanks and healers are for display only. Clicking them does nothing. **Raids** under **Works In** means raid instances. For a raid group outdoors, use **Open World**.

## Settings and shortcuts

![Settings with all features turned on. Mana chat, thanks and markers start off.](https://raw.githubusercontent.com/javiergusart/hold-the-pull/919f8579a26ef41985c9d83252a611276f93eda3/docs/images/hold-the-pull-settings.png)

*This illustration shows every feature turned on. Mana chat, thanks and markers start off. In 1.3.0, Thank Buffers and Tank & Healer Markers each have their own page.*

Type `/htp` or `/holdthepull` to open the main **HoldThePull** page. Choose **Breaks**, **Banners**, **Thank Buffers** or **Tank & Healer Markers** from the list on the left. Each page has its own **Works In** row with **Dungeons**, **Raids** and **Open World** side by side.

- `/htp help` lists the commands. `/htp test` previews the banner. During combat, requests to open Settings, preview a banner or use `/htp toggle` wait until the fight ends.
- `/htp toggle` pauses or resumes alerts, banners, thanks and marks together. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle alerts, banners, thanks and marks. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. After an update, the notes appear in the open world between fights with Settings and the game menu closed. Turning this off skips the current update. Read the notes any time with `/htp whatsnew`.

Only you see chat notices with the gold `HoldThePull:` prefix and salmon text. If you use `/htp marks` between fights while the addon is paused, you'll see `HoldThePull: Type /htp toggle to resume first.` When you resume, you'll see `HoldThePull: Back on.`

### Reset all settings

Between fights, open the main **HoldThePull** page and click **Reset HoldThePull to Default Settings**.

> Are you sure you want to reset all HoldThePull settings? Your chat lines and spell choice will return to their defaults. HoldThePull will resume.

- Click **Reset** to restore all defaults, including your chat lines, spell and marker choices. This also discards drafts, clears old mutes and resumes the addon. Your minimap button stays in place.
- Click **Cancel** or press Escape to keep your settings.

## Get started

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How WoW Forever works for addons

### What Hold the Pull can and can't do in Forever

- **Dungeons, raids and the world.** The game identifies your location. Breaks, Banners, Thank Buffers and Tank & Healer Markers each have their own **Works In** settings. All stay off in battlegrounds.
- **Food and drink.** Between fights, Hold the Pull can tell your party or raid when you start a food or drink it recognizes. It stays quiet when you're solo.
- **Finishing a break.** Hold the Pull treats your break as over when your food or drink runs out or you move away. A buff hidden during a fight doesn't tell the addon that your meal ended.
- **Group chat.** Everyone in your group can read your messages, even without Hold the Pull. The addon can't confirm delivery.
- **Banners.** Only players with Hold the Pull see these alerts. They look like raid warnings. Each player chooses which banners to see, share and hear.
- **Combat.** You can send and receive banners during ordinary fights. You see your own banners right away, even when the game blocks sending.
- **Dungeon and raid bosses.** Forever blocked automatic party messages in seven 5-player dungeon boss fights. The addon skips blocked Done messages, shared Done banners and Interrupted chat. Raid boss fights haven't been tested.
- **Mana.** The game reports "Not enough mana" even in a fight. It hides your current mana and health, so the addon can't tell when either bar fills.
- **When chat reopens.** The addon retries blocked mana chat if you're alive, still in the same group and still eligible. If you picked a spell, you must still lack mana for it.
- **Tank & Healer Markers.** Icons show assigned roles. Left-click a party icon to ask for a mark, even in a fight. The addon can't tell whether it landed. Icons update after combat. Raid icons only show roles.
- **Thank Buffers.** Solo or grouped, Hold the Pull can try to thank a player it recognizes as the source of a new buff. After a fight it checks the buffs you still have.
- **What's New.** With **Show What's New** on, update notes appear in the open world between fights when your menus are closed. You can read them any time with `/htp whatsnew`.
- **Settings.** Updates keep your saved choices, including muted chat. Between fights, you can confirm a full reset on the main **HoldThePull** page. This restores the defaults and resumes the addon. Your minimap button stays in place.

## What's new

Version 1.3.0 · This is a big update! I've spent a lot of time ironing out the details. To everyone who's downloaded HoldThePull so far, thank you so much for your support. Feedback is always appreciated.

**New**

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

**Improved**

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

**Fixed**

- You can read the full Announce When Eating or Drinking label. Checkboxes sit to the left of their labels, with chat lines and spell choices underneath.
- When you reopen Settings, the chat fields reset their alignment to the left. Break Chat Line reserves space for the fixed opening.
- Thank Buffers no longer thanks everyone around you when you log in, reload or leave a dungeon.
- Announce When Done tells your group when your meal ends or you move away. It no longer waits for full mana, which the game hides.
- If a fight starts during a break you announced in chat, your interrupted message posts once. If the game blocks chat, the addon skips that message.
- Rejoining the same party no longer sends alerts you had turned off when the break ended. This applies to Done chat and the Done and Interrupted banners.
- Preview Banner shows a sample only to you. It uses the HoldThePull sound setting even when you hide your own banners.

See the [changelog](https://github.com/javiergusart/hold-the-pull/blob/main/CHANGELOG.md) for all changes.

## Feedback, credits, and license

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
