# Rotation design

Source of truth: the Method.gg **WoW Forever Shadow Priest Rotation & Playstyle** guide (https://www.method.gg/wow-forever/class-guides/shadow-priest/rotation-and-playstyle). The guide has two tabs, Single Target and Cleave.

## Single target (from the guide)
1. Mind Blast (pre-cast)
2. Shadow Word: Pain (refresh when duration < 3 s)
3. Devouring Plague
4. Mind Blast
5. Shadow Word: Death
6. Mind Flay

Guide notes: skip DoTs on a monster that will die before getting most of the value, using Mind Blast / Death / Mind Flay instead; apply Vampiric Embrace when healing matters (ideally after DoTs and with Mind Blast/Death on cooldown); if threat is a problem, skip the Mind Blast pre-cast; Power Word: Shield can be cast without leaving Shadowform; keep Fortitude on everyone and Divine Spirit on everyone with mana; Shadow Protection and Fear Ward are situational.

## Cleave (from the guide)
Shadow Priest has no pure AoE. Same priority, but Shadow Word: Pain goes on as many targets as possible while keeping direct damage on cooldown, and, because of **Devouring Contagion**, Devouring Plague goes on the target that will **die soonest**. Do not apply Pain to targets that will die before it pays off.

## How the addon implements it (`Rotation.lua`, in order)
1. (Shadowform is NOT in the rotation; it is a separate ON/OFF badge with its own glow, see ARCHITECTURE.md)
2. Fade (if `fadeHelp`, in a group, you have aggro, ready, and at least `fadeMinNear` nearby group members are also in combat)
3. Power Word: Shield (if `emergencyShield`, health < 35%, ready, no Weakened Soul)
4. No valid target → buff reminders, then "Drink up" if mana below `drinkBelow`
5. Mana below `lowMana` → wand / drink advice
6. Silence on an interruptible enemy cast (if `interrupts`)
7. Out of combat with a target → Mind Blast pre-cast (if `precastMB`)
8. Shadow Word: Pain on main target if < `swpRefresh` s left and the target lives ≥ `swpMinTTD`
9. Cleave: Pain on other enemies (up to `cleaveMaxDots` dotted)
10. Devouring Plague (cleave: on the soonest-dying enemy that lives ≥ `dpCleaveMinTTD`)
11. Mind Blast when ready
12. Shadow Word: Death when ready, own health ≥ `deathMinHP`, AND it will kill: target health ≤ 0.9 × the low end of the tooltip damage; if unreadable, target health ≤ `deathExecuteHP` (20%) and time to die ≤ 6 s (it hurts the caster if the target survives)
13. Vampiric Embrace in groups once Pain is up (if `useVE`)
14. Filler: Mind Flay; fallback Smite (before Mind Flay is learned); fallback wand

"Ready" means the cooldown ends before the moment the player can next press (`tp`, plus 50 ms).

## Why Mind Flay is "lowest priority"
A priority list says which spell to cast **first when several are available**; it does not say how often. Mind Flay is available all the time, so it is the filler that gets cast whenever nothing higher is ready, which makes it the most-cast spell. It is last because the higher spells are cooldown or timer based (lost if not used), and because it is a 3-second channel, so starting one when Mind Blast is about to be ready holds Mind Blast back. Clipping a channel early loses its last tick, hence the `smartClip` option: in groups the addon suggests the next spell after Mind Flay's second tick if something higher priority is ready. (This explanation is general reasoning; the Method page does not state its reasoning.) A third-party summary noted an "Improved Mind Flay" change where each damage instance deals 20% more than the previous one (build 70425), which would make early clipping less attractive. Unverified.

## Time-to-die and "worth it" checks
`worth(unit)` = estimated TTD minus the time until the cast ≥ the minimum for that DoT. Unknown TTD is treated as a long fight. TTD uses the health-bar trend, so it includes everyone's damage, not only the player's DoT ticks.

## Content profiles (`Profiles.lua`)
| Setting | Leveling | Dungeon | Raid |
|---|---|---|---|
| `swpMinTTD` | 7 | 6 | 10 |
| `dpMinTTD` | 9 | 8 | 12 |
| `dpCleaveMinTTD` | 5 | 4 | 6 |
| `cleaveMaxDots` | 3 | 5 | 3 |
| `smartClip` | off | on | on |
| `useVE` | off | on | on |
| `lowMana` | 10% | 15% | 20% |
| `drinkBelow` | 40% | 70% | 90% |
| `interrupts` | off | on | on |
| `fadeHelp` | off | on | on |
| `emergencyShield` | on | on | on |

"Automatic" resolves from `IsInInstance()`. The numbers are reasoned defaults, not measured; tune them from real play.

## Mode logic
`auto`: single target, switching to cleave when `cleaveMinEnemies` other enemies (default 1) are in combat and in range, found via enemy nameplates. `single` and `cleave` force the mode.
