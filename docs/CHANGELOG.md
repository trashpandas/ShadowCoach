# Changelog

## 1.6.1
- **Fixed the "Power Word: Fortitude is missing" reminder that would not go away.** The old check matched only the exact buff name on you and every nearby groupmate, so it failed whenever the game words the buff differently, and it also flagged groupmates the game cannot read (far away or in another zone). The check now (1) still tries the exact names, (2) then matches any buff whose name contains "Fortitude" (and the spell ids, including Prayer of Fortitude), (3) remembers when YOU cast the buff and stays quiet for its duration even if the name never matches, and (4) skips groupmates who are out of range, not visible, or whose buffs cannot be read. The same logic covers Divine Spirit, Inner Fire and Fear Ward.
- `/spc log` now records "buff check: ... missing on ...; buffs seen: ..." the first time a reminder fires, listing the buff names the game reports, so if it ever misfires again we can see exactly why.

## 1.6.0
- **Pain and Plague are now tracked per mob in a pack.** WoW Forever hides mob IDs, and the old stand-in changed every time you switched target, so in a pack (seen in Zul'Farrak) the addon forgot which adds already had Shadow Word: Pain and kept telling you to recast it. The record is now tied to the enemy nameplate each mob is drawn on, which stays put while you tab around. The cast record, the "not on the target" check, time-to-die samples and cleave all use it. A different mob taking over a nameplate slot starts clean, so a new mob is never wrongly shown as having Pain. Limits: it needs enemy nameplates turned on, and a mob that leaves your screen and comes back is treated as new (the addon errs toward recasting, never skipping).
- **Fade only when it can help.** The addon used to say "cast Fade" any time you had aggro while in a group, so questing with one friend far away (or a two-man group where the other player was elsewhere) triggered it constantly. Fade is now suggested only when at least one OTHER group member is within about 40 yards, alive, online, and also in combat. New setting `fadeMinNear` (default 1): `/spc set fadeMinNear 2` for stricter, `0` for the old behaviour, and `/spc set fadeHelp off` to disable Fade entirely.

## 1.5.2
- **Out-of-range label moved onto the icon.** The words "out of range" were added after the spell name, where long names ("Shadow Word: Death [key]") cut them off ("out o..."). The main icon still fades to 30%, and a red "OUT OF / RANGE" label is now drawn centered over it. The spell name line is unchanged.

## 1.5.1
- **Fixed "Shadow Word: Pain is not on the target" when it was.** If the game had shown the Pain debuff on any earlier mob, the addon stopped trusting its own cast record on every later mob where the game hides the debuff, so one second after you cast Pain it said Pain was missing and told you to recast. The addon now judges this per mob: if the game has never shown the debuff on THIS mob, your cast record is trusted until the timer runs out. (Seen on Private Hendel and Stitches; found from a `/spc log`.)
- `/spc log` now has a "combat log" line (events seen, hidden, from me, my Pain/Plague) so we can tell whether this client delivers combat-log data to addons. In the first log it showed no combat-log activity at all.
- Noted: in that log your own mana and health were hidden even before the pull (`mana=?`), so the 1.4.0 mana estimate had nothing to start from. See KNOWN_ISSUES_AND_TODO.

## 1.5.0
- **Combat log reading (Pain and Plague only).** The addon now listens to the combat log for YOUR Shadow Word: Pain and Devouring Plague. A miss or resist, or the debuff being removed (dispelled, expired, overwritten), makes it forget that DoT on the mob so it recommends recasting. The window says "Shadow Word: Pain missed or was resisted: recast it". A DoT being applied sets the timer from the real event. If this client blocks the combat log, nothing breaks; the addon falls back to its own cast timers. Turn off with `/spc set combatLog off`. See RULES_AND_COMPLIANCE for why this is a change from earlier versions.
- **Out-of-range fade.** When the spell the main box recommends is out of range of your target (Mind Blast, Pain, Plague, Shadow Word: Death, Mind Flay, Smite, Silence, wand), the main icon fades to 30% and "out of range" appears next to the name. Turn off with `/spc set rangeFade off`.
- **Removed Time to die and Mana from the target line.** The game hides both in combat, so they were wrong or blank. The line now shows only the profile. (Time to die is still used internally to skip pointless DoTs.)
- Includes everything from 1.4.0 (estimated mana for the wand prompt, chat-line miss probe).

## 1.4.0
- **Low mana now works in combat.** The client hides your own mana while fighting, so the "switch to wand" prompt could never fire. The addon now remembers your last readable mana, subtracts the mana cost of every spell you cast, adds casting regeneration, and uses that estimate. The window says "Low mana (estimated)" and the fight log marks estimated values with `~est`. The thresholds are unchanged (`lowMana` 10% Leveling, 15% Dungeon, 20% Raid; change with `/spc set lowMana 0.2`).
- **Miss-detection probe (log only).** The addon now listens for the game's own chat lines about resisted or missed spells and records what arrives in `/spc log` ("miss-text probe"). Nothing in the rotation uses it yet; this tells us whether reapplying a missed Pain is possible on WoW Forever.
## 1.3.5
- The window and all glows now hide while the world map is open (it was drawing on top of the map).

## 1.3.4
- Shadow Word: Pain: reads the real duration from the spell tooltip (talents can lengthen it) instead of assuming 18s, and waits a 1.5s grace period past the believed end before suggesting it again. Wording is now "has run out" when the timer ended and "not on the target" only when it was never applied.
- The fight log now reports the Pain/Plague durations the addon is using.

## 1.3.3
- Shadow Word: Pain is now only suggested once it has fallen off the target (never refreshed early while it is still ticking).

## 1.3.2
- Fixed the tendril animation: the rare writhe never ran and `/spc tendrils` errored (the code for it had gone missing). Now it works, and a test covers it.

## 1.3.1
- Shadow Word: Death now takes over the MAIN icon in the window when it will kill the target and is off cooldown (and gold-glows its action button). It uses a hidden status-bar comparison, so it works while enemy health is hidden.
- Removed the health-bar line, the side icon and the mini bar. No extra UI; the window is back to its normal size.
- Fixed the fight log repeating "recording stopped".

## 1.3.0
- Shadow Word: Death now works with hidden enemy health. New `Zone.lua` feeds the hidden health values into status bars (the game lets bars take them), so the comparison happens in the bar and Lua never reads the number. Shown as: (1) a white line + faint white zone on the enemy's health bar (nameplate and target frame, ElvUI/Blizzard/others) where Shadow Word: Death is safe; (2) a Shadow Word: Death icon that pops up next to that health bar only when it will kill; (3) a red-gold pulsing glow on the Shadow Word: Death action button in the same situation; (4) a mini health bar with the zone and the same icon inside the ShadowCoach window. Technique credit: the addon Shadowpriest: Execute by goerkel (MIT) uses the same idea; this version is written from scratch. Safety margin is `deathSafety` (default 10%).
- Window is 30 px taller to fit the health bar. `/spc set killZone off` disables the feature. `/spc diag` reports the zone state.

## 1.2.4
- FINDING from the owner's 1.2.3 fight log: WoW Forever hides enemy health (and the player's own mana/health) in combat ("secret" values). Lua cannot compare them, so Shadow Word: Death cannot be decided from health. Tooltip damage (481 at the time) IS readable. Enemy auras are not visible to the addon at all (SWPaura=no on every sample); Pain/Plague timing comes from the cast record, which worked.
- Log now prints which secret-value helper APIs exist (UnitHealthPercent, C_CurveUtil, SetAlphaFromBoolean ...) and records "PREPULL" lines (target health/max/level readable out of combat?) so we can decide how SW:D can be gated.
- Fixed: the target blinking to "none" and back to the same mob wiped the Pain/Plague records (caused "Pain is not on the target"). Same-name target within 4 s that was not dead keeps its records.

