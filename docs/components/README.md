# 🧩 Components

[← README](../../README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

One page per Lua file, in load order.

| # | Module | Role |
|---|---|---|
| 1 | [Compat](compat.md) | Safe reads, secret-value guard, tooltip parsing |
| 2 | [Spells](spells.md) | Spell table and defaults |
| 3 | [Profiles](profiles.md) | Leveling / Dungeon / Raid |
| 4 | [TTD](ttd.md) | Time to die |
| 5 | [Rotation](rotation.md) | Pure recommendation logic |
| 6 | [Display](display.md) | Glow and floating window |
| 7 | [Zone](zone.md) | Shadow Word: Death gate |
| 8 | [Setup](setup.md) | Wizard |
| 9 | [Core](core.md) | State, ledgers, tick loop |
| 10 | [Log](log.md) | Fight recorder |
| 11 | [Slash](slash.md) | Commands |

```mermaid
flowchart TD
  Compat --> Core
  Spells --> Profiles --> Core
  TTD --> Core
  Core --> Rotation --> Display
  Core --> Zone
  Core --> Log
  Setup --> Display
  Slash --> Setup
```
