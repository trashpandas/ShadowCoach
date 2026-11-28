# 🧰 Compat.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Compat.lua`  ·  **Role:** Safe wrappers over the game API

## Why it exists
WoW Forever may hand addons "secret values" that error if compared or used in arithmetic. Every read goes through here so the rest of the code only ever sees a real number, string or `nil`.

## Public functions
| Function | Purpose |
|---|---|
| `C.num`, `C.str` | Return the value only if it is a real, non-secret number or string |
| `C.SpellInfo`, `C.SpellName`, `C.IsKnown` | Spell lookups across old and new client APIs |
| `C.BaseCooldown`, `C.Cooldown`, `C.InRange` | Cooldown and range reads |
| `C.FindAura`, `C.FindAnyAura`, `C.AuraDump` | Read an aura several independent ways. `nil,false` = absent, `nil,true` = unreadable |
| `C.HealthFrac`, `C.PowerFrac`, `C.HealthAbs` | Health and power, `nil` when hidden |
| `C.Guid`, `C.Name` | Unit identity |
| `C.CastInfo` | Kind, name, end time, not-interruptible |
| `C.ShadowformActive` | true / false / nil via stance bar, aura name, buff list |
| `C.SpellDescription`, `C.SpellDamageLow`, `C.SpellDuration` | Parse numbers from the spell tooltip |
| `C.IsAddonLoaded`, `C.Try` | Misc helpers |

## Gotchas
- Returning `nil` for "unknown" is deliberate; callers treat it as unknown, not zero.
- Tooltip parsing uses patterns like "over N sec"; localisation would need new patterns.
