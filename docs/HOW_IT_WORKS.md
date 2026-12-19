# 🧠 How ShadowCoach works

[← README](../README.md) · [Architecture](ARCHITECTURE.md) · [Components](components/README.md)

This page explains the ideas. [ARCHITECTURE](ARCHITECTURE.md) lists the modules; [components/](components/README.md) goes function by function.

## 1. The one-line summary

Ten times a second the addon reads what it is allowed to see, builds a plain table called the **state**, hands it to a pure function that returns "press this, then that", and draws the answer.

```mermaid
flowchart LR
  A[WoW API] --> B[Compat: safe reads]
  B --> C[Core.BuildState]
  P[Profiles + settings] --> C
  C --> D[Rotation.Queue]
  T[TTD] --> C
  D --> E[Display: glow + window]
  C --> F[Zone: SW:D gate]
  C --> G[Log: recorder]
```

## 2. The update loop

`Core.Tick` runs from an `OnUpdate` frame every 0.1 s:

1. Skip if disabled, dead, wrong class, or the world map is open.
2. `BuildState()` collects target, other enemies, cooldowns, casts, mana, health, buffs.
3. `Rotation.Queue(state, tp, 2)` returns the next two spells.
4. `Display.Update` glows the buttons and refreshes the window.
5. `Zone.Update` decides whether Shadow Word: Death should take over.
6. `Log` samples the state if recording.

`tp` is "the time you will next be able to press a button": the latest of now, the end of the global cooldown, and the end of any cast or smart-clipped channel. Every decision is evaluated at `tp`, not at "now", so the glow is already on the right spell when the GCD ends.

## 3. The rotation

The engine in `Rotation.lua` is **pure logic**: no game calls, just a state table in and a recommendation out. That is what makes it testable without WoW. In priority order (details and reasons in [ROTATION_DESIGN](ROTATION_DESIGN.md)):

| Step | Action | When |
|---|---|---|
| 1 | Fade / Power Word: Shield | optional survival prompts (aggro with a nearby groupmate also fighting, low health) |
| 2 | Buffs, drink, wand | no target, or mana below the limits |
| 3 | Silence | an interruptible enemy cast, if enabled |
| 4 | Mind Blast pre-cast | out of combat with a target |
| 5 | Shadow Word: Pain | never applied, or run out past the grace, and the mob lives long enough |
| 6 | Devouring Plague | off cooldown and the mob lives long enough (cleave: soonest-dying enemy) |
| 7 | Mind Blast | off cooldown |
| 8 | Shadow Word: Death | it will kill the target (see the gate) and your health is safe |
| 9 | Vampiric Embrace | in groups once Pain is up, if enabled |
| 10 | Mind Flay | filler (Smite or wand as fallbacks) |

`Queue` then pretends you pressed the first answer (applies the DoT, starts the cooldown, advances time) and asks again, producing the **next** spell.

### Cleave mode
With enough other enemies in combat the engine walks every enemy: Pain on each lacking it (up to `cleaveMaxDots`), Devouring Plague on the one with the lowest time-to-die. Auto mode switches by counting nameplate units in combat.

### Time to die
`TTD.lua` keeps a 10 s window of health fractions per GUID and fits a line. Needs 3 samples over 1.5 s. If health is hidden or not dropping it returns `nil`, which the rotation treats as a long fight.

## 4. Coaching with hidden information

WoW Forever hides enemy debuffs and health from addons in combat. The addon therefore never *asks* the game "is Pain on the target?" as its only source.

### The cast ledger
When **you** cast Pain or Plague, `Core` writes `ledger[unit][key] = castTime`. Expiry is `castTime + duration`. The real aura is preferred whenever it is readable; the ledger is trusted when the aura is unreadable or was cast under a second ago.

### Durations from the tooltip
Talents change DoT lengths. `ns.RefreshDurations` parses "over N sec" from the spell tooltip every 20 s and uses that (accepted between the default and default + 15 s, unless the real aura taught a value first). This fixed the early "Pain is not on the target" prompts in 1.3.3.

### The Pain rule
```
painGone(unit, tp) = never applied  OR  tp >= expiry + swpGrace (1.5 s)
```
Pain is **never** refreshed early. Wording distinguishes "has run out" from "is not on the target".

### Combat log and misses (1.5.0)
`Core.OnCombatLog` listens for four events from your own casts of Pain and Plague: `SPELL_MISSED` and `SPELL_AURA_REMOVED` delete that DoT's ledger entry (and a miss flags it so the reason reads "missed or was resisted"), `SPELL_AURA_APPLIED` / `SPELL_AURA_REFRESH` write the entry from the real event. Everything is skipped if the client hides the values. Chat-line probes for the same information are recorded in `/spc log` ("miss-text probe").

### Hidden mana (1.4.0)
Your own mana is hidden in combat. `BuildState` keeps the last readable fraction, subtracts the cost of each spell cast since (`C.SpellManaCost`) and adds casting regeneration (`C.ManaRegenCasting`). `s.manaEst` marks an estimate, which drives the wand prompt.

### Out of range (1.5.0)
`Display.Update` asks `C.InRange(spell, "target")` for the recommended spell and fades `f.main` to 30% when it is out of range.

### Target blinks
If the target drops to none and returns with the same name within 4 s, the ledger is kept. Tab-targeting back and forth does not reset anything.

## 5. The Shadow Word: Death gate

![Gate diagram](../assets/gate.png)

Shadow Word: Death only deserves a prompt when it will **kill**. That needs enemy health, which Lua cannot compare when it is hidden. The trick: let the game compare it inside a `StatusBar` and only look at where a frame ends up.

1. Create a clipping frame, with a 10,000 px wide invisible `StatusBar` inside it.
2. `SetMinMaxValues(0, UnitHealth("target"))` hands the hidden number to the bar without Lua reading it.
3. `SetValue(safeDamage)` with `safeDamage = tooltipDamage * (1 - deathSafety)`: a plain number.
4. A holder frame is anchored to the right edge of the bar's fill. Bar full means health ≤ damage, so the holder sits inside the clip window and is visible. Otherwise it is far outside and clipped away.
5. Two gates exist: one over the window's main icon (a Shadow Word: Death takeover panel) and one glow per SW:D action button. Both also require the spell to be off cooldown.

When health **is** readable, the normal rotation tiers apply: absolute health below damage, else health fraction below `deathExecuteHP`.

Credit for the idea: *Shadowpriest: Execute* by goerkel (MIT). This code is original.

## 6. Drawing, and nothing else

`Display.lua` creates its own non-secure frames anchored to the action buttons. It never changes a button, never registers a binding, and hides everything when the world map opens. See [RULES_AND_COMPLIANCE](RULES_AND_COMPLIANCE.md).

## 7. Settings and profiles

`ns.BuildOpts()` copies saved settings and overlays the active profile (Leveling, Dungeon, Raid) for any key you have not **pinned** by changing it yourself. `auto` follows `IsInInstance()`. Full list in [SETTINGS](SETTINGS.md).

## 8. How it is tested

A Python harness embeds Lua via `lupa` and fakes the WoW API in three modes (plain, modern, secret). `smoke.py` loads the whole addon, fires events and ticks, and fails on any Lua error; `test_logic.py` checks the rotation directly. See [TESTING](TESTING.md).
