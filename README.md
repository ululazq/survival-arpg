# Survival ARPG

Prototype of a horde survival game with ARPG heroes and boss duels, made with Godot for Android.

Survive 3 minutes, then fight the Gravekeeper. Beating him unlocks the next map level (1 to 10).

- Left thumb: move. Attacks are automatic.
- Right thumb: three skills that differ per hero. They aim themselves.
- Heroes: Warden (sword), Ember Witch (fire and frost), Nightshot (crossbow), Ravager (axe).
- Each boss kill drops a unique item. Equip up to two.
- On PC: WASD, Space, J, K, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/data.gd` lists heroes, upgrades and items, `scripts/sim.gd` holds the rules, `scripts/view.gd` draws them, `scripts/hud.gd` is input and menus.

Art is rendered from 3D models during the build (`tools/`). See [CREDITS.md](CREDITS.md).
