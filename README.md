# Survival ARPG

Prototype of a horde survival game with ARPG heroes and boss duels, made with Godot for Android.

Survive 3 minutes, then fight the Gravekeeper. Beating him unlocks the next map level (1 to 10).

- Left thumb: move. Attacks are automatic.
- Right thumb: Dash (brief invulnerability), Cyclone, Starfall (aims itself).
- On PC: WASD, Space, J, K, Esc.

Every push to `main` is tested by a bot and built into an APK by GitHub Actions. Get it from Releases.

`scripts/sim.gd` holds all game rules and numbers, `scripts/view.gd` draws them, `scripts/hud.gd` is input and menus.
