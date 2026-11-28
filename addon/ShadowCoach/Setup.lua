-- ShadowCoach: first-use setup wizard (re-run any time with /spc setup or the
-- "Setup" button on the helper window).
-- It only changes ShadowCoach's own settings. It never touches your action bars,
-- keybinds, macros or any game setting.
local ADDON, ns = ...
local C = ns.C
local S = {}
ns.Setup = S

local WHITE = "Interface\\Buttons\\WHITE8X8"
local PURPLE = { 0.62, 0.32, 0.95 }
local GOLD = { 1, 0.85, 0.1 }

local frame, W, pageIndex
local pages = {}
local origBar

local TOGGLES = {
  { key = "icon",            label = "Show the floating helper window" },
  { key = "glow",            label = "Glow the next spell on my action bars" },
  { key = "glowNext",        label = "Also outline the spell after that (blue)" },
  { key = "showKey",         label = "Show the keybind of the next spell" },
  { key = "buffReminders",   label = "Remind me about Fortitude and Divine Spirit" },
  { key = "interrupts",      label = "Suggest Silence on enemy casts", profile = true },
  { key = "fadeHelp",        label = "Suggest Fade when I pull aggro in a group", profile = true },
  { key = "emergencyShield", label = "Suggest Power Word: Shield when my health is low", profile = true },
  { key = "fearWard",        label = "Remind me to Fear Ward the tank" },
}

local CONTENT = {
  { id = "auto",     label = "Automatic (recommended)",
    sub = "Follows where you are: raid instance = Raid, dungeon = Dungeon, anywhere else = Leveling." },
  { id = "leveling", label = "Leveling / questing", sub = ns.Profiles.leveling.blurb },
  { id = "dungeon",  label = "Dungeons",            sub = ns.Profiles.dungeon.blurb },
  { id = "raid",     label = "Raids",               sub = ns.Profiles.raid.blurb },
}

local MODES = {
  { id = "auto",   label = "Auto",   sub = "Single target, switching to Cleave when other enemies join the fight." },
  { id = "single", label = "Single", sub = "Always the single-target priority." },
  { id = "cleave", label = "Cleave", sub = "Always spread Pain and aim Devouring Plague at the soonest-dying enemy." },
}

---------------------------------------------------------------------------
-- tiny widget toolkit (own drawing, no Blizzard templates)
---------------------------------------------------------------------------
local function border(parent, th, r, g, b)
  local e = {}
  for i = 1, 4 do
    e[i] = parent:CreateTexture(nil, "BORDER")
    e[i]:SetTexture(WHITE)
    e[i]:SetVertexColor(r, g, b, 1)
  end
  e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(th)
  e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(th)
  e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(th)
  e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(th)
  return e
end

