local _,P=...
-- Small, targeted lists fit the speech decoder. The full lexicon is used locally
-- after recognition. These are spellings, not a guide to content availability.
local places=[[
Grom'gol Base Camp|The Merchant Coast|The Forgotten Pools|The Stagnant Oasis|The Dry Hills|The Sludge Fen|The Talondeep Path|The Zoram Strand|The Shrine of Aessina|Silverwind Refuge|The Ruins of Stardust|The Writhing Deep|The Twin Colossals|The Den of Flame|The Quagmire|Shady Rest Inn|Theramore Isle|Dustfire Valley|Fire Plume Ridge|The Slithering Scar|Frostsaber Rock|Owl Wing Thicket|Lake Kel'Theril|Darkwhisper Gorge
The Undercity|Ruins of Lordaeron|Royal Quarter|Hall of Legends|The Crossroads|Durnholde Keep|Hillsbrad Fields|Corrahn's Dagger|Zul'Mashar|Corin's Crossing|The Marris Stead|Darrowshire|The Fungal Vale|Plaguewood|The Weeping Cave|Sorrow Hill|Chillwind Point|Uther's Tomb
Stormwind Keep|Stormwind City|The Canals|The Park|The Slaughtered Lamb|Lion's Pride Inn|Mirror Lake|Stone Cairn Lake|Jasperlode Mine|Fargodeep Mine|Northshire Abbey|The Stonefield Farm|The Dagger Hills|Raven Hill Cemetery|The Rotting Orchard|Vul'Gol Ogre Mound|The Tranquil Gardens Cemetery|Beggar's Haunt|The Tower of Azora|Blackrock Pass|Lake Everstill|Redridge Canyons|Valley of Kings|Stonewrought Dam
The Vile Reef|Lake Nazferiti|Kurzen's Compound|Nesingwary's Expedition|Zul'Kunda|Zul'Mamwe|Wild Shore|The Salty Sailor Tavern|The Forbidding Sea|Dustbelch Grotto|The Cauldron|Dreadmaul Hold|Pool of Tears|The Harborage|The Temple of Atal'Hakkar
Azeroth|Kalimdor|Eastern Kingdoms|Lordaeron|Khaz Modan|Stormwind|Ironforge|Darnassus|Orgrimmar|Undercity|Thunder Bluff|The Barrens|Durotar|Mulgore|Teldrassil|Darkshore|Ashenvale|Stonetalon Mountains|Desolace|Feralas|Thousand Needles|Tanaris|Silithus|Un'Goro Crater|Winterspring|Moonglade|Felwood|Azshara|Dustwallow Marsh|Dun Morogh|Loch Modan|Wetlands|Arathi Highlands|Hillsbrad Foothills|Alterac Mountains|Hinterlands|Tirisfal Glades|Silverpine Forest|Western Plaguelands|Eastern Plaguelands|Elwynn Forest|Westfall|Redridge Mountains|Duskwood|Deadwind Pass|Stranglethorn Vale|Swamp of Sorrows|Blasted Lands|Searing Gorge|Burning Steppes|Badlands|Blackrock Mountain|Dalaran|Gilneas|Quel'Thalas|Quel'Danas|Mount Hyjal|Darkmoon Faire
Goldshire|Northshire|Lakeshire|Darkshire|Sentinel Hill|Moonbrook|Westbrook Garrison|Raven Hill|Gold Coast Quarry|Westfall Lighthouse|Eastvale Logging Camp|Stonewatch|Morgan's Vigil|Nethergarde Keep|Stonard|Grom'gol|Booty Bay|Rebel Camp|Nesingwary|Gurubashi Arena|Yojamba Isle|Kargath|Thorium Point|Flame Crest|Thelsamar|Kharanos|Anvilmar|Menethil Harbor|Dun Modr|Dun Algaz|Dun Garok|Stromgarde|Refuge Pointe|Hammerfall|Southshore|Tarren Mill|Aerie Peak|Revantusk Village|Caer Darrow|Andorhal|Chillwind Camp|The Bulwark|Hearthglen|Tyr's Hand|Light's Hope Chapel|Deathknell|Brill|The Sepulcher|Pyrewood Village|Fenris Isle|Hillsbrad|Strahnbrad|Ravenholdt|Lake Lordamere
Crossroads|Ratchet|Camp Taurajo|Northwatch Hold|Wailing Caverns|Razor Hill|Sen'jin Village|Valley of Trials|Echo Isles|Skull Rock|Bloodhoof Village|Red Cloud Mesa|Camp Narache|Auberdine|Dolanaar|Shadowglen|Rut'theran Village|Astranaar|Splintertree Post|Zoram'gar Outpost|Raynewood Retreat|Sun Rock Retreat|Stonetalon Peak|Windshear Crag|Shadowprey Village|Nijel's Point|Ghost Walker Post|Kodo Graveyard|Gelkis|Magram|Camp Mojache|Feathermoon Stronghold|Thalanaar|Isle of Dread|Freewind Post|Shimmering Flats|Mirage Raceway|Great Lift|Gadgetzan|Steamwheedle Port|Caverns of Time|Marshal's Refuge|Cenarion Hold|Southwind Village|Twilight's Hammer|Scarab Wall|Everlook|Timbermaw Hold|Emerald Sanctuary|Bloodvenom Post|Nighthaven|Lake Elune'ara|Valormok|Talrendis Point|Theramore|Brackenwall Village|Alcaz Island|Blackfathom|Dark Portal|Booty Bay
Valley of Strength|Valley of Honor|Valley of Wisdom|Valley of Spirits|Cleft of Shadow|The Drag|Old Town|Dwarven District|Cathedral Square|Mage Quarter|Trade District|Deeprun Tram|Mystic Ward|Forlorn Cavern|Great Forge|Hall of Explorers|Elder Rise|Hunter Rise|Spirit Rise|Apothecarium|Rogues' Quarter|War Quarter|Magic Quarter|Temple of the Moon|Cenarion Enclave|Warsong Gulch|Arathi Basin|Alterac Valley|Blacksmith|Lumber Mill|Gold Mine|Stables|Iceblood|Stonehearth|Stormpike|Frostwolf|Drek'Thar|Vanndar Stormpike|Dun Baldar
]]
local instances=[[
Scarlet Monastery Graveyard|Scarlet Monastery Library|Scarlet Monastery Armory|Scarlet Monastery Cathedral|Scarlet Key|Houndmaster Loksey|Arcanist Doan|Bloodmage Thalnos|Interrogator Vishas|High Inquisitor Fairbanks|High Inquisitor Whitemane|Scarlet Commander Mograine
Blackrock Spire|Ring of Law|The Grim Guzzler|The Black Anvil|The Black Forge|The Manufactory|The Hall of Crafting|The Lyceum|The Seven|Marshal Windsor|Jail Break|Hurley Blackbreath|Plugger Spazzring|Phalanx|Guzzler Key|Prison Cell Key|Relic Coffer Key|Dark Keeper Key|Shadowforge Lock|The Rookery|Rookery Eggs|Father Flame|Jed Runewatcher|Gyth|Rend Blackhand|Drakkisath
Dire Maul Tribute Run|Gordok Ogre Suit|Gordok Courtyard Key|Knot Thimblejack|Captain Kromcrush|Guard Mol'dar|Guard Fengus|Guard Slip'kik|Cho'Rush the Observer|Stomper Kreeg|Hydrospawn|Zevrim Thornhoof|Pusillin|Alzzin the Wildshaper|Immol'thar|Tendris Warpwood|Illyanna Ravenoak|Magister Kalendris|Lethtendris|Old Ironbark|Key to the City|Baroness Anastari|Maleki the Pallid|Nerub'enkan|Magistrate Barthilas|Ramstein the Gorger|Hearthsinger Forresten|Timmy the Cruel|The Unforgiven|Instructor Malicia|Lord Alexei Barov|Lady Illucia Barov|Doctor Theolen Krastinov|Ras Frostwhisper|Jandice Barov|Vectus|Marduk Blackpool
Attunement to the Core|Blackhand's Command|Drakefire Amulet|Aqual Quintessence|Eternal Quintessence|Sulfuron Ingot|Majordomo|Ancient Petrified Leaf|The Eye of Divinity|The Eye of Shadow|Zandalarian Hero Charm|Heart of Hakkar|Hakkar the Soulflayer|Bloodlord Mandokir|High Priest Venoxis|High Priestess Jeklik|High Priest Thekal|Jin'do the Hexxer|The Prophet Skeram|Princess Huhuran|Battleguard Sartura|Fankriss the Unyielding|Ossirian the Unscarred|Anubisath|Deathknight Wing|Plague Quarter|Arachnid Quarter|Military Quarter|Construct Quarter|Frostwyrm Lair|Instructor Razuvious|Heigan the Unclean|Noth the Plaguebringer|Gothik the Harvester
Ragefire Chasm|Deadmines|Shadowfang Keep|The Stockade|Blackfathom Deeps|Gnomeregan|Razorfen Kraul|Scarlet Monastery|Graveyard|Library|Armory|Cathedral|Razorfen Downs|Uldaman|Zul'Farrak|Maraudon|Sunken Temple|Temple of Atal'Hakkar|Blackrock Depths|Lower Blackrock Spire|Upper Blackrock Spire|Dire Maul|Scholomance|Stratholme|Molten Core|Onyxia's Lair|Blackwing Lair|Zul'Gurub|Ahn'Qiraj|Ruins of Ahn'Qiraj|Temple of Ahn'Qiraj|Naxxramas|Blackwing|Blackrock|Dire Maul East|Dire Maul West|Dire Maul North|Blackhand|Dark Iron|Defias Brotherhood|Scarlet Crusade|Argent Dawn|Cenarion Circle|Hydraxian Waterlords|Brood of Nozdormu|Zandalar Tribe|Thorium Brotherhood|Bloodsail Buccaneers|Steamwheedle Cartel|Timbermaw|Wintersaber Trainers|Ravenholdt|Shen'dralar|Wildhammer Clan|Warsong Outriders|Silverwing Sentinels|The Defilers|League of Arathor
VanCleef|Edwin VanCleef|Mr. Smite|Cookie|Sneed|Rhahk'Zor|Mutanus|Naralex|Verdan|Archmage Arugal|Baron Silverlaine|Aku'mai|Mekgineer Thermaplugg|Charlga Razorflank|Herod|Whitemane|Mograine|Doan|Thalnos|Amnennar|Archaedas|Grimlok|Gahz'rilla|Witch Doctor Zum'rah|Chief Ukorz Sandscalp|Princess Theradras|Landslide|Celebras|Eranikus|Jammal'an|Hakkar|Shazzrah|General Angerforge|Golem Lord Argelmach|Emperor Dagran Thaurissan|Princess Moira Bronzebeard|Bael'Gar|Lord Incendius|Fineous Darkvire|Warchief Rend Blackhand|General Drakkisath|The Beast|Pyroguard Emberseer|Overlord Wyrmthalak|Prince Tortheldrin|King Gordok|Alzzin|Gordok|Baron Rivendare|Balnazzar|Ramstein|Darkmaster Gandling|Rattlegore|Kirtonos
Onyxia|Lucifron|Magmadar|Gehennas|Garr|Baron Geddon|Sulfuron Harbinger|Golemagg|Majordomo Executus|Ragnaros|Razorgore|Vaelastrasz|Broodlord Lashlayer|Firemaw|Ebonroc|Flamegor|Chromaggus|Nefarian|Jeklik|Venoxis|Mar'li|Mandokir|Arlokk|Thekal|Jin'do|Gahz'ranka|Kurinnaxx|Rajaxx|Moam|Buru|Ayamiss|Ossirian|Skeram|Sartura|Fankriss|Viscidus|Huhuran|Twin Emperors|Vek'nilash|Vek'lor|Ouro|C'Thun|Anub'Rekhan|Faerlina|Maexxna|Noth|Heigan|Loatheb|Razuvious|Gothik|Four Horsemen|Patchwerk|Grobbulus|Gluth|Thaddius|Sapphiron|Kel'Thuzad|Azuregos|Lord Kazzak|Emeriss|Lethon|Taerar|Ysondre
Thrall|Vol'jin|Cairne Bloodhoof|Sylvanas Windrunner|Varimathras|Rexxar|Tyrande Whisperwind|Malfurion Stormrage|Illidan Stormrage|Jaina Proudmoore|Anduin Wrynn|Varian Wrynn|Magni Bronzebeard|High Tinker Mekkatorque|Bolvar Fordragon|Lady Prestor|Arthas Menethil|Uther|Medivh|Khadgar|Gul'dan|Grommash Hellscream|Doomhammer|Tirion Fordring|Nat Pagle|Hemet Nesingwary|Alexstrasza|Ysera|Deathwing|Nozdormu|Malygos|Chromie|Elune|Cenarius|Lich King|Burning Legion|Scourge|Forsaken|Sin'dorei|Kaldorei|Darkspear|Bloodhoof|Bronzebeard|Earthen Ring|Kirin Tor
]]
local classes=[[
Warcraft|Alliance|Horde|Orc|Tauren|Troll|Undead|Human|Dwarf|Gnome|Night Elf|Paladin|Priest|Mage|Warrior|Shaman|Hunter|Druid|Rogue|Warlock|Retribution|Protection|Holy|Frost|Fire|Arcane|Affliction|Demonology|Destruction|Feral Combat|Restoration|Balance|Elemental|Enhancement|Discipline|Shadow|Arms|Fury|Assassination|Combat|Subtlety|Beast Mastery|Marksmanship|Survival|Blood Fury|War Stomp|Berserking|Will of the Forsaken|Stoneform|Shadowmeld|Escape Artist|Perception|Cannibalize
Blessing of Might|Blessing of Wisdom|Blessing of Salvation|Blessing of Kings|Blessing of Light|Blessing of Sanctuary|Blessing of Protection|Blessing of Freedom|Blessing of Sacrifice|Greater Blessing of Kings|Seal of Command|Seal of Righteousness|Seal of the Crusader|Seal of Justice|Seal of Light|Seal of Wisdom|Judgement|Holy Light|Flash of Light|Lay on Hands|Divine Shield|Divine Protection|Divine Intervention|Divine Favor|Holy Shock|Holy Shield|Consecration|Exorcism|Redemption|Hammer of Justice|Hammer of Wrath|Repentance|Cleanse|Purify|Turn Undead|Holy Wrath|Devotion Aura|Retribution Aura|Concentration Aura|Shadow Resistance Aura|Frost Resistance Aura|Fire Resistance Aura|Sanctity Aura|Righteous Fury|Reckoning|Vengeance|Benediction|Illumination|Verigan's Fist|Charger|Warhorse
Battle Stance|Defensive Stance|Berserker Stance|Battle Shout|Demoralizing Shout|Challenging Shout|Intimidating Shout|Charge|Intercept|Execute|Rend|Cleave|Bloodthirst|Whirlwind|Heroic Strike|Sunder Armor|Mortal Strike|Revenge|Slam|Overpower|Taunt|Thunder Clap|Shield Block|Shield Slam|Shield Wall|Shield Bash|Berserker Rage|Bloodrage|Pummel|Sweeping Strikes|Hamstring|Last Stand|Retaliation|Concussion Blow|Death Wish|Deep Wounds|Flurry|Disarm|Piercing Howl
Arcane Intellect|Arcane Brilliance|Arcane Missiles|Arcane Explosion|Arcane Power|Counterspell|Polymorph|Blink|Ice Block|Ice Barrier|Frostbolt|Frost Nova|Cone of Cold|Blizzard|Cold Snap|Frost Armor|Mage Armor|Ice Armor|Mana Shield|Fireball|Pyroblast|Fire Blast|Flamestrike|Scorch|Blast Wave|Combustion|Evocation|Presence of Mind|Slow Fall|Remove Lesser Curse|Conjure Water|Conjure Food|Teleport|Portal|Mana Ruby|Mana Citrine
Power Word Shield|Power Word Fortitude|Prayer of Fortitude|Divine Spirit|Shadow Protection|Prayer of Healing|Renew|Flash Heal|Greater Heal|Lesser Heal|Holy Nova|Holy Fire|Smite|Dispel Magic|Abolish Disease|Cure Disease|Psychic Scream|Mind Control|Mind Blast|Mind Flay|Mind Soothe|Mind Vision|Shadow Word Pain|Shadowform|Vampiric Embrace|Devouring Plague|Fear Ward|Resurrection|Inner Fire|Power Infusion|Lightwell|Shackle Undead|Levitate|Spirit of Redemption|Mana Burn
Windfury Totem|Windfury Weapon|Flametongue Weapon|Rockbiter Weapon|Frostbrand Weapon|Grounding Totem|Tremor Totem|Earthbind Totem|Mana Spring Totem|Mana Tide Totem|Strength of Earth Totem|Grace of Air Totem|Searing Totem|Stoneclaw Totem|Stoneskin Totem|Magma Totem|Fire Nova Totem|Healing Stream Totem|Chain Heal|Healing Wave|Lesser Healing Wave|Chain Lightning|Lightning Bolt|Lightning Shield|Earth Shock|Flame Shock|Frost Shock|Purge|Ghost Wolf|Stormstrike|Ancestral Spirit|Reincarnation|Water Walking|Far Sight|Nature's Swiftness|Elemental Mastery
Bear Form|Dire Bear Form|Cat Form|Travel Form|Aquatic Form|Moonkin Form|Healing Touch|Regrowth|Rejuvenation|Tranquility|Innervate|Rebirth|Mark of the Wild|Gift of the Wild|Thorns|Abolish Poison|Remove Curse|Entangling Roots|Hibernate|Barkskin|Nature's Grasp|Moonfire|Starfire|Wrath|Hurricane|Faerie Fire|Insect Swarm|Ferocious Bite|Claw|Swipe|Maul|Rip|Rake|Ravage|Pounce|Prowl|Shred|Feral Charge|Frenzied Regeneration|Enrage|Dash|Growl|Challenging Roar|Demoralizing Roar|Leader of the Pack|Omen of Clarity
Hunter's Mark|Aspect of the Hawk|Aspect of the Cheetah|Aspect of the Pack|Aspect of the Monkey|Aspect of the Wild|Feign Death|Mend Pet|Revive Pet|Tame Beast|Bestial Wrath|Freezing Trap|Frost Trap|Immolation Trap|Explosive Trap|Flare|Eagle Eye|Concussive Shot|Scatter Shot|Tranquilizing Shot|Aimed Shot|Multi-Shot|Arcane Shot|Auto Shot|Serpent Sting|Viper Sting|Scorpid Sting|Wyvern Sting|Raptor Strike|Wing Clip|Mongoose Bite|Deterrence|Trueshot Aura|Rapid Fire|Volley|Intimidation|Disengage|Broken Tooth|Lupos|Rhok'delar
Backstab|Ambush|Eviscerate|Sinister Strike|Slice and Dice|Kidney Shot|Cheap Shot|Sap|Gouge|Kick|Blind|Vanish|Stealth|Sprint|Evasion|Rupture|Garrote|Feint|Distract|Pick Pocket|Pick Lock|Preparation|Premeditation|Adrenaline Rush|Blade Flurry|Cold Blood|Hemorrhage|Ghostly Strike|Relentless Strikes|Deadly Poison|Instant Poison|Crippling Poison|Mind-numbing Poison|Wound Poison|Thistle Tea
Shadow Bolt|Shadowburn|Soul Fire|Searing Pain|Immolate|Corruption|Conflagrate|Rain of Fire|Hellfire|Life Tap|Drain Life|Drain Soul|Drain Mana|Death Coil|Siphon Life|Soul Link|Dark Pact|Ritual of Summoning|Banish|Enslave Demon|Fear|Howl of Terror|Shadow Ward|Demon Armor|Demon Skin|Curse of Agony|Curse of Doom|Curse of Tongues|Curse of Shadow|Curse of the Elements|Curse of Recklessness|Curse of Weakness|Soulstone|Healthstone|Spellstone|Firestone|Soul Shard|Imp|Voidwalker|Succubus|Felhunter|Infernal|Doomguard|Dreadsteed|Felsteed|Dark Iron Dwarves
]]
local trades=[[
Minor Healing Potion|Lesser Healing Potion|Greater Healing Potion|Superior Healing Potion|Minor Mana Potion|Lesser Mana Potion|Mana Potion|Superior Mana Potion|Minor Rejuvenation Potion|Major Rejuvenation Potion|Discolored Healing Potion|Greater Discolored Healing Potion|Lesser Discolored Healing Potion|Rage Potion|Great Rage Potion|Mighty Rage Potion|Swim Speed Potion|Elixir of Water Breathing|Elixir of Greater Water Breathing|Elixir of Water Walking|Elixir of Minor Defense|Elixir of Defense|Elixir of Superior Defense|Elixir of Minor Fortitude|Elixir of Minor Agility|Elixir of Lesser Agility|Elixir of Agility|Elixir of Giants|Elixir of Demonslaying|Elixir of Wisdom|Elixir of Greater Intellect|Elixir of Lion's Strength|Elixir of Firepower|Elixir of Detect Lesser Invisibility|Elixir of Detect Invisibility|Elixir of Detect Demon|Elixir of Dream Vision|Elixir of Poison Resistance|Elixir of Brute Force|Elixir of Minor Spirit|Elixir of Spirit|Minor Arcane Elixir|Minor Troll's Blood Elixir|Lesser Troll's Blood Elixir|Minor Cleric's Elixir|Mana Well
Arcane Elixir|Oil of Immolation|Shadow Oil|Frost Oil|Goblin Rocket Fuel|Ghost Dye|Wildvine Potion|Purification Potion|Gift of Arthas|Catseye Elixir|Dreamless Sleep Potion|Greater Dreamless Sleep Potion|Major Troll's Blood Potion|Weak Troll's Blood Potion|Strong Troll's Blood Potion|Mighty Troll's Blood Potion|Magic Resistance Potion|Fire Protection Potion|Shadow Protection Potion|Nature Protection Potion|Frost Protection Potion|Holy Protection Potion|Lesser Invisibility Potion|Swiftness of Zanza|Spirit of Zanza|Sheen of Zanza|Transmute Arcanite|Transmute Iron to Gold|Transmute Mithril to Truesilver|Transmute Water to Air|Transmute Fire to Earth|Transmute Earth to Water|Transmute Air to Fire|Transmute Undeath to Water|Transmute Life to Earth
Deeprock Salt|Rugged Hide|Cured Heavy Hide|Cured Thick Hide|Enchanted Leather|Enchanted Thorium Bar|Thorium Shells|Dense Blasting Powder|Mithril Casing|Mithril Tube|Goblin Rocket Boots|Goblin Mortar|Goblin Jumper Cables XL|Gnomish Battle Chicken|Gnomish Death Ray|Gnomish Mind Control Cap|Gnomish Net-o-Matic Projector|Goblin Rocket Helmet|Field Repair Bot|Fiery Weapon|Crusader|Lifestealing|Icy Chill|Lesser Mystic Essence|Lesser Magic Essence|Lesser Nether Essence|Greater Astral Essence|Lesser Astral Essence|Small Glimmering Shard|Large Glimmering Shard|Small Radiant Shard|Large Radiant Shard|Small Glowing Shard|Large Glowing Shard
Alchemy|Herbalism|Blacksmithing|Mining|Leatherworking|Skinning|Tailoring|Enchanting|Engineering|Fishing|Cooking|First Aid|Lockpicking|Disenchant|Transmute|Elixir|Flask|Potion|Draught|Reagent|Goblin Engineering|Gnomish Engineering|Weaponsmith|Armorsmith|Dragonscale Leatherworking|Tribal Leatherworking|Elemental Leatherworking|Mooncloth|Runecloth|Mageweave|Linen Cloth|Wool Cloth|Silk Cloth|Felcloth|Spider's Silk|Shadow Silk|Ironweb Spider Silk|Thick Spider's Silk|Rugged Leather|Thick Leather|Heavy Leather|Medium Leather|Light Leather|Cured Rugged Hide|Devilsaur Leather|Black Dragonscale|Core Leather|Light Hide|Salt Shaker|Refined Deeprock Salt
Peacebloom|Silverleaf|Earthroot|Mageroyal|Briarthorn|Swiftthistle|Stranglekelp|Bruiseweed|Wild Steelbloom|Grave Moss|Kingsblood|Liferoot|Fadeleaf|Goldthorn|Khadgar's Whisker|Wintersbite|Firebloom|Purple Lotus|Arthas' Tears|Sungrass|Blindweed|Ghost Mushroom|Gromsblood|Golden Sansam|Dreamfoil|Mountain Silversage|Plaguebloom|Icecap|Black Lotus|Wildvine|Bloodvine|Felwood|Blackmouth Oil|Fire Oil|Stonescale Oil|Oily Blackmouth|Firefin Snapper|Stonescale Eel|Deviate Fish|Raw Nightfin Snapper|Winter Squid|Savory Deviate Delight|Grilled Squid|Nightfin Soup|Runn Tum Tuber Surprise|Smoked Desert Dumplings|Dragonbreath Chili|Tender Wolf Steak
Empty Vial|Leaded Vial|Crystal Vial|Imbued Vial|Philosopher's Stone|Arcanite Bar|Thorium Bar|Mithril Bar|Truesilver Bar|Bronze Bar|Iron Bar|Steel Bar|Copper Bar|Gold Bar|Silver Bar|Tin Bar|Dark Iron Bar|Elementium Bar|Copper Ore|Tin Ore|Iron Ore|Silver Ore|Gold Ore|Mithril Ore|Truesilver Ore|Thorium Ore|Dark Iron Ore|Elementium Ore|Rich Thorium Vein|Arcane Crystal|Black Diamond|Azerothian Diamond|Large Opal|Huge Emerald|Blue Sapphire|Star Ruby|Citrine|Aquamarine|Jade|Shadowgem|Malachite|Moss Agate|Tigerseye|Rough Stone|Coarse Stone|Heavy Stone|Solid Stone|Dense Stone|Dense Dynamite|Goblin Sapper Charge|Thorium Grenade|Iron Grenade|Goblin Jumper Cables|Fused Wiring|Thorium Widget|Truesilver Transformer
Strange Dust|Soul Dust|Vision Dust|Dream Dust|Illusion Dust|Small Brilliant Shard|Large Brilliant Shard|Nexus Crystal|Greater Eternal Essence|Lesser Eternal Essence|Greater Nether Essence|Greater Mystic Essence|Greater Magic Essence|Righteous Orb|Golden Pearl|Iridescent Pearl|Black Pearl|Living Essence|Essence of Air|Essence of Fire|Essence of Water|Essence of Earth|Essence of Undeath|Elemental Fire|Elemental Earth|Elemental Air|Elemental Water|Heart of Fire|Breath of Wind|Globe of Water|Core of Earth|Lava Core|Fiery Core|Blood of the Mountain|Pristine Black Diamond
Elixir of the Mongoose|Elixir of Fortitude|Elixir of Ogre Strength|Elixir of Minor Strength|Elixir of Greater Defense|Elixir of Greater Agility|Elixir of the Sages|Elixir of Shadow Power|Elixir of Greater Firepower|Elixir of Frost Power|Greater Arcane Elixir|Mageblood Potion|Greater Mana Potion|Major Mana Potion|Major Healing Potion|Healing Potion|Free Action Potion|Living Action Potion|Restorative Potion|Limited Invulnerability Potion|Swiftness Potion|Invisibility Potion|Greater Fire Protection Potion|Greater Nature Protection Potion|Greater Frost Protection Potion|Greater Shadow Protection Potion|Greater Arcane Protection Potion|Flask of the Titans|Flask of Supreme Power|Flask of Distilled Wisdom|Flask of Chromatic Resistance|Flask of Petrification|Demonic Rune|Dark Rune|Juju Power|Juju Might|Winterfall Firewater|Rumsey Rum Black Label|Noggenfogger Elixir|Lesser Wizard Oil|Brilliant Wizard Oil|Brilliant Mana Oil|Dense Sharpening Stone|Elemental Sharpening Stone
]]
local play=[[
Greater Blessing of Might|Greater Blessing of Wisdom|Greater Blessing of Salvation|Greater Blessing of Light|Greater Blessing of Sanctuary|Judgement of Wisdom|Judgement of Light|Judgement of the Crusader|Divine Intellect|Improved Blessing of Might|Improved Blessing of Wisdom|Improved Devotion Aura|Improved Retribution Aura|Improved Lay on Hands|Pursuit of Justice|Divine Strength|Spiritual Focus|Eye for an Eye|Vindication
Looking for Group|Looking for More|Group Finder|World Boss|Raid Leader|Raid Assist|Loot Council|Main Spec|Off Spec|Main Hand|Off Hand|Area of Effect|Damage over Time|Heal over Time|Mana Regeneration|Mana per Five|Spell Damage|Best in Slot|Soulbound|Roll Need|Roll Greed|Soulstone Resurrection|Battle Resurrection|Safe Spot|Summoning Stone|Meeting Stone|Repair Bot|Warlock Summon|Hearthstone Cooldown|Flight Point|Auctioneer|Buy Order|Buyout Price|Rested Experience|Hearth Location|Quest Giver|Quest Log|Quest Chain|World PvP
Hearthstone|Flight Master|Flight Path|Wind Rider|Gryphon|Wyvern|Hippogryph|Zeppelin|Raptor|Mechanostrider|Kodo|Frostsaber|Winterspring Frostsaber|Swift Zulian Tiger|Rivendare's Deathcharger|Skeletal Horse|Riding|Mana|Rage|Energy|Focus|Aggro|Threat|Melee|Ranged|Cooldown|Global Cooldown|Crowd Control|Diminishing Returns|Line of Sight|Hit Cap|Spell Power|Attack Power|Resistance|Stamina|Intellect|Agility|Strength|Spirit|Spirit Healer|Resurrection Sickness|Corpse Run|Respawn|Dungeon Reset|Summon|Tank|Healer|Offtank|DPS|AoE|DoT|HoT|PvP|PvE|LFG|LFM|AFK|DND|BRB|OOM|WTS|WTB|COD|BoE|BoP|Bind on Equip|Bind on Pickup|Bags|Backpack|Bank|Guild|Guild Master|Guild Charter|Whisper|Party|Raid|Ready Check|Main Tank|Master Loot|Need Before Greed|Soft Reserve|Hard Reserve|Dispel|Interrupt|Debuff|Buff|World Buffs|Mana Break|Durability|Repair|Auction House|Buyout|Enchant|Enchanting Rod|Talent Points|Reputation|Exalted|Revered|Honored|Friendly|Garrison|Honour|Knight-Captain|Grand Marshal|High Warlord|Rank Fourteen|Flag Carrier|Speed Run|Attunement|Hearth|Skinning Knife|Fishing Pole|Arclight Spanner|Blacksmith Hammer|Pickaxe|Ankh|Flash Powder|Rune of Portals|Rune of Teleportation|Symbol of Kings|Symbol of Divinity|Sacred Candle|Wild Thornroot
Thunderfury|Sulfuras|Hand of Ragnaros|Sulfuron Hammer|Atiesh|Ashbringer|Quel'Serrar|Arcanite Reaper|Anathema|Dal'Rend|Edgemaster's Handguards|Lionheart Helm|Hand of Justice|Blackhand's Breadth|Mark of Fordring|Skullflame Shield|Force of Will|Ironfoe|Thrash Blade|Briarwood Reed|Black Lotus|Black Qiraji Resonating Crystal|Eye of Sulfuras|Bindings of the Windseeker|Flurry Axe|Nightfall|Cloudkeeper Legplates|Devilsaur Gauntlets|Devilsaur Leggings|Helm of Wrath|Judgement Armor|Lawbringer Armor|Netherwind|Bloodfang|Giantstalker|Dragonstalker|Earthfury|Ten Storms|Stormrage|Cenarion|Transcendence|Prophecy|Nemesis|Felheart|Arcanist|Might|Dreadnaught|Redemption|Cryptstalker|Bonescythe|Frostfire|Plagueheart|Dreamwalker|Earthshatter|Faith|Onyxia Scale Cloak|Seal of Ascension|Skeleton Key|Shadowforge Key|Crescent Key|Scourgestone|Blackrock Medallion|Argent Dawn Commission|Belt of the Archmage|Robe of the Archmage|Truefaith Vestments|Gloves of Spell Mastery|Head of Onyxia|Rallying Cry of the Dragonslayer|Warchief's Blessing|Spirit of Zandalar|Songflower Serenade|Dire Maul Tribute|Chronoboon Displacer
Murloc|Gnoll|Trogg|Kobold|Furbolg|Quilboar|Worgen|Satyr|Centaur|Ogre|Dragonkin|Drake|Whelp|Naga|Harpy|Gargoyle|Abomination|Banshee|Wraith|Dreadlord|Doomguard|Ancient|Treant|Frostsaber|Silithid|Qiraji|Scarabs|Ravager|Devilsaur|Basilisk|Crocolisk|Scorpid|Hyena|Tallstrider|Plainstrider|Wind Serpent|Dragonhawk|Chimaera|Gorilla|Boar|Razorfen|Dire Wolf|Elemental|Undead|Humanoid|Demon|Beast|Giant|Critter|Goblin|High Elf|Blood Elf|Dark Iron Dwarf|Timbermaw Furbolg|Nightmare|Emerald Dream|Twisting Nether|Maelstrom
]]
local classTalk=[[
Druids|Feral|Resto|Boomkin|Moonkin|Feral Druid|Balance Druid|Resto Druid|Restoration Druid|Druid Tank|Druid Healer|Tauren Druid|Night Elf Druid|Battle Rez|Brez|Bear Tank|Cat DPS|Powershifting|Shapeshift|Faerie Fire Feral|Feral Aggression|Heart of the Wild|Nature's Grace|Nature's Focus|Improved Mark of the Wild|Improved Rejuvenation|Nature's Reach|Swiftmend|Furor|Moonglow|Moonfury|Natural Shapeshifter|Feline Swiftness|Primal Fury|Savage Fury|Predatory Strikes|Soothe Animal|Track Humanoids|Tiger's Fury|Bash|Teleport Moonglade|Keeper Remulos
Paladins|Pally|Ret Paladin|Prot Paladin|Holy Paladin|Retribution Paladin|Protection Paladin|Ret Aura|Salv|BoK|Bubble Hearth|Improved Seal of Righteousness|Holy Power|Guardian's Favor|Improved Righteous Fury|Improved Judgement|Sense Undead|Summon Warhorse|Summon Charger
Priests|Shadow Priest|Holy Priest|Disc Priest|Discipline Priest|Shadow Weaving|Improved Power Word Shield|Spirit Tap|Shadow Focus|Shadow Reach|Shadow Affinity|Shadow Vulnerability|Blackout|Improved Renew|Divine Fury|Inner Focus|Meditation|Inspiration|Holy Specialization|Improved Fortitude|Desperate Prayer|Elune's Grace|Starshards|Hex of Weakness|Shadowguard|Touch of Weakness|Feedback|Prayer of Shadow Protection|Prayer of Spirit|Weakened Soul|Wand Specialization
Warriors|Protection Warrior|Prot Warrior|Fury Warrior|Arms Warrior|Fury Prot|Off Tank|Stance Dance|Defiance|Tactical Mastery|Anger Management|Unbridled Wrath|Dual Wield Specialization|Cruelty|Impale|Blood Craze|Improved Execute|Shield Specialization|One-Handed Weapon Specialization|Improved Sunder Armor|Improved Taunt|Shield Spike|Sunder|Whirlwind Axe|Whirlwind Sword|Whirlwind Warhammer
Mages|Frost Mage|Fire Mage|Arcane Mage|Sheep|Decurse|Fire Ward|Frost Ward|Dampen Magic|Amplify Magic|Detect Magic|Mana Agate|Mana Jade|Conjure Mana Ruby|Mage Water|Conjured Crystal Water|Conjured Cinnamon Roll|Ignite|Improved Blizzard|Shatter|Winter's Chill|Frostbite|Permafrost|Ice Shards|Arctic Reach|Improved Scorch|Impact|Arcane Concentration|Arcane Meditation|Arcane Instability|Clearcasting|Pyro|Arcane Subtlety|Fire Vulnerability
Rogues|Combat Rogue|Assassination Rogue|Subtlety Rogue|Hemo|Combo Points|Riposte|Improved Sap|Master of Deception|Silence|Elusiveness|Vigor|Malice|Ruthlessness|Seal Fate|Opportunity|Lethality|Precision|Aggression|Sword Specialization|Dagger Specialization|Combat Swords|Combat Daggers|Improved Sinister Strike|Improved Backstab|Improved Kick|Detect Traps|Disarm Trap|Safe Fall|Blind Powder|Expose Armor|Poisons
Warlocks|Affliction Warlock|Demonology Warlock|Destruction Warlock|Demon Summoning|Summon Imp|Summon Voidwalker|Summon Succubus|Summon Felhunter|Create Soulstone|Create Healthstone|Ritual of Doom|Inferno|Demonic Sacrifice|Unending Breath|Eye of Kilrogg|Sense Demons|Detect Invisibility|Improved Corruption|Fel Domination|Master Summoner|Master Demonologist|Demonic Embrace|Shadow Mastery|Ruin|Shadow Trance|Curse of Exhaustion|Amplify Curse|Health Funnel|Soul Shards|Blood Pact|Seduction|Spell Lock|Devour Magic|Lash of Pain
Shamans|Enhancement Shaman|Elemental Shaman|Resto Shaman|Restoration Shaman|Totems|Cure Poison|Water Breathing|Astral Recall|Frost Resistance Totem|Fire Resistance Totem|Nature Resistance Totem|Windwall Totem|Windfury|Windwall|Tranquil Air Totem|Sentry Totem|Poison Cleansing Totem|Disease Cleansing Totem|Flametongue Totem|Elemental Fury|Elemental Focus|Lightning Mastery|Totemic Mastery|Totemic Focus|Nature's Guidance|Ancestral Healing|Ancestral Fortitude|Healing Way|Healing Focus|Healing Grace|Improved Weapon Totems|Totem Twisting
Hunters|Beast Mastery Hunter|Marksmanship Hunter|Survival Hunter|Marksman|Pet Happiness|Feed Pet|Beast Training|Call Pet|Dismiss Pet|Eyes of the Beast|Beast Lore|Scare Beast|Track Beasts|Track Hidden|Track Dragonkin|Track Undead|Aspect of the Beast|Tranq Shot|Distracting Shot|Counterattack|Trueshot|Bestial Discipline|Bestial Swiftness|Unleashed Fury|Frenzy|Spirit Bond|Improved Aspect of the Hawk|Improved Revive Pet|Improved Mend Pet|Improved Feign Death|Entrapment|Surefooted|Ammunition|Quiver|Ammo Pouch|Pet Training|Bite|Screech|Dive|Lightning Breath|Furious Howl
Night Elves|Orcs|Trolls|Dwarves|Gnomes|Darkspear Troll|Tauren Warrior|Tauren Shaman|Orc Warrior|Undead Rogue|Undead Priest|Undead Mage|Dwarf Priest|Gnome Mage|Human Paladin|Night Elf Hunter|Night Elf Priest|Find Treasure|Expansive Mind|Diplomacy|Axe Specialization|Gun Specialization|Bow Specialization|Quickness|Cultivation|Beast Slaying|Hardiness|Command|Endurance|The Human Spirit|Wisp Spirit|Nature Resistance|Frost Resistance|Shadow Resistance|Arcane Resistance|Underwater Breathing
WoW|WoW Forever|World of Warcraft|Raid Group|Respec|Dual Spec|Talent Tree|BiS|Pre-Raid BiS|DKP|PUG|Guild Run|Farm Run|Alt Run|Loot Master|Loot Roll|Need Roll|Greed Roll|MS|OS|Ranged Slot|Raid Lockout|Raid ID|Reset Timer|Instance Cap|Dungeon Group|Dungeon Finder|Looking for Tank|Looking for Healer|Tank and Spank|Trash Pack|Boss Pull|Add Phase|Enrage Timer|DPS Check|Damage Meter|Threat Meter|Healing Meter|Boss Mechanics|Trash Pull|Body Pull|Chain Pull|Line of Sight Pull|Aggro Radius|Raid Buffs|Buff Cap|Consumables|Cooldowns|Battle Res|Combat Res|Mana Pot|Health Pot|Stack of Mats|Reagents|Vendor Price|Enchanting Mats|Resist Gear|Nature Resist|Fire Resist|Frost Resist|Shadow Resist|Spell Hit|Spell Crit|Crit Chance|Healing Power|Bonus Healing|Weapon Skill|Weapon Speed|Weapon Damage|Weapon Trainer|Mount Trainer|Class Trainer|Pet Trainer|Rested XP|Quest Item|Quest Reward|Turn In|Level Cap|Elite Quest|Group Quest|Spirit Rez|Soulbound Item|Raid Marker|Skull Marker|Cross Marker|AFK Check|AV|WSG|AB|RFC|WC|SFK|BFD|RFK|RFD|SM|ZF|BRD|LBRS|UBRS|DM East|DM West|DM North|Strat Live|Strat Undead|Scholo|Mara|MC|BWL|ZG|AQ20|AQ40|Naxx|Ony|STV|LF DPS|WTT|XP|HK|GCD|LoS|CC|RP|RPPvP
]]
-- Only tight game phrases can replace multiple tokens. In particular, never
-- convert "drew it" without class context or export fragments to direct chat.
local specific=[[
Feral Druid=fural druid,fearl druid,ferrel druid,feral drew it,feral drew id,feral truid,fural drew it
Balance Druid=balance drew it,balance drew id,balance truid
Restoration Druid=restoration drew it,restoration drew id,restoration truid
Resto Druid=resto drew it,resto drew id,resto truid,resto drewed
Night Elf Druid=night elf drew it,night elf drew id,night elf truid
Tauren Druid=tauren drew it,tauren drew id,tauren truid,tour and drew it,touren druid
Druid healer=drew it healer,drew id healer
Druid tank=drew it tank,drew id tank
Druid form=drew it form,drew id form
Feign Death=fane death
]]
-- Only these unambiguous single-token mishearings qualify for automatic
-- replacement. The order also determines priority in the companion's 60 slots.
local exact=[[
Druid=truid,druidd,drued,druiid,drewid,druide
Druids=truids,drewids,druidds
Innervate=intervate,innervait,innervatte
Moonkin=moonken,moonkinne
Shaman=shamman
Stratholme=strathom
Orgrimmar=orgrama,orgramma,orgrimer,orgrima,orgrema,orgrimar,ogrimmar,ogrimar,orgrimmer,orgrammar,orgremar,orgromar,orgrumma,orgrimma,ogrema,ogrima,ogremar,ograma,orgrummar,ogrimmer,orgimmar
Sungrass=sungras,sungrasse
Scholomance=skullomance,scholamance,skolomance,scolomance
Darnassus=darnasus,darnassas,darnasuss,darnassis
Durotar=durotarr,durotor
Mulgore=mulgor,mulgour
Azeroth=azerath,azaroth
Teldrassil=teldrasil,teldrassel
Dalaran=dallaran,dalaron
Tanaris=tannaris,tanariss
Feralas=feralis,feraless
Ashenvale=ashenveil,ashenvail
Gadgetzan=gadgetsan,gadgetzhan
Gnomeregan=gnomeragan,gnomeregon,nomeregan,gnomerregan,gnomergan
Stratholme=stratholm,strathome,strathholm,strathholme
Maraudon=maradon,mauradon
Onyxia=onyxiaa,onixia,onyxya
Ragnaros=ragnoros,ragnarus
Naxxramas=naxramas,naxxramus
Thunderfury=thunderfurie
Hearthstone=hearthston
Khadgar=kadgar,khadghar
Dun Morogh=dunmorogh
Zul'Farrak=zulfarrak,zulfarak,zulfarack,zulfarrack
Zul'Gurub=zulgurub
C'Thun=cthun
Kel'Thuzad=kelthuzad
Tirisfal=tirisfall,tirrisfal
Nefarian=nefarion
Rivendare=rivendaire
Stranglethorn=stranglethorne
Mithril=mithrill
Thorium=thorrium
Stonetalon=stonetallon
Silithus=silithis,silithuss
]]
-- Split sounds, overlaps with English, and most proper nouns stay suggestions.
local review=[[
Druid=drew id,droo id,drood,dru it
Druids=drew ids,droo ids,droods
Feral Druid=feral droid,feral drew,feral dru it
Balance Druid=balance droid,balance dru it
Resto Druid=resto droid,rest oh druid
Restoration Druid=restoration droid
Tauren=touren,taurin,taurren
Night Elf=night elve,nightelf,knight elf
Night Elves=knight elves,nightelves
Orgrimmar=orgri mar
Undead=un dead
Warlock=war lock,war loc
Warlocks=war locks
Shaman=shamen,shay man,shaw man,shammon
Shamans=shammans
Mage=maje
Paladin=pal adin,pala din,palladyn,pelidon
Paladins=palladins
Hunter's Mark=hunters mark
Mark of the Wild=mark of the wilde,mark of the while
Bear Form=bare form,bear foam
Dire Bear Form=dire bare form
Cat Form=cat foam
Travel Form=travel foam
Moonkin=moon kin,moon kinn
Moonkin Form=moon kin form,moon can form
Boomkin=boom kin
Barkskin=bark skin
Starfire=star fire
Faerie Fire=fairy fire,faery fire
Innervate=inner bait,inner weight
Tranquility=tranquillity
Regrowth=re growth
Rebirth=re birth
Swiftmend=swift mend
Battle Rez=battle rest,battle resz,battle reds
Vampiric Embrace=vampire embrace
Mind Flay=mind play
Holy Light=holy lite
Flash of Light=flash of lite
Hammer of Justice=hammer of justus
Lay on Hands=layon hands
Divine Shield=divine sheeled
Seal of Command=seal of comand
Blessing of Wisdom=blessing of wizdom
Blessing of Salvation=blessing of salivation
Sanctity Aura=sanctity ora
War Stomp=warstomp
Bloodthirst=blood thirst
Thunder Clap=thunderclap
Whirlwind=whirl wind
Shadowmeld=shadow meld
Backstab=back stab
Stealth=stelth
Eviscerate=evisserate
Cheap Shot=cheapshot
Sinister Strike=sinister stryke
Feign Death=feign deaf,fein death
Tranquilizing Shot=tranquilising shot,tranqilizing shot
Aimed Shot=aim shot
Pet Training=pettraining
Flametongue Weapon=flame tongue weapon
Healing Wave=healing waive
Chain Heal=chain heel
Earth Shock=earthshock
Mana Tide Totem=mana tied totem
Windfury Weapon=wind fury weapon
Stormstrike=storm strike
Felhunter=fel hunter,fell hunter
Soul Shard=soulshard
Soul Shards=soulshards
Life Tap=lifetap
Fireball=fire ball
Flamestrike=flame strike
Pyroblast=pyro blast
Polymorph=poly morph
Power Word Shield=power word sheild,power ward shield
Power Word Fortitude=power ward fortitude
Shadow Word Pain=shadow ward pain
Dispel=dis spell
Debuff=de buff
Cooldowns=cool downs
DPS=d p s,dee pee ess,dp s
PvP=p v p,pee vee pee
PvE=p v e,pee vee ee
LFG=l f g,lf g
LFM=l f m
WTB=w t b
WTS=w t s
AFK=a f k
AoE=a o e
BRD=b r d
UBRS=u b r s
LBRS=l b r s
BWL=b w l
WSG=w s g
Earthroot=earth route
Crystal Vials=crystal viles
Leaded Vials=leaded viles
Empty Vials=empty viles
Imbued Vials=imbued viles
Heavy Runecloth Bandages=heavy rune cloth bandages
Mooncloth Bag=moon cloth bag
Runecloth Bag=rune cloth bag
Gromsblood=groms blud
Black Lotus=black lotis
Arcanite Bar=arc knight bar,arcanight bar
Arcanite=arcanight
Silithus=silith iss
Zul'Farrak=zool farrak,zul far rack,zolforak,zolforok,zulforak,zul for rock,zull for rock,zoll for rock
Zul'Gurub=zul guru b
Ahn'Qiraj=ahn kiraj,an kiraj,ahn qiraj
Naxxramas=nax ramus,naxx ramus
Blackwing Lair=black wing lare
Ragnaros=rag naros
Stratholme=strat home,strat holm
Orgrimmar=org rama,org ram a,org ramma,org grammar,or grammar,or gramma,or grandma,or grimmer,org rimmer,org rim mar,or grim mar,orgrimm ar,or grim are,ogre mar,ogre ma
Stormwind=storm wind,storm win,storm went
Ironforge=iron forge
Thunder Bluff=thunderbluff,thunder bluffs
Undercity=under city
Darnassus=darn asses,darn ass us
Durotar=duro tar,duro tor
Mulgore=mull gore,mul gore
Wailing Caverns=whaling caverns,wailing cavern,whaling cavern
Blackrock=black rock
Blackrock Depths=black rock depths,black rock debts,blackrock debts,blackrock devs,black rock devs,blackrock deaths,black rock deaths
Blackrock Spire=black rock spire,black rock spyre
Upper Blackrock Spire=upper black rock spire
Lower Blackrock Spire=lower black rock spire
Blackfathom Deeps=black fathom deeps,black fathom depths,blackfathom depths
Razorfen Kraul=razor fen kraul,razorfen crawl,razor fen crawl
Razorfen Downs=razor fen downs,razor-vendowns,razor-vendounds,razor vendounds,razor-downs,razor vendowns,razor fandowns
Ragefire Chasm=rage fire chasm,rage fire chasms
Scholomance=school of mance,skull o mance,scholo mance
Stratholme=strath home,strath holm,strath holme
Zul'Farrak=zul farak,zul farrak,zool farak
Zul'Gurub=zul gurub,zool gurub
Molten Core=molten corps
Onyxia's Lair=onyxias lair,onyxia's layer,onyxias layer
Naxxramas=nax ramas,naxx ramas
Dire Maul East=dire mall east,dire mole east
Dire Maul West=dire mall west,dire mole west
Dire Maul North=dire mall north,dire mole north
Blackwing Lair=black wing lair,black wing layer,blackwing layer
Scarlet Monastery=scarlet monetary,scarlett monastery
Shadowfang Keep=shadow fang keep,shadow fankeep,shadow fan keep
Dire Maul=dire mall,dire mole
Deadmines=dead mines,dead minds
Hearthstone=hearth stone,heart stone,heartstone
Westfall=west fall
Darkshore=dark shore
Redridge Mountains=red ridge mountains
Duskwood=dusk wood
Stranglethorn Vale=strangle thorn vale,strangle thorne vale,stranglethorn veil,strangle thorn veil,strangle thornvale
Silverpine Forest=silver pine forest
Ashenvale=ashen vale,ashen veil
Winterspring=winter spring
Crossroads=cross roads
Booty Bay=booty bae
Ratchet=ratchett
Loch Modan=lock modan,loch moden
Elwynn Forest=elwyn forest,elwin forest
Dun Morogh=dun morrow,dun morog
Goldshire=gold shire
Sungrass=sun grass,sung-rass,sung rass,sungres,sungress
Searing Gorge=searing george
Tirisfal Glades=tiris fall glades
Stonetalon Mountains=stone talon mountains
Grom'gol=grom gol,grom gold
Moonglade=moon glade
Felwood=fel wood,fell wood
Theramore=thera more
Dustwallow Marsh=dust wallow marsh
Gadgetzan=gadget zan
Menethil Harbor=menethil harbour
Hillsbrad Foothills=hills brad foothills
Tarren Mill=taren mill,tarren mil
Southshore=south shore
Mageroyal=mage royal,mageroyale
Golden Sansam=golden sansom,golden samson
Mountain Silversage=mountain silver sage
Wild Steelbloom=wild steel bloom
Plaguebloom=plague bloom
Wintersbite=winters bite,winter's bite
Blindweed=blind weed
Fadeleaf=fade leaf
Icecap=ice cap
Arthas' Tears=arthas tears,arthas's tears
Stonescale Oil=stone scale oil
Stonescale Eel=stone scale eel
Oily Blackmouth=oily black mouth
Truesilver Bar=true silver bar
Truesilver Ore=true silver ore
Arcanite Bar=arc anite bar,arkanite bar
Mithril Bar=mythril bar
Mithril Ore=mythril ore
Coarse Stone=course stone
Empty Vial=empty vile,empty viol
Leaded Vial=leaded vile,leaded viol
Crystal Vial=crystal vile,crystal viol
Imbued Vial=imbued vile,imbued viol
Elixir of Ogre Strength=elixir of ogre strenght,elixir of ogre's strength
Free Action Potion=free action portion
Mana Potion=manner potion,mana portion,monopotion
Healing Potion=healing portion
Kingsblood=kings blood,king's blood
Peacebloom=peace bloom
Silverleaf=silver leaf
Goldthorn=gold thorn
Stranglekelp=strangle kelp
Briarthorn=briar thorn
Swiftthistle=swift thistle
Liferoot=life root
Earthroot=earth root
Gromsblood=groms blood,grom's blood
Dreamfoil=dream foil
Firebloom=fire bloom
Runecloth=rune cloth
Mageweave=mage weave
Mooncloth=moon cloth
Blackmouth Oil=black mouth oil
Firefin Snapper=fire fin snapper
Khadgar's Whisker=khadgars whisker,kadgars whisker,kadgar's whisker
Elixir of the Mongoose=elixir of the mon goose
Windfury=wind fury
Frostbolt=frost bolt
Shadowfang=shadow fang
Shadowform=shadow form
Moonfire=moon fire
Innervate=inner vate
Feign Death=fain death,feign dead
Consecration=consecrasion
Lay on Hands=lay on hanz
Devotion Aura=devotion ora
Retribution Aura=retribution ora,retribution aurora
Concentration Aura=concentration ora
Blessing of Might=blessing of mite
Blessing of Kings=blessing of king's
Righteous Fury=righteous furry
Divine Shield=divine sheild
Soulstone=soul stone
Healthstone=health stone
Voidwalker=void walker
Windfury Totem=wind fury totem
Counterspell=counter spell
Earthbind Totem=earth bind totem
Rejuvenation=rejuvination
Shadow Bolt=shadowbolt
Frost Nova=frostnova
Hearthstone Cooldown=hearth stone cooldown
Warsong Gulch=war song gulch,warsong gultch
Arathi Basin=arathy basin,arathi basen
Alterac Valley=alter ack valley,alterac vally
Paladin=palladin,paladinn
Aggro=agro
Horde=hoard
]]

