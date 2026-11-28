# ShadowCoach

A rotation coach for **Shadow Priests** in **WoW Forever** (client 1.60.1). It glows the spell you should press next on your action bars, shows the spell after that, and tells you why in plain English. You still press every key yourself.

- Current version: **1.3.5**
- Author and copyright: **Rupert Murlocs**, MIT license
- Download: [ShadowCoach on CurseForge](https://www.curseforge.com/wow/addons/shadowcoach)

## Compliance first

The addon only **reads** game state and **draws** highlights. It never casts, targets, uses items, changes keybinds, presses buttons, sends messages or touches protected frames. `docs/TESTING.md` has the grep audit that is run before every release, and `docs/RULES_AND_COMPLIANCE.md` explains the rules.

## What it does

- Glows the next spell on ElvUI, Bartender4, Dominos, default Blizzard bars or an auto-detected bar addon (gold = now, blue = next).
- A floating window shows the current and next spell, keybinds, Pain and Plague timers, and the reason.
- Shadow Word: Death takes over the main icon only when it will kill the target, even though WoW Forever hides enemy health from addons (see `docs/ARCHITECTURE.md`, Zone.lua).
- Cleave mode puts Pain on every enemy and Devouring Plague on the soonest-dying one.
- Shadowform badge, buff and drink reminders, Silence interrupt prompts, and a setup wizard (`/spc setup`).
- A fight recorder (`/spc log`) that lets a player send real-game data back for debugging.

## Install

Download the latest zip from CurseForge (or `releases/` here) and unzip the `ShadowCoach` folder into `World of Warcraft/_classic_/Interface/AddOns/`. Log in on a Priest and the setup wizard opens.

## Commands

`/spc` lists everything. Common ones: `/spc setup`, `/spc mode auto|single|cleave`, `/spc profile auto|leveling|dungeon|raid`, `/spc unlock`, `/spc diag`, `/spc log`, `/spc set <option> <value>`, `/spc reset`.

## Repository map

| Path | What it is |
|---|---|
| `addon/ShadowCoach/` | The addon source (what players install). Every function has a doc comment. |
| `docs/` | Architecture, rotation design, compliance rules, research notes, testing, known issues, decisions, changelog, roadmap |
| `tests/` | Simulated-game tests (Python with `lupa`): `smoke.py` and `test_logic.py` |
| `releases/` | Built zips of earlier versions (1.1.0 to 1.3.5) |
| `curseforge/` | CurseForge description and per-version changelog text |
| `assets/` | Project logo |
| `CLAUDE.md` | Resume notes and hard rules for working on the project with an AI assistant |

## Addon files

| File | Role |
|---|---|
| `ShadowCoach.toc` | Manifest: interface numbers, saved variables, load order |
| `Compat.lua` | Safe wrappers over the game API; handles hidden "secret" values |
| `Spells.lua` | Spell table and default settings |
| `Profiles.lua` | Leveling / Dungeon / Raid profiles and the merge with user settings |
| `TTD.lua` | Time-to-die estimator |
| `Rotation.lua` | Pure rotation logic and the look-ahead queue |
| `Display.lua` | Action bar glow, bar discovery, floating window, border art |
| `Zone.lua` | Shadow Word: Death kill gate that works with hidden health |
| `Setup.lua` | Setup wizard |
| `Core.lua` | Reads game state, runs the update loop, handles events |
| `Log.lua` | Fight recorder |
| `Slash.lua` | `/spc` commands and diagnostics |
| `Media/` | Tentacle and eye artwork (TGA) |

## Running the tests

```
pip install lupa
cd tests
python3 smoke.py plain      # also: modern, secret
python3 test_logic.py
```

## Roadmap

See `docs/ROADMAP.md`. Changes per version are in `docs/CHANGELOG.md`.

## Credits

The idea of letting the game compare hidden health through a status bar comes from the addon Shadowpriest: Execute by goerkel (MIT). The code here is written from scratch.
