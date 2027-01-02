# Tollgrave

An action RPG for Android: fight through hordes of the dead to the boss of each map, and build any hero into anything. Made with Godot.

Twenty-seven maps lead from a start to a boss at the far end, along a road with side ways, walls and obstacles. Two minibosses on the road hold the seals of the boss: his arena opens when both have fallen. Chests, shrines and wells wait at the end of the side ways. Every run builds its map anew from a seed, and each map keeps its own shape: streets, halls, caves, islands, a spiral, a fork, a cross, and concentric rings. The Bone Pit, the Long Night and the Ashen Sanctum are nothing but bosses in a row, and the Hollow King on his throne is the final boss.

Every boss holds trials: at certain points of his life he cannot be hurt until the player has solved something. Break the gravestones, reach the light before the arena burns, remember the order of the safe quarters, stand still while the Red Duelist watches. Later difficulties hold more of them. Whoever passes one finds the boss exposed for a moment.

- Each map has 20 levels in four difficulties: Dusk, Midnight, Witching Hour and Last Night. Levels 1 to 12 open one after another, 13 to 20 when the king falls on level 10.
- A progress code in the settings holds everything a player has reached, to keep it or to load it on another phone.
- The throne opens after the graveyard, abbey, crypt and wood are won, and its level follows the lowest of them.
- Left thumb: move. Attacks are automatic.
- Right thumb: up to three skills with a button. They aim themselves.
- Freedom: a hero is only a trait and a starting point. Any of the 12 heroes can use any weapon, skills, supports and passives, and reach any of the 260 stones of one shared passive tree, 31 of them keystones that change a rule.
- Sockets: weapon and armor have 6, helmet, gloves and shoes 4. Any socket holds an active skill (59, movement included), an aura or a support (96). A support changes every skill it fits in the same piece. They belong to the place, not to the item worn there, so a new item never breaks a build. They open one by one with the first 14 points of the passive tree.
- One skill is the main skill and works by itself (38 can do that). Up to three others have a button. A trigger, such as Cast on Critical, casts all skills in its piece one after the other in the order of the sockets, so they need no button. Anything the hero does can set it off. A longer chain rests longer. A critical Cyclone in the weapon can cast Meteor from the armor and Frost Nova from the helmet. What was cast by a trigger never sets off another one.
- The rest of a build is a weapon for the basic attack (5) and two passives.
- Auras (24) burn all the time without a button and lock spirit for it, enough for two at first. Blood Wick makes one aura lock HP instead, the keystone Blood Wax all of them. Vigils help the hero, heralds answer the death of an enemy, hexes weaken enemies near him. Four shouts grow with the crowd that hears them.
- Ways to live: plain HP, half of it locked by auras and strong because of it (Blood Rage, Grave Bargain, Last Light), a soul shield that takes hits first and refills after a few seconds without one, or Hollow Vessel with 1 HP and nothing but the shield.
- Levels: every skill and support in an open socket learns from each run, up to level 20. The level belongs to the skill, so all heroes share it, and what lags behind learns up to six times as fast.
- Changes: at level 10 and again at level 20 each of the 38 main skills takes one of two forms, such as more projectiles, another element or a killing blow. Swapping them is free.
- Saved builds: up to 12, each with a name, the hero, all sockets, tree, passives, changes and what is worn. One tap brings one back. Items they need are left out when many are broken at once, and the progress code holds them too.
- Five elements: physical hits cause bleeding, fire burns, cold slows and freezes, lightning shocks, and poison adds up. A rite turns a skill into another element, so Flicker Strike can be ice or poison. Every boss and his crowd are weak to one element and resist another, but nothing is immune.
- Summons: skeletons, a golem and a fire totem. They grow with minion nodes and upgrades.
- 91 unique items for nine places: weapon, helmet, armor, gloves, belt, shoes, necklace, earring and ring. The first win on a map always brings one. After that about every second won run does, and harder levels a little more. They change a rule of the fight, but in plain numbers a good legendary or mythic item is stronger. Found again, an item gains a rank, up to 5. Each also carries one random modifier, from rank 3 on two.
- Random items: common, rare, super rare, legendary and mythic, with one to four random modifiers, and a power that changes the way of playing on mythic ones. They lie on the ground in a beam of their colour and are picked up by walking near. The map level limits their values. Broken items give dust, and dust rolls one modifier again.
- Elites carry one of twelve powers, from Witching Hour on two, with their names above their heads. The Belt of Borrowed Names takes the powers of slain elites for 20 seconds.
- A storage for everything found: worn items on the left, all others as framed icons, the chosen one compared with what is worn.
- The maps stand on a radial tree of 32 places, from the graveyard to the deepest branches, each opening the next.
- Map items carry one to four modifiers (common to mythic) for harder runs and better finds, each with a numeric roll (0.8x to 1.2x). Dust rerolls the whole item; embers (won from map victories) refine just the numbers. Plain maps stay free.
- A Map tree of 25 connected stones across eight branches grants Atlas bonuses; each map won for the first time gives one point, and resetting is free.
- Equipment shows on the hero: 37 shapes to wear and 14 for unique weapons, dyed for each unique item, with trim in the colour of the rarity. It can be hidden in the settings.
- Settings: sound, music, less motion, and quit.
- The main skill works by itself. Its button stops and starts it, or the settings make it work only while held.
- On PC: WASD, Space, J, L, K, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/data.gd` lists heroes, skills and unique items, `scripts/loot.gd` the random items, `scripts/atlas.gd` the Atlas map tree, `scripts/sim.gd` holds the rules, `scripts/elements.gd` what each element does, `scripts/land.gd` lays out the maps, `scripts/view.gd` draws them in 3D, `scripts/figure.gd` fits bodies to their bones, `scripts/outfit.gd` dresses heroes in their items, `scripts/forms.gd` holds the changes of main skills, `scripts/hud.gd` is input and menus, `scripts/audio.gd` plays sound. The visual direction is in [DESIGN.md](DESIGN.md).

3D models are prepared during the build (`tools/`). The heroes, enemies, weapons and gothic props are built there by Blender scripts, so Blender is not needed on your computer. See [CREDITS.md](CREDITS.md).

Quick look at the graphics without bots or an APK: `gh workflow run build.yml --ref <branch> -f only=looks`, then open the `screenshots` artifact.
