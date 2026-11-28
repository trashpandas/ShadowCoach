# ⏳ TTD.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/TTD.lua`  ·  **Role:** Time-to-die estimator

## Algorithm
Per-GUID sliding 10 s window of health fraction, least-squares slope, `ttd = hp / -slope`. Needs at least 3 samples spanning 1.5 s; resets when health jumps up.

| Function | Purpose |
|---|---|
| `T.Sample(guid, frac, now)` | Record a sample |
| `T.Estimate(guid)` | Seconds to live, or `nil` if unknown or not dropping |
| `T.Reset`, `T.Prune` | Clear one unit or drop stale ones |

`nil` is treated by the rotation as a long fight.
