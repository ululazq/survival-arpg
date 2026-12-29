"""Finds content that was added in one place and forgotten in another, in a second and without Godot.

Usage: python .claude/skills/tollgrave-dev/scripts/content.py
Run it before every commit. It reads the source as text, so it knows nothing about behaviour: the tests on GitHub do that.
"""
import os
import re
import subprocess
import sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, encoding="utf-8", cwd=os.path.dirname(os.path.abspath(__file__))).stdout.strip()
os.chdir(ROOT)
bad = []


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def say(what, ids):
    ids = sorted(ids)
    if ids:
        bad.append("%s: %s" % (what, ", ".join(ids)))


def table(src, name):
    """Entries of a constant dictionary: key -> its source text."""
    i = src.index("const %s := {" % name) + len("const %s := " % name)
    out, depth, key, start, n, text = {}, 0, None, 0, i, ""
    while True:
        c = src[n]
        if c == "#":
            n = src.index("\n", n)
            continue
        if c == '"':
            end = n + 1
            while src[end] != '"':
                end += 2 if src[end] == "\\" else 1
            if depth == 1 and key is None:
                key, start = src[n + 1:end], end + 1
            n = end + 1
            continue
        if c in "{[(":
            depth += 1
        elif c in "}])":
            depth -= 1
        if (c == "," and depth == 1) or depth == 0:
            if key is not None:
                out[key] = src[start:n]
            key = None
            if depth == 0:
                return out
        n += 1


data, sim, view, tree, forms, outfit, loot, trials, models = (read("scripts/%s.gd" % n) for n in "data sim view tree forms outfit loot trials models".split())
flow, readme = read(".github/workflows/build.yml"), read("README.md")
figures, gear = read("tools/make_figures.py"), read("tools/make_gear.py")
T = {n: table(data, n) for n in "HEROES WEAPONS MAINS SUPPORTS AURAS SKILLS PASSIVES UPGRADES BUILD_UPS BOSSES MAPS CHIEFS UNIQUES".split()}
icons = {f[:-4] for f in os.listdir("assets/icons") if f.endswith(".svg")}
rules = sim + data.split("static func", 1)[-1] + read("scripts/elements.gd") + read("scripts/main.gd")
used = lambda i, src: '"%s"' % i in src

for n in "WEAPONS MAINS SUPPORTS SKILLS PASSIVES UNIQUES".split():
    say("no icon in assets/icons for %s" % n, set(T[n]) - icons)
say("keystone without icon k_<id>.svg", {k for k in re.findall(r'"(?:k|q|z|y|pk|xk)": \["(\w+)"', tree) if "k_" + k not in icons})

say("main skill that is not in SKILLS", set(T["MAINS"]) - set(T["SKILLS"]))
ALL = table(forms, "ALL")
say("main skill without changes in forms.gd", set(T["MAINS"]) - set(ALL))
say("changes for something that is no main skill", set(ALL) - set(T["MAINS"]))
say("upgrade offered but not described in UPGRADES", {u for v in T["BUILD_UPS"].values() for u in re.findall(r'"(\w+)"', v)} - set(T["UPGRADES"]))

# An id that no rule mentions does nothing, unless it only carries numbers.
say("skill without a rule", {i for i in set(T["SKILLS"]) - set(T["AURAS"]) if not used(i, rules)})
say("support without a rule", {i for i, v in T["SUPPORTS"].items() if not used(i, rules) and not re.search(r'"(mods|rite|trigger|turn|numbers)"', v)})
say("passive without a rule", {i for i, v in T["PASSIVES"].items() if not used(i, rules) and '"mods"' not in v})
say("unique item without a rule or numbers", {i for i, v in T["UNIQUES"].items() if not used(i, rules) and '"mods"' not in v})

looks = table(outfit, "UNIQUES")
small = {i for i, v in T["UNIQUES"].items() if re.search(r'"slot": "(ring|earring)"', v)}
say("unique item without a look in outfit.gd", set(T["UNIQUES"]) - small - set(looks))
say("unique item no map drops", set(T["UNIQUES"]) - set(re.findall(r'"(\w+)"', " ".join(re.findall(r'"drops": \[([^\]]*)\]', data)))))
shapes = set(re.findall(r"^def (\w+)\(", gear, re.M))
listed = set(re.findall(r"\w+", " ".join(re.findall(r"^(?:WORN|HELD) = \(([^)]*)\)", gear, re.M))))
want = {re.search(r'"(\w+)"', v).group(1) for t in ("UNIQUES", "BASES") for v in table(outfit, t).values()}
say("worn shape that make_gear.py does not build", want - (shapes & listed))

