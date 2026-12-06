# Forever Rotation: Max DPS PvE & PvP

![Forever Rotation](media/logo.png)

Small helper for **WoW Forever** (Interface 16001):

- **Next-spell suggestion for every class**: highlights the button on your bars and shows a square
  between your unit frames with the spell, your key bind and its damage. Priorities follow the Forever
  leveling guides:
  - **Hunter** – Mark and Sting only on mobs that live, Aimed Shot vs Multi-Shot by damage, hawks,
    melee weaving, aspect reminder, range zone icon by the nameplate.
  - **Warrior** – Shout, Charge, Victory Rush, Execute / Overpower / Revenge, Mortal Strike / Bloodthirst,
    Rend, AoE on packs, Heroic Strike only with spare rage, interrupts.
  - **Rogue** – openers, Slice and Dice, Shank, Sinister Strike to 5 points, Eviscerate, cooldowns, Kick.
  - **Mage** – Frost / Fire / Arcane, Frost Nova when caught, Ice Lance on frozen, procs, Evocation, wand.
  - **Warlock** – Banes and DoTs, Immolate / Conflagrate / Shadowburn, Wrack, Life Tap, Drain Life / Soul.
  - **Priest** – Shield, Pain, Mind Blast, Devouring Plague, Mind Flay / Smite, self-heals.
  - **Paladin** – aura, Might, seals and Judgement, Holy / Crusader Strike, Exorcism, Consecration.
  - **Shaman** – imbue, Lightning Shield, Stormstrike, Maelstrom bolts, totems, shocks, Lava Burst.
  - **Druid** – cat, bear and caster / Moonkin rotations, Mark of the Wild, self-heals.

  Mana / healing potions and self-heal spells when you're low. Hunter and Warlock have been played
  with the addon; reports for the other classes are very welcome (`/frot trace` logs decisions).
- **PvP**: against players the priorities change for every class: interrupts, slows, traps and
  fears, defensive cooldowns when you are low, Viper / Scorpid Sting for hunters, racials, the
  PvP trinket when you are stunned. A hunter with a melee player in their face gets the peel
  chain (Scatter Shot and the trap under it, Freezing Trap, Intimidation, Scare Beast on cat and
  bear druids) and Aspect of the Monkey; nothing is suggested that would free a target your trap
  or Scatter Shot holds.
- **Between fights**: call, revive, heal and feed the pet, a bandage and the best food / drink you
  carry when you are low, Aspect of the Cheetah when you run, Track Humanoids in battlegrounds.
- A second square: long cooldowns, and what to press alongside the main spell: healthstone,
  potions, Read Leyline, Hunter's Mark, racials. On the action bars the next spell gets a green
  frame, the second square's pick an orange one.
- No Serpent Sting on mechanicals and elementals, nor on targets the game hides.
- Read Leyline (Skyborne) before potions when mana or health runs low.
- In a dungeon, when you are the group's top damage on a boss (numbers from Details!): a small
  panel offers a party chat line, one click posts it (once per run; off in Settings).
- **Damage-per-second numbers on your action buttons** (any class): expected damage of one press
  divided by the time it costs you. Instant spells count as one global cooldown (1.5 s); cast-time
  spells count their cast. Read from the spell's tooltip plus your weapon damage, attack power and crit.
  The same number is added to spell tooltips.

![Damage per second in yellow on the action buttons](media/screenshot-dps.png)

![Next-spell square between the unit frames with its key bind and damage](media/screenshot-square-cf.png)

![Range zone icon by the target's nameplate: in range, 20-28 yd](media/screenshot-range-plate.png)

![The pick's name under the square, the range zone by the nameplate](media/screenshot-zone.png)

![Too far: a big arrow takes the square's place until you step closer](media/screenshot-arrow.png)

Numbers are estimates: no hit, armor or resistances; crits counted as double damage; spell power
is not added for casters.

![Settings window: next spell, range zone, big arrow, potions and self-heals, party chat line](media/screenshot-settings.png)

## Commands

`/frot` – settings in Options > AddOns (also the minimap button and the addons menu)
`/frot labels | glow | icon | potions` – toggle features
`/frot unlock` / `/frot lock` – move the icon
`/frot scale 1.2` – icon size
`/frot debug` – print what the addon reads from your buttons
`/frot trace` – keep a log of the addon's decisions (SavedVariables, for bug reports)
`/frot spells` – save your spellbook with spell ids (for bug reports and translations)
`/frot aggro` – what the aggro data log has collected

The addon only shows what to press; you press every key yourself.

## License

MIT
