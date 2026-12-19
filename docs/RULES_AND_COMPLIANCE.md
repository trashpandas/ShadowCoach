# Rules and compliance

The top priority of the project is that the addon cannot get a player banned or suspended.

## What was found

From Blizzard's **UI Add-On Development Policy** (forum post, Nov 2018): addons must be free; code must be fully visible (no obfuscation); must not negatively affect realms or other players; no advertising; no in-game donation solicitation; nothing offensive beyond a T rating; follow the ToS/EULA; Blizzard may disable addon functionality at its discretion. The page itself has **no** rule text about automation or protected functions. Those come from the ToS/EULA and common practice: no botting, one keypress = one action, no macro abuse.

Community consensus in the forum thread on rotation helpers (not Blizzard staff statements): helpers that only **suggest** the next spell are fine; automating the key press is not; paid addons violate the free rule. Blizzard's game director said players relying on a helper like Hekili are "still inferior" to muscle memory (PC Gamer, May 2025), and that Blizzard planned to restrict some combat addon functions on the modern client, with Classic less affected. Treat those as context, not as a guarantee.

The modern client hides some combat values ("secret values", Patch 12.0.0+) from addons and removes combat-log registration for addons. The addon is built to work whether or not such values are hidden in WoW Forever. Until 1.4.x it did not use the combat log. **Since 1.5.0** it reads the combat log, but only to notice misses, resists and removals of the player's OWN Shadow Word: Pain and Devouring Plague (`Core.lua`, `ns.OnCombatLog`). That is read-only: it registers one event, reads fields, and changes only the addon's own tracking records. If the client hides combat-log data from addons, the handler does nothing. It also listens to a few chat events (resist/miss lines) in a log-only probe; it never sends chat. The setting `combatLog` turns the combat-log reading off.

## What the addon does and does not do

Does: read unit health, power, auras, cooldowns, casts, threat; read action button contents; draw frames over buttons; show text.

Never: `CastSpellByName`, `UseAction`, `TargetUnit`, `AssistUnit`, `RunMacro`, `SetBinding`, `SetOverrideBinding`, `SecureActionButtonTemplate`, `SetAttribute`, `SendChatMessage`, `SendAddonMessage`, `SetCVar`, `hooksecurefunc`, `loadstring`, `setfenv`, file/OS/network access, combat log use beyond the read-only DoT tracking described above, or anything on protected frames. Glow frames are plain frames parented to `UIParent` and only *anchored* to action buttons.

The setup wizard only changes ShadowCoach's own saved settings.

Cleave mode **recommends** switching target; it never switches target. It asks the player to turn on enemy nameplates; it does not change any CVar.

## Audit (run before every release)
See `TESTING.md`. The grep must find only the explanatory comment in `Core.lua`.

## Disclaimer wording used publicly
"Designed to stay inside Blizzard's UI Add-On Development Policy ... Blizzard has the final say on addon rules, so use it at your own discretion." Do not promise a ban cannot happen.

## Nameplate events (1.6.0)
The addon listens to `NAME_PLATE_UNIT_ADDED` / `NAME_PLATE_UNIT_REMOVED` only to know when a different enemy takes a nameplate slot, so its own Pain/Plague cast records stay attached to the right mob. It reads nothing the game hides and automates no actions.
