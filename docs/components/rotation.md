# 🎯 Rotation.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Rotation.lua`  ·  **Role:** Pure recommendation logic

## Contract
No game API calls. Input is a state table; output is `{key, unit?, why, title?}`.

| Function | Purpose |
|---|---|
| `R.Recommend(state, tp)` | Best action at time `tp` |
| `R.Queue(state, tp, n)` | Applies each recommendation to a cloned state and asks again to get the following spell |
| `painGone(u, tp, o)` | True when Pain was never applied or `tp >= swpExp + swpGrace` |
| `worth` | Is the mob going to live long enough for a DoT |

## Priority
Survival prompts → Silence → Pain → Plague → Mind Blast → Shadow Word: Death → Vampiric Embrace → Mind Flay. See [ROTATION_DESIGN](../ROTATION_DESIGN.md).

## Testing
`tests/test_logic.py` drives this module directly.
