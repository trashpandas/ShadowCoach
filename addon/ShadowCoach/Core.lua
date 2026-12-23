-- ShadowCoach: core. Reads game state (read-only), asks the rotation for advice,
-- and hands the answer to the display layer.
-- Compliance notes (Blizzard UI Add-On Development Policy / ToS):
--   * It never calls CastSpellByName, UseAction, TargetUnit, RunMacro, SetBinding,
--     or any other action or protected function.
--   * You still choose and press every spell yourself. One keypress = one action.
--   * It is free, with fully visible source and no obfuscation.
--   * It does not use the combat log (restricted on modern clients).
local ADDON, ns = ...
local C = ns.C
local Spells = ns.Spells

ns.known = {}
ns.castTimes = {}
ns.ledger = {}        -- ledger[guid][key] = { exp=, t= }   fallback if auras are unreadable
ns.auraFirstSeen = {} -- firstSeen[guid..key] = when the aura appeared (used when its timer is hidden)
ns.auraSeenAt = {}    -- auraSeenAt[guid..key] = last time the game showed us that aura
ns.cdLedger = {}      -- cdLedger[key] = ready time          fallback if cooldowns are unreadable
ns.learnedCd = {}
ns.learnedDur = {}
ns.gcdLedger = 0
ns.veExp = 0
ns.errors = {}
ns.targetEpoch = 0     -- bumps whenever you change target (stands in for a hidden GUID)
ns.auraSeen = {}       -- key -> true once the client has shown us that aura at least once
ns.lastCastDbg = "(no casts seen yet)"

local UPDATE = 0.1
local frame = CreateFrame("Frame")
ns.frame = frame

-- Print a chat line prefixed with the addon name.
function ns.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff9d6bffShadowCoach|r: " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local function copyDefaults(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      copyDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

-- Restore all saved settings to defaults (used by /spc reset).
function ns.ResetDB()
  ShadowCoachDB = {}
  copyDefaults(ShadowCoachDB, ns.Defaults)
  ns.db = ShadowCoachDB
end

---------------------------------------------------------------------------
-- Which spells do we know?
---------------------------------------------------------------------------
-- Read how long our damage-over-time spells really last (talents can lengthen them) from
-- the spell tooltips. Used because enemy debuffs are hidden from addons.
ns.durTooltip = {}
-- Read the real Pain/Plague durations from the spell tooltips (talents can lengthen them). Enemy
-- debuffs are hidden from addons, so the addon relies on its own cast record plus these durations.
function ns.RefreshDurations()
  for _, key in ipairs({ "SWP", "DP" }) do
    local def = Spells[key]
    if def and ns.known[key] then
      local d = C.SpellDuration(def.name)
      if d and d >= def.dur and d <= def.dur + 15 then
        ns.durTooltip[key] = d
        if not ns.auraLearned or not ns.auraLearned[key] then ns.learnedDur[key] = d end
      end
    end
  end
end

-- Work out which spells the player knows (ns.known) and their cast times. Re-run when the spellbook
-- changes.
function ns.RefreshKnown()
  for key, def in pairs(Spells) do
    local ok, known = pcall(C.IsKnown, def)
    ns.known[key] = ok and known and true or false
    if ns.known[key] then
      local _, _, cast = C.SpellInfo(def.name)
      if cast and cast > 0 then ns.castTimes[key] = cast end
    end
  end
  pcall(ns.RefreshDurations)
  ns.Display.MarkDirty()
end

