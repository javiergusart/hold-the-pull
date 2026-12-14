![Hold the Pull. Let healers drink. A healer raises a hand to stop the tank while she drinks.](docs/images/hold-the-pull-banner.png)

# Hold the Pull 1.2.3

Hold the Pull tells your WoW Forever group when you stop to eat or drink and when your break ends. Your group can read the chat alerts without the addon. Players with the addon can also see your banner.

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

- **Announce When Eating** and **Announce When Drinking** announce food and drinks the addon recognizes. Both start on.
- Drink alerts default to below 60% mana. They can still appear if WoW hides your mana. Set **Only Announce Below Mana %** to 0% to disable them.
- **Only When Low on a Key Heal** starts off. Choose a **Key Heal** first. Turn this on to announce drinks only when you lack the mana or other resource to cast it.
- **Include Time to Full** starts on. Chat shows an estimate only if it's ready when the message goes out, it fits and your food or drink can get you to full.
- **Announce When Done** starts on. Done posts when your food or drink runs out or you stand up.
- **Announce When Interrupted** starts on. It tells your group when combat interrupts your break.

## Chat and banners

![A banner asks the group to wait. Party chat shows when a break starts, ends or gets interrupted.](docs/images/hold-the-pull-chat.png)

- **Party Chat Line** and **Raid Chat in Raids** start on. Alerts use your regular group chat, or instance chat if you have no regular group.
- **Raid Warning When Lead or Assist** starts off. When you lead or assist a regular raid, a raid warning replaces both raid chat and the banner at the start of your break.
- **Send Banner to Group** and **Show Banners From Others** start on. Inside an instance, banners go to your instance group if you have one. Otherwise, they go to your regular group.
- **Show My Own Banner** starts on. In a regular party, you see your own break banner when **Send Banner to Group** is on. Turn off **Show My Own Banner** to hide it and mute its sound just for you.
- Break banners start with "Hold the pull," followed by your name, "is eating/drinking" and any time estimate.
- **Banner Countdown** shows the estimated wait when available. The number stays the same. **Play Sound With Banner** plays a sound for new break banners. Both start on.
- Click **Test** next to **Preview Banner** to see your banner.
- **Where It's Active** lets you pick **Open World**, **Dungeons** and **Raids**. All three start on. Break alerts stay quiet when you're solo or in a battleground.

## Make the chat lines yours

- **Group Chat Line** defaults to `Hold the pull, eating/drinking.` Edit the words after the opening or clear them to send `Hold the pull.` Any time estimate still appears.
- **Done Chat Line** defaults to `Done eating/drinking, ready.`
- **Interrupted Chat Line** defaults to `Break interrupted, back in the fight.`

Press Enter to save. Outside combat, **Reset** restores that line's default.

When you update, chat lines that match an old default switch to the new wording.

## Shortcuts and extras

![Type /htp or /holdthepull to choose when to announce breaks, show banners and check mana.](docs/images/hold-the-pull-settings.png)

- Type `/htp` or `/holdthepull` to open Settings. `/htp help` lists the commands. `/htp test` previews the banner.
- **Enable HoldThePull** starts on. `/htp toggle` turns new alerts on or off. **Announce When Done** and **Announce When Interrupted** still apply to breaks you've already announced.
- **Show Minimap Button** and **Show in Addon Compartment** start on. Left-click for Settings or right-click to toggle new alerts. Reload your UI after hiding the compartment shortcut.
- **Show What's New** starts on. After an update, the notes appear outside combat and instances. Read them any time with `/htp whatsnew`.
- **Thank Buffers** starts off. It tries to `/thank` players who buff you, even solo. It skips buffs shorter than 30 seconds and waits five minutes before thanking the same player again. It doesn't send thanks in battlegrounds. It skips buffs like those from nearby auras, totems and battle standards.
- Under **Thank Buffers**, use **Where It's Active** to choose **Dungeons**, **Raids** and **Open World**. All three start checked. These choices don't affect break alerts.

<details>
<summary>All settings and their defaults</summary>

