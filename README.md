# Survival ARPG

Prototype of a horde survival game with ARPG heroes and boss duels, made with Godot for Android.

Survive 3 minutes, then fight the boss of the map: the Gravekeeper in the graveyard, the Ashen Abbot in the abbey. Beating him unlocks the next level of that map (1 to 10), and a first win in the graveyard opens the abbey.

- Left thumb: move. Attacks are automatic.
- Right thumb: movement skill and second skill. They aim themselves.
- Freedom: a hero is only a trait and a starting point. Any of the 7 heroes can use any weapon, main skill, supports, movement skill, second skill and passives, and reach any node of one shared passive tree.
- A build is a weapon for the basic attack (5), one main skill that works by itself (20), four linked supports (27, such as Faster Projectiles, Fork, Spell Echo or Cast on Critical), a movement skill, a second skill and two passives.
- Summons: skeletons, a golem and a fire totem. They grow with minion nodes and upgrades.
- Each boss kill drops one of that boss's own unique items. Equip up to two.
- Settings: sound, music, and less motion.
- On PC: WASD, Space, J, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/data.gd` lists heroes, upgrades and items, `scripts/sim.gd` holds the rules, `scripts/view.gd` draws them in 3D, `scripts/hud.gd` is input and menus, `scripts/audio.gd` plays sound. The visual direction is in [DESIGN.md](DESIGN.md).

3D models are prepared during the build (`tools/`). See [CREDITS.md](CREDITS.md).
