![Hold the Pull. Let healers drink.](https://media.forgecdn.net/attachments/description/null/description_536ceac3-39cc-436b-82c9-7c6e740116da.png)

# Let healers drink.

Hold the Pull 1.1.0 helps your WoW Forever group know when to wait and when to pull again. When it recognizes your food or drink buff, it can post `Hold the pull, eating/drinking (food/mana break).` in chat. When your break ends, it can follow up with `Done eating/drinking.` Groupmates can read the chat messages even if they don’t use the addon.

![A healer drinks while the party waits.](https://media.forgecdn.net/attachments/description/null/description_bc667693-707e-4926-b68f-16615adef3ec.gif)

*The video and interface images are AI-assisted illustrations.* [Watch the full video](https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d)

## How a break works

- **When to say Hold.** Food and drink alerts are both on by default. Drinks normally qualify below 60% mana. You can change the cutoff in 5% steps or set it to 0% to disable drink alerts. At a nonzero cutoff, a recognized drink can still qualify when WoW hides your mana. Turn on **Only When Low on a Key Heal** to require the game to confirm you lack the mana for the heal you picked.
- **How long to wait.** Hold can include an estimate based on your measured health or mana gains, capped by the time left on the buff. Chat and banner estimates have separate switches. If the addon can’t calculate a time, it leaves the estimate out. Turning an output off won’t hold up a short break just to estimate a time for that output.
- **When to say Done.** With **Announce When Done** on, moving, refilling, or losing your last food or drink buff outside combat can send Done. Standing up early can send it even if your mana is still low. Sitting down with full health doesn’t count as a refill. If a biscuit break tracks both bars, a refill counts only when both are full and at least one rose from below full. Natural expiry normally adds a one-second wait. If plain water runs out while mana is hidden, Done can wait for a readable mana value.
- **If a fight starts.** Your break continues while you still have the food or drink buff. Health or mana changes during combat won’t send Done. If the addon sees the last meal buff end in combat, it uses the Interrupted line in group chat and clears the matching Hold silently for groupmates using the updated addon. The default is `Break interrupted, back in the fight.` It never goes to raid warning.
- **If the group changes.** A pending Done can go out in an enabled zone when the original group and an eligible way to reach it are available again. Starting another drink can postpone a waiting Done until that break ends.

## Who sees the alert?

By default, Hold uses party or raid chat for your regular group and instance chat when you're grouped only through the instance. In **Where It's Active**, **Open World**, **Dungeons**, and **Raids** start on. Each setting controls the break alerts you send and the addon banners you see in that zone. WoW handles group chat and native raid warnings from other players. Hold uses the chat, raid warning, or banner your group type and settings allow. Break alerts stay quiet in PvP instances. Solo breaks also stay quiet, even if you enabled solo messages in 1.0.0. You can still use addon commands and turn on optional Extras while solo.

If the realm allows addon messages, regular party or raid members who also use Hold the Pull can see a banner. The name follows the viewer's surname setting. Each distinct Hold banner can play a sound. If a Hold arrives while you're in combat, your addon skips that banner and its sound. Done normally goes to chat. With the sender’s chat line off and **Send Banner to Group** on, you can see a silent Done if your addon still remembers the matching Hold. If that Done arrives in combat, the banner can wait until combat ends. Entering a zone with alerts off can clear that Hold. After a UI reload, this still works if the addon recognizes the original group and sender before Done arrives. Once your addon matches Done to the Hold, it ignores repeats of that Hold for ten seconds, including after a reload in the same recognized group. Regular raid leaders and assistants can opt into a native raid warning for Hold.

![An illustrated Hold banner above the party chat message.](https://media.forgecdn.net/attachments/description/null/description_4d901122-316d-40b7-925a-323cd0939f02.png)

## Getting started

1. Install **HoldThePull** for your WoW Forever installation with the CurseForge app. If you install the release ZIP manually, extract it into that installation’s `Interface/AddOns` folder. The resulting path should be `Interface/AddOns/HoldThePull/HoldThePull_Camelot.toc`.
2. Enable **HoldThePull** in the character-select **AddOns** list. In game, type `/htp test` for a private banner preview.
3. Type `/htp` to open Settings. Under **Chat**, edit **Group Chat Line** for Hold, **Done Chat Line** for a normal finish, or **Interrupted Chat Line** for a break cut short in combat. Hover to read the draft and press Enter or leave the field to save it. A blank line or its **Reset** button restores just that message’s default.

## Settings and shortcuts

Use **Banners** to choose whether to send or receive banners, show the time estimate, or play the Hold sound. The minimap button and Addon Compartment shortcut start on. Left-click either for Settings or right-click to toggle the addon. You can switch each shortcut off separately. **Show in Addon Compartment** adds one shortcut during play to the numbered addon list button under the minimap's day/night icon. Turning it off takes effect after `/reload`. Settings carry over when you reload or log out.

Both `/htp` and `/holdthepull` open Settings and accept `help`, `test`, `toggle`, and `whatsnew`.

### What's New

**Show What's New** starts on under **General**. A fresh install skips the window. After an update, automatic notes wait at least five seconds after you enter the world. They open after loading finishes, outside instances and combat, with Settings and the game menu closed. Turn the setting off to skip automatic notes. Use `/htp whatsnew` to open them yourself, even in an instance or during combat. A request during loading waits for the UI to return.

The addon marks the version as read across your characters after the notes stay visible for five uninterrupted seconds outside combat, or when you click either Close button on the notes outside combat. Escape can dismiss the window while the notes are still unread. Entering combat or closing Blizzard Settings can also interrupt reading. Drag the title bar to move the window or the lower-right grip to resize it. The addon saves your size and position and fits the window to your screen when the display size or UI scale changes.

## Optional Extras

Both options start off. Find them under **Extras** in Settings.

- **Thank Buffers** tries to `/thank` another player who buffs you, using their full character name. Version 1.1.0 fixes a case where a groupmate’s buff was mistaken for your own and the thank was skipped. If combat hid who cast a buff, the addon can retry after combat when it can still identify the buff and caster. It can also thank players while you’re solo or have break alerts turned off for that zone. It skips PvP instances.
- **Show Fortitude Icon** adds a small icon beside each party member who has **Power Word: Fortitude** or **Prayer of Fortitude**, so you can see who still needs the buff. It requires Blizzard's raid-style party frames. If the game can't confirm a change, the icon can keep that player's last known status until the buff can be checked again.

## Feedback and credits

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

**jeglr** directs and maintains Hold the Pull. Most code, tests and documentation were written with AI assistance, and the artwork was AI-assisted. Hold the Pull’s code and original artwork are **All Rights Reserved**. Bundled libraries retain their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE) · [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)
