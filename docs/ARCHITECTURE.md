# Architecture

[← README](../README.md) · [How it works](HOW_IT_WORKS.md) · [Components](components/README.md)

![Architecture](../assets/architecture.png)

## Design rules

1. **Read-only, draw-only.** No call that casts, targets, binds or sends. Audited before every release.
2. **Pure logic in the middle.** `Rotation.lua` and `TTD.lua` touch no game API, so the mock-game tests cover them.
3. **Unknown is not zero.** Hidden values become `nil` in `Compat.lua`; logic treats `nil` as unknown.
4. **Remember what the game hides.** Ledgers stand in for unreadable debuffs and cooldowns.
5. **Settings are layered.** Defaults, then the content profile, then anything the user pinned.

```mermaid
sequenceDiagram
  participant G as Game
  participant C as Core.Tick (0.1s)
  participant R as Rotation
  participant D as Display
  participant Z as Zone
  G->>C: events, unit data via Compat
  C->>C: BuildState (ledgers, profile)
  C->>R: Queue(state, tp, 2)
  R-->>C: [now, next]
  C->>D: Update
  C->>Z: Update (SW:D gate)
  D-->>G: glow + window (draw only)
```

## Data flow (every 0.1 s)

```
game API ──> Compat.lua (safe reads)
                │
                ▼
          Core.BuildState()  ── merges user settings + content profile (Profiles.lua)
                │              reads target, others, cooldowns, auras, casts, mana, hp
                ▼
          Rotation.Queue(state, tp, 2)   pure logic, returns [now, next]
                │
                ▼
          Display.Update()  ── glows buttons, updates the window
```

`tp` is the time the player will next be able to press a button: the latest of now, the end of the global cooldown and the end of any cast or (smart-clipped) channel.

## Modules

### Compat.lua
- `C.issecret`, `C.num`, `C.str`: guard values that the client may hide from addons (Midnight-style "secret values"). Anything unreadable becomes `nil` so logic never compares a secret.
- `C.SpellInfo`, `C.IsKnown`, `C.Cooldown`, `C.InRange`, `C.CastInfo` (returns kind, name, end time, notInterruptible), `C.IsAddonLoaded`.
- `C.FindAura(unit, name, helpful, mine)`: reads an aura several independent ways (by spell name, by index with a player filter, by index checking the caster, then the classic `UnitAura`). Returns `expiration, unknownFlag, duration`. `nil, false` means genuinely absent; `nil, true` means unreadable.
- `C.AuraDump` is used by `/spc auras`.
- `C.ShadowformActive()` (stance bar, aura by name, buff list by id; true/false/nil), `C.HealthAbs`, `C.SpellDamageLow` (parses the spell tooltip).

### Spells.lua
Spell table keyed by short key (`SWP`, `DP`, `MB`, `SWD`, `MF`, `VE`, `SF`, `SILENCE`, `FADE`, `PWS`, `SMITE`, `SHOOT`, `FORT`, `SPIRIT`, `INNER`, `FEARWARD`). Spells are matched by **name**, so any rank works; ids are only used to ask whether the player knows the spell. Also holds `ns.Defaults` (all saved settings).

### Profiles.lua
`ns.Profiles` (leveling, dungeon, raid) set thresholds and helper toggles. `ns.BuildOpts()` copies the saved settings and overlays the active profile for any key the user has **not** pinned in `db.user`. `ns.ResolveProfile("auto")` uses `IsInInstance()`: raid → raid, party → dungeon, otherwise leveling.

### TTD.lua
Per-GUID sliding window (10 s) of health fraction; least-squares slope; `ttd = hp / -slope`. Needs ≥3 samples spanning ≥1.5 s. Resets a unit if its health jumps up. Returns `nil` when unknown or not dropping (treated as "long fight" by the rotation).

### Rotation.lua
`R.Recommend(state, tp)` returns `{key, unit?, why, title?}` or `nil`. `R.Queue` simulates pressing the recommendation (applies DoTs, cooldowns, Weakened Soul, time step) to predict the following spell. No game API calls.

### Display.lua
- Bar discovery: named button patterns per bar addon (`namesFor`), plus a generic `EnumerateFrames` scan (every 3 s at most) for anything that looks like an action button (`GetSpellId`, `_state_action`, or numeric `action`). Resolves a button's spell via LibActionButton `GetSpellId()` or `GetActionInfo`.
- Glow: own non-secure frames anchored to the button (thick pulsing gold frame + fill + halo; softer blue for the next spell).
- Floating window: themed violet border, header with mode and Setup buttons, big icon with gold frame, spell name with keybind, profile label (time-to-die and mana were removed in 1.5.0), DoT timers; the main icon fades when out of range, next-spell row, reason line.
- `D.Test(key)` lights a spell for 4 s (used by the wizard). `D.ClearWindow()` resets text only; `D.Clear()` also hides glows (used when disabled/dead) so no-target ticks cannot erase the test glow.
- Shadowform badge (`f.sf`) under the window, `D.UpdateShadowform`; stance buttons (`StanceButton`, `ElvUI_StanceBarButton`, `BT4StanceButton`, `DominosStanceButton`) are registered so the Shadowform button can glow.