## 1.2.3 (includes 1.2.2)
- New fight recorder (`Log.lua`, saved variable `ShadowCoachLog`). Automatically records every fight and 8 s after it, so the kill is captured: target health readability (and whether the value is "secret"), the real Pain/Plague debuff state vs. what the addon believes, the recommendation and reason, SW:D readiness, cleave enemy count, mana, and every cast. Flags `<<SWP-NAG` when it told the player to cast Pain while the real debuff was still up. `/spc log [N]` opens a copy box; `/spc log clear|on|off`. `/spc diag` now ends with the last fight summary. File: `WTF/Account/<ACCOUNT>/SavedVariables/ShadowCoach.lua` (written on /reload or logout).

## 1.2.2
- Removed the pulsing red "SW:D KILL" badge (it did not track the kill state and was confusing). Shadow Word: Death shows as the normal main/next spell when the rotation says it will kill.
- Probable root cause of "keeps telling me to re-apply Pain": the game may hide a debuff's timer from addons. The addon now detects that the debuff IS present even when the timer is hidden, and estimates the expiry from its own cast record or first-sighting time. A present debuff is never reported as missing.
- Cleave: if enemy GUIDs are hidden, nameplate enemies are identified by their nameplate token so other mobs still get Pain/Plague.
- /spc diag now reports: Pain present/hidden, what the addon thinks Pain/Plague/time-to-die are, the current recommendation and why, cleave enemy count, and the last cast seen. Run it WITH a target while in combat.
- Still unverified: whether health is readable (SW:D, time to die). The diag will say.

