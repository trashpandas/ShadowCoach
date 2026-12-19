-- ShadowCoach: the rotation brain.
-- PURE LOGIC: takes a snapshot table "s" and returns which spell YOU should press
-- next. It has no game API calls, cannot cast, target, or press anything.
--
-- Priority (Method.gg WoW Forever Shadow Priest guide):
--   Single target: Mind Blast (pre-cast) > SW:Pain (<3s left) > Devouring Plague
--                  > Mind Blast > Shadow Word: Death > Mind Flay
--   Cleave:        same, but SW:Pain goes on every target, and Devouring Plague
--                  goes on the SOONEST-DYING target (Devouring Contagion).
--   Skip DoTs on mobs that will die before the DoT pays off.
local ADDON, ns = ...
local R = {}
ns.Rotation = R

local GCD = 1.5
local EPS = 0.05

-- Whole-number string for messages.
local function fmt1(x) return string.format("%.0f", x) end

-- Seconds left until an expiry, never below zero (nil counts as zero).
local function remaining(exp, tp)
  if not exp then return 0 end
  local r = exp - tp
  if r < 0 then return 0 end
  return r
end

-- Will the mob live long enough for a DoT to be worth casting?
local function worth(u, tp, now, minTTD)
  if u.ttd == nil then return true end         -- unknown / not dropping: assume long fight
  return (u.ttd - (tp - now)) >= minTTD
end

-- Is Shadow Word: Pain gone from this enemy? We only know our own timer, which can be a little
-- off, so wait a short grace period past the believed end before saying so.
local function painGone(u, tp, o)
  if not u.swpExp then return true end
  return tp >= u.swpExp + (o.swpGrace or 1.5)
end

-- Name used in messages for a unit.
local function unitLabel(u)
  return u.name or "target"
end

