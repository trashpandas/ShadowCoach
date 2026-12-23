# Known issues, unverified items and backlog

## Unverified in the real game (highest priority to check)
1. **Debuff reading.** v1.0 wrongly said "Shadow Word: Pain is not on the target". 1.1 reads auras several ways and falls back to its own cast ledger, but the player has not yet confirmed the fix. Ask for `/spc auras` output with Pain on the target.
2. **TOC interface number.** `## Interface: 16001, 16002, 16000, 120105, 11509` is a guess covering several clients. Confirm with `/dump (select(4, GetBuildInfo()))` in game, then trim the list.
3. **Spell ids.** Spells are matched by name. Shadow Word: Death's id is unknown. Devouring Plague's cooldown is learned from the API.
4. **Bar detection.** Named patterns exist for Blizzard, ElvUI, Bartender4, Dominos. Others (NDui, Tukui, SpartanUI, Neuron) rely on the generic scan, untested on real clients. The wizard shows button counts and a Test glow so the player can check.
5. **Setup wizard** in the real client (layout, clicks) has only been exercised in the mock.
6. **Secret values.** Unknown whether WoW Forever hides health/aura data. All reads are guarded, but behaviour in that case is only simulated.
7. **Cleave / auto mode** needs enemy nameplates turned on (Shift+V by default, or the game option).
8. **Profile numbers** (min time-to-die, drink thresholds) are reasoned defaults, not measured.

## Fixed in 1.6.1 (please confirm in game)
- Fortitude "missing" reminder persisting when the buff was on: looser matching, cast memory, unreadable groupmates skipped. If it still shows, send `/spc log`: the "buff check" line lists the buff names the client reports.

## Fixed in 1.6.0 (please confirm in game)
- Pain forgotten between targets in a pack (hidden GUIDs): records now keyed by nameplate slot. Unverified: that this client keeps a mob on the same `nameplateN` token while you tab between mobs and that NAME_PLATE_UNIT_ADDED/REMOVED fire. A mob that leaves the screen and returns counts as new. Needs enemy nameplates on.
- Fade prompted constantly when questing in a 2-man group: now needs a nearby groupmate who is also in combat (`fadeMinNear`).

## Fixed in 1.2.0 (please confirm in game)
- SW:D never suggested (health hidden): tooltip damage + safety margin, kill badge via status bar. Ask for `/spc diag` with a target to see which health tier is active.
- Pain re-suggested at 7 s left: aura flicker guard.
- Unverified: whether a status bar accepts a hidden health value on this client; the badge simply stays hidden if not.
- Unverified: tendril art look/size in the real client (corner size 88, overhang 16).

## Fixed in 1.1.1 (please confirm in game)
- Shadowform false "not active" warning; Shadowform moved to a badge. If the badge still says OFF while in form, ask for `/dump GetShapeshiftForm()` and `/spc auras`.
- Shadow Word: Death only when it kills. Check the tooltip-parsing assumption (`"N to M"` damage text) in game; if SW:D never gets suggested, the fallback is target below 20% health.
- Setup "Test glow".

## Fixed so far
- Display froze after the mob died or target cleared (nil crash swallowed by pcall): fixed, shows "No target".
- Name text overlapped the Next icon, glow too dim, window too small: redesigned.
- Wizard crashed on open (working copy built after UI): fixed.
- Keybind text function in mock: guarded.

## Backlog (ideas offered to the player, none started)
- Minimap button / data-broker launcher
- Optional sound cue when the suggestion changes or a DoT drops
- Pull report: DoT uptime %, wasted Mind Blast time, mana at end
- In-game short tutorial for new Shadow Priests
- Per-boss tweaks in the raid profile
- CurseForge screenshots and a short GIF
- Public GitHub repo plus automatic packaging and upload on tag
- Localisation (English only now)
- Possible: Vampiric Touch / newer spells if WoW Forever adds them
- Possible: use `Improved Mind Flay` info to alter clipping once verified

## Process notes
- Every change: run tests, run the compliance grep, bump version, update changelog, rebuild zip.

## 1.3.0 (please confirm in game)
- ROOT CAUSE of "SW:D never recommended": WoW Forever hides enemy health in combat (secret values). Comparisons in Lua are impossible; time to die and the "skip DoT on dying mob" logic also cannot work in combat. Pain/Plague timing relies on the cast record (enemy auras are not visible to the addon).
- SW:D is now handled by Zone.lua (status bars do the comparison; white line + icon + button glow). It is NOT part of the Lua rotation order, so it will not appear as the "main/next spell" in the window text; it appears as the gated icon/glow. Unverified in the real client: nameplate/target-frame host detection for non-Blizzard/ElvUI bars, window layout (176 px tall), glow gate alignment on buttons.
- Ideas: derive time to die from other sources; optional sound when the kill zone is entered.

## Added 1.5.1
- Own mana and health can be hidden even out of combat (`mana=?`, `myhp=?` before the pull in a real log), so the 1.4.0 mana estimate has no starting value. Idea: use the status-bar gate (as in Zone.lua) to draw a "low mana: wand" panel without reading the number.
- The combat log may not reach addons on this client (no events in the first 1.5.0 log). `/spc log` now reports counts.
