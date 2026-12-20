-- Route data transcribed from docs/profession-leveling-1-150.md.
-- Format: skill start, skill end, craft count, craft name, approximate flag, reagents, color.
local P = {}
P.routes = {
  alchemy = {
    {1,9,9,'Minor Arcane Elixir',false,{{'Peacebloom',9}, {'Empty Vial',9}},''},
    {10,24,15,'Elixir of Minor Defense',false,{{'Silverleaf',15}, {'Peacebloom',15}, {'Empty Vial',15}},''},
    {25,29,5,'Minor Mageblood Elixir',false,{{'Mageroyal',10}, {'Empty Vial',5}},''},
    {30,54,25,'Elixir of Minor Defense',false,{{'Silverleaf',25}, {'Peacebloom',25}, {'Empty Vial',25}},''},
    {55,79,25,'Elixir of Minor Agility',false,{{'Swiftthistle',25}, {'Silverleaf',25}, {'Empty Vial',25}},''},
    {80,89,10,'Swiftness Potion',false,{{'Swiftthistle',10}, {'Briarthorn',10}, {'Empty Vial',10}},''},
    {90,119,30,'Elixir of Giant Growth',false,{{'Deviate Fish',30}, {'Earthroot',30}, {'Empty Vial',30}},''},
    {120,129,10,'Holy Protection Potion',false,{{'Bruiseweed',10}, {'Swiftthistle',10}, {'Empty Vial',10}},''},
    {130,144,15,'Potion of Poison Cleansing',false,{{'Large Venom Sac',15}, {'Bruiseweed',15}, {'Leaded Vial',15}},''},
    {145,149,5,'Shadow Protection Potion',false,{{'Grave Moss',5}, {'Kingsblood',5}, {'Leaded Vial',5}},''},
  },
  enchanting = {
    {1,19,19,'Enchant Bracer – Inferior Stamina',false,{{'Mote of Magic',19}},''},
    {20,79,60,'Enchant Bracer – Minor Deflect',false,{{'Lesser Magic Essence',60}},''},
    {80,104,25,'Enchant Bracer – Minor Spirit',false,{{'Lesser Magic Essence',25}},''},
    {105,109,5,'Enchant Bracer – Minor Intellect',false,{{'Lesser Magic Essence',5}},''},
    {110,134,25,'Enchant Cloak – Minor Agility',false,{{'Lesser Astral Essence',25}},''},
    {135,144,10,'Enchant Bracer – Lesser Spirit',false,{{'Lesser Astral Essence',10}},''},
    {145,149,5,'Enchant Bracer – Lesser Strength',false,{{'Soul Dust',5}},''},
  },
  tailoring = {
    {1,24,24,'Bolt of Linen Cloth',false,{{'Linen Cloth',48}},''},
    {25,34,10,'Linen Cloak',false,{{'Bolt of Linen Cloth',10}, {'Coarse Thread',10}},''},
    {35,39,5,'Simple Linen Pants',false,{{'Bolt of Linen Cloth',5}, {'Coarse Thread',5}},''},
    {40,59,20,'Red Linen Vest',false,{{'Bolt of Linen Cloth',60}, {'Coarse Thread',20}, {'Red Dye',20}},''},
    {60,69,10,'Red Linen Bag',false,{{'Bolt of Linen Cloth',40}, {'Fine Thread',10}, {'Red Dye',10}},''},
    {70,74,5,'Woolen Reagent Bag',false,{{'Bolt of Woolen Cloth',15}, {'Fine Thread',5}, {'Cerulean Dye',5}},''},
    {75,99,25,'Green Woolen Bag',false,{{'Bolt of Woolen Cloth',125}, {'Green Dye',25}, {'Fine Thread',25}},''},
    {100,104,5,'Heavy Woolen Cloak',false,{{'Bolt of Woolen Cloth',15}, {'Fine Thread',10}, {'Small Lustrous Pearl',10}},''},
    {105,109,5,'Red Woolen Bag',false,{{'Bolt of Woolen Cloth',25}, {'Red Dye',5}, {'Fine Thread',5}},''},
    {110,119,10,'Bright Yellow Shirt',false,{{'Bolt of Silk Cloth',10}, {'Yellow Dye',10}, {'Fine Thread',10}},''},
    {120,129,10,'Dark Silk Shirt',false,{{'Bolt of Silk Cloth',20}, {'Gray Dye',20}, {'Fine Thread',10}},''},
    {130,134,5,'Spider Silk Slippers',false,{{'Bolt of Silk Cloth',15}, {"Spider's Silk",5}, {'Fine Thread',10}},''},
    {135,149,15,'Shadow Hood',false,{{'Bolt of Silk Cloth',60}, {'Silken Thread',15}, {'Shadow Oil',15}},''},
  },
  leatherworking = {
    {1,29,29,'Light Armor Kit',false,{{'Light Leather',29}},''},
    {30,39,10,'Handstitched Leather Boots',false,{{'Light Leather',20}, {'Coarse Thread',10}},''},
    {40,49,10,'Kodo Hide Bag',false,{{'Thin Kodo Leather',30}, {'Light Leather',40}, {'Coarse Thread',10}},''},
    {50,54,5,'Cloudy Gustwoven Bracers',false,{{'Light Leather',20}, {'Coarse Thread',15}},''},
    {55,74,20,'Fine Leather Gloves',false,{{'Cured Light Hide',20}, {'Light Leather',80}, {'Coarse Thread',40}},''},
    {75,94,20,"Hillman's Leather Vest",false,{{'Fine Leather Tunic',20}, {'Cured Light Hide',40}, {'Coarse Thread',40}},''},
    {95,139,45,'Dark Leather Gloves',false,{{'Fine Leather Gloves',45}, {'Cured Medium Hide',45}, {'Fine Thread',45}, {'Gray Dye',45}},''},
    {140,149,10,'Forceful Heavy Armor Kit',false,{{'Heavy Armor Kit',10}, {'Soul Dust',20}, {'Elixir of Giant Growth',20}},''},
  },
  blacksmithing = {
    {1,40,53,'Rough Sharpening Stone',false,{{'Rough Stone',53}},''},
    {40,85,177,'Rough Grinding Stone',false,{{'Rough Stone',354}},''},
    {85,100,15,'Rough Bronze Leggings',false,{{'Bronze Bar',90}},''},
    {100,111,19,'Heavy Sharpening Stone',false,{{'Heavy Stone',19}},''},
    {111,125,15,'Rough Bronze Leggings',false,{{'Bronze Bar',90}},''},
    {125,129,7,'Iron Buckle',false,{{'Iron Bar',7}},''},
    {129,139,19,'Rough Bronze Leggings',false,{{'Bronze Bar',114}},''},
    {139,140,1,'Green Iron Gauntlets',false,{{'Iron Bar',4},{'Small Lustrous Pearl',2},{'Coarse Grinding Stone',2},{'Green Dye',1}},''},
    {140,142,3,'Anvil',false,{{'Bronze Bar',15},{'Coarse Grinding Stone',6},{'Medium Leather',6}},''},
    {142,150,9,'Green Iron Bracers',true,{{'Iron Bar',54},{'Green Dye',9}},''},
    {150,175,27,'Green Iron Bracers',true,{{'Iron Bar',162},{'Green Dye',27}},''},
    {175,185,30,'Solid Sharpening Stone',false,{{'Solid Stone',30}},''},
    {185,190,13,'Truesilver Skeleton Key',false,{{'Truesilver Bar',13},{'Solid Grinding Stone',13}},''},
    {190,207,19,'Heavy Mithril Gauntlet',false,{{'Mithril Bar',114},{'Mageweave Cloth',76}},''},
    {207,210,3,'Mithril Plate Bracers',false,{{'Mithril Bar',24},{'Citrine',6}},''},
    {210,225,15,'Mithril Spurs',false,{{'Mithril Bar',60},{'Solid Grinding Stone',45}},''},
    {225,235,17,'Dense Sharpening Stone',false,{{'Dense Stone',17}},''},
    {240,255,23,'Thorium Bracers',true,{{'Thorium Bar',276},{'Blue Power Crystal',92}},'',235},
    {255,265,10,'Thorium Boots',true,{{'Thorium Bar',200},{'Rugged Leather',80},{'Green Power Crystal',40}},''},
    {265,280,15,'Radiant Boots',true,{},''},
    {280,300,20,'Radiant Leggings',true,{},''},

  },
  engineering = {
    {1,19,19,'Rough Blasting Powder',false,{},''},
    {20,29,10,'Rough Dynamite',false,{},''},
    {30,44,15,'Rough Dynamite',true,{},'yellow'},
    {45,51,7,'Handful of Copper Bolts',true,{},'yellow'},
    {52,54,3,'Handful of Copper Bolts',true,{},'green'},
    {55,59,5,'SAF-T Copper Bomb',true,{},'yellow'},
    {60,74,15,'Rough Copper Bomb',true,{},'yellow'},
    {75,99,25,'Mechanical Squirrel',false,{},''},
    {100,114,15,'EZ-Thro Dynamite',false,{},''},
    {115,129,15,'Small Seaforium Charge',false,{},''},
    {130,144,15,'Shadow Goggles',false,{},''},
    {145,149,5,'Minor Recombobulator',false,{},''},
  },
}
-- Retired from the personal route at skill 240. The 11 crafts already made are
-- preserved as history and never appear in Remaining, so no further Spurs are advised.
P.historyEntries = {
 blacksmithing = {{low=235, high=240, crafts=11, craft="Mithril Spurs", status="Completed · retired at skill 240"}},
}
P.gathering = {
 herbalism = { {1,50,"Peacebloom, Silverleaf; Earthroot from 15","Any starting zone"}, {50,100,"Mageroyal (50), Briarthorn (70), Stranglekelp (85)","Loch Modan, Westfall, Darkshore or Redridge"}, {100,125,"Bruiseweed (100), Wild Steelbloom (115), Grave Moss (120)","Duskwood, Wetlands or Hillsbrad"}, {125,150,"Kingsblood (125), eligible Bruiseweed/Wild Steelbloom","Wetlands, Hillsbrad Foothills, Ashenvale or Stranglethorn Vale"} },
 mining = { {1,65,"Copper; smelt only while orange","Starting zone, then Loch Modan/Redridge"}, {65,125,"Tin and Silver; Copper where orange; Bronze smelting","Loch Modan, Redridge, Ashenvale or Wetlands"}, {125,150,"Iron Deposit; smelt only while orange, then mine orange Iron nodes","Arathi Highlands, Desolace, Stranglethorn Vale or Thousand Needles"} },
 skinning = { {1,75,"Skin starter-zone beasts","Starter zones"}, {75,130,"Skin beasts appropriate to current skill","Loch Modan and questing zones"}, {130,150,"Use suitable beasts; level-30 animals require 150 skill","Wetlands, Duskwood or Hillsbrad"} },
}
P.learnables = {
 alchemy = { ["Minor Mageblood Elixir"]="Recipe: Minor Mageblood Elixir", ["Elixir of Giant Growth"]="Recipe: Elixir of Giant Growth", ["Holy Protection Potion"]="Recipe: Holy Protection Potion", ["Potion of Poison Cleansing"]="Recipe: Potion of Poison Cleansing", ["Shadow Protection Potion"]="Recipe: Shadow Protection Potion" },
 enchanting = { ["Enchant Bracer – Minor Spirit"]="Formula: Enchant Bracer - Minor Spirit", ["Enchant Bracer – Minor Intellect"]="Formula: Enchant Bracer - Minor Intellect", ["Enchant Cloak – Minor Agility"]="Formula: Enchant Cloak - Minor Agility", ["Enchant Bracer – Lesser Spirit"]="Formula: Enchant Bracer - Lesser Spirit", ["Enchant Bracer – Lesser Strength"]="Formula: Enchant Bracer - Lesser Strength" },
 tailoring = { ["Red Linen Vest"]="Pattern: Red Linen Vest", ["Red Linen Bag"]="Pattern: Red Linen Bag", ["Woolen Reagent Bag"]="Pattern: Woolen Reagent Bag", ["Green Woolen Bag"]="Pattern: Green Woolen Bag", ["Heavy Woolen Cloak"]="Pattern: Heavy Woolen Cloak", ["Red Woolen Bag"]="Pattern: Red Woolen Bag", ["Bright Yellow Shirt"]="Pattern: Bright Yellow Shirt", ["Dark Silk Shirt"]="Pattern: Dark Silk Shirt", ["Spider Silk Slippers"]="Pattern: Spider Silk Slippers", ["Shadow Hood"]="Pattern: Shadow Hood" },
 leatherworking = { ["Kodo Hide Bag"]="Pattern: Kodo Hide Bag", ["Cloudy Gustwoven Bracers"]="Pattern: Cloudy Gustwoven Bracers", ["Fine Leather Gloves"]="Pattern: Fine Leather Gloves", ["Hillman's Leather Vest"]="Pattern: Hillman's Leather Vest", ["Dark Leather Gloves"]="Pattern: Dark Leather Gloves", ["Forceful Heavy Armor Kit"]="Pattern: Forceful Heavy Armor Kit" },
 engineering = { ["SAF-T Copper Bomb"]="Schematic: SAF-T Copper Bomb", ["Mechanical Squirrel"]="Schematic: Mechanical Squirrel", ["EZ-Thro Dynamite"]="Schematic: EZ-Thro Dynamite", ["Small Seaforium Charge"]="Schematic: Small Seaforium Charge", ["Shadow Goggles"]="Schematic: Shadow Goggles", ["Minor Recombobulator"]="Schematic: Minor Recombobulator" },
 blacksmithing = {
  ["Green Iron Gauntlets"]="Plans: Green Iron Gauntlets",
  ["Mithril Spurs"]="Plans: Mithril Spurs",
  ["Runed Mithril Hammer"]="Plans: Runed Mithril Hammer",
  ["Imperial Plate Bracers"]="Plans: Imperial Plate Bracers",
  ["Thorium Leggings"]="Plans: Thorium Leggings",
  ["Thorium Bracers"]="Plans: Thorium Bracers",
  ["Thorium Boots"]="Plans: Thorium Boots",
  ["Radiant Boots"]="Plans: Radiant Boots",
  ["Radiant Leggings"]="Plans: Radiant Leggings",
 },
}
-- User-confirmed ownership/history from the Blacksmithing screenshot. This fallback
-- applies only to Mavo Music and only when there is no live recipe record for the craft.
P.characterLearnedOverrides = {
 ["Mavo Music"] = {"Mithril Spurs", "Thorium Bracers", "Thorium Boots", "Radiant Boots", "Radiant Leggings"},
}
P.blacksmithingLearnables = {
 {craft="Thorium Bracers", item="Plans: Thorium Bracers", skill=235},
 {craft="Thorium Boots", item="Plans: Thorium Boots", skill=235},
 {craft="Radiant Boots", item="Plans: Radiant Boots", skill=260},
 {craft="Radiant Leggings", item="Plans: Radiant Leggings", skill=270},
}
P.weaponsmithQuestSource = "Ironus Coldsteel · level 40 · Ironforge"
P.weaponsmithQuest = {
 {craft="Moonsteel Broadsword", count=4}, {craft="Massive Iron Axe", count=4},
 {craft="Heavy Mithril Axe", count=2}, {craft="Big Black Mace", count=2},
}
P.guideSourceNotes = {
 ["Thorium Bracers"]="Plan listing/source was not recorded in the saved guide; check the AH or item tooltip.",
 ["Thorium Boots"]="Plan listing/source was not recorded in the saved guide; check the AH or item tooltip.",
 ["Radiant Boots"]="Plan listing/source was not recorded in the saved guide; check the AH or item tooltip.",
 ["Radiant Leggings"]="Plan listing/source was not recorded in the saved guide; check the AH or item tooltip.",
}
P.guideTotals = {
 engineering = {
  {"Rough Stone",19}, {"Rough Blasting Powder",46}, {"Linen Cloth",60}, {"Copper Bar",55},
  {"Handful of Copper Bolts",45}, {"SAF-T Tabs",10}, {"Malachite",50},
  {"Coarse Blasting Powder",75}, {"EZ-Thro Wrap",15}, {"Light Leather",15},
  {"Refreshing Spring Water",15}, {"Medium Leather",70}, {"Shadowgem",30},
  {"Bronze Tube",5}, {"Whirring Bronze Gizmo",10}, {"Moss Agate",5},
 },
}
P.guideTotalNote = "Engineering totals are minimum full-route quantities from the guide, not allocated to skill segments. Copper Modulator ×40 (or the additional 80 Handful of Copper Bolts to make them) is an either/or AH choice; avoid buying both."
P.training = { {skill=50, name="Journeyman", cap=150, requiredLevel=10} }
-- Copper amounts; these are guide-listed learning fees, not reagent AH prices.
P.learnCosts = {
 blacksmithing = {
  ["Rough Grinding Stone"]={price=100,sourceType="Trainer"},
  ["Rough Bronze Leggings"]={price=300,sourceType="Trainer"},
  ["Heavy Sharpening Stone"]={price=1000,sourceType="Trainer"},
  ["Iron Buckle"]={price=250,sourceType="Trainer"},
  ["Anvil"]={price=1500,sourceType="Vendor",sourceName="Happy Camper · Dun Morogh"},
  ["Green Iron Bracers"]={price=1000,sourceType="Trainer"},
  ["Solid Sharpening Stone"]={price=2500,sourceType="Trainer"},
  ["Truesilver Skeleton Key"]={price=2500,sourceType="Trainer"},
  ["Heavy Mithril Gauntlet"]={price=5000,sourceType="Trainer"},
  ["Mithril Plate Bracers"]={price=6000,sourceType="Vendor",sourceName="Harggan · The Hinterlands"},
  ["Dense Sharpening Stone"]={price=10000,sourceType="Trainer"},
  ["Ebon Shiv"]={price=10000,sourceType="Vendor",sourceName="Magnus Frostwake · Western Plaguelands"},
  ["Girdle of the Dawn"]={price=22000,sourceType="Vendor",sourceName="Quartermaster Miranda Breechlock · Eastern Plaguelands"},
 },
}
P.trainingCosts = { blacksmithing = { Apprentice=10, Journeyman=500, Expert=5000, Artisan=50000 } }
P.rankTargets = { blacksmithing = { {name="Journeyman",cap=150,skill=50}, {name="Expert",cap=225,skill=125}, {name="Artisan",cap=300,skill=200} } }
P.targets = { blacksmithing = 300 }
P.craftScaling = { blacksmithing = true }
P.learnNotes = { blacksmithing = { ["Imperial Plate Bracers"]="Quest source: Imperial Plate Bracer" } }
P.smeltBars = {
 {bar="Copper Bar",recipe="Smelt Copper"}, {bar="Tin Bar",recipe="Smelt Tin"},
 {bar="Bronze Bar",recipe="Smelt Bronze"}, {bar="Silver Bar",recipe="Smelt Silver"},
 {bar="Iron Bar",recipe="Smelt Iron"}, {bar="Gold Bar",recipe="Smelt Gold"},
 {bar="Steel Bar",recipe="Smelt Steel"}, {bar="Mithril Bar",recipe="Smelt Mithril"},
 {bar="Truesilver Bar",recipe="Smelt Truesilver"}, {bar="Thorium Bar",recipe="Smelt Thorium"},
}
P.blacksmithingNote = "The source route row 142–175 is prorated to an estimated 9 crafts through skill 150. Skill-up results can vary; watch live skill and stop at 150."
_G.WarRoomProfessionPlan = P
return P
