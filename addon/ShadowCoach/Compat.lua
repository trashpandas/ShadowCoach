-- ShadowCoach: API compatibility layer.
-- Only READS game state. Every call is guarded so a differently shaped API
-- (or a "secret value" returned in combat) degrades gracefully instead of erroring.
local ADDON, ns = ...
local C = {}
ns.C = C

local _issecret = _G.issecretvalue

-- True if the client hides this value from addons ("secret values"). Falls back to false on clients
-- without the API.
local function issecret(v)
  if _issecret then return _issecret(v) and true or false end
  return false
end
C.issecret = issecret
C.hasSecretApi = _issecret ~= nil

-- Return v only when it is a usable (non-secret) number.
function C.num(v)
  if issecret(v) then return nil end
  if type(v) ~= "number" then return nil end
  return v
end

-- Return v only when it is a usable (non-secret) string.
function C.str(v)
  if issecret(v) then return nil end
  if type(v) ~= "string" then return nil end
  return v
end

---------------------------------------------------------------------------
-- Spell info
---------------------------------------------------------------------------
-- returns name, icon, castTimeSeconds, spellID  (nil when unknown to the player)
function C.SpellInfo(q)
  if C_Spell and C_Spell.GetSpellInfo then
    local i = C_Spell.GetSpellInfo(q)
    if type(i) == "table" then
      return i.name, i.iconID or i.originalIconID, (i.castTime or 0) / 1000, i.spellID
    end
    return nil
  end
  if GetSpellInfo then
    local name, _, icon, castMS, _, _, id = GetSpellInfo(q)
    if name then return name, icon, (castMS or 0) / 1000, id end
  end
  return nil
end

-- Name of a spell from its id, or nil if unknown.
function C.SpellName(id)
  local n = C.SpellInfo(id)
  return n
end

-- Is the spell known? Talent spells require an ID match when an ID API exists,
-- because name lookups can report talents you have not learned.
function C.IsKnown(def)
  local checked = false
  for _, id in ipairs(def.ids or {}) do
    if IsPlayerSpell then
      checked = true
      if IsPlayerSpell(id) then return true end
    end
    if IsSpellKnown then
      checked = true
      if IsSpellKnown(id) then return true end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
      checked = true
      if C_SpellBook.IsSpellKnown(id) then return true end
    end
  end
  if def.talent and checked then return false end
  return C.SpellInfo(def.name) ~= nil
end

-- Base cooldown in seconds if the client can tell us.
function C.BaseCooldown(id)
  if id and GetSpellBaseCooldown then
    local ms = GetSpellBaseCooldown(id)
    ms = C.num(ms)
    if ms and ms > 0 then return ms / 1000 end
  end
  return nil
end

-- start, duration (seconds, GetTime base) or nil when unreadable (secret/unknown).
function C.Cooldown(name)
  local start, dur
  if C_Spell and C_Spell.GetSpellCooldown then
    local c = C_Spell.GetSpellCooldown(name)
    if type(c) == "table" then start, dur = c.startTime, c.duration end
  elseif GetSpellCooldown then
    start, dur = GetSpellCooldown(name)
  end
  start, dur = C.num(start), C.num(dur)
  if start == nil or dur == nil then return nil end
  return start, dur
end

-- True/false if the named spell can reach the unit, or nil when the client will not say.
function C.InRange(spellName, unit)
  local r
  if C_Spell and C_Spell.IsSpellInRange then
    r = C_Spell.IsSpellInRange(spellName, unit)
  elseif IsSpellInRange then
    r = IsSpellInRange(spellName, unit)
  end
  if issecret(r) then return true end
  if r == 0 or r == false then return false end
  return true -- nil/1/true: unknown or in range
end

---------------------------------------------------------------------------
-- Auras. Returns expirationTime, unknownFlag, duration
--   expirationTime = nil + unknownFlag=false  -> aura is genuinely absent
--   expirationTime = nil + unknownFlag=true   -> could not be read (secret)
---------------------------------------------------------------------------
local function dataFromAura(d, unknownRef)
  local e = C.num(d.expirationTime)
  if e == nil then unknownRef.v = true; return nil end
  if e == 0 then e = math.huge end
  return e, C.num(d.duration)