fought = {i for i, v in T["MAPS"].items() if '"duel"' not in v}
say("map without a place in ATLAS", set(T["MAPS"]) - set(table(data, "ATLAS")))
say("map without icon p_<id>.svg", {i for i in T["MAPS"] if "p_" + i not in icons})
say("map without minibosses in CHIEFS", fought - set(T["CHIEFS"]))
say("map without monsters in sim.gd", {i for i in fought if not re.search(r'^\t"%s": \[\[' % i, sim, re.M)})
say("map without a style in view.gd", set(T["MAPS"]) - set(table(view, "STYLE")))
row = lambda pattern: " ".join(re.findall(pattern, flow))
say("map missing in the bots job of build.yml", set(T["MAPS"]) - set(re.findall(r"\w+", row(r"\bmap: \[([^\]]*)\]"))))
say("map missing in the maps job of build.yml", {i for i in T["MAPS"] if i not in re.findall(r"\w+", row(r"group: \[([^\]]*)\]")) and i not in ("pit", "throne")})
say("map missing in the pictures of props in build.yml", set(T["MAPS"]) - set(re.findall(r"\w+", row(r"tests/props\.gd -- ([^>]*)>"))))

say("boss without a body in BOSS_LOOK of view.gd", set(T["BOSSES"]) - set(table(view, "BOSS_LOOK")))
say("trial without rules in trials.gd", {k for v in T["BOSSES"].values() for k in re.findall(r'"(\w+)"', (re.findall(r'"trials": \[([^\]]*)\]', v) or [""])[0]) if not used(k, trials)})
say("hero missing in models.gd", {i for i in T["HEROES"] if not used(i, models)})
say("hero without a body in make_figures.py", {i for i in T["HEROES"] if not re.search(r"^def %s\(" % i, figures, re.M)})
say("hero missing in the bots job of build.yml", set(T["HEROES"]) - set(re.findall(r"\w+", row(r"\bheroes: \[([^\]]*)\]"))))

stones = 6 * len(table(tree, "SLOTS")) - 5 + 1  # slot y exists once, and there is one stone in the middle
for what, n, pattern in (("heroes", len(T["HEROES"]), r"the (\d+) heroes"), ("stones", stones, r"the (\d+) stones"),
                         ("active skills", len(T["SKILLS"]) - len(T["AURAS"]), r"active skill \((\d+)"), ("supports", len(T["SUPPORTS"]), r"a support \((\d+)\)"),
                         ("auras", len(T["AURAS"]), r"Auras \((\d+)\)"), ("main skills", len(T["MAINS"]), r"\((\d+) can do that\)"), ("unique items", len(T["UNIQUES"]), r"(\d+) unique items")):
    told = re.search(pattern, readme)
    if not told or int(told.group(1)) != n:
        bad.append("README.md says %s %s, the game has %d" % (told.group(1) if told else "nothing about", what, n))

# The repository is public. Tests and rules may name the dash they forbid.
for path in subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True, encoding="utf-8").stdout.splitlines():
    if not os.path.isfile(path):
        continue
    if re.search(r"\.(p12|jks|keystore|pem)$|password", path, re.I):
        bad.append("KEY FILE, must never be committed: " + path)
    if not path.endswith((".gd", ".py", ".md", ".sh", ".yml", ".mjs", ".cfg", ".godot", ".txt")) or path.endswith("OFL.txt"):
        continue
    for n, line in enumerate(read(path).splitlines(), 1):
        if chr(0x2014) in line and "contains(" not in line:
            bad.append("em dash in %s:%d" % (path, n))
        if re.search(r"[A-Za-z]:[\\/]+Users[\\/]|/home/(?!runner)\w+/", line) and "re.search" not in line:
            bad.append("path of somebody's computer in %s:%d" % (path, n))
        if re.search(r"[\w.]+@(gmail|yahoo|outlook|hotmail|icloud)\.", line):
            bad.append("email address in %s:%d" % (path, n))

print("%d heroes, %d skills, %d supports, %d uniques, %d maps, %d bosses, %d stones" % (len(T["HEROES"]), len(T["SKILLS"]), len(T["SUPPORTS"]), len(T["UNIQUES"]), len(T["MAPS"]), len(T["BOSSES"]), stones))
print("\n".join("MISSING " + b for b in bad) if bad else "CONTENT OK")
sys.exit(1 if bad else 0)
