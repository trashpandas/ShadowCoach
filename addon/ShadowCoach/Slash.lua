-- ShadowCoach: slash commands (/spc or /shadowcoach)
local ADDON, ns = ...
local C = ns.C

-- Coloured on/off text for chat.
local function onoff(v) return v and "|cff55ff55on|r" or "|cffff5555off|r" end

-- Print the command list.
local function help()
  ns.Print("commands:")
  local lines = {
    "/spc setup                      - run the setup wizard again",
    "/spc mode auto|single|cleave    - choose rotation (auto switches to cleave for you)",
    "/spc profile auto|leveling|dungeon|raid - tune for the content you are doing",
    "/spc on | off                   - enable or disable everything",
    "/spc glow on|off                - glow on action bar buttons",
    "/spc next on|off                - faint blue glow on the following spell",
    "/spc icon on|off                - floating helper window",
    "/spc lock | unlock              - lock or drag the helper window",
    "/spc scale 0.5-2                - helper window size",
    "/spc set <option> <value>       - tune thresholds (see /spc options)",
    "/spc options                    - list tunable options",
    "/spc reset                      - restore defaults",
    "/spc diag                       - self-check; opens a box: press Ctrl+C, then paste it to Claude",
    "/spc copy                       - reopen the last diagnostics box",
    "/spc tendrils                   - play the rare tentacle animation now",
    "/spc log [N]                    - copy box with the last N recorded fights (default 1); also /spc log clear | on | off",
    "/spc auras                      - show what the game reports on your target (debuff check)",
  }
  for _, l in ipairs(lines) do DEFAULT_CHAT_FRAME:AddMessage("  " .. l) end
end

-- Turn on/off/true/false/1/0/yes/no into a boolean (nil if unrecognised).
local function parseBool(v)
  v = string.lower(tostring(v or ""))
  if v == "on" or v == "true" or v == "1" or v == "yes" then return true end
  if v == "off" or v == "false" or v == "0" or v == "no" then return false end
  return nil
end

-- Set a boolean option from a command; with no value it toggles.
local function setFlag(name, v, label)
  local b = parseBool(v)
  if b == nil then ns.db[name] = not ns.db[name] else ns.db[name] = b end
  ns.Display.ApplyOptions()
  ns.Print(label .. ": " .. onoff(ns.db[name]))
end

-- Copy box: WoW addons cannot write to the clipboard, so this opens a small window with
-- the text already selected. Press Ctrl+C and the window closes itself.
function ns.CopyBox(text)
  if ns.db and ns.db.diagCopy == false then return end
  ns.lastCopyText = text
  local cb = ns.copyBox
  if not cb then
    cb = CreateFrame("Frame", "ShadowCoachCopyBox", UIParent)
    cb:SetSize(520, 300)
    cb:SetPoint("CENTER", 0, 80)
    cb:SetFrameStrata("DIALOG")
    cb:EnableMouse(true)
    cb.bg = cb:CreateTexture(nil, "BACKGROUND")
    cb.bg:SetAllPoints()
    cb.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    cb.bg:SetVertexColor(0.04, 0.02, 0.09, 0.96)
    cb.title = cb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cb.title:SetPoint("TOP", 0, -10)
    cb.title:SetText("|cffc9a2ffShadowCoach|r: press |cffffd100Ctrl+C|r to copy, then paste it to Claude")
    cb.scroll = CreateFrame("ScrollFrame", "ShadowCoachCopyScroll", cb, "UIPanelScrollFrameTemplate")
    cb.scroll:SetPoint("TOPLEFT", 12, -34)
    cb.scroll:SetPoint("BOTTOMRIGHT", -32, 40)
    cb.edit = CreateFrame("EditBox", nil, cb.scroll)
    cb.edit:SetMultiLine(true)
    cb.edit:SetAutoFocus(true)
    cb.edit:SetFontObject("ChatFontNormal")
    cb.edit:SetWidth(470)
    cb.scroll:SetScrollChild(cb.edit)
    cb.edit:SetScript("OnEscapePressed", function() cb:Hide() end)
    cb.edit:SetScript("OnTextChanged", function(self, user)
      if user and ns.lastCopyText and self:GetText() ~= ns.lastCopyText then
        self:SetText(ns.lastCopyText); self:HighlightText()
      end
    end)
    cb.edit:SetScript("OnKeyUp", function(self, key)
      if key == "C" and IsControlKeyDown and IsControlKeyDown() then
        cb:Hide()
        ns.Print("copied. Paste it into the chat with Claude (Ctrl+V).")
      end
    end)
    cb.close = CreateFrame("Button", nil, cb, "UIPanelButtonTemplate")
    cb.close:SetSize(90, 22)
    cb.close:SetPoint("BOTTOM", 0, 10)
    cb.close:SetText("Close")
    cb.close:SetScript("OnClick", function() cb:Hide() end)
    ns.copyBox = cb
  end
  cb.edit:SetText(text)
  cb:Show()
  cb.edit:SetFocus()
  cb.edit:HighlightText()