-- Choose the single best spell to press at time `tp` from a state snapshot. Pure logic: no game calls,
-- so it can be unit-tested. See docs/ROTATION_DESIGN.md for the priority list.
function R.Recommend(s, tp)
  local o, K = s.opts, s.known
  local now = s.now
  local function ready(k)
    return K[k] and ((s.cdEnd[k] or 0) <= tp + EPS)
  end

  -- (Shadowform is not part of the rotation: the window shows a separate indicator.)

  -- Survival first (group content): drop threat, then shield yourself.
  if o.fadeHelp and s.inGroup and s.inCombat and s.threat and s.threat >= 3 and ready("FADE")
      and (s.groupFight or 0) >= (o.fadeMinNear or 1) then
    return { key = "FADE", title = "Fade", why = "You have aggro: Fade to drop threat" }
  end
  if o.emergencyShield and s.inCombat and s.hp and s.hp < 0.35 and ready("PWS") and not s.weakenedSoul then
    return { key = "PWS", why = "Low health: Power Word: Shield (works in Shadowform)" }
  end

  local t = s.target
  if not (s.targetValid and t) then
    -- nothing to attack: buff reminders, then pull readiness
    if not s.inCombat and o.buffReminders and s.buffMissing and s.buffMissing[1] then
      local b = s.buffMissing[1]
      return { key = b.key, why = b.text }
    end
    if not s.inCombat and s.mana and o.drinkBelow and s.mana < o.drinkBelow then
      return { key = nil, title = "Drink up",
               why = "Mana is " .. string.format("%.0f%%", s.mana * 100) .. ": drink before the next pull" }
    end
    return nil
  end

  -- Low mana: stop spending it.
  if s.mana and s.mana < o.lowMana then
    return { key = K.SHOOT and "SHOOT" or nil, why = (s.manaEst and "Low mana (estimated): " or "Low mana: ") .. "wand, drink, or wait for Spirit Tap" }
  end

  -- Interrupt an enemy cast with Silence (dungeons and raids)
  if o.interrupts and s.enemyCast and s.enemyCast.interruptible and ready("SILENCE") then
    return { key = "SILENCE", why = "Interrupt " .. tostring(s.enemyCast.name) .. " with Silence" }
  end

  -- Opener: pre-cast Mind Blast (guide). Disable if threat is a problem.
  if not s.inCombat and o.precastMB and ready("MB") then
    return { key = "MB", why = "Pre-cast Mind Blast before the pull" }
  end

  local cleave = (s.mode == "cleave")

  -- 1. Shadow Word: Pain on the main target: ONLY when it is not on the target (never refresh early)
  if K.SWP and painGone(t, tp, o) and worth(t, tp, now, o.swpMinTTD) then
    local why = t.swpMiss and "Shadow Word: Pain missed or was resisted: recast it"
      or t.swpExp and "Shadow Word: Pain has run out on the target" or "Shadow Word: Pain is not on the target"
    return { key = "SWP", why = why }
  end

  -- 1b. cleave: Shadow Word: Pain on other enemies
  if cleave and K.SWP and s.others then
    local active = 0
    if remaining(t.swpExp, tp) > 0 then active = 1 end
    for _, u in ipairs(s.others) do
      if remaining(u.swpExp, tp) > 0 then active = active + 1 end
    end
    if active < o.cleaveMaxDots then
      for _, u in ipairs(s.others) do
        if painGone(u, tp, o) and worth(u, tp, now, o.swpMinTTD) then
          return { key = "SWP", unit = u,
                   why = "Put Shadow Word: Pain on " .. unitLabel(u) .. " (switch target)" }
        end
      end
    end
  end

  -- 2. Devouring Plague (cleave: on the soonest-dying enemy)
  if K.DP and ready("DP") then
    local pick
    local minTTD = cleave and o.dpCleaveMinTTD or o.dpMinTTD
    if cleave then
      local list = { t }
      for _, u in ipairs(s.others or {}) do list[#list + 1] = u end
      for _, u in ipairs(list) do
        if remaining(u.dpExp, tp) < o.dpRefresh and worth(u, tp, now, minTTD) then
          if not pick or (u.ttd or 1e9) < (pick.ttd or 1e9) then pick = u end
        end
      end
    elseif remaining(t.dpExp, tp) < o.dpRefresh and worth(t, tp, now, minTTD) then
      pick = t
    end
    if pick then
      if pick ~= t then
        return { key = "DP", unit = pick,
                 why = "Devouring Plague on " .. unitLabel(pick) .. " (dies soonest, switch target)" }
      end
      return { key = "DP", why = (cleave and "Devouring Plague on your target (soonest dying)")
               or "Devouring Plague is not on the target" }
    end
  end

  -- 3. Mind Blast on cooldown
  if ready("MB") then
    return { key = "MB", why = "Mind Blast is off cooldown" }
  end

  -- 4. Shadow Word: Death, ONLY when it will kill (if the target survives it hurts you).
  --    Tier 1: real health numbers + the tooltip damage, with a safety margin.
  --    Tier 2: only a health percentage is readable: use the execute threshold.
  --    Tier 3: health is hidden from addons: this file cannot tell; the window's
  --            Zone.lua takes over the main icon with a secret-safe bar instead.
  if o.useDeath and ready("SWD") and (s.hp == nil or s.hp >= o.deathMinHP) then
    local kills = false
    local keep = 1 - (o.deathSafety or 0.10)
    if t.hpAbs and s.swdDmg then
      kills = t.hpAbs <= s.swdDmg * keep
    elseif t.hpFrac then
      kills = t.hpFrac <= (o.deathExecuteHP or 0.20)
    end
    if kills then
      return { key = "SWD", why = "Shadow Word: Death will finish the target" }
    end
  end

  -- Vampiric Embrace: when healing matters, after dots and direct damage are used
  if o.useVE and s.inGroup and ready("VE") and (not s.veExp or s.veExp <= tp)
     and (not K.SWP or remaining(t.swpExp, tp) > 0) then
    return { key = "VE", why = "Vampiric Embrace heals your group while you deal damage" }
  end

  -- 5. Filler
  if K.MF then
    return { key = "MF", why = "Filler: Mind Flay" }
  elseif K.SMITE then
    return { key = "SMITE", why = "Filler: Smite (learn Mind Flay at the talent trainer)" }
  elseif K.SHOOT then
    return { key = "SHOOT", why = "Filler: wand" }
  end
  return nil
end

---------------------------------------------------------------------------
-- Look-ahead: simulate pressing the recommendation to predict the NEXT spell.
---------------------------------------------------------------------------
local function cloneUnit(u)
  local c = {}
  for k, v in pairs(u) do c[k] = v end
  return c
end

-- Deep-enough copy of a snapshot so the look-ahead can change cooldowns and DoTs without touching the
-- real state.
local function cloneState(s)
  local c = {}
  for k, v in pairs(s) do c[k] = v end
  c.cdEnd = {}
  for k, v in pairs(s.cdEnd) do c.cdEnd[k] = v end
  c.target = s.target and cloneUnit(s.target) or nil
  c.others = {}
  for i, u in ipairs(s.others or {}) do c.others[i] = cloneUnit(u) end
  return c
end

-- Pretend the recommended spell was cast at time `tp` (set cooldowns and DoT expiries) and return how
-- long it takes (global cooldown, cast time or channel).
local function apply(s, rec, tp)
  local k = rec.key
  if not k then return GCD end
  local sp = ns.Spells[k]
  local u = rec.unit
  if u then
    -- rec.unit refers to the ORIGINAL table; find the clone by guid
    for _, c in ipairs(s.others) do
      if c.guid == u.guid then u = c break end
    end
    if s.target and s.target.guid == u.guid then u = s.target end
  else
    u = s.target
  end
  local cdLen = (s.cd and s.cd[k]) or sp.cd or 0
  if k == "SWP" then
    u.swpExp = tp + ((s.dur and s.dur.SWP) or sp.dur)
  elseif k == "DP" then
    u.dpExp = tp + ((s.dur and s.dur.DP) or sp.dur)
    s.cdEnd.DP = tp + cdLen
  elseif k == "MB" or k == "SWD" or k == "SILENCE" or k == "FADE" then
    s.cdEnd[k] = tp + cdLen
  elseif k == "PWS" then
    s.cdEnd.PWS = tp + cdLen
    s.weakenedSoul = true
  elseif k == "VE" then
    s.cdEnd.VE = tp + cdLen
    s.veExp = tp + (sp.dur or 30)
  end
  local step = GCD
  local cast = (s.castTime and s.castTime[k]) or sp.cast or 0
  if cast > step then step = cast end
  if sp.channel and sp.channel > step then step = sp.channel end
  return step
end

-- Returns an array of up to n recommendations: current, then predicted next ones.
function R.Queue(s, tp, n)
  local out = {}
  if not s.target then
    out[1] = R.Recommend(s, tp)
    return out
  end
  local sim = cloneState(s)
  local t = tp
  for i = 1, n do
    local rec = R.Recommend(sim, t)
    if not rec or not rec.key then
      if i == 1 then out[1] = rec end
      break
    end
    if i == 1 then
      -- keep the original unit reference for display
      out[1] = rec
    else
      out[i] = rec
    end
    t = t + apply(sim, rec, t)
    sim.inCombat = true -- after the first press you are in combat
  end
  return out
end

R.fmt1 = fmt1