end

-- Several independent ways of reading an aura. The first one that finds it wins,
-- so a quirk in any single API cannot make a DoT look absent when it is present.
function C.FindAura(unit, name, helpful, mine)
  local base = helpful and "HELPFUL" or "HARMFUL"
  local filter = mine and (base .. "|PLAYER") or base
  local unk = { v = false }
  local present = false   -- the aura exists, even if its timer could not be read

  if C_UnitAuras then
    -- 1. direct lookup by spell name
    if C_UnitAuras.GetAuraDataBySpellName then
      local ok, d = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
      if ok and type(d) == "table" then
        present = true
        local e, dur = dataFromAura(d, unk)
        if e then return e, false, dur, true end
      end
    end
    -- 2. walk the list with the "mine" filter, then without it checking the caster
    if C_UnitAuras.GetAuraDataByIndex then
      local passes = mine and { filter, base } or { filter }
      for pi, f in ipairs(passes) do
        for i = 1, 80 do
          local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, f)
          if not ok or not d then break end
          local n = d.name
          if issecret(n) then unk.v = true; break end
          if n == name then
            local fromMe = true
            if mine and pi == 2 then
              local src = d.sourceUnit
              if issecret(src) then
                fromMe = true -- cannot tell; assume it is yours
              else
                fromMe = (src == "player") or (d.isFromPlayerOrPlayerPet == true)
              end
            end
            if fromMe then
              present = true
              local e, dur = dataFromAura(d, unk)
              if e then return e, false, dur, true end
            end
          end
        end
      end
    end
  end

  -- 3. classic-style API
  if UnitAura then
    for i = 1, 80 do
      local ok, n, _, _, _, dur, e, src = pcall(UnitAura, unit, i, filter)
      if not ok or not n then break end
      if issecret(n) then unk.v = true; break end
      if n == name and (not mine or issecret(src) or src == "player") then
        present = true
        e = C.num(e)
        if e == nil then unk.v = true
        else
          if e == 0 then e = math.huge end
          return e, false, C.num(dur), true
        end
      end
    end
  end

  return nil, unk.v, nil, present
end

-- Looser buff check used by the buff reminders (1.6.1): matches an aura whose name CONTAINS one of the
-- (lowercase) needles, or whose spell id is in `ids`, so a renamed or reworded buff still counts.
-- Returns found(bool), readable(bool: at least one aura name could be read), names(list of up to 14 names).
function C.FuzzyBuff(unit, needles, ids)
  local idset = {}
  for _, i in ipairs(ids or {}) do idset[i] = true end
  local found, readable, names = false, false, {}
  local function check(n, sid)
    if n == nil or issecret(n) or type(n) ~= "string" then return end
    readable = true
    if #names < 14 then names[#names + 1] = n end
    local l = string.lower(n)
    for _, nd in ipairs(needles) do
      if string.find(l, nd, 1, true) then found = true end
    end
    if sid and not issecret(sid) and idset[sid] then found = true end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for i = 1, 80 do
      local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
      if not ok or not d then break end
      check(d.name, d.spellId)
    end
  elseif UnitAura then
    for i = 1, 80 do
      local ok, n, _, _, _, _, _, _, _, _, sid = pcall(UnitAura, unit, i, "HELPFUL")
      if not ok or not n then break end
      check(n, sid)
    end
  end
  return found, readable, names
end

