# Lames & Lanternes versions (English)

English translation of `data/versions.md`, shown in the game's "What's new" window when the game is in English, and first in the GitHub release text. Same sections `## AAAA.MM.JJ.x`, same rules: written for the players, `**bold**` and `- ` lists are rendered, this preamble is not shown. **Every version published must have its section here too** (checked by `tools/preparer_version.py notes`); a version missing here is shown in French.

## 2026.12.18.0

**Fix: a secret door you failed to find can still be found.**

- **Search [X]** can now be repeated after a failure. Before, each hiding spot could only be searched once: if every hero failed their check, the secret room could no longer be found, nor the relic of a Relic contract.
- **Searching again makes noise**: one time in four, wandering monsters appear. The first search of a spot is still safe.

## 2026.12.15.0

**Multiplayer: each player brings their own hero.**

- **In the lobby**, each player picks **one hero from their own guild**, or recruits one on the spot. The host also brings just one. The lobby shows the players who have not picked yet.
- **At the end of the expedition**, each hero goes back to their player's guild with their experience, level and equipment. A dead hero can be brought back to life by their guild's temple; if the party is defeated, their equipment is lost, as in solo play.
- **Gold is shared** equally between the players. The loot in the bag, the potions and the contract bounty go to the host.
- **If a player leaves**, the host plays their hero until they come back: rejoining under the same name gives it back, even when the host resumes a saved expedition.

## 2026.12.14.0

**New: multiplayer, up to 4 players.**

- **Main menu → Multiplayer**: host a game or join one, under the name of your choice.
- **Online, with no setup**: the "Online games" list shows the games waiting for players (host, number of players, in the lobby or on an expedition, difficulty). One click joins a game, and there is nothing to open on your router.
- **Local network or IP address**: still available, in the folded section under the list.
- **Lobby**: the host picks the party from their guild's heroes, the difficulty and the contract. Each player who joined takes **one hero**; the host plays the others. "Set off on the expedition!" starts the game for everyone, and the host can also resume their current expedition with everyone.
- **In game**: everyone moves the party while exploring; in combat, each player plays their hero's turn. If a player leaves, the host takes over their hero. Only the host saves, and the loot and experience go to their guild.
- **Chat**: in the main menu (bottom right, with every online player; click a name to hide their messages) and in the game, in the lobby and under the log.
- All players need the same version of the game: a game from another version is greyed out.

## 2026.12.07.2

- The Ranger class was shown as "Stow" on the party screen: it is shown as "Ranger" again.
- The game is also available on **itch.io**: https://hexawar.itch.io/lames-et-lanternes

## 2026.12.07.1

**New: a redesigned main menu and a Campaigns screen.**

- A nicer **main menu**: dungeon flagstones lit at the center, bronze-edged buttons. "Continue expedition" comes first, with where the game stands, then **Campaigns**, **Free expedition** and **Guild**.
- **Campaigns screen** (menu button): each campaign with its progress, story, chapters, the choices between chapters, "Prepare chapter" and the epilogue. It replaces the guild's Campaign tab. Your campaign progress is kept as it is.
- "**Continue expedition**" is greyed out when no expedition is in progress. A save of an expedition finished since then is no longer offered.
- "**Load**" marks a save of an expedition finished since then ("Expedition finished"): it can no longer be loaded, so gold and loot are not brought back twice, but it can be deleted.
- The game asks for confirmation before taking the stairs without the floor's prisoner or relic, and before making camp during a forced march.
- If the lord falls while the objective can still be met (undead still to slay, a hero to bring back to life), the expedition goes on and a message says what is left to do. "**Return to the guild**" ends it whenever you want.
- A party that returns without its objective sees "Chapter failed" or "Contract failed" instead of "Victory!"; it keeps its gold and loot.

## 2026.12.07.0

**New: the game in English.** Lames & Lanternes can now be played in English or French.

- **The whole game** is available in English: menus, guild, combat log, spells, items, monsters, campaign, tutorial and the What's new window.
- The game starts in **your Windows language** (French if Windows is in French, English otherwise). To change it: **Settings → Language**.
- The zip contains a `README.txt` in English next to the `LISEZMOI.txt`.
- A game saved in the middle of a floor keeps the names of that floor's monsters in the language it started in; the next floor follows the chosen language.