### Setup.lua
Five-page wizard: welcome, action bars (with live button counts and Test glow), content and mode, helpers and glow brightness, finish. Works on a copy (`W`) and only writes on Finish. Setting values that differ from the chosen profile are pinned in `db.user`.

### Core.lua
Events, saved variables, `BuildState`, `Tick`, ledgers.
- **Ledgers** (fallbacks when the game hides data): `ns.ledger[unitKey][key]` remembers when the player cast Pain/Plague; `ns.cdLedger[key]` remembers cooldown ends; `ns.gcdLedger` approximates the global cooldown. `unitKey` is the GUID, or a per-target stand-in (`"T"..targetEpoch`) when the GUID is hidden.
- `dotExpiry` prefers the real aura, and trusts the ledger when the aura was never readable this session, is flagged unreadable, or was cast <1 s ago.
- Smart clip: when channeling Mind Flay and the profile has `smartClip`, `tp = channelEnd - 1.0`.
- Auto mode: gathers enemies from nameplate units; switches to cleave when enough other enemies are in combat.
- **DoT durations:** the game hides enemy debuffs, so `ns.RefreshDurations` reads the real Pain/Plague length from the spell tooltips (talents can lengthen them) and uses it for ledger expiries.
- **Pain rule:** `Rotation.painGone` only recommends Shadow Word: Pain once the believed timer is over by `swpGrace` seconds (default 1.5), or it was never applied. It never refreshes early.
- **Target blinks:** a target that drops to none and returns with the same name within 4 s does not reset the ledger.
- **World map:** `Display.Update` hides the window and all glows while `WorldMapFrame` is shown (read-only check).
- Buff scan (out of combat, every 2 s) for Fortitude, Divine Spirit, Inner Fire, Fear Ward on tanks.

### Zone.lua (Shadow Word: Death "kill zone")
WoW Forever hides enemy health from addons in combat (secret values), so Lua cannot compare it with the damage Shadow Word: Death will do. Zone lets the game do the comparison inside a status bar and never reads the result:
- A **gate** is a clipping frame holding a very long invisible `StatusBar` anchored to the right. `SetMinMaxValues(0, UnitHealth("target"))` takes the hidden health; `SetValue(safeDamage)` takes a plain number (tooltip damage times `1 - deathSafety`). The bar is full only when health is at or below the safe damage.
- A holder frame is anchored to the right edge of the bar's fill texture. When the bar is full the holder sits inside the clipping window and is visible; otherwise it is pushed far outside and clipped away.
- Two gates are used: one covers the window's main icon area with a Shadow Word: Death panel (`Z.AttachWindow`), and one glows each Shadow Word: Death action button (`gateFor`). Both only show when the spell is off cooldown.
- The idea comes from the addon Shadowpriest: Execute (MIT, by goerkel); this code is written from scratch. Everything only draws.

### Log.lua (fight recorder)
Records up to 5 fights (`MAX_FIGHTS`), sampled every 0.5 s (`MAX_SAMPLES` 420) and for 8 s after combat ends, into the `ShadowCoachLog` saved variable. `/spc log` shows a copy box. A report lists client API capabilities, a per-fight summary (health readable or hidden, Pain prompts, Shadow Word: Death readiness, casts), events and samples. It exists so a player can send real-game data back to the developer.

### Slash.lua
`/spc` commands, option tables (`NUMERIC`, `BOOLEAN`), `diag`, `auras`. `/spc set` pins the key in `db.user`.

## Saved variables
`ShadowCoachDB` holds settings; `ShadowCoachLog` holds recorded fights.

## Settings (`ShadowCoachDB`)
See `ns.Defaults` in `Spells.lua`. Notable: `setupDone`, `mode` (auto/single/cleave), `content` (auto/leveling/dungeon/raid), `barAddon` (auto/elvui/bartender4/dominos/blizzard/other), `user` (pinned keys), `point` (window position).

## Load order (TOC)
Compat, Spells, Profiles, TTD, Rotation, Display, Zone, Setup, Core, Log, Slash. Files share state through the addon namespace table `ns` (second vararg).
