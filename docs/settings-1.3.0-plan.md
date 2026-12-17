# Hold the Pull settings plan

Starting point `4a194f8`. Keep one scrolling Settings category and the current slash and minimap entry points. The gallery shows features turned on so you can see them. Fresh installs still start with mana chat, thanks and markers off.

## Page and saved choices

| Area | Change |
| --- | --- |
| General | Put Show What's New, Show Minimap Button and Show in Addon Compartment first. Keep the existing quick pause and resume through right-click and `/htp toggle`. Remove the master checkbox. |
| Breaks | Use Enable Breaks and Works In for group chat. Announce When Eating or Drinking has one Break Chat Line. Follow it with Done, Interrupted and Out of Mana, each with its own line. Keep Mana Check Spell, the fixed opening, editable suffix, individual resets and editor anchors. |
| Banners | Keep Enable Banners and Works In. Give Hold the pull, Done, Interrupted and Out of mana one row each. Use Show to me, Send to group, Show from group and Sound as column headings without master checkboxes. Put Preview Banner below the table. |
| Extras | Give Thank Buffers and Tank & Healer Markers their own enable switch followed by Works In. Align the icon dropdowns close to Tank Marker and Healer Marker. Rename the keep and restore controls to Always Show Markers on Frames and Bring Back Hidden Markers on Frames with Show. |
| Bottom | Separate Reset Hold the Pull to Default Settings from the features. Reset registered values, custom lines, pending edits, spell and old overrides outside combat. Keep the minimap position, update history and cooldowns. |

Use one level of indentation. Disable child controls with their feature or parent, including Reset on each line. Each chat switch enables its own editor. In each banner row, the first three boxes start checked. Only Hold the pull starts with Sound checked. Each sound covers your banners and your group's. Keep access and manual preview available even while paused. Preview uses the Hold the pull sound setting.

Use the existing account table. Keep explicit false values, the old pause state, marker choices, message edits, sound choices and earlier upgrade conversions. Enable Breaks and Enable Banners default on. Keep the existing banner keys and honor saved column mutes until the player checks a box in that column. Copy the old shared locations to Banners before changing Breaks. Keep the thanks locations. All four location lists default to all on. Carry the old raid marker choice to Markers Raids. Default Tank Marker to Square and Healer Marker to Triangle.

When `meals` is missing, turn it on if either old meal switch was on. Count a saved mana cutoff of 0% as drinking off before combining them. Keep the old Hold the pull sound choice. If only your own or your group's banners were muted, keep that mute until the sound setting changes or you reset.

Keep muted chat channels until Enable Breaks or any Breaks location changes. Keep old mana chat exclusions if mana chat was enabled. A location change clears its mana exclusion. Changing Enable Breaks or Announce When Out of Mana clears all mana exclusions. Reset clears both kinds of chat mute. Keep banner settings independent of chat.

## What the addon reads

These line numbers refer to `HoldThePull/` at the starting commit `4a194f8`.

| Feature | Existing input and reader |
| --- | --- |
| General | Saved preferences and minimap position in `Settings.lua:10-104`, click actions in `Minimap.lua:10-21`, version and world entry in `WhatsNew.lua` and `HoldThePull.lua:50-88`. |
| Locations and audiences | Instance type, party and raid membership, home and instance group routes in `Channels.lua:3-73`. Use the same location reading for each feature. |
| Breaks | Player food and drink observations in `Auras.lua:56-169`, movement, combat, death and break history in `Runtime.lua:675-700,795-825,1028-1165`. Chat restrictions and delivery in `Comms.lua:72-84,165-170,204-244,307-338`. |
| Mana | Named mana error and combat events in `Runtime.lua:1963-2010`, class and spell usability in `Power.lua:4-34`, spellbook choices in `SpellBook.lua`, death and pending send checks in `Comms.lua:114-163`. |
| Banners | Same meal and group inputs, addon permissions and send results in `Comms.lua:93-112`, sender and break ID checks in `Comms.lua:497-568`. Player name, warning display and sound in `Channels.lua:347-369`, `Banner.lua:66-92` and `Settings.lua:10-26`. |
| Thanks | Existing helpful buff, caster, duration and cooldown checks in `ThankBuffers.lua:81-89,113-180,245-297,322-465`. |
| Markers | Visible group frames, assigned roles, group membership, hide history and combat state in `PartyMarks.lua:10-175`. Use the same secure click and display-only raid icons. |
| Editors and reset | Existing Settings values and callbacks in `Settings.lua:103-177`, pending drafts and per-line reset in `SettingsMessage.lua:42-166`, combat check in `Access.lua:6-9`. |

## Situations to check

