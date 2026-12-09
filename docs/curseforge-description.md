![Hold the Pull — Let healers drink.](https://media.forgecdn.net/attachments/description/null/description_536ceac3-39cc-436b-82c9-7c6e740116da.png)

# Let healers drink.

Hold the Pull 1.1.0 helps your WoW Forever group know when to wait and when to pull again. When it recognizes your food or drink buff, it can post `Hold the pull, eating/drinking (food/mana break).` in chat. When your break ends, it can follow up with `Done eating/drinking.` Groupmates can read the chat messages even if they don’t use the addon.

![A healer drinks while the party waits.](https://media.forgecdn.net/attachments/description/null/description_bc667693-707e-4926-b68f-16615adef3ec.gif)

*The video and interface images are AI-assisted illustrations.* [Watch the full video](https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d)

## How a break works

- **When to say Hold.** Food and drink alerts are both on by default. Drinks normally qualify below 60% mana. You can change the cutoff in 5% steps or set it to 0% to disable drink alerts. At a nonzero cutoff, a recognized drink can still qualify when WoW hides your mana. Turn on **Only When Low on a Key Heal** to require the game to confirm you lack the mana for the heal you picked.
- **How long to wait.** Hold can include an estimate based on your measured health or mana gains, capped by the time left on the buff. Chat and banner estimates have separate switches. If the addon can’t calculate a time, it leaves the estimate out. Turning an output off won’t hold up a short break just to estimate a time for that output.
- **When to say Done.** With **Announce When Done** on, movement, a genuine refill, or losing the last recognized food or drink buff can end an announced break. Sitting down with full health doesn’t count as a refill. If a biscuit break tracks both bars, a refill counts only when both are full and at least one rose from below full. Natural expiry normally adds a one-second wait. If plain water runs out while mana is hidden, Done can wait for a readable mana value.
- **If the group changes.** A pending Done can go out when the original group and an eligible way to reach it are available again. Starting another drink can postpone a waiting Done until that break ends.

## Who sees the alert?

By default, Hold uses party or raid chat for your home group and instance chat when you’re grouped only through the instance. Dungeon, raid and open-world alerts start on. Break alerts stay quiet in PvP instances. To see your own break messages while solo, turn off **Only When Grouped**. Solo break messages appear only on your screen.

If the realm allows addon messages, home party or raid members who also use Hold the Pull can see a banner. The name follows the viewer’s surname setting. Each distinct Hold banner can play a sound. Done normally goes to chat. With the chat line off, a matching Done banner can appear silently. After a UI reload, this still works if the addon recognizes the original group and sender before Done arrives. A repeat of a finished Hold stays quiet for ten seconds, including after a reload in that same group. Home raid leaders and assistants can opt into a native raid warning for Hold.

![An illustrated Hold banner above the party chat message.](https://media.forgecdn.net/attachments/description/null/description_4d901122-316d-40b7-925a-323cd0939f02.png)

## Getting started

1. Install **HoldThePull** for your WoW Forever installation with the CurseForge app. If you install the release ZIP manually, extract it into that installation’s `Interface/AddOns` folder. The resulting path should be `Interface/AddOns/HoldThePull/HoldThePull_Camelot.toc`.
2. Enable **HoldThePull** in the character-select **AddOns** list. In game, type `/htp test` for a private banner preview.
3. Type `/htp` to open Settings. Under **Chat**, you can edit **Group Chat Line**, hover to read your draft, and press Enter or leave the field to save it. **Reset** restores the default Hold line.

## Settings and shortcuts

Use **Banners** to choose whether to send or receive banners, show the time estimate, or play the Hold sound. The minimap button and Addon Compartment shortcut start on. Left-click either for Settings or right-click to toggle the addon. You can switch each shortcut off separately. Turning off the compartment shortcut disables clicks immediately and removes its entry on your next UI reload. Settings carry over when you reload or log out.

In **General**, **Show What's New** starts on. A fresh install records the version quietly. With the checkbox on, upgrading from 1.0.0 shows the notes once across your characters, outside combat. Turn the checkbox off to skip automatic notes. You can still read them with `/htp whatsnew`. Both `/htp` and `/holdthepull` accept `help`, `test`, `toggle` and `whatsnew`.

## Optional Extras

Both options start off. Find them under **Extras** in Settings.

- **Thank Buffers** tries to `/thank` another player who buffs you, using their full character name. Version 1.1.0 fixes a case where a groupmate’s buff was mistaken for your own and the thank was skipped. If combat hid who cast a buff, the addon can retry after combat when it can still identify the buff and caster. It can also thank players while you’re solo or have break alerts turned off for that zone. It skips PvP instances.
- **Show Fortitude Icon** marks players with Power Word: Fortitude or Prayer of Fortitude on Blizzard’s raid-style party frames. If the game can’t confirm a change, the icon can keep that player’s last known status until the buff can be checked again.

## Feedback and credits

Leave a comment on this project or report a problem on GitHub. [Report an issue](https://github.com/javiergusart/hold-the-pull/issues)

**jeglr** directs and maintains Hold the Pull. Most code, tests and documentation were written with AI assistance, and the artwork was AI-assisted. Hold the Pull’s code and original artwork are **All Rights Reserved**. Bundled libraries retain their own licenses. [Project license](https://github.com/javiergusart/hold-the-pull/blob/main/LICENSE) · [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)
