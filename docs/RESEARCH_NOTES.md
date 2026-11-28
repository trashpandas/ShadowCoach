# Research notes

## Sources used
- Method.gg WoW Forever Shadow Priest Rotation & Playstyle: the priority list (confirmed by reading the page). https://www.method.gg/wow-forever/class-guides/shadow-priest/rotation-and-playstyle
- Blizzard UI Add-On Development Policy (forum post, 2018): addon rules (confirmed).
- Community forum threads on rotation-helper addons: consensus that suggest-only helpers are accepted; not official staff statements.
- PC Gamer (May 2025): Blizzard comments on combat addon restrictions in the modern client. Context only.
- Warcraft Wiki API pages: aura, cooldown, cast and nameplate APIs. Names and shapes differ by client, hence the multi-path reads in `Compat.lua`.
- Addon structure references: TOC format, SavedVariables, namespace vararg, CurseForge packaging.

## Confirmed
- The rotation priority list and cleave note (Devouring Contagion target = soonest to die).
- Addon policy points listed in `RULES_AND_COMPLIANCE.md`.

## Not confirmed
- WoW Forever TOC interface number and exact client API surface.
- Whether secret values apply in WoW Forever.
- Exact cooldowns/ranks (learned at runtime).
- The "Improved Mind Flay" damage ramp (single third-party mention).
- The reason Method ranks Mind Flay last (explained in `ROTATION_DESIGN.md` by general reasoning).