## 1.2.1
- Tendrils redrawn as shaded, glossy tentacles: dark indigo bodies with mottled violet skin, ridged segments, rim light, specular highlight and curled tips. Three per corner (two along the edges, one curling inward), each its own texture.
- Rare effect: every 4 to 15 minutes (random) one or two corners' tentacles stretch out, drift and settle back while the eye flares. `/spc tendrils` plays it now; `/spc set tendrilFx off` disables it.

## 1.2.0
- New look: the purple bar around the window is gone. "Void Tendrils" now creep in from all four corners and breathe slowly, with a watching eye on top. Art is in `Media/` (custom .tga files).
- Shadowform badge is now centred under the window.
- Fixed: Shadow Word: Death was never suggested. Cause: WoW Forever hides enemy health from addons (as the addon Shadowpriest: Execute by goerle also documents), so the old check could not run. Approach (written from scratch, no code copied): read the spell's tooltip damage (which already includes spell power and talents), keep a 10% safety margin (`deathSafety`), and use the execute threshold when only a health percentage is readable.
- New: "SW:D KILL" badge in the window. A status bar is fed the target's health directly, so it works even when the number is hidden from addons.
- Fixed: Shadow Word: Pain could be suggested again with about 7 seconds left because the aura list briefly blinked empty. The addon now keeps trusting its own cast record for 2 seconds after it last saw the debuff.
- `/spc diag` now also opens a copy box with the text selected: press Ctrl+C, then paste. (`/spc copy` reopens it, `/spc set diagCopy off` disables it.) It now includes Pain timers, health readability and the Shadow Word: Death tooltip.
- Tests: regressions added for the SW:D and Pain fixes.

## 1.1.1
- Fixed: "cast Shadowform" kept showing while already in Shadowform. Detection now checks the stance bar, the aura by name and the buff list by spell id, and only says OFF after it has been off for 1.5 s.
- Shadowform is no longer part of the rotation. It has its own ON/OFF badge under the window; when OFF it flashes and glows the Shadowform button (stance bar or action bar).
- Fixed: Shadow Word: Death was suggested too early and hurt the player when the target survived. It is now suggested only when it will kill: target health is at or below the low end of the spell's tooltip damage, or (if that cannot be read) the target is below 20% health and dying within 6 s. New option `deathExecuteHP`.
- Fixed: Setup "Test glow" did nothing when no target was selected, because the no-target clear erased the glow in the same tick. It now stays lit for 4 s and reports if no button is found.
- Tests: added regressions for all three bugs.

## 1.1.0
- Content profiles: Leveling, Dungeon, Raid (automatic by instance type), with per-setting overrides.
- First-run setup wizard, re-runnable with `/spc setup` or the Setup button.
- Action bar support: ElvUI, Bartender4, Dominos, Blizzard default, plus generic auto-detection.
- Smart Mind Flay clipping, interrupt (Silence) and Fade hints, emergency Power Word: Shield, Vampiric Embrace in groups, buff and drink reminders.
- More reliable debuff tracking (multiple read methods plus own cast ledger).
- Display fixes: clears when the target dies or is deselected, larger themed window, brighter glow.
- License copyright holder set to Rupert Murlocs.

## 1.0.1
- Display and debuff-reading fixes from first live feedback (archived, then deleted on CurseForge).

## 1.0.0
- Initial release: rotation glow, time to die, DoT timers, single target and cleave modes.