## 2026.12.06.0

**New: the "Black Lantern" campaign and five new classes.**

- **Campaign** (new "Campaign" tab in the guild): five written chapters, from the desecrated crypt to the heart of darkness, each with its own dungeon, goal and named lord. A successful chapter earns a bounty and unlocks the next one; a failed one can be tried again.
- Between chapters, the guild makes **three choices** that shape what follows, up to the final battle against the **Nightbringer**. An **epilogue** tells the ending according to your choices, and the campaign can be started over to make different ones.
- **Five new classes**: druid (Wild Shape), bard (Bardic Inspiration), sorcerer (sorcery points, Quickened Spell), monk (martial arts and ki) and warlock (pact magic, Eldritch Blast), with eleven new spells.
- **Utility cantrips**: the wizard gains Ray of Frost and Shocking Grasp; the cleric, Spare the Dying, Guidance and Resistance.
- **Party selection redesigned**: the guild's heroes are shown as a gallery of miniatures. A click adds or removes a hero, their number sets the marching order (no. 1 leads the party), and a card details the hero under the mouse.
- **Tutorial** for the first expedition: a recommended party to recruit in one click, then ten short tips in game, each one when it is useful. "Replay the tutorial", in the Settings, starts it again.
- **Spells**: when only one enemy is in range, the spell goes straight to it. An enemy out of range can no longer be targeted, and a spell with no enemy in range is grayed out.
- Three new campaign **achievements** (19 in all).
- Fix: a guild from before achievements unlocks, when opened, the ones it had already earned (buildings built, level 10 heroes).

## 2026.12.05.0

**New: the guild grows.** Buildings to build, contracts to fulfill, achievements to unlock and nine unique items to discover.

