ShadowCoach 1.5.2 - Shadow Priest rotation coach for WoW Forever
=================================================================

WHAT IT DOES
  Watches your target, your mana and your DoTs, works out what the Method.gg
  guide says you should press next, and GLOWS that spell on your action bars
  (bright gold = press now, blue = the one after). A small themed window shows
  the same spell and its keybind, DoT timers, and a
  one-line reason. You still press every key yourself.

FIRST USE
  A short setup wizard opens the first time you log in on a Priest. It asks:
    1. Which action bar addon you use (ElvUI, Bartender4, Dominos, default bars,
       or Auto-detect for anything else) and lets you TEST the glow
    2. What you are playing: Leveling, Dungeons, Raids, or Automatic
    3. Rotation mode: Auto, Single, or Cleave
    4. Which helpers you want on screen
  Run it again any time:  /spc setup   (or the Setup button on the window)

INSTALL
  1. Close the game. Unzip so you have a folder named ShadowCoach
     (it must contain ShadowCoach.toc).
  2. Put it in your WoW Forever Interface\AddOns folder (Blizzard app >
     WoW Forever > Options > Show in Explorer).
  3. At character select click "AddOns" and make sure ShadowCoach is ticked
     (tick "Load out of date AddOns" if it says out of date).
  4. Log in on your Priest. The setup wizard opens.

CONTENT PROFILES  (Automatic follows the instance you are in)
  Leveling  short fights; skips DoTs on mobs that die fast; drink reminders;
            wand when out of mana.
  Dungeon   Auto-switches to Cleave when other enemies join; spreads Pain;
            Devouring Plague on the mob dying soonest; Silence prompts;
            Fade when you pull aggro; wants 70% mana before a pull; smart
            Mind Flay clipping.
  Raid      strict single-target priority held for long fights; Vampiric
            Embrace; Silence and Fade prompts; add detection; wants 90% mana
            before a pull; smart Mind Flay clipping.
  Your own changes (/spc set ...) always win over the profile.

THE ROTATION (Method.gg WoW Forever Shadow Priest guide)
  Single target:  pre-cast Mind Blast > Shadow Word: Pain (refresh under 3s)
                  > Devouring Plague > Mind Blast > Shadow Word: Death (only when it will
                  finish the target) > Mind Flay
  Cleave:         same list, with Pain on every enemy and Devouring Plague on the
                  enemy that will die soonest (Devouring Contagion). The window
                  tells you which enemy to switch to. You change target yourself.
  Mind Flay is last in the list because it is the filler: it is cast whenever
  nothing higher is available, so it ends up being your most-cast spell.
  Smart clipping (dungeon/raid): the next spell is suggested after Mind Flay's
  second tick if something higher priority is ready.

EXTRA HELPERS (all optional, all just suggestions)
  Silence on interruptible enemy casts; Fade when you have aggro in a group;
  Power Word: Shield when your health is low; a Shadowform ON/OFF badge under the
  window (it flashes and lights up your Shadowform button when the form is off); Fortitude and
  Divine Spirit reminders; optional Fear Ward the tank; drink reminder before pulls.

COMMANDS
  /spc setup | mode auto|single|cleave | profile auto|leveling|dungeon|raid
  /spc unlock | lock | scale 0.5-2 | glow on|off | next on|off | icon on|off
  /spc set <option> <value>   /spc options   /spc reset
  /spc diag   self-check;   /spc auras   shows what the game reports on your target

NEEDS / LIMITS
  * Cleave and Auto modes read ENEMY NAMEPLATES. Turn them on (default key V).
  * The game hides your own mana in combat, so the low-mana wand prompt uses an
    estimate (last readable mana minus your cast costs plus regeneration).
  * The main icon fades and shows OUT OF RANGE when your next spell is out of range (/spc set rangeFade off).
  * Missed or removed Pain/Plague is noticed through the combat log
    (/spc set combatLog off to disable).
  * If the game hides cooldowns or debuffs in combat, the addon falls back to its
    own timers based on what you cast. /spc diag shows which is in use.

WHY IT IS WITHIN THE RULES
  * It only READS game information and DRAWS a highlight. It never casts, targets,
    uses items, changes keybinds, or sends messages. No macros, no key sequencing.
  * You make every decision and press every key: one keypress, one action.
  * The combat log is read ONLY to notice misses/removals of your own Pain and Plague.
    No protected functions, no secure frames, no network access.
  * Free, readable source, no obfuscation, no ads, no donation requests.
  Blizzard decides what is allowed and can change addon rules at any time.

LICENSE: MIT, copyright Rupert Murlocs (see LICENSE).


Credits
-------
The Shadow Word: Death kill-zone idea (feeding hidden health values into status bars so the game does the comparison) is the same technique used by the addon Shadowpriest: Execute by goerkel (MIT licensed). ShadowCoach's implementation is written from scratch.
