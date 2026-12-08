## 0.11.8

- In combat the first square is only for damage. What does none goes to the second square, and the first shows the next shot meanwhile. For hunters that's aspects, Mend Pet, Intimidation, Disengage, Concussive Shot, Freezing / Frost Trap, Scare Beast, Deterrence, Viper / Scorpid Sting, and a bandage while your trap holds a player. A pet heal no longer takes the place of your shots. Out of combat nothing changes.
- Hunter: Mend Pet in combat where the game hides the pet's health (dungeons): when a mob has been hitting the pet for 8 s, once per 15 s. It was offered only under 30 % health, which the addon never sees there.
- `/frot probe` also says what the game tells about the pet (out, dead, its bar and frame, Revive Pet / Call Pet usable), for a dead pet that gets Call Pet instead of Revive Pet.

## 0.11.7

- The pick's name in green under the square, in place of the range word (Shoot / Melee): a spell you have not dragged to a bar yet (Volley, say) is named instead of sitting there as an icon with no key. Under the move arrow the caption still says where the target is (too close / too far). Options: "Name of the pick under it".
- The green / orange frame on an action button is the game's own rounded border (the one it draws on an equipped item), tinted, so it follows the button's shape.
- Hunter: Sniper Shot (level 40, a 4 s cast) is suggested only on a fight that lasts (a boss, or an elite with health to go), with mana to spare, and only when it out-damages Arcane Shot per second. It was offered on every elite, and its bow icon with the "Shoot" range label under it read as Auto Shot.
- Read Leyline is no longer suggested at full mana in dungeons. There the game hides your mana and the addon went by mana ticks; inside Forever's dungeons mana updates arrive every 0.3 s even at full, which looked like regen going on. Updates faster than a regen tick now count as nothing.

## 0.11.6

- Hunter: Auto Shot is never suggested any more. It kept landing on the square while already shooting (the game hides its state in dungeons in ways none of the signals caught), and a hunter's ranged attack starts itself with any shot anyway. The square shows the next shot or nothing; the Auto Shot detection and its diagnostics are gone with it.

## 0.11.5

- Hunter: the Auto Shot square shows your ranged weapon, as the game's own button does, or the crosshair where the game hides the weapon (combat inside an instance); it showed a question mark there.
- Hunter: the square shows nothing at all while Auto Shot runs, whatever the rotation says: the square itself watches the game's start / stop of Auto Shot and its flash on the button, and redraws the moment they change. Before, a suggestion of Auto Shot computed a moment before the game reported it running could stay on the square.
- `/frot probe` and the trace report how Auto Shot's state is read (the game's start / stop events, the button's flash, what the spell says), for bug reports.

## 0.11.4

- Hunter: Auto Shot no longer sticks on the square while it is already shooting (in dungeons the game hides whether it runs, so the square showed it instead of Arcane Shot and the rest). The addon now goes by the game's own flash on the Auto Shot button and its start / stop events, and the square shows the next shot or nothing.
- Hunter: a pet that died in a dungeon gets Revive Pet, not Call Pet. On Forever the pet's health and death are secret, so the addon goes by the pet vanishing mid-fight or right after a hit, the game's "Your pet is dead" and "dies." messages, and a Revive Pet or Call Pet that went through.
- Hunter: Feed Pet is suggested again when the pet is content or unhappy. Forever moved the happiness call to C_PetInfo, so the old one never answered; the pet frame's smiley is read as a fallback.
- Hunter: Serpent Sting is back on dungeon elites. In combat inside an instance the game hides what a mob is, and the sting was held back in case it was a mechanical or an elemental; an elite there gets it now (mechanicals are still told by name).

## 0.11.3

- The squares have no frame (they are not buttons). On the action bars the next spell gets the green frame and the second square's pick (a potion, the Mark, Read Leyline, a long cooldown) an orange one.
- Read Leyline no longer asks for a near-full bar: with the numbers hidden it waits for health or mana still ticking up 20 s after a fight (a tenth or more was missing), the low-health signals, a spell short of mana, or a hit in the last 5 s of a fight.
- No bandage or meal just because health is still ticking up after a fight: with the numbers hidden only the game's health pulse (Options > Accessibility > Audio Assist > Pulse Your Health, at the percent you pick) or the red low-health warning count as "low". The settings page says so.
- Hunter: the pet's health is secret on Forever too, so Mend Pet between fights goes by its health still ticking up a few seconds after the fight.
- Items on the square (bandage, potion, healthstone, trinket) are told apart by the item, not by their "use" spell: on Forever many items share one, so the square could show a potion while the bandage glowed.

