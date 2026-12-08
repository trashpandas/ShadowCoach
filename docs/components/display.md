# 🖥️ Display.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Display.lua`  ·  **Role:** Bar discovery, glow, floating window

## Parts
- **Bar discovery**: `namesFor` patterns per bar addon plus `genericScan` of frames that look like action buttons (at most every 3 s). `D.KeyFor` maps a button to a spell key.
- **Glow**: `getGlow`, `showGlow`, `hideGlow`: non-secure frames anchored to buttons. Gold = now, blue = next.
- **Window**: `D.Create` builds the themed frame (tentacles, eyes, icon, keybind, timers, reason). `D.Update` refreshes it.
- **Effects**: `D.Writhe` plays the rare tendril animation; `D.UpdateShadowform` the badge.
- **Map**: `mapOpen()` hides everything while `WorldMapFrame` is shown.

| Function | Purpose |
|---|---|
| `D.Update` | Per-tick draw |
| `D.Test(key)` | Light a spell for 4 s (wizard) |
| `D.Clear` / `D.ClearWindow` | Hide glows too / text only |
| `D.ApplyOptions` | Apply lock, scale, visibility |
| `D.Rescan`, `D.Counts` | Re-find bars, report button counts |

## Gotchas
Frames are never secure and never parented to protected buttons, which keeps the addon legal in combat.

## Range fade and line text (1.5.0)
`RANGED` lists spells that need range. When the recommended one is out of range of the target, `f.main` alpha is 0.3 and a red "OUT OF / RANGE" label (`f.oor`) is drawn over the icon (it used to be appended to the name, which long names cut off). The target line shows only the profile (time-to-die and mana were removed).
