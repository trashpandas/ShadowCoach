# ⚙️ Core.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Core.lua`  ·  **Role:** State, events, ledgers, tick loop

| Function | Purpose |
|---|---|
| `ns.BuildState` | Assemble the state table the rotation consumes |
| `ns.Tick` / `onUpdate` | 0.1 s loop that calls rotation, display, zone, log |
| `ns.OnCast` | Write the cast ledger when you cast Pain/Plague/etc |
| `dotExpiry` | Prefer the real aura, else the ledger |
| `ns.RefreshDurations` | Read DoT lengths from tooltips |
| `ns.RefreshKnown` | Which spells you know |
| `scanBuffs`, `isTank` | Out-of-combat reminders |
| `ns.SetMode`, `ns.ResetDB`, `ns.Print` | Utilities |

## Ledgers
`ns.ledger[unitKey][key]`, `ns.cdLedger`, `ns.gcdLedger` remember what the game will not tell us. `unitKey` is the GUID or a per-target stand-in when the GUID is hidden. Target blinks under 4 s keep the ledger.

## Hidden-debuff rule (1.5.1)
`dotExpiry` trusts the cast ledger when the game has never shown that debuff on this specific mob (`ns.auraSeenAt[guid..key]`), not when it has shown it on any mob (`ns.auraSeen`).

## Combat log (1.5.0)
`ns.OnCombatLog` handles `COMBAT_LOG_EVENT_UNFILTERED` for the player's own Pain/Plague only (miss, removed, applied, refresh) and edits the ledger. `ns.missAt` remembers recent misses for the reason text.

## Mana estimate (1.4.0)
When `UnitPower` is hidden, `BuildState` uses `ns.manaKnown` (last readable fraction, time, mana spent since) and `C.ManaRegenCasting()`; `ns.OnCast` adds `C.SpellManaCost(name)` to `spent`. `s.manaEst` marks an estimate.
