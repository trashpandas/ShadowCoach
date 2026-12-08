-- ShadowCoach: fight recorder.
-- Records what the addon SEES and DECIDES during each fight (and for 8 seconds after it ends,
-- so the kill itself is captured). Read-only: it never casts, targets or presses anything.
-- Saved in the ShadowCoachLog saved variable (written to disk on /reload or logout):
--   World of Warcraft\_classic_\WTF\Account\<ACCOUNT>\SavedVariables\ShadowCoach.lua
-- Or type /spc log to open a copy box (Ctrl+C) and paste it into the chat with Claude.
local ADDON, ns = ...
local C = ns.C
local Spells = ns.Spells
local L = {}
ns.Log = L

local MAX_FIGHTS = 5
local MAX_SAMPLES = 420
local AFTER = 8          -- seconds to keep recording after combat ends
local cur, lastAt = nil, 0

-- Which secret-value helper APIs does this client have? (tells us what is possible)
local function capabilities()
  local names = { "issecretvalue", "UnitHealthPercent", "UnitHealthMissing", "UnitHealthMax", "C_CurveUtil",
    "C_Secrets", "C_StringUtil", "CreateColor", "C_UnitAuras", "C_Spell", "C_NamePlate", "CreateUnitHealPredictionCalculator" }
  local out = {}
  for _, n in ipairs(names) do out[#out + 1] = n .. "=" .. ((_G[n] ~= nil) and "yes" or "NO") end
  local ok, tex = pcall(function() return UIParent:CreateTexture() end)
  if ok and tex then
    out[#out + 1] = "Texture:SetAlphaFromBoolean=" .. ((tex.SetAlphaFromBoolean ~= nil) and "yes" or "NO")
    out[#out + 1] = "Texture:SetVertexColorFromBoolean=" .. ((tex.SetVertexColorFromBoolean ~= nil) and "yes" or "NO")
  end
  return table.concat(out, "  ")
end
L.Capabilities = capabilities

local preAt = 0
-- Before the pull: is the target's health readable while NOT in combat?
function L.PrePull(now)
  if not enabled() or now - preAt < 2 then return end
  if not (UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")) then return end
  preAt = now
  local function rd(fn, ...)
    if not fn then return "n/a" end
    local ok, v = pcall(fn, ...)
    if not ok then return "err" end
    if C.issecret(v) then return "SECRET" end
    return tostring(v)
  end
  local line = string.format("PREPULL (out of combat) tgt=%s level=%s class=%s health=%s max=%s  myMana=%s myMaxHealth=%s",
    tostring(C.Name("target")), rd(UnitLevel, "target"), rd(UnitClassification, "target"),
    rd(UnitHealth, "target"), rd(UnitHealthMax, "target"), rd(UnitPower, "player"), rd(UnitHealthMax, "player"))
  local pre = L.db.pre or {}
  pre[#pre + 1] = (date and date("%H:%M:%S") or "") .. " " .. line
  while #pre > 12 do table.remove(pre, 1) end
  L.db.pre = pre
end

-- Create the ShadowCoachLog saved variable (fight list) if it does not exist yet and keep a handle on it.
function L.Init()
  ShadowCoachLog = ShadowCoachLog or {}
  ShadowCoachLog.fights = ShadowCoachLog.fights or {}
  L.db = ShadowCoachLog
end

-- True unless the player turned logging off (/spc log off).
local function enabled()
  return L.db and ns.db and ns.db.logging ~= false
end

-- Format a number with one decimal, or "-" when there is no value.
local function f1(x) return x and string.format("%.1f", x) or "-" end
-- Format a number with two decimals, or "-" when there is no value.
local function f2(x) return x and string.format("%.2f", x) or "-" end

-- Start a fresh fight record and trim the stored list to MAX_FIGHTS.
local function newFight(now)
  cur = {
    when = date and date("%Y-%m-%d %H:%M:%S") or "?",
    t0 = now,
    samples = {}, events = {}, casts = {},
    st = { n = 0, hpReadable = 0, swpNag = 0, swpRec = 0, swdRec = 0, swdReadySamples = 0, maxOthers = 0, hidden = 0 },
  }
  table.insert(L.db.fights, cur)
  while #L.db.fights > MAX_FIGHTS do table.remove(L.db.fights, 1) end
end

-- Record a timestamped event line in the current fight (combat start, target changes, ...).
function L.Event(text)
  if not enabled() or not cur then return end
  local e = cur.events
  if #e < 200 then e[#e + 1] = string.format("%.1f %s", GetTime() - cur.t0, text) end
end

-- PROBE: note which chat events arrive and whether their text is readable. Lines that look like a miss are
-- kept in full so we can see if "resisted/missed" detection is possible on this client.
function L.Probe(event, msg)
  if not enabled() or not L.db then return end
  L.db.probe = L.db.probe or {}
  local rec = L.db.probe[event] or { n = 0, hidden = 0 }
  L.db.probe[event] = rec
  rec.n = rec.n + 1
  if C.issecret(msg) or type(msg) ~= "string" then rec.hidden = rec.hidden + 1; return end
  local low = msg:lower()
  if low:find("resist") or low:find("miss") or low:find("dodge") or low:find("parr") or low:find("immune")
      or low:find("evade") or low:find("reflect") then
    rec.sample = msg:sub(1, 120)
    L.Event("CHATPROBE " .. event .. ": " .. msg:sub(1, 120))
  end
end

-- Record one of the player's own casts in the current fight.
function L.Cast(name, id)
  if not enabled() then return end
  if cur then
    cur.casts[name or "?"] = (cur.casts[name or "?"] or 0) + 1
  end
  L.Event("CAST " .. tostring(name) .. " (id " .. tostring(id) .. ")")
end

-- Check one of our DoTs on a unit. Returns "yes"/"no", a timer text (seconds, "HIDDEN" when the aura is
-- present but unreadable, or "-"), the remaining seconds (or nil) and the raw present flag.
local function auraText(unit, key)
  local def = Spells[key]
  local e, unk, dur, present = C.FindAura(unit, def.name, false, true)
  local timer = e and string.format("%.1fs", e - GetTime()) or (present and "HIDDEN" or "-")
  return present and "yes" or "no", timer, e and (e - GetTime()) or nil, present
end

-- Write one sample line (every 0.5 s): target, health readability, DoT beliefs, recommendation, Shadow
-- Word: Death readiness, mode and mana.
local function sample(s, recs, now)
  local st = cur.st
  st.n = st.n + 1
  local t = s.target
  local r1, r2 = recs and recs[1], recs and recs[2]
  local k1 = r1 and (r1.key or r1.title) or "-"
  local k2 = r2 and (r2.key or r2.title) or "-"
  local parts = { string.format("%6.1f", now - cur.t0) }
  local tgtName = (UnitExists("target") and C.Name("target")) or "none"
  parts[#parts + 1] = "tgt=" .. tostring(tgtName)
  if UnitExists("target") then
    if UnitIsDead("target") then parts[#parts + 1] = "DEAD" end
    local secretHp = false
    if UnitHealth then local ok, h = pcall(UnitHealth, "target"); secretHp = ok and C.issecret(h) or false end
    local abs = C.HealthAbs("target")
    local frac = C.HealthFrac("target")
    if frac or abs then st.hpReadable = st.hpReadable + 1 else st.hidden = st.hidden + 1 end
    parts[#parts + 1] = "hpAbs=" .. tostring(abs) .. " hp%=" .. (frac and string.format("%.0f", frac * 100) or "?")
      .. (secretHp and " HP-SECRET" or "")
    do local ok, lv = pcall(UnitLevel, "target"); parts[#parts + 1] = "lvl=" .. ((ok and not C.issecret(lv)) and tostring(lv) or "?") end
    parts[#parts + 1] = "ttd=" .. (t and t.ttd and f1(t.ttd) or "?")
    local pP, pT, pRem, pPres = auraText("target", "SWP")
    local dP, dT = auraText("target", "DP")
    parts[#parts + 1] = "SWPaura=" .. pP .. "/" .. pT
    parts[#parts + 1] = "SWPaddon=" .. (t and t.swpExp and f1(t.swpExp - now) or "none")
    parts[#parts + 1] = "DPaura=" .. dP .. "/" .. dT
    parts[#parts + 1] = "DPaddon=" .. (t and t.dpExp and f1(t.dpExp - now) or "none")
    -- bug detector: told to cast Pain while the real debuff is clearly still there
    if k1 == "SWP" then
      st.swpRec = st.swpRec + 1
      if pPres and (pRem == nil or pRem > 0.5) then
        st.swpNag = st.swpNag + 1
        parts[#parts + 1] = "<<SWP-NAG"
      end
    end
  end
  parts[#parts + 1] = "REC=" .. k1 .. " next=" .. k2
  if r1 and r1.why then parts[#parts + 1] = '"' .. r1.why .. '"' end
  local ready = ns.known.SWD and s.cdEnd and (s.cdEnd.SWD or 0) <= now + 0.05
  if ns.known.SWD then
    parts[#parts + 1] = "SWD:" .. (ready and "ready" or "cd") .. " dmg=" .. tostring(s.swdDmg)
    if ready then st.swdReadySamples = st.swdReadySamples + 1 end
  end
  if k1 == "SWD" then st.swdRec = st.swdRec + 1 end
  local no = s.others and #s.others or 0
  if no > st.maxOthers then st.maxOthers = no end
  parts[#parts + 1] = "mode=" .. tostring(s.mode) .. " others=" .. no .. " plates=" .. tostring(s.nameplates or 0)
  parts[#parts + 1] = "mana=" .. (s.mana and (string.format("%.0f%%", s.mana * 100) .. (s.manaEst and "~est" or "")) or "?")
    .. " myhp=" .. (s.hp and string.format("%.0f%%", s.hp * 100) or "?")
  local line = table.concat(parts, " ")
  local n = #cur.samples
  if n < MAX_SAMPLES then cur.samples[n + 1] = line end
end

-- Called every tick: starts a fight on combat start, samples while it runs, keeps recording for a few
-- seconds after combat ends, then closes the fight once.
function L.Tick(s, recs, now)
  if not enabled() then return end
  if not s.inCombat then pcall(L.PrePull, now) end
  local inCombat = s.inCombat
  if inCombat and (not cur or cur.finished) then
    newFight(now); L.Event("combat start")
  end
  if not cur then return end
  if cur.finished then return end
  if not inCombat and not cur.endAt then
    cur.endAt = now + AFTER
    L.Event("combat ended: now recording " .. AFTER .. "s more")
  elseif inCombat and cur.endAt then
    cur.endAt = nil     -- back in combat: same fight
  end
  if cur.endAt and now > cur.endAt then
    cur.dur = now - cur.t0
    cur.finished = true
    L.Event("recording stopped")
    return
  end
  local gap = (#cur.samples > 300) and 2 or 0.5
  if now - lastAt >= gap then
    lastAt = now
    pcall(sample, s, recs, now)
  end
end

-- Short summary of a fight: Pain/Plague durations in use, how often health was readable, how many Pain
-- prompts, Shadow Word: Death readiness and the player's casts.
function L.Summary(fight)
  local st = fight.st
  local casts = {}
  for k, v in pairs(fight.casts) do casts[#casts + 1] = k .. " x" .. v end
  table.sort(casts)
  local durs = string.format("Pain lasts %ss (tooltip %s), Plague %ss (tooltip %s), grace %ss",
    tostring(ns.learnedDur.SWP or ns.Spells.SWP.dur), tostring(ns.durTooltip and ns.durTooltip.SWP or "unreadable"),
    tostring(ns.learnedDur.DP or ns.Spells.DP.dur), tostring(ns.durTooltip and ns.durTooltip.DP or "unreadable"),
    tostring(ns.db and ns.db.swpGrace or 1.5))
  return durs .. "\n" .. string.format(
    "fight %s  length %.0fs  samples %d\n  health readable in %d of %d target samples (hidden: %d)\n  told to cast Pain: %d times; while the real debuff was still up with >%.0fs left: %d (<< the bug)\n  Shadow Word: Death: ready in %d samples, recommended in %d\n  most extra enemies seen at once: %d\n  my casts: %s",
    fight.when, fight.dur or (GetTime() - fight.t0), st.n, st.hpReadable, st.hpReadable + st.hidden, st.hidden,
    st.swpRec, 3, st.swpNag, st.swdReadySamples, st.swdRec, st.maxOthers,
    #casts > 0 and table.concat(casts, ", ") or "none seen")
end

-- Text report of the most recent N fights (default 1).
function L.Report(n)
  if not L.db or #L.db.fights == 0 then return "ShadowCoach log is empty. Fight something first (logging is automatic)." end
  n = n or 1
  local out = { "==== ShadowCoach fight log (addon v" .. tostring((GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?") .. ") ====" }
  out[#out + 1] = "client APIs: " .. capabilities()
  do
    local c = ns.clStat or {}
    out[#out + 1] = "combat log: events seen " .. tostring(c.fired or 0) .. ", values hidden " .. tostring(c.hidden or 0)
      .. ", from me " .. tostring(c.mine or 0) .. ", my Pain/Plague " .. tostring(c.dot or 0)
  end
  do
    local p = {}
    for ev, r in pairs(L.db.probe or {}) do
      p[#p + 1] = ev .. "=" .. r.n .. " (hidden " .. r.hidden .. ")" .. (r.sample and (' e.g. "' .. r.sample .. '"') or "")
    end
    table.sort(p)
    out[#out + 1] = "miss-text probe: " .. (#p > 0 and table.concat(p, "; ") or "no chat events seen yet")
  end
  for _, l in ipairs(L.db.pre or {}) do out[#out + 1] = l end
  local first = math.max(1, #L.db.fights - n + 1)
  for i = first, #L.db.fights do
    local fi = L.db.fights[i]
    out[#out + 1] = L.Summary(fi)
    out[#out + 1] = "-- events"
    for _, e in ipairs(fi.events) do out[#out + 1] = "  " .. e end
    out[#out + 1] = "-- samples (every 0.5s)"
    for _, l in ipairs(fi.samples) do out[#out + 1] = l end
  end
  return table.concat(out, "\n")
end
