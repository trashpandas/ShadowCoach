# 💀 Zone.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Zone.lua`  ·  **Role:** Shadow Word: Death kill gate

## Idea
Let the game compare hidden health inside a StatusBar and only draw. Full explanation with diagram: [HOW_IT_WORKS](../HOW_IT_WORKS.md#5-the-shadow-word-death-gate).

| Function | Purpose |
|---|---|
| `invisibleBar`, `newGate`, `edges` | Build the clipping frame and the 10,000 px bar |
| `feed`, `setGate` | Feed max (hidden HP) and value (safe damage) |
| `Z.AttachWindow` | Takeover panel over the main icon |
| `gateFor` | Glow for one Shadow Word: Death button |
| `Z.Update(s)` | Needs `killZone`, known SWD, `useDeath`, damage number, live target |
| `Z.HideAll` | Hide when idle or map open |

Safe damage = `swdDmg * (1 - deathSafety)`. Ready = cooldown ends within 0.3 s.

Idea credit: *Shadowpriest: Execute* by goerkel (MIT); code original.
