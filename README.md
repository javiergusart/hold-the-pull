![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.2.1

Tell your WoW Forever group when you stop to eat or drink and when your break ends. Anyone in the group can read the chat alerts. Groupmates who also use Hold the Pull can see a banner with your name.

<p align="center">
<a href="https://github.com/javiergusart/hold-the-pull/releases"><img src="https://img.shields.io/github/v/release/javiergusart/hold-the-pull" alt="Latest published release"></a>
<a href="https://www.curseforge.com/wow/addons/hold-the-pull"><img src="https://img.shields.io/curseforge/dt/1854105?label=CurseForge%20downloads&color=F16436" alt="CurseForge downloads"></a>
<a href="https://ko-fi.com/jeglr"><img src="https://img.shields.io/badge/Support%20me%20on-Ko--fi-FF5E5B?logo=ko-fi&logoColor=white" alt="Support jeglr on Ko-fi"></a>
</p>

## Install

1. In the CurseForge app, select your WoW Forever installation and install **HoldThePull**. [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)
2. At character select, open **AddOns** and enable **HoldThePull**.
3. In game, type `/htp test` to preview the banner. Type `/htp` to open Settings.

For a manual install, extract the Forever release ZIP into your game's `Interface/AddOns` folder. [GitHub Releases](https://github.com/javiergusart/hold-the-pull/releases)

## Break alerts

- **Announce When Eating** and **Announce When Drinking** tell your group when you start a break. Both start on.
- Drinks announce below 60% mana. Change this with **Only Announce Below Mana %**, or set it to 0% to turn off drink alerts.
- To announce drinks only when you're short on mana for one heal, pick a **Key Heal** and turn on **Only When Low on a Key Heal**. This starts off.
- **Include Time to Full** adds an estimate of how long until you're ready. It starts on.
- **Announce When Done** tells your group when your break is over. It starts on.
- **Announce When Interrupted** tells your group if a fight starts during your break, the first time you move or cast a spell. It starts on.

## Chat and banners

![A banner asks the group to wait. Party chat shows when a break starts, ends or gets interrupted.](docs/images/hold-the-pull-chat.png)

- **Party Chat Line** and **Raid Chat in Raids** send your break message to your party or raid. Both start on.
- **Raid Warning When Lead or Assist** sends your break message as a raid warning when you lead or assist your regular raid. It starts off.
- In parties, raids and Dungeon Finder groups, groupmates who use the addon see an orange banner. It says `Hold the pull,` followed by your name and `is eating/drinking.` **Banner Countdown** adds the estimated wait when available.
- **Send Banner to Group**, **Show Banners From Others**, **Banner Countdown** and **Play Sound With Banner** all start on. **Preview Banner** shows the banner on your screen.
- **Where It's Active** lets you pick **Open World**, **Dungeons** and **Raids**. All three start on. Alerts stay quiet when you're solo or in a battleground.

## Make the chat lines yours

- **Group Chat Line** starts as `Hold the pull, eating/drinking.` The opening `Hold the pull,` stays in the box. Edit the words after it or clear them to send `Hold the pull.`
- **Done Chat Line** starts as `Done eating/drinking, ready.`
- **Interrupted Chat Line** starts as `Break interrupted, back in the fight.`

Press Enter or click away to save. **Reset** restores the default for that line. In **Group Chat Line**, it puts `eating/drinking.` back after the comma.

## Shortcuts and extras

![Type /htp or /holdthepull to choose when to announce breaks, show banners and check mana.](docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands, `/htp test` previews the banner, `/htp toggle` turns alerts on or off, and `/htp whatsnew` shows what changed in this version.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click either one to open Settings, or right-click to turn alerts on or off.
- **Show What's New** starts on. It shows what changed after an update.
- **Thank Buffers** starts off. Turn it on to `/thank` players who buff you.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Turns the addon on or off. |
| General | **Show What's New** | On | Shows what changed after an update. |
| Announcements | **Announce When Drinking** | On | Tells your group when you start drinking. |
| Announcements | **Announce When Eating** | On | Tells your group when you start eating. |
| Announcements | **Announce When Done** | On | Tells your group when your break is over. |
| Announcements | **Announce When Interrupted** | On | Tells your group if a fight starts during your break. |
| Announcements | **Include Time to Full** | On | Adds about how long until you're ready. |
| Announcements | **Only Announce Below Mana %** | 60% | Drinks announce only below this much mana. 0% turns drink alerts off. |
| Announcements | **Only When Low on a Key Heal** | Off | Drinks announce only when you're short on mana for your Key Heal. |
| Announcements | **Key Heal** | None Selected | The heal used by Only When Low on a Key Heal. |
| Chat | **Party Chat Line** | On | Sends your break message to party chat. |
| Chat | **Raid Chat in Raids** | On | Sends your break message to raid chat. |
| Chat | **Raid Warning When Lead or Assist** | Off | Sends it as a raid warning when you lead or assist your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking.` | The words after `Hold the pull,` |
| Chat | **Done Chat Line** | `Done eating/drinking, ready.` | The message when your break is over. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | The message when a fight interrupts your break. |
| Banners | **Send Banner to Group** | On | Shows your banner to groupmates who use the addon. |
| Banners | **Show Banners From Others** | On | Shows banners from groupmates. |
| Banners | **Banner Countdown** | On | Shows about how long until they're ready on the banner. |
| Banners | **Play Sound With Banner** | On | Plays a sound with each new banner. |
| Banners | **Preview Banner** | Button | Shows the banner on your screen. |
| Where It's Active | **Dungeons** | On | Alerts in dungeons. |
| Where It's Active | **Raids** | On | Alerts in raids. |
| Where It's Active | **Open World** | On | Alerts outside instances. |
| Access | **Show Minimap Button** | On | Shows the button on the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut under the minimap's day/night icon. |
| Extras | **Thank Buffers** | Off | Sends `/thank` to players who buff you. |

</details>

## What's new

Version 1.2.1 updates the default chat lines and keeps your custom messages. See the [changelog](CHANGELOG.md) for all changes.

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Publishing a release](docs/curseforge.md)
