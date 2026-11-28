# CLAUDE.md: resume instructions for ShadowCoach

Read this file first when picking the project back up in a new session. It tells you what exists, what to read, how to run the tests, and what is still unverified.

## What this project is

**ShadowCoach** is a World of Warcraft addon for **WoW Forever** (Blizzard's Classic-plus game, client build 1.60.1.x). It coaches a **Shadow Priest** through the rotation: it glows the spell to press next on the player's action bars, shows the spell after that, estimates time-to-die, tracks Shadow Word: Pain / Devouring Plague timers and gives a one-line reason for every suggestion.

The player is new to Shadow Priest, uses **ElvUI**, and plays leveling and dungeons (raids later). Copyright and author name on the addon and its license is **Rupert Murlocs**.

Current version: **1.3.5** (uploaded to CurseForge; also published on GitHub). See `docs/CHANGELOG.md`.

## Hard rules (do not break these)

1. **Compliance first.** The addon only READS game state and DRAWS highlights. It must never call anything that casts, targets, uses items, changes keybinds, presses buttons, sends messages or touches protected/secure frames. See `docs/RULES_AND_COMPLIANCE.md`. Before every release run the grep audit in `docs/TESTING.md`.
2. **Never put the owner's personal name or employer anywhere** (addon files, docs, CurseForge text, license, TOC). The only name used is **Rupert Murlocs**. The owner asked for this explicitly. Do not reintroduce any other name, email address or organisation.
3. **Do not claim things are verified when they are not.** The addon has only been tested against a simulated game, plus a few rounds of live feedback from the player. See `docs/KNOWN_ISSUES_AND_TODO.md`.
4. **Ask before public actions.** Uploading to CurseForge, changing the project page, deleting files there: ask first and wait for a clear yes.

## Reading order

1. `README.md`: overview and file map
2. `docs/ARCHITECTURE.md`: how the code is organised and how data flows
3. `docs/ROTATION_DESIGN.md`: the rotation, why it is shaped this way, profiles
4. `docs/RULES_AND_COMPLIANCE.md`: the rules and how the addon stays inside them
5. `docs/KNOWN_ISSUES_AND_TODO.md`: what is unverified, open bugs, backlog
6. `docs/TESTING.md`: how to run the simulated-game tests and the compliance audit
7. `docs/CURSEFORGE.md`: project state, how uploads were done, browser quirks
8. `docs/RESEARCH_NOTES.md`: sources and what was confirmed or not
9. `docs/DECISIONS.md`: user preferences and design decisions
10. `docs/CHANGELOG.md`: version history

## First steps in a resumed session

1. Unzip the bundle. The addon source is in `addon/ShadowCoach/`.
2. Install a Lua runtime for tests: `pip install lupa --break-system-packages`.
3. Run the tests (commands in `docs/TESTING.md`). They should all pass with `errors: 0`.
4. Ask the player what they saw in game since the last session. The most useful thing is the output of `/spc diag` and, if debuffs look wrong, `/spc auras`.
5. Fix, re-test, bump the version in `ShadowCoach.toc`, update `docs/CHANGELOG.md`, rebuild the zip, then ask about uploading to CurseForge.

## Working conventions

- Keep each Lua file focused (see the file map in `README.md`). `Rotation.lua` and `TTD.lua` are pure logic with no game API calls, so they can be unit-tested.
- Anything that reads the game API goes through `Compat.lua` so a hidden ("secret") or differently shaped value degrades gracefully instead of erroring.
- Lua target is **5.1 semantics** (WoW). Do not use `goto`, integer division `//`, bit operators or `table.unpack` without a fallback. The test runner uses a newer Lua, so keep to 5.1 syntax by hand.
- User-facing text in the addon should be plain English for a beginner.
- Deliver the final zip to the user with `SendUserFile`. Files for the browser upload must be copied to `/home/claude` first (the browser upload tool rejects `/mnt/user-data/outputs`).