---------------------------------------------------------------------------
-- Unit snapshots
---------------------------------------------------------------------------
-- Ledger key for a unit: its GUID when the game shows it. WoW Forever hides GUIDs, so the stand-in is the
-- enemy NAMEPLATE the unit is drawn on (1.6.0): a nameplate slot keeps pointing at the same mob for as long as
-- it is on screen, so Pain/Plague records survive target switching inside a pack. A slot's "epoch" is bumped
-- whenever a different mob takes the slot (plate added/removed, or the name there changes). With no nameplate
-- to lean on (enemy plates turned off) it falls back to the old per-target counter.
ns.plateEpoch = ns.plateEpoch or {}
ns.plateName = ns.plateName or {}
local function plateKey(n)
  local tok = "nameplate" .. n
  local nm = C.Name(tok)
  if ns.plateName[n] ~= nm then
    ns.plateName[n] = nm
    ns.plateEpoch[n] = (ns.plateEpoch[n] or 0) + 1
  end
  return "P" .. n .. "." .. ns.plateEpoch[n]
end
function ns.PlateAdded(token)
  local n = tonumber(string.match(token or "", "^nameplate(%d+)$"))
  if n then ns.plateEpoch[n] = (ns.plateEpoch[n] or 0) + 1; ns.plateName[n] = C.Name(token) end
end
function ns.PlateRemoved(token)
  local n = tonumber(string.match(token or "", "^nameplate(%d+)$"))
  if n then
    ns.plateName[n] = nil
    ns.plateEpoch[n] = (ns.plateEpoch[n] or 0) + 1
  end
end
local function unitKey(token, guid)
  if guid then return guid end
  local n = tonumber(string.match(token, "^nameplate(%d+)$"))
  if n then return plateKey(n) end
  if token == "target" then
    if UnitExists("target") then
      for i = 1, 40 do
        local p = "nameplate" .. i
        if UnitExists(p) and UnitIsUnit(p, "target") then return plateKey(i) end
      end
    end
    return "T" .. ns.targetEpoch
  end
  return nil
end
ns.unitKey = unitKey

-- Believed expiry time (GetTime clock) of one of our DoTs on a unit. Order of trust: a readable aura,
-- then the cast ledger, then a first-seen estimate. A short flicker guard stops one bad read from
-- wiping a known timer.
local function dotExpiry(token, key, ukey, now)
  local def = Spells[key]
  local e, unk, dur, present = C.FindAura(token, def.name, false, true)
  if dur and dur > 0 then ns.learnedDur[key] = dur; ns.auraLearned = ns.auraLearned or {}; ns.auraLearned[key] = true end
  local seenKey = ukey and (tostring(ukey) .. key)
  local L = ukey and ns.ledger[ukey] and ns.ledger[ukey][key]
  if e then
    ns.auraSeen[key] = true
    if seenKey then ns.auraSeenAt[seenKey] = now; ns.auraFirstSeen[seenKey] = nil end
    return e
  end
  if present then
    -- The debuff IS on the target but the game hides its timer from addons.
    -- Estimate the expiry: our own cast record first, else "when we first saw it" + duration.
    -- (A debuff that is still present has not expired, so never report it as missing.)
    ns.auraSeen[key] = true
    if seenKey then ns.auraSeenAt[seenKey] = now end
    if L and L.exp > now then return L.exp end
    local total = ns.learnedDur[key] or def.dur
    local fs = seenKey and ns.auraFirstSeen[seenKey]
    if not fs or fs + total <= now then
      fs = now            -- first sighting, or it was re-applied without us seeing the cast
      if seenKey then ns.auraFirstSeen[seenKey] = fs end
    end
    return fs + total
  end
  if seenKey then ns.auraFirstSeen[seenKey] = nil end
  -- Not found. Trust our own record of the cast when the client has never shown us this
  -- aura, when it is hidden, when the cast was very recent, or when we saw the aura a
  -- moment ago (the aura list can blink empty for a frame or two).
  -- "Never seen" is judged PER MOB: the client may show the debuff on some mobs and hide it on others (1.5.1
  -- fix: one readable sighting on any earlier mob made us distrust our own record on every later mob, so a
  -- Pain we had just cast was reported "not on the target" a second later).
  if L and L.exp > now then
    local last = seenKey and ns.auraSeenAt[seenKey]
    if unk or not last or (now - L.t) < 1.0 then return L.exp end
    if (now - last) < 2.0 then return L.exp end
  end
  return nil
