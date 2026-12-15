# Hold the Pull settings plan

Starting point `4135d2e`. Keep one scrolling Settings category and the current slash and minimap entry points. The gallery shows features turned on so you can see them. Fresh installs still start with mana alerts, thanks and markers off.

## Page and saved choices

| Area | Change |
| --- | --- |
| General | Put Show What's New, Show Minimap Button and Show in Addon Compartment first. Keep the existing quick pause and resume through right-click and `/htp toggle`. Remove the master checkbox. |
| Breaks | Replace the channel switches and separate mana locations with Enable Breaks and Works In. Follow Drinking and Eating with their shared line, Done and Interrupted with their own lines, then Out of Mana, its line and Mana Check Spell. Keep the fixed opening, editable suffix, individual resets, editor anchors and spell choice. |
| Banners | Add Enable Banners and Works In. Put Show My Own Banner with Play Sound before Send My Banner to Group, then Show Others' Banners with Play Sound. Finish with one Preview Banner button. |
| Extras | Give Thank Buffers and Tank & Healer Markers their own enable switch followed by Works In. Align the icon dropdowns close to Tank Marker and Healer Marker. Rename the keep and restore controls to Always Show Markers on Frames and Bring Back Hidden Markers on Frames with Show. |
| Bottom | Separate Reset Hold the Pull to Default Settings from the features. Reset registered values, custom lines, pending edits, spell and old overrides outside combat. Keep the minimap position, update history and cooldowns. |

Use one level of indentation. Disable child controls with their feature or parent, including Reset on each line. Either start switch enables the shared editor. Each Play Sound follows its own display switch. Keep access and manual preview available even while paused. Preview uses the saved sound for your own banner.

Use the existing account table. Keep explicit false values, the old pause state, marker choices, message edits, sound choices and earlier upgrade conversions. New Breaks and Banners switches default on. Copy the old shared locations to Banners before changing Breaks. Keep the thanks locations. All four location lists default to all on. Carry the old raid marker choice to Markers Raids. Default Tank Marker to Square and Healer Marker to Triangle.

An audience and a location can differ. Keep muted chat channels until Enable Breaks or any Breaks location changes. Keep old mana exclusions if mana alerts were enabled. A location change clears its mana exclusion. Changing Enable Breaks or Announce When Out of Mana clears all mana exclusions. Reset clears both kinds of mute. Fresh profiles use the new controls alone. Retain the saved local display preference independently of sending. Do not add another set of visible switches.

## What the addon reads

These line numbers refer to `HoldThePull/` at the starting commit `4135d2e`.

| Feature | Existing input and reader |
| --- | --- |
| General | Saved preferences and minimap position in `Settings.lua:8-72`, click actions in `Minimap.lua:10-21`, version and world entry in `WhatsNew.lua` and `HoldThePull.lua:50-88`. |
| Locations and audiences | Instance type, party and raid membership, home and instance group routes in `Channels.lua:3-73`. Use the same location reading for each feature. |
| Breaks | Player food and drink observations in `Auras.lua:56-169`, movement, combat, death and break history in `Runtime.lua:675-700,795-825,1028-1165`. Chat restrictions and delivery in `Comms.lua:72-84,179-210,273-294`. |
| Mana | Named mana error and combat events in `Runtime.lua:1963-2010`, class and spell usability in `Power.lua:4-34`, spellbook choices in `SpellBook.lua`, death and pending send checks in `Comms.lua:86-120`. |
| Banners | Same meal and group inputs, addon permissions and send results in `Comms.lua:122-141`, sender and break ID checks in `Comms.lua:446-501`. Player name, warning display and sound in `Access.lua:16-20` and `Banner.lua:10-81`. |
| Thanks | Existing helpful buff, caster, duration and cooldown checks in `ThankBuffers.lua:81-89,113-180,245-297,322-465`. |
| Markers | Visible group frames, assigned roles, group membership, hide history and combat state in `PartyMarks.lua:10-175`. Use the same secure click and display-only raid icons. |
| Editors and reset | Existing Settings values and callbacks in `Settings.lua:103-177`, pending drafts and per-line reset in `SettingsMessage.lua:42-166`, combat check in `Access.lua:6-9`. |

## Situations to check

