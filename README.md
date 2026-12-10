![Hold the Pull. Let healers drink.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.1.0

Give your WoW Forever party or raid a heads-up when you stop to eat or drink. Your group can read the alert in chat, even without the addon. Players in your regular party or raid who use Hold the Pull can also see a banner with your name.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install and try it

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**. [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner on your screen. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your WoW Forever installation's `Interface/AddOns` folder. The addon folder should be `Interface/AddOns/HoldThePull`. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## When your group gets Hold

Food and drink alerts start on. Food can send Hold even at full health. Drinks normally qualify below 60% mana. Under **Announcements**, set **Only Announce Below Mana %** to 0% to turn off drink alerts. At a higher cutoff, a drink can still qualify when WoW keeps your mana reading private. Pick a **Key Heal** and turn on **Only When Low on a Key Heal** to also require WoW to confirm you're short on mana for that spell.

Hold can include an estimate of how long you need, up to the time left on the buff. Use **Include Time to Full** for chat and **Banner Countdown** for banners. Hold waits up to one second for a reliable estimate. If it can’t give one, it leaves out the time. If the alert has nowhere to show an estimate, it skips the wait. WoW's chat restrictions still apply.

Another bite or drink during the same break still counts as one break. A new break can get its own Hold after your food and drink buffs have cleared. The addon can pick up an existing break after `/reload` without repeating Hold.

## When your group gets Done or Interrupted

With **Announce When Done** on, a break you announced can send a finish to the same group. The setting starts on under **Announcements**.

Outside combat, standing up or canceling early can send Done right away, even with health or mana still missing. If WoW temporarily hides part of your meal, Done can wait until the addon can tell the break ended. You can stay seated. Done can go out when drink fills your mana or food fills your health. If a biscuit is refilling both bars, both must be full and at least one must have risen during that break. A fresh drink needs its own refill.

When your last food or drink buff runs out on its own, Done normally waits one second. A drink can wait longer if WoW keeps your mana reading private. Starting another drink while Done is waiting can postpone the message until the break ends.

Your break continues if you enter combat while a food or drink buff is still active. Health or mana changes during the fight won't count as a refill. If the addon confirms the last food or drink buff is gone while you're still in combat, the original group can get Interrupted in its enabled chat. That applies after `/reload` too. If the loss is first confirmed outside combat, the usual Done rules apply. Interrupted never uses a raid warning.

Groupmates on 1.1.0 can see the matching Hold banner disappear without a new banner or sound when their addon receives the interruption.

## Who sees the alerts

| Where you are | What players see |
| --- | --- |
| Regular party or raid | Hold can use enabled party or raid chat and show an addon banner. A Hold sent as a raid warning skips the ordinary chat line and addon banner. |
| Instance group | Chat goes to your regular party or raid if you have one. Otherwise, the addon uses instance chat and the matching party or raid setting. |
| Solo | Break alerts stay quiet. Commands still work. |
| Battleground or arena | Break alerts stay quiet. |

**Where It's Active** controls your break alerts and the addon banners you see in each zone. **Open World**, **Dungeons**, and **Raids** all start on. WoW controls the group chat and raid warnings you see from others.

In a regular raid, **Raid Warning When Lead or Assist** lets a raid leader or assistant send Hold as a WoW raid warning. That Hold skips the addon banner. If you aren't leading or assisting, Hold can still use your enabled raid chat or addon banner.

If you receive Hold during combat, the addon skips its banner and sound. If you saw Hold earlier, you can still get a silent Done banner after combat. With ordinary chat off, Done can use its original addon banner or raid warning if available. A Done banner needs a matching Hold that your addon still remembers. After `/reload`, the banner can still appear if the addon recognizes the original group and sender in time. Moving into a zone with alerts off can clear the remembered Hold.

If you leave a group before Done can go out, it can still reach that group when you return in a zone with alerts on. If your regular group and instance group each got a Hold, each can get a Done. After a party becomes a raid or a raid becomes a party, a chat finish needs chat enabled for the new group type.

## Settings and commands

Use `/htp` or `/holdthepull` to open Settings. Both accept the same commands. Opening Settings, previewing the banner, and toggling alerts wait until combat ends if needed. Your alert and shortcut choices are saved through `/reload` and logout.

| Command | What it does |
| --- | --- |
| `/htp help` | Lists the commands in your chat. |
| `/htp test` | Runs **Preview Banner** on your screen with your chosen sound setting. |
| `/htp toggle` | Toggles **Enable HoldThePull** and prints `New alerts are on.` or `New alerts are off.` in your chat. |
| `/htp whatsnew` | Opens the notes for your installed version, even in combat or an instance. |

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Allows new alerts, incoming banners, and the Extras you turned on. A break you already announced can still send its finish with this off. |
| General | **Show What's New** | On | Opens unread update notes automatically after an update. |
| Announcements | **Announce When Drinking** | On | Sends Hold for drinks that meet your settings. |
| Announcements | **Announce When Eating** | On | Sends Hold for food the addon recognizes. |
| Announcements | **Announce When Done** | On | Sends Done or Interrupted at the end of an announced break. |
| Announcements | **Include Time to Full** | On | Adds the estimated wait to the Hold chat line when it fits. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the drink cutoff from 0% to 100%, in steps of 5 percentage points. |
| Announcements | **Only When Low on a Key Heal** | Off | Checks whether the game says you need more mana for your chosen heal. |
| Announcements | **Key Heal** | None Selected | Picks a learned spell for the check. |
| Chat | **Party Chat Line** | On | Sends break alerts in party chat, or in instance chat for an instance party. |
| Chat | **Raid Chat in Raids** | On | Sends break alerts in raid chat, or in instance chat for an instance raid. |
| Chat | **Raid Warning When Lead or Assist** | Off | Allows WoW raid warnings when you lead or assist your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking (food/mana break).` | Sets the Hold text. |
| Chat | **Done Chat Line** | `Done eating/drinking.` | Sets the chat text for a normal finish. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | Sets the chat text for a break cut short in combat. |
| Banners | **Send Banner to Group** | On | Shares Hold banners with addon users in your regular party or raid. |
| Banners | **Show Banners From Others** | On | Shows Hold banners from groupmates in enabled zones. |
| Banners | **Banner Countdown** | On | Includes the estimate in Hold banners you send or see. The number stays as it was when Hold went out. |
| Banners | **Play Sound With Banner** | On | Plays a sound for each distinct Hold banner and for the preview. |
| Banners | **Preview Banner** | Button | Show a Hold banner on your screen. It plays a sound if Play Sound With Banner is on. |
| Where It's Active | **Dungeons** | On | Allows alerts while grouped in dungeons. |
| Where It's Active | **Raids** | On | Allows alerts while grouped in raid instances. |
| Where It's Active | **Open World** | On | Allows alerts while grouped outside instances. |
| Access | **Show Minimap Button** | On | Shows the button beside the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut in the numbered list under the minimap's day/night icon. |
| Extras | **Thank Buffers** | Off | Try /thank when another player casts a buff on you, even while solo. Skips nearby auras, totem buffs, battlegrounds and arenas. |
| Extras | **Show Fortitude Icon** | Off | See who has Power Word: Fortitude or Prayer of Fortitude. |

Under **Chat**, press Enter or leave the box to save your line. If you edit in combat, the new line takes effect when combat ends or you reload your UI. Hover to see what will be saved. The addon drops colors, icons, and line breaks and uses the default if no text remains. Outside combat, **Reset** restores just that line's default.

Left-click the minimap button or the shortcut to open Settings. Right-click either to toggle the addon. When you switch off **Show in Addon Compartment**, the existing shortcut works until `/reload`.

## Preview

https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d

![Illustration of Elowen's Hold banner above the party chat line](docs/images/hold-the-pull-preview.png)

*The video and image use AI-assisted illustrations and a simplified recreation of the game interface.*

## What's new in 1.1.0

Type `/htp whatsnew` for the full notes. A fresh install skips the pop-up. After an update, the notes wait at least five seconds after you enter the world. They open outside combat and instances once loading is done and Settings and the game menu are closed. Turning off **Show What's New** under **General** skips the current version. Turning it back on resumes automatic notes with the next unread update. [Full 1.1.0 changelog](CHANGELOG.md#v110)

### New

- If your last food or drink buff disappears in combat, your group can get Interrupted instead of Done. Announce When Done is on by default.
- Interrupted goes to the original group's enabled party, raid, or instance chat. It never uses a raid warning.
- Your group sees the Interrupted chat line without the addon's name in front.
- An interruption can silently clear a groupmate's matching Hold banner if their updated addon can still find it.
- An interruption can clear a Hold you already sent even after you turn off Send Banner to Group.
- An interruption can clear the original Hold if the same party becomes a raid or the same raid becomes a party.
- If you reload in combat, Interrupted can still go out when the addon confirms your last meal buff is gone.
- Under Chat, edit Done Chat Line to change “Done eating/drinking.”
- Under Chat, edit Interrupted Chat Line to change “Break interrupted, back in the fight.”
- Press Enter or leave the message box to save your edit. If you edit in combat, the new line takes effect when combat ends or you reload your UI.
- Outside combat, click Reset beside a message to restore that line's default.
- Leaving a message blank also restores its default.
- What's New shows unread update notes at least five seconds after you enter the world.
- Automatic notes wait until loading ends and the game screen is visible.
- Automatic notes wait until you're out of combat and outside instances.
- Automatic notes wait for Settings and the game menu to close.
- Fresh installs start quietly and skip the notes for the installed version.
- Show What's New starts on under General. Turning it off skips automatic notes for the current version.
- Turn Show What's New back on to see automatic notes with the next update you haven't read.
- Use /htp whatsnew to read the notes yourself, even in combat or an instance.
- Scroll through the notes under gold headings, with a dash beside each change.
- Drag the title bar to move the notes. The window remembers where you put it.
- Drag the lower-right corner to resize the notes. The window remembers its size.
- The window stays on screen when you change your resolution or UI scale.
- Five uninterrupted seconds of reading outside combat mark the notes as read for all your characters.
- Click either Close button outside combat to mark the notes as read sooner.
- Escape closes the notes. If they're still unread, they can reopen the next time you enter the world.
- Entering combat closes the notes. Unread notes can return when it's safe.
- Closing Settings can dismiss the notes without marking them as read.

### Improved

- Hold waits up to one second for an estimate. If none is ready, Hold leaves out the time.
- A late update from WoW no longer adds a full second to Done if the addon knows when your buff ran out.
- Solo breaks are always quiet. Only When Grouped was removed from General. It used to start on, and turning it off printed alerts to your own chat.
- Your other settings carry over from 1.0.0, including your custom Group Chat Line.
- Two breaks close together from the same player can each show a Hold banner and play a sound.
- Hold banners, Preview Banner, and /htp test follow your WoW surname setting.
- Message boxes use the space beside Reset so you can see more of what you type.
- Hover over a chat message in Settings to see the text that will be saved. A blank box shows the default.
- The Party Chat Line tooltip now explains that an instance party uses instance chat.
- The Raid Chat in Raids tooltip now explains that an instance raid uses instance chat.
- The Only Announce Below Mana % tooltip explains what happens at 0% and when WoW hides your mana.
- The Key Heal tooltip tells you where your chosen spell is used.
- The Only When Low on a Key Heal tooltip explains that you must be short on mana for your chosen heal.
- The Include Time to Full tooltip says the estimate must fit in chat and can only count the time left on your buff.
- The Banner Countdown tooltip explains that the time shown on the banner stays the same.
- The Play Sound With Banner tooltip explains that a new Hold banner can play a sound.
- The Preview Banner tooltip tells you which setting turns on sound for the preview.
- The Raid Warning When Lead or Assist tooltip explains when a Hold can use a raid warning.
- The Send Banner to Group tooltip says who in your party or raid can receive your banner.
- The Show Banners From Others tooltip says whose banners you can see.
- /htp help lists each command on its own line.
- /htp toggle tells you whether new alerts are on or off. A break you already announced can still send its finish.
- WoW's AddOns list shows 1.1.0 even when you install the files directly from GitHub.
- Standing up or canceling early outside combat still sends normal Done when the break ends, even with mana missing.
- The addon does less work when unrelated buffs change, a Hold banner repeats, or a raid roster has many active Holds.

### Fixed

- Entering combat could send Done too soon. Hold now stays active if your buff lasts through the fight, and ending the break afterward still uses Done.
- A fight could interfere with refill checks. Health or mana gained during combat no longer counts toward Done.
- Dying could send Done on its own. The addon now waits for the break to end.
- A loading screen could trigger Done early. The addon now checks whether the break actually ended.
- Changing groups could announce Done mid-break. The group that saw Hold now waits for a real finish.
- Turning off Enable HoldThePull could send Done early. An announced break now keeps going until it ends.
- Eating at full health could send Done as soon as you sat down. A full bar at the start no longer counts as a refill.
- Drinking while WoW hid your mana could send Done early. After the buff ends, Done can wait for a readable mana bar.
- Losing one food or drink buff could send Done early when WoW hid another. The addon now checks the rest of the meal.
- A biscuit could count as a refill without a gain. When it tracks both bars, both must be full and at least one must have risen for a refill to count.
- Done could stay quiet after your bars filled. The addon now checks for a refill while you’re still sitting.
- A quick refill just before Hold could go unreported. Done can now follow Hold when the same meal filled your bars.
- Turning off new food or drink alerts mid-biscuit could drop a bar from its refill check. An announced meal keeps tracking the bars it started with.
- A drop in maximum health or mana could look like a refill. Only an actual gain counts.
- Moving while WoW hid a meal buff could send Done too soon. Done now waits until the addon can confirm it was the same meal.
- Moving just as Hold appeared could immediately send Done. A later move can still end the break.
- A refreshed or replacement drink could get credit for an earlier refill. It now needs its own gain.
- A waiting Done could go out after you refreshed or replaced your drink. It can now wait until the renewed break ends.
- Combat, a settings change, a party becoming a raid, or a UI reload could cut short the usual one-second wait after the buff ran out. The wait now carries through.
- Done could go out in a zone with alerts off. It now follows Open World, Dungeons, and Raids under Where It's Active.
- A waiting Done could be lost when you left the group. It can now reach the original group when you return.
- One group could miss Done if your regular group and instance group each got a Hold. Each can now get its own finish.
- Short breaks could miss Hold while waiting for an estimate nobody would see. Hold can now go out as soon as the break qualifies.
- Hold and Done used to wait up to five seconds after another raid warning. That wait is gone.
- An available raid warning could wait for an estimate meant for a banner. The warning now goes out without that wait.
- A replacement drink could miss its estimate when the previous drink's time ran out. The new drink gets its own time to measure.
- Hold could wait twice for an estimate after a UI reload or a brief gap in what WoW showed. When the addon recognizes the same break, it keeps the original deadline.
- Hold could give a time even after your health or mana dropped. It now waits for fresh gains before giving an estimate.
- A drink that qualified before loading could miss its timed Hold if it refreshed before WoW showed your zone. That Hold can now go out.
- A new drink after loading could use the previous drink's mana. Its own readings now decide whether to announce and what wait to show.
- Groupmates with surnames could miss banners. The addon now matches full names, including players who share a first name.
- One unreadable name could block another player's banner. Banners from groupmates the addon can identify still get through.
- Reloading could lose a matching Done banner. It can now appear silently if the addon recognizes the same group and sender in time.
- A repeat Hold could sound again after a matching Done banner. Once the addon matches the finish, repeats stay quiet for ten seconds, even across a reload in the same group.
- Show in Addon Compartment could miss your shortcut when WoW hid a list that already had entries. The shortcut can now join that list.
- Turning off Show in Addon Compartment could leave a shortcut that ignored clicks. It now works until you reload.
- The minimap tooltip could stay open after combat if another addon also showed the shortcut. It now closes after combat if you've moved away.

### Extras

- Find Extras at the bottom of Settings.
- Your Thank Buffers choice carries over from 1.0.0.
- Turn on Show Fortitude Icon to see who has Power Word: Fortitude or Prayer of Fortitude. This setting starts off.
- The Fortitude icon appears inside the top-right corner of each buffed player's Blizzard raid-style party frame.
- Hover over the Fortitude icon to see WoW's buff tooltip, with time left when available. The icon can stay visible if WoW can't show the tooltip in combat.
- You can click the party frame through the Fortitude icon.
- A fresh Fortitude buff can keep the icon visible past the old buff's end time.
- The Fortitude icon updates when a party member comes back into range.
- The Fortitude icon could stay on a party member after the buff ran out. It now rechecks at the end of the buff when WoW shows its time left.
- The Fortitude icon updates when WoW lets the addon see a party member's buffs again.
- When WoW reports that Fortitude ended, the icon can clear even if the player's range or other buffs are hidden.
- Thank Buffers can now thank groupmates whose buffs it used to mistake for your own.
- Thank Buffers skips buffs you get just by standing near a paladin or a shaman's totem. Retribution Aura used to use up the thank for a later Blessing.
- Outside combat, Thank Buffers tries /thank as each player's buff lands. It used to wait two seconds between players.
- Reloading your UI could let Thank Buffers try again a little early. It now keeps the full five-minute wait.
- Thank Buffers uses the caster's full name for /thank, so players who share a first name stay separate.
- Thank Buffers checks refreshed buffs as well as newly applied buffs.
- Thank Buffers could miss a buff outside combat if the caster's name wasn't ready yet. It now checks the same buff once more.
- Thank Buffers can try again after combat if WoW hid the caster and the buff is still active.
- Thank Buffers can try again after combat if WoW blocked a buff check and the buff is still active.

Both Extras start off. Thank Buffers can thank players while you're solo or in a zone where you've turned off break alerts. It skips battlegrounds and arenas.

Thank Buffers also skips group effects such as Trueshot Aura and Tranquility. It can still thank the caster of Fortitude, Battle Shout or Bloodlust.

During combat, Thank Buffers remembers each caster it can identify for up to 30 seconds and tries /thank when combat ends. After each attempt, it waits at least five minutes before trying again for that player.

**Show Fortitude Icon.** The icon appears inside the top-right corner of each buffed player's Blizzard raid-style party frame. Hover over the icon to see WoW's buff tooltip, with time left when available.

## Feedback, credits and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Testing and WoW Forever compatibility](tests/README.md) · [Publishing a release](docs/curseforge.md)