end

-- How many OTHER group members are close enough to matter (alive, online, within ~40 yards), and how many
-- of those are in combat. Used so Fade is only suggested when someone is actually there to take the threat.
function ns.GroupNearby()
  local units = {}
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
  elseif IsInGroup() then
    for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
  end
  local near, fight = 0, 0
  for _, u in ipairs(units) do
    local ok, here = pcall(function()
      if not UnitExists(u) or UnitIsUnit(u, "player") or UnitIsDeadOrGhost(u) or not UnitIsConnected(u) then return false end
      local r = UnitInRange(u)
      if C.issecret(r) then return false end
      return r and true or false
    end)
    if ok and here then
      near = near + 1
      local ok2, c = pcall(UnitAffectingCombat, u)
      if ok2 and c and not C.issecret(c) then fight = fight + 1 end
    end
  end
  return near, fight
end

-- Snapshot of one enemy for the rotation: name, health numbers when readable, time to die, and DoT
-- expiries.
local function buildUnit(token, now)
  local guid = C.Guid(token)
  local ukey = unitKey(token, guid)
  local u = { token = token, guid = ukey or token, name = C.Name(token) }
  local frac = C.HealthFrac(token)
  u.hpFrac = frac
  u.hpAbs = C.HealthAbs(token)
  if frac then
    ns.TTD.Sample(u.guid, frac, now)
    u.ttd = ns.TTD.Estimate(u.guid)
  end
  if ns.known.SWP then
    u.swpExp = dotExpiry(token, "SWP", ukey, now)
    local m = ukey and ns.missAt[tostring(ukey) .. "SWP"]
    u.swpMiss = (m and now - m < 15) and true or nil
  end
  if ns.known.DP then u.dpExp = dotExpiry(token, "DP", ukey, now) end
  return u
end

