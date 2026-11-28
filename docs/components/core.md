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