-- These sounds are common in ordinary conversation. Only offer them after a
-- travel preposition, and only as a reviewed edit within this dictation.
local directions={to=true,from=true,['in']=true,at=true,near=true,outside=true,into=true,
 inside=true,around=true,through=true,towards=true,toward=true}
local citySounds={
 ['ore groomer']=true,['or groomer']=true,['ore grommet']=true,['ore grammar']=true,
 ['ore grimmer']=true,['ore grim mar']=true,['orgroomer']=true,['orgrimor']=true,['orgrimmer']=true,
 ['orgrim or']=true,['ore grimar']=true,['ore gramma']=true,
}
local function travelName(tokens,i,j,k,phrase)
 local prev=tokens[i-1]
 if not prev or not phrase:sub(prev.b+1,tokens[i].a-1):match('^ +$') then return end
 -- Do not suggest changing "meet an Orgrimmar guard" or "Orgrim or Thrall".
 if (k=='an orgrimmar' or k=='orgrim or') and tokens[j+1] and
  phrase:sub(tokens[j].b+1,tokens[j+1].a-1):match('^ +$') and not directions[tokens[j+1].w] then return end
 if citySounds[k] and directions[prev.w] then return 'Orgrimmar' end
 if k=='sell for rock' and phrase:sub(1,prev.b):lower():match('%f[%a]going +to$') then return "Zul'Farrak" end
 if k:match('^an ') or k=='and urotar' then
  local prefix=phrase:sub(1,prev.b):lower():gsub(' +',' ')
  if not (prefix:match('%f[%a]meet$') or prefix:match('%f[%a]meet me$') or prefix:match('%f[%a]meet us$')
   or prefix:match('%f[%a]wait for you$') or prefix:match('%f[%a]wait for me$')) then return end
  local city=k:match('^an (.+)$')
  if city and (city=='orgrimmar' or citySounds[city]) then return 'in Orgrimmar' end
  if k=='and urotar' then return 'in Durotar' end
 end
