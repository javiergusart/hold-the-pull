# WoW Forever notes

Hold the Pull is made for WoW Forever. If a setting, event, or API behaves differently from what the addon assumes, open a bug and include the client version from the login screen (and the build number if you have it), what you did, and what the client did.

## Group buffs on raid-style frames

To see your own Fortitude on raid-style frames, open **Edit Mode** > **Cooldown Settings** > **Group Buffs**. Right-click Fortitude under **Not Displayed** and move it to **Group Frame Buffs**.

## Settings and minimap APIs

A review of a Forever client build confirmed that `Settings.RegisterAddOnCategory` takes a category and `AddonCompartmentFrame:RegisterAddon` takes a table with `text`, `icon`, `func`, `funcOnEnter`, and `funcOnLeave`. The addon reads `buttonName` from the click callback's second argument. [Settings registration](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua#L134-L138) · [Addon Compartment registration](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Minimap/Mainline/AddonCompartment.lua#L152-L164)

## Biscuit spells

The DB2 `SpellEffect` records show that each biscuit triggers two spells. Both apply an aura to the caster (`Effect` 6, `ImplicitTarget_0` 1). The German names come from `SpellName`.

| Biscuit spell | Food (aura 84) | Drink (aura 85) |
| --- | --- | --- |
| [23692 Alterac Manna Biscuit](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=23692) | [26260](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=26260) [Essen](https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=26260&locale=deDE) | [26261](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=26261) [Trinken](https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=26261&locale=deDE) |
| [1226814 Enriched Manna Biscuit](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=1226814) | [25695](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=25695) [Nahrungsmittel](https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=25695&locale=deDE) | [25696](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71139&filter%5BSpellID%5D=25696) [Trinken](https://wago.tools/db2/SpellName/csv?build=1.60.1.71139&filter%5BID%5D=25696&locale=deDE) |
