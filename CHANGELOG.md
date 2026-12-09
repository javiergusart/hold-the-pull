# Changelog

## v1.1.0

### New

- After an update, What's New waits at least five seconds after you enter the world. Automatic notes open after loading finishes, outside instances and combat, with Settings and the game menu closed.
- Turn off **Show What's New** in **General** to skip automatic notes. Use `/htp whatsnew` to open the notes yourself, including in instances or during combat. A fresh install skips the window.

### Improved

- Drag the What's New title bar to move the window or use its lower-right grip to resize it. The addon saves the size and position and fits the window to the screen when the display size or UI scale changes.
- Notes count as read across your characters after five uninterrupted visible seconds outside combat, or when you click either Close button on the notes outside combat. Escape can close the notes before they count as read. Entering combat or closing Blizzard Settings can also interrupt reading.
- The **Group Chat Line** editor fills the space beside **Reset**. Hover over the row to preview the chat text from your current draft.
- Settings tooltips now explain when Done is sent, how hidden mana and a 0% cutoff affect drink alerts, and which banners play a sound.
- Group banners, **Preview Banner**, and `/htp test` now follow your WoW surname display setting.
- Break announcements stay quiet when you're solo, even if you enabled solo messages in 1.0.0. You can still use addon commands and turn on optional Extras.
- Installs from source now show 1.1.0 in WoW's AddOns list.
- In tests, unrelated buff updates, repeat banners and raid rosters with many active Holds took less time to check.

### Fixed

- Turning on **Show in Addon Compartment** adds one shortcut during play to the numbered addon list button under the minimap's day/night icon. Turning it off takes effect after `/reload`.
- **Open World**, **Dungeons**, and **Raids** each control Hold and Done while you're grouped in that zone.
- Hold banners now recognize groupmates with surnames, including two players who share a first name.
- An unreadable name in the group no longer hides a banner from another member the addon can identify.
- Sitting down to eat at full health no longer posts Done alongside Hold.
- Hidden mana no longer ends a drink early, and if plain water runs out while mana is hidden, Done can wait for a readable mana value.
- When WoW hides a buff that might still be part of your meal, Done can wait for a clearer reading.
- A refill ends a biscuit break that tracks both bars only when both are full and at least one actually refilled, even if you turn off new food or drink alerts mid-meal.
- Combat, death, loading screens and changes to your group or alert settings no longer end an announced break on their own.
- Moving while WoW hides your meal buff now counts once the addon can confirm it was still the same meal.
- A refreshed or replacement drink no longer gets credit for a refill that belonged to the previous drink.
- Starting another drink while Done is waiting no longer tells the group you're finished in the middle of the new break.
- A naturally expired buff keeps its one-second wait for Done across combat, a settings change, a party-to-raid conversion or a UI reload.
- If your regular group and instance group each received a Hold, each can now get its own Done when you return to that group.
- A short break no longer goes unannounced while the addon waits for an estimate that your chat line or banner cannot show.
- A raid warning that becomes available no longer has to wait for a fallback banner's countdown estimate.
- When one drink runs out while the addon is estimating, its replacement now gets time to measure its own refill.
- A drink that qualified before a loading screen can still send its timed Hold if it refreshes before WoW identifies the zone.
- Two breaks close together from the same player can now each show a Hold banner and play its sound.
- After you reload, you can now see the silent Done for an earlier Hold banner if the addon recognizes the group and sender before Done arrives.
- Once your addon matches Done to a Hold banner, repeats of that Hold stay quiet for ten seconds, even after a long break or a reload in the same recognized group.
- The minimap tooltip now closes after combat even if another display has also shown the shortcut's tooltip.

### Extras

- **Show Fortitude Icon** marks party members who have **Power Word: Fortitude** or **Prayer of Fortitude** so you can see who still needs the buff. It requires Blizzard's raid-style party frames and starts off.
- The Fortitude icon follows your party layout and updates when a member comes back into range or their buffs become readable again.
- **Extras** is now at the bottom of Settings. The addon keeps your **Thank Buffers** preference when you update.
- **Thank Buffers** now tries to thank groupmates whose buffs it used to mistake for your own.
- **Thank Buffers** now uses the caster's full character name for `/thank`, keeping players who share a first name separate.
- **Thank Buffers** now checks refreshed buffs it used to miss.
- If combat hides who buffed you, **Thank Buffers** can now check again after combat while the buff is still active.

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
