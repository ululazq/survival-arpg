# Survival ARPG

Prototype of a horde survival game with ARPG heroes and boss duels, made with Godot for Android.

Survive 3 minutes, then fight the Gravekeeper. Beating him unlocks the next map level (1 to 10).

- Left thumb: move. Attacks are automatic.
- Right thumb: movement skill and second skill. They aim themselves.
- Freedom: a hero is only a trait and a starting point. Any of the 7 heroes can use any main skill, supports, movement skill, second skill and passives, and reach any node of one shared passive tree.
- A build is one main skill that works by itself (16 to choose from), four linked supports (27, such as Faster Projectiles, Fork, Spell Echo or Cast on Critical), a movement skill, a second skill and two passives.
- Summons: skeletons, a golem and a fire totem. They grow with minion nodes and upgrades.
- Each boss kill drops a unique item. Equip up to two.
- Settings: sound, music, and less motion.
- On PC: WASD, Space, J, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/data.gd` lists heroes, upgrades and items, `scripts/sim.gd` holds the rules, `scripts/view.gd` draws them, `scripts/hud.gd` is input and menus, `scripts/audio.gd` plays sound. The visual direction is in [DESIGN.md](DESIGN.md).

Art is rendered from 3D models during the build (`tools/`). See [CREDITS.md](CREDITS.md).