| Situation | Result |
| --- | --- |
| Dungeon, raid instance or open world | Check Dungeons, Raids or Open World respectively for each enabled feature. A disabled feature or unchecked location stops that feature. Unsupported locations start nothing. |
| Breaks and Banners both off here | No new break chat, mana alert or automatic banner. Thanks and markers still use their own choices. |
| Breaks only | Announce When Eating or Drinking sends the edited start line to the current party, raid or instance group when chat is allowed. No automatic banner. |
| Banners only | See, share and receive the selected banner types without sending group chat. Each viewer's surname setting applies. |
| Both on | Check each chat and banner choice separately. A banner alone never starts finish chat. |
| Announced break ends or combat starts | Done posts when the meal ends or you move away between fights. Interrupted posts once at combat entry. Both need a break announced in chat and the matching chat switch. Skip blocked Done and Interrupted chat. |
| A spell fails for lack of mana | Check the saved Mana Check Spell for both chat and banners. Any Spell accepts the mana error alone. A selected spell must also lack power. When chat reopens, recheck the group and chosen spell before sending the mana message. Death cancels it. Drinking or another fight allows another alert. |
| Show to me | Show selected types right away, even in combat or with sharing off. |
| Send to group | Send selected types to group members with Hold the Pull, even if you hide your own banners. |
| Show from group | Show selected types from other group members, even in ordinary fights. |
| Forever blocks sending | Forever blocked automatic party messages in seven 5-player dungeon boss fights. Raid boss fights haven't been tested. Check the Chat restriction and lockdown result 11. Drop blocked Done banners. Retry Interrupted, Out of mana and any still-active Hold when `ADDON_RESTRICTION_STATE_CHANGED` reports that Chat is inactive, even in combat. |
| Preview | Show a local sample with the Hold the pull sound setting, even solo or with automatic banners off. Send nothing to the group. Wait until combat ends. |
| Thanks on here | Try the existing targeted thank emote for a new eligible buff, even solo. Skip existing and excluded buffs. |
| Markers on here | Show assigned tank and healer icons on supported frames. Party clicks request marks, raid icons only display. Keep or hide after a click according to the switch. Show restores hidden icons. Frame changes wait for combat to end. |
| Reset | Outside combat, resume the addon and restore the fresh-install switches, locations, messages, Any Spell and both marker choices. Keep the minimap position. Refresh the controls without announcing a meal. |

## Walkthrough matrix

WORKS means the simulator checked the addon's choices. A send attempt cannot prove what another player saw. File references are under `HoldThePull/`.

Use the player's location for each feature's **Works In** switch, even in an outdoor raid. An unchecked location or disabled feature stops its new alerts. Chat below requires Breaks, an allowed group channel and permission to send. Turning off Breaks leaves Banners available. If the game blocks outgoing chat, your own banner can still appear. Thanks and markers ignore both chat and banner choices.

| Situation | Solo | Party or raid | Fight and switch checks | Result and evidence |
| --- | --- | --- | --- | --- |
| Start | Quiet | Post the break line when meal chat is on. Show or share Hold the pull separately. | Check for a recognized meal between fights. | WORKS · `Runtime.lua`, `Comms.lua` |
| Done | Quiet | Finish an announced chat break for the same group. Check Done banners separately. Never replay a muted or blocked Done. | Check for a confirmed end or movement. Hidden food or a timer alone is insufficient. | WORKS · `Runtime.lua`, `Comms.lua` |
| Interrupted | Quiet | One chat attempt for a break announced in chat. Show and share Interrupted independently. | Skip blocked chat. Retry sharing when allowed. | WORKS · `Runtime.lua`, `Comms.lua` |
| Out of mana | Quiet | Check chat and banners separately for a living mana user. A selected spell must also be unaffordable. | In or out of combat. Recheck the mana message when chat reopens. Death cancels it. | WORKS · `Power.lua`, `Comms.lua` |
| Banners | Preview only | Check all four types for local display, sharing, incoming display and sound. | Ordinary combat allows send, receive and display. A send block skips shared Done and leaves local display alone. Preview waits for combat to end. | WORKS · `Banner.lua`, `Comms.lua`, `Access.lua` |
| Markers | None | Party clicks request marks for assigned roles. Raid icons only show roles. | Existing party buttons accept left-clicks in combat. Show, hide and move icons outside combat. | WORKS · `PartyMarks.lua:26–69,101–179` |
| Thank Buffers | Eligible | Same as solo. Try to thank an identifiable player for a new qualifying buff. | After combat check surviving buffs. Allow five minutes between attempts per player. | WORKS · `ThankBuffers.lua:245–298,330–372,426–487` |
| What's New | Same as grouped | No chat, banner or location switch needed. | Automatic notes wait for the open world, visible interface, closed menus and no combat. Manual notes work in fights. | WORKS · `WhatsNew.lua:273–358` |
| Reset | Same as grouped | Restore defaults, clear old mutes and resume. Keep position, update history and cooldowns. | Outside combat only, regardless of chat, banners or location. | WORKS · `Settings.lua`, `Runtime.lua` |
| Upgrade | Same as grouped | Combine meal chat choices and keep old mutes as described above. | Load preferences regardless of combat, location, chat or banners. | WORKS · `Settings.lua` |

**NOT CONFIRMED** in the simulator are actual delivery, which individual buffs stay readable, who receives a thank, and which mark requests the game accepts. See the [live checks](../README.md#unconfirmed-in-wow-forever).
