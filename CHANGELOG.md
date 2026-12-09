# Changelog

## v1.1.0

### New

- If your last food or drink buff ends in combat, Announce When Done uses Interrupted. The setting is on by default.
- Interrupted goes to the original group's enabled party, raid, or instance chat, even if Hold used a raid warning.
- Interrupted appears in chat without an addon prefix.
- Groupmates using the updated addon can see the matching Hold banner disappear silently when your break is interrupted.
- An interrupted break can clear its matching Hold after you turn off Send Banner to Group.
- An interrupted break can clear its matching Hold after your party becomes a raid or your raid becomes a party.
- Interrupted can still go out if you reload in combat and the addon confirms your meal buff is gone.
- Edit Done Chat Line under Chat. The default is "Done eating/drinking."
- Edit Interrupted Chat Line under Chat. The default is "Break interrupted, back in the fight."
- Press Enter or leave a chat field to save that line.
- Click Reset beside any chat line to restore that line's default.
- Leave any chat line blank to restore that line's default.
- What's New opens for an unread update at least five seconds after you enter the world.
- Automatic notes wait for loading to finish and the game interface to be visible.
- Automatic notes wait until you are outside combat and instances.
- Automatic notes wait for Settings and the game menu to close.
- Fresh installs skip the automatic notes.
- Show What's New under General starts on. Turn it off to skip automatic notes.
- Use /htp whatsnew to open the notes on demand, including in combat or in an instance.
- Scroll to read the full list of changes.
- Drag the title bar to move the notes. The window remembers its position.
- Drag the lower-right corner to resize the notes. The window remembers its size.
- The notes fit your screen when the resolution or UI scale changes.
- Five uninterrupted seconds on screen outside combat mark the notes as read across your characters.
- Click either Close button outside combat to mark the notes as read right away.
- Press Escape to dismiss the notes. If they're unread, they can reopen the next time you enter the world.
- Entering combat closes the notes. Unread notes can reopen once it is safe to read.
- Closing Settings dismisses the notes and keeps unread notes eligible to reopen.

### Improved

- Solo break alerts always stay quiet. Only When Grouped is gone from General. It used to start on, and turning it off sent alerts to your own chat.
- Your other alert and shortcut choices carry over from 1.0.0, including your custom Group Chat Line.
- Banners, Preview Banner, and /htp test use your WoW surname setting.
- The chat boxes fill the space beside Reset.
- Hover over a chat line in Settings to read the full draft and see when the line is sent.
- The Party Chat Line and Raid Chat in Raids tooltips now explain that these settings also cover instance parties and raids.
- The Only Announce Below Mana % tooltip explains how hidden mana and the 0% cutoff affect drink alerts.
- The Key Heal tooltips explain how Only When Low on a Key Heal checks your selected spell.
- The Include Time to Full tooltip explains when the estimate fits and how the remaining buff time limits it.
- The Banner Countdown tooltip explains that the estimate on the banner stays the same.
- The Play Sound With Banner and Preview Banner tooltips say when you hear a sound.
- The Raid Warning When Lead or Assist tooltip explains when a Hold can use a raid warning.
- The Send Banner to Group and Show Banners From Others tooltips identify who can see or send those banners.
- /htp help lists each command on its own dash line.
- /htp toggle prints "New alerts are on." or "New alerts are off." A break you already announced can still send its finish.
- The AddOns list shows version 1.1.0 when you download the addon files directly from GitHub.
- The addon does less work when unrelated buffs change, a Hold banner repeats, or a raid roster has many active Holds.

### Fixed

