# 📼 Log.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Log.lua`  ·  **Role:** Fight recorder

Records up to 5 fights (`MAX_FIGHTS`), sampled every 0.5 s (`MAX_SAMPLES` 420) plus 8 s after combat, into `ShadowCoachLog`. `/spc log` opens a copy box with a capability header, per-fight summary (health readable or hidden, Pain prompts, SW:D readiness, casts), events and samples.

Hooks: `L.PrePull`, `L.Event`, `L.Cast`, `L.Tick`, `L.Summary`, `L.Report`. It exists so a player can send real-game data back.

## Probe (1.4.0, extended 1.5.0)
`L.Probe(event, text)` counts chat events and combat-log events about misses and keeps one sample line each. The report prints it as "miss-text probe".
