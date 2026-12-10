# Changelog

## v1.1.0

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

## v1.0.0 — 5 December 2026

First public release for WoW Forever.

- Registers one native Settings category and requests it with `/htp` or `/holdthepull`. Both commands accept `help`, `test`, and `toggle`. The LibDBIcon minimap button callback requests Settings on left-click and toggles the addon on right-click.
- Registers a separate shortcut through `AddonCompartmentFrame:RegisterAddon`. Both shortcut settings are on by default. Turning off **Show in Addon Compartment** makes the addon ignore clicks and skip registration on UI reload.
- When the addon recognizes your food or drink buff, it can send a Hold. **Only When Grouped** starts on in WoW Forever. The default drink threshold is 60% mana, and you can also choose to check whether you have enough mana for a selected heal.
- Chooses home party or raid chat when group checks identify a home group. When you opt in, the addon selects native raid warning only in a home raid, for a raid leader or assistant subject to its own warning interval. If its checks select no native warning, it can use enabled ordinary raid chat. Dungeons, raids, and the open world are enabled by default. PvP instances stay silent.
- When the realm allows addon messages, other addon users in your home party or raid can see a raid-warning-style banner. Choosing native raid warning skips the addon banner for that Hold. Separate settings control sending and whether the recipient's addon requests a banner, includes an estimate, or requests sound. **Preview Banner** and `/htp test` request a preview on your client.
- Estimates time to full from measured health or mana gains and the time between them, capped by the remaining buff duration. Hold omits the time when the addon cannot calculate it. With both time options off, Hold skips the sampling wait.
- The **Group Chat Line** setting edits the Hold text that goes out in chat. **Reset** restores the default line.
- With **Announce When Done** on, the addon posts `Done eating/drinking.` on an eligible route when you move, fill the tracked resources, or lose the last recognized buff. It adds a one-second wait when its readings indicate natural expiry. When combat starts, readings become unclear, or the group changes, the addon can post a pending Done on an eligible route.
- Treats a recognized buff refresh during a tracked break as part of the same break for Hold and Done. On UI reload it checks saved state and new readings before resuming. The starting mana threshold alone is insufficient to trigger Done during drink recovery after a reload.
- **Thank Buffers** is off by default. When enabled, it attempts `THANK` when it can identify another player as the caster of a helpful buff. It skips PvP instances and ignores the emote API's return value.

### Break detection and delivery

- Recognizes food and drink by 43 recorded spell IDs, or by the `Food` and `Drink` names. A drink can start a Hold when **Announce When Drinking** is on, the usual group and zone checks allow it, and mana is below the threshold (60% by default). At 0%, drinks never trigger Hold. With **Only When Low on a Key Heal** on, the game must also report insufficient mana for the selected heal. Rechecks on mana and aura events and can send a new Hold after a readable gap between buffs.
- Uses WoW's `HasExpired` check to detect buff expiry and treats secret or unreadable durations as unknown. Uses the full mana reading at the announcement cutoff.
- Skips addon sends with a secret channel or message. It tracks a banner Hold for pairing with Done when `C_ChatInfo.SendAddonMessage` returns `Success`. Ordinary chat has separate routing and settings checks.
- Restores saved home-group history and applies the group observations recorded during startup. It rechecks conflicting readings before using the saved state. The addon uses readable party GUIDs and observed departures to match Done to the group recorded for Hold.
- Starts a fresh roster check with each Hold in a group.
- Rejects names that match WoW's localized `UNKNOWNOBJECT` placeholder when matching group members or buff casters.
