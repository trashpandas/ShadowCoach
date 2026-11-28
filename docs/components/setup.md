# 🧙 Setup.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Setup.lua`  ·  **Role:** First-run wizard

Five pages: welcome, action bars (live button counts and Test glow), content and mode, helpers and glow brightness, finish. Works on a copy of the settings and writes only on **Finish** (`S.Apply`); `S.Cancel` discards. Values that differ from the chosen profile are pinned in `db.user`.

Entry points: `S.Show`, `S.Apply`, `S.Cancel`. Helper widgets (`border`, `text`, `button`, `checkbox`, `radio`) keep the pages consistent.