-- For /spc auras: list what the client reports on a unit.
function C.AuraDump(unit, filter)
  local lines = {}
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for i = 1, 60 do
      local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
      if not ok then lines[#lines + 1] = "error reading aura " .. i; break end
      if not d then break end
      local n, src, e = d.name, d.sourceUnit, d.expirationTime
      lines[#lines + 1] = string.format("%d: name=%s source=%s expires=%s", i,
        issecret(n) and "<SECRET>" or tostring(n),
        issecret(src) and "<SECRET>" or tostring(src),
        issecret(e) and "<SECRET>" or tostring(e))
    end
  elseif UnitAura then
    for i = 1, 60 do
      local n, _, _, _, _, e, src = UnitAura(unit, i, filter)
      if not n then break end
      lines[#lines + 1] = string.format("%d: name=%s source=%s expires=%s", i,
        issecret(n) and "<SECRET>" or tostring(n),
        issecret(src) and "<SECRET>" or tostring(src),
        issecret(e) and "<SECRET>" or tostring(e))
    end
  end
  return lines
end

-- Search a unit's auras by name regardless of who cast them; returns expiration (or nil) and a flag
-- for "present but unreadable".
function C.FindAnyAura(unit, names, helpful, mine)
  local unknown = false
  for _, n in ipairs(names) do
    local e, unk = C.FindAura(unit, n, helpful, mine)
    if e then return e, false end
    if unk then unknown = true end
  end
  return nil, unknown
end

---------------------------------------------------------------------------
-- Units
---------------------------------------------------------------------------
function C.HealthFrac(unit)
  local h, m = C.num(UnitHealth(unit)), C.num(UnitHealthMax(unit))
  if h and m and m > 0 then return h / m end
  return nil
end

-- Mana (or other power) as a 0-1 fraction, or nil when the client hides it (it does in combat on WoW
-- Forever).
function C.PowerFrac(unit, powerType)
  local p, m = C.num(UnitPower(unit, powerType)), C.num(UnitPowerMax(unit, powerType))
  if p and m and m > 0 then return p / m end
  return nil
end

-- Unit GUID as a string, or nil when hidden. Callers must fall back to another way to tell units
-- apart.
function C.Guid(unit)
  local g = UnitGUID(unit)
  if issecret(g) then return nil end
  return g
end

-- Unit name as a plain string, or nil when hidden.
function C.Name(unit)
  return C.str(UnitName(unit))
end

-- Cast/channel in progress on a unit: kind, spellName, endTimeSeconds, notInterruptible
function C.CastInfo(unit)
  local name, _, _, _, endMS, _, _, ni = UnitCastingInfo(unit)
  if name and not issecret(name) then
    endMS = C.num(endMS)
    if issecret(ni) then ni = true end
    return "cast", name, endMS and endMS / 1000 or nil, ni
  end
  local name2, _, _, _, endMS2, _, ni2 = UnitChannelInfo(unit)
  if name2 and not issecret(name2) then
    endMS2 = C.num(endMS2)
    if issecret(ni2) then ni2 = true end
    return "channel", name2, endMS2 and endMS2 / 1000 or nil, ni2
  end
  return nil
end

-- True if another addon is loaded (works with old and new addon-API names).
function C.IsAddonLoaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) and true or false end
  if IsAddOnLoaded then return IsAddOnLoaded(name) and true or false end
  return false
end

-- Shadowform: true / false / nil (unknown). Tries every method the client may offer,
-- because the form can show up as an aura, a stance-bar form, or neither.
function C.ShadowformActive()
  local sawUnreadable = false
  -- 1) stance / shapeshift bar (Shadowform is the priest's only form)
  if GetShapeshiftForm then
    local ok, idx = pcall(GetShapeshiftForm)
    if ok and type(idx) == "number" and not issecret(idx) and idx > 0 then return true end
    if GetShapeshiftFormInfo then
      local ok2, _, active = pcall(GetShapeshiftFormInfo, 1)
      if ok2 and active == true then return true end
    end
  end
  -- 2) aura by name
  local e, unk = C.FindAura("player", "Shadowform", true, false)
  if e then return true end
  if unk then sawUnreadable = true end
  -- 3) walk the buff list looking for the name or spell id 15473
  for i = 1, 40 do
    local name, id
    if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
      local ok, d = pcall(C_UnitAuras.GetBuffDataByIndex, "player", i)
      if ok and d then name, id = d.name, d.spellId end
      if not (ok and d) then break end
    elseif UnitBuff then
      local ok, n, _, _, _, _, _, _, _, _, sid = pcall(UnitBuff, "player", i)
      if not ok or not n then break end
      name, id = n, sid
    else
      break
    end
    if issecret(name) or issecret(id) then
      sawUnreadable = true
    elseif id == 15473 or name == "Shadowform" then
      return true
    end
  end
  if sawUnreadable then return nil end
  return false
