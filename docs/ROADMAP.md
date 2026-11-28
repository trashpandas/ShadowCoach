# ShadowCoach roadmap

Ideas from a research pass over the WoW Forever Shadow Priest guides (Blizzard's class deep dive, Icy Veins, Mobalytics, wow.gg, Warcraft Tavern). Nothing here is built yet. Every item must stay read-only and draw-only (see CLAUDE.md compliance rules).

## Build first
1. **Movement mode.** While the player is moving, recommend the best instant (Shadow Word: Pain, Devouring Plague, Shadow Word: Death, Vampiric Embrace) instead of Mind Blast or Mind Flay. Movement speed is readable.
2. **Mind Flay protection.** Show "finish the channel" while Mind Flay is channeling (the 3rd tick is the strongest with Improved Mind Flay) and note when it is cancelled early.
3. **Post-fight report.** One chat line after each kill: Pain and Plague uptime, early refreshes, cancelled Mind Flays. Built on the existing cast log.

## Smaller ideas
4. Pre-pull checklist: Fortitude, Inner Fire (20 charges), Divine Spirit, Shadow Protection, self Power Word: Shield.
5. Consumable and weapon-oil reminders for raids and dungeons (out of combat): Greater Arcane Elixir, Brilliant Wizard Oil, Mageblood, Baked Salmon.
6. Optional racial prompts: Troll Berserking, Gnome Eureka!, Undead Cannibalize.
7. Dot clipping feedback: tell the player when a DoT was refreshed too early.
8. Vampiric Embrace on the last mob in a pack so it lasts longest.
9. Devouring Contagion hint: do not hold Devouring Plague just to spread it.
10. Talent sanity check on login: warn if Shadowform, Vampiric Embrace, Shadow Weaving or Improved Mind Flay is missing.

## Not possible right now
- Anything needing the player's own mana or health in combat (hidden from addons; log shows mana=? and myhp=?). Low-mana warnings work out of combat only.
- Skipping Pain on mobs that die in under 9 seconds (needs enemy health, which is hidden).

## Open questions (check in game before building)
- Shadow Word: Death: Blizzard says 15s cooldown and 10% of max health if it fails to kill; Icy Veins says 24s and 30%. The addon reads the real cooldown from the game, but the safety margin may need tuning.
- Shadowfiend, Dispersion, Power Infusion and Spirit Tap numbers are not in any guide read, so no features are planned around them yet.
- Talent builds differ between guides; the Mobalytics level-60 build is marked a beta suggestion.

## Sources
- https://worldofwarcraft.blizzard.com/news/24301514
- https://www.icy-veins.com/wow-forever/news/priest-and-warrior-class-changes-deep-dive/
- https://www.icy-veins.com/wow-forever/shadow-priest-ranged-dps-pve-rotation-cooldowns-abilities
- https://www.icy-veins.com/wow-forever/shadow-priest-ranged-dps-pve-guide
- https://mobalytics.gg/wow-forever/classes/shadow-priest-guide
- https://wow.gg/guides/wow-forever-shadow-priest
- https://www.warcrafttavern.com/forever/guides/shadow-priest/
