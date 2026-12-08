-- ShadowCoach: display layer.
-- Draws a glow on the action button that holds the recommended spell, and a
-- floating helper window. These are plain, non-secure frames: they only DRAW.
-- Nothing here casts a spell, targets a unit, or presses a button for you.
-- Supports ElvUI, Bartender4, Dominos and the default Blizzard bars.
local ADDON, ns = ...
local C = ns.C
local D = {}
ns.Display = D

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local WHITE = "Interface\\Buttons\\WHITE8X8"

---------------------------------------------------------------------------
-- Finding action buttons
---------------------------------------------------------------------------
local bySpell = {}      -- spell name -> { button, ... }
local dirty = true
local scanAt = 0
local genericAt = -100
local genericButtons = {}

-- Bar addons we know the button names of. Anything else is found by the
-- generic scan (it looks for any button that behaves like an action button).
D.BarAddons = {
  { id = "elvui",      label = "ElvUI",      addon = "ElvUI" },
  { id = "bartender4", label = "Bartender4", addon = "Bartender4" },
  { id = "dominos",    label = "Dominos",    addon = "Dominos" },
  { id = "blizzard",   label = "Default Blizzard bars" },
}
-- Other popular UI suites/bar addons: found by the generic scan.
D.OtherBarAddons = { "NDui", "Tukui", "SpartanUI", "Neuron", "LUI", "AzeriteUI", "ConsolePort" }