- Entering combat could send Done early. Hold now stays active while your food or drink buff lasts.
- Health or mana changes during a fight could count as a refill. Only gains outside combat now count toward a refill.
- Dying could send Done on its own. The addon now waits for the break to end.
- A loading screen could trigger Done early. The addon now checks whether the break has ended.
- A group change could trigger Done mid-break. Your original group now waits for the break to end.
- Turning off Enable HoldThePull could send Done early. A break you already announced now keeps tracking until it ends.
- Eating at full health could send Done as soon as you sat down. Done now waits for a real end to the break.
- An unreadable mana bar could trigger early Done. When the drink ends, Done can wait for WoW to show your mana again.
- When WoW cannot show a meal buff, losing another buff could send Done early. Hold now waits for the last meal buff.
- A biscuit that refills both bars could finish without a real gain. Both bars now need to be full and at least one must have risen.
- Turning off Announce When Eating or Announce When Drinking could change the refill rules mid-biscuit. An announced biscuit keeps both requirements.
- A drop in maximum health or mana could count as a refill. Done now requires an actual gain.
- Moving while WoW hid a meal buff could send Done too soon. The addon now waits to confirm you moved during the same meal.
- Moving as Hold appeared could send Done too soon. A later move can end the break even if you are still refilling.
- A refreshed or replacement drink could get credit for an earlier refill. It now needs its own refill.
- A waiting Done could go out after you refreshed or replaced the drink. It now waits for the renewed break to end.
- Combat, a settings change, a party-to-raid change, or reloading could cut short the one-second wait after your buff expired. The wait now carries through.
- Done could send in a zone with alerts off. It now follows Open World, Dungeons, and Raids under Where It's Active.
- You could miss a waiting Done after returning to the group that saw Hold. It can now arrive when that group is available again.
- If your regular group and instance group each saw a Hold, one could miss Done. Both groups can now get their own Done.
- Short Holds could wait for an estimate that had nowhere to appear. They now go out right away when no available alert can show it.
- A ready raid warning could wait for a banner's estimate. It now sends without that wait.
- A replacement drink could lose its chance to show an estimate. It now gets its own time to measure a refill.
- A drink that qualified before loading could lose its timed Hold if it refreshed before WoW showed your zone. The Hold can now go out.
- A new drink after loading could use readings from the previous drink. Its own mana now decides whether to send Hold and what wait to show.
- A second break from the same player could lose its banner and sound. Each new Hold can now show a banner and play a sound.
- Hold banners could miss groupmates with surnames. Full names now keep players with the same first name separate.
- One unreadable name in the group could block someone else's Hold banner. You can now see banners from groupmates the addon can identify.
- Reloading your UI could lose a matching Done banner. A silent Done can now appear if the addon recognizes the original group and sender in time.
- A repeat of a finished Hold could display and play its sound again. It now stays quiet for ten seconds, even across a reload in the same group.
- Show in Addon Compartment could fail to add the shortcut while WoW hid the list. It now registers one entry under the minimap's day/night icon.
- Turning off Show in Addon Compartment could leave an entry that ignored clicks. The shortcut now stays usable until you reload.
- The minimap tooltip could stay open after combat if another addon also showed the shortcut. It now closes when you move away.

### Extras

- Find Extras at the bottom of Settings.
- Your Thank Buffers choice carries over from 1.0.0.
- Turn on Show Fortitude Icon to see who has Power Word: Fortitude or Prayer of Fortitude on Blizzard's raid-style party frames. It starts off.
- The Fortitude icon follows your party layout.
- The Fortitude icon stays clear of party role icons.
- The Fortitude icon updates when a party member returns to range.
- The Fortitude icon updates when WoW lets the addon read a party member's buffs again.
- The Fortitude icon can clear when the buff ends even if WoW cannot check the party member's range.
- Thank Buffers recognizes groupmate buffs that it used to mistake for your own.
- Thank Buffers uses the caster's full name for /thank, so players who share a first name stay separate.
- Thank Buffers checks refreshed buffs as well as newly applied buffs.
- Thank Buffers can retry after combat if WoW hid the caster and the buff is still active.
- Thank Buffers can retry after combat if WoW blocked the buff check and the buff is still active.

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
