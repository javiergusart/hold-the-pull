# Changelog

## v1.1.0

### New

- If your last food or drink buff ends in combat, the addon can announce Interrupted in group chat instead of Done.
- Interrupted uses the same group chat as Done. The addon adds no prefix and never sends it as a raid warning.
- Groupmates using the updated addon see the matching Hold banner clear silently when your break is interrupted.
- You can edit the Done chat line. Its default is "Done eating/drinking."
- You can edit the Interrupted chat line. Its default is "Break interrupted, back in the fight."
- Hold, Done and Interrupted each have their own Reset button. Leaving a line blank also restores its default.
- After an update, What's New waits at least five seconds after you enter the world.
- Automatic notes wait until loading ends and you are outside combat and instances, with Settings and the game menu closed.
- Fresh installs skip the notes.
- Turn off Show What's New under General to skip automatic notes, or use /htp whatsnew to read them yourself.
- Drag the title bar to move the notes or the lower-right corner to resize them. Your size and position are saved.
- The notes stay on screen if your resolution or UI scale changes.
- Notes count as read across your characters after five uninterrupted seconds on screen outside combat, or when you click either Close button outside combat.
- Combat or closing Settings can interrupt your reading. Pressing Escape early leaves the notes unread for the next time you enter the world.

### Improved

- Each distinct Hold from the same player can show a banner and play a sound, even for two breaks close together.
- Banners, Preview Banner and /htp test follow your WoW surname setting.
- The chat message boxes fill the space beside Reset. Hover over a row to read its full draft.
- Settings tooltips explain when breaks and time estimates are announced, how the mana and Key Heal checks work, and which banners play sound.
- /htp help now explains the update notes command and what happens to an announced break when you turn off alerts.
- Break alerts stay quiet while solo, even if you used solo chat messages in 1.0.0. Commands and optional Extras still work.
- Installs from source show 1.1.0 in WoW's AddOns list.
- The addon does less work on unrelated buff updates, repeat Hold banners, and raid rosters with many active Holds.

### Fixed

- Entering combat keeps Hold active while your food or drink buff lasts. A break that ends outside combat still uses Done.
- Changes to health or mana during combat no longer count as a refill. Standing up early outside combat still sends normal Done.
- Death, loading, or changing groups or settings no longer ends a break on its own.
- Turning off new alerts still lets a break you already announced send its finish.
- Eating at full health no longer sends Done as soon as you sit down.
- Drinking while WoW hides your mana no longer sends Done early. If plain water runs out, Done can wait until your mana is visible.
- Losing one meal buff keeps Hold active if another is still part of that meal, even when WoW temporarily hides it.
- A biscuit that tracks both bars counts a refill only when both are full and at least one actually rose.
- The same biscuit keeps tracking both bars if you turn off new food or drink alerts mid-meal.
- A drop in maximum health or mana no longer counts as a refill.
- If you move while WoW hides a meal buff, Done can follow once the addon confirms it was the same meal.
- A refreshed or replacement drink no longer gets credit for a refill from the previous drink.
- Refreshing a drink or starting another while Done is waiting can hold the message until the break actually ends.
- The one-second wait after natural expiry survives combat, a settings change, a party-to-raid change or a UI reload.
- Open World, Dungeons and Raids each control Hold and Done in that zone.
- A waiting Done can reach the original group when you return. If your regular and instance groups each got a Hold, each can get its own Done.
- Short breaks can send Hold right away when none of the selected alerts can show a time estimate.
- An available raid warning no longer waits for a time estimate meant for a fallback banner.
- A replacement drink gets its own time to measure a refill for the estimate.
- A drink that qualified before loading can still send its timed Hold if it refreshes before WoW reports your zone.
- A new drink after loading uses its own mana readings to decide whether to announce and what wait to show.
- Hold banners recognize groupmates with surnames, including two players who share a first name.
- An unreadable name in the group no longer blocks a banner from someone the addon can identify.
- After a UI reload, you can still get a silent Done if the addon recognizes the original group and sender in time.
- Once your addon matches Done to a Hold, repeats of that Hold stay quiet for ten seconds, even across a reload in the same group.
- Turning on Show in Addon Compartment adds one shortcut under the minimap's day/night icon, even if the list was empty.
- Turning the shortcut off leaves it usable until you reload your UI.
- The minimap tooltip closes after combat if you moved away, even if the shortcut showed a tooltip elsewhere.

### Extras

- Extras is now at the bottom of Settings and keeps your existing Thank Buffers choice.
- Show Fortitude Icon starts off. Turn it on to see who has Power Word: Fortitude or Prayer of Fortitude on Blizzard's raid-style party frames.
- The Fortitude icon follows your party layout and stays clear of role icons.
- The icon updates when a member returns to range or WoW lets the addon read their buffs again.
- The icon can clear when Fortitude ends even if WoW cannot check the party member's range.
- Thank Buffers can now thank groupmates whose buffs it used to mistake for your own.
- Thank Buffers uses the caster's full name for /thank, so players who share a first name stay separate.
- Thank Buffers now checks refreshed buffs as well as newly applied buffs.
- If combat hides the caster or prevents a buff lookup, Thank Buffers can try again after combat while the buff is still active.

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
