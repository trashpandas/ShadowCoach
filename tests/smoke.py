from lupa import LuaRuntime
import sys
import os
ADDON=os.environ.get("SC_ADDON_DIR", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "addon", "ShadowCoach")).rstrip("/")+"/"
SECRET_MODE = len(sys.argv) > 1 and sys.argv[1] == "secret"
MODERN = len(sys.argv) > 1 and sys.argv[1] == "modern"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.globals().SECRET_MODE = SECRET_MODE
lua.globals().MODERN = MODERN
lua.globals().ADDON_DIR = ADDON
out = lua.execute(r'''
local printed = {}
local SECRET = {}
local now = 1000
local frames = {}
-- ---------- widget mock ----------
local function newWidget(kind)
  local w = { __kind = kind, shown = true, alpha = 1, w = 40, h = 40 }
  local mt = {}
  mt.__index = function(t, k)
    if k == "SetAllPoints" then return function(self, b) self.anchor = b end end
    if k == "SetShown" then return function(self, v) self.shown = v end end
    if k == "Show" then return function(self) self.shown = true end end
    if k == "Hide" then return function(self) self.shown = false end end
    if k == "IsVisible" or k == "IsShown" then return function(self) return self.shown end end
    if k == "GetWidth" then return function(self) return self.w end end
    if k == "GetHeight" then return function(self) return self.h end end
    if k == "SetAlpha" then return function(self, a) self.alpha = a end end
    if k == "SetScript" then return function(self, n, f) self.scripts = self.scripts or {}; self.scripts[n] = f end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if k == "SetText" then return function(self, s) self.text = s end end
    if k == "SetVertexColor" then return function(self, r,g,b,a) self.color = {r,g,b,a} end end
    if k == "CreateFontString" or k == "CreateTexture" then return function() return newWidget("sub") end end
    if k == "CreateAnimationGroup" then return function() local g = newWidget("ag"); g.CreateAnimation = function() return newWidget("anim") end; g.Play = function(s) s.playing = true end; g.Stop = function(s) s.playing = false end; return g end end
    if type(k) == "string" and k:match("^[A-Z]") then return function(self, ...) return self end end
    return nil
  end
  return setmetatable(w, mt)
end
function CreateFrame(kind, name, parent) local w = newWidget(kind); if name then _G[name] = w end; frames[#frames+1] = w; return w end
UIParent = newWidget("UIParent")
GameTooltip = newWidget("tt")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed+1] = m end }
C_Timer = { After = function(_, f) end }
SlashCmdList = {}
function GetTime() return now end

-- ---------- game state ----------
local ids = { MB = 8092, SWP = 589, DP = 2944, MF = 15407, SF = 15473, VE = 15286, FORT = 1243 }
local nameById = { [15487]="Silence",[586]="Fade",[17]="Power Word: Shield",[8092]="Mind Blast",[589]="Shadow Word: Pain",[2944]="Devouring Plague",[15407]="Mind Flay",[15473]="Shadowform",[15286]="Vampiric Embrace",[1243]="Power Word: Fortitude",[5019]="Shoot" }
local known = { [8092]=true,[589]=true,[2944]=true,[15407]=true,[15473]=true,[5019]=true,[1243]=true,[15487]=true,[586]=true,[17]=true }
local threat, grp, manaVal, targetCasting, plates, instType = 0, false, 800, false, 0, nil
local targetHp = 1.0
local targetAuras = {}   -- list of {name, expire, src}
local playerAuras = { {name="Shadowform", expire=0}, {name="Power Word: Fortitude", expire=0} }
local cds = {}           -- name -> {start,dur}
local inCombat = false
local targetExists = true

function IsPlayerSpell(id) return known[id] or false end
function IsSpellKnown(id) return known[id] or false end
C_Spell = nil
function GetSpellInfo(q)
  local name = type(q)=="number" and nameById[q] or q
  if type(q)=="string" then
    local ok=false; for id,n in pairs(nameById) do if n==q and known[id] then ok=true end end
    if not ok then return nil end
  end
  if not name then return nil end
  local id; for i,n in pairs(nameById) do if n==name then id=i end end
  return name, nil, "icon_"..name, (name=="Mind Blast") and 1500 or 0, 0, 0, id
end
function GetSpellBaseCooldown() return nil end
function GetSpellCooldown(name) local c = cds[name]; if c then return c[1], c[2] end; return 0, 0 end
function IsSpellInRange() return 1 end
function UnitClass() return "Priest", "PRIEST" end
function UnitExists(u) if u=="target" then return targetExists end; if u=="player" then return true end; local n=u:match("^nameplate(%d+)$"); if n and tonumber(n)<=plates then return true end; return false end
function UnitCanAttack(a,b) return b=="target" or (b:match("^nameplate")~=nil) end
function UnitIsDead() return false end
function UnitIsDeadOrGhost() return false end
function UnitAffectingCombat() return inCombat end
function UnitGUID(u) if u=="target" then return "Creature-1" end; if u:match("^nameplate") then return "Creature-"..u end; return "Player-1" end
function UnitName(u) return u=="target" and "Wolf" or "Me" end
function UnitHealth(u) if SECRET_MODE and u=="target" then return SECRET end; if u=="target" then return targetHp*100 end; if u:match("^nameplate") then return 70 end; return 900 end
function UnitHealthMax(u) if u=="target" or u:match("^nameplate") then return 100 end; return 1000 end
function UnitPower() return manaVal end
function UnitPowerMax() return 1000 end
function UnitPowerType() return 0 end
function UnitThreatSituation() return threat end
function IsInInstance() return instType ~= nil, instType end
function UnitCastingInfo(u) if u=="target" and targetCasting then return "Fireball",nil,nil,0,(now+2)*1000,nil,nil,false,1234 end return nil end
function UnitChannelInfo() return nil end
function IsInGroup() return grp end
function IsInRaid() return false end
function GetNumGroupMembers() return 0 end
function GetNumSubgroupMembers() return 0 end
function UnitIsConnected() return true end
function UnitInRange() return true end
function GetBuildInfo() return "1.60.1","70532","Nov 1 2026",16001 end
function UnitAura(unit, i, filter)
  local list = (unit=="target") and targetAuras or playerAuras
  local a = list[i]
  if not a then return nil end
  if SECRET_MODE and unit=="target" then return SECRET end
  return a.name, nil, 1, nil, 18, a.expire, "player"
end
if MODERN then
  UnitAura = nil
  C_UnitAuras = { GetAuraDataByIndex = function(unit, i, filter)
    if unit ~= "target" then local a = playerAuras[i]; if not a then return nil end; return {name=a.name, expirationTime=a.expire, duration=0, sourceUnit="player"} end
    if filter:find("PLAYER") then return nil end   -- simulate the quirk
    local a = targetAuras[i]; if not a then return nil end
    return {name=a.name, expirationTime=a.expire, duration=18, sourceUnit="player"}
  end }
end
if SECRET_MODE then
  function issecretvalue(v) return v == SECRET end
end
-- action buttons: ElvUI style
local function mkbtn(name, spellId)
  local b = CreateFrame("Button", name)
  b._state_type = "action"; b._state_action = 1
  b.GetSpellId = function() return spellId end
  return b
end
mkbtn("ElvUI_Bar1Button1", 589)   -- SWP
mkbtn("ElvUI_Bar1Button2", 8092)  -- MB
mkbtn("ElvUI_Bar1Button3", 2944)  -- DP
mkbtn("ElvUI_Bar1Button4", 15407) -- MF
HasAction = function() return true end
GetActionInfo = function() return "spell", 589 end

-- ---------- load addon ----------
local ns = {}
local function load(f) assert(loadfile(ADDON_DIR..f..".lua"))("ShadowCoach", ns) end
for _, f in ipairs({"Compat","Spells","Profiles","TTD","Rotation","Display","Zone","Setup","Core","Log","Slash"}) do load(f) end
local ev = ns.frame.scripts["OnEvent"]
ev(ns.frame, "ADDON_LOADED", "ShadowCoach")
ev(ns.frame, "PLAYER_LOGIN")
local tick = ns.frame.scripts["OnUpdate"]
assert(tick, "OnUpdate missing")

local function glowed()
  local r = {}
  for _, n in ipairs({"ElvUI_Bar1Button1","ElvUI_Bar1Button2","ElvUI_Bar1Button3","ElvUI_Bar1Button4"}) do
    local b = _G[n]
    -- find glow frame anchored: glows table is internal; find via frames list with SetAllPoints? use ns.Display hook
  end
  return r
end

local function run(t) for i=1,t do now = now + 0.1; tick(ns.frame, 0.11) end end
local log = {}
local function snapshot(label)
  local r = ns.recs or {}
  local g = {}
  for _, w in ipairs(frames) do if w.anchor and w.shown and w.level then g[#g+1] = w.anchor.GetSpellId() .. ":L" .. w.level end end
  table.sort(g)
  label = label .. " [glow " .. table.concat(g, ",") .. "]"
  log[#log+1] = string.format("%-62s -> %s next=%s  ttd=%s", label, tostring(r[1] and r[1].key), tostring(r[2] and r[2].key),
    ns.state and ns.state.target and tostring(ns.state.target.ttd and string.format("%.1f", ns.state.target.ttd)) or "-")
end

-- scenario 1: fresh target, out of combat
run(3); snapshot("out of combat, fresh target")
-- scenario 2: pulled
inCombat = true
run(3); snapshot("in combat, no dots")
-- SWP applied
targetAuras = { {name="Shadow Word: Pain", expire = now + 18} }
ns.OnCast(589)
run(3); snapshot("SW:P on target")
targetAuras[2] = {name="Devouring Plague", expire = now + 24}
run(3); snapshot("SW:P + DP on target")
cds["Mind Blast"] = {now, 8}
run(3); snapshot("MB on cooldown")
-- target dropping health ~ 10%/s
for i=1,40 do targetHp = math.max(0.05, targetHp - 0.01); run(1) end
snapshot("target dying fast")
targetAuras = {}
run(3); snapshot("dots gone but mob nearly dead")


-- ===== 1.1.0 scenarios =====
targetHp = 1; targetAuras = {}; cds = {}
-- dungeon profile via instance type
instType = "party"; grp = true; inCombat = true
run(2)
log[#log+1] = "profile in party instance: "..ns.state.profile.."  interrupts="..tostring(ns.state.opts.interrupts)
-- silence interrupt
targetCasting = true
run(2); snapshot("enemy casting + dungeon -> Silence")
targetCasting = false
-- fade on aggro
threat = 3
run(2); snapshot("aggro in group -> Fade")
threat = 0
-- auto mode picks cleave with nameplates
plates = 2
run(2)
log[#log+1] = "auto mode with 2 extra plates: effective="..ns.state.mode.." enemies="..(#ns.state.others+1)
plates = 0
-- raid profile
instType = "raid"
run(2)
log[#log+1] = "profile in raid instance: "..ns.state.profile.." swpMinTTD="..ns.state.opts.swpMinTTD
-- user override beats profile
SlashCmdList["SHADOWCOACH"]("set swpMinTTD 3")
run(2)
log[#log+1] = "after /spc set swpMinTTD 3 in raid: "..ns.state.opts.swpMinTTD
instType = nil
-- low health shield
local hpSave = UnitHealth
function UnitHealth(u) if u=="player" then return 200 end return hpSave(u) end
run(2); snapshot("low health -> Shield")
UnitHealth = hpSave
-- drink reminder with no target
targetExists=false; inCombat=false; manaVal=300
run(3)
log[#log+1] = "no target mana 30%: "..tostring(ns.recs[1] and ns.recs[1].title).." / "..tostring(_G.ShadowCoachFrame.name.text)
manaVal=800; targetExists=true; inCombat=true
-- hidden mana: estimate from the last readable value minus cast costs
run(2)
GetSpellPowerCost = function(id) return { { type = 0, cost = 300 } } end
manaVal = (SECRET_MODE and SECRET) or nil
if not SECRET_MODE then UnitPower = function() return SECRET end; issecretvalue = function(v) return v == SECRET end end
local okm, sm = pcall(ns.BuildState, GetTime())
log[#log+1] = "hidden mana, no casts: ok="..tostring(okm).." "..(okm and "" or tostring(sm)).." est="..tostring(okm and sm.mana).." flag="..tostring(okm and sm.manaEst)
ns.OnCast(8092); ns.OnCast(8092); ns.OnCast(8092)
okm, sm = pcall(ns.BuildState, GetTime())
log[#log+1] = "hidden mana after 3 casts of 300 (max 1000): est="..tostring(okm and sm.mana).." (expect ~0)"
manaVal=800; UnitPower = function() return manaVal end
-- setup wizard walk-through
ns.db.setupDone = false
ns.Setup.Show()
local sw = _G.ShadowCoachSetup
local steps = 0
for i=1,4 do sw.nextBtn.scripts.OnClick(); steps = steps + 1 end
log[#log+1] = "wizard step text before finish: "..tostring(sw.step.text)
sw.nextBtn.scripts.OnClick()
log[#log+1] = "wizard finished: setupDone="..tostring(ns.db.setupDone).." content="..ns.db.content.." mode="..ns.db.mode.." bar="..ns.db.barAddon
-- re-run setup via slash
SlashCmdList["SHADOWCOACH"]("setup")
log[#log+1] = "setup reopened: "..tostring(sw.shown)
sw.cancel.scripts.OnClick()
SlashCmdList["SHADOWCOACH"]("profile raid"); SlashCmdList["SHADOWCOACH"]("mode cleave"); SlashCmdList["SHADOWCOACH"]("mode auto")
log[#log+1] = "after profile/mode cmds: content="..ns.db.content.." mode="..ns.db.mode

-- target deselected / dead
targetExists = false
run(3); snapshot("NO TARGET")
local fr = _G.ShadowCoachFrame
log[#log+1] = "window after deselect: name=["..tostring(fr.name.text).."] hint=["..tostring(fr.hint.text).."] glowsVisible="..(function() local c=0 for _,w in ipairs(frames) do if w.anchor and w.shown and w.level then c=c+1 end end return c end)()
-- REGRESSION 1.1.1: Test glow must stay lit with NO target
ns.db.barAddon = "auto"; ns.db.glow = true
ns.Display.MarkDirty(); ns.Display.Rescan()
ns.Display.Test("MB")
run(2)
local lit = 0
for _, w in ipairs(frames) do if w.level ~= nil and w.shown then lit = lit + 1 end end
local cc=ns.Display.Counts(); log[#log+1] = "counts MB="..tostring(cc.MB).." SWP="..tostring(cc.SWP).." testUntil="..tostring(ns.Display.testUntil).." now="..tostring(GetTime())
log[#log+1] = "TEST GLOW lit with no target: "..lit.." (must be >0 if Mind Blast is on a bar)"
ns.Display.testUntil = nil
-- shadowform badge present and not part of rotation
log[#log+1] = "shadowform badge: "..tostring(fr.sf and fr.sf.label.text)
log[#log+1] = "recs have SF: "..tostring((ns.recs[1] and ns.recs[1].key=="SF") or (ns.recs[2] and ns.recs[2].key=="SF"))
targetExists = true; inCombat=false; targetHp=1; targetAuras={}
run(3); snapshot("new target after kill")
run(1)
log[#log+1] = "LOGTEST fights="..#ns.Log.db.fights.." samples="..(ns.Log.db.fights[1] and #ns.Log.db.fights[1].samples or 0)
log[#log+1] = "LOGTEST sample: "..tostring(ns.Log.db.fights[1] and ns.Log.db.fights[1].samples[2])
targetExists = true
local zs = { targetValid = true, swdDmg = 481, cdEnd = { SWD = 0 }, hp = 1 }
ns.known.SWD = true; ns.db.useDeath = true
local _hm = UnitHealthMax; UnitHealthMax = function(u) return 5000 end
local okz, errz = pcall(ns.Zone.Update, zs)
UnitHealthMax = _hm
log[#log+1] = "ZONE update ok="..tostring(okz).." err="..tostring(errz).." state="..tostring(ns.Zone.state)
local slash = SlashCmdList["SHADOWCOACH"]
for _, c in ipairs({"", "mode cleave", "mode single", "glow off", "glow on", "set swpMinTTD 5", "set bogus 1", "diag", "log", "log clear", "tendrils", "auras", "icon off", "icon on", "lock", "unlock", "scale 1.2", "reset"}) do
  local ok, err = pcall(slash, c)
  log[#log+1] = "slash '"..c.."': "..(ok and "ok" or ("ERR "..tostring(err)))
end
-- the window's own OnUpdate (tendril scheduler) must run without errors
do
  local okw, errw = pcall(function()
    local fr = _G.ShadowCoachFrame
    local fn = fr and fr.scripts and fr.scripts["OnUpdate"]
    if fn then fn(fr, 2); fn(fr, 2) end
  end)
  log[#log+1] = "WINDOW OnUpdate ok="..tostring(okw).." err="..tostring(errw)
end
-- combat log (1.4.1 test build): a resisted Pain must be forgotten so it gets recast
do
  local ev
  CombatLogGetCurrentEventInfo = function() return table.unpack(ev) end
  targetExists = true
  ns.OnCast(589)   -- we cast Shadow Word: Pain on the target
  local uk = ns.unitKey("target", "Creature-1")
  log[#log+1] = "CL before: ledger SWP="..tostring(ns.ledger[uk] and ns.ledger[uk].SWP ~= nil)
  ev = { 1, "SPELL_MISSED", false, "Player-1", "Me", 0, 0, "Creature-1", "Wolf", 0, 0, 589, "Shadow Word: Pain", 32, "RESIST" }
  ns.OnCombatLog()
  log[#log+1] = "CL after resist: ledger SWP="..tostring(ns.ledger[uk] and ns.ledger[uk].SWP ~= nil).." missAt="..tostring(ns.missAt[uk.."SWP"] ~= nil)
  ev = { 2, "SPELL_AURA_APPLIED", false, "Player-1", "Me", 0, 0, "Creature-1", "Wolf", 0, 0, 589, "Shadow Word: Pain", 32, "DEBUFF" }
  ns.OnCombatLog()
  log[#log+1] = "CL after applied: ledger SWP="..tostring(ns.ledger[uk] and ns.ledger[uk].SWP ~= nil)
  ev = { 3, "SPELL_AURA_REMOVED", false, "Player-1", "Me", 0, 0, "Creature-1", "Wolf", 0, 0, 589, "Shadow Word: Pain", 32, "DEBUFF" }
  ns.OnCombatLog()
  log[#log+1] = "CL after removed: ledger SWP="..tostring(ns.ledger[uk] and ns.ledger[uk].SWP ~= nil)
  ev = { 4, "SPELL_MISSED", false, "Player-9", "Other", 0, 0, "Creature-1", "Wolf", 0, 0, 589, "Shadow Word: Pain", 32, "RESIST" }
  ns.OnCast(589); ns.OnCombatLog()
  log[#log+1] = "CL other player's miss ignored: ledger SWP="..tostring(ns.ledger[uk] and ns.ledger[uk].SWP ~= nil)
end
-- out of range: the main icon fades
do
  targetExists = true; inCombat = true
  local old = IsSpellInRange
  IsSpellInRange = function() return 0 end
  run(2)
  local a1 = _G.ShadowCoachFrame.main.alpha
  local o1 = _G.ShadowCoachFrame.oor and _G.ShadowCoachFrame.oor.shown
  IsSpellInRange = function() return 1 end
  run(2)
  local a2 = _G.ShadowCoachFrame.main.alpha
  IsSpellInRange = old
  log[#log+1] = "RANGE label shown="..tostring(o1).." out="..tostring(a1).." labelAfterIn="..tostring(_G.ShadowCoachFrame.oor.shown).." in="..tostring(a2).." name="..tostring(_G.ShadowCoachFrame.name.text)
end
-- 1.5.1: Pain cast on a mob whose aura the client hides must stay "on the target" even though the aura was
-- readable on some OTHER mob earlier in the session
do
  ns.auraSeen.SWP = true
  targetAuras = {}; ns.ledger = {}; ns.auraSeenAt = {}; ns.auraFirstSeen = {}; targetExists = true; inCombat = true
  ns.OnCast(589)
  run(15)   -- 1.5 s later; the aura is still hidden
  local t = ns.state and ns.state.target
  log[#log+1] = "HIDDEN-AURA 1.5s after cast: swpExp="..tostring(t and t.swpExp ~= nil).." rec="..tostring(ns.recs[1] and ns.recs[1].key)
  run(60)
  t = ns.state and ns.state.target
  log[#log+1] = "HIDDEN-AURA 7.5s after cast: swpExp="..tostring(t and t.swpExp ~= nil).." rec="..tostring(ns.recs[1] and ns.recs[1].key)
end
-- 1.6.0: hidden GUIDs in a pack: Pain cast on mob A must still be known after switching to B and back
do
  local oldGUID, oldIsUnit = UnitGUID, UnitIsUnit
  UnitGUID = function(u) if u == "player" then return "Player-1" end; return nil end
  local tp = 1
  UnitIsUnit = function(a, b) if b == "target" then return a == "nameplate"..tp end; return a == b end
  plates = 3; targetExists = true; inCombat = true
  targetAuras = {}; ns.ledger = {}; ns.auraSeenAt = {}; ns.auraFirstSeen = {}
  local function sw(n) tp = n; ns.frame.scripts["OnEvent"](ns.frame, "PLAYER_TARGET_CHANGED"); run(3) end
  sw(1); ns.OnCast(589); run(2)
  sw(2); ns.OnCast(589); run(2)
  sw(3); run(2)
  local t3 = ns.state.target
  sw(1); run(2)
  local t1 = ns.state.target
  sw(2); run(2)
  local t2 = ns.state.target
  log[#log+1] = "PACK hidden-guid: mob1 swp="..tostring(t1 and t1.swpExp ~= nil).." mob2 swp="..tostring(t2 and t2.swpExp ~= nil).." mob3(uncast) swp="..tostring(t3 and t3.swpExp ~= nil)
  -- a new mob takes slot 1 -> must not inherit the record
  ns.frame.scripts["OnEvent"](ns.frame, "NAME_PLATE_UNIT_REMOVED", "nameplate1")
  ns.frame.scripts["OnEvent"](ns.frame, "NAME_PLATE_UNIT_ADDED", "nameplate1")
  sw(1); run(2)
  log[#log+1] = "PACK new mob in slot swp="..tostring(ns.state.target and ns.state.target.swpExp ~= nil)
  UnitGUID, UnitIsUnit = oldGUID, oldIsUnit
  plates = 0
end
-- 1.6.0: Fade only when someone nearby is fighting too
do
  grp = true; inCombat = true; threat = 3; targetExists = true
  ns.db.user = ns.db.user or {}; ns.db.user.fadeHelp = true; ns.db.fadeHelp = true; cds["Fade"] = nil
  ns.known.FADE = true
  local oldN, oldR = GetNumSubgroupMembers, UnitInRange
  GetNumSubgroupMembers = function() return 1 end
  local old2 = UnitExists
  UnitExists = function(u) if u == "party1" then return true end; return old2(u) end
  UnitIsUnit = UnitIsUnit or function(a, b) return a == b end
  UnitInRange = function() return false end
  run(3)
  local far = ns.recs[1] and ns.recs[1].key
  UnitInRange = function() return true end
  run(3)
  local near = ns.recs[1] and ns.recs[1].key
  ns.db.fadeMinNear = 0; UnitInRange = function() return false end; run(3)
  local legacy = ns.recs[1] and ns.recs[1].key
  ns.db.fadeMinNear = 1
  log[#log+1] = "FADE far="..tostring(far).." near="..tostring(near).." legacy0="..tostring(legacy)
  GetNumSubgroupMembers, UnitInRange, UnitExists = oldN, oldR, old2
  grp = false; threat = 0; ns.db.user.fadeHelp = nil
end
-- 1.6.1: Fortitude reminder: exact aura, reworded aura, our own cast record, and genuinely missing
do
  local function missing()
    run(25)
    local m = ns.state and ns.state.buffMissing
    return (m and m[1] and m[1].key) or "none"
  end
  targetExists = false; inCombat = false; grp = false
  ns.known.FORT = true; ns.db.buffReminders = true; ns.db.user = ns.db.user or {}; ns.db.user.buffReminders = true
  local saved = playerAuras
  playerAuras = { {name="Shadowform", expire=0}, {name="Power Word: Fortitude", expire=0} }
  local a = missing()
  playerAuras = { {name="Shadowform", expire=0}, {name="Fortitude (Rank 5)", expire=0} }
  local b = missing()
  playerAuras = { {name="Shadowform", expire=0} }
  local c = missing()
  ns.OnCast(1243)
  local d = missing()
  ns.buffCast = {}
  local e2 = missing()
  log[#log+1] = "FORT exact="..a.." reworded="..b.." absent="..c.." afterCast="..d.." recordCleared="..e2
  playerAuras = saved
  targetExists = true
end
-- world map open: window must hide, and come back when it closes
do
  _G.WorldMapFrame = { IsShown = function() return true end }
  local okm, errm = pcall(ns.Tick)
  local hid = _G.ShadowCoachFrame and not _G.ShadowCoachFrame:IsShown()
  _G.WorldMapFrame = { IsShown = function() return false end }
  local okm2 = pcall(ns.Tick)
  local back = _G.ShadowCoachFrame and _G.ShadowCoachFrame:IsShown()
  log[#log+1] = "MAP hide ok="..tostring(okm and okm2).." hidden="..tostring(hid).." restored="..tostring(back)
  _G.WorldMapFrame = nil
end
log[#log+1] = "errors: "..#ns.errors..(ns.errors[1] and (" "..ns.errors[1]) or "")
-- glow state on buttons
local cnt = 0
for _, w in ipairs(frames) do if w.level ~= nil and w.shown then cnt = cnt + 1 end end
log[#log+1] = "visible glows now: "..cnt
return table.concat(log, "\n").."\n--- chat ---\n"..table.concat(printed, "\n")
''')
print(out)
