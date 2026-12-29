"""Runs and reads the builds on GitHub, because Godot and Blender are never used on the owner's computer.

python ci.py looks            pictures of the graphics only, for changes that touch nothing but looks
python ci.py full             everything: tests, pictures, all maps, bots, APK. Publishes nothing on a branch
python ci.py release          after a push to main: waits for its run and shows the release
python ci.py report <run>     reads a finished run again
python ci.py rates <run>      win rates of the bots by hero, map and level

Pictures land in shots/ci/<run>/, which git ignores. Needs the GitHub command line program, logged in.
"""
import collections
import concurrent.futures
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

sys.stdout.reconfigure(encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, encoding="utf-8", cwd=HERE).stdout.strip())
ERRORS = r"CLICK FAIL|SCRIPT ERROR|SHADER ERROR|Parse Error|Compile Error|BAKE FAILED|PROP FAILED|Traceback|unfinished=[1-9]"


def call(*args):
    done = subprocess.run(args, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if done.returncode:
        raise RuntimeError(" ".join(args) + "\n" + done.stderr.strip())
    return done.stdout.strip()


def patient(*args):
    """The network fails now and then, so reading is tried again. Never use this for something that starts a run."""
    for n in range(5):
        try:
            return call(*args)
        except RuntimeError as e:
            if n == 4:
                raise
            print("again:", str(e).splitlines()[-1])
            time.sleep(10)


def runs(branch):
    return json.loads(patient("gh", "run", "list", "-w", "build.yml", "-b", branch, "-L", "10", "--json", "databaseId,status,headSha"))


def start(only):
    branch = call("git", "branch", "--show-current")
    if branch == "main":
        sys.exit("main builds and publishes by itself when it is pushed. Work on a branch.")
    if call("git", "status", "--porcelain"):
        sys.exit("Commit first: GitHub only sees what was pushed.")
    call("git", "fetch", "-q", "origin")
    if call("git", "rev-parse", "HEAD") != call("git", "rev-parse", "origin/" + branch):
        sys.exit("Push first: GitHub only sees what was pushed.")
    old = runs(branch)
    going = [r["databaseId"] for r in old if r["status"] != "completed"]
    if going:
        sys.exit("Run %s of this branch is still going, and a new one would cancel it. Wait for it: ci.py report %s" % (going[0], going[0]))
    call("gh", "workflow", "run", "build.yml", "--ref", branch, *(["-f", "only=looks"] if only else []))
    known = {r["databaseId"] for r in old}
    for _ in range(30):
        time.sleep(4)
        new = [r["databaseId"] for r in runs(branch) if r["databaseId"] not in known]
        if new:
            return new[0]
    sys.exit("The run did not appear. Look with: gh run list")


def wait(run):
    print("run", run, flush=True)
    while json.loads(patient("gh", "run", "view", str(run), "--json", "status"))["status"] != "completed":
        time.sleep(15)


def jobs(run):
    return json.loads(patient("gh", "api", "repos/{owner}/{repo}/actions/runs/%s/jobs?per_page=100" % run))["jobs"]


def log(job):
    text = patient("gh", "api", "--allow-escape-sequences", "repos/{owner}/{repo}/actions/jobs/%s/logs" % job["id"])
    # The first 29 characters are the time. The commands of the workflow are printed too and contain the words looked for.
    return [x[29:] for x in text.splitlines() if "grep" not in x]


def logs(rows):
    # A job that was skipped has no log.
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        return list(pool.map(lambda j: [] if j["conclusion"] == "skipped" else log(j), rows))


def report(run):
    rows = jobs(run)
    failed = [j for j in rows if j["conclusion"] not in ("success", "skipped")]
    print("RESULT", "all jobs passed" if not failed else "FAILED: " + ", ".join("%s (%s)" % (j["name"], j["conclusion"]) for j in failed))
    main_bots = [j for j in rows if j["name"].startswith("bots (graveyard, reaver")]
    read = [j for j in rows if j["name"] == "build" or j["name"].startswith("maps")] + main_bots
    read += [j for j in failed if j not in read]
    passed, errors, facts = 0, collections.Counter(), []
    for job, lines in zip(read, logs(read)):
        passed += sum("CLICK PASS" in x for x in lines)
        for n, x in enumerate(lines):
            if re.search(ERRORS, x):
                where = next((y.strip() for y in lines[n + 1:n + 3] if y.strip().startswith("at:")), "")
                errors["%s: %s %s" % (job["name"][:28], x.strip()[:320], where)] += 1
        if job in main_bots:
            facts += [x for x in lines if re.match(r"(USED|TREE|FORMS|TRIGGER)", x)]
        facts += [x for x in lines if x.startswith("LOAD ")]
    print("checks passed in the interface and on the maps:", passed)
    print("\n".join(facts[:60]))
    print("\nERRORS (%d kinds)" % len(errors))
    for text, n in errors.most_common(50):
        print("%4d x %s" % (n, text))
    out = "shots/ci/%s" % run
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    names = [a["name"] for a in json.loads(patient("gh", "api", "repos/{owner}/{repo}/actions/runs/%s/artifacts?per_page=100" % run))["artifacts"]]

    def fetch(name):
        part = "%s/part %s" % (out, name)
        patient("gh", "run", "download", str(run), "-n", name, "-D", part)
        for f in glob.glob(glob.escape(part) + "/**/*.png", recursive=True):
            shutil.move(f, os.path.join(out, os.path.basename(f)))
        shutil.rmtree(part, ignore_errors=True)

    with concurrent.futures.ThreadPoolExecutor(7) as pool:
        list(pool.map(fetch, [n for n in names if n != "apk"]))
    print("\n%d pictures in %s. Look at every one that shows what you changed." % (len(os.listdir(out)), out))
    return not failed


def rates(run):
    rows = [j for j in jobs(run) if j["name"].startswith("bots") and j["status"] == "completed"]
    won, slow = collections.defaultdict(lambda: [0, 0]), 0.0
    for lines in logs(rows):
        for x in lines:
            m = re.match(r"(\w+)@(\w+)\s+map (\d+) (free|base|loot) .* (won|dead|run|levelup)\s+start=.*slowest=([\d.]+)", x)
            if m:
                hero, place, level, kind, end, ms = m.groups()
                slow = max(slow, float(ms))
                for key in (("all", kind, "", int(level)), ("hero", hero, kind, int(level)), ("map", place, "", int(level))):
                    won[key][0] += end == "won"
                    won[key][1] += 1
    table = collections.defaultdict(dict)
    for (a, b, c, level), (w, n) in won.items():
        table[a, b, c][level] = "%3d%% of %d" % (100 * w // n, n)
    levels = sorted({k[3] for k in won})
    print("%-28s" % "" + "".join("level %-10d" % n for n in levels))
    for key in sorted(table):
        print("%-28s" % " ".join(key) + "".join("%-16s" % table[key].get(n, "") for n in levels))
    print("slowest step %.1f ms" % slow)


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what in ("looks", "full"):
        run = start(what == "looks")
        wait(run)
        sys.exit(0 if report(run) else 1)
    if what == "release":
        sha = call("git", "rev-parse", "origin/main")
        run = None
        for _ in range(30):
            run = next((r["databaseId"] for r in runs("main") if r["headSha"] == sha), None)
            if run:
                break
            time.sleep(4)
        if not run:
            sys.exit("No run for the newest commit of main.")
        wait(run)
        good = report(run)
        print(patient("gh", "release", "list", "-L", "2"))
        sys.exit(0 if good else 1)
    if what in ("report", "rates") and len(sys.argv) > 2:
        wait(sys.argv[2])
        sys.exit(0 if what == "rates" and rates(sys.argv[2]) is None or what == "report" and report(sys.argv[2]) else 1)
    print(__doc__)


main()