end

-- Absolute health of a unit, only when the client gives real numbers
-- (some Classic clients report 0-100 for enemies, which is not usable).
function C.HealthAbs(unit)
  if not (UnitHealth and UnitHealthMax) then return nil end
  local ok1, h = pcall(UnitHealth, unit)
  local ok2, m = pcall(UnitHealthMax, unit)
  if not (ok1 and ok2) or issecret(h) or issecret(m) then return nil end
  if type(h) ~= "number" or type(m) ~= "number" or m <= 100 then return nil end
  return h
end

-- Text of a spell's tooltip description (nil if unreadable).
function C.SpellDescription(name)
  local _, _, _, id = C.SpellInfo(name)
  if not id then return nil end
  local desc
  if C_Spell and C_Spell.GetSpellDescription then
    local ok, d = pcall(C_Spell.GetSpellDescription, id)
    if ok then desc = d end
  elseif GetSpellDescription then
    local ok, d = pcall(GetSpellDescription, id)
    if ok then desc = d end
  end
  if type(desc) ~= "string" or issecret(desc) then return nil end
  return desc
end

-- Low end of the damage range written in a spell's tooltip ("... 123 to 145 ...",
-- "123 - 145", "between 123 and 145"). WoW Forever's tooltip already includes spell
-- power and talents.
function C.SpellDamageLow(name)
  local desc = C.SpellDescription(name)
  if not desc then return nil end
  local lo = desc:match("(%d[%d,]*)%s+to%s+%d[%d,]*")
    or desc:match("(%d[%d,]*)%s*%-%s*%d[%d,]*")
    or desc:match("between%s+(%d[%d,]*)%s+and%s+%d[%d,]*")
  if lo then lo = tonumber((lo:gsub(",", ""))) end
  return lo
end

-- Duration (seconds) written in a damage-over-time spell's tooltip ("... over 21 sec").
function C.SpellDuration(name)
  local desc = C.SpellDescription(name)
  if not desc then return nil end
  local n = desc:match("[Oo]ver%s+(%d+%.?%d*)%s+sec") or desc:match("[Ff]or%s+(%d+%.?%d*)%s+sec")
  return n and tonumber(n) or nil
end

-- Mana cost of a spell (number) or nil. Used to ESTIMATE our own mana while the client hides it in combat.
local costCache = {}
function C.SpellManaCost(name)
  if costCache[name] ~= nil then return costCache[name] or nil end
  local _, _, _, id = C.SpellInfo(name)
  local cost
  if id then
    local fn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if fn then
      local ok, t = pcall(fn, id)
      if ok and type(t) == "table" then
        for _, e in ipairs(t) do
          if type(e) == "table" and (e.type == 0 or e.name == "MANA") and not issecret(e.cost) and type(e.cost) == "number" then
            cost = e.cost
            break
          end
        end
      end
    end
  end
  costCache[name] = cost or false   -- only cache when found, so a later retry is cheap
  if not cost then costCache[name] = nil end
  return cost
end

-- Mana regenerated per second while casting (number, 0 when unknown).
function C.ManaRegenCasting()
  local fn = GetPowerRegen or GetManaRegen
  if not fn then return 0 end
  local ok, base, casting = pcall(fn)
  if not ok then return 0 end
  local v = casting
  if type(v) ~= "number" or issecret(v) then v = base end
  if type(v) ~= "number" or issecret(v) or v < 0 then return 0 end
  return v
end

-- pcall wrapper used where an API may not exist on this client.
function C.Try(fn, ...)
  return pcall(fn, ...)
end