| Situation | Result |
| --- | --- |
| Dungeon, raid instance or open world | Check Dungeons, Raids or Open World respectively for each enabled feature. A disabled feature or unchecked location stops that feature. Unsupported locations start nothing. |
| Breaks and Banners both off here | No new break chat, mana alert or automatic banner. Thanks and markers still use their own choices. |
| Breaks only | An enabled meal sends its edited start line to the current party, raid or instance group when chat is allowed. No automatic banner. |
| Banners only | Keep using the saved Drinking and Eating choices. If Announce When Done is on, a group that received only a banner can get a silent finish banner. No group text. Apply the three banner switches below. |
| Both on | Combine the allowed outputs once. A disabled meal type starts neither chat nor a banner. A banner alone must never create finish chat. |
| Announced break ends or combat starts | Done posts the edited line when the meal ends or you move away outside combat if enabled. Interrupted posts once at combat entry if enabled and allowed, with no later replay. Keep existing audience and cleanup checks. |
| Mana alerts on in an allowed Breaks location | A living mana user gets one alert on a mana error. Any Spell accepts the error alone. A selected spell must also lack power. Recheck a blocked alert for the same group and spell after combat. Death cancels it. Drinking or another fight rearms it. |
| Own off, Send off | No outgoing banner or local display of your own break. Others' banners follow their own switch. |
| Own on, Send off | Show the player's banner locally without needing chat or an addon send. |
| Own off, Send on | Send the group banner when allowed, without displaying your own. Breaks controls chat separately. |
| Own on, Send on | Show once locally and send independently. Keep automatic breaks grouped. |
| Others on or off | Show eligible incoming group banners only when on, independently of Own and Send. Each sound affects only its corresponding display. |
| Preview | Show a local sample using Play Sound under Show My Own Banner, even when automatic banners are off. Send no chat or packet. |
| Thanks on here | Try the existing targeted thank emote for a new eligible buff, even solo. Skip existing and excluded buffs. |
| Markers on here | Show assigned tank and healer icons on supported frames. Party clicks request marks, raid icons only display. Keep or hide after a click according to the switch. Show restores hidden icons. Frame changes wait for combat to end. |
| Reset | Outside combat, resume the addon and restore the fresh-install switches, locations, messages, Any Spell and both marker choices. Keep the minimap position. Refresh the controls without announcing a meal. |

## Walkthrough matrix

WORKS means the addon made the expected choice in the simulator. A send attempt cannot prove what another player saw. File references are under `HoldThePull/`.

Use the player's location for each feature's **Works In** switch, even in an outdoor raid. An unchecked location or disabled feature stops its new alerts. Chat below requires Breaks, an allowed group channel and permission to send. Turning off Breaks leaves Banners available. If the game blocks outgoing chat, your own banner can still appear. Thanks and markers ignore both chat and banner choices.

| Situation | Solo | Party or raid | Fight and switch checks | Result and evidence |
| --- | --- | --- | --- | --- |
| Start | Quiet | Post the break line with chat on. Show or send banners separately. | Outside combat, check for a recognized, selected food or drink. Both outputs off means silence. | WORKS · `Runtime.lua:1124–1165,1231–1245`, `Comms.lua:178–207` |
| Done | Quiet | With Done on, finish an announced break for the same group. A banner alone never starts chat. | Outside combat, check for a confirmed end or movement. Hidden food or a timer alone is insufficient. | WORKS · `Runtime.lua:104–109,797–867`, `Comms.lua:274–295` |
| Interrupted | Quiet | One chat attempt for a break announced in chat. A matching banner can clear silently. | Check Interrupted and chat at combat entry. Skip blocked text permanently. | WORKS · `Runtime.lua:797–808`, `Comms.lua:274–284` |
| Out of Mana | Quiet | Chat only for a living mana user with the alert on and a mana error. A selected spell must also be unaffordable. | In or out of combat. Recheck a blocked combat alert for the same group and spell afterward. Death cancels it. | WORKS · `Power.lua:13–23`, `Comms.lua:93–121` |
| Banners | Preview only | Choose local display, group send and incoming display independently. Each start sound follows its display. | Skip incoming starts in combat. A matching silent finish can wait. Preview waits too and works even when paused. | WORKS · `Comms.lua:397–419,447–504`, `Access.lua:16–49` |
| Markers | None | Party clicks request marks for assigned roles. Raid icons only show roles. | Existing party buttons accept left-clicks in combat. Show, hide and move icons outside combat. | WORKS · `PartyMarks.lua:26–69,101–179` |
| Thank Buffers | Eligible | Same as solo. Try to thank an identifiable player for a new qualifying buff. | After combat check surviving buffs. Allow five minutes between attempts per player. | WORKS · `ThankBuffers.lua:245–298,330–372,426–487` |
| What's New | Same as grouped | No chat, banner or location switch needed. | Automatic notes wait for the open world, visible interface, closed menus and no combat. Manual notes work in fights. | WORKS · `WhatsNew.lua:262–345` |
| Reset | Same as grouped | Restore all settings and resume, keeping position, update history and cooldowns. | Outside combat only, regardless of chat, banners or location. | WORKS · `Settings.lua:130–145`, `Runtime.lua:2016–2023` |
| Upgrade | Same as grouped | Keep saved choices and mutes as described above. | Load preferences regardless of combat, location, chat or banners. | WORKS · `Settings.lua:10–98` |

**NOT CONFIRMED** in the simulator are actual delivery, which individual buffs stay readable, who receives a thank, and which mark requests the game accepts. See the [live checks](../README.md#unconfirmed-in-wow-forever).
