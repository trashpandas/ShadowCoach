# ⌨️ Slash.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Slash.lua`  ·  **Role:** /spc commands and diagnostics

Parses `/spc` (see [SETTINGS](../SETTINGS.md)), holds the `NUMERIC` and `BOOLEAN` option tables used by `/spc set`, builds `diag` output, and provides `ns.CopyBox` (a select-all text box for Ctrl+C). `/spc set` pins the key in `db.user` so profiles stop overriding it.
