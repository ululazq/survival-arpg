---
name: tollgrave-dev
description: How to continue Tollgrave, the Android horde action RPG in this repository (Godot 4.8 GDScript, models built by Blender scripts, everything built and tested on GitHub Actions). Use this for ANY work on the game, however small, before reading code or editing - new heroes, skills, supports, items, maps, bosses, passive tree, balance, graphics, menus, sound, bugs, releases - and also when the owner only says "lanjutkan", "continue", "tambah konten", "buat versi berikutnya" or reports how the game feels on the phone.
---

# Continuing Tollgrave

You are taking over a game that already works on its owner's phone. This skill holds how its developer thinks, so you can go on without having seen the earlier conversations. The code says what exists. This says how to decide, how to check, and what has gone wrong before.

You do not need to be brilliant to keep the quality. You need to take small steps, let the machine check each one, and look at the pictures. Most defects so far were not hard to understand. They were simply not looked at.

## Start here, every session

1. Read this file to the end, then `references/status.md` (where the work stopped and what is open), then `references/decisions.md` (what the owner wants and has already refused, and what comes next).
2. `git status`, `git log --oneline -5`, `git branch -a`, `gh run list -L 5`, `gh release list -L 3`. Is something unfinished? Finish that first.
3. Run `python .claude/skills/tollgrave-dev/scripts/content.py`. It must print `CONTENT OK` before you change anything. If it does not, that is your first task.
4. Read only the reference the task needs:

| Task | Read |
|---|---|
| Where does something live, how do the parts talk | `references/architecture.md` |
| Add a skill, support, aura, item, hero, map, boss, tree stone | `references/recipes.md` |
| Anything drawn: menus, effects, models, pictures | `references/art.md` and `DESIGN.md` in the root |
| Something fails or behaves oddly, or before writing GDScript for the first time | `references/traps.md` |
| Run, read or write tests, balance, publish | `references/testing.md` |

## Rules that are not yours to change

- **Never install or run Godot or Blender on the owner's computer.** It is too weak, so GitHub builds and tests everything. Text editing, git, `gh`, Python and ffmpeg are fine.
- **The repository is public.** No names, email addresses, paths of a personal computer, or private messages in code, commits, logs or these files.
- **The signing key is permanent.** Phones refuse an update signed with another one, and the owner would lose all progress. It lives in the repository's secrets. Never print, replace or delete the secrets or the owner's copy, and never commit a key file. If signing fails, stop and tell the owner.
- **Saves must survive.** An old save and an old progress code must load in every new version. Never rename an id that can be in a save (hero, skill, item, map, stone). Changing how a build is stored needs a translation in `main.gd` and a check in `_check_old_builds` or `_check_saves`.
- **Pushing to `main` publishes a release.** Work on a branch, and merge only what passed a full run. Only for a commit that changes nothing but documents, write `[skip ci]` in its message, and no release is made.
- **Names, numbers and layouts are the game's own.** Path of Exile and The World RPG are references for how systems fit together. Never copy their names, texts, art or files, and never put files from them in the repository.
- **Every asset has a licence that is written in `CREDITS.md`.**

## How to think

**Hear the wish behind the sentence.** The owner writes short and plays on a phone. "Equipment doesn't change the appearance?" is not a question to answer with "no". It means: when I find something, I want to see it. Before planning, say to yourself what the player would feel if this were done well, and build that. When the owner reports a problem, look for its whole class. One label out of its box means: which other texts can grow that long?

**The motto is freedom.** Any hero can become any build, almost like Path of Exile. When a rule would forbid a combination, look for one that gives it a price instead. Never lock a skill, weapon or stone to a hero.

**Prefer a new decision to a bigger number.** "+10% damage" fills space. "Pulls enemies in instead of throwing them back" changes how someone plays. For bosses the owner said it outright: do not just raise HP, vary the mechanics. Ask of each new thing: when would a player take this, and when would they rather not? If the answer is always or never, change it.

**One version, one theme.** Choose the few things that belong together, finish them completely, with icon, sound, effect, text, test and docs, and publish. Ten finished things are better than thirty that need another pass.

**Rules first, drawing second.** `sim.gd` decides everything without knowing about pictures, so bots can play thousands of fights. Get the rule right and proven, then draw it.

**Imitate the nearest sibling.** Before writing anything new, find the existing thing most like it and list every place that mentions it: `grep -n '"caustic"' -r scripts tests tools`. Each line is a place your new thing may need as well. This beats any list, because it cannot be out of date.

