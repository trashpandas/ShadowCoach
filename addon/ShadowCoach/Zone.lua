-- ShadowCoach: Shadow Word: Death "kill zone" (works behind the scenes, no extra UI).
--
-- WoW Forever hides enemy health from addons in combat ("secret" values): Lua code cannot
-- read it or compare it. The game does let a STATUS BAR be fed secret numbers, so the
-- comparison is done by the bar and we never read the result back:
--   * A "gate" is a clipping window with a very long invisible bar inside it. The bar's range
--     is 0..currentHealth (hidden) and its value is the damage Shadow Word: Death is sure to
--     do (tooltip damage minus a safety margin). The bar is FULL only when the enemy's health
--     is at or below that damage. Whatever is hung on the END of the bar sits inside the
--     window when the bar is full and is pushed far outside (and clipped away) when not.
--   * Two things hang on a gate: (1) a cover over the window's main icon area that turns the
--     main icon into Shadow Word: Death, and (2) a gold glow on the Shadow Word: Death
--     button of your action bar.
-- The same idea is used by the addon "Shadowpriest: Execute" (MIT, by goerkel); this
-- version is written from scratch. Everything here only DRAWS.
local ADDON, ns = ...
local C = ns.C
local Z = {}
ns.Zone = Z

local WHITE = "Interface\\Buttons\\WHITE8X8"
local BAR_LEN = 10000
local GOLD = { 1, 0.85, 0.1 }
local SWD_ICON = "Interface\\Icons\\Spell_Shadow_DeathPact"

-- A status bar with no visible fill; only its fill edge position matters.
local function invisibleBar(parent)
  local b = CreateFrame("StatusBar", nil, parent)
  b:SetStatusBarTexture(WHITE)
  b:SetStatusBarColor(0, 0, 0, 0)
  b:SetMinMaxValues(0, 1)
  b:SetValue(0)
  return b
end

-- Four edge textures forming a rectangle outline.
local function edges(parent, layer, th, r, g, b, a)
  local e = {}
  for i = 1, 4 do
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, a or 1)
    e[i] = t
  end
  e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(th)
  e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(th)
  e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(th)
  e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(th)
  return e
end

-- Create a "gate": a clipping window holding a very long invisible bar whose value is compared with
-- the target's hidden health by the game. A holder frame hangs on the end of the bar's fill and is
-- only visible inside the window when health is at or below the safe damage.
local function newGate(parent, w, h)
  local g = { w = w, h = h }
  g.window = CreateFrame("Frame", nil, parent or UIParent)
  g.window:SetSize(w, h)
  if g.window.SetClipsChildren then g.window:SetClipsChildren(true) end
  g.bar = invisibleBar(g.window)
  g.bar:SetPoint("TOPRIGHT", g.window, "TOPRIGHT")
  g.bar:SetPoint("BOTTOMRIGHT", g.window, "BOTTOMRIGHT")
  g.bar:SetWidth(BAR_LEN)
  g.fill = g.bar:GetStatusBarTexture()
  g.holder = CreateFrame("Frame", nil, g.bar)
  g.holder:SetPoint("TOPRIGHT", g.fill, "TOPRIGHT")
  g.holder:SetPoint("BOTTOMRIGHT", g.fill, "BOTTOMRIGHT")
  g.holder:SetWidth(w)
  g.window:Hide()
  local ag = g.holder:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1); a:SetToAlpha(0.6); a:SetDuration(0.4)
  g.pulse = ag
  return g
end

-- Feed a gate: range 0..health (may be hidden) and value = safe damage (plain number).
local function feed(g, health, safe)
  g.bar:SetMinMaxValues(0, health)   -- health may be a hidden value: only the bar sees it
  g.bar:SetValue(safe)               -- plain number
end

-- Show or hide a gate's window and start/stop its pulse.
local function setGate(g, on)
  if on then
    if not g.window:IsShown() then g.window:Show() end
    if not g.pulse:IsPlaying() then g.pulse:Play() end
  else
    if g.window:IsShown() then g.window:Hide() end
    g.pulse:Stop()
  end
end

---------------------------------------------------------------------------
-- Cover over the main icon area of the ShadowCoach window
---------------------------------------------------------------------------
local M

