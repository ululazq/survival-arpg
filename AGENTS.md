# For any AI that works on this repository

This is Tollgrave, an Android action RPG made with Godot 4.8.

**Before anything else, read [.claude/skills/tollgrave-dev/SKILL.md](.claude/skills/tollgrave-dev/SKILL.md) to the end and follow it.** Then read [references/status.md](.claude/skills/tollgrave-dev/references/status.md): it says where the last assistant stopped and what comes next.

The skill holds how this game is developed: the way of thinking, the order of work, recipes for each kind of content, known traps, and scripts that check your work. It is written for every assistant, not only for Claude. If your program has no "skills", simply open the file.

The shortest version, in case you read nothing else:

1. Never install or run Godot or Blender on the owner's computer. GitHub Actions builds and tests everything.
2. Work on a branch. Pushing to `main` publishes a release.
3. `python .claude/skills/tollgrave-dev/scripts/content.py` must print `CONTENT OK` before each commit.
4. `python .claude/skills/tollgrave-dev/scripts/ci.py full` tests the pushed branch and fetches its pictures. Look at them.
5. This repository is public: nothing personal, no keys. Never touch the signing secrets.
6. Never rename an id that can be in a player's save.
7. For anything visible, [DESIGN.md](DESIGN.md) is the direction.
8. Talk with the owner in plain Indonesian. Text in the game is English.
