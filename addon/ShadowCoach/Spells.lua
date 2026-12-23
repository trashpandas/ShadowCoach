-- ShadowCoach: spell definitions and default settings.
-- Spells are matched by NAME, so any rank works. "ids" are used only to ask the
-- client whether you know the spell. durations/cooldowns here are fallback
-- defaults; the addon learns the real values from the game while you play.
local ADDON, ns = ...

ns.Spells = {
  SWP   = { name = "Shadow Word: Pain",   short = "SW:P", dot = true, dur = 18, tick = 3,
            ids = { 589, 594, 970, 992, 2767, 10892, 10893, 10894 } },
  DP    = { name = "Devouring Plague",    short = "DP",   dot = true, dur = 24, tick = 3, cd = 180,
            ids = { 2944, 19276, 19277, 19278, 19279, 19280 } },
  MB    = { name = "Mind Blast",          short = "MB",   cd = 8, cast = 1.5,
            ids = { 8092, 8102, 8103, 8104, 8105, 8106, 10945, 10946, 10947 } },
  SWD   = { name = "Shadow Word: Death",  short = "SW:D", cd = 15, ids = {} },
  MF    = { name = "Mind Flay",           short = "MF",   channel = 3, talent = true,
            ids = { 15407, 17311, 17312, 17313, 17314, 18807 } },
  VE    = { name = "Vampiric Embrace",    short = "VE",   cd = 60, dur = 30, talent = true,
            ids = { 15286 } },
  SF    = { name = "Shadowform",          short = "SF",   talent = true, ids = { 15473 } },
  SILENCE = { name = "Silence",           short = "Silence", cd = 45, talent = true, ids = { 15487 } },
  FADE  = { name = "Fade",                short = "Fade", cd = 30,
            ids = { 586, 9578, 9579, 9592, 10941, 10942 } },
  PWS   = { name = "Power Word: Shield",  short = "Shield", cd = 4,
            ids = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 } },
  SMITE = { name = "Smite",               short = "Smite", cast = 2.0,
            ids = { 585, 591, 598, 984, 1004, 6060, 10933, 10934 } },
  SHOOT = { name = "Shoot",               short = "Wand", ids = { 5019 } },
  FORT  = { name = "Power Word: Fortitude", short = "Fortitude", ids = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564, 25392 },
            auras = { "Power Word: Fortitude", "Prayer of Fortitude" },
            needles = { "fortitude" }, auraIds = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564, 25392 }, buffDur = 1800 },
  SPIRIT = { name = "Divine Spirit",      short = "Divine Spirit", ids = { 14752, 14818, 14819, 27841 },
            auras = { "Divine Spirit", "Prayer of Spirit" },
            needles = { "divine spirit", "prayer of spirit" }, auraIds = { 14752, 14818, 14819, 27841, 27681, 32999 }, buffDur = 1800 },
  INNER = { name = "Inner Fire",          short = "Inner Fire", ids = { 588, 602, 1006, 7128, 10951, 10952 },
            auras = { "Inner Fire" }, needles = { "inner fire" }, auraIds = { 588, 602, 1006, 7128, 10951, 10952 }, buffDur = 600 },
  FEARWARD = { name = "Fear Ward",        short = "Fear Ward", ids = { 6346 }, auras = { "Fear Ward" }, needles = { "fear ward" }, auraIds = { 6346 }, buffDur = 180 },
}

-- Order used when scanning/printing.
ns.SpellOrder = { "SWP", "DP", "MB", "SWD", "MF", "VE", "SF", "SILENCE", "FADE", "PWS",
                  "SMITE", "SHOOT", "FORT", "SPIRIT", "INNER", "FEARWARD" }

-- Spells whose cooldown the addon reads (and falls back to its own timer for).
ns.CooldownKeys = { "SWP", "MB", "SWD", "DP", "VE", "SILENCE", "FADE", "PWS" }
ns.CooldownSet = {}
for _, k in ipairs(ns.CooldownKeys) do ns.CooldownSet[k] = true end

-- Reverse lookup: spell name -> key
ns.NameToKey = {}
for key, def in pairs(ns.Spells) do
  ns.NameToKey[def.name] = key
end

ns.Defaults = {
  setupDone = false,      -- the setup wizard runs on first use
  enabled = true,
  mode = "auto",          -- "auto", "single" or "cleave"
  content = "auto",       -- "auto" (follows instance type), "leveling", "dungeon", "raid"
  barAddon = "auto",      -- "auto", "elvui", "bartender4", "dominos", "blizzard", "other"
  user = {},              -- settings you changed yourself (profiles never override these)
  glow = true,            -- glow the recommended spell on your action bars
  glowThickness = 5,      -- action bar glow border thickness in pixels
  glowNext = true,        -- softer outline on the spell after that
  killZone = true,        -- Shadow Word: Death kill-zone marker, icon and button glow
  rangeFade = true,       -- fade the main icon when the recommended spell is out of range of your target
  combatLog = true,       -- TEST BUILD 1.4.1: read the combat log to notice missed/resisted/removed Pain and Plague
  logging = true,         -- record fights to the ShadowCoachLog saved variable (see /spc log)
  diagCopy = true,        -- /spc diag also opens a copy box (press Ctrl+C)
  tendrilFx = true,       -- rare writhe animation of the window's tendrils
  icon = true,            -- floating helper window
  showKey = true,         -- show the keybind of the recommended spell
  locked = false,
  scale = 1.0,
  buffReminders = true,   -- Fortitude / Divine Spirit reminders out of combat
  fearWard = false,       -- remind you to Fear Ward the tank
  innerFire = false,
  clipMindFlay = false,   -- always allow clipping Mind Flay (advanced)
  -- the settings below are set by the content profile unless you change them yourself
  precastMB = true,       -- guide: pre-cast Mind Blast (turn off if threat is an issue)
  swpGrace = 1.5,         -- seconds to wait past the believed end of Pain before suggesting it again
  swpRefresh = 0,         -- (unused since 1.3.3: Pain is only suggested once it has fallen off)
  swpMinTTD = 7,          -- skip SW:P if the mob dies sooner than this (seconds)
  dpRefresh = 1.5,
  dpMinTTD = 9,           -- single target: skip Devouring Plague if mob dies sooner
  dpCleaveMinTTD = 5,     -- cleave: DP is wanted on a soon-dying mob (Devouring Contagion)
  useDeath = true,
  deathMinHP = 0.40,      -- your own health must be above this to use Shadow Word: Death
  deathSafety = 0.10,     -- Shadow Word: Death must out-damage the target's health by this margin
  deathExecuteHP = 0.20,  -- when its damage is unknown: only use it on a target below this health
  useVE = false,          -- Vampiric Embrace when in a group and dots are up
  lowMana = 0.10,         -- below this, suggest wand / drinking
  drinkBelow = 0.40,      -- out of combat below this mana: remind you to drink
  cleaveMaxDots = 5,
  cleaveMinEnemies = 1,   -- auto mode: switch to cleave with this many OTHER enemies
  smartClip = false,      -- clip Mind Flay after 2 of 3 ticks if something better is ready
  interrupts = false,     -- suggest Silence on interruptible enemy casts
  fadeHelp = false,       -- suggest Fade when you pull aggro in a group
  fadeMinNear = 1,        -- Fade only when at least this many nearby group members are also fighting (0 = any group)
  emergencyShield = true, -- suggest Power Word: Shield when your health is low
  point = { "CENTER", "UIParent", "CENTER", 0, -160 },
}
