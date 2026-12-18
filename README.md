# Lames & Lanternes

[![Tests](https://github.com/Hexawar/lames-et-lanternes/actions/workflows/tests.yml/badge.svg)](https://github.com/Hexawar/lames-et-lanternes/actions/workflows/tests.yml)

**English** · [Français](README.fr.md)

<img src="assets/icon.png" width="128" alt="L&L logo">

A turn-based dungeon role-playing game, inspired by the (simplified) **SRD 5.1** rules, which it develops in its own way. The game is playable in English and French.
Engine: **Godot 4.7** (GDScript). Minimalist graphics: colored squares and board-game-style **miniatures** (blue base = heroes, red = monsters). Current version: `2026.12.18.0`.

![Screenshot](docs/capture_jeu.png)

## Running the game

**To play**: download the `.zip` of the [latest version](https://github.com/Hexawar/lames-et-lanternes/releases/latest) (Windows), unzip it and run `LamesEtLanternes.exe`. The game is also on itch.io: <https://hexawar.itch.io/lames-et-lanternes> (same zip, uploaded by hand for each version). Game presentation: <https://hexawar.github.io/lames-et-lanternes/>. The game starts in your system language (English unless Windows is in French); change it in **Settings → Language**.

**Automatic updates** (included since `2026.12.03.2`, which therefore receives all later versions on its own): at launch, the game asks GitHub for the latest published version. If it is newer, a message warns the player, the zip is downloaded, its SHA-256 hash is checked, the executable is replaced and the game restarts. Heroes, saves and settings (user data folder) are kept. Without a connection, the game starts normally. The game folder must be writable (not `Program Files`); otherwise the message asks the player to download the version by hand. `-- --sans-maj` disables the check. The installed version is shown on the title screen, below the title.

**What's new**: on the first launch of a new version (automatic update or zip installed by hand), a window presents the notes of every version released since the last one the player saw (stored in `user://nouveautes.cfg`). A new player, with no heroes, does not see it. The **What's new** button on the title screen shows all the notes. The notes come from [data/versions.md](data/versions.md), and from [data/versions.en.md](data/versions.en.md) when the game is in English (a version without a section there stays in French); both are embedded in the exported game. Only in the exported game: when run from Godot, only the button shows them.

**Publishing a version** (automatic, "Publier" workflow): open a version pull request that sets `application/config/version` (project.godot) to the new number `YYYY.MM.DD.x` and adds its notes to [data/versions.md](data/versions.md) and their English translation to [data/versions.en.md](data/versions.en.md) (also shown in the game's "What's new" window; the release text gives the English first, then the French). In the pull request, a dry run exports the game and prepares the zip (downloadable from the run's artifacts) without publishing anything. On merge, once the tests pass on `main`, the game is exported on GitHub, the zip (`LamesEtLanternes-<version>-windows.zip`: executable, README.txt in English, LISEZMOI.txt in French, license) is built and the release is created with a tag equal to the version: the players' automatic update then finds it. A merge that does not change the version publishes nothing. `tools/preparer_version.py` checks the version format, copies the version into `export_presets.cfg`, checks the notes (French and English) and builds the zip.

**From source**:
- Open the folder in [Godot 4.7](https://godotengine.org/download/), then press F5.
- Or from the command line:
  ```
  Godot_v4.7.2-stable_win64.exe --path <project folder>
  ```
- Demo mode (ready party of 4 heroes, played automatically): add `-- --demo --autoplay`. For a high-level party equipped to match: `-- --demo --demo-niveau=15` (without `--autoplay` to play it yourself).

## How it plays

**First game**: a tutorial accompanies the first expedition. With no heroes, the expedition screen offers to recruit a **recommended party** in one click (dwarf fighter, human cleric, elf wizard, halfling rogue). In game, ten short tips appear at the bottom left of the map, each only once and when it is useful: movement, contract, combat, spells, healing, fallen heroes, level up, chest, trap, stairs. "Got it" moves to the next one, "Disable the tutorial" stops it, and **Settings → Replay the tutorial** starts it again from the beginning. A player who has already made an expedition or has experienced heroes does not see it by default.

1. **The guild** ("Guild" button of the main menu): your heroes are permanent. Recruit up to 12: race (human, elf, dwarf, halfling), class (fighter, rogue, wizard, cleric, barbarian, paladin, ranger, druid, bard, sorcerer, monk, warlock: the twelve SRD classes), ability scores by **4d6 keeping the best 3** or the standard array. Each recruit arrives with their class's starting equipment. Each hero's sheet shows their miniature, statistics and equipment (weapon, ranged weapon, armor, shield, amulet, ring, cloak, wand), which is changed from the shared **Vault**. The **Merchant** sells weapons, armor, potions and scrolls at SRD prices and buys at half price (scrolls included: the Vault lists them after the equipment, with the classes that can read them). Class proficiencies are respected (a wizard wears neither armor nor shield, a two-handed weapon rules out the shield).
   **Contracts**: the guild offers 3 contracts of different types, renewed after each expedition. You pick one when setting out (or none: free expedition). The bounty is paid if the party returns victorious with the goal met; it is worth the contract's rate × the depth of the last floor, +10% per point of renown (up to +100%). Each successful contract gives 1 point of renown, except on Easy (the bounty is still paid); from 3 points, a contract on the board (★) also promises a unique item, if any remain to be found. Progress is shown in game below the header.

   | Contract | Goal | Rate |
   |---|---|---|
   | Purge | Set theme; defeat the lord without losing any hero (a hero brought back to life counts as alive) | 60 gp |
   | Hunt | Crypt: slay 15 undead (up to guild level 10); dwarven fortress: 4 constructs (up to level 12) | 50 gp |
   | Rescue | A prisoner waits on floor 2 to 4: free them before leaving the floor | 50 gp |
   | Relic | A relic is hidden in the secret room of a floor 2 to 4: open its chest before leaving the floor | 60 gp |
   | Forced March | Defeat the lord without ever resting | 80 gp |

   Before an action that would lose the goal (taking the stairs without the floor's prisoner or relic, making camp during a forced march), the game asks for confirmation. If the lord falls while the goal can still be met (undead still to slay, hero to bring back to life), the expedition goes on and a message says what is left to do; "Return to the guild" ends it at any time. A party that returns without its goal sees "Contract failed" (or "Chapter failed") instead of "Victory!", but keeps its gold and loot.

   **Campaign** ("Campaigns" button of the main menu): the Campaigns screen lists the campaigns, each with its progress (not started, current chapter, completed), and shows the one you pick; there is only one for now, "The Black Lantern", a series of written expeditions, the **chapters**, tied together by a story. Each chapter sets its theme, number of floors, goal and a named lord, and opens and closes with a short text. "Prepare chapter" opens the party screen with that chapter (going back returns to the campaigns); a free expedition does not offer it. A chapter's last floor is at least at its minimum depth, the previous floors one step lower each; a party clearly stronger than recommended faces the depth's ordinary lord, if it is more fearsome, under the chapter's title. Once successful (victorious return, goal met), a chapter earns a bounty (its rate × the depth of the last floor, renown included) and one point of renown (except on Easy), and unlocks the next one; if failed, it can be tried again. Between two chapters, free expeditions and contracts let the heroes grow.

   **Campaign choices**: after chapters 2, 3 and 4, the guild makes a choice (in the Campaigns screen) before it can set out for the next chapter. Each option has an immediate effect or shapes the following chapters, and the epilogue takes it into account:

   | After | Choice | Option | Effect |
   |---|---|---|---|
   | Chapter 2 | Maëlle | Have her guide the guild | In the following chapters, each floor's stairs are spotted on arrival |
   | | | Have her warn the villages | 500 gp right away |
   | Chapter 3 | The Dawn Lantern | Keep it for the final assault | In chapter 5, the Nightbringer no longer regenerates and loses its frightful presence |
   | | | Return it to the dwarves | A unique item in the Vault (1,000 gp if none remain) |
   | Chapter 4 | The rift | Pursue him at once | Chapter 5 in 5 floors, Nightbringer at 75% of its HP, but without ever resting |
   | | | Prepare the assault | Chapter 5 in 7 floors, rest allowed, 3 extra potions of healing at the start |

   **End of the campaign**: once chapter 5 is won, an ending screen tells the epilogue according to the choices, with the guild's heroes and the campaign's summary (expeditions, failed chapters). The Campaigns screen then lets you see the epilogue again or **restart the campaign** to make other choices; achievements, statistics and items are kept.

   | Chapter | Theme | Floors | Goal | Minimum depth | Recommended level | Rate |
   |---|---|---|---|---|---|---|
   | 1. The Desecrated Crypt | Crypt | 3 | Defeat the Crypt Defiler | 3 | 1 | 60 gp |
   | 2. The Ferryman's Caverns | Caverns | 4 | Free a scout on floor 3 | 5 | 5 | 70 gp |
   | 3. The Sealed Forge | Dwarven Fortress | 5 | Recover the Dawn Lantern (secret room on floor 4) | 7 | 6 | 80 gp |
   | 4. The Sanctum | Dungeon | 6 | Defeat the Sanctum Executioner without ever resting | 9 | 8 | 90 gp |
   | 5. The Heart of Darkness | Crypt | 7 (or 5) | Defeat the Nightbringer | 11 | 10 | 100 gp |

   The **Nightbringer**, lord of the last chapter, appears nowhere else: an undead that strikes in melee and at range, breathes darkness, regenerates and terrifies on its first turn. It stays the chapter's lord whatever the party's level, with 10% more HP per step of depth beyond the minimum depth.

   **Guild buildings** ("Buildings" tab): built once and for all, they put the gold you have piled up to use.

   | Building | Construction | Effect |
   |---|---|---|
   | Forge | 500 gp | Improves a weapon, armor or shield from the Vault by one bonus point, up to +3: 500 gp for +1, 1000 gp for +2, 1500 gp for +3. No ring, cloak or unique item. |
   | Temple | 750 gp | Brings a dead hero back to life, for 200 gp per hero level. Equipment lost in the dungeon does not come back. |
   | Library | 500 gp | A hero studies and gains a level: 1 gp per 2 missing XP, up to the level of the guild's best living hero minus 1. A recruit can thus catch up with the veterans. |
   **Achievements and statistics** ("Achievements" tab): the guild adds up the statistics of all its expeditions (victories, defeats, monsters and lords defeated, dragons, greatest depth, heroes dropped to 0 HP and heroes killed, gold brought back, contracts and campaign chapters won, campaigns completed) and unlocks 19 achievements, announced in the expedition summary or in the guild: first victory, 10 victories, 100 then 1,000 monsters, a dragon, depth 10 then 20, a victory without any hero falling, a victory without resting, 10,000 gp brought back, 5 contracts, a hero at level 10 then 20, 3 then 9 unique items, all 3 buildings, a campaign chapter won, the campaign completed, then completed without failing a single chapter. Achievements still to come show their progress.

2. **Free expedition**: pick 1 to 4 living heroes from the guild's **gallery** of miniatures: a click adds or removes a hero, their number sets the marching order (no. 1 leads the party) and the card on the right details the hero under the mouse (HP, AC, ability scores, attacks, spells, equipment). Then pick the difficulty and, if you like, a **contract** (see above). The guild's potions and scrolls go with them. The dungeon adapts to the party's level: its **depth** (1 to 20) is the greater of the floor and the party's reference level, and sets the monsters met, the dungeon lord, the gold and the quality of the loot (+1, +2 from depth 4, +3 from 11). The **difficulty** is chosen at the start:

   | | Easy | Normal | Hard |
   |---|---|---|---|
   | Reference level | weakest hero | average level (rounded) | strongest hero |
   | Encounter size | × 0.75 | × 1 | × 1.3 |
   | Chest gold / monster XP | × 0.75 / × 0.75 | × 1 / × 1 | × 1.5 / × 1.25 |
   | Chests with a magic item | 15% | 25% | 40% |
   | Maximum item bonus | by depth | by depth | one step higher (up to +3) |
   | Renown for a successful contract | none | +1 | +1 |

   Example with a level 6 hero and a level 1 hero: depth 1 on Easy, 4 on Normal, 6 on Hard. The difficulty is saved with the game (old saves are on Normal).
3. **Exploring** a dungeon of 5 randomly generated floors, whose **theme** is drawn at random for each expedition (shown at the top of the panel and in the saves):

   | Theme | Floors | Favorite monsters |
   |---|---|---|
   | Dungeon | Rectangular rooms and corridors | Those of the depth |
   | Forgotten Crypt | Many small pillared rooms | Undead: skeletons, zombies, ghouls, wights, and two monsters of its own, the **specter** and the **mummy** (its fist frightens) |
   | Caverns | Irregularly shaped caves, winding tunnels | Beasts: rats, wolves, owlbears, trolls, hydras, purple worms, plus the **giant spider** (poisonous bite) and the **otyugh** (its tentacles restrain) |
   | Dwarven Fortress | Large columned halls, wide corridors | Automatons and invaders: orcs, golems, fire giants, plus the **animated armor**, the **gargoyle** and the **flesh golem** |

   Each theme has its own floor and wall textures; its favorite monsters are added to those of the depth and come up three times as often. Fog of war, chests (gold, potions, scrolls, enchanted weapons and armor, magic items), stairs to the next floor, a **long rest** once per floor (risk of ambush). Items found go into the **party bag** (I key): they can be equipped right away on a hero, outside combat; the replaced item goes back into the bag.
   **Magic items** (found in chests, more and more powerful with depth; each with its own picture):

   | Item | Effect |
   |---|---|
   | Ring / Cloak of Protection | +1 to AC and to all saving throws (they stack) |
   | Ring of Free Action | Never paralyzed, restrained or slowed |
   | Ring of Regeneration | 1d6 HP at the start of each of their combat turns |
   | Cloak of Displacement | Attacks against the wearer have disadvantage until they are hit; the illusion returns on their turn |
   | Wand of Magic Missiles | Magic Missile, usable by anyone |
   | Wands of Web / Fireballs | Web / Fireball, DC 15, spellcasters only |

   Wands have 7 charges (one per use, an action), recharged at each long rest. **Scrolls** (Sleep, Cure Wounds, Fireball, Revivify) are party consumables, like potions: a hero whose class knows the spell reads it at no cost to their spell pool (**Magic items ▾** menu in combat, or with the spells outside combat), with their own DC.

   **Unique items** (one of each, gold name, explanation tooltip on hover): from depth 3, rarely in the chest of a secret room (8%) or in the dungeon lord's treasure (25%). An item the guild already owns (Vault, heroes) is never found again. The Merchant does not sell them but buys them at half price.

   | Item | Effect |
   |---|---|
   | Flame Tongue (longsword) | +2d6 fire damage on every hit |
   | Mace of Dawn (mace) | Against an undead: +2d6 radiant, DC 15 Wisdom save or frightened |
   | Dragon Slayer (greatsword) | +3d6 against dragons |
   | Gearbreaker (battleaxe) | +2d6 against constructs |
   | Sentinel's Bow (longbow) | +2 to hit, no disadvantage for shooting with an enemy in melee |
   | Adamantine Plate (plate) | Critical hits against the wearer become normal hits |
   | Amulet of Mending | At 0 HP, stabilized without a death saving throw |
   | Ring of Vigilance | +5 to initiative |
   | Cloak of Embers | Whoever hits the wearer in melee takes 1d6 fire damage |

   **Traps and secret doors**: each floor hides 3 to 5 traps (far from the start, one in two in a corridor) and, most often, a **secret room** behind a hidden door, with a hidden chest (twice as much gold and always an item, twice as often magic).

   | Trap | Effect (damage by depth: 1d10, 2d10, 4d10, then 10d10) |
   |---|---|
   | Hidden Pit | DEX save to catch the edge, otherwise bludgeoning damage |
   | Poisoned Darts | Trap attack roll against AC, then CON save for half (poison) |
   | Fire Jet (depth 2+) | DEX save for half (fire), also hits heroes in melee range |
   | Collapsing Ceiling (depth 3+) | DEX save for half (bludgeoning), also hits heroes in melee range |

   - **Spotting**: a hero spots on their own a trap within 3 squares or a secret door within 2 squares if their passive Perception (10 + Wisdom, + proficiency for the rogue, the ranger and elves) reaches the DC (12 to 15, +2 per depth tier). **Search [X]** (outside combat): each hero makes a Perception check for what is within 5 squares and in sight; a hiding place can only be searched once.
   - **Disarm [N]** (outside combat, spotted trap in reach): the party's most skilled member makes a Dexterity check (the rogue doubles their proficiency: thieves' tools expertise); success: 10 XP per depth for each hero; failure by 5 or more: the trap goes off.
   - Heroes refuse to step on a spotted trap and clicked paths go around it; a trap only works once. Monsters never trigger them. Outside combat, a hero who fell into a trap is helped back up with 1 HP by their companions.
   **Special rooms**: one or two per floor (never in the starting room or the boss's room), marked by a golden border. The leader who stops there opens a choice window (mouse or keys 1 to 9); "Leave" (or Esc) keeps it in place, and the **Examine** button reopens it later. Rolls are made by the most gifted hero, against a DC of 12 to 15 (+2 per depth tier).

   | Room | Choices |
   |---|---|
   | Mysterious Fountain | **Drink** (d6: stagnant water, poison with CON save for half; healing of half the HP; miraculous water: HP and spell pools restored, plus 25 XP per depth on a 6) or **fill a vial** (+1 potion) |
   | Forgotten Altar | **Pray** (Wisdom, + proficiency for the cleric and the paladin) or **make an offering** (25 gp per depth): party **blessed** until the end of the floor, +1d4 to weapon attacks and saving throws; **loot**: gold, but the guardians attack |
   | Chained Prisoner | **Break the chains** (Strength, + proficiency for the fighter, the barbarian and the paladin; a failure draws monsters) or **pick the shackles** (Dexterity and rogue expertise, DC −2; a failure breaks the lockpick). Once freed, they reveal every trap and secret passage on the floor and hand over their purse (+20 XP per depth) |
   | Runic Grimoire | **Decipher** (Intelligence, + wizard proficiency): 50 XP per depth for each hero and a scroll, or psychic damage to the reader on a failure; **take**: 50 gp per depth |
4. **Combat** as soon as a monster spots you: initiative (d20 + DEX), then on each turn **movement** (speed in squares), one **action** (attack, spell, Dash, Dodge, potion) and a **bonus action** depending on the class. Miniatures slide from one square to the next (monsters play one after another, once the previous one has arrived), the camera follows smoothly, and each blow shows its result above the target: damage, healing in green, "miss", and a flash with a small shake on critical hits.
5. On the **5th floor**, the dungeon lord: an ogre at first, then minotaur, troll, giants, hydra, golems, red dragons and finally a balor at depth 20. Red dragons breathe a cone of **fire breath** (16d6 over 6 squares for the young one, 18d6 over 12 squares for the adult, DEX save for half), recharged on a 5-6 on a d6 at the start of their turn. **Victory**: the heroes return to the guild with their XP, levels and equipment; the gold, the loot found in chests, and the remaining potions and scrolls go to the shared Vault. **Defeat**: the whole party dies (it stays in the hero list, marked dead) and its equipment is lost.

### Rules taken from the SRD

Attack rolls d20 + bonus against AC, critical hits on a 20 (dice doubled) and critical misses on a 1, advantage/disadvantage, saving throws against the spell save DC, unlimited cantrips and spell pool, **death saving throws** (down at 0 HP, 3 successes = stable, 3 failures = dead), pack tactics (rats, kobolds, wolves), multiattack and regeneration (troll) for monsters, undead, XP and advancement **up to level 20** (SRD table), proficiency bonus from +2 to +6, ability score improvements (+2 at levels 4, 8, 12, 16, 19, plus 6 and 14 for the fighter, 10 for the rogue).

House rules for advancement: monster XP is **doubled**, and each new floor is a **milestone**: on reaching floor N, each surviving hero reaches at least level N.

Simplifications: a grid where diagonals cost 1 square; you can move through an ally's square (swapping places). The SRD's spell slots become a single **spell pool** ("Spells 10/10"): a level N spell has a **cost** of N (pool of 2 at level 1, 45 at level 20) and level 6 to 9 spells can only be cast once each per rest. Area spells only hit enemies, and dragon breath only hits heroes.

### Conditions

| Condition | Effects |
|---|---|
| Poisoned | Disadvantage on their attacks. |
| Paralyzed | Can neither move nor act (their turn is skipped); automatically fails Strength and Dexterity saves; attacks against them have advantage, and any melee hit is a critical. |
| Frightened | Disadvantage on their attacks; can't move closer to the source of their fear. |
| Prone | Disadvantage on their attacks; attacks against them have advantage in melee, disadvantage at range. Stands up at the start of their turn for half their movement. |
| Restrained | Can't move; disadvantage on their attacks and Dexterity saves; attacks against them have advantage. |
| Blinded | Disadvantage on their attacks; attacks against them have advantage. |
| Asleep | Like paralyzed (turn skipped, STR and DEX saves failed, advantage against them, critical in melee), but wakes up as soon as they take damage. |
| Stunned | Can neither move nor act; automatically fails Strength and Dexterity saves; attacks against them have advantage. |
| Slowed | Movement halved, -2 to AC and Dexterity saves, no reaction (no opportunity attack), a single attack per turn. |
| Chilled | 2 fewer squares of movement on their next turn (Ray of Frost). |
| Mocked | Disadvantage on their next attack roll (the bard's Vicious Mockery). |

- **Sources**: the **wolf**'s bite (DC 11 STR save or prone), the **ghoul**'s claws (DC 10 CON save or paralyzed; elves are immune), the adult red dragon's **Frightful Presence** (DC 19 WIS save or frightened), the **mummy**'s fist (DC 11 WIS save or frightened), the **giant spider**'s bite (DC 11 CON save or poisoned), the **otyugh**'s tentacles (DC 13 STR save or restrained), and the spells Ray of Sickness, Web, Hold Person / Hold Monster, Sunburst (blinds).
- **Control spells**: **Sleep** (no save: 5d8 HP of enemies put to sleep around the target, from weakest to strongest), **Command** (WIS save or prone, and loses their next turn), **Fear** (WIS save or frightened: enemies within 3 squares flee instead of acting), **Slow** (WIS save or slowed, 6 enemies at most), **Power Word Stun** (no save, one target with 150 HP or less, then a CON save each turn).
- **Bardic Inspiration** (bard): a pink "I" marker on the ally, who adds the die to their next attack roll or saving throw.
- **Utility cantrips** (free, unlimited): **Ray of Frost** (wizard: 1d8 cold at range, the target hit is chilled), **Shocking Grasp** (wizard: 1d8 lightning in melee, without disadvantage; the target hit can't take reactions until its turn, so you can move away from it without an opportunity attack), **Spare the Dying** (cleric: stabilizes an ally at 0 HP in reach), **Guidance** (cleric: +1d4 to an adjacent ally's next ability check: initiative, search, disarming, an event's challenge), **Resistance** (cleric, level 4: +1d4 to an adjacent ally's next saving throw). Guidance and Resistance: only one ally at a time per cleric, green or gold "+" marker, ends with the combat (10 rounds at most).
- **Duration**: the victim repeats their saving throw at the end of each of their turns (10 rounds at most); all conditions end with the combat. The cleric cures them with **Lesser Restoration** (poisoned, paralyzed, blinded).
- **Heroes' saving throws**: proficiency in those of their class (fighter STR/CON, rogue DEX/INT, wizard INT/WIS, cleric WIS/CHA, barbarian STR/CON, paladin WIS/CHA, ranger STR/DEX, druid INT/WIS, bard DEX/CHA, sorcerer CON/CHA, monk STR/DEX, warlock WIS/CHA; the monk is proficient in all of them at level 14). Halflings have advantage against fear, dwarves against poison. Dungeon lords have advantage against conditions.
- **Immune**: undead to poison and sleep; golems to poison, paralysis, fear and sleep.
- On the map, each condition is a colored marker on the miniature (V poisoned, P paralyzed, ! frightened, T prone, E restrained, A blinded, Z asleep, S stunned, R slowed, G chilled, M mocked); the party sheet and the target panel detail them (tooltip).

### Advancement up to level 20

| Class | Features | Spells |
|---|---|---|
| Fighter | Second Wind (1) · **Action Surge**: one more action, once per rest (2; twice at 17) · Critical on 19-20 (3), 18-20 (15) · 2 attacks (5), 3 (11), 4 (20) · Survivor: regenerates below half their HP (18) | — |
| Rogue | Sneak Attack 1d6 to 10d6 · Cunning Action (2) · **Uncanny Dodge**: half damage from one attack per round (5) · Elusive: never advantage against them (18) · Lucky (20) | — |
| Wizard | Sculpt Spells (2) · Empowered Evocation: + INT to damage (10) · Greater Arcana (11) · Spell Mastery: free Magic Missile and Scorching Ray (18) | Fire Bolt, **Ray of Frost**, **Shocking Grasp**, Magic Missile, Ray of Sickness, Burning Hands, **Sleep** (1) · Scorching Ray, Web, Hold Person (3) · **Fear**, **Slow**, Fireball (5) · Blight (7) · Cone of Cold, Hold Monster (9) · Disintegrate (11) · Finger of Death (13) · **Power Word Stun**, Sunburst (15) · Meteor Swarm (17) |
| Cleric | Disciple of Life: improved healing (1) · **Turn Undead** (2) then destroy (5) · Divine Strike 1d8 (8), 2d8 (14) · Miracles (11) · Supreme Healing: maximum healing (17) | Sacred Flame, **Spare the Dying**, **Guidance**, **Command**, Cure Wounds, Healing Word (1) · Prayer of Healing (3, outside combat), Hold Person, **Lesser Restoration** (3) · **Resistance** (4) · Spirit Guardians, **Revivify**, Mass Healing Word (5) · Mass Cure Wounds, Flame Strike (9) · Heal, Harm (11) · Fire Storm (13) · Sunburst (15) · Mass Heal (17) |
| Barbarian | **Rage** as a bonus action (2 to 6 per rest, unlimited at 20): +2 to +4 melee damage, damage taken halved, advantage on Strength saves · Unarmored Defense: AC 10 + DEX + CON (1) · **Reckless Attack**, Danger Sense (2) · 2 attacks, +2 squares of movement (5) · Feral Instinct: advantage on initiative (7) · Brutal Critical: +1 die (9), +2 (13), +3 (17) · Relentless Rage (11) · Primal Champion: STR and CON +4 (20) | — |
| Paladin | **Lay on Hands**: pool of 5 × level HP (1) · **Divine Smite**: +2d8 radiant for a cost of 1, Defense style: +1 AC in armor (2) · 2 attacks (5) · **Aura of Protection**: + CHA to saves of allies within 2 squares (6; 6 squares at 18) · Aura of Courage: allies immune to fear (10) · Improved Divine Smite: +1d8 radiant on every hit (11) | Half-caster (Charisma, spells from level 2): Cure Wounds (2) · Lesser Restoration (5) · Revivify (9) |
| Ranger | Natural Explorer: vision +1 square (1) · Archery style: +2 to hit at range (2) · **Colossus Slayer**: +1d8 once per turn against a wounded target (3) · 2 attacks (5) · Uncanny Dodge (15) · Foe Slayer: + WIS to Colossus Slayer (20) | Half-caster (Wisdom, spells from level 2): **Hunter's Mark** (bonus action, +1d6 on every weapon hit), Cure Wounds (2) · Lesser Restoration (5) · Volley (9) · Storm of Arrows (17) |

| Druid | **Wild Shape** as a bonus action (2): until the end of the combat, 4 × level + 4 temporary HP and claws 2d6 + WIS (2d8 at 6, 2d10 at 10, 2d12 at 14), twice per rest; no spells in that form before Beast Spells (18) · Archdruid: unlimited Wild Shape (20) | Wisdom: **Produce Flame**, Guidance, Cure Wounds, Healing Word, **Thunderwave**, **Entangle** (1) · Lesser Restoration, Hold Person (3) · Resistance (4) · **Call Lightning** (5) · Blight, **Ice Storm** (7) · Mass Cure Wounds (9) · Heal (11) · Fire Storm (13) · Sunburst (15) |
| Bard | **Bardic Inspiration** as a bonus action: +1d6 (d8 at 5, d10 at 10, d12 at 15) to the next attack roll or saving throw of an ally within 12 squares, CHA times per rest (1) · Jack of All Trades: half proficiency to initiative, Perception, disarming and challenges (2) · Countercharm: allies within 6 squares have advantage against fear (6) · Magical Secrets (10) · Superior Inspiration (20) | Charisma: **Vicious Mockery**, Cure Wounds, Healing Word, Sleep, **Dissonant Whispers** (1) · Hold Person, Lesser Restoration (3) · Fear, Slow (5) · Mass Cure Wounds, Hold Monster (9) · Fireball, Revivify (10) · Power Word Stun (15) · **Power Word Kill** (17) |
| Sorcerer | Draconic Resilience: AC 13 + DEX without armor, +1 HP per level (1) · Sorcery Points: as many as their level (2) · **Quickened Spell**: 2 points to cast their next spell as a bonus action (3) · Elemental Affinity: + CHA to fire spells (6) · Sorcerous Restoration (20) | Charisma: Fire Bolt, Ray of Frost, Shocking Grasp, Magic Missile, Burning Hands, Sleep (1) · Scorching Ray, Hold Person, Web (3) · Fireball, Slow, Fear (5) · Cone of Cold, Hold Monster (9) · Disintegrate (11) · Finger of Death (13) · Power Word Stun, Sunburst (15) · Meteor Swarm (17) |
| Monk | Unarmored Defense: AC 10 + DEX + WIS · **Martial Arts**: unarmed 1d4 (1d6 at 5, 1d8 at 11, 1d10 at 17), one strike as a bonus action after attacking (1) · **Ki** (as much as their level): **Flurry of Blows**, Patient Defense, Step of the Wind; +2 squares (2; up to +6 at 18) · Deflect Missiles (3) · 2 attacks, **Stunning Strike** (5) · Evasion (7) · Purity of Body: immune to poison (10) · Diamond Soul (14) · Perfect Self (20) | — |
| Warlock | **Pact Magic**: a small spell pool (1 at level 1, 20 at 17), half of which returns after each combat · Fiend pact: CHA + level temporary HP when they slay an enemy (1) · Agonizing Blast: + CHA to each beam (2) · **Mystic Arcanum**: free level 6 to 9 spells, once per rest each (11) | Charisma: **Eldritch Blast** (1 beam of 1d10, 2 at 5, 3 at 11, 4 at 17), **Hex** (bonus action, +1d6 on every hit), Burning Hands, Command (1) · Scorching Ray, Hold Person (3) · Fear, Fireball (5) · Blight (7) · Flame Strike, Hold Monster (9) · **Circle of Death** (11) · Finger of Death (13) · Power Word Stun (15) · Power Word Kill (17) |

Half-casters (paladin, ranger) have the spell pool of a caster of half their level (2 at level 2, 20 at level 20), and spells of level 5 at most. New spells: **Thunderwave** (enemies in melee range, CON save, 2d8), **Entangle** (STR save or restrained, within 2 squares of the target), **Dissonant Whispers** (WIS save, 3d6), **Call Lightning** (3d10), **Ice Storm** (4d10), **Circle of Death** (8d6 within 3 squares), **Power Word Kill** (kills without a save a creature with 100 HP or less).

Cantrips gain a die at levels 5, 11 and 17. **Revivify** brings back a hero who died during the expedition (with 1 HP). A hero's sheet, in the guild, lists their features and the next milestone to unlock.

![Level 18 party against a fire giant and a stone golem](docs/capture_niveau18.png)

## Saves

- 5 slots to choose from (pause menu or F5, outside combat), plus an **autosave** on each new floor and when returning to the menu.
- Main menu: "Continue expedition" resumes the expedition in progress from its most recent save (its location is shown under the button, which is greyed out when no expedition is in progress: saves of an expedition finished since then stay in "Load"), "Load" shows all the saves (party, floor, level, gold, date), which can be deleted; a save of an expedition finished since then is marked as such and can no longer be loaded (its heroes are already back, it would be settled twice).
- On defeat, only the autosave is erased: your manual slots remain available to try again.
- Files: `%APPDATA%\Godot\app_userdata\Lames & Lanternes\sauvegardes\`, the guild in `guilde.txt` in the same place. The tests use a separate folder.

### Opportunity attacks

Leaving an enemy's reach (moving from a square adjacent to it to one that is not) lets it make a melee attack with its **reaction**: only one per round, hero or monster. Circling around it without leaving it provokes nothing.

- **Disengage** (E key): for an action, the hero moves without provoking opportunity attacks until the end of their turn. The **rogue** does it as a bonus action (Cunning Action) and keeps their action to attack.
- No reaction for a creature that is paralyzed, unconscious or fleeing (Turn Undead), nor for a shooter without a melee weapon; the rogue's Uncanny Dodge also uses up their reaction.
- An opportunity attack that knocks the fleeing creature prone, restrains it or paralyzes it (wolf, ghoul) stops it dead; a hero who falls unconscious ends their turn.
- In combat, the turn panel warns when the active hero is in reach of an enemy that can strike them this way.

## Controls

The key letters below are those of the game, whatever the language. Movement uses key positions, so it is WASD on a QWERTY keyboard and ZQSD on an AZERTY one.

| Key | Effect |
|---|---|
| Arrows / WASD / numpad (7-9-1-3 for diagonals) | Move; toward a monster = melee attack |
| Left click | Target a monster (two clicks or a double-click = attack), choose an ally to heal, move to a square |
| Right click | Square menu: attack, cast a spell on the creature, potion or healing on an ally, disarm a trap, go down, go here, examine |
| Hovering over a square | Path shown square by square, with the number of squares; in combat, the dots turn red beyond the remaining movement, and an orange "!" marks the square that would trigger an opportunity attack |
| Cursor shape | Crosshair on an enemy, hand on an ally or an object (chest, stairs, trap…), arrows on a reachable square, no-entry sign out of reach |
| Hovering over a miniature | Tooltip below the miniature (above it at the bottom of the map): name, HP, AC, conditions; class and level for a hero |
| Spell chosen in **Spells ▾** | Mouse aiming: the area hit is shown on hover (red out of range), a click casts the spell; right-click or Esc to cancel |
| Mouse wheel | Zoom the map |
| Middle button (drag) | Drag the map to look elsewhere; it recenters on the next move |
| F | Attack the target (out of reach, the hero first moves up to it, stepping over their allies) |
| 1 to 9, 0 | The active hero's spells, in the order of the **Spells ▾** menu (the button opens the list with costs and descriptions) |
| B | Bonus action (Second Wind / Cunning Action / Rage / Wild Shape / Bardic Inspiration / the monk's unarmed strike) |
| C | Action Surge (fighter, after using their action), Reckless Attack (barbarian), Divine Smite (paladin), Quickened Spell (sorcerer), Flurry of Blows (monk) |
| T | Turn Undead (cleric), Lay on Hands (paladin), Stunning Strike (monk) |
| G / V | Dash / Dodge (the monk, with their action used, does it as a bonus action for 1 ki point) |
| E | Disengage (the rogue: as a bonus action) |
| P | Potion |
| I | Party bag: equip the loot found (outside combat) |
| Tab | Next target (combat) / change leader (exploration) |
| Space | End turn |
| R / Enter | Long rest / go down the stairs |
| X / N | Search (traps, secret doors) / disarm a spotted trap |
| F5 / F9 | Save / load a game |
| Esc | Cancel spell aiming, otherwise pause menu: resume, save, load, sound volumes, back to the main menu |
| M | Mute / unmute |
| F1 | Controls help |

## Architecture

```
scripts/
  data/game_data.gd     races, classes, spells, monsters, rules tables
  core/dice.gd          seeded, reproducible dice ("2d6+3", criticals, 4d6)
  core/creature.gd      heroes and monsters (pure, serializable data)
  core/dungeon.gd       floor generation, line of sight, field of view
  core/guild.gd         the guild: permanent heroes, shared Vault, gold, potions, merchant, buildings, contracts
  core/contracts.gd     guild contracts: board, goals, bounties
  core/campaign.gd      campaign: written chapters (theme, floors, goal, lord, texts), choices and their effects, epilogue, progress
  core/achievements.gd  guild achievements and tracked statistics
  core/game_state.gd    authoritative state: apply_action(), combat, monster AI, saving
  core/auto_player.gd   automatic player (tests and demo)
  core/lang.gd          game language: Lang.t() / Lang.f(), language setting
  net/game_session.gd   "Session" autoload: the interface's single entry point to the state; multiplayer network (ENet)
  ui/sons.gd            "Sons" autoload: sound effects, cross-faded music, volumes
  ui/                   menu, character creation, game screen, map rendering
  ui/tutorial.gd        first-expedition tutorial: in-game tips, recommended party
  ui/menu_screen.gd     main menu: continue, campaigns, free expedition, guild, load, settings, what's new
  ui/campaign_screen.gd Campaigns screen: list of campaigns, chapters, choices between chapters, epilogue
  ui/epilogue_screen.gd campaign ending screen: epilogue according to the choices, heroes, summary
  ui/updater.gd         automatic update from GitHub releases (exported Windows game)
locale/en.po            English translation of the game's texts
tests/                  headless tests
assets/minis/           miniatures (one per hero class and per monster type)
assets/decor/           textures for the floor, walls, stairs, chests, traps, secret door and special rooms
assets/items/           item icons (weapons, armor, shield, amulet, rings, cloaks, wands, scrolls, potion)
assets/sons/            sound effects (WAV)
assets/musiques/        looping ambient music (OGG)
tools/gen_minis.py      miniature generation script (local ComfyUI + rembg)
tools/gen_sons.py       sound effect and music generation script (local ComfyUI)
tools/gen_logos.py      logo generation script
tools/traductions.py    extraction and checking of the translations
```

All the logic is **separate from the display**: the interface only sends actions (`{"type": "attack", "target": 12}`) to `Session.submit()`, which has them validated and applied by `GameState`.

### Multiplayer

**Playing together**: main menu → **Multiplayer**. Each player enters their name.
- **Online** (over the Internet, with no setup): the host clicks "Host an online game"; the game appears in the "Online games" list of the other players, who join it in one click (a full game or one with another version is greyed out). The main menu also offers an **online chat** with every connected player (joined once, then remembered; clicking a name hides that player's messages), and each game has its own chat, in the lobby and under the log in play.
- **Local network or IP address** (folded section under the list): the host clicks "Host" (default port 24660); the lobby shows the address of their computer, to give to the others. On the same network, that is enough; over the Internet, the host must open this port (UDP) on their router and allow the game through their firewall.
- The others enter that address and click "Join" (up to 4 players, with the same game version: a player with another version is refused with a message).
- In the lobby, **each player brings a single hero from their own guild**: the host picks theirs (with the difficulty and the contract), the others pick theirs in the lobby (or recruit one). At the end of the expedition, each hero returns to their player's guild with their experience, level and equipment (dead, they come back dead; party defeated, their equipment is lost), and the gold is split equally; the bag's loot, the potions and the contract bounty go to the host. A player who leaves mid-way leaves their hero to the host; if they come back under the same name they get it back, otherwise their hero does not return home. "Set off on the expedition!" starts the game for everyone; "Resume the current expedition" reloads the host's latest save.
- While exploring, anyone moves the group; in combat, each player plays their own heroes' turns (the others see "wait for your turn"). Only the host saves; at the end of the expedition, everyone returns to the lobby.

The network layer is in `game_session.gd` (`Session` autoload), the lobby screen in `lobby_screen.gd`.
- Online: the **relay** (`serveur/relais`, a Cloudflare Worker with a Durable Object, on the free plan) receives the WebSocket connections of every player, host included: no incoming connection on anyone's side, so no port to open. It keeps the list of open games and the menu chat (last 30 messages kept, 200 characters, flood control, 8 connections per address), and forwards a game's packets: a player only writes to the host, the host to one player or to all, and the relay stamps each packet with its real sender. On the game side, `RelayPeer` (`relay_peer.gd`) is a `MultiplayerPeer` like ENet: `Session.host_online()` / `join_online(code)` replace `host_game()` / `join_game()` and everything else (RPCs, lobby, sync) is the same. The game list and menu chat go through the `EnLigne` autoload (`online.gd`, settings in `user://en_ligne.cfg`); the game chat goes through the host (`Session.send_chat()`, `chat_received` signal). Relay address: `EnLigne.DEFAULT_URL` (empty: online play hidden), or `-- --relais=<url>` on launch.
- **Moderation** of the menu chat: `python tools/relais_admin.py liste` (kept messages with their number and source, bans, open games), `supprimer <n>` (the message also disappears from the players' screens), `vider` (clear), `bannir --nom <name>` (can no longer write) or `bannir --source <source>` (address disconnected and refused), with `--minutes` (24 h by default) and `--effacer` (also removes their messages), then `lever` (lift). The source is a pseudonym of the author's address (salted hash): an address can be banned without ever being seen. The tool calls the relay (`POST /admin`) with a secret key: the Worker's `ADMIN_KEY` secret, never in the game or the repository, read by the tool from the `LAMES_RELAIS_CLE` variable or the `~/.lames-relais-cle` file. Without that secret, moderation is closed.
- Putting the relay online (free Cloudflare account): in `serveur/relais`, `npm install`, `node node_modules/wrangler/bin/wrangler.js login`, then `... deploy` (`npx wrangler` fails in a folder whose name contains `&`); copy the address you get (`wss://lames-relais.<account>.workers.dev/ws`) into `EnLigne.DEFAULT_URL`. Moderation key: generate a long random key, keep it in `~/.lames-relais-cle`, and give it to the Worker with `... secret put ADMIN_KEY`. Local test: `... dev --port 8787 --var ADMIN_KEY:cle-de-test-locale`, then the game with `-- --relais=ws://127.0.0.1:8787/ws` (and the tool with `--url http://127.0.0.1:8787`).
- Lobby: on connection, a player sends their name and version (`_rpc_hello`); the host keeps the player list, their hero and the one each player brings (`bring_hero`: the hero sent by the player, checked by the host), and sends it to everyone on every change (`_rpc_lobby`, `lobby_changed` signal). As long as `Session.playing` is false, no game state is sent. `start_net_expedition()` and `resume_net_expedition()` give each hero its player (`owner_peer`). In the expedition, a hero brought by another player has a negative uid and `GameState.guests` keeps their player (name) and their uid in their guild: `finish_expedition()` does not put them in the host's guild but sends them back to their player with their share of the gold (`_rpc_hero_back`); `back_to_lobby()` brings everyone back to the lobby (`lobby_opened` signal).
- One player hosts (`Session.host_game(port)`, ENet, default port 24660, up to 4 players); the others join (`Session.join_game(address, port)`, then the `net_connected` or `net_failed` signal).
- Only the host runs `GameState.apply_action()` and the monster AI. A player who joined sends their actions to the host (`submit()` → RPC); the host applies them on behalf of the sender (never the player id the sender announces) after filtering the values (no objects, a move direction must be a `Vector2i`).
- Each hero has an owner (`Creature.owner_peer`); the host hands a hero to a connected player with `Session.assign_hero(id, peer)`. In combat, `GameState` rejects an action from anyone but the player whose hero's turn it is; outside combat, every player moves the group together.
- After every change, the host sends everyone the complete state (`GameState.net_dict()`: the save plus the pending event, alerts and log counter; about 20 KB, under 3 KB compressed with zstd) with the new log lines, sound effects and visual effects. On the other players' side, `Session` emits the same signals as in single player (`state_changed`, `log_added`, `sounds_played`, `fx_played`, plus `state_reset` for a new expedition): the game screen does not see the difference. A player joining mid-game receives the current state and log at once.
- The expedition, the guild and the saves stay the host's: elsewhere, `save_game()` and the return to the guild are refused (`Session.remote_state`). When a player leaves, the host takes over their heroes so the game is not stuck on their turn; when the host closes the game, the others receive `net_closed`.
- Full state rather than replaying actions on each side (the seeded dice would allow it): no desynchronization is possible, at the cost of a few KB per action.

## Miniatures

The 33 miniatures in `assets/minis/`, the scenery in `assets/decor/` and the icons in `assets/items/` were generated on the local ComfyUI server (Flux schnell), then cut out with rembg. To add or redo one, start ComfyUI and run:

```
<ComfyUI folder>\venv\Scripts\python.exe tools\gen_minis.py <output_folder> <key1,key2|all|decor|objets> [seeds]
```

Then copy the `<key>.png` file into `assets/minis/`. The key is the name of the class or monster, as in `game_data.gd`. Without a picture, the game shows a round token marked with a letter.

## Sound

The 22 sound effects in `assets/sons/` and the music in `assets/musiques/` were generated locally with ComfyUI: **Stable Audio Open 1.0** for the sound effects (Stability AI Community License), **ACE-Step** for the music (Apache 2.0). The game triggers the sound effects (`GameState.sfx()`, passed on by `Session.sounds_played`); the `Sons` autoload plays them and chains the menu, exploration and combat music. Volumes and muting are set in the main menu's **Settings** screen or in the pause menu (saved in `user://reglages.cfg`). A missing file is simply ignored.

To redo a sound (ComfyUI started with `--fp32-vae --disable-dynamic-vram`, needed by the ACE-Step decoder on some graphics cards):

```
<ComfyUI folder>\venv\Scripts\python.exe tools\gen_sons.py <output_folder> <key1,key2|bruitages|musiques> [seeds]
```

## Languages

The game exists in **French** and **English**: chosen in the Settings ("System language" by default: French if Windows is in French, English otherwise), saved in `user://langue.cfg`.

French is the source language: each French text in the code serves as an identifier, and `locale/en.po` gives its English translation. Godot translates the fixed text of buttons, labels and tooltips on its own; composed sentences go through `Lang.f("%s attaque %s", [a, b])` (translated template, then each text argument that has a translation: monster, item or spell name), other texts through `Lang.t("...")` (`scripts/core/lang.gd`). The data (`game_data.gd`, `campaign.gd`...) stays in French and is translated at display time.

After adding or changing a text:
```
python tools/traductions.py extraire     # adds the new texts to locale/en.po (empty translation)
python tools/traductions.py manquants    # lists what remains to be translated
python tools/traductions.py verifier     # fails if a translation is missing, a %s / %d differs, or a translation is itself a French text translated differently
```
The `%s` and `%d` of a translation keep the French order (Godot cannot reorder them). The check runs on every pull request. The release notes have their own English file, `data/versions.en.md` (same sections as `data/versions.md`). The GitHub release text is in English, then French. The presentation page exists in both languages: `docs/index.html` in English at the site's main address, `docs/fr/index.html` in French (shared style in `docs/style.css`, a link from one to the other at the top right); a browser in French is sent to the French page, unless the visitor has chosen English. A change to one goes into the other. The game's executable and the repository description on GitHub are in English.

This README has a French version, [README.fr.md](README.fr.md): a change to one goes into the other in the same pull request.

## Tests

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/run_tests.gd   # rules, levels 1 to 20, difficulties, conditions, opportunity attacks, barbarian / paladin / ranger, druid / bard / sorcerer / monk / warlock, campaign, saving, English version (12 games played in English), 5 × 40 simulated games (one series per difficulty, plus two with the new classes) + 3 × 24 at high level + 5 × 16 campaign chapters
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/ui_smoke.gd    # menu, creation, game, resume, campaign, tutorial, language choice, release notes
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/net_test.gd    # multiplayer: a host and a player linked by ENet on this machine
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/relay_test.gd  # online play: game list, chats, game and refusals through the relay (started locally first, see Multiplayer)
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/diag.gd -- 3 4 # log of one game (seed, number of heroes)
```

**On GitHub** (`.github/workflows/tests.yml`): on every pull request to `main`, on every merge and on demand (Actions tab), Godot 4.7.2 for Linux (SHA-256 hash checked) runs the interface test, the network test, then the full rules suite. `tests/ci_run.sh` fails the run on an "ÉCHEC" line, a script error, a missing success line or a stuck test (maximum duration). The result is shown in the pull request before it is merged.

## Rules license

This game uses content from the System Reference Document 5.1 ("SRD 5.1") by Wizards of the Coast LLC, available at https://dnd.wizards.com/resources/systems-reference-document. The SRD 5.1 is licensed under the Creative Commons Attribution 4.0 International License (https://creativecommons.org/licenses/by/4.0/legalcode).

The game departs from these rules as it develops; only the part taken from the SRD 5.1 falls under this license, the rest of the game being under the GPL v3 (see below).

## License and credits

- **Source code**: GNU General Public License v3 (see [LICENSE](LICENSE)). You may study, modify and redistribute the game, provided you publish your changes under the same license.
- **Images** (miniatures, scenery, items, logo): generated locally with FLUX.1 [schnell] (Black Forest Labs, Apache 2.0) via ComfyUI, cut out with rembg.
- **Sound effects**: generated with Stable Audio Open 1.0 — Powered by Stability AI (Stability AI Community License).
- **Music**: generated with ACE-Step (Apache 2.0).
- **Rules**: SRD 5.1 by Wizards of the Coast, CC-BY-4.0 (see above). "Lames & Lanternes" is neither affiliated with nor endorsed by Wizards of the Coast.

## Contributing

Proposals are welcome as *pull requests*: the `main` branch is protected and every change is reviewed and approved by the author before being merged.
