![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.2.1

Hold the Pull tells your WoW Forever group when you stop to eat or drink and when your break ends. Anyone in the group can read the chat alerts. Groupmates who also use Hold the Pull can see a banner with your name.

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
- By default, drinks trigger an alert below 60% mana. If WoW hides your mana, a drink can still trigger an alert. Set **Only Announce Below Mana %** to 0% to turn off drink alerts.
- To announce drinks only when you're short on mana for a spell, choose a **Key Heal** and turn on **Only When Low on a Key Heal**. This starts off.
- **Include Time to Full** adds an estimate to chat when it fits and your food or drink can get you to full. It starts on.
- **Announce When Done** tells your group when you finish a break normally. It starts on.
- **Announce When Interrupted** starts on. If a fight interrupts your break, the addon tries to tell your group the first time you move or start casting in combat. Food and drink spells don't count.

## Chat and banners

![A banner asks the group to wait. Party chat shows when a break starts, ends or gets interrupted.](docs/images/hold-the-pull-chat.png)

- **Party Chat Line** and **Raid Chat in Raids** start on. Messages go to your regular party or raid. If your only group is an instance group, they go to instance chat.
- **Raid Warning When Lead or Assist** starts off. Turn it on to announce the start of a break with a raid warning when you lead or assist your regular raid.
- **Send Banner to Group** and **Show Banners From Others** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular party or raid. In a regular party, you can see your own banner too.
- Break banners now say "Hold the pull," followed by your name and "is eating/drinking."
- **Banner Countdown** adds an estimated wait when available. The number stays the same. **Play Sound With Banner** plays a sound when a new break banner appears. Both start on.
- Click **Test** next to **Preview Banner** to see the banner on your screen.
- **Where It's Active** lets you pick **Open World**, **Dungeons** and **Raids**. All three start on. Break alerts stay quiet when you're solo or in a battleground.

## Make the chat lines yours

- **Group Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.` Any time estimate still appears.
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`

Press Enter or click away to save.

If you never changed your chat lines, they switch to the new defaults. Lines you edited stay as they are.

## Shortcuts and extras

![Type /htp or /holdthepull to choose when to announce breaks, show banners and check mana.](docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner.
- **Enable HoldThePull** starts on. Use `/htp toggle` to turn new alerts on or off. Your group can still hear when an announced break ends.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click either one to open Settings, or right-click to turn new alerts on or off. If you hide the compartment shortcut, reload your UI for the change to take effect.
- **Show What's New** starts on. It shows unread notes after an update, outside combat and instances. Type `/htp whatsnew` to read them any time.
- **Thank Buffers** starts off. Turn it on to try `/thank` when another player buffs you, even while solo. It skips battlegrounds and ignores buffs from nearby auras and totems.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Turns new alerts, incoming banners and extras on or off. |
| General | **Show What's New** | On | Shows what changed after an update. |
| Announcements | **Announce When Drinking** | On | Announces drinks that meet your mana settings. |
| Announcements | **Announce When Eating** | On | Announces food the addon recognizes. |
| Announcements | **Announce When Done** | On | Announces the normal end of a break. |
| Announcements | **Announce When Interrupted** | On | Tries to announce an interruption when you move or start casting in combat. |
| Announcements | **Include Time to Full** | On | Adds an estimate to chat when available. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the mana threshold for drinks. 0% turns drink alerts off. |
| Announcements | **Only When Low on a Key Heal** | Off | Drinks announce only when you're short on mana for your Key Heal. |
| Announcements | **Key Heal** | None Selected | The heal used by Only When Low on a Key Heal. |
| Chat | **Party Chat Line** | On | Sends your break message to party chat. |
| Chat | **Raid Chat in Raids** | On | Sends your break message to raid chat. |
| Chat | **Raid Warning When Lead or Assist** | Off | Sends it as a raid warning when you lead or assist your regular raid. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking.` | The message when you start a break. |
| Chat | **Done Chat Line** | `Done eating/drinking, ready.` | The message when you finish a break normally. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | The message when a fight interrupts your break. |
| Banners | **Send Banner to Group** | On | Shows your banner to groupmates who use the addon. |
| Banners | **Show Banners From Others** | On | Shows banners from groupmates. |
| Banners | **Banner Countdown** | On | Shows the estimated wait on the banner. The number stays the same. |
| Banners | **Play Sound With Banner** | On | Plays a sound when a new break banner appears. |
| Banners | **Preview Banner** | Button | Shows the banner on your screen. |
| Where It's Active | **Dungeons** | On | Alerts in dungeons. |
| Where It's Active | **Raids** | On | Alerts in raids. |
| Where It's Active | **Open World** | On | Alerts outside instances. |
| Access | **Show Minimap Button** | On | Shows the button on the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut under the minimap's day/night icon. |
| Extras | **Thank Buffers** | Off | Tries to thank players who buff you with `/thank`. |

</details>

## What's new

Version 1.2.1 updates the default break and ready messages, banners and icons. See the [changelog](CHANGELOG.md) for all changes.

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Publishing a release](docs/curseforge.md)