-- Create a font string at a position (wizard helper).
local function text(parent, str, font, x, y, w, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  if w then fs:SetWidth(w) end
  fs:SetJustifyH(justify or "LEFT")
  fs:SetText(str or "")
  return fs
end

-- Create a styled button (wizard helper).
local function button(parent, label, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetTexture(WHITE)
  b.bg:SetVertexColor(0.16, 0.05, 0.3, 1)
  b.edge = border(b, 1, PURPLE[1], PURPLE[2], PURPLE[3])
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.label:SetAllPoints()
  b.label:SetText(label)
  b:SetScript("OnEnter", function(self) self.bg:SetVertexColor(0.3, 0.1, 0.5, 1) end)
  b:SetScript("OnLeave", function(self) self.bg:SetVertexColor(0.16, 0.05, 0.3, 1) end)
  b:SetScript("OnClick", onClick)
  return b
end

-- checkbox row. get() -> bool, set(bool)
local function checkbox(parent, label, x, y, get, set)
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(420, 20)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  row.box = CreateFrame("Frame", nil, row)
  row.box:SetSize(16, 16)
  row.box:SetPoint("LEFT", 0, 0)
  row.boxBg = row.box:CreateTexture(nil, "BACKGROUND")
  row.boxBg:SetAllPoints()
  row.boxBg:SetTexture(WHITE)
  row.boxBg:SetVertexColor(0.05, 0.02, 0.1, 1)
  border(row.box, 1, PURPLE[1], PURPLE[2], PURPLE[3])
  row.tick = row.box:CreateTexture(nil, "OVERLAY")
  row.tick:SetTexture(WHITE)
  row.tick:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
  row.tick:SetPoint("TOPLEFT", 3, -3)
  row.tick:SetPoint("BOTTOMRIGHT", -3, 3)
  row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.text:SetPoint("LEFT", row.box, "RIGHT", 8, 0)
  row.text:SetText(label)
  row.Refresh = function(self) self.tick:SetShown(get() and true or false) end
  row:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
  row:Refresh()
  return row
end

-- radio row with a description line. isOn() -> bool, pick()
local function radio(parent, label, sub, x, y, w, isOn, pick, onChange)
  local h = sub and 46 or 20
  local row = CreateFrame("Button", nil, parent)
  row:SetSize(w, h)
  row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  row.dot = CreateFrame("Frame", nil, row)
  row.dot:SetSize(14, 14)
  row.dot:SetPoint("TOPLEFT", 0, -2)
  row.dotBg = row.dot:CreateTexture(nil, "BACKGROUND")
  row.dotBg:SetAllPoints()
  row.dotBg:SetTexture(WHITE)
  row.dotBg:SetVertexColor(0.05, 0.02, 0.1, 1)
  border(row.dot, 1, PURPLE[1], PURPLE[2], PURPLE[3])
  row.fill = row.dot:CreateTexture(nil, "OVERLAY")
  row.fill:SetTexture(WHITE)
  row.fill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
  row.fill:SetPoint("TOPLEFT", 3, -3)
  row.fill:SetPoint("BOTTOMRIGHT", -3, 3)
  row.title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  row.title:SetPoint("TOPLEFT", 22, 0)
  row.title:SetJustifyH("LEFT")
  row.title:SetText(label)
  if sub then
    row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.sub:SetPoint("TOPLEFT", 22, -16)
    row.sub:SetWidth(w - 26)
    row.sub:SetJustifyH("LEFT")
    row.sub:SetText(sub)
  end
  row.Refresh = function(self) self.fill:SetShown(isOn() and true or false) end
  row:SetScript("OnClick", function()
    pick()
    if onChange then onChange() end
  end)
  row:Refresh()
  return row
end

---------------------------------------------------------------------------
-- working copy of the settings (nothing is saved until Finish)
---------------------------------------------------------------------------
local function detectBarAddon()
  if C.IsAddonLoaded("ElvUI") then return "elvui" end
  if C.IsAddonLoaded("Bartender4") then return "bartender4" end
  if C.IsAddonLoaded("Dominos") then return "dominos" end
  for _, n in ipairs(ns.Display.OtherBarAddons) do
    if C.IsAddonLoaded(n) then return "auto" end
  end
  return "blizzard"
end

-- Default value of an option under the chosen content profile.
local function profileDefault(key, contentChoice)
  local p = ns.Profiles[ns.ResolveProfile(contentChoice)]
  return p and p.opts[key]
end

-- Copy saved settings into the wizard's working table `W`; nothing is saved until Finish.
local function loadWorking()
  local db = ns.db
  W = { touched = {}, toggles = {} }
  W.barAddon = db.setupDone and db.barAddon or detectBarAddon()
  W.content = db.content or "auto"
  W.mode = db.mode or "auto"
  W.glowThickness = db.glowThickness or 5
  local eff = ns.BuildOpts()
  for _, t in ipairs(TOGGLES) do W.toggles[t.key] = eff[t.key] and true or false end
  for k in pairs(db.user or {}) do W.touched[k] = true end   -- keep choices you pinned earlier
end

-- Re-apply profile defaults to toggles the player has not set by hand.
local function refreshProfileToggles()
  for _, t in ipairs(TOGGLES) do
    if t.profile and not W.touched[t.key] then
      local v = profileDefault(t.key, W.content)
      if v ~= nil then W.toggles[t.key] = v and true or false end
    end
  end
end

---------------------------------------------------------------------------
-- pages
---------------------------------------------------------------------------
local function newPage(title, build)
  pages[#pages + 1] = { title = title, build = build }
end

-- Wizard page 1: welcome.
local function buildWelcome(p)
  text(p, "Welcome, Shadow Priest.", "GameFontNormalLarge", 0, 0, 420)
  text(p,
    "ShadowCoach tells you which spell to press next and shows why. It glows the right button on your action bars, shows the spell after that, estimates how long each enemy will live, and keeps your Pain and Plague timers on screen.\n\n" ..
    "It never casts, targets or presses anything for you. Every key is yours.\n\n" ..
    "This takes about a minute and asks four things:\n" ..
    "   1. Which action bar addon you use\n" ..
    "   2. What content you are playing (leveling, dungeons, raids)\n" ..
    "   3. How you want the rotation to behave\n" ..
    "   4. What helpers you want on screen\n\n" ..
    "You can run this again at any time with /spc setup, or the Setup button on the helper window.",
    "GameFontHighlight", 0, -34, 420)
end

-- Wizard page 2: pick the action bar addon, with live button counts and a Test glow button.
local function buildBars(p)
  text(p, "Which action bar addon do you use?", "GameFontNormalLarge", 0, 0, 420)
  p.rows = {}
  local y = -30
  local function pickBar(id)
    W.barAddon = id
    ns.db.barAddon = id           -- live, so the test below works straight away
    ns.Display.MarkDirty()
    ns.Display.Rescan()
    if p.refresh then p.refresh() end
  end
  local function addRow(id, label, sub)
    p.rows[#p.rows + 1] = radio(p, label, sub, 0, y, 420, function() return W.barAddon == id end,
      function() pickBar(id) end, function() for _, r in ipairs(p.rows) do r:Refresh() end end)
    y = y - 46
  end
  addRow("auto", "Auto-detect (recommended)",
    "Works with ElvUI, Bartender4, Dominos, the default bars and most other bar addons.")
  for _, b in ipairs(ns.Display.BarAddons) do
    local state = ""
    if b.addon then state = C.IsAddonLoaded(b.addon) and "  |cff55ff55detected|r" or "  |cff888888not installed|r" end
    addRow(b.id, b.label .. state, nil)
    y = y + 26
  end
  y = y - 4
  local others = {}
  for _, n in ipairs(ns.Display.OtherBarAddons) do
    if C.IsAddonLoaded(n) then others[#others + 1] = n end
  end
  if #others > 0 then
    text(p, "Also detected: " .. table.concat(others, ", ") .. ". Use Auto-detect for these.",
      "GameFontHighlightSmall", 0, y, 420)
    y = y - 18
  end
  p.status = text(p, "", "GameFontHighlightSmall", 0, y - 4, 420)
  p.test = button(p, "Test glow", 110, 22, function()
    ns.Display.Rescan()
    local counts = ns.Display.Counts()
    local pick
    for _, k in ipairs({ "MB", "SWP", "MF", "DP", "SMITE", "SHOOT" }) do
      if ns.known[k] and (counts[k] or 0) > 0 then pick = k; break end
    end
    if pick then
      ns.Display.Test(pick)
      p.status:SetText("Lighting up " .. ns.Spells[pick].name .. " for 4 seconds...")
    else
      p.status:SetText("|cffff6060No buttons found for your spells. Put Mind Blast on a visible bar, or pick your bar addon above.|r")
    end
  end)
  p.test:SetPoint("TOPLEFT", p, "TOPLEFT", 0, y - 54)
  text(p, "Click Test glow: a gold frame should light up around one of your spells on your bars for 4 seconds.",
    "GameFontHighlightSmall", 120, y - 56, 300)
  p.refresh = function()
    local counts = ns.Display.Counts()
    local parts = {}
    for _, k in ipairs({ "MB", "SWP", "DP", "MF" }) do
      if ns.known[k] then
        parts[#parts + 1] = ns.Spells[k].short .. ": " .. (counts[k] or 0)
      end
    end
    p.status:SetText("Buttons found for your spells: " .. table.concat(parts, "   "))
  end
  p.onShow = function()
    for _, r in ipairs(p.rows) do r:Refresh() end
    ns.Display.MarkDirty(); ns.Display.Rescan()
    p.refresh()
  end
end

-- Wizard page 3: content (leveling, dungeon, raid, auto) and mode.
local function buildContent(p)
  text(p, "What are you playing?", "GameFontNormalLarge", 0, 0, 420)
  p.rows = {}
  local y = -28
  local function refreshAll() for _, r in ipairs(p.rows) do r:Refresh() end end
  for _, c in ipairs(CONTENT) do
    p.rows[#p.rows + 1] = radio(p, c.label, c.sub, 0, y, 420, function() return W.content == c.id end,
      function()
        W.content = c.id
        if not W.touched.mode then W.mode = (c.id == "leveling") and "single" or "auto" end
        refreshProfileToggles()
      end, function() refreshAll(); if p.modeRows then for _, r in ipairs(p.modeRows) do r:Refresh() end end end)
    y = y - 64
  end
  text(p, "Rotation mode", "GameFontNormal", 0, y - 2, 420)
  y = y - 22
  p.modeRows = {}
  for _, m in ipairs(MODES) do
    p.modeRows[#p.modeRows + 1] = radio(p, m.label, nil, 0, y, 420, function() return W.mode == m.id end,
      function() W.mode = m.id; W.touched.mode = true end,
      function() for _, r in ipairs(p.modeRows) do r:Refresh() end end)
    text(p, m.sub, "GameFontHighlightSmall", 90, y - 2, 330)
    y = y - 22
  end
  p.onShow = function()
    refreshAll()
    for _, r in ipairs(p.modeRows) do r:Refresh() end
  end
end

-- Wizard page 4: helper toggles and glow brightness.
local function buildOptions(p)
  text(p, "What should be on screen?", "GameFontNormalLarge", 0, 0, 420)
  p.checks = {}
  local y = -28
  for _, t in ipairs(TOGGLES) do
    p.checks[#p.checks + 1] = checkbox(p, t.label, 0, y,
      function() return W.toggles[t.key] end,
      function(v) W.toggles[t.key] = v; W.touched[t.key] = true end)
    y = y - 24
  end
  y = y - 8
  text(p, "Glow brightness", "GameFontNormal", 0, y, 120)
  p.strength = {}
  local function mk(label, th, x)
    local b = button(p, label, 80, 22, function()
      W.glowThickness = th
      ns.db.glowThickness = th
      ns.Display.Test("MB")
      for _, sb in ipairs(p.strength) do sb:SetAlpha(sb.th == W.glowThickness and 1 or 0.55) end
    end)
    b.th = th
    b:SetPoint("TOPLEFT", p, "TOPLEFT", x, y + 4)
    p.strength[#p.strength + 1] = b
  end
  mk("Subtle", 3, 130); mk("Normal", 5, 218); mk("Bold", 8, 306)
  p.onShow = function()
    for _, c in ipairs(p.checks) do c:Refresh() end
    for _, sb in ipairs(p.strength) do sb:SetAlpha(sb.th == W.glowThickness and 1 or 0.55) end
  end
end

-- Wizard page 5: summary and Finish.
local function buildFinish(p)
  text(p, "All set.", "GameFontNormalLarge", 0, 0, 420)
  p.summary = text(p, "", "GameFontHighlight", 0, -32, 420)
  p.onShow = function()
    local barLabel = W.barAddon
    if W.barAddon == "auto" then barLabel = "Auto-detect" end
    for _, b in ipairs(ns.Display.BarAddons) do if b.id == W.barAddon then barLabel = b.label end end
    local contentLabel = "Automatic"
    for _, c in ipairs(CONTENT) do if c.id == W.content then contentLabel = c.label end end
    local modeLabel = W.mode == "auto" and "Auto" or (W.mode == "cleave" and "Cleave" or "Single")
    p.summary:SetText(
      "Action bars:  " .. barLabel .. "\n" ..
      "Content:  " .. contentLabel .. "\n" ..
      "Rotation mode:  " .. modeLabel .. "\n\n" ..
      "Useful commands:\n" ..
      "   /spc setup     run this setup again\n" ..
      "   /spc mode      auto, single or cleave\n" ..
      "   /spc unlock    move the helper window\n" ..
      "   /spc diag      check that everything is working\n\n" ..
      "Click Finish to save. Good luck out there.")
  end
end

newPage("Welcome", buildWelcome)
newPage("Action bars", buildBars)
newPage("Content", buildContent)
newPage("Helpers", buildOptions)
newPage("Finish", buildFinish)

---------------------------------------------------------------------------
-- frame
---------------------------------------------------------------------------
local function showPage(i)
  pageIndex = i
  for n, pg in ipairs(pages) do
    if pg.frame then pg.frame:SetShown(n == i) end
  end
  local pg = pages[i]
  frame.step:SetText("Step " .. i .. " of " .. #pages .. "  -  " .. pg.title)
  frame.back:SetShown(i > 1)
  frame.nextLabel:SetText(i == #pages and "Finish" or "Next")
  if pg.frame and pg.frame.onShow then pg.frame.onShow() end
end

-- Write the wizard's choices into the saved settings (values that differ from the profile are pinned
-- in db.user).
function S.Apply()
  local db = ns.db
  db.barAddon = W.barAddon
  db.content = W.content
  db.mode = W.mode
  db.glowThickness = W.glowThickness
  db.user = {}
  local profName = ns.ResolveProfile(W.content)
  local prof = ns.Profiles[profName]
  for _, t in ipairs(TOGGLES) do
    local v = W.toggles[t.key] and true or false
    db[t.key] = v
    if t.profile then
      local pv = prof and prof.opts[t.key]
      if (pv and true or false) ~= v then db.user[t.key] = true end
    end
  end
  db.setupDone = true
  ns.Display.ApplyOptions()
  ns.Display.MarkDirty()
  ns.Display.Rescan()
  ns.Print("setup saved. Profile: " .. (prof and prof.label or "?") .. ". Type /spc setup to change it later.")
end

-- Create the wizard window and its pages once.
local function build()
  frame = CreateFrame("Frame", "ShadowCoachSetup", UIParent)
  frame:SetSize(470, 500)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

  frame.bg = frame:CreateTexture(nil, "BACKGROUND")
  frame.bg:SetAllPoints()
  frame.bg:SetTexture(WHITE)
  frame.bg:SetVertexColor(0.04, 0.02, 0.09, 0.97)
  border(frame, 2, PURPLE[1], PURPLE[2], PURPLE[3])

  frame.header = frame:CreateTexture(nil, "ARTWORK")
  frame.header:SetTexture(WHITE)
  frame.header:SetPoint("TOPLEFT", 3, -3)
  frame.header:SetPoint("TOPRIGHT", -3, -3)
  frame.header:SetHeight(30)
  frame.header:SetVertexColor(0.22, 0.07, 0.38, 1)

  frame.icon = frame:CreateTexture(nil, "OVERLAY")
  frame.icon:SetSize(22, 22)
  frame.icon:SetPoint("TOPLEFT", 10, -7)
  frame.icon:SetTexture("Interface\\Icons\\Spell_Shadow_Shadowform")
  frame.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  frame.title:SetPoint("LEFT", frame.icon, "RIGHT", 8, 0)
  frame.title:SetText("|cffc9a2ffShadowCoach Setup|r")

  frame.step = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.step:SetPoint("TOPRIGHT", -14, -14)
  frame.step:SetJustifyH("RIGHT")

  for i, pg in ipairs(pages) do
    local f = CreateFrame("Frame", nil, frame)
    f:SetPoint("TOPLEFT", frame, "TOPLEFT", 24, -48)
    f:SetSize(422, 390)
    pg.build(f)
    f:Hide()
    pg.frame = f
  end

  frame.cancel = button(frame, "Cancel", 90, 24, function() S.Cancel() end)
  frame.cancel:SetPoint("BOTTOMLEFT", 20, 16)
  frame.back = button(frame, "Back", 90, 24, function() showPage(math.max(1, pageIndex - 1)) end)
  frame.back:SetPoint("BOTTOMRIGHT", -120, 16)
  frame.nextBtn = button(frame, "Next", 90, 24, function()
    if pageIndex >= #pages then
      S.Apply()
      frame:Hide()
    else
      showPage(pageIndex + 1)
    end
  end)
  frame.nextBtn:SetPoint("BOTTOMRIGHT", -20, 16)
  frame.nextLabel = frame.nextBtn.label
  frame:Hide()
end

-- Close the wizard without saving.
function S.Cancel()
  if origBar then ns.db.barAddon = origBar; ns.Display.MarkDirty() end
  if frame then frame:Hide() end
end

-- Open the wizard (first login or /spc setup).
function S.Show()
  if ns.inactive then return end
  origBar = ns.db.barAddon
  loadWorking()
  refreshProfileToggles()
  if not frame then build() end
  frame:Show()
  showPage(1)
end
