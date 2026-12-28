# Tollgrave

An action RPG for Android: fight through hordes of the dead to the boss of each map, and build any hero into anything. Made with Godot.

On four maps you survive 3 minutes and then fight the boss: the Graveyard, the Ashen Abbey, the Drowned Crypt and the Gallows Wood. A miniboss comes after one minute and an elite boss after two. The Bone Pit is all four bosses in a row without a horde, and the Hollow King on his throne is the final boss.

- Each map has 20 levels in four difficulties: Dusk, Midnight, Witching Hour and Last Night. The king opens the next difficulty.
- The throne opens after all four bosses have fallen, and its level follows the lowest of them.
- Left thumb: move. Attacks are automatic.
- Right thumb: movement skill and second skill. They aim themselves.
- Freedom: a hero is only a trait and a starting point. Any of the 7 heroes can use any weapon, main skill, supports, movement skill, second skill and passives, and reach any node of one shared passive tree.
- A build is a weapon for the basic attack (5), one main skill that works by itself (27), four linked supports (38, such as Faster Projectiles, Fork, Spell Echo or Cast on Critical), a movement skill, a second skill and two passives.
- Summons: skeletons, a golem and a fire totem. They grow with minion nodes and upgrades.
- 38 unique items for nine places: weapon, helmet, armor, gloves, belt, shoes, necklace, earring and ring. Bosses always drop one, elite bosses and minibosses sometimes. Found again, an item gains a rank, up to 5.
- Settings: sound, music, and less motion.
- On PC: WASD, Space, J, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/data.gd` lists heroes, upgrades and items, `scripts/sim.gd` holds the rules, `scripts/view.gd` draws them in 3D, `scripts/hud.gd` is input and menus, `scripts/audio.gd` plays sound. The visual direction is in [DESIGN.md](DESIGN.md).

3D models are prepared during the build (`tools/`). See [CREDITS.md](CREDITS.md).
