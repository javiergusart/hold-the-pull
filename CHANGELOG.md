# Changelog

## v1.1.0

### New

- What's New opens after an update, once you've been in the world for at least five seconds.
- Automatic notes wait until loading is over and you're outside combat and instances with the menus closed.
- Fresh installs skip the automatic notes.
- Turn off Show What's New under General to skip the automatic notes.
- Use /htp whatsnew to open the notes yourself, even in combat or in an instance.
- Drag the What's New title bar to move the window.
- Drag the lower-right corner to resize the notes.
- What's New remembers its size and position across reloads.
- What's New stays on screen when the resolution or UI scale changes.
- Notes count as read across your characters after five uninterrupted seconds on screen outside combat.
- Click either Close button outside combat to mark the notes as read right away.
- Press Escape before the notes count as read and they can open again the next time you enter the world.
- Entering combat or closing Settings can interrupt your reading and leave the notes unread.
- Edit your Done chat line separately. The default is "Done eating/drinking."
- Edit your Interrupted chat line separately. The default is "Break interrupted, back in the fight."
- Hold, Done, and Interrupted have matching message boxes, each with its own Reset button.
- If your last food or drink buff ends in combat, Interrupted replaces Done in group chat.
- Interrupted uses the same group chat as Done and skips raid warnings.
- An interruption silently clears the matching Hold for groupmates who have updated the addon.

### Improved

- The Hold message box now fills the space beside Reset.
- Hover over the Hold message in Settings to see your draft as it will appear in chat.
- Tooltips explain when the addon sends Done and which alerts can show a time estimate.
- Drink tooltips explain the 0% cutoff, what happens when WoW hides your mana, and the Key Heal check.
- Chat and banner tooltips explain when the addon uses raid warnings, group banners, and sounds.
- /htp help lists the commands and explains what each one does.
- Group banners and banner previews follow your WoW surname setting.
- Two breaks close together from the same player can each show a Hold banner and play its sound.
- Break alerts now require a group, so the Only When Grouped setting is gone. Commands and Extras still work solo.
- Installs from source show 1.1.0 in WoW's AddOns list.
- The addon does less work on unrelated buff updates, repeat Hold banners, and raid rosters with many active Holds.

### Fixed

- Show in Addon Compartment adds the shortcut even if the addon list below the day/night icon is hidden.
- The Addon Compartment shortcut stays usable until you reload after turning the setting off.
- The minimap tooltip closes after combat if you moved away, even if the shortcut showed a tooltip elsewhere.
- Open World, Dungeons, and Raids now apply to Done as well as Hold.
- Hold banners recognize groupmates with surnames, including players who share a first name.
- A missing name in the group no longer blocks a banner from a groupmate the addon can identify.
- Entering combat keeps your Hold active while the food or drink buff is still up.
- The addon waits until combat ends to use health and mana to check for a refill.
- A break that lasts through combat can still end with the usual Done afterward.
- Standing up early outside combat still sends Done as usual.
- Dying by itself no longer ends a break.
- A loading screen by itself no longer ends a break.
- Changing groups mid-meal no longer ends the break on its own.
- Changing alert settings during a meal no longer ends the break on its own.
- A break you already announced can still send Done after you turn the addon off.
- Eating at full health no longer sends Done as soon as you sit down.
- A hidden mana reading no longer ends a drink early.
- If a drink runs out while WoW hides your mana, Done can wait until the amount is visible again.
- Losing one food or drink buff by itself leaves Hold active if another is still part of the meal.
- Done can wait for a clearer reading when WoW hides a buff that might still be part of the meal.
- A biscuit's refill finishes the break when both tracked bars are full and at least one actually refilled.
- A biscuit still checks both bars if you turn off new food or drink alerts during the break.
- A drop in maximum health or mana no longer counts as a refill.
- Movement during a hidden meal buff can finish the break once the addon confirms it was the same meal.
- A refreshed or replacement drink no longer inherits the previous drink's refill.
- Refreshing the same drink can cancel a queued Done.
- Starting another qualifying drink can keep Done quiet until the new break ends.
- The one-second wait when a buff expires survives combat, settings changes, group conversions, and UI reloads.
- If you change groups mid-break, a pending Done can wait until you return to the group that got Hold.
- If your regular and instance groups each got a Hold, each can get its own Done when you return.
- A short break can announce right away if none of your selected alerts can show a time estimate.
- An available raid warning can announce Hold right away without waiting for a banner estimate.
- If one drink ends while the addon is estimating, the next gets time to measure its own refill.
- A qualifying drink can still send a timed Hold if it refreshes during loading before the addon knows the zone.
- A new drink after loading uses its own mana readings to decide whether to send Hold and what wait to show.
- After /reload, a Hold you saw can still get a silent Done if the addon recognizes the original group and sender.
- After a matching Done, repeats of that Hold stay quiet for ten seconds, even across a reload in the same group.

### Extras

- Extras is now at the bottom of Settings.
- Turn on Show Fortitude Icon to mark party members with Power Word: Fortitude or Prayer of Fortitude.
- The Fortitude icon works on Blizzard's raid-style party frames and starts off.
- The Fortitude icon follows your party layout and stays on screen and clear of role icons.
- The Fortitude icon updates when a party member comes back into range.
- The Fortitude icon updates when WoW makes party buffs readable again.
- The icon can clear when Fortitude ends, even if WoW can't check the party member's range.
- Thank Buffers now recognizes buffs from groupmates that it used to mistake for your own.
- Thank Buffers uses the caster's full character name, including their surname, for /thank.
- Thank Buffers now checks refreshed buffs as well as newly applied buffs.
- Thank Buffers retries after combat if the buff is still active and it couldn't look up the caster during combat.

## v1.0.0 — 5 December 2026

First public release for WoW Forever.

- Registers one native Settings category and requests it with `/htp` or `/holdthepull`. Both commands accept `help`, `test`, and `toggle`. The LibDBIcon minimap button callback requests Settings on left-click and toggles the addon on right-click.
- The original minimap and Addon Compartment shortcuts were both on by default. With the compartment shortcut turned off, the addon skipped registration on the next UI reload.
- The addon could send Hold when it recognized your food or drink buff. The default settings announced breaks in groups and used a 60% mana cutoff for drinks, with an optional check for a selected heal.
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