-- Build the gate that covers the ShadowCoach window's main icon area with a Shadow Word: Death panel.
function Z.AttachWindow(f)
  M = newGate(f, 296, 66)
  M.window:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -28)
  M.window:SetFrameStrata(f:GetFrameStrata())
  local lv = f:GetFrameLevel()
  M.window:SetFrameLevel((type(lv) == "number" and lv or 1) + 8)
  M.bg = M.holder:CreateTexture(nil, "BACKGROUND")
  M.bg:SetAllPoints(M.holder)
  M.bg:SetTexture(WHITE)
  M.bg:SetVertexColor(0.06, 0.03, 0.12, 1)
  M.edge = edges(M.holder, "BORDER", 2, GOLD[1], GOLD[2], GOLD[3], 1)
  M.icon = M.holder:CreateTexture(nil, "ARTWORK")
  M.icon:SetSize(56, 56)
  M.icon:SetPoint("LEFT", M.holder, "LEFT", 4, 0)
  M.icon:SetTexture(SWD_ICON)
  M.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  M.iconEdge = edges(M.holder, "OVERLAY", 2, GOLD[1], GOLD[2], GOLD[3], 1)
  M.iconEdge[1]:ClearAllPoints(); M.iconEdge[2]:ClearAllPoints(); M.iconEdge[3]:ClearAllPoints(); M.iconEdge[4]:ClearAllPoints()
  M.iconEdge[1]:SetPoint("TOPLEFT", M.icon, "TOPLEFT", -2, 2); M.iconEdge[1]:SetPoint("TOPRIGHT", M.icon, "TOPRIGHT", 2, 2)
  M.iconEdge[2]:SetPoint("BOTTOMLEFT", M.icon, "BOTTOMLEFT", -2, -2); M.iconEdge[2]:SetPoint("BOTTOMRIGHT", M.icon, "BOTTOMRIGHT", 2, -2)
  M.iconEdge[3]:SetPoint("TOPLEFT", M.icon, "TOPLEFT", -2, 2); M.iconEdge[3]:SetPoint("BOTTOMLEFT", M.icon, "BOTTOMLEFT", -2, -2)
  M.iconEdge[4]:SetPoint("TOPRIGHT", M.icon, "TOPRIGHT", 2, 2); M.iconEdge[4]:SetPoint("BOTTOMRIGHT", M.icon, "BOTTOMRIGHT", 2, -2)
  M.title = M.holder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  M.title:SetPoint("TOPLEFT", M.icon, "TOPRIGHT", 12, -4)
  M.title:SetJustifyH("LEFT")
  M.title:SetWidth(222)
  M.sub = M.holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  M.sub:SetPoint("TOPLEFT", M.title, "BOTTOMLEFT", 0, -6)
  M.sub:SetJustifyH("LEFT")
  M.sub:SetWidth(222)
  M.sub:SetText("It will finish the target: cast it now.")
  M.shownKey = nil
end

---------------------------------------------------------------------------
-- Action bar glow gates
---------------------------------------------------------------------------
local btnGates = {}

-- Get (or create) the gold glow gate for one Shadow Word: Death action button.
local function gateFor(btn)
  local g = btnGates[btn]
  if g then return g end
  g = newGate(UIParent, 50, 50)
  g.window:ClearAllPoints()
  g.window:SetPoint("TOPLEFT", btn, "TOPLEFT", -5, 5)
  g.window:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 5, -5)
  g.window:SetFrameStrata("DIALOG")
  g.window:SetFrameLevel(101)
  local w, h = btn:GetWidth(), btn:GetHeight()
  if C.issecret(w) or type(w) ~= "number" or w <= 0 then w = 40 end
  g.holder:SetWidth(w + 10)
  g.fillTex = g.holder:CreateTexture(nil, "OVERLAY")
  g.fillTex:SetTexture(WHITE)
  g.fillTex:SetAllPoints(g.holder)
  g.fillTex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.28)
  g.edge = edges(g.holder, "OVERLAY", ns.db and ns.db.glowThickness or 4, GOLD[1], GOLD[2], GOLD[3], 1)
  btnGates[btn] = g
  return g
end

---------------------------------------------------------------------------
-- Update (called every tick from Display.Update)
---------------------------------------------------------------------------
function Z.HideAll()
  if M then setGate(M, false) end
  for _, g in pairs(btnGates) do setGate(g, false) end
end

-- Every tick: if Shadow Word: Death is learned, off cooldown and its damage (minus the safety margin)
-- is at least the target's health, the gates show it. The Lua code never reads or compares the hidden
-- health itself.
function Z.Update(s)
  local db = ns.db
  if not (db and db.killZone ~= false and ns.known.SWD and db.useDeath and s and s.targetValid and s.swdDmg
      and UnitExists("target") and not UnitIsDead("target")) then
    Z.HideAll(); Z.state = "off"; return
  end
  local safe = s.swdDmg * (1 - (db.deathSafety or 0.10))
  local ok, hp, mx = pcall(function() return UnitHealth("target"), UnitHealthMax("target") end)
  if not ok or hp == nil or mx == nil then Z.HideAll(); Z.state = "no health api"; return end
  if not C.issecret(mx) and type(mx) == "number" and mx <= 100 then
    Z.HideAll(); Z.state = "percent only"; return    -- hit points unavailable: cannot compare
  end
  Z.state = C.issecret(mx) and "ok (health hidden, bars compare it)" or "ok (health readable)"
  local ready = s.cdEnd and (s.cdEnd.SWD or 0) <= GetTime() + 0.3

  -- 1. cover over the window's main icon
  if M and db.icon then
    pcall(feed, M, hp, safe)
    local key = ns.Display.KeyFor and ns.Display.KeyFor("SWD")
    local txt = "|cffffd23cShadow Word: Death|r" .. (key and ("  |cffb98cff[" .. key .. "]|r") or "")
    if M.shownKey ~= txt then M.shownKey = txt; M.title:SetText(txt) end
    setGate(M, ready)
  elseif M then
    setGate(M, false)
  end

  -- 2. gold glow on the Shadow Word: Death action button(s)
  local list = ns.Display.ButtonsFor and ns.Display.ButtonsFor(ns.Spells.SWD.name)
  local seen = {}
  if list and db.glow then
    for _, btn in ipairs(list) do
      local g = gateFor(btn)
      seen[g] = true
      pcall(feed, g, hp, safe)
      setGate(g, ready)
    end
  end
  for _, g in pairs(btnGates) do
    if not seen[g] then setGate(g, false) end
  end
end
