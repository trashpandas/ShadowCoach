# Decisions and owner preferences

## Owner preferences
- Compliance is the top priority; suggest-only, the player presses every key.
- Bars: ElvUI primary; also Bartender4, Dominos, Blizzard default; auto-detect others.
- Content: leveling and dungeons first, raids supported.
- Display: floating window with icon, time to die, DoT timers, mana and Shadowform warnings, plus action bar glow.
- License MIT; copyright holder and author **Rupert Murlocs**; third-party distribution allowed.
- **No other personal name, email or employer anywhere** in the addon, docs or CurseForge.
- OK with an in-game diagnostic command (`/spc diag`).
- Wants to iterate and bug-fix together; this bundle exists so a new session can resume.

## Design decisions
- Match spells by name, not id, so ranks and unknown ids do not matter.
- Every API read passes through Compat with a ledger fallback, so hidden or odd data never crashes the tick or shows false "missing" warnings.
- Profiles supply defaults; anything the user sets is pinned and wins.
- Pure-logic modules (Rotation, TTD) kept free of game API for testability.
- The tick loop is wrapped in pcall and prints an error once instead of spamming or freezing silently.
- No automation, ever: no secure templates, no macros, no keybind changes.

## 1.2.0
- Border style chosen by the owner: **Void Tendrils** (animated corner tendrils plus a watching eye). Alternatives offered: Gothic Filigree, Eldritch Eyes, Rune Circle.
- Owner approved reading the Shadowpriest: Execute addon (goerle, MIT). The zip could not be fetched here, so SW:D logic was written from its public description, no code taken.
- `/spc diag` copies via a pre-selected edit box because addons cannot write to the clipboard.
