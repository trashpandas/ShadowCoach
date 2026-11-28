-- ShadowCoach: content profiles.
-- Each profile tunes the rotation for the kind of content you are doing.
-- "auto" picks one for you from the instance type. Anything you change yourself
-- (with /spc set or in setup) always wins over the profile.
local ADDON, ns = ...

ns.Profiles = {
  leveling = {
    label = "Leveling",
    blurb = "Short fights, one or two mobs. DoTs are skipped on mobs that die fast, you are reminded to drink, and the wand is suggested when mana runs out.",
    opts = {
      swpMinTTD = 7, dpMinTTD = 9, dpCleaveMinTTD = 5, cleaveMaxDots = 3,
      smartClip = false, useVE = false, lowMana = 0.10, drinkBelow = 0.40,
      interrupts = false, fadeHelp = false, emergencyShield = true, precastMB = true,
      cleaveMinEnemies = 1,
    },
  },
  dungeon = {
    label = "Dungeon",
    blurb = "Pack pulls. Switches to Cleave when several enemies are fighting, spreads Pain, puts Devouring Plague on the mob dying soonest, suggests Silence on casts, Fade when you pull aggro, and wants more mana before each pull.",
    opts = {
      swpMinTTD = 6, dpMinTTD = 8, dpCleaveMinTTD = 4, cleaveMaxDots = 5,
      smartClip = true, useVE = true, lowMana = 0.15, drinkBelow = 0.70,
      interrupts = true, fadeHelp = true, emergencyShield = true, precastMB = true,
      cleaveMinEnemies = 1,
    },
  },
  raid = {
    label = "Raid",
    blurb = "Long boss fights. Strict single-target priority, Pain and Plague held for the whole fight, Vampiric Embrace for healing, Silence and Fade prompts, add detection for cleave, and full mana before pulls.",
    opts = {
      swpMinTTD = 10, dpMinTTD = 12, dpCleaveMinTTD = 6, cleaveMaxDots = 3,
      smartClip = true, useVE = true, lowMana = 0.20, drinkBelow = 0.90,
      interrupts = true, fadeHelp = true, emergencyShield = true, precastMB = true,
      cleaveMinEnemies = 1,
    },
  },
}

ns.ProfileOrder = { "leveling", "dungeon", "raid" }

-- Which profile does a content choice resolve to right now?
function ns.ResolveProfile(choice)
  if choice == "auto" or choice == nil then
    local inInstance, itype
    if IsInInstance then inInstance, itype = IsInInstance() end
    if itype == "raid" then return "raid" end
    if itype == "party" then return "dungeon" end
    return "leveling"
  end
  if ns.Profiles[choice] then return choice end
  return "leveling"
end

-- Which profile is active right now?
function ns.EffectiveProfile()
  return ns.ResolveProfile(ns.db and ns.db.content or "auto")
end

-- Your saved settings, with the active profile applied on top of anything you
-- have not changed yourself.
function ns.BuildOpts()
  local db = ns.db
  local o = {}
  for k, v in pairs(db) do o[k] = v end
  local name = ns.EffectiveProfile()
  local p = ns.Profiles[name]
  if p then
    local user = db.user or {}
    for k, v in pairs(p.opts) do
      if not user[k] then o[k] = v end
    end
  end
  o._profile = name
  return o
end
