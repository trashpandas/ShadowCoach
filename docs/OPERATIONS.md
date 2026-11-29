# 🛠️ Operations: build, test, release

[← README](../README.md)

## Each release

1. Edit code in `addon/ShadowCoach/`. Keep every function's doc comment current.
2. Bump `## Version:` in `ShadowCoach.toc` (see [VERSIONING](VERSIONING.md)).
3. Run the tests: `cd tests && python3 smoke.py plain && python3 smoke.py modern && python3 smoke.py secret && python3 test_logic.py`. Zero Lua errors required.
4. Run the compliance grep audit from [TESTING](TESTING.md) (no cast, target, binding, chat, CVar, loadstring, combat log beyond the allowed read-only handler, file/OS calls) plus the personal-name scan.
5. Zip the `ShadowCoach` folder into `releases/ShadowCoach-<version>.zip`.
6. Add the entry to `docs/CHANGELOG.md` and `curseforge/changelog-<version>.html`.
7. Publish to CurseForge: upload the zip with the changelog, archive and delete the superseded file, and update the project description including the line `Current version: X`.
8. Commit to GitHub.

## Author identity

Project files use only the author name **Rupert Murlocs**. Never put real names, employer names, emails or machine paths in code, docs, zips or commit text.

## Secrets

The repository holds no tokens or credentials. Saved variables are written by the game on the player's machine, not committed.
