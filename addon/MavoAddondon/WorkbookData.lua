-- Compact reference rows transcribed from Legacy_Points_Roster_Plan.xlsx.
-- Character-specific starting totals in that workbook may be stale; confirm in game.
WarRoomWorkbookData = {
  legacyMilestones = {
    { title = "Crafting 225 → 300", detail = "+2 points · continue the main's Blacksmithing" },
    { title = "Eight other classes to 25", detail = "+8 · distinct classes only" },
    { title = "Five remaining crafts to 150", detail = "+5 · Alchemy, Enchanting, Engineering, Leatherworking, Tailoring" },
    { title = "Nine classes to 45", detail = "+9 · count each class once" },
    { title = "Six crafts to 225", detail = "+5 · one point per crafting profession" },
    { title = "Nine classes to 60", detail = "+9 · completes class milestones" },
    { title = "Six crafts to 300", detail = "+5 · completes craft milestones" },
  },
  legacyPerks = {
    { title = "Current main · 3 points", detail = "Working Overtime 3/5 while raising Blacksmithing; verify the current in-game tooltip" },
    { title = "Leveling alt · 3 points", detail = "Well Rested 3/5 for rotating rested alts, or Thrill of Adventure 3/5 for active play" },
    { title = "Crafting · 5 points", detail = "Working Overtime 5/5 · +4% skill-up chance per rank (workbook tooltip)" },
    { title = "Leveling build · 10 points", detail = "Well Rested 5/5 → Talented 5/5; 16-point spend cap per character" },
    { title = "Gathering · 5 points", detail = "Bountiful Harvest 5/5 · scarce materials, not ordinary node yield" },
  },
  legacyBaseline = "User-reported: 3 Legacy points available. Main is a Fury Warrior with Blacksmithing 219; next profession threshold is 225. Verify challenge flags and each character's perk build in game.",
  level35Caveat = "Level 35 workbook snapshot conflicts with data/wowf.xlsx (Level 27, 2026-12-02); treat these skills as a separate plan, not live character state.",
  level35Roadmap = {
    { title = "Blacksmithing 219→225", detail = "User-reported current skill 219. Continue the cheapest recipe that gives skill-ups; compare current in-game recipe colors and guild/Auction House material prices." },
    { title = "Mining 222→230", detail = "Mithril to 245; Small Thorium 245–275; Rich/Small Thorium 275–300. Higher zones unsafe at level 35." },
    { title = "Cooking 237→265→300", detail = "Known fish recipe; Spotted Yellowtail or Filet of Redgill. Recheck at 265/285; skill-ups vary." },
    { title = "Fishing 236→300", detail = "Nat Pagle's island, Dustwallow Marsh (~58.6, 60.0); Feralas Redgill for Cooking synergy." },
    { title = "First Aid 225→240", detail = "Mageweave Bandage; Heavy Mageweave 240–260 → Runecloth 260–290 → Heavy Runecloth 290–300." },
  },
  level35GoldFarms = {
    { title = "1 · STV · Elder Stranglethorn Tiger 34–35", detail = "~33,18 · Tiger Meat, whisker, claw; ~6g/h estimate, market/kill-speed dependent." },
    { title = "2 · STV · Bloodscalp Warrior/Axe Thrower 33–34", detail = "~30,17 · coin, Silk Cloth, greens; fallback if tiger material prices are weak." },
    { title = "3 · Badlands · Crag Coyote 35–36", detail = "~50,40 · vendor/skin loot + Mithril/Iron/Gold mining loop." },
    { title = "4 · Dustwallow · Bloodfen Raptor 35–36", detail = "North/central marsh · vendor loot and skin drops; test local AH value." },
    { title = "5 · Dustwallow · Darkmist Spider 35–36", detail = "~33–36, 20–26 · vendor loot and marketable drops." },
    { title = "6 · Desolace · Scorpashi Lasher 34–35", detail = "~72,60 · scorpid drops + Mystery Meat; ~4–5g/h estimate, market-dependent." },
  },
}