end

-- Build the /spc diag report (versions, APIs, settings, current target and recommendation, kill-zone
-- state, last fight) and show it in a copy box.
local function diag()
  local out = {}
  local function say(line)
    DEFAULT_CHAT_FRAME:AddMessage(line)
    out[#out + 1] = (tostring(line):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  end
  say("---- ShadowCoach diagnostics (v" .. tostring(GetAddOnMetadata and GetAddOnMetadata("ShadowCoach", "Version") or (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("ShadowCoach", "Version")) or "?") .. ") ----")
  local version, build, date, toc = GetBuildInfo()
  say("  client: " .. tostring(version) .. " build " .. tostring(build)
    .. "  interface (TOC) number: |cffffd100" .. tostring(toc) .. "|r")
  say("  secret-value API present: " .. tostring(C.hasSecretApi)
    .. "   C_UnitAuras: " .. tostring(C_UnitAuras ~= nil)
    .. "   C_Spell: " .. tostring(C_Spell ~= nil))
  local _, class = UnitClass("player")
  say("  class: " .. tostring(class) .. "   mode: " .. tostring(ns.db.mode)
    .. "   profile: " .. tostring(ns.EffectiveProfile()) .. " (setting: " .. tostring(ns.db.content) .. ")"
    .. "   bar addon setting: " .. tostring(ns.db.barAddon))
  local counts = ns.Display.Counts()
  say("  spell: known / cooldown readable / buttons found on your bars")
  for _, key in ipairs(ns.SpellOrder) do
    local def = ns.Spells[key]
    local cd = "-"
    if ns.known[key] and (key == "MB" or key == "SWD" or key == "DP" or key == "VE" or key == "SWP") then
      cd = C.Cooldown(def.name) and "yes" or "NO (using fallback timer)"
    end
    say(string.format("   %-20s %s / %s / %d",
      def.name, ns.known[key] and "known" or "|cffff8888not known|r", cd, counts[key] or 0))
  end
  if UnitExists("target") then
    local frac = C.HealthFrac("target")
    say("  target health readable: " .. tostring(frac ~= nil)
      .. (frac and string.format(" (%.0f%%)", frac * 100) or " (time-to-die disabled)"))
    local e, unk, _, present = C.FindAura("target", ns.Spells.SWP.name, false, true)
    say("  your Shadow Word: Pain: present=" .. tostring(present or false) .. "  timer readable=" .. tostring(e ~= nil)
      .. "  hidden=" .. tostring(unk or false))
    local sn, rc = ns.lastSnap, ns.lastRecs
    if sn and sn.target then
      say(string.format("  addon thinks Pain remaining: %s s   Plague remaining: %s s   time to die: %s",
        sn.target.swpExp and string.format("%.1f", sn.target.swpExp - GetTime()) or "none",
        sn.target.dpExp and string.format("%.1f", sn.target.dpExp - GetTime()) or "none",
        sn.target.ttd and string.format("%.1f", sn.target.ttd) or "unknown"))
      say("  recommendation now: " .. tostring(rc and rc[1] and (rc[1].key or rc[1].title)) .. " (" .. tostring(rc and rc[1] and rc[1].why) .. ")"
        .. "   next: " .. tostring(rc and rc[2] and rc[2].key))
      say("  mode in use: " .. tostring(sn.mode) .. "   other enemies seen: " .. tostring(sn.others and #sn.others or 0)
        .. "   Shadow Word: Death ready: " .. tostring(sn.cdEnd and (sn.cdEnd.SWD or 0) <= GetTime()))
    end
    say("  Shadow Word: Death kill zone: " .. tostring(ns.Zone and ns.Zone.state or "n/a"))
    say("  last cast seen: " .. tostring(ns.lastCastDbg))
    say("  your Shadow Word: Pain on target readable: " .. tostring(not unk)
      .. (e and string.format("   remaining %.1fs", e - GetTime()) or "   (aura not found)"))
    local uk = ns.unitKey("target", C.Guid("target"))
    local L = uk and ns.ledger[uk] and ns.ledger[uk].SWP
    say("  own cast record for Pain: " .. (L and string.format("%.1fs left", L.exp - GetTime()) or "none"))
    local abs = C.HealthAbs("target")
    say("  target health: absolute=" .. tostring(abs) .. "  percent=" .. tostring(frac and string.format("%.0f%%", frac * 100) or "hidden/unreadable")
      .. "  raw is secret: " .. tostring(UnitHealth and C.issecret(UnitHealth("target")) or false))
    local desc = ns.known.SWD and C.SpellDescription(ns.Spells.SWD.name)
    say("  Shadow Word: Death tooltip damage (low end): " .. tostring(ns.known.SWD and C.SpellDamageLow(ns.Spells.SWD.name) or "n/a")
      .. "   tooltip text: " .. tostring(desc and desc:sub(1, 160) or "unreadable"))
    for _, l in ipairs(C.AuraDump("target", "HARMFUL")) do say("   debuff " .. l) end
  else
    say("  (target something and run /spc diag again to test health and aura reading)")
  end
  local n = 0
  for i = 1, 40 do if UnitExists("nameplate" .. i) then n = n + 1 end end
  say("  enemy nameplates visible: " .. n
    .. "  (Cleave mode needs enemy nameplates turned on: default key V)")
  if #ns.errors > 0 then
    say("  last error: " .. ns.errors[#ns.errors])
  end
  local lf = ns.Log and ns.Log.db and ns.Log.db.fights[#ns.Log.db.fights]
  if lf then
    say("---- last recorded fight ----")
    for line in tostring(ns.Log.Summary(lf)):gmatch("[^\n]+") do say(line) end
    say("(type /spc log for the full second-by-second recording)")
  end
  ns.CopyBox(table.concat(out, "\n"))
end

local NUMERIC = {
  swpRefresh = true, swpGrace = true, swpMinTTD = true, dpRefresh = true, dpMinTTD = true, dpCleaveMinTTD = true,
  deathMinHP = true, deathExecuteHP = true, deathSafety = true, lowMana = true, cleaveMaxDots = true, scale = true, glowThickness = true,
  drinkBelow = true, cleaveMinEnemies = true, fadeMinNear = true,
}
local BOOLEAN = {
  precastMB = true, useDeath = true, useVE = true, buffReminders = true,
  innerFire = true, clipMindFlay = true, smartClip = true, interrupts = true, fadeHelp = true,
  emergencyShield = true, fearWard = true, showKey = true, diagCopy = true, tendrilFx = true, logging = true, killZone = true, combatLog = true, rangeFade = true,
}

-- Print every option that /spc set can change, with its current value.
local function options()
  ns.Print("tunable options (current value):")
  local names = {}
  for k in pairs(NUMERIC) do names[#names + 1] = k end
  for k in pairs(BOOLEAN) do names[#names + 1] = k end
  table.sort(names)
  for _, k in ipairs(names) do
    DEFAULT_CHAT_FRAME:AddMessage("  " .. k .. " = " .. tostring(ns.db[k]))
  end
  DEFAULT_CHAT_FRAME:AddMessage("  e.g. /spc set swpMinTTD 5     /spc set precastMB off")
end

SLASH_SHADOWCOACH1 = "/spc"
SLASH_SHADOWCOACH2 = "/shadowcoach"
SlashCmdList["SHADOWCOACH"] = function(msg)
  if ns.inactive then
    ns.Print("this addon only runs on Priests.")
    return
  end
  if not ns.db then return end
  local cmd, a, b = string.match(msg or "", "^%s*(%S*)%s*(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd or "")
  if cmd == "" or cmd == "help" then
    help()
  elseif cmd == "setup" then
    ns.Setup.Show()
  elseif cmd == "profile" then
    a = string.lower(a or "")
    if a == "auto" or ns.Profiles[a] then
      ns.db.content = a
      ns.Print("profile: " .. a .. (a == "auto" and (" (currently " .. ns.EffectiveProfile() .. ")") or ""))
    else
      ns.Print("usage: /spc profile auto|leveling|dungeon|raid   (now: " .. tostring(ns.db.content) .. ")")
    end
  elseif cmd == "mode" then
    a = string.lower(a or "")
    if a == "toggle" or a == "" then
      local order = { auto = "single", single = "cleave", cleave = "auto" }
      ns.SetMode(order[ns.db.mode] or "auto")
    else
      ns.SetMode(a)
    end
  elseif cmd == "single" or cmd == "cleave" or cmd == "auto" then
    ns.SetMode(cmd)
  elseif cmd == "on" or cmd == "off" then
    ns.db.enabled = (cmd == "on")
    ns.Display.ApplyOptions()
    if not ns.db.enabled then ns.Display.Clear() end
    ns.Print("addon: " .. onoff(ns.db.enabled))
  elseif cmd == "glow" then setFlag("glow", a, "action bar glow")
  elseif cmd == "next" then setFlag("glowNext", a, "next-spell glow")
  elseif cmd == "icon" then setFlag("icon", a, "helper window")
  elseif cmd == "lock" then ns.db.locked = true; ns.Display.ApplyOptions(); ns.Print("window locked")
  elseif cmd == "unlock" then ns.db.locked = false; ns.Display.ApplyOptions(); ns.Print("window unlocked: drag it with the left mouse button")
  elseif cmd == "scale" then
    local v = tonumber(a)
    if v and v >= 0.5 and v <= 2 then
      ns.db.scale = v
      ns.Display.ApplyOptions()
      ns.Print("scale: " .. v)
    else
      ns.Print("usage: /spc scale 0.5 to 2")
    end
  elseif cmd == "set" then
    local key, val = a, b
    if NUMERIC[key] then
      local v = tonumber(val)
      if v then
        ns.db[key] = v
        ns.db.user[key] = true
        ns.Display.ApplyOptions()
        ns.Print(key .. " = " .. v .. "  (your setting now overrides the profile)")
      else
        ns.Print("that option needs a number")
      end
    elseif BOOLEAN[key] then
      local v = parseBool(val)
      if v == nil then ns.Print("use on or off")
      else ns.db[key] = v; ns.db.user[key] = true; ns.Print(key .. " = " .. tostring(v) .. "  (your setting now overrides the profile)") end
    else
      ns.Print("unknown option. Type /spc options")
    end
  elseif cmd == "options" then options()
  elseif cmd == "reset" then
    ns.ResetDB()
    ns.Display.ApplyOptions()
    ns.Print("settings restored to defaults. Opening setup...")
    ns.Setup.Show()
  elseif cmd == "diag" or cmd == "debug" then diag()
  elseif cmd == "log" then
    a = string.lower(a or "")
    if a == "clear" then
      if ns.Log.db then ns.Log.db.fights = {} end
      ns.Print("fight log cleared.")
    elseif a == "off" or a == "on" then
      ns.db.logging = (a == "on")
      ns.Print("fight logging: " .. a)
    else
      local n = tonumber(a) or 1
      ns.CopyBox(ns.Log.Report(n))
    end
  elseif cmd == "tendrils" then
    ns.Display.Writhe(true)
    ns.Print("tendrils writhe (this normally happens by itself every 4-15 minutes; /spc set tendrilFx off to disable)")
  elseif cmd == "copy" then
    if ns.lastCopyText then ns.CopyBox(ns.lastCopyText) else ns.Print("run /spc diag first.") end
  elseif cmd == "auras" then
    ns.Print("---- target debuffs the game reports (yours only) ----")
    if not UnitExists("target") then
      DEFAULT_CHAT_FRAME:AddMessage("  no target selected")
    else
      local mine = C.AuraDump("target", "HARMFUL|PLAYER")
      if #mine == 0 then DEFAULT_CHAT_FRAME:AddMessage("  (none listed)") end
      for _, l in ipairs(mine) do DEFAULT_CHAT_FRAME:AddMessage("  " .. l) end
      local e1, u1 = C.FindAura("target", ns.Spells.SWP.name, false, true)
      local e2, u2 = C.FindAura("target", ns.Spells.DP.name, false, true)
      DEFAULT_CHAT_FRAME:AddMessage(string.format("  addon sees Shadow Word: Pain: %s%s   Devouring Plague: %s%s",
        e1 and string.format("%.1fs left", e1 - GetTime()) or "no", u1 and " (hidden)" or "",
        e2 and string.format("%.1fs left", e2 - GetTime()) or "no", u2 and " (hidden)" or ""))
      local st = ns.state and ns.state.target
      if st then
        DEFAULT_CHAT_FRAME:AddMessage(string.format("  addon is using: Pain %s   Plague %s",
          st.swpExp and string.format("%.1fs", st.swpExp - GetTime()) or "none",
          st.dpExp and string.format("%.1fs", st.dpExp - GetTime()) or "none"))
      end
      DEFAULT_CHAT_FRAME:AddMessage("  last cast seen: " .. tostring(ns.lastCastDbg))
    end
    ns.Print("------------------------------------------------------")
  else
    help()
  end
end
