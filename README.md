![Hold the Pull. Let healers drink.](docs/images/hold-the-pull-banner.png)

# Let healers drink.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support me on Ko-fi"></a>
</p>

Hold the Pull can post a Hold in group chat when it recognizes your food or drink buff. Solo play stays quiet unless you turn off **Only When Grouped**. Drinks use a mana threshold that starts at 60%. When the break ends, it posts Done on an eligible route. Groupmates in your home party or raid who also run the addon can see a raid-warning-style banner, if the realm allows addon messages.

https://github.com/user-attachments/assets/ba7ff174-46eb-4b6a-961a-a0a035990d5d

*Scenes are AI-assisted illustrations, and the game interface is a simplified recreation.*

![Illustration of Elowen's Hold the Pull banner above her party chat line](docs/images/hold-the-pull-preview.png)

*Illustration of the addon banner and party chat.*

## Install

Hold the Pull is made for WoW Forever. Install it with the [CurseForge](https://www.curseforge.com/wow/addons/hold-the-pull) app, which also updates it for you.

After installing, enable **HoldThePull** in the character-select **AddOns** list if it is not already on, then type `/htp test` in game to preview the banner.

**What's New** opens once after an update and waits until after combat. A fresh install skips the window. To turn automatic notes off, uncheck **Show What's New** under **General** in Settings. You can still read the notes with `/htp whatsnew` or open the [full changelog](CHANGELOG.md).

## Settings

Type `/htp` or `/holdthepull` to request the addon's registered Settings page. Both commands accept `help`, `test` for **Preview Banner**, `toggle` for **Enable HoldThePull**, and `whatsnew` for the current release notes. The preview uses your banner sound setting and stays on your client. The addon supplies tooltips and saves your settings across `/reload` and logout.

| Section | Option | Default | What it does |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Enables the addon. |
| General | **Only When Grouped** | On | Limits announcements to group play. Solo stays quiet unless you turn this off. |
| Announcements | **Announce When Drinking** | On | Announces drink breaks. |
| Announcements | **Announce When Eating** | On | Announces food breaks. |
| Announcements | **Announce When Done** | On | Posts `Done eating/drinking.` after an announced break when an eligible route is available. |
| Announcements | **Include Time to Full** | On | Adds an estimate to the hold line when the addon can calculate one and the text fits. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the drink threshold from 0% to 100% in steps of 5 percentage points. At 0%, drinks never trigger Hold. With a nonzero threshold and **Only When Low on a Key Heal** off, the addon can announce a drink when it has no readable mana value. |
| Announcements | **Only When Low on a Key Heal** | Off | Requires the game to report insufficient mana for the selected heal before the addon can announce a drink. |
| Announcements | **Key Heal** | None Selected | Selects the spell for the mana check. |
| Chat | **Party Chat Line** | On | Sends the hold line in parties. |
| Chat | **Raid Chat in Raids** | On | Sends the hold line in raids. |
| Chat | **Raid Warning When Lead or Assist** | Off | The addon chooses raid warning only in a home raid, when its leader or assistant check and its own warning interval allow it. Otherwise it uses ordinary raid chat when enabled. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking (food/mana break).` | Press Enter or leave the field to save. Hover over the row to read your draft. Click **Reset** to restore the default. |
| Banners | **Send Banner to Group** | On | Sends a banner message to addon users in your home party or raid. |
| Banners | **Show Banners From Others** | On | Requests a banner for Hold messages that pass the addon's sender checks, when the addon is enabled and the zone setting allows it. |
| Banners | **Banner Countdown** | On | Includes an available estimate in outgoing banner messages and in the text it supplies for incoming banners. |
| Banners | **Play Sound With Banner** | On | Plays a sound for each distinct Hold banner. Duplicate messages stay quiet. Done banners are silent. |
| Where It's Active | **Dungeons** | On | Enables break alerts in dungeon instances. |
| Where It's Active | **Raids** | On | Enables break alerts in raid instances. |
| Where It's Active | **Open World** | On | Enables break alerts in the open world. |
| Access | **Show Minimap Button** | On | Controls the minimap button and saves its position. Left-click requests Settings. Right-click toggles the addon. |
| Access | **Show in Addon Compartment** | On | Controls registration of one Addon Compartment shortcut independently of the minimap button. Turning it off stops clicks right away, but an existing entry stays visible until `/reload`. On reload, the addon skips registration when this is off. |
| Extras | **Thank Buffers** | Off | Tries to thank the player who buffed you, using their full character name. Works while solo or with zone alerts off. Skipped in PvP instances. |
| Extras | **Show Fortitude Icon** | Off | Shows an icon on raid-style party frames for players with Power Word: Fortitude or Prayer of Fortitude. |

Break announcements stay silent in PvP instances.

Raid warning is used only in a home raid if you enable it and the addon confirms you are a leader or assistant; that Hold then skips the addon banner. With **Only When Grouped** off, solo breaks stay on your client.

Time to full is estimated from health or mana gains and capped by the remaining buff duration. Hold still goes out without a time if the addon cannot calculate one. If neither the selected chat line nor the outgoing banner can show an estimate, Hold goes out without the sampling wait.

## When a break ends

The addon tracks one Hold per break. Extra food or water during that break is part of it. After a gap with no recognized buff, the next eligible buff can start a new Hold. On `/reload`, it rechecks its readings and uses saved state so it does not repeat Hold.

With **Announce When Done** on, the addon can post `Done eating/drinking.` when you start moving, finish refilling the health or mana you needed, or lose your last recognized food or drink buff. A full bar when you sit down doesn't count as a refill. Done always waits until after the Hold frame. Natural buff expiry normally adds one second.

If the game hides a reading the addon needs, it checks again when the reading returns or combat ends. For example, plain water can trigger Hold while mana is hidden. If the water buff then ends while mana is still hidden, Done waits until mana is readable again.

If Hold tracked both health and mana, both bars must read full and at least one must rise from below full. For example, if your health first becomes readable at full while eating a biscuit, refilling your mana can still send Done. Turning off new food or drink alerts during the meal keeps both bars in the check.

If you start drinking again while Done is waiting to go out, the addon holds that message until the new break ends. A group that received Hold can still get its own Done when its original chat or banner route is available.

- Done prefers ordinary chat. If raid chat is off, a Hold that used raid warning can get a raid-warning Done when the setting and rank check still allow it.
- If ordinary chat is off, **Send Banner to Group** can send a matching Done banner on the original route. After a UI reload, a recipient can still see Done if the addon can match the original group and sender before the message arrives. If Done already appeared, a repeat of that Hold stays quiet for ten seconds after Done, including across a reload in the same group. After a party or raid conversion, Done needs chat enabled in the new group.
- A Hold that already went out can still get Done after you change the zone, grouping, or master setting. Turn off **Announce When Done** to suppress the finish message.

## Feedback

Found a bug or have an idea? Open a [GitHub issue](https://github.com/javiergusart/hold-the-pull/issues) or leave a comment on the [CurseForge page](https://www.curseforge.com/wow/addons/hold-the-pull), and I'll take a look.

## AI disclosure

Hold the Pull was built with AI assistance. The code, tests and documentation were written mostly by AI, and the art was AI-assisted. It was directed, reviewed and play-tested by javiergusart.

## Credits and license

javiergusart maintains Hold the Pull. The code and original artwork are [All Rights Reserved](LICENSE). The preview is an AI-assisted illustration. Bundled libraries have their own terms. [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

For how releases are cut, see [Publishing a release](docs/curseforge.md).

See [tests/README.md](tests/README.md) for the local checks and Forever notes.