end
-- Build on first use. Direct chat takes only a bounded subset of explicit
-- aliases. Never export roster, bag, transcript or map data as replacements.
local dict
local function build()
 if dict then return dict end
 local d={count=0,seen={},tokens={},auto={},starts={},match={},direct={},aliases=0,encounters={}}
 local function alias(from,to)
  local key=from:lower()
  if key==to:lower() or d.match[key] then return end
  d.match[key]=to;d.aliases=d.aliases+1
 end
 for line in exact:gmatch('[^\n]+') do
  local name,forms=line:match('^([^=]+)=(.+)$')
  for form in forms:gmatch('[^,]+') do
   alias(form,name);d.auto[form]=name
   if name:match("^[A-Za-z][A-Za-z'%-]*$") then d.direct[#d.direct+1]={form,name} end
  end
 end
 for line in specific:gmatch('[^\n]+') do
  local name,forms=line:match('^([^=]+)=(.+)$')
  for form in forms:gmatch('[^,]+') do
   alias(form,name);d.auto[form]=name;d.starts[form:match('^%S+')]=true
  end
 end
 for line in review:gmatch('[^\n]+') do
  local name,forms=line:match('^([^=]+)=(.+)$')
  for form in forms:gmatch('[^,]+') do alias(form,name) end
 end
 local singles={}
 for _,group in ipairs({places,instances,classes,trades,play,classTalk}) do
  for entry in group:gmatch('[^|\n]+') do
   local name=entry:lower()
   if group==instances and name:find(' ',1,true) then d.encounters[name]=true end
   if not d.seen[name] then
    d.seen[name]=true;d.count=d.count+1
    if name:find("[ '%-]") then
     alias(name:gsub("['%-]",''),entry)
     alias(name:gsub("[ '%-]",''),entry)
     alias(name:gsub("['%-]",' '),entry)
    end
    for w in entry:gmatch("[a-zA-Z][a-zA-Z'%-]+") do
     local k=w:lower()
     if #k>=4 and not singles[k] then
      singles[k]=true
      local prefix=k:sub(1,1)
      local bucket=d.tokens[prefix] or {};d.tokens[prefix]=bucket;bucket[#bucket+1]=w
     end
    end
   end
  end
 end
 dict=d;return d
end
function P:WarcraftWordCount()
 local d=build();return d.count,d.aliases
end
-- Reuse PadChat's bundled English item names. Build only the requested
-- two-letter prefix, without touching prices, bags, the AH or the speech prompt.
local itemCache={}
local function itemPrefix(key)
 return key:lower():gsub("[^a-z0-9]",''):sub(1,2)
end
local function itemBucket(p,key)
 local prefix=itemPrefix(key)
 local source=p.auctionNames and p.auctionNames[prefix]
 if not source then return end
 local locale=GetLocale and GetLocale()
 if locale and locale~='enUS' and locale~='enGB' then return end
 local bucket=itemCache[prefix]
 if bucket and bucket.source==source then return bucket end
 bucket={source=source,forms={},words={},names={}}
 itemCache[prefix]=bucket
 for name in source:gmatch('[^|\r\n]+') do
  if itemPrefix(name)==prefix then bucket.names[name:lower()]=true end
  -- Item variants with punctuation or numbers still supply words for Fix
  -- word, but only plain names can be offered as one reviewed replacement.
  if #name<=60 and name:match("^[A-Za-z][A-Za-z '%-]+$") then
   local flat=name:lower():gsub("[ '%-]",'')
   if #flat>=7 and flat:sub(1,2)==prefix then
    local old=bucket.forms[flat]
    if old==nil then bucket.forms[flat]=name
    elseif old~=name then bucket.forms[flat]=false end
   end
  end
  for w in name:gmatch("[A-Za-z][A-Za-z'%-]+") do
   if #w>=4 and itemPrefix(w)==prefix then bucket.words[w]=true end
  end
 end
 return bucket
end
local function itemName(p,k)
 if #k<7 or k:find("[^a-z '%-]") then return end
 local flat=k:gsub("[ '%-]",'')
 if #flat<7 then return end
 local bucket=itemBucket(p,flat)
 local name=bucket and bucket.forms[flat]
 if name and name:lower()~=k then return name end
end
-- A shorter spelling can itself belong to another item. For example, leave
-- "Bronze Warhammer" intact even though "War Hammer" is also an item.
local function knownItem(p,d,tokens,i,j,phrase)
 for a=i,math.max(1,j-8),-1 do
  local bucket=itemBucket(p,tokens[a].w)
  for b=j,math.min(#tokens,a+8) do
   local key=phrase:sub(tokens[a].a,tokens[b].b):lower()
   if d.seen[key] or bucket and bucket.names[key] then return true end
  end
 end
end
function P:WarcraftAlternatives(key,add)
 local d=build()
 if d.match[key] then add(d.match[key],true) end
 if #key>=4 then
  for _,w in ipairs(d.tokens[key:sub(1,1)] or {}) do
   if math.abs(#w-#key)<=2 then add(w,false) end
  end
  local bucket=itemBucket(self,key)
  if bucket then
   for w in pairs(bucket.words) do
    if math.abs(#w-#key)<=2 then add(w,false) end
   end
  end
 end
end
local function protect(value,personal)
 if not personal then return false end
 if personal[value] then return true end
 for _,name in pairs(personal) do if type(name)=='string' and name:lower()==value then return true end end
 return false
end
local token="[%w_\128-\255][%w_\128-\255'%-]*"
local function usable(p,m,phrase)
 if p.searchField or p.invitePicking or p.inviteReady or p.inviteBattleNet or p.bagLinks or m.numeric
  or m.text:match('^%s*/') or m.text:find('|',1,true) or phrase:find('[|/@#%c]') then return false end
 local v=p.db.voiceOptions or {}
 return v.wowWords~='off',v.wowWords
end
local function spans(phrase)
 local tokens={}
 for start,w,stop in phrase:gmatch('()('..token..')()') do tokens[#tokens+1]={a=start,b=stop-1,w=w:lower()} end
 return tokens
end
-- Draft-only phrase repairs. A destination needs a travel or dungeon cue.
-- Single player names, trade commands and ambiguous phrases stay reviewable.
local destinations={
 ['whaling caverns']='Wailing Caverns',['shadow fang keep']='Shadowfang Keep',['shadow fankeep']='Shadowfang Keep',
 ['black rock depths']='Blackrock Depths',['razor fen kraul']='Razorfen Kraul',['razor fen downs']='Razorfen Downs',
 ['razor vendowns']='Razorfen Downs',['razor vendounds']='Razorfen Downs',['razor-downs']='Razorfen Downs',
 ['razor-vendowns']='Razorfen Downs',['razor-vendounds']='Razorfen Downs',['razor-fend downs']='Razorfen Downs',
 ['dead mines']='Deadmines',['dead minds']='Deadmines',['strangle thorn vale']='Stranglethorn Vale',
 ['strangle thorne vale']='Stranglethorn Vale',['strangle thornvale']='Stranglethorn Vale',
 ['zolforak']="Zul'Farrak",['zolforok']="Zul'Farrak",['zulforak']="Zul'Farrak",['zul for rock']="Zul'Farrak",
 ['zull for rock']="Zul'Farrak",['zoll for rock']="Zul'Farrak",['or grimmer']='Orgrimmar',['or groomer']='Orgrimmar',
}
local routes={run=true,running=true,enter=true,clearing=true,inside=true,outside=true,
 ['going to']=true,['travel to']=true,['summon to']=true,['portal to']=true,['heading to']=true,
 ['fly to']=true,['summoned to']=true,['summon to the']=true,['portal to the']=true,['inn in']=true,
 ['healer for']=true,['tank for']=true,['dps for']=true,['group for']=true,['rogue for']=true,['mage for']=true}
local potions={buy=true,craft=true,make=true,brew=true,use=true,drink=true,need=true,needs=true}
local destinationStarts={}
for form in pairs(destinations) do destinationStarts[form:match('^%S+')]=true end
local function draftContext(tokens,i,phrase)
 if not destinationStarts[tokens[i].w] and tokens[i].w~='monopotion' then return end
 local prev=tokens[i-1]
 if not prev or not phrase:sub(prev.b+1,tokens[i].a-1):match('^ +$') then return end
 for n=math.max(i-3,1),i-1 do
  local prefix=phrase:sub(tokens[n].a,prev.b):lower():gsub(' +',' ')
  if routes[prefix] then return destinations end
 end
 if tokens[i].w=='monopotion' then
  local verb=prev.w=='a' and tokens[i-2] or prev
  if potions[verb.w] then return nil,'Mana Potion' end
 end
end
local function autoPhrase(d,phrase,personal)
 local tokens=spans(phrase)
 local parts,first,i={},1,1
 while i<=#tokens do
  local t=tokens[i]
  local last,name=i,nil
  if not protect(t.w,personal) then
   local places,potion=draftContext(tokens,i,phrase)
   if d.starts[t.w] or places then
    for j=math.min(i+3,#tokens),i+1,-1 do
     local k=phrase:sub(t.a,tokens[j].b):lower():gsub(' +',' ')
     name=d.auto[k] or places and places[k]
     if name then
      for n=i+1,j do if protect(tokens[n].w,personal) then name=nil;break end end
      if name then last=j;break end
     end
    end
   end
   name=name or d.auto[t.w] or potion or places and places[t.w]
  end
  if name then
   parts[#parts+1]=phrase:sub(first,t.a-1)
   parts[#parts+1]=name
   first=tokens[last].b+1
  end
  i=last+1
 end
 if first==1 then return phrase end
 parts[#parts+1]=phrase:sub(first)
 return table.concat(parts)
end
local function className(tokens,i,j,k,phrase)
 local prev=tokens[i-1]
 if not prev or not phrase:sub(prev.b+1,tokens[i].a-1):match('^ +$') then return end
 if (k=='drew wood' or k=='drew aid' or k=='drew odd') and
  (prev.w=='feral' or prev.w=='resto' or prev.w=='balance' or prev.w=='restoration') then return 'Druid' end
 if k=='drew it' and (prev.w=='a' or prev.w=='the' or prev.w=='my' or prev.w=='another' or prev.w=='our') then return 'Druid' end
 if k=='rouge' and (prev.w=='combat' or prev.w=='subtlety' or prev.w=='assassination') then return 'Rogue' end
 if k=='rope' or k=='rouge' then
  local rest=phrase:sub(tokens[j].b+1):lower()
  if rest:match('^ +to +use +sap%f[%A]') or rest:match('^ +to +sap%f[%A]') then return 'Rogue' end
  -- Only propose a class for "a rope for ..." when it names a known
  -- dungeon or encounter. Ordinary requests for a rope stay untouched.
  if prev.w=='a' and rest:match('^ +for +') and tokens[j+3] then
   for n=math.min(j+5,#tokens),j+3,-1 do
    local where=phrase:sub(tokens[j+2].a,tokens[n].b):lower():gsub(' +',' ')
    if build().encounters[where] then return 'Rogue' end
   end
  end
 end
end
function P:WarcraftPhrase(m,a,b,phrase,personal)
 local ok,mode=usable(self,m,phrase)
 if not ok or mode=='suggest' or m.fix then return phrase end
 local d=build()
 local left,right=m.text:sub(1,a),m.text:sub(b+1)
 if left:match("[%w_\128-\255'%-]$") and phrase:match("^[%w_\128-\255'%-]")
  or right:match("^[%w_\128-\255'%-]") and phrase:match("[%w_\128-\255'%-]$") then return phrase end
 local changed=autoPhrase(d,phrase,personal)
 if changed~=phrase and m:Accepts(left..changed..right) then return changed end
 return phrase
end
local beforePlayer={whisper=true,ask=true,tell=true,invite=true,summon=true,message=true,thank=true}
function P:WarcraftSuggestion(m,offset,phrase)
 local ok=usable(self,m,phrase)
 if not ok then return end
 local d=build()
 local tokens=spans(phrase)
 local personal=self:Studio().dictionary
 for i,t in ipairs(tokens) do
  local first=offset+t.a-1
  if not m.text:sub(1,first):match("[%w_\128-\255'%-]$") and not protect(t.w,personal) then
   for j=math.min(#tokens,i+4),i,-1 do
    local last=offset+tokens[j].b
    local k=phrase:sub(t.a,tokens[j].b):lower():gsub(' +',' ')
    local name=d.match[k] or travelName(tokens,i,j,k,phrase) or className(tokens,i,j,k,phrase)
     or not d.seen[k] and itemName(self,k)
    local prev=tokens[i-1]
    if not name and not d.seen[k] and prev and beforePlayer[prev.w] and j<=i+1 and self.SpokenPlayerName then
     local gap=phrase:sub(prev.b+1,t.a-1)
     -- Speech recognition can punctuate both pauses in "whisper, moon, whisper".
     -- Allow a reviewable spelling only for an exact, unique joined name.
     if prev.w=='whisper' and j==i+1 and gap:match('^,? +$') and (gap:find(',') or k:find(','))
      and phrase:sub(t.b+1,tokens[j].a-1):match('^,? +$') then
      local joined=t.w..' '..tokens[j].w
      local candidate=self:SpokenPlayerName(joined)
      if candidate and candidate:lower()==t.w..tokens[j].w then name=candidate end
     elseif gap:match('^ +$') then
      name=self:SpokenPlayerName(k)
     end
    end
    if name then
     for n=i+1,j do if protect(tokens[n].w,personal) then name=nil;break end end
    end
    if name and not d.seen[k] and not knownItem(self,d,tokens,i,j,phrase)
     and not m.text:sub(last+1):match("^[%w_\128-\255'%-]")
     and m:Accepts(m.text:sub(1,first)..name..m.text:sub(last+1)) then
     return {first=first,last=last,name=name,finish=offset+#phrase}
    end
   end
  end
 end
end
function P:WarcraftChatWords(words,personal)
 local v=self.db.voiceOptions
 if not v.wowDirect or v.wowWords=='off' then return end
 for _,pair in ipairs(build().direct) do
  if #words>=60 then break end
  if not protect(pair[1],personal) then words[#words+1]=pair[1]..'='..pair[2] end
 end
end
function P:WarcraftSettings()
 local v=self.pendingVoice
 if not v then return end
 local count=self:WarcraftWordCount()
 local mode=({off='Off',suggest='Suggest only'})[v.wowWords] or 'Fix drafts'
 local function choice(key)
  v.wowWords=key
  if key=='off' then v.wowDirect=false end
  self:UXRefresh();self.voiceInfo:SetText('WoW dictionary changed. Choose Save to keep it.')
 end
 self:UXDialog('WoW dictionary   /   '..mode,
  count..' English game terms plus item spellings. Fix drafts can turn Truid into Druid. Choose Fix name to review uncertain matches. Personal corrections come first.\n\n'..
  'Direct chat   •   '..(v.wowDirect and 'On' or 'Off')..'\nWhen enabled, the helper can also fix common single words before chat delivery. It shares 60 slots with your personal corrections. Addresses, numbers and searches are excluded.',{
   {'Fix drafts',function() choice('auto') end},
   {'Suggest only',function() choice('suggest') end},
   {'Off',function() choice('off') end},
   {v.wowDirect and 'Direct off' or 'Direct on',function()
    v.wowDirect=not v.wowDirect
    if v.wowDirect and v.wowWords=='off' then v.wowWords='suggest' end
    self:UXRefresh();self:WarcraftSettings()
   end}
  },2)
end
function P:WarcraftHintPacks(packs)
 local function add(label,value)
  packs[#packs+1]={label=label,value=value}
 end
 add('Classes','Druid, Paladin, Mage, Priest, Warrior, Warlock, Shaman, Hunter, Rogue, healer, DPS, tank, mana')
 add('Druid','Druid, Feral Druid, Resto Druid, Balance Druid, Moonkin, Innervate, Rejuvenation, Bear Form, Cat Form')
 add('Hunter',"Hunter, Beast Mastery, Marksmanship, Survival, Feign Death, Aimed Shot, Hunter's Mark, Mend Pet")
 add('Mage','Mage, Frostbolt, Frost Nova, Arcane Intellect, Fireball, Blizzard, Polymorph, Counterspell')
 add('Paladin','Paladin, Retribution, Consecration, Judgement, Blessing of Kings, Seal of Command, Holy Light')
 add('Priest','Priest, Shadow, Holy, Discipline, Power Word Shield, Fortitude, Mind Flay, Renew, Flash Heal')
 add('Rogue','Rogue, Stealth, Sap, Vanish, Backstab, Eviscerate, Cheap Shot, Sinister Strike, Kidney Shot')
 add('Shaman','Shaman, Resto, Enhancement, Elemental, Windfury Totem, Chain Heal, Earth Shock, Ghost Wolf')
 add('Warlock','Warlock, Soulstone, Healthstone, Summon, Shadow Bolt, Corruption, Voidwalker, Curse of Agony')
 add('Warrior','Warrior, Protection, Fury, Arms, Sunder Armor, Taunt, Charge, Shield Wall, Mortal Strike, Whirlwind')
 add('Races','Night Elf, Tauren, Orc, Undead, Troll, Human, Dwarf, Gnome, Horde, Alliance')
 add('Group finder','Looking for group, dungeon, Druid, healer, tank, DPS, invite, summon, instance, raid, guild')
 add('Capital cities','Orgrimmar, Thunder Bluff, Undercity, Stormwind, Ironforge, Darnassus')
 add('Kalimdor','Durotar, Mulgore, Orgrimmar, Ashenvale, Stonetalon, Desolace, Feralas, Tanaris, Winterspring')
 add('Eastern Kingdoms','Dun Morogh, Tirisfal Glades, Elwynn, Westfall, Hillsbrad, Stranglethorn, Ironforge, Booty Bay')
 add('Upper level dungeons','Blackrock Depths, Blackrock Spire, Scholomance, Stratholme, Dire Maul, Maraudon, Sunken Temple')
 add('Raids',"Onyxia, Molten Core, Ragnaros, Blackwing Lair, Nefarian, Zul'Gurub, Ahn'Qiraj, Naxxramas")
 add('Battlegrounds','Warsong Gulch, Alterac Valley, Arathi Basin, Frostwolf, Stormpike, Drek\'Thar, Vanndar')
 add('Herbs',"Sungrass, Kingsblood, Gromsblood, Khadgar's Whisker, Dreamfoil, Plaguebloom, Black Lotus, Icecap")
 add('Alchemy','Elixir of the Mongoose, Free Action Potion, Stonescale Oil, Imbued Vial, Arcanite, Transmute')
 add('Quest and travel','Wailing Caverns, Deadmines, Ironforge, Thunder Bluff, Orgrimmar, hearthstone, quest, mana')
 add('Auction supplies','Sungrass, Kingsblood, Goldthorn, Leaded Vial, Crystal Vial, Imbued Vial, Blackmouth Oil')
 add('Potions and elixirs','Free Action Potion, Elixir of Ogre Strength, Major Mana Potion, Elixir of Fortitude')
 add('Mining and bars','Thorium Ore, Mithril Ore, Arcanite Bar, Truesilver Bar, Arcane Crystal, Dark Iron Ore')
 add('Paladin auras','Retribution Aura, Devotion Aura, Concentration Aura, Sanctity Aura, Righteous Fury')
 add('Paladin blessings','Blessing of Kings, Blessing of Might, Blessing of Wisdom, Blessing of Salvation')
 add('Blackrock','Blackrock Depths, Upper Blackrock Spire, Lower Blackrock Spire, Molten Core, Blackwing Lair')
 return packs
end
