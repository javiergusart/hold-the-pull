![Hold the Pull. Let healers drink.](https://media.forgecdn.net/attachments/description/null/description_536ceac3-39cc-436b-82c9-7c6e740116da.png)

# Let healers drink.

Hold the Pull 1.1.0 lets your WoW Forever group know when you stop to eat or drink and when your break ends. Anyone in the group can read the chat alerts. Groupmates with the addon can also see a Hold banner with your name in a regular party or raid.

![A healer drinks while the party waits.](https://media.forgecdn.net/attachments/description/null/description_bc667693-707e-4926-b68f-16615adef3ec.gif)

*The video and interface images are AI-assisted illustrations.* [Watch the full video](https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d)

## Getting started

1. Install **HoldThePull** for your WoW Forever installation with the CurseForge app.
2. At character select, open **AddOns** and enable **HoldThePull**.
3. Type `/htp test` in game for a private banner preview. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your installation's `Interface/AddOns` folder. The addon folder should be `Interface/AddOns/HoldThePull`. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## How a break works

**Hold.** Food and drink alerts start on under **Announcements**. Drinks normally qualify below 60% mana. Set **Only Announce Below Mana %** to 0% to turn off drink alerts. At a higher cutoff, drinks can still qualify when WoW keeps your mana reading private. Select a **Key Heal** and turn on **Only When Low on a Key Heal** if you also want the game to confirm you're short on mana for that spell.

**How long to wait.** Hold can show an estimated wait, up to the time left on the buff. **Include Time to Full** controls the chat estimate. **Banner Countdown** controls the estimate in banners. Hold waits up to one second for a reliable estimate. If it can’t give one, it leaves out the time. WoW's chat restrictions still apply.

**Done.** Outside combat, standing up or canceling early can send Done right away, even with health or mana still missing. You can stay seated. Done can go out when drink fills your mana, food fills your health, or your last meal buff ends. Sitting down with a full bar doesn't count as a refill. If a biscuit tracks both bars, both must be full and at least one must have risen during that break. When the last buff runs out on its own, Done normally waits one second. A drink can wait longer when WoW keeps your mana reading private.

**Interrupted.** Entering combat leaves your break active while a food or drink buff lasts. If the addon confirms the last buff is gone while you're still in combat, Interrupted can go to the group's enabled chat, even after `/reload`. It never uses a raid warning. If the loss is first confirmed outside combat, the usual Done rules apply.

Groupmates on 1.1.0 can see the matching Hold banner disappear without a new banner or sound when their addon receives the interruption.

**Announce When Done** starts on under **Announcements** and controls both kinds of finish. A finish goes to the group that got Hold. It can wait until you can reach that group again in a zone with alerts on. Turning off new alerts with `/htp toggle` still lets an announced break send its finish.

## Who sees the alert

Hold can use enabled party or raid chat in your regular group. If an instance group is your only group, the same settings control whether Hold goes to instance chat. Under **Where It's Active**, **Open World**, **Dungeons**, and **Raids** start on. They control the alerts you send and the addon banners you see in each zone. Break alerts stay quiet in battlegrounds and arenas.

If WoW allows it, groupmates with the addon can see a Hold banner in your regular party or raid. Under **Banners**, **Send Banner to Group**, **Show Banners From Others**, **Banner Countdown**, and **Play Sound With Banner** start on. A Hold that reaches you during combat skips the banner and sound. If you saw the Hold earlier, a matching Done banner can appear silently after combat when the sender has ordinary group chat off and uses banners for Done.

Under **Chat**, **Party Chat Line** and **Raid Chat in Raids** start on. **Raid Warning When Lead or Assist** starts off. If you turn it on and lead or assist a regular raid, Hold can use a raid warning. That Hold skips ordinary raid chat and the addon banner. Done uses ordinary raid chat when it's on. With raid chat off, Done can follow the original warning if you still lead or assist that raid.

![An illustrated Hold banner above the party chat message.](https://media.forgecdn.net/attachments/description/null/description_4d901122-316d-40b7-925a-323cd0939f02.png)

## Set your chat messages and shortcuts

Under **Chat**, you can set each of the three lines.

| Setting | Default chat line |
| --- | --- |
| **Group Chat Line** | `Hold the pull, eating/drinking (food/mana break).` |
| **Done Chat Line** | `Done eating/drinking.` |
| **Interrupted Chat Line** | `Break interrupted, back in the fight.` |

Press Enter or leave the box to save your line. If you edit in combat, the new line takes effect when combat ends or you reload your UI. Hover to see what will be saved. The addon drops colors, icons, and line breaks and uses the default if no text remains. Outside combat, **Reset** restores just that line's default.

Under **Access**, **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click either shortcut for Settings or right-click to toggle the addon. The Addon Compartment is the numbered list below the minimap's day/night icon. Turning off its shortcut takes effect after `/reload`.

Both `/htp` and `/holdthepull` open Settings and accept `help`, `test`, `toggle`, and `whatsnew`.

## What's new in 1.1.0

Type `/htp whatsnew` for the full notes, even in combat or an instance. After an update, **Show What's New** under **General** opens unread notes once loading is finished and you're out of combat and instances, with Settings and the game menu closed. The setting starts on. Turning it off skips the current version. Turning it back on resumes automatic notes with the next unread update. A fresh install skips the pop-up.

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

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

jeglr directs and maintains Hold the Pull. AI wrote most of the code, tests, and documentation and assisted with the art. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE)
