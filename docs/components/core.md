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
`ns.ledger[unitKey][key]`, `ns.cdLedger`, `ns.gcdLedger` remember what the game will not tell us. `unitKey` is the GUID. When the GUID is hidden (WoW Forever) it is the enemy nameplate the mob is drawn on (`P<slot>.<epoch>`; the epoch bumps when a different mob takes the slot, via NAME_PLATE_UNIT_ADDED/REMOVED or a name change), so records survive switching targets inside a pack. With no nameplate it falls back to a per-target counter (target blinks under 4 s keep the ledger). `scanBuffs` (buff reminders) matches exact aura names, then `C.FuzzyBuff` (name contains / spell id), then `ns.buffCast` (our own cast records), and ignores unreadable or out-of-range groupmates. `ns.GroupNearby()` counts nearby group members and how many are in combat (used for Fade).

## Hidden-debuff rule (1.5.1)
`dotExpiry` trusts the cast ledger when the game has never shown that debuff on this specific mob (`ns.auraSeenAt[guid..key]`), not when it has shown it on any mob (`ns.auraSeen`).

## Combat log (1.5.0)
`ns.OnCombatLog` handles `COMBAT_LOG_EVENT_UNFILTERED` for the player's own Pain/Plague only (miss, removed, applied, refresh) and edits the ledger. `ns.missAt` remembers recent misses for the reason text.

## Mana estimate (1.4.0)
When `UnitPower` is hidden, `BuildState` uses `ns.manaKnown` (last readable fraction, time, mana spent since) and `C.ManaRegenCasting()`; `ns.OnCast` adds `C.SpellManaCost(name)` to `spent`. `s.manaEst` marks an estimate.
