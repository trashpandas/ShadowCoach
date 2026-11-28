# 📖 Spells.lua

[← Components](README.md) · [Architecture](../ARCHITECTURE.md) · [How it works](../HOW_IT_WORKS.md)

**File:** `addon/ShadowCoach/Spells.lua`  ·  **Role:** Spell table and default settings

## Contents
- `ns.Spells`: keyed table (`SWP`, `DP`, `MB`, `SWD`, `MF`, `VE`, `SF`, `SILENCE`, `FADE`, `PWS`, `SMITE`, `SHOOT`, `FORT`, `SPIRIT`, `INNER`, `FEARWARD`) with name, short label, fallback duration/cooldown/cast time and rank ids.
- `ns.SpellOrder`, `ns.CooldownKeys`, `ns.NameToKey`: scan order and lookups.
- `ns.Defaults`: every saved setting and its default (see [SETTINGS](../SETTINGS.md)).

## Rules
Spells are matched by **name**, so any rank works; ids only ask the client whether you know the spell. Durations here are fallbacks; the real values are learned in game.
