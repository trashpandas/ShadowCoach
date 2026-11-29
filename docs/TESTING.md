# Testing

There is no way to run WoW here, so the addon is tested against a mock game API in Lua, driven from Python with `lupa` (Lua 5.4).

## Setup
```
pip install lupa --break-system-packages
```

## Run (from the `tests/` folder)
```
python3 smoke.py plain      # classic-style API
python3 smoke.py modern     # C_UnitAuras / C_Spell style API
python3 smoke.py secret     # values hidden as "secret"
python3 test_logic.py       # rotation + TTD unit tests
```
Expect `errors: 0` / all checks passing. The addon path defaults to `../addon/ShadowCoach`; override with `SC_ADDON_DIR=/path`.

What they cover: all files load in TOC order; the tick loop runs for simulated fights (Pain applied, DP, Mind Blast cooldown, target death, deselect, mana low); glow and window update; setup wizard builds and applies; secret-value mode degrades without errors; rotation priorities; TTD estimates.

Limit: the mock only knows what we taught it, so passing tests do not prove the real client behaves the same.

## Compliance audit (before every release)
From `addon/ShadowCoach/`:
```
grep -nE "CastSpell|UseAction|TargetUnit|AssistUnit|RunMacro|SetBinding|SetOverrideBinding|SecureActionButton|SetAttribute|SendChatMessage|SendAddonMessage|SetCVar|hooksecurefunc|loadstring|setfenv|COMBAT_LOG|io\.|os\.|require" *.lua
```
Only comment lines and the read-only combat-log handler in `Core.lua` (`COMBAT_LOG_EVENT_UNFILTERED`, `ns.OnCombatLog`) should match. Anything else is a failure.

## Name check
Search the whole project (case-insensitive) for any personal name, email address or employer name other than the author name Rupert Murlocs. Nothing should be found. (Do not write those names into this file; the owner's list of terms to avoid is in the conversation.)

## Packaging
Zip the `ShadowCoach` folder (folder must be the top level inside the zip) as `ShadowCoach-<version>.zip` into `releases/`.

## Fight log
`/spc log` opens the last recorded fight; the owner pastes it (or the SavedVariables file `ShadowCoach.lua`) into the session. Look for `<<SWP-NAG`, `HP-SECRET`, `SWPaura=...HIDDEN`, and `others=`.