-- Global frame names of the action buttons for a bar addon id (blizzard, elvui, bartender4, dominos;
-- "auto" includes all).
local function namesFor(id)
  local out = {}
  local function add(fmt, from, to)
    for i = from, to do out[#out + 1] = string.format(fmt, i) end
  end
  if id == "blizzard" or id == "auto" then
    add("ActionButton%d", 1, 12)
    add("MultiBarBottomLeftButton%d", 1, 12)
    add("MultiBarBottomRightButton%d", 1, 12)
    add("MultiBarRightButton%d", 1, 12)
    add("MultiBarLeftButton%d", 1, 12)
    add("MultiBar5Button%d", 1, 12)
    add("MultiBar6Button%d", 1, 12)
    add("MultiBar7Button%d", 1, 12)
  end
  if id == "elvui" or id == "auto" then
    for bar = 1, 15 do
      for i = 1, 12 do out[#out + 1] = "ElvUI_Bar" .. bar .. "Button" .. i end
    end
  end
  if id == "bartender4" or id == "auto" then add("BT4Button%d", 1, 180) end
  if id == "dominos" or id == "auto" then add("DominosActionButton%d", 1, 168) end
  return out
end

local nameCache = {}

-- Which spell an action button holds. Uses the button's own spell id (LibActionButton), then the
-- action slot, so macros and ranks still match by name.
local function buttonSpellName(btn)
  -- LibActionButton buttons (ElvUI / Bartender4) know their own spell
  local st = btn._state_type
  if btn.GetSpellId and (st == nil or st == "action" or st == "spell") then
    local ok, id = pcall(btn.GetSpellId, btn)
    if ok and id and not C.issecret(id) then
      local n = C.SpellName(id)
      if n then return n end
    end
  end
  if st and st ~= "action" then return nil end
  local action = btn._state_action or btn.action
  if not action and btn.GetAttribute then
    local ok, a = pcall(btn.GetAttribute, btn, "action")
    if ok then action = a end
  end
  if type(action) == "number" and not C.issecret(action) and HasAction and HasAction(action) then
    local typ, id = GetActionInfo(action)
    if C.issecret(typ) or C.issecret(id) then return nil end
    if typ == "spell" and type(id) == "number" then
      return C.SpellName(id)
    elseif typ == "macro" and GetMacroSpell then
      local sid = GetMacroSpell(id)
      if type(sid) == "number" then return C.SpellName(sid) end
      if type(sid) == "string" then return sid end
    end
  end
  return nil
end

-- Heuristic used by the generic scan: does this frame behave like an action button?
local function looksLikeActionButton(f)
  if not f.IsObjectType or not f:IsObjectType("Button") then return false end
  if f.GetSpellId then return true end
  if type(f._state_action) == "number" then return true end
  if type(f.action) == "number" then return true end
  return false
end

-- Walk all frames to find action buttons of bar addons we do not know by name (NDui, Tukui, ...).
-- Bounded to 60000 frames.
local function genericScan()
  local out = {}
  local f = EnumerateFrames and EnumerateFrames()
  local n = 0
  while f do
    n = n + 1
    if n > 60000 then break end
    local ok, hit = pcall(looksLikeActionButton, f)
    if ok and hit then out[#out + 1] = f end
    f = EnumerateFrames(f)
  end
  return out
end

-- Rebuild the table spell name -> list of visible action buttons. Runs when dirty or every few
-- seconds.
local function rescan()
  bySpell = {}
  local id = ns.db.barAddon or "auto"
  local names = nameCache[id]
  if not names then names = namesFor(id); nameCache[id] = names end
  local seen = {}
  local function consider(btn)
    if seen[btn] or not btn.IsVisible then return end
    seen[btn] = true
    local sn = buttonSpellName(btn)
    if sn then
      local list = bySpell[sn]
      if not list then list = {}; bySpell[sn] = list end
      list[#list + 1] = btn
    end
  end
  for _, name in ipairs(names) do
    local btn = _G[name]
    if btn then consider(btn) end
  end
  -- stance bar (Shadowform lives here on most setups)
  for i = 1, 10 do
    for _, fmt in ipairs({ "StanceButton%d", "ElvUI_StanceBarButton%d", "BT4StanceButton%d",
                           "DominosStanceButton%d", "PetActionButton%d_unused" }) do
      local btn = _G[string.format(fmt, i)]
      if btn and not seen[btn] then
        seen[btn] = true
        local sn
        if GetShapeshiftFormInfo then
          local ok, _, _, _, sid = pcall(GetShapeshiftFormInfo, i)
          if ok and type(sid) == "number" then sn = C.SpellName(sid) end
        end
        if not sn and i == 1 and ns.known and ns.known.SF then sn = ns.Spells.SF.name end
        if sn then
          local list = bySpell[sn]
          if not list then list = {}; bySpell[sn] = list end
          list[#list + 1] = btn
        end
      end
    end
  end
  if id == "auto" or id == "other" then
    if GetTime() - genericAt > 3 then
      genericAt = GetTime()
      genericButtons = genericScan()
    end
    for _, btn in ipairs(genericButtons) do consider(btn) end
  end
  dirty = false
  scanAt = GetTime()
end

-- Force a rescan of the action bars (used by the setup wizard).
function D.Rescan() rescan() end

-- keybind text of the first visible button holding this spell
function D.KeyFor(key)
  local def = key and ns.Spells[key]
  local list = def and bySpell[def.name]
  if not list then return nil end
  for _, btn in ipairs(list) do
    if btn:IsVisible() then
      local hk = btn.HotKey or btn.hotkey
      if not hk and btn.GetName and btn:GetName() then hk = _G[btn:GetName() .. "HotKey"] end
      if hk and type(hk) ~= "function" and hk.GetText then
        local ok, t = pcall(hk.GetText, hk)
        if ok and C.str(t) and t ~= "" and t ~= RANGE_INDICATOR and t ~= "\226\128\162" then
          return t
        end
      end
    end
  end
  return nil
end

-- Ask for a rescan and a refresh on the next update.
function D.MarkDirty() dirty = true end
-- List of action buttons currently holding the named spell (used by Zone for the Shadow Word: Death
-- glow).
function D.ButtonsFor(spellName) return bySpell[spellName] end

-- Number of buttons found per spell, for /spc diag and the wizard.
function D.Counts()
  local out = {}
  for _, key in ipairs(ns.SpellOrder) do
    local list = bySpell[ns.Spells[key].name]
    out[key] = list and #list or 0
  end
  return out
end

---------------------------------------------------------------------------
-- Small drawing helpers
---------------------------------------------------------------------------
-- Four solid lines around a frame. Returns the table of textures.
local function makeBorder(parent, layer, thickness, outset)
  local e = {}
  for i = 1, 4 do
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    e[i] = t
  end
  local th, o = thickness, outset or 0
  e[1]:SetPoint("TOPLEFT", parent, "TOPLEFT", -o, o)
  e[1]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", o, o)
  e[1]:SetHeight(th)
  e[2]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", -o, -o)
  e[2]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", o, -o)
  e[2]:SetHeight(th)
  e[3]:SetPoint("TOPLEFT", parent, "TOPLEFT", -o, o)
  e[3]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", -o, -o)
  e[3]:SetWidth(th)
  e[4]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", o, o)
  e[4]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", o, -o)
  e[4]:SetWidth(th)
  return e
end

-- Set the colour of the four edge textures of a border made by makeBorder.
local function colorBorder(e, r, g, b, a)
  for i = 1, 4 do e[i]:SetVertexColor(r, g, b, a or 1) end
end

---------------------------------------------------------------------------
-- Action bar glow (own frames; they never touch the buttons' secure state)
---------------------------------------------------------------------------
local glows = {}
local GOLD = { 1, 0.85, 0.1 }
local BLUE = { 0.4, 0.75, 1 }

-- Get (or lazily create) the glow frame for a button. Glows are our own frames anchored to the button;
-- they never touch the button itself.
local function getGlow(btn)
  local g = glows[btn]
  if g then return g end
  g = CreateFrame("Frame", nil, UIParent)
  g:SetFrameStrata("DIALOG")
  g:SetFrameLevel(100)
  g:EnableMouse(false)
  g:SetAllPoints(btn)

  g.fill = g:CreateTexture(nil, "OVERLAY")
  g.fill:SetTexture(WHITE)
  g.fill:SetAllPoints(g)

  g.outer = g:CreateTexture(nil, "OVERLAY")
  g.outer:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  g.outer:SetBlendMode("ADD")
  g.outer:SetPoint("CENTER", g, "CENTER", 0, 0)

  g.border = makeBorder(g, "OVERLAY", 4, 0)

  local ag = g:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1)
  a:SetToAlpha(0.45)
  a:SetDuration(0.4)
  g.pulse = ag
  g:Hide()
  glows[btn] = g
  return g
end

-- Show the glow on a button. level 1 = gold, pulsing (cast this now); level 2 = faint blue (comes
-- next).
local function showGlow(btn, level)
  local g = getGlow(btn)
  local th = ns.db.glowThickness or 4
  local key = level * 100 + th
  if g.key == key then
    if not g:IsShown() then g:Show() end
    return
  end
  g.key = key
  g.level = level
  local w, h = btn:GetWidth(), btn:GetHeight()
  if C.issecret(w) or type(w) ~= "number" or w <= 0 then w, h = 40, 40 end
  local col = (level == 1) and GOLD or BLUE
  local t = (level == 1) and th or math.max(2, th - 2)
  -- re-anchor the 4 edges for the chosen thickness
  g.border[1]:SetHeight(t); g.border[2]:SetHeight(t)
  g.border[3]:SetWidth(t);  g.border[4]:SetWidth(t)
  colorBorder(g.border, col[1], col[2], col[3], 1)
  g.fill:SetVertexColor(col[1], col[2], col[3], (level == 1) and 0.28 or 0.12)
  g.outer:SetSize(w * 2.3, h * 2.3)
  g.outer:SetVertexColor(col[1], col[2], col[3], (level == 1) and 1 or 0.5)
  if level == 1 then
    g:SetAlpha(1)
    g.pulse:Play()
  else
    g.pulse:Stop()
    g:SetAlpha(0.8)
  end
  g:Show()
end

-- Hide one glow frame and stop its pulse.
local function hideGlow(g)
  if g.level then
    g.level, g.key = nil, nil
    g.pulse:Stop()
    g:Hide()
  end
end

-- Hide every glow (used when the map is open or there is nothing to suggest).
local function hideAllGlows()
  for _, g in pairs(glows) do hideGlow(g) end
end

-- Flash the glow for a spell for 4 seconds so the player can check it lines up (Test glow button).
function D.Test(key)
  D.testKey = key
  D.testUntil = GetTime() + 4
  D.MarkDirty()
end

-- Glow the buttons for the current (gold) and next (blue) recommendation and clear all others.
local function applyGlows(key1, key2, key3)
  local want = {}
  local function mark(key, level)
    local def = key and ns.Spells[key]
    if not def then return end
    local list = bySpell[def.name]
    if not list then return end
    for _, btn in ipairs(list) do
      if btn:IsVisible() and (not want[btn] or level < want[btn]) then want[btn] = level end
    end
  end
  if ns.db.glowNext and key2 and key2 ~= key1 then mark(key2, 2) end
  mark(key1, 1)
  if key3 then mark(key3, 1) end
  for btn, g in pairs(glows) do
    if not want[btn] then hideGlow(g) end
  end
  for btn, level in pairs(want) do showGlow(btn, level) end
end

---------------------------------------------------------------------------
-- Floating helper window
---------------------------------------------------------------------------
local f

local iconCache = {}
-- Spell icon texture for a spell key, cached.
local function iconFor(key)
  if not key then return FALLBACK_ICON end
  local c = iconCache[key]
  if c then return c end
  local def = ns.Spells[key]
  local _, icon = C.SpellInfo(def.name)
  if icon then iconCache[key] = icon; return icon end
  return FALLBACK_ICON
end

-- Remember where the player dragged the window.
local function savePoint()
  local p, _, rp, x, y = f:GetPoint()
  ns.db.point = { p, "UIParent", rp, x, y }
end

local PURPLE = { 0.62, 0.32, 0.95 }

-- Update the Auto/Single/Cleave button text on the window.
function D.UpdateModeLabel(effective)
  if not f then return end
  local m = ns.db.mode
  local txt
  if m == "auto" then
    txt = "Auto: " .. ((effective == "cleave") and "Cleave" or "Single")
  else
    txt = (m == "cleave") and "Cleave" or "Single"
  end
  if f.modeText ~= txt then
    f.modeText = txt
    f.mode.label:SetText(txt)
  end
end

-- Show or hide the centred Shadowform ON/OFF badge under the window.
function D.UpdateShadowform(s)
  if not f or not f.sf then return end
  local sf = f.sf
  if not (ns.known.SF and ns.db.icon) then sf:Hide(); return end
  local st = s.shadowform
  if sf.state ~= st then
    sf.state = st
    if st == true then
      sf.label:SetText("Shadowform: |cff55ff55ON|r")
      colorBorder(sf.edge, 0.2, 0.7, 0.2, 1)
      sf.pulse:Stop(); sf:SetAlpha(1)
    elseif st == false then
      sf.label:SetText("Shadowform: |cffff4040OFF|r")
      colorBorder(sf.edge, 1, 0.8, 0.1, 1)
      sf.pulse:Play()
    else
      sf.label:SetText("Shadowform: |cff999999?|r")
      colorBorder(sf.edge, 0.4, 0.4, 0.4, 1)
      sf.pulse:Stop(); sf:SetAlpha(1)
    end
  end
  sf:Show()
end

-- Apply saved settings to the window: scale, lock, shown or hidden, glow on/off.
function D.ApplyOptions()
  if not f then return end
  local db = ns.db
  f:SetScale(db.scale or 1)
  f:SetMovable(not db.locked)
  D.UpdateModeLabel()
  if db.enabled and db.icon then f:Show() else f:Hide() end
  if not db.glow then hideAllGlows() end
end

-- Rare tendril "writhe": every 4-15 minutes one or two corners stretch, drift and settle.
local function scheduleWrithe(now)
  D.nextWrithe = now + 240 + math.random() * 660
end

-- Play the rare tentacle animation (all corners when `all` is true, otherwise one or two at random)
-- and flare the eye.
function D.Writhe(all)
  if not f or not f.tendrils then return end
  local pick = {}
  if all then
    for i = 1, 4 do pick[i] = true end
  else
    pick[math.random(1, 4)] = true
    if math.random() < 0.5 then pick[math.random(1, 4)] = true end
  end
  for _, t in ipairs(f.tendrils) do
    if pick[t.corner] and t.writhe and not t.writhe:IsPlaying() then t.writhe:Play() end
  end
  if f.eyeFlash and not f.eyeFlash:IsPlaying() then f.eyeFlash:Play() end
end

-- Build the floating window: border art, tendrils, header, icons, text lines, mode button and
-- Shadowform badge. Called once on login.
function D.Create()
  if f then return end
  local db = ns.db
  f = CreateFrame("Frame", "ShadowCoachFrame", UIParent)
  f:SetSize(312, 146)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  local p = db.point or ns.Defaults.point
  f:SetPoint(p[1], UIParent, p[3], p[4], p[5])

  -- background: near-black violet
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetTexture(WHITE)
  f.bg:SetVertexColor(0.04, 0.02, 0.09, 0.9)

  -- themed border: a hairline frame, plus living "void tendrils" that creep in from
  -- the four corners and a watching eye on top. Art is in the Media folder.
  f.borderOuter = makeBorder(f, "BORDER", 1, 0)
  colorBorder(f.borderOuter, PURPLE[1], PURPLE[2], PURPLE[3], 0.55)
  f.borderInner = makeBorder(f, "BORDER", 1, -2)
  colorBorder(f.borderInner, 0.25, 0.1, 0.45, 1)
  f.tendrils = {}
  local MEDIA = "Interface\\AddOns\\ShadowCoach\\Media\\"
  local CORNER_SIZE, OVER = 96, 20
  local corners = {
    { "TOPLEFT",     -OVER,  OVER, 0, 1, 0, 1 },
    { "TOPRIGHT",     OVER,  OVER, 1, 0, 0, 1 },
    { "BOTTOMLEFT",  -OVER, -OVER, 0, 1, 1, 0 },
    { "BOTTOMRIGHT",  OVER, -OVER, 1, 0, 1, 0 },
  }
  local PIECES = { "VoidTentA.tga", "VoidTentB.tga", "VoidTentC.tga" }
  -- Each corner has three tentacles (two along the edges, one curling inward). Each one is its
  -- own texture so it can move on its own during the rare "writhe" effect.
  for i, c in ipairs(corners) do
    for j, file in ipairs(PIECES) do
      local t = f:CreateTexture(nil, "OVERLAY")
      t:SetTexture(MEDIA .. file)
      t:SetSize(CORNER_SIZE, CORNER_SIZE)
      t:SetPoint(c[1], f, c[1], c[2], c[3])
      t:SetTexCoord(c[4], c[5], c[6], c[7])
      t.corner, t.piece = i, j
      f.tendrils[#f.tendrils + 1] = t
      -- constant, very gentle breathing (alpha only)
      local ag = t:CreateAnimationGroup()
      ag:SetLooping("BOUNCE")
      local a = ag:CreateAnimation("Alpha")
      a:SetFromAlpha(1); a:SetToAlpha(0.7)
      a:SetDuration(2.2 + i * 0.5 + j * 0.3)
      if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
      ag:Play()
      -- the rare writhe: the tentacle stretches out from the corner, drifts, and settles back
      local w = t:CreateAnimationGroup()
      local sx = (c[2] < 0) and 1 or -1
      local sy = (c[3] > 0) and -1 or 1
      local grow = w:CreateAnimation("Scale")
      if grow.SetScaleFrom then grow:SetScaleFrom(1, 1); grow:SetScaleTo(1.22, 1.22) else grow:SetScale(1.22, 1.22) end
      grow:SetDuration(0.9 + 0.25 * j); grow:SetOrder(1)
      if grow.SetSmoothing then grow:SetSmoothing("IN_OUT") end
      if grow.SetOrigin then grow:SetOrigin(c[1], 0, 0) end
      local drift = w:CreateAnimation("Translation")
      drift:SetOffset(sx * 5 * j, sy * 4 * j)
      drift:SetDuration(0.9 + 0.25 * j); drift:SetOrder(1)
      local back = w:CreateAnimation("Scale")
      if back.SetScaleFrom then back:SetScaleFrom(1, 1); back:SetScaleTo(1 / 1.22, 1 / 1.22) else back:SetScale(1 / 1.22, 1 / 1.22) end
      back:SetDuration(1.3 + 0.3 * j); back:SetOrder(2)
      if back.SetSmoothing then back:SetSmoothing("IN_OUT") end
      if back.SetOrigin then back:SetOrigin(c[1], 0, 0) end
      local ret = w:CreateAnimation("Translation")
      ret:SetOffset(-sx * 5 * j, -sy * 4 * j)
      ret:SetDuration(1.3 + 0.3 * j); ret:SetOrder(2)
      t.writhe = w
    end
  end
  f.eye = f:CreateTexture(nil, "OVERLAY")
  f.eye:SetTexture(MEDIA .. "VoidTop.tga")
  f.eye:SetSize(112, 28)
  f.eye:SetPoint("BOTTOM", f, "TOP", 0, -9)
  f.studs = {}
  do -- the eye flares whenever the tendrils writhe
    local eg = f.eye:CreateAnimationGroup()
    eg:SetLooping("NONE")
    local e1 = eg:CreateAnimation("Alpha")
    e1:SetFromAlpha(1); e1:SetToAlpha(0.35); e1:SetDuration(0.4); e1:SetOrder(1)
    local e2 = eg:CreateAnimation("Alpha")
    e2:SetFromAlpha(0.35); e2:SetToAlpha(1); e2:SetDuration(0.8); e2:SetOrder(2)
    f.eyeFlash = eg
  end
  f:SetScript("OnUpdate", function(self, elapsed)
    self.fxAcc = (self.fxAcc or 0) + elapsed
    if self.fxAcc < 1 then return end
    self.fxAcc = 0
    local now = GetTime()
    if not D.nextWrithe then scheduleWrithe(now) return end
    if now >= D.nextWrithe then
      scheduleWrithe(now)
      if ns.db and ns.db.tendrilFx ~= false then D.Writhe(false) end
    end
  end)

  -- header strip with Shadowform icons
  f.header = f:CreateTexture(nil, "ARTWORK")
  f.header:SetTexture(WHITE)
  f.header:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
  f.header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -3)
  f.header:SetHeight(22)
  f.header:SetVertexColor(0.22, 0.07, 0.38, 1)

  f.hIcon = f:CreateTexture(nil, "OVERLAY")
  f.hIcon:SetSize(16, 16)
  f.hIcon:SetPoint("TOPLEFT", 8, -6)
  f.hIcon:SetTexture("Interface\\Icons\\Spell_Shadow_Shadowform")
  f.hIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("LEFT", f.hIcon, "RIGHT", 6, 0)
  f.title:SetText("|cffc9a2ffSHADOW COACH|r")
  f.title:SetWidth(120)
  f.title:SetJustifyH("LEFT")

  -- mode toggle
  f.mode = CreateFrame("Button", nil, f)
  f.mode:SetSize(92, 16)
  f.mode:SetPoint("TOPRIGHT", -8, -6)
  f.mode.bg = f.mode:CreateTexture(nil, "BACKGROUND")
  f.mode.bg:SetAllPoints()
  f.mode.bg:SetTexture(WHITE)
  f.mode.bg:SetVertexColor(0.12, 0.03, 0.22, 1)
  f.mode.edge = makeBorder(f.mode, "BORDER", 1, 0)
  colorBorder(f.mode.edge, PURPLE[1], PURPLE[2], PURPLE[3], 1)
  f.mode.label = f.mode:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.mode.label:SetAllPoints()
  f.mode.label:SetText("Single")
  f.mode:SetScript("OnClick", function()
    local order = { auto = "single", single = "cleave", cleave = "auto" }
    ns.SetMode(order[ns.db.mode] or "auto")
  end)
  f.mode:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Click: Auto > Single > Cleave\nAuto switches to Cleave when several enemies fight you")
    GameTooltip:Show()
  end)
  f.mode:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- setup button
  f.setup = CreateFrame("Button", nil, f)
  f.setup:SetSize(46, 16)
  f.setup:SetPoint("RIGHT", f.mode, "LEFT", -6, 0)
  f.setup.bg = f.setup:CreateTexture(nil, "BACKGROUND")
  f.setup.bg:SetAllPoints()
  f.setup.bg:SetTexture(WHITE)
  f.setup.bg:SetVertexColor(0.12, 0.03, 0.22, 1)
  f.setup.edge = makeBorder(f.setup, "BORDER", 1, 0)
  colorBorder(f.setup.edge, PURPLE[1], PURPLE[2], PURPLE[3], 1)
  f.setup.label = f.setup:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.setup.label:SetAllPoints()
  f.setup.label:SetText("Setup")
  f.setup:SetScript("OnClick", function() ns.Setup.Show() end)

  -- main (press now) icon with a gold frame
  f.main = CreateFrame("Frame", nil, f)
  f.main:SetSize(56, 56)
  f.main:SetPoint("TOPLEFT", 12, -32)
  f.mainEdge = makeBorder(f.main, "OVERLAY", 2, 2)
  colorBorder(f.mainEdge, GOLD[1], GOLD[2], GOLD[3], 1)
  f.icon1 = f.main:CreateTexture(nil, "ARTWORK")
  f.icon1:SetAllPoints()
  f.icon1:SetTexture(FALLBACK_ICON)
  f.icon1:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  -- "OUT OF RANGE" label drawn over the main icon (the spell-name line is too narrow for long names)
  f.oor = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.oor:SetPoint("CENTER", f.main, "CENTER", 0, 0)
  f.oor:SetJustifyH("CENTER")
  f.oor:SetText("|cffff4040OUT OF|r\n|cffff4040RANGE|r")
  f.oor:Hide()

  f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.name:SetPoint("TOPLEFT", f.main, "TOPRIGHT", 12, -2)
  f.name:SetJustifyH("LEFT")
  f.name:SetWidth(222)
  f.name:SetHeight(18)
  if f.name.SetWordWrap then f.name:SetWordWrap(false) end

  f.line1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.line1:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -5)
  f.line1:SetJustifyH("LEFT")
  f.line1:SetWidth(222)

  f.line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.line2:SetPoint("TOPLEFT", f.line1, "BOTTOMLEFT", 0, -3)
  f.line2:SetJustifyH("LEFT")
  f.line2:SetWidth(222)

  -- "next" row
  f.nextLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.nextLabel:SetPoint("TOPLEFT", 14, -100)
  f.nextLabel:SetText("|cff9aa0ffNext:|r")

  f.icon2 = f:CreateTexture(nil, "ARTWORK")
  f.icon2:SetSize(24, 24)
  f.icon2:SetPoint("LEFT", f.nextLabel, "RIGHT", 8, 0)
  f.icon2:SetTexture(FALLBACK_ICON)
  f.icon2:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  f.nextName = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.nextName:SetPoint("LEFT", f.icon2, "RIGHT", 8, 0)
  f.nextName:SetJustifyH("LEFT")
  f.nextName:SetWidth(200)
  if f.nextName.SetWordWrap then f.nextName:SetWordWrap(false) end

  -- reason line at the bottom
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 8)
  f.hint:SetJustifyH("LEFT")
  f.hint:SetJustifyV("BOTTOM")
  f.hint:SetWidth(288)
  f.hint:SetHeight(26)

  -- Shadowform badge: sits under the window, glows red/gold when the form is off
  local sf = CreateFrame("Frame", nil, f)
  sf:SetSize(176, 24)
  sf:SetPoint("TOP", f, "BOTTOM", 0, -12)
  sf.bg = sf:CreateTexture(nil, "BACKGROUND")
  sf.bg:SetAllPoints()
  sf.bg:SetTexture(WHITE)
  sf.bg:SetVertexColor(0.08, 0.02, 0.15, 0.95)
  sf.edge = makeBorder(sf, "BORDER", 2, 0)
  sf.icon = sf:CreateTexture(nil, "ARTWORK")
  sf.icon:SetSize(16, 16)
  sf.icon:SetPoint("RIGHT", sf, "CENTER", -43, 0)
  sf.icon:SetTexture("Interface\\Icons\\Spell_Shadow_Shadowform")
  sf.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  sf.label = sf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  sf.label:SetPoint("LEFT", sf.icon, "RIGHT", 6, 0)
  sf.label:SetWidth(96)
  sf.label:SetJustifyH("CENTER")
  local ag = sf:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local aa = ag:CreateAnimation("Alpha")
  aa:SetFromAlpha(1); aa:SetToAlpha(0.4); aa:SetDuration(0.5)
  sf.pulse = ag
  sf:Hide()
  f.sf = sf

  f:SetScript("OnDragStart", function(self)
    if not ns.db.locked then self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePoint()
  end)

  if ns.Zone then pcall(ns.Zone.AttachWindow, f) end
  D.ApplyOptions()
  D.Clear()
end

-- Format a number of seconds for display.
-- Spells that need a target in range (used to fade the main icon when you are too far away).
local RANGED = { SWP = true, DP = true, MB = true, SWD = true, MF = true, SMITE = true, SILENCE = true, SHOOT = true }

local function secs(x)
  if not x then return "?" end
  if x > 99 then return "99+" end
  return string.format("%.0f", x)
end

-- Coloured text such as "Pain 12s" for a DoT expiry.
local function dotText(label, exp, now)
  if not exp or exp <= now then return "|cff888888" .. label .. " --|r" end
  return "|cff7fff7f" .. label .. " " .. string.format("%.0f", exp - now) .. "s|r"
end

-- Blank state: no target / dead target / nothing to do
function D.Clear()
  hideAllGlows()
  if ns.Zone then pcall(ns.Zone.HideAll) end
  D.ClearWindow()
end

-- Resets the window text/icons but leaves the action bar glows alone.
function D.ClearWindow()
  if f and f.main then f.main:SetAlpha(1) end
  if f and f.oor then f.oor:Hide() end
  if not f then return end
  f.icon1:SetTexture(FALLBACK_ICON)
  f.icon1:SetDesaturated(true)
  f.icon2:SetTexture(FALLBACK_ICON)
  f.icon2:Hide()
  f.nextLabel:Hide()
  f.nextName:SetText("")
  f.name:SetText("|cff888888No target|r")
  f.line1:SetText("")
  f.line2:SetText("")
  f.hint:SetText("|cff888888Select an enemy to begin.|r")
end

-- True while the world map is open. We only LOOK at it (IsShown) and never touch it.
local function mapOpen()
  local m = _G.WorldMapFrame
  if not m or not m.IsShown then return false end
  local ok, shown = pcall(m.IsShown, m)
  return ok and shown and true or false
end

-- Per-tick display update: glows on the action bars, then the window texts and icons. While the world
-- map is open, everything hides.
function D.Update(s, recs, tp)
  local now = s.now
  -- Stay out of the way of the world map: hide everything while it is open.
  if mapOpen() then
    if not D.mapHidden then
      D.mapHidden = true
      hideAllGlows()
      if ns.Zone then pcall(ns.Zone.HideAll) end
      if f then f:Hide() end
    end
    return
  elseif D.mapHidden then
    D.mapHidden = false
    D.MarkDirty()
    if f and ns.db.enabled and ns.db.icon then f:Show() end
  end
  if dirty or (GetTime() - scanAt) > 5 then
    if GetTime() - scanAt > 0.5 then rescan() end
  end

  local r1, r2 = recs[1], recs[2]
  local k1 = r1 and r1.key
  local k2 = r2 and r2.key

  local sfOff = ns.known.SF and s.shadowform == false
  if D.testUntil and GetTime() < D.testUntil then
    applyGlows(D.testKey, nil)
  elseif ns.db.glow then
    applyGlows(k1, k2, sfOff and "SF" or nil)
  end
  D.UpdateShadowform(s)
  if ns.Zone then pcall(ns.Zone.Update, s) end
  if not f or not ns.db.icon then return end

  -- nothing at all to show (no valid target and no reminder): blank window
  if not r1 and not s.targetValid then
    local mana = s.mana and string.format("%.0f%%", s.mana * 100) or "?"
    D.ClearWindow()
    f.line1:SetText("Mana " .. mana)
    return
  end

  f.icon1:SetTexture(iconFor(k1))
  f.icon1:SetDesaturated(k1 == nil)
  -- out of range: fade the main icon and say so
  local oor = false
  if ns.db.rangeFade and k1 and RANGED[k1] and not (r1 and r1.unit) and UnitExists("target") then
    oor = (C.InRange(ns.Spells[k1].name, "target") == false)
  end
  f.main:SetAlpha(oor and 0.3 or 1)
  if oor then f.oor:Show() else f.oor:Hide() end
  if k2 then
    f.icon2:SetTexture(iconFor(k2))
    f.icon2:Show()
    f.nextLabel:Show()
    f.nextName:SetText(ns.Spells[k2].name)
  else
    f.icon2:Hide()
    f.nextLabel:Hide()
    f.nextName:SetText("")
  end

  D.UpdateModeLabel(s.mode)
  if k1 then
    local keytxt = ""
    if ns.db.showKey then
      local kk = D.KeyFor(k1)
      if kk then keytxt = "  |cffb98cff[" .. kk .. "]|r" end
    end
    f.name:SetText("|cffffd23c" .. ns.Spells[k1].name .. "|r" .. keytxt)
  elseif r1 and r1.title then
    f.name:SetText("|cffffd23c" .. r1.title .. "|r")
  else
    f.name:SetText(s.targetValid and "|cffaaaaaaHold|r" or "|cff888888No target|r")
  end

  local t = s.target
  local mana = s.mana and string.format("%.0f%%", s.mana * 100) or "?"
  local plabel = (ns.Profiles[s.profile or ""] or {}).label or ""
  if t and s.targetValid then
    f.line1:SetText("|cff8888cc" .. plabel .. "|r")   -- time-to-die and mana were removed: the game hides them in combat
    f.line2:SetText(dotText("Pain", t.swpExp, now) .. "    " .. dotText("Plague", t.dpExp, now))
  else
    f.line1:SetText("Mana: " .. mana .. "    |cff8888cc" .. plabel .. "|r")
    f.line2:SetText("")
  end

  local hint = r1 and r1.why or ""
  if s.threat and s.threat >= 1 and s.inGroup then
    hint = "|cffff5555Threat is high: ease off.|r " .. hint
  end
  if s.mode == "cleave" and s.others and #s.others > 0 then
    hint = hint .. "  (" .. (#s.others + 1) .. " enemies)"
  end
  if s.modeSetting ~= "single" and s.inCombat and (s.nameplates or 0) == 0 then
    hint = hint .. "  |cffff9955Turn on enemy nameplates (V) so I can see other enemies.|r"
  end
  f.hint:SetText(hint)
end
