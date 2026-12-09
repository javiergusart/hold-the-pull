# Changelog

## v1.1.0

- Fixed an immediate Done when you sat down at full health or drank with unreadable mana. Moving, finishing your refill, or losing the last food or drink buff can end the alert. If plain water ends while mana is hidden, the addon checks again when mana becomes readable.
- A new drink keeps a waiting Done quiet until the break ends. The original group can still receive its finish message. A refreshed drink cannot use the previous drink's refill.
- If WoW hides a food or drink buff when you move, the addon remembers the move and checks again before sending Done. Entering combat or changing a setting preserves the one-second wait after a natural expiry.
- A biscuit can finish when mana refills and health first reads full. Changing a food or drink setting during a mixed meal keeps both tracked bars in the refill check.
- Restored time estimates when group chat becomes available or you start a fresh drink. Two separate breaks close together can each play their Hold banner sound.
- Short breaks now get a Hold even if the only time estimate you enabled belongs to a chat line or banner you turned off.
- When the addon recognizes the original group and sender after a UI reload, a party or raid member can receive the silent Done for a Hold they saw. If Done already appeared, a repeat of that Hold stays quiet during the ten-second replay window.
- Group banners now recognize characters with surnames. Banners and `/htp test` follow your WoW surname display setting.
- The wider **Group Chat Line** box gives you more room to edit your custom message. Hover over it to read the full draft.
- **Extras** is now at the bottom of Settings. Your **Thank Buffers** setting carries over.
- **Thank Buffers** now tries to thank players who buff you using their full character names, even when you're solo.
- If a buff lookup fails during combat, Thank Buffers can check the same buff again afterward.
- Turn on **Show Fortitude Icon** in Extras to see Power Word: Fortitude or Prayer of Fortitude on raid-style party frames. It starts off. The icons refresh when the game makes aura readings available again.
- A **What's New** window shows the changes the first time you log in with a new version.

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
