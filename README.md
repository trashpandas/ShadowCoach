<div align="center">

<img src="assets/banner.png" alt="ShadowCoach: a hooded Shadow Priest mascot pointing at a glowing Mind Blast button" width="100%">

# 🔮 ShadowCoach

**A rotation coach for Shadow Priests in WoW Forever. It glows the next spell, shows the one after, and tells you why.**

![Version](https://img.shields.io/badge/version-1.5.0-8a3fd0?style=flat-square)
![Client](https://img.shields.io/badge/WoW%20Forever-1.60.1-ffd86b?style=flat-square)
![TOC](https://img.shields.io/badge/TOC-16001-5a2eb0?style=flat-square)
![Language](https://img.shields.io/badge/Lua-5.1-2c2d72?style=flat-square&logo=lua&logoColor=white)
![Read only](https://img.shields.io/badge/read--only-draw--only-2a9a5a?style=flat-square)
![Tests](https://img.shields.io/badge/tests-lupa%20mock%20game-c0408a?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)
[![CurseForge](https://img.shields.io/badge/CurseForge-download-f16436?style=flat-square&logo=curseforge&logoColor=white)](https://www.curseforge.com/wow/addons/shadowcoach)

*You still press every key yourself. ShadowCoach only points.* 👆

</div>

---

## 🌌 Overview

Shadow Priest rotations are simple on paper and fiddly in practice: when does Pain fall off, is Mind Blast ready, will Shadow Word: Death actually kill this thing? ShadowCoach watches the fight and answers that one question on screen, in plain English.

It does three things:

1. **Glows** the spell you should press now (gold) and the one after (blue) on your action bars.
2. **Shows** a small floating window with the current and next spell, keybinds, DoT timers and a one-line reason.
3. **Learns** from fights: an optional recorder (`/spc log`) lets you send real-game data back so bugs get fixed faster.

![How the pieces fit](assets/architecture.png)

WoW Forever hides enemy health, auras and mana from addons while in combat ("secret values"). A lot of the engineering here is about coaching well anyway: a cast ledger stands in for hidden debuffs, and a status-bar trick lets the game itself decide when Shadow Word: Death is a kill. See [How it works](docs/HOW_IT_WORKS.md).

## ✨ Features

### 🎯 Rotation coaching
- ⚡ Next spell and the one after, from a pure-logic rotation engine ([`Rotation.lua`](docs/components/rotation.md))
- 🧪 Pain and Plague timers read from the real spell tooltip, so talents are respected
- 🚫 Shadow Word: Pain is only suggested when it has actually run out (plus a short grace), or when the combat log says it missed or was removed
- 📏 The main icon fades when your next spell is out of range
- 🧮 Low-mana wand prompt works in combat, using an estimated mana (the game hides your own mana)
- 🧹 **Cleave mode**: Pain on every enemy, Devouring Plague on the one dying soonest
- ⏱️ Time-to-die estimate so short fights skip pointless DoTs

### 💀 Shadow Word: Death "kill zone"
- 🔥 The main icon is replaced by SW:D and the button glows gold, **only** when it will finish the target
- 🛡️ Works even though enemy health is hidden ([the gate trick](docs/HOW_IT_WORKS.md#the-shadow-word-death-gate))

### 🖥️ Display
- 🎨 Works with ElvUI, Bartender4, Dominos, default Blizzard bars, or auto-detects others
- 🪟 Draggable floating window, themed with tentacles and eyes that occasionally writhe 🐙
- 🗺️ Hides itself while the world map is open
- 👁️ Shadowform badge, buff and drink reminders, Silence interrupt prompts

### 🧰 Tools
- 🧙 Setup wizard (`/spc setup`) and Leveling / Dungeon / Raid profiles
- 📼 Fight recorder (`/spc log`) and diagnostics (`/spc diag`)
- 🔬 Mock-game test suite that runs the addon without WoW

## 📋 Requirements

| Requirement | Detail |
|---|---|
| Game | WoW Forever, client 1.60.1 (TOC 16001; also lists 16002, 16000, 120105, 11509) |
| Class | Priest (the addon stays quiet on other classes) |
| Bars | ElvUI, Bartender4, Dominos, default bars, or any bar that exposes action buttons |
| Dev only | Python 3 and `lupa` to run the tests |

## 🚀 Quick start

1. Download the latest zip from [CurseForge](https://www.curseforge.com/wow/addons/shadowcoach), or from [`releases/`](releases/).
2. Unzip the `ShadowCoach` folder into `World of Warcraft/_classic_/Interface/AddOns/`.
3. Log in on a Priest. The setup wizard opens: pick your bar addon, press **Test glow**, choose a profile.
4. Pull something. Press whatever glows gold. 🟡
5. Type `/spc` any time for the command list.

## 📚 Documentation

| Doc | What is in it |
|---|---|
| [HOW_IT_WORKS](docs/HOW_IT_WORKS.md) | The rotation, the hidden-value problem, ledgers, the SW:D gate, the update loop |
| [ARCHITECTURE](docs/ARCHITECTURE.md) | Modules, data flow, load order, saved variables, design rules |
| [components/](docs/components/README.md) | One page per Lua file with public functions and gotchas |
| [SETTINGS](docs/SETTINGS.md) | Every slash command and setting, with defaults |
| [ROTATION_DESIGN](docs/ROTATION_DESIGN.md) | Priority list and reasoning |
| [RULES_AND_COMPLIANCE](docs/RULES_AND_COMPLIANCE.md) | What the addon may and may not do |
| [TESTING](docs/TESTING.md) | Mock-game tests and the compliance grep audit |
| [OPERATIONS](docs/OPERATIONS.md) | Release and CurseForge workflow |
| [VERSIONING](docs/VERSIONING.md) | Version numbers and file layout of releases |
| [DECISIONS](docs/DECISIONS.md) | Why things are the way they are |
| [ROADMAP](docs/ROADMAP.md) | What might come next |
| [CHANGELOG](docs/CHANGELOG.md) | Every version |
| [KNOWN_ISSUES_AND_TODO](docs/KNOWN_ISSUES_AND_TODO.md) | Open problems |
| [RESEARCH_NOTES](docs/RESEARCH_NOTES.md) | What the game does and doesn't expose |

## 🗂️ Repository layout

```
ShadowCoach/
├── addon/ShadowCoach/   the addon players install (every function commented)
│   ├── ShadowCoach.toc  manifest and load order
│   ├── Compat.lua  Spells.lua  Profiles.lua  TTD.lua
│   ├── Rotation.lua  Display.lua  Zone.lua  Setup.lua
│   ├── Core.lua  Log.lua  Slash.lua
│   └── Media/           tentacle and eye artwork (TGA)
├── docs/                architecture, how it works, settings, ops, roadmap
│   └── components/      one page per Lua module
├── tests/               smoke.py and test_logic.py (lupa mock game)
├── releases/            built zips, 1.1.0 to 1.5.0
├── curseforge/          description and per-version changelog text
├── assets/              banner and diagrams
└── CLAUDE.md            resume notes and hard rules for AI-assisted work
```

## 🔒 Compliance and safety

ShadowCoach **reads** game state and **draws** highlights. It never casts, targets, uses items, changes keybinds, presses buttons, sends messages or touches protected frames. Since 1.5.0 it also reads the combat log, but only to notice misses and removals of your own Pain and Plague. A grep audit for those API names runs before every release ([TESTING](docs/TESTING.md)), and the rules are written down in [RULES_AND_COMPLIANCE](docs/RULES_AND_COMPLIANCE.md). The addon stores only settings and optional fight logs in your own SavedVariables; nothing leaves your machine.

## 🧪 Running the tests

```bash
pip install lupa
cd tests
python3 smoke.py plain     # also: modern, secret
python3 test_logic.py
```

## 📄 License and credits

MIT, by **Rupert Murlocs**. The idea of letting the game compare hidden health inside a status bar comes from *Shadowpriest: Execute* by goerkel (MIT); the code here is written from scratch.
