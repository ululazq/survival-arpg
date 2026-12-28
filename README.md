# Tollgrave

An action RPG for Android: fight through hordes of the dead to the boss of each map, and build any hero into anything. Made with Godot.

Eleven maps lead from a start to a boss at the far end, along a road with side ways, walls and obstacles. Two minibosses on the road hold the seals of the boss: his arena opens when both have fallen. Chests, shrines and wells wait at the end of the side ways. Every run builds its map anew from a seed, and each map keeps its own shape: streets, halls, caves, islands, a spiral, a fork. The Bone Pit and the Long Night are nothing but bosses in a row, and the Hollow King on his throne is the final boss.

Every boss holds trials: at certain points of his life he cannot be hurt until the player has solved something. Break the gravestones, reach the light before the arena burns, remember the order of the safe quarters, stand still while the Red Duelist watches. Later difficulties hold more of them. Whoever passes one finds the boss exposed for a moment.

- Each map has 20 levels in four difficulties: Dusk, Midnight, Witching Hour and Last Night. The king opens the next difficulty.
- The throne opens after the graveyard, abbey, crypt and wood are won, and its level follows the lowest of them.
- Left thumb: move. Attacks are automatic.
- Right thumb: movement skill and second skill. They aim themselves.
- Freedom: a hero is only a trait and a starting point. Any of the 7 heroes can use any weapon, main skill, supports, movement skill, second skill and passives, and reach any node of one shared passive tree.
- A build is a weapon for the basic attack (5), one main skill that works by itself (35), four linked supports (50, such as Faster Projectiles, Fork, Spell Echo or Cast on Critical), a movement skill, a second skill and two passives.
- Five elements: physical hits cause bleeding, fire burns, cold slows and freezes, lightning shocks, and poison adds up. A rite turns the main skill into another element, so Flicker Strike can be ice or poison. Every boss and his crowd are weak to one element and resist another, but nothing is immune.
- Summons: skeletons, a golem and a fire totem. They grow with minion nodes and upgrades.
- 62 unique items for nine places: weapon, helmet, armor, gloves, belt, shoes, necklace, earring and ring. Bosses always drop one, elite bosses and minibosses sometimes. Found again, an item gains a rank, up to 5.
- Settings: sound, music, less motion, and quit.
- The main skill works by itself. Its button stops and starts it, or the settings make it work only while held.
- On PC: WASD, Space, J, K, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/data.gd` lists heroes, upgrades and items, `scripts/sim.gd` holds the rules, `scripts/elements.gd` what each element does, `scripts/land.gd` lays out the maps, `scripts/view.gd` draws them in 3D, `scripts/hud.gd` is input and menus, `scripts/audio.gd` plays sound. The visual direction is in [DESIGN.md](DESIGN.md).

3D models are prepared during the build (`tools/`). See [CREDITS.md](CREDITS.md).
