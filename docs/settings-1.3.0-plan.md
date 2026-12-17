# Hold the Pull settings plan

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

**NOT CONFIRMED** in the simulator are actual delivery, which individual buffs stay readable, who receives a thank, and which mark requests the game accepts. See the [live checks](../README.md#unconfirmed-in-wow-forever).