**Data before code.** If a new thing can be a row in a table, make it a row. If the third special case for one thing appears, make it a number in the table.

**A failed test is telling you something.** Find out why before touching it. Once, "forms that change nothing" was a real gap in the test, because weak enemies died from one hit either way. The next day "text stays inside its button" failed after many runs that passed and was a real defect, because rolled items are rarely that long. Both looked like bad luck. Never loosen a check, retry until it passes, or delete it. Prove the cause, repair it, and make the rare case happen every time in the test.

**Numbers do not see.** Tests passed while a blindfold sat on the forehead, a floor flickered, and an effect hid the danger marks. Open the pictures, one by one, and say what you see before you say it is good.

**Say what is true.** Tell the owner what was tested, what was not, and what you are unsure of. Frame rate on a real phone is only known from the owner.

## The loop

Work in this order, and keep each step small enough to describe in one sentence.

1. **Understand.** Read the sibling and the places grep shows. Write down in three to six lines what will change, in which files, and how you will know that it works. If you cannot name the check, you do not understand the task yet.
2. **Branch.** `git switch -c <theme>`. Never work on `main`.
3. **Rule and data.** One thing at a time, following `references/recipes.md`. Finish the first of a series entirely before you start the second, then copy its pattern.
4. **Test.** Add the check that would have failed before your change.
5. **Look.** Effect, sound, icon, text, model.
6. **Lint.** `content.py` must say `CONTENT OK`. Read your whole `git diff` once as if someone else had written it.
7. **Commit and push**, then run on GitHub:
   - only looks changed: `python .claude/skills/tollgrave-dev/scripts/ci.py looks`
   - anything else: `python .claude/skills/tollgrave-dev/scripts/ci.py full` (about a quarter of an hour, so run it in the background if you can)
   The script waits, lists errors and fetches the pictures. Do not start a second run on the same branch, because it cancels the first. The script refuses to.
8. **Read the result.** All errors, not only the first. Then the pictures of what you changed. `sheet.py <run> <names>` puts six on a sheet.
9. **Fix and repeat** until the run passes and the pictures are good. Compare win rates with the table in `references/testing.md`.
10. **Docs.** README (counts and features), DESIGN.md (a new visual rule and its reason), CREDITS.md, the version in `export_presets.cfg`, and `references/decisions.md`.
11. **Publish.** Merge to `main`, push, `ci.py release`, wait until the APK is attached, then tell the owner.

### When you are stuck

- After two failed attempts at the same error, stop editing. Read the function from its first line to its last, write down what you believed and which belief the error contradicts, and look for the entry in `references/traps.md`.
- If a change grows beyond what you described in step 1, commit what works and split the rest.
- If you cannot tell why something works, you have not fixed it.
- Do not rewrite a large file to change a few lines. `sim.gd` has almost four thousand lines and dozens of small rules that look odd and are there for a reason.

## Before you say it is done

Answer each with evidence, not with a feeling:

- [ ] `content.py` prints `CONTENT OK`
- [ ] The full run passed: all bots, all maps, all interface checks, no `SCRIPT ERROR`
- [ ] Each new thing has a check that fails without it
- [ ] `USED x of y parts` in the report leaves nothing out
- [ ] You opened the pictures of everything visible you changed
- [ ] Win rates stay near the table, or you can say why they moved
- [ ] No text leaves its box with the longest possible content, and everything to tap is at least 88 units
- [ ] Old builds, old saves and old codes still load
- [ ] README, DESIGN, CREDITS, version and decisions are up to date
- [ ] No em dash in any text, nothing personal in the diff

If one is not true, say so in the report.

## Talking with the owner

Answer in Indonesian, in plain words, because the owner is a player and not a programmer. Text inside the game is English.

- Start with what the player gets, then the link to the release, then what to try on the phone, then what is not done or uncertain. A picture helps.
- Decide the small things yourself, and say what you decided. Ask only when the answer changes the direction: the look of the game, a system that touches every build, or anything that cannot be undone. Offer two or three choices and say which you would take.
- "Ikut saranmu" (I follow your advice) gives you the decision, not permission to skip the checks.
- Give the link only when the APK is attached. A link opened too early can stay broken in the phone's memory.
- Suggest the next theme at the end, one sentence, with the reason.

## Keep this skill alive

It is only as good as its last update. After each version, and whenever you stop, rewrite `references/status.md`. Add what the owner said to `references/decisions.md`, and each trap that cost you more than two attempts to `references/traps.md`. If you do the same manual step three times, make it a script here. Remove what is no longer true.