-- Find the other enemies in range for cleave. If GUIDs are hidden, nameplate tokens identify them (the
-- current target is excluded).
local function gatherOthers(s, now)
  local list = {}
  local plates = 0
  local seen = { [s.target.guid] = true }
  local function consider(token, isPlate)
    if isPlate and UnitExists(token) then plates = plates + 1 end
    if #list >= 8 then return end
    if not UnitExists(token) then return end
    if UnitIsDead(token) or not UnitCanAttack("player", token) then return end
    local g = C.Guid(token)
    if not g then
      -- GUIDs are hidden: identify enemies by their nameplate token instead
      if isPlate and not UnitIsUnit(token, "target") then g = token end
    end
    if not g or seen[g] then return end
    if not UnitAffectingCombat(token) then return end
    if not C.InRange(Spells.SWP.name, token) then return end
    seen[g] = true
    list[#list + 1] = buildUnit(token, now)
  end
  for i = 1, 40 do consider("nameplate" .. i, true) end
  consider("focus")
  s.nameplates = plates
  return list
end

---------------------------------------------------------------------------
-- Buff and readiness reminders (out of combat only)
---------------------------------------------------------------------------
local buffCache, buffAt = {}, -10
ns.buffCast = ns.buffCast or {}      -- buffCast["FORT:Name"] = time until which we believe our own cast still holds
ns.buffLogged = ns.buffLogged or {}

-- True if the unit is assigned the tank role (used to decide who gets Fear Ward reminders).
local function isTank(unit)
  if UnitGroupRolesAssigned then
    local ok, role = pcall(UnitGroupRolesAssigned, unit)
    if ok and role == "TANK" then return true end
  end
  if GetPartyAssignment then
    local ok, r = pcall(GetPartyAssignment, "MAINTANK", unit)
    if ok and r then return true end
  end
  return false
end

-- Out-of-combat check of which party/raid members are missing Fortitude, Spirit, Inner Fire or Fear
-- Ward. Cached for 2 seconds.
local function scanBuffs(now, o)
  if now - buffAt < 2 then return buffCache end
  buffAt = now
  local out = {}
  local units = { "player" }
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
  elseif IsInGroup() then
    for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
  end
  for _, key in ipairs({ "FORT", "SPIRIT", "INNER", "FEARWARD" }) do
    local wanted = ns.known[key]
    if key == "INNER" and not o.innerFire then wanted = false end
    if key == "FEARWARD" and not o.fearWard then wanted = false end
    if wanted then
      for _, unit in ipairs(units) do
        local skip = (key == "INNER" and unit ~= "player")
                  or (key == "FEARWARD" and (unit == "player" or not isTank(unit)))
        if not skip and UnitExists(unit) and not UnitIsDeadOrGhost(unit) and UnitIsConnected(unit) then
          local inRange = (unit == "player")
          if not inRange then
            -- a groupmate must be close enough to buff AND visible: far-away or other-zone members
            -- report "in range" on some clients, and their auras are unreadable (1.6.1)
            local r, checked = UnitInRange(unit)
            local vis = true
            if UnitIsVisible then local okv, v = pcall(UnitIsVisible, unit); if okv then vis = v and true or false end end
            inRange = (not C.issecret(r)) and r and (checked ~= false) and vis
          end
          if inRange and (key ~= "SPIRIT" or UnitPowerType(unit) == 0) then
            local def = Spells[key]
            local e, unk = C.FindAnyAura(unit, def.auras, true, false)
            local nm = (unit == "player") and C.Name("player") or C.Name(unit)
            if not e and not unk then
              -- looser match (a reworded buff name, or the spell id), then our own record of casting it
              local found, readable, names = C.FuzzyBuff(unit, def.needles or {}, def.auraIds)
              local rec = nm and ns.buffCast[key .. ":" .. nm]
              if found then
                e = true
              elseif rec and rec > now then
                e = true
              elseif not readable and unit ~= "player" then
                e = true   -- this unit's auras cannot be read at all: say nothing
              elseif ns.Log and not ns.buffLogged[key .. unit] then
                ns.buffLogged[key .. unit] = true
                pcall(ns.Log.Event, "buff check: " .. key .. " missing on " .. unit .. "; buffs seen: " .. table.concat(names, ", "))
              end
            else
              ns.buffLogged[key .. unit] = nil
            end
            if not e and not unk then
              local who = (unit == "player") and "you" or (C.Name(unit) or unit)
              out[#out + 1] = { key = key, who = who,
                                text = Spells[key].short .. " is missing on " .. who }
              break
            end
          end
        end
      end
    end
  end
  buffCache = out
  return out
end

---------------------------------------------------------------------------
-- Build the snapshot the rotation reads
---------------------------------------------------------------------------
function ns.BuildState(now)
  local db = ns.db
  local o = ns.BuildOpts()           -- your settings + the active content profile
  local s = {
    now = now, opts = o, modeSetting = db.mode, known = ns.known,
    cdEnd = {}, cd = ns.learnedCd, dur = ns.learnedDur, castTime = ns.castTimes,
    profile = o._profile,
  }
  s.inCombat = UnitAffectingCombat("player") and true or false
  s.hp = C.HealthFrac("player")
  s.mana = C.PowerFrac("player", 0)
  -- The client hides our own mana in combat. Remember the last readable value and estimate from it:
  -- subtract the cost of every cast since, add regeneration. Rough, but good enough to say "wand now".
  do
    local mx = C.num(UnitPowerMax("player", 0))
    if mx and mx > 0 then ns.manaMax = mx end
    if s.mana then
      ns.manaKnown = { frac = s.mana, t = now, spent = 0 }
      s.manaEst = false
    elseif ns.manaKnown and ns.manaMax and ns.manaMax > 0 then
      local k = ns.manaKnown
      local est = k.frac + ((C.ManaRegenCasting() * (now - k.t)) - k.spent) / ns.manaMax
      s.mana = math.max(0, math.min(1, est))
      s.manaEst = true
    end
  end
  s.inGroup = IsInGroup() and true or false
  s.groupNear, s.groupFight = ns.GroupNearby()
  s.veExp = ns.veExp

  if ns.known.SF then
    local sf = C.ShadowformActive()
    if sf == true then
      ns.sfOffSince = nil
      s.shadowform = true
    elseif sf == nil then
      s.shadowform = nil
    else
      -- only call it "off" after it has stayed off for a moment (avoids flicker)
      ns.sfOffSince = ns.sfOffSince or now
      s.shadowform = (now - ns.sfOffSince >= 1.5) and false or nil
    end
  end
  if ns.known.SWD then
    if not ns.swdDmgAt or now - ns.swdDmgAt > 20 then
      ns.swdDmgAt = now
      ns.swdDmg = C.SpellDamageLow(Spells.SWD.name)
    end
    s.swdDmg = ns.swdDmg
  end
  if ns.known.PWS then
    local e = C.FindAura("player", "Weakened Soul", false, false)
    s.weakenedSoul = e and true or false
  end

  -- cooldowns + global cooldown
  local gcdEnd, apiGcd = 0, false
  for _, key in ipairs(ns.CooldownKeys) do
    if ns.known[key] then
      local start, dur = C.Cooldown(Spells[key].name)
      if start then
        if dur > 1.6 then
          s.cdEnd[key] = (start > 0) and (start + dur) or 0
          ns.learnedCd[key] = dur
        elseif start > 0 and dur > 0 then
          apiGcd = true
          if start + dur > gcdEnd then gcdEnd = start + dur end
        end
      else
        s.cdEnd[key] = ns.cdLedger[key] or 0
      end
    end
  end
  if not apiGcd then gcdEnd = ns.gcdLedger end

  -- casting / channeling
  local blockUntil = 0
  local kind, cname, cend = C.CastInfo("player")
  if kind and cend then
    local ck = ns.NameToKey[cname]
    if kind == "cast" then
      blockUntil = cend
      if ck then
        local len = ns.learnedCd[ck] or Spells[ck].cd
        if len then s.cdEnd[ck] = math.max(s.cdEnd[ck] or 0, cend + len) end
      end
    elseif not o.clipMindFlay then
      -- smart clip: Mind Flay has 3 ticks, so allow the next spell after tick 2
      blockUntil = o.smartClip and (cend - 1.0) or cend
    end
  end
  local tp = math.max(now, gcdEnd, blockUntil)
  s.tp = tp

  -- target and nearby enemies
  s.targetValid = UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
  s.mode = (db.mode == "cleave") and "cleave" or "single"
  s.others = {}
  s.nameplates = 0
  if s.targetValid then
    s.target = buildUnit("target", now)
    local th = UnitThreatSituation and UnitThreatSituation("player", "target")
    if th and not C.issecret(th) then s.threat = th end
    if db.mode ~= "single" then
      s.others = gatherOthers(s, now)
      if db.mode == "auto" and #s.others >= (o.cleaveMinEnemies or 1) then s.mode = "cleave" end
    end
    -- enemy cast we could interrupt
    if o.interrupts and ns.known.SILENCE then
      local ck2, cn, _, ni = C.CastInfo("target")
      if ck2 and cn and ni ~= true and C.InRange(Spells.SILENCE.name, "target") then
        s.enemyCast = { name = cn, interruptible = true }
      end
    end
  end

  if not s.targetValid and not s.inCombat and (o.buffReminders or o.fearWard) then
    s.buffMissing = scanBuffs(now, o)
  end
  return s
end

---------------------------------------------------------------------------
-- Main tick
---------------------------------------------------------------------------
local lastPrune = 0
local erroredOnce = false

-- One update step (about every 0.1 s): build the state, ask Rotation for the recommendations, record
-- the fight log, and update the display.
function ns.Tick()
  do local t0 = GetTime(); if not ns.lastDurCheck or t0 - ns.lastDurCheck > 20 then ns.lastDurCheck = t0; pcall(ns.RefreshDurations) end end
  local db = ns.db
  if not db.enabled or UnitIsDeadOrGhost("player") then
    ns.Display.Clear()
    return
  end
  local now = GetTime()
  local s = ns.BuildState(now)
  ns.state = s
  local recs = ns.Rotation.Queue(s, s.tp, 2)
  ns.recs = recs
  ns.lastSnap, ns.lastRecs = s, recs
  if UnitExists("target") then ns.lastTgtTime = now; if UnitIsDead("target") then ns.lastTgtDead = true end end
  if ns.Log then pcall(ns.Log.Tick, s, recs, now) end
  ns.Display.Update(s, recs, s.tp)
  if now - lastPrune > 10 then
    lastPrune = now
    ns.TTD.Prune(now)
    -- drop stale dot ledger entries
    for g, t in pairs(ns.ledger) do
      local alive = false
      for _, L in pairs(t) do if L.exp > now then alive = true end end
      if not alive then ns.ledger[g] = nil end
    end
  end
end

local acc = 0
-- Frame OnUpdate handler: throttles ns.Tick and reports an internal error once instead of spamming
-- chat.
local function onUpdate(_, dt)
  acc = acc + dt
  if acc < UPDATE then return end
  acc = 0
  local ok, err = pcall(ns.Tick)
  if not ok and not erroredOnce then
    erroredOnce = true
    ns.errors[#ns.errors + 1] = tostring(err)
    ns.Print("internal error (shown once): " .. tostring(err) .. "  Try /spc diag.")
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
function ns.OnCast(spellID)
  local now = GetTime()
  ns.gcdLedger = now + 1.5
  if C.issecret(spellID) then
    ns.lastCastDbg = "spell id was hidden by the client (cannot track casts)"
    if ns.Log then pcall(ns.Log.Cast, "(hidden spell id)", "secret") end
    return
  end
  local name = C.SpellName(spellID)
  ns.lastCastDbg = string.format("id %s = %s", tostring(spellID), tostring(name))
  if ns.Log then pcall(ns.Log.Cast, name, spellID) end
  if name and ns.manaKnown then
    local cost = C.SpellManaCost(name)
    if cost then ns.manaKnown.spent = ns.manaKnown.spent + cost end
  end
  local key = name and ns.NameToKey[name]
  if not key then return end
  local def = Spells[key]
  if def.buffDur then
    -- remember our own buff casts: if the client words the buff differently, this still silences the reminder
    local who
    if UnitExists("target") and UnitIsFriend and UnitIsFriend("player", "target") then who = C.Name("target") end
    who = who or C.Name("player")
    if who then ns.buffCast[key .. ":" .. who] = now + def.buffDur end
    ns.buffLogged = {}
    buffAt = -10
  end
  if def.dot then
    local ukey = unitKey("target", C.Guid("target"))
    if ukey then
      ns.missAt[tostring(ukey) .. key] = nil
      ns.ledger[ukey] = ns.ledger[ukey] or {}
      ns.ledger[ukey][key] = { exp = now + (ns.learnedDur[key] or def.dur), t = now }
    end
  end
  local cd = ns.learnedCd[key] or def.cd
  if cd and ns.CooldownSet[key] and not def.dot or (cd and key == "DP") then
    ns.cdLedger[key] = now + cd
  end
  if key == "VE" then ns.veExp = now + (def.dur or 30) end
end

-- TEST BUILD 1.4.1: read the combat log for OUR Pain / Plague. A miss or resist, or the aura being removed
-- (dispelled / expired / overwritten), forgets the record so the rotation recommends recasting.
ns.missAt = ns.missAt or {}
ns.clStat = ns.clStat or { fired = 0, hidden = 0, mine = 0, dot = 0 }
function ns.OnCombatLog()
  ns.clStat.fired = ns.clStat.fired + 1
  if not (ns.db and ns.db.combatLog) or not CombatLogGetCurrentEventInfo then return end
  local ok, _, sub, _, srcGUID, _, _, _, dstGUID, dstName, _, _, _, spellName, _, extra = pcall(CombatLogGetCurrentEventInfo)
  if not ok or C.issecret(sub) or type(sub) ~= "string" then return end
  if sub ~= "SPELL_MISSED" and sub ~= "SPELL_AURA_REMOVED" and sub ~= "SPELL_AURA_APPLIED"
      and sub ~= "SPELL_AURA_REFRESH" then return end
  if C.issecret(srcGUID) or C.issecret(spellName) or C.issecret(dstGUID) or type(spellName) ~= "string" then
    ns.clStat.hidden = ns.clStat.hidden + 1
    return
  end
  local me = C.Guid("player")
  if not me or srcGUID ~= me then return end
  ns.clStat.mine = ns.clStat.mine + 1
  local key = ns.NameToKey[spellName]
  if key ~= "SWP" and key ~= "DP" then return end
  ns.clStat.dot = ns.clStat.dot + 1
  local now = GetTime()
  -- which ledger entries refer to that mob: its GUID, and the per-target stand-in if GUIDs are hidden
  local keys = { dstGUID }
  if not C.Guid("target") and UnitExists("target") and C.Name("target") == dstName then
    keys[#keys + 1] = unitKey("target", nil)
  end
  if not C.Guid("target") and not keys[2] then ns.clStat.noKey = (ns.clStat.noKey or 0) + 1 end
  local why = sub .. " " .. key .. ((sub == "SPELL_MISSED" and type(extra) == "string") and (" " .. extra) or "")
  if ns.Log then pcall(ns.Log.Probe, "COMBAT_LOG_EVENT_UNFILTERED", why) end
  for _, k in ipairs(keys) do
    if sub == "SPELL_MISSED" or sub == "SPELL_AURA_REMOVED" then
      if ns.ledger[k] then ns.ledger[k][key] = nil end
      if sub == "SPELL_MISSED" then ns.missAt[tostring(k) .. key] = now end
    else
      ns.ledger[k] = ns.ledger[k] or {}
      ns.ledger[k][key] = { exp = now + (ns.learnedDur[key] or Spells[key].dur), t = now }
    end
  end
  if ns.Log then pcall(ns.Log.Event, "CL " .. why) end
  ns.Display.MarkDirty()
end

-- Set the rotation mode: auto, single or cleave.
function ns.SetMode(mode)
  if mode ~= "single" and mode ~= "cleave" and mode ~= "auto" then return end
  ns.db.mode = mode
  ns.Display.ApplyOptions()
  ns.Print("mode: " .. mode)
end

-- Register an event only if this client knows it (avoids errors across client versions).
local function tryRegister(ev)
  pcall(frame.RegisterEvent, frame, ev)
end

ns.ProbeEvents = { "CHAT_MSG_SPELL_SELF_DAMAGE", "CHAT_MSG_SPELL_PERIODIC_SELF_DAMAGE", "CHAT_MSG_SPELL_SELF_BUFF",
  "CHAT_MSG_COMBAT_SELF_MISSES", "CHAT_MSG_SPELL_FAILED_LOCALPLAYER" }
ns.ProbeSet = {}
for _, e in ipairs(ns.ProbeEvents) do ns.ProbeSet[e] = true end

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    local name = ...
    if name ~= ADDON then return end
    ShadowCoachDB = ShadowCoachDB or {}
    copyDefaults(ShadowCoachDB, ns.Defaults)
    ns.db = ShadowCoachDB
    if ns.Log then ns.Log.Init() end
  elseif event == "PLAYER_LOGIN" then
    local _, class = UnitClass("player")
    if class ~= "PRIEST" then
      ns.inactive = true
      frame:UnregisterAllEvents()
      return
    end
    ns.RefreshKnown()
    ns.Display.Create()
    frame:SetScript("OnUpdate", onUpdate)
    tryRegister("SPELLS_CHANGED")
    tryRegister("LEARNED_SPELL_IN_TAB")
    tryRegister("LEARNED_SPELL_IN_SKILL_LINE")
    tryRegister("PLAYER_TALENT_UPDATE")
    tryRegister("ACTIVE_TALENT_GROUP_CHANGED")
    tryRegister("TRAIT_CONFIG_UPDATED")
    tryRegister("ACTIONBAR_SLOT_CHANGED")
    tryRegister("ACTIONBAR_PAGE_CHANGED")
    tryRegister("UPDATE_BONUS_ACTIONBAR")
    tryRegister("UPDATE_SHAPESHIFT_FORM")
    tryRegister("UPDATE_BINDINGS")
    tryRegister("PLAYER_ENTERING_WORLD")
    tryRegister("PLAYER_REGEN_ENABLED")
    tryRegister("PLAYER_TARGET_CHANGED")
    tryRegister("NAME_PLATE_UNIT_ADDED")
    tryRegister("NAME_PLATE_UNIT_REMOVED")
    pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player")
    -- PROBE (1.4.0): do the game's own "your spell was resisted / missed" chat lines reach addons? We only
    -- LOG them (see /spc log); nothing in the rotation uses them yet.
    for _, ev in ipairs(ns.ProbeEvents) do tryRegister(ev) end
    tryRegister("COMBAT_LOG_EVENT_UNFILTERED")
    -- action bar addons (ElvUI) build their buttons a moment after login
    if C_Timer and C_Timer.After then
      C_Timer.After(2, function() ns.Display.MarkDirty() end)
      C_Timer.After(6, function() ns.Display.MarkDirty() end)
    end
    if not ns.db.setupDone then
      ns.Print("welcome! Opening the quick setup...")
      if C_Timer and C_Timer.After then C_Timer.After(3, function() ns.Setup.Show() end) else ns.Setup.Show() end
    else
      ns.Print("loaded. Type /spc for commands, /spc setup to re-run setup, /spc diag if something looks wrong.")
    end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    local _, _, spellID = ...
    ns.OnCast(spellID)
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    ns.OnCombatLog()
  elseif ns.ProbeSet[event] then
    if ns.Log then pcall(ns.Log.Probe, event, ...) end
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    ns.PlateAdded((...))
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    ns.PlateRemoved((...))
  elseif event == "PLAYER_TARGET_CHANGED" then
    if ns.Log then pcall(ns.Log.Event, "target changed to " .. tostring(UnitExists("target") and C.Name("target") or "none")) end
    -- Only treat it as a NEW enemy when it really is one: the target often blinks to "none" and
    -- back to the same mob, which used to wipe our Pain/Plague records ("Pain is not on the target").
    do
      local nowT = GetTime()
      if UnitExists("target") then
        local nm = C.Name("target")
        local same = nm and nm == ns.lastTgtName and (nowT - (ns.lastTgtTime or 0)) < 4 and not ns.lastTgtDead
        if not same then ns.targetEpoch = ns.targetEpoch + 1 end
        ns.lastTgtName, ns.lastTgtDead = nm, UnitIsDead("target") and true or false
      end
      ns.lastTgtTime = nowT
    end
    ns.Display.MarkDirty()
  elseif event == "PLAYER_REGEN_ENABLED" then
    ns.TTD.Reset()
    ns.Display.MarkDirty()
  elseif event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB"
      or event == "LEARNED_SPELL_IN_SKILL_LINE" or event == "PLAYER_TALENT_UPDATE"
      or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "TRAIT_CONFIG_UPDATED" then
    ns.RefreshKnown()
  else
    ns.Display.MarkDirty()
  end
end)

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
