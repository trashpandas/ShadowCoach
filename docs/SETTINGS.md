# ⚙️ Commands and settings

[← README](../README.md)

Type `/spc` in game for the live list. Settings live in `ShadowCoachDB`; defaults are in `Spells.lua` (`ns.Defaults`).

## Slash commands

| Command | Effect |
|---|---|
| `/spc setup` | Open the setup wizard |
| `/spc on` / `off` | Enable or disable |
| `/spc mode auto\|single\|cleave` | Targeting mode (`/spc single`, `/spc cleave`, `/spc auto` also work) |
| `/spc profile auto\|leveling\|dungeon\|raid` | Content profile |
| `/spc glow [on\|off]` | Action bar glow |
| `/spc next [on\|off]` | Glow on the next spell |
| `/spc icon [on\|off]` | Floating window |
| `/spc lock` / `unlock` | Lock or drag the window |
| `/spc scale <n>` | Window scale |
| `/spc set <option> <value>` | Change a tunable option (pins it against profiles) |
| `/spc options` | List tunable options and current values |
| `/spc diag` | Print diagnostics (and open a copy box) |
| `/spc log [clear\|on\|off]` | Show or manage the fight recorder |
| `/spc auras` | Dump aura reads for debugging |
| `/spc tendrils` | Play the tendril animation |
| `/spc reset` | Reset settings |

## Settings

| Setting | Default | Meaning |
|---|---|---|
| `enabled` | true | Master switch |
| `mode` | auto | auto / single / cleave |
| `content` | auto | auto / leveling / dungeon / raid |
| `barAddon` | auto | auto / elvui / bartender4 / dominos / blizzard / other |
| `glow`, `glowNext` | true | Glow now and next spells |
| `glowThickness` | 5 | Border thickness in px |
| `killZone` | true | Shadow Word: Death takeover and glow |
| `logging` | true | Record fights to `ShadowCoachLog` |
| `combatLog` | true | Read the combat log for your own Pain/Plague misses and removals (1.5.0) |
| `fadeMinNear` | 1 | Fade is only suggested when at least this many OTHER group members are nearby (within about 40 yards) AND in combat. 0 = any group, as before 1.6.0 (1.6.0) |
| `rangeFade` | true | Fade the main icon when the next spell is out of range (1.5.0) |
| `diagCopy` | true | `/spc diag` opens a copy box |
| `tendrilFx` | true | Rare tendril writhe |
| `icon`, `showKey`, `locked`, `scale` | true, true, false, 1.0 | Window options |
| `buffReminders` | true | Fortitude / Divine Spirit reminders |
| `fearWard`, `innerFire` | false | Optional reminders |
| `clipMindFlay` | false | Always allow clipping Mind Flay |
| `precastMB` | true | Pre-cast Mind Blast |
| `swpGrace` | 1.5 | Seconds past believed Pain end before suggesting it |
| `swpMinTTD` | 7 | Skip Pain if the mob dies sooner |
| `dpMinTTD` / `dpCleaveMinTTD` | 9 / 5 | Same for Devouring Plague (single / cleave) |
| `useDeath` | true | Allow Shadow Word: Death |
| `deathMinHP` | 0.40 | Your health must be above this |
| `deathSafety` | 0.10 | Damage must beat target health by this margin |
| `deathExecuteHP` | 0.20 | Fallback threshold when damage is unknown |
| `useVE` | false | Vampiric Embrace in groups |
| `lowMana`, `drinkBelow` | 0.10, 0.40 | Wand and drink thresholds |
| `cleaveMaxDots`, `cleaveMinEnemies` | 5, 1 | Cleave behaviour |
| `smartClip` | false | Clip Mind Flay after 2 of 3 ticks when something better is ready |
| `interrupts`, `fadeHelp`, `emergencyShield` | false, false, true | Situational prompts |
| `point` | CENTER 0,-160 | Window position |

Profiles override these for keys you have not pinned with `/spc set` or the wizard.