## 0.11.2

- Your own health and mana are secret on Forever (everywhere, in and out of combat), so the percent-based rules never fired (no potion, bandage, Deterrence, racial, food). The addon now reads what the game lets through: the red low-health vignette (under a third) and the Audio Assist health pulse (Options > Accessibility > Audio Assist > Pulse Your Health: its threshold is yours to pick) stand for "low", health and mana still ticking up stand for "not full" (Read Leyline, food and drink), the basic spells' "no mana" for the mana potion. `/frot probe` shows what your client answers.
- Hunter against a melee player in your face, from the Forever and classic PvP guides: Scatter Shot, then the Freezing Trap under the disoriented target; Freezing Trap; Intimidation; Scare Beast (cat and bear druids are beasts: a fear they can't shift out of, where Wing Clip and Concussive Shot fall off at the first shift); Frost Trap with two of them; Wing Clip when all of it is on cooldown; then Raptor Strike / Mongoose Bite / Strider Kick. Aspect of the Monkey (dodge, doubled on Forever) with one in your face, Hawk back at range, each once the range has settled.
- Hunter: a Freezing Trap dropped with a player next to you counts as sprung for the next 6 s (the game hides the trap's aura in battlegrounds): the arrow says step back, the square holds Hunter's Mark (no damage; a marked druid or rogue can't slip into stealth), a bandage, Mend Pet, nothing that would free the target. The Mark no longer fills the square while a melee chews on you in the dead zone.
- Hunter: Aspect of the Cheetah is not suggested in a battleground with an enemy on screen (the first hit dazes you for 4 s).
- Hunter: Hunter's Mark goes on the second square (Settings > Hunter, on by default): the shots keep the first, and the Mark does no damage, so nothing waits for it. No Mark on a target that is about to die, as before.
- Read Leyline sits on the second square only, no longer on both at once.
- Against players, on the second square: the PvP trinket (Insignia) when you are stunned, rooted or dazed; Free Action Potion with a melee player next to you.

## 0.11.1

- Fixed: your own health and mana are hidden from addons on Forever (even out of combat), so nothing that depends on them fired: Read Leyline, food and drink, potions, healthstones, defensive buttons against players. They are now read as percentages the way the game allows (the same call EasyFrames uses).
- Between fights the first square holds the pet, food / drink and Aspect of the Cheetah; Read Leyline (when health or mana isn't full) and Track Humanoids go on the second square, alongside. The second square shows between fights too.
- Call Pet is found by name whatever the pet is called on the button.
- Movement is read in a second way when the game hides your speed, so food, drink and Aspect of the Cheetah are offered as they should.
- `/frot probe` prints what the game lets the addon read about your health, mana and movement (for bug reports).

## 0.11.0

- New name: Forever Rotation: Max DPS PvE & PvP (same addon folder and settings, `/frot` still works).
- Settings live in the game's Options > AddOns > Forever Rotation; the minimap button, the addons menu and `/frot` open them there.
- Against players (battlegrounds, world PvP), from the Forever PvP guides:
  - Hunter: a player next to you gets Deterrence (low), Intimidation, Scatter Shot, Freezing Trap (Frost Trap on 2+) and Wing Clip, then the arrow sends you back; at range Scatter Shot stops a healer's cast, Concussive Shot keeps a chaser slowed, Viper Sting drains casters, Scorpid Sting cuts the hit of those without mana (one sting of yours per target). Nothing is shot at a target your trap or Scatter Shot holds: a bandage instead when you need one. No Aimed Shot with a player on you, no Disengage (it only drops threat on Forever). Track Humanoids in battlegrounds.
  - Warrior: Pummel / Shield Bash, Hamstring, Mortal Strike, Piercing Howl, Intimidating Shout, Shield Wall / Retaliation when low.
  - Rogue: Kick, Gouge, Kidney Shot after Cheap Shot has worn off, Evasion, Vanish.
  - Mage: Counterspell, Ice Block, Ice Barrier, Frost Nova and Cone of Cold on a player next to you.
  - Warlock: Fear (not into diminishing returns), Howl of Terror, Death Coil, Curse of Tongues on casters and Exhaustion on melee, no Wrack with a player next to you.
  - Priest: Silence, Power Word: Shield, Psychic Scream, Fear Ward against Warlocks and Priests.
  - Paladin: Divine Shield under 20 %, Hammer of Justice to get a heal off.
  - Shaman: Earth Shock, Grounding, Tremor against fears, Earthbind, Frost Shock on runners.
  - Druid: Barkskin, Entangling Roots on a player next to you, Nature's Swiftness for an instant heal.
  - Racials on the second square: Blood Fury, Berserking, Elune's Light; Rapid Regeneration, Will to Survive, Stoneform when low; War Stomp on 2+.
  - In a battleground a target the game hides is taken for a player; its class is remembered from when you picked it.
- Between fights (no enemy targeted, out of combat; Settings: "Between fights"): call, revive, heal and feed the pet (Hunter), a bandage and the best food / drink you carry when low (thresholds in Settings), Aspect of the Cheetah when you run. With an enemy targeted before the pull: the pet and food first.
- The second square (green frame) now holds what to press alongside the main one: a healthstone or healing potion when low, Read Leyline whenever health or mana isn't full, a mana potion. A potion no longer takes the place of your next spell.
- Hunter: Mend Pet in combat when the pet is under 30 %.

## 0.10.1

- Fixed: Serpent Sting disappeared on ordinary mobs (murlocs...). The DoT learning read "no aura" in combat, where the game hides your auras on the target, and taught false immunities. It is gone, and what it learned is forgotten.
- Read Leyline (Skyborne) is suggested before a potion when mana or health runs low.
- Hunter: Intimidation on any mob hitting you (your target or your pet's), not only elites, with a living pet. Before Concussive Shot, and before Disengage in melee.

## 0.10.0

- Serpent Sting: never on mechanicals and elementals, and not at all when the game hides what the target is (combat inside an instance, target picked in that combat) instead of spending a global cooldown on a poison that may not stick.
- What a target is (type, elite / boss, level) is remembered when you pick it and kept until the target changes, so a mob targeted before the pull is known in dungeon combat too. Elites and bosses in dungeons now count as such for long cooldowns, the cooldown square and kill times (they all read as normal mobs there).
- Creature types are learned from every nameplate on screen out of combat; mechanicals are also recognised by name (Mechano-, Mechanized, Shredder...).
- A DoT that doesn't stick twice on a mob kind is learned and no longer suggested there (where the game shows the target's auras). `/frot immune` lists them, `/frot immune clear` forgets them.
- Hunter: Intimidation only with a living pet and the mob on you (not on the tank); Bestial Wrath only with a living pet.

## 0.9.7

- Fixed: a storm of Lua errors in combat inside dungeons ("attempted to index a table that cannot be indexed with secret keys"). The game hides the target's guid there; every guid read now treats a hidden value as none.
- The remembered creature types are keyed by the mob's name as well as its id, so Serpent Sting stays off mechanicals in combat inside dungeons too (where the id is hidden).
- Hidden classification and names no longer reach the boss check and the party line.

## 0.9.6

- Fixed: "ForeverRotation has been blocked from an action only available to the Blizzard UI" at every load. Forever does not let addons read the combat log, and the addon asked for it since 0.8.0 (in dungeons) and 0.9.0 (everywhere). The combat log is gone from the addon.
- With it go the learned immunities (0.9.0). Serpent Sting relies on the remembered creature types.
- The top-damage party line now takes its numbers from Details! (the boss fight's segment); without Details it does nothing. The boss's death is read off the target.

## 0.9.5

- The "blocked from an action" popup is caught at the popup too (the event did not reach the addon); `/frot blocked` keeps the call stack.

## 0.9.3

- Creature types are remembered for the whole account, also from mouseover and from what the aggro log has already seen, so Serpent Sting stays off mechanicals you have met before.

## 0.9.2

- When the game refuses the addon an action ("blocked from an action only available to the Blizzard UI"), the chat says which call it was and `/frot blocked` shows where it came from, so it can be fixed.

## 0.9.1

- Fixed: "ForeverRotation has been blocked from an action only available to the Blizzard UI" after a boss in a dungeon. Forever doesn't let addons post to the chat, so the top-damage line is no longer sent by the addon: a small panel offers it and one click on its button posts it.

## 0.9.0

- Second square, right of the first, with an orange frame: a long cooldown that is due (Rapid Fire, Bestial Wrath, Death Wish, Arcane Power... anything with a base cooldown of 90 s or more). The first square keeps the next spell, so a cooldown never hides what to cast. Its button glows too.
- Immunities are learned: when a spell of yours is "immune" on a mob kind, it is not suggested on that kind again (per character). `/frot immune` lists them, `/frot immune clear` forgets them.
- The creature type is remembered per mob kind, so Serpent Sting is no longer suggested on mechanicals in combat (the game hides the type there).
- The mana potion comes after the spells: it is suggested when there is nothing left to cast. The healing potion still comes first.

## 0.8.0

- A line in the party chat when you are the group's top damage in a dungeon (like Questie's quest announcements): once per run, right after a boss dies, with at least three people dealing damage. Pets count for their owner. Settings: "Tell the party when you top the damage".

## 0.7.4

- Hunter: Auto Shot no longer flashes on the square between two shots. The game reports it as running only part of the time, so a sighting now counts for one full shot (a new target starts over).
- The range line under the square ("Shoot", "Too far"...) is shown only while the square shows something; no caption on its own.

## 0.7.3

- Fixed: a potion that isn't on an action bar showed the game's logo on the square. It now shows the potion's own icon.

## 0.7.2

- Long cooldowns (Rapid Fire, Bestial Wrath, Death Wish, Combustion, Arcane Power, Icy Veins, Adrenaline Rush, Cold Blood, Inner Focus) are suggested only for a boss, or an elite / player that will take a while. Dungeon trash is elite too, so "elite" alone no longer counts; Rapid Fire is no longer suggested on packs of normal mobs.

## 0.7.1

- Hunter: Auto Shot is suggested only while it isn't running; once it shoots, the square stays empty until there is something to cast.

## 0.7.0

- Time to die: DoTs, curses, marks, stings and long cooldowns are suggested only when the mob will live long enough for them. The game hides enemy health in combat, so the addon learns how long your kills take (one average each for normal / elite mobs solo, in a group and in dungeons, plus bosses, adjusted by the level gap) and counts down from the pull; when health can be read, it follows the health trend instead. Finishers (Shadow Word: Death, Shadowburn, Drain Soul, Ferocious Bite, Eviscerate) come in when the mob is about to die.
- Packs: mobs tagged by another group, or fighting the next party while you're not on their threat list, no longer count, so Multi-Shot / Volley / Blizzard and co. aren't suggested for someone else's pull. Hunter: Multi-Shot as a filler only on your own pack.
- Forever spells added: Mutilate (Rogue), Penance and Inner Focus (Priest), Holy Shock and Holy Shield (Paladin), Primal Bite, Lacerate and Innervate (Druid), Fire Nova and Strength of Earth Totem (Shaman), Blast Wave (Mage).
- Druid cat: a Clearcasting Shred goes before Ferocious Bite. Warrior: Hamstring dumps rage about to cap while the big strikes are on cooldown.
- Moving: a big arrow takes the spell's place on the square whenever you have to step closer (green, up: too far, or out of ammo and not in melee) or back (red, down: the hunter's dead zone); Charge, Intercept, Feral Charge, Shadowstep and Disengage still show as the spell. It doesn't bounce and waits a moment before changing, so it no longer twitches at the edge of a range. The small arrow over the square is gone.
- The square shows the icon of the action button holding the spell: a potion's own icon, Auto Shot's weapon icon. Hunter with nothing to cast in range: Auto Shot (it doesn't glow while it's already shooting).
- A potion on the square says "Use" under it instead of the range zone.
- Mana potions only when the fight goes on for another 10 s or so, not for a mob about to die.
- No live hostile target: nothing on the square and no glowing buttons (the free square shows the addon icon only while unlocked).
- Fixed: interrupts (Pummel, Kick, Counterspell, Earth Shock...) were suggested on casts that can't be interrupted; the flag never reached the addon.
- What this character cast, which aspect is up and the learned kill times are now saved per character (an alt no longer starts with your main's data). Needs a game restart once, not just /reload.
- Hunter: potions through the shared check like every class; when the game hides your mana, a basic shot's "not enough mana" stands in.
- Less work per frame: the range zone is computed once per frame for all its readers, the enemy count once per tick, the action bars are no longer re-read on every buff change.
- `/frot spells` saves your spellbook (names and ids) for bug reports and translations.
- The trace log (`/frot trace`) shows the time-to-die estimate and the target's health (or ? when hidden).

## 0.6.0

- Warlock: curses. On elites, rares and players: Curse of the Elements (else Curse of Weakness while it hits you) once per target, and Bane of Doom instead of Bane of Agony on a tough mob near full health. Only one Bane and one Curse of yours at a time.
- Hunter out of ammo (or without a ranged weapon): Aspect of the Monkey instead of the Hawk, melee priority (Mongoose Bite, Raptor Strike, traps, Counterattack), no Hunter's Mark; the range zone shows Too far until you're in melee.
- Arrow over the square (on by default): down = step back (too close to shoot), up = step closer (out of reach). Settings: "Arrow over it".
- Nameplate range icon: now to the right of the target's nameplate (past the level, clear of the elite icon and raid marks), styled like the level box, with the distance in yards beside it ("20-28 yd") and the zone word above in the plate's own font.
- Zone words in sentence case ("Melee", "Too close", "In range", "Too far"), also under the square.

## 0.5.1

- Warrior (and every class with a timed self-buff): a buff you just cast counts as on even when the game reports no such aura (the square no longer sticks on Battle Shout). The aura is also looked up by spell id.
- Aggro data log (on by default, can be switched off in settings): when a hostile mob aggroes on you by itself, it saves your level, the mob's level, elite or not and the distance just before. Mobs you or your pet pulled are left out. `/frot aggro` shows a summary. This data will drive an aggro-range indicator.
- Long option labels wrap inside the settings window.

## 0.5.0

- Warrior: Heroic Strike with any spare rage until you learn Mortal Strike / Bloodthirst / Shield Slam (was 60 rage, so the square stayed empty most of the fight).
- Warrior: tank priority in Defensive Stance (or with a shield in a group): Taunt / Mocking Blow, Revenge, Shield Slam, Shield Block, Thunder Clap / Demoralizing Shout, Sunder Armor, Heroic Strike / Cleave.
- Warrior: short of rage, the square shows the next strike to wait for, tinted blue (any class: the square turns blue while you lack the resource).
- Warrior: next to the mob before the fight, the opener is suggested instead of nothing.
- The range zone (MELEE / TOO FAR) is no longer shown for pure melee classes (Warrior, Rogue, Paladin).
- Settings window: "More Forever addons" with a link to each Forever addon you don't have yet (nothing shown when you have them all).

## 0.4.1

- The settings window and the minimap button tooltip show the loaded version.

## 0.4.0

Next-spell suggestions for all classes, built from the Forever leveling and spec guides
(Maxroll, Mobalytics, Wowhead, Icy Veins). Only the Hunter has been played with the addon so far:
please report anything odd on CurseForge or GitHub (`/frot trace` keeps a log for bug reports).
- Warrior: Battle Shout, Charge / Intercept, Victory Rush, Execute / Overpower / Revenge when they light up, Mortal Strike / Bloodthirst / Shield Slam, Rend, Whirlwind, Thunder Clap, Sunder and Demoralizing Shout on elites, Heroic Strike / Cleave with spare rage, Pummel / Shield Bash on casts.
- Rogue (Combat): stealth openers, Slice and Dice, Shank, Sinister Strike to 5 combo points, Eviscerate, Adrenaline Rush / Blade Flurry / Cold Blood, Riposte, Kick, Evasion.
- Mage: Frost / Fire / Arcane by your talents; armor and Arcane Intellect, Frost Nova when a mob reaches you, Ice Lance on frozen targets, Pyroblast and Missiles procs, Counterspell, Evocation, wand when dry.
- Warlock: Banes and DoTs on mobs that live, Immolate / Conflagrate / Shadowburn, Wrack, Shadow Bolt on Shadow Trance, Life Tap, Drain Life when low, Drain Soul for shards, Demon Skin / Armor.
- Priest: Inner Fire / Fortitude, Shield before the mob reaches you, Shadow Word: Pain, Mind Blast, Devouring Plague, Vampiric Embrace, Shadow Word: Death, Mind Flay / Holy Fire / Smite, self-heals.
- Paladin (Retribution): aura and Blessing of Might, Crusader -> Judgement on elites, damage seal, Judgement on cooldown, Holy / Crusader Strike, Hammer of Wrath, Exorcism on Undead and Demons, Consecration, Hammer of Justice on casts, emergency heals.
- Shaman: weapon imbue and Lightning Shield, Lightning Bolt pull, Stormstrike / Rage of the Farseer, Maelstrom Lightning Bolt, totems, Flame / Earth Shock, Lava Burst, Chain Lightning, interrupts, self-heals.
- Druid: cat (Faerie Fire, Rake, Claw, Rip, Ferocious Bite, Shifting Power), bear (Maul, Swipe, Roar, Enrage) and caster / Moonkin (Moonfire, Insect Swarm, Starfire, Wrath), Mark of the Wild / Thorns, self-heals.
- Shared: proc glows on your bars push the spell up, interrupts when the target casts, self-buffs remembered while the game hides your auras in combat, combo points counted when hidden.
- Settings: "Self-heal spell below" slider.

## 0.3.0

Hunter priority rebuilt from the Forever leveling and spec guides:
- Aimed Shot before Arcane Shot (hardest hit, baseline at 20); Multi-Shot instead of it on 2+ enemies; Volley on 3+.
- Summon Hawk until 2 hawks are out on mobs that live, Arcane Shot otherwise (they share a cooldown).
- Bestial Wrath, Intimidation and Rapid Fire on elites and players.
- Survival melee weaving: Aspect of the Beast, Mongoose Bite, Raptor Strike, Strider Kick, Lacerate, traps (they work in combat in Forever).
- Ranged specs in melee: Disengage to the pet, trap, Raptor Strike, Wing Clip.

## 0.2.7

- Hunter in melee: Mongoose Bite, Disengage when the mob is on you and your pet is up, Immolation/Explosive Trap, Raptor Strike, then Wing Clip to step back.
- Hunter at range: Concussive Shot when the mob runs at you.

## 0.2.6

- Fixed: Aspect of the Hawk was suggested while active (player auras are hidden in combat; the last known aspect is now remembered, also across /reload).
- The range zone text under the square is off by default; the icon by the nameplate shows it.

## 0.2.5

- Hunter: range zone icon next to the target nameplate (melee / too close / shoot / too far).
- Fixed: Raptor Strike was suggested on far targets (its range check always says yes in Forever); melee is now detected with Wing Clip / Mongoose Bite.
- Mana potion is suggested when you no longer have mana for a shot (the game hides mana numbers in combat).

## 0.2.4

- Hunter: range zone under the square - MELEE, DEAD ZONE (too close to shoot), SHOOT or TOO FAR.

## 0.2.3

- Fixed: the Aspect of the Hawk reminder stayed on while the aspect was active.

## 0.2.2

- Fixed: a melee spell was suggested when the target was far away.
- Shots are only suggested when the target is in range.
- Short decision log in saved variables for bug reports (`/frot trace` to turn it off).

## 0.2.1

- Hunter: reminds to switch to Aspect of the Hawk when shooting in Cheetah/Pack/Beast or with no aspect.

## 0.2.0

- Settings window (`/frot`, minimap button, addons menu).
- Next-spell square between the player and target frames (or free position), with key bind and damage.
- Numbers moved to the bottom-left corner of buttons (key binds stay readable).
- Addon icon.

## 0.1.0

- First version: Hunter next-spell suggestion, damage-per-second numbers on buttons and tooltips.
