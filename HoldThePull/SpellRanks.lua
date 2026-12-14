local _, addon = ...

-- Forever 1.60.1.71346. The picker lists the player's spellbook, including non-heals.
-- SkillLineAbility class spells with mana costs in SpellPower, ordered by Spell rank.
local ranks = {}
local function spell(ids)
    for _, id in ipairs(ids) do ranks[id] = ids end
end

spell({ 20777, 20776, 20610, 20609, 2008 }) -- Ancestral Spirit
spell({ 25291, 19838, 19837, 19836, 19835, 19834, 19740 }) -- Blessing of Might
spell({ 10278, 5599, 1022 }) -- Blessing of Protection
spell({ 20729, 6940 }) -- Blessing of Sacrifice
spell({ 25290, 19854, 19853, 19852, 19850, 19742 }) -- Blessing of Wisdom
spell({ 10623, 10622, 1064 }) -- Chain Heal
spell({ 10605, 2860, 930, 421 }) -- Chain Lightning
spell({ 1277335, 1277334, 1277333, 1277332, 1277331 }) -- Chastise
spell({ 20924, 20923, 20922, 20116, 26573 }) -- Consecration
spell({ 19280, 19279, 19278, 19277, 19276, 2944 }) -- Devouring Plague
spell({ 988, 527 }) -- Dispel Magic
spell({ 5573, 498 }) -- Divine Protection
spell({ 1020, 642 }) -- Divine Shield
spell({ 27841, 14819, 14818, 14752 }) -- Divine Spirit
spell({ 10414, 10413, 10412, 8046, 8045, 8044, 8042 }) -- Earth Shock
spell({ 9853, 9852, 5196, 5195, 1062, 339 }) -- Entangling Roots
spell({ 10314, 10313, 10312, 5615, 5614, 879 }) -- Exorcism
spell({ 10942, 10941, 9592, 9579, 9578, 586 }) -- Fade
spell({ 9907, 9749, 778, 770 }) -- Faerie Fire
spell({ 19275, 19274, 19273, 19271, 13896 }) -- Feedback
spell({ 408345, 408344, 408343, 408342, 408341 }) -- Fire Nova
spell({ 10538, 10537, 8184 }) -- Fire Resistance Totem
spell({ 29228, 10448, 10447, 8053, 8052, 8050 }) -- Flame Shock
spell({ 16387, 10526, 8249, 8227 }) -- Flametongue Totem
spell({ 16342, 16341, 16339, 8030, 8027, 8024 }) -- Flametongue Weapon
spell({ 10917, 10916, 10915, 9474, 9473, 9472, 2061 }) -- Flash Heal
spell({ 19943, 19942, 19941, 19940, 19939, 19750 }) -- Flash of Light
spell({ 10479, 10478, 8181 }) -- Frost Resistance Totem
spell({ 10473, 10472, 8058, 8056 }) -- Frost Shock
spell({ 16356, 16355, 10456, 8038, 8033 }) -- Frostbrand Weapon
spell({ 21850, 21849 }) -- Gift of the Wild
spell({ 25359, 10627, 8835 }) -- Grace of Air Totem
spell({ 25916, 25782 }) -- Greater Blessing of Might
spell({ 25918, 25894 }) -- Greater Blessing of Wisdom
spell({ 25314, 10965, 10964, 10963, 2060 }) -- Greater Heal
spell({ 10308, 5589, 5588, 853 }) -- Hammer of Justice
spell({ 24239, 24274, 24275 }) -- Hammer of Wrath
spell({ 6064, 6063, 2055, 2054 }) -- Heal
spell({ 10463, 10462, 6377, 6375, 5394 }) -- Healing Stream Totem
spell({ 25297, 9889, 9888, 9758, 8903, 6778, 5189, 5188, 5187, 5186, 5185 }) -- Healing Touch
spell({ 25357, 10396, 10395, 8005, 959, 939, 913, 547, 332, 331 }) -- Healing Wave
spell({ 19285, 19284, 19283, 19282, 19281, 9035 }) -- Hex of Weakness
spell({ 18658, 18657, 2637 }) -- Hibernate
spell({ 15261, 15267, 15266, 15265, 15264, 15263, 15262, 14914 }) -- Holy Fire
spell({ 25292, 10329, 10328, 3472, 1042, 1026, 647, 639, 635 }) -- Holy Light
spell({ 27801, 27800, 27799, 15431, 15430, 15237 }) -- Holy Nova
spell({ 1239570, 20928, 20927, 20925 }) -- Holy Shield
spell({ 20930, 20929, 20473, 1311606 }) -- Holy Shock
spell({ 10333, 10332, 5569, 2495, 680, 1866, 678, 679 }) -- Holy Strike
spell({ 10318, 2812 }) -- Holy Wrath
spell({ 17402, 17401, 16914 }) -- Hurricane
spell({ 10952, 10951, 1006, 602, 7128, 588 }) -- Inner Fire
spell({ 24977, 24976, 24975, 24974, 5570 }) -- Insect Swarm
spell({ 2053, 2052, 2050 }) -- Lesser Heal
spell({ 10468, 10467, 10466, 8010, 8008, 8004 }) -- Lesser Healing Wave
spell({ 1311595, 1311590, 1310911 }) -- Light's Vigil
spell({ 15208, 15207, 10392, 10391, 6041, 943, 915, 548, 529, 403 }) -- Lightning Bolt
spell({ 10432, 10431, 8134, 945, 905, 325, 324 }) -- Lightning Shield
spell({ 27871, 27870, 724 }) -- Lightwell
spell({ 10587, 10586, 10585, 8190 }) -- Magma Totem
spell({ 10876, 10875, 10874, 8131, 8129 }) -- Mana Burn
spell({ 10497, 10496, 10495, 5675 }) -- Mana Spring Totem
spell({ 1325256, 17359, 17354, 16190 }) -- Mana Tide Totem
spell({ 9885, 9884, 8907, 5234, 6756, 5232, 1126 }) -- Mark of the Wild
spell({ 10947, 10946, 10945, 8106, 8105, 8104, 8103, 8102, 8092 }) -- Mind Blast
spell({ 10912, 10911, 605 }) -- Mind Control
spell({ 18807, 17314, 17313, 17312, 17311, 15407 }) -- Mind Flay
spell({ 10953, 8192, 453 }) -- Mind Soothe
spell({ 10909, 2096 }) -- Mind Vision
spell({ 9835, 9834, 9833, 8929, 8928, 8927, 8926, 8925, 8924, 8921 }) -- Moonfire
spell({ 10601, 10600, 10595 }) -- Nature Resistance Totem
spell({ 17329, 16813, 16812, 16811, 16810, 16689 }) -- Nature's Grasp
spell({ 1316995, 1240721, 1240720, 402174 }) -- Penance
spell({ 10938, 10937, 2791, 1245, 1244, 1243 }) -- Power Word: Fortitude
spell({ 10901, 10900, 10899, 10898, 6066, 6065, 3747, 600, 592, 17 }) -- Power Word: Shield
spell({ 21564, 21562 }) -- Prayer of Fortitude
spell({ 25316, 10961, 10960, 996, 596 }) -- Prayer of Healing
spell({ 1240827, 1240826, 401859 }) -- Prayer of Mending
spell({ 10890, 10888, 8124, 8122 }) -- Psychic Scream
spell({ 8012, 370 }) -- Purge
spell({ 20748, 20747, 20742, 20739, 20484 }) -- Rebirth
spell({ 20773, 20772, 10324, 10322, 7328 }) -- Redemption
spell({ 9858, 9857, 9856, 9750, 8941, 8940, 8939, 8938, 8936 }) -- Regrowth
spell({ 25299, 9841, 9840, 9839, 8910, 3627, 2091, 2090, 1430, 1058, 774 }) -- Rejuvenation
spell({ 25315, 10929, 10928, 10927, 6078, 6077, 6076, 6075, 6074, 139 }) -- Renew
spell({ 20770, 10881, 10880, 2010, 2006 }) -- Resurrection
spell({ 1237951, 1237950, 1237949, 1237948, 437138 }) -- Revive
spell({ 1239243, 1239242, 408521 }) -- Riptide
spell({ 16316, 16315, 16314, 10399, 8019, 8018, 8017 }) -- Rockbiter Weapon
spell({ 20920, 20919, 20918, 20915, 20375 }) -- Seal of Command
spell({ 20423, 20422, 20421, 20419, 20163, 1311656, 1311649 }) -- Seal of Fury
spell({ 20349, 20348, 20347, 20165 }) -- Seal of Light
spell({ 20293, 20292, 20291, 20290, 20289, 20288, 20287, 20154, 21084 }) -- Seal of Righteousness
spell({ 20308, 20307, 20306, 20305, 20162, 21082 }) -- Seal of the Crusader
spell({ 20357, 20356, 20166 }) -- Seal of Wisdom
spell({ 10438, 10437, 6365, 6364, 6363, 3599 }) -- Searing Totem
spell({ 10955, 9485, 9484 }) -- Shackle Undead
spell({ 10958, 10957, 976 }) -- Shadow Protection
spell({ 1309636, 1309635, 1309633, 1309595 }) -- Shadow Word: Death
spell({ 10894, 10893, 10892, 2767, 992, 970, 594, 589 }) -- Shadow Word: Pain
spell({ 19312, 19311, 19310, 19309, 19308, 18137 }) -- Shadowguard
spell({ 10934, 10933, 6060, 1004, 984, 598, 591, 585 }) -- Smite
spell({ 9901, 8955, 2908 }) -- Soothe Animal
spell({ 25298, 9876, 9875, 8951, 8950, 8949, 2912 }) -- Starfire
spell({ 19305, 19304, 19303, 19302, 19299, 19296, 10797 }) -- Starshards
spell({ 10428, 10427, 6392, 6391, 6390, 5730 }) -- Stoneclaw Totem
spell({ 10408, 10407, 10406, 8155, 8154, 8071 }) -- Stoneskin Totem
spell({ 25361, 10442, 8161, 8160, 8075 }) -- Strength of Earth Totem
spell({ 9910, 9756, 8914, 1075, 782, 467 }) -- Thorns
spell({ 19266, 19265, 19264, 19262, 19261, 2652 }) -- Touch of Weakness
spell({ 9863, 9862, 8918, 740 }) -- Tranquility
spell({ 10326, 5627, 2878 }) -- Turn Undead
spell({ 1238215, 1238214, 408120 }) -- Wild Growth
spell({ 10614, 10613, 8512 }) -- Windfury Totem
spell({ 16362, 10486, 8235, 8232 }) -- Windfury Weapon
spell({ 15112, 15111, 15107 }) -- Windwall Totem
spell({ 9912, 8905, 6780, 5180, 5179, 5178, 5177, 5176 }) -- Wrath

addon.spellRanks = ranks