- **Unique items**: nine legendary items, each one of a kind, with an effect of its own (Flame Tongue, Mace of Dawn, Dragon Slayer, Gearbreaker, Sentinel's Bow, Adamantine Plate, Amulet of Mending, Ring of Vigilance, Cloak of Embers). They can be found from depth 3, in the chest of a secret room or the dungeon lord's treasure. Their name is shown in gold.
- **Guild buildings** (new "Buildings" tab): the **Forge** (500 gp) improves a weapon, armor or shield from the Vault up to +3; the **Temple** (750 gp) brings a dead hero back to life, for 200 gp per level; the **Library** (500 gp) gives a level to a hero left behind, up to one level below the best hero.
- **Contracts**: when an expedition sets out, the guild offers three contracts (purge, hunt, rescue, relic, forced march). Once fulfilled, a contract earns a gold **bounty** and one point of **renown** (except on Easy). Renown raises bounties, and from 3 points a contract also promises a unique item. The contract's progress is shown in game.
- **Achievements and statistics** (new "Achievements" tab): the guild's feats are counted (expeditions, monsters defeated, depth reached, gold brought back…) and 16 achievements can be unlocked; they are announced when an expedition returns.
- **Mouse play**: the **path** is shown on hover, with the number of squares; in combat, it turns red beyond the remaining movement, and an orange "!" warns of an opportunity attack.
- **Spells are aimed with the mouse**: the area hit is shown on hover, a click casts the spell, right-click or Esc cancels.
- **Right-click** opens a menu: attack, cast a spell, give a potion, heal, disarm a trap, go down, go here, examine.
- The **cursor** changes with the square under it, a **double-click** on an enemy attacks it, and the **middle button** drags the map.
- The abbreviated item stats (AC, save, DC, damage) are explained in a **tooltip**, in the guild as in the party bag.

## 2026.12.04.2

**A more readable combat panel.**

- The **round** is shown in a banner at the top center of the map, on a light background that lets the dungeon show through.
- The **initiative order** fits on one line, starting from the combatant whose turn it is; those that do not fit are summed up as "+N".
- In combat, the party's cards are more compact: the details (experience, spells, ready abilities) move to the hit points tooltip.
- Spells show their **cost** ("cost 2", "cantrip, free") instead of "slot", and the turn line recalls the active hero's **spell pool**.
- Fix: the **actions** always stay visible in combat, even when the panel is full; if they have to scroll, they are shown in whole rows.
- Fix: the guild's scrolls finally appear in the **guild Vault**, after the equipment, with the classes that can read them. They can also be **sold** one by one to the merchant, at half price (handy for those none of your heroes can read).

## 2026.12.04.1

**New: special rooms.** One or two per floor, marked by a golden border. Stop on one to choose what to do: each choice has its risks and its rewards.

- **Mysterious fountain**: drink (from stagnant water to miraculous water that restores HP and spells) or fill a vial for one more potion.
- **Forgotten altar**: pray or make an offering so that the party is **blessed** until the end of the floor (+1d4 to weapon attacks and saving throws)… or loot it, at the risk of waking its guardians.
- **Chained prisoner**: break their chains or pick their shackles; once freed, they reveal every trap and secret passage on the floor.
- **Runic grimoire**: decipher it (experience for the whole party and a scroll, or damage for the reader) or take it to sell.
- "Leave" keeps the room in place; the **Examine** button lets you come back to it later.
- **Attack** [F] on an out-of-reach target now makes the hero move up to it, stepping over fallen companions, then strike.
- Fixes: the **End turn** button always stays visible in combat (it could disappear under the other actions); scrolls found appear in the **party bag**, even when no one can read them.

## 2026.12.04.0

**New: themed dungeons.** Each expedition draws its setting at random: the classic dungeon, a **forgotten crypt**, **caverns** or a **dwarven fortress**. Each theme has its own floor layout, textures and favorite monsters, including 7 new ones: specter, mummy, giant spider, otyugh, animated armor, gargoyle and flesh golem.

- **Traps and secret doors**: pits, poisoned darts, jets of flame and trapped ceilings hide on the floors. Watchful heroes spot them on their own; otherwise, **Search** [X], then **Disarm** [N] (the rogue excels at it). Behind a secret door, a hidden room holds a richer chest.
- **Magic items**: rings (protection, free action, regeneration), cloaks (protection, displacement), wands (magic missiles, web, fireballs) and scrolls (Sleep, Cure Wounds, Fireball, Revivify), each with its own picture.
- **Control spells**: Sleep, Fear, Slow and Power Word Stun for the wizard, Command for the cleric, with three new conditions: asleep, stunned and slowed.
- **Dragon breath**: red dragons breathe a cone of fire, which recharges on a 5 or 6 on a d6.
- **What's new**: after each update, the game shows what has changed; the window stays available from the title screen.
- Victory and defeat messages and the pause menu are shown in a more readable frame.
- Fixes: after a fight, the party follows its leader again; the bottom of the log is no longer cut off when the right panel is full.

## 2026.12.03.2

**New: automatic updates.** From this version on, the game checks at every launch whether a newer version exists. If so, it lets you know, downloads it, checks its integrity, installs it and restarts on its own. So this is the last time the game has to be downloaded by hand.

- **Conditions**: poisoned, paralyzed, frightened, prone, restrained… applied by spells and monsters (spider, ghoul, wolf, dragon, Hold Person spell).
- **Opportunity attacks**: leaving an enemy's reach provokes an attack; new **Disengage** action [E] (a bonus action for the rogue).
- **Three new classes**: **barbarian** (Rage, Reckless Attack), **paladin** (Lay on Hands, Divine Smite, auras) and **ranger** (Hunter's Mark, Colossus Slayer), up to level 20, with their miniatures.
- **Animations**: miniatures slide from one square to the next, damage and healing numbers, flash and shake on a critical hit.
- **Hover tooltip**: hovering over a miniature shows its name, HP, AC and conditions right next to it.
- The version number is shown on the title screen.

## 2026.12.03.1

- The main menu subtitle no longer quotes a brand: "A turn-based dungeon role-playing game".
- The LISEZMOI.txt file once again gives the right save folder (`%APPDATA%\Godot\app_userdata\Lames & Lanternes`).

## 2026.12.03.0

First published version: a guild of permanent heroes, four classes and four races, a 5-floor dungeon, progression up to level 20, three difficulty levels, sound effects and music.