| Section | Option | Default | What it changes |
| --- | --- | --- | --- |
| General | **Enable HoldThePull** | On | Turns new alerts, incoming banners and extras on or off. |
| General | **Show What's New** | On | Shows what changed after an update. |
| Announcements | **Announce When Drinking** | On | Announces drinks that meet your mana settings. |
| Announcements | **Announce When Eating** | On | Announces food the addon recognizes. |
| Announcements | **Announce When Done** | On | Done posts when your food or drink runs out or you stand up. |
| Announcements | **Announce When Interrupted** | On | Tells your group when combat interrupts your break. |
| Announcements | **Include Time to Full** | On | Adds an estimate to chat when available. |
| Announcements | **Only Announce Below Mana %** | 60% | Sets the mana threshold for drinks. 0% turns drink alerts off. |
| Announcements | **Only When Low on a Key Heal** | Off | Choose a Key Heal first. Announce drinks only when you lack the mana or other resource to cast it. |
| Announcements | **Key Heal** | None Selected | The spell to check before announcing a drink. |
| Chat | **Party Chat Line** | On | Sends your break message to party chat. |
| Chat | **Raid Chat in Raids** | On | Sends your break message to raid chat. |
| Chat | **Raid Warning When Lead or Assist** | Off | When you lead or assist a regular raid, a raid warning replaces both raid chat and the banner at the start of your break. |
| Chat | **Group Chat Line** | `Hold the pull, eating/drinking.` | The message when you start a break. |
| Chat | **Done Chat Line** | `Done eating/drinking, ready.` | The message your group sees when your food or drink runs out or you stand up. |
| Chat | **Interrupted Chat Line** | `Break interrupted, back in the fight.` | The message when a fight interrupts your break. |
| Banners | **Send Banner to Group** | On | Shows your banner to groupmates who use the addon. |
| Banners | **Show My Own Banner** | On | Shows your own break banner in a regular party when **Send Banner to Group** is on. |
| Banners | **Show Banners From Others** | On | Shows banners from groupmates. |
| Banners | **Banner Countdown** | On | Shows the estimated wait on the banner. The number stays the same. |
| Banners | **Play Sound With Banner** | On | Plays a sound when a new break banner appears. |
| Banners | **Preview Banner** | Button | Shows the banner on your screen. |
| Where It's Active | **Dungeons** | On | Alerts in dungeons. |
| Where It's Active | **Raids** | On | Alerts in raids. |
| Where It's Active | **Open World** | On | Alerts outside instances. |
| Access | **Show Minimap Button** | On | Shows the button on the minimap. |
| Access | **Show in Addon Compartment** | On | Adds a shortcut to the numbered button beside the minimap. |
| Extras | **Tank & Healer Marks** | Off | Out of combat, look in the top right of each raid-style party frame for a glowing blue square on assigned tanks or a green triangle on assigned healers. Click an icon to place that mark. |
| Extras | **Tank Marker** | Square | Choose the icon for tanks. Click it in a party to place that mark. With Show in Raids on, you see the same icon in raids but can't click it. |
| Extras | **Healer Marker** | Triangle | Choose the icon for healers. Click it in a party to place that mark. With Show in Raids on, you see the same icon in raids but can't click it. |
| Extras | **Keep Icons Showing** | Off | The icon disappears after you click it. Turn this on to keep it visible without the glow. The icons light up again when your group or roles change. |
| Extras | **Show in Raids** | Off | With Tank & Healer Marks on, compact raid frames show blue squares for assigned tanks and green triangles for assigned healers. The icons don't glow, respond to clicks or place marks. |
| Extras | **Thank Buffers** | Off | Tries to thank players who buff you with `/thank`. |
| Where It's Active | **Dungeons** | On | Allows Thank Buffers in dungeons. |
| Where It's Active | **Raids** | On | Allows Thank Buffers in raids. |
| Where It's Active | **Open World** | On | Allows Thank Buffers outside instances. |

</details>

## What's new

Version 1.2.3 · **New**

- Under Banners, turn off Show My Own Banner to hide your break banner and mute its sound. This doesn't change what your group sees.

**Improved**

- Your break message and banner go out without waiting for a time estimate.
- Done posts when your food or drink runs out or you stand up. When it runs out, Done no longer waits an extra second.

**Extras**

- Turn on Tank & Healer Marks to mark players on raid-style party frames out of combat. Keep Icons Showing leaves the icons visible after you click.
- Under Tank & Healer Marks, turn on Show in Raids to see role icons on compact raid frames. The icons don't glow, respond to clicks or place marks.
- Tank Marker and Healer Marker let you pick any of the eight raid markers, even the same one for both roles. The defaults are Square for tanks and Triangle for healers.
- Fixed an issue where Thank Buffers could thank players for buffs you already had at login.
- Thank Buffers starts off for new players. You can now choose where it works. Dungeons, raids and the open world all start checked.
- Thank Buffers now skips Battle Shout.

See the [changelog](CHANGELOG.md) for all changes.

## Feedback, credits, and license

jeglr (javiergusart on GitHub) maintains Hold the Pull. Report a bug or suggest a change. [Bug report form](https://github.com/javiergusart/hold-the-pull/issues/new?template=bug.yml) · [GitHub Issues](https://github.com/javiergusart/hold-the-pull/issues) · [CurseForge project](https://www.curseforge.com/wow/addons/hold-the-pull)

You can support jeglr on Ko-fi. [Support jeglr on Ko-fi](https://ko-fi.com/jeglr)

AI wrote most of the code, tests, and documentation and assisted with the art. jeglr directed, reviewed, and play-tested the project.

The code and original artwork are **All Rights Reserved**. You may download, install, and use Hold the Pull in your game. Get written permission before copying, modifying, redistributing, or reuploading it. Bundled libraries have their own licenses. [Project license](LICENSE) · [Artwork sources and font notices](docs/art/README.md) · [Library notices](HoldThePull/Libs/NOTICES.txt)

[Publishing a release](docs/curseforge.md)
