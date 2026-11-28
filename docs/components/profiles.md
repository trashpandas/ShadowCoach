# 🎭 Profiles.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Profiles.lua`  ·  **Role:** Leveling / Dungeon / Raid profiles

## What it does
Each profile sets thresholds (minimum time-to-die for DoTs, mana limits, helper toggles). `ns.BuildOpts()` copies saved settings and overlays the active profile for keys you have not pinned in `db.user`.

| Function | Purpose |
|---|---|
| `ns.ResolveProfile(choice)` | `auto` maps raid → raid, party → dungeon, else leveling |
| `ns.EffectiveProfile()` | The profile in force right now |
| `ns.BuildOpts()` | Merged options table passed to the rotation |
