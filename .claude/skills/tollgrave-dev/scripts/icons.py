"""Fetches icons from game-icons.net (CC BY 3.0) in the form the game uses: one white shape without a background.

Usage: python icons.py <id>=<author>/<name> [...]     for example: python icons.py bell=lorc/ringing-bell
       python icons.py find <word>                    lists icons whose name contains the word
Refuses an icon that is already in use, because two parts of a build must never look the same.
A new author has to be added to CREDITS.md.
"""
import glob
import json
import os
import re
import subprocess
import sys
import urllib.request

os.chdir(subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, encoding="utf-8", cwd=os.path.dirname(os.path.abspath(__file__))).stdout.strip())


def fetch(url):
    return urllib.request.urlopen(url, timeout=40).read().decode("utf-8")


def shape(svg):
    return re.findall(r' d="([^"]+)"', svg)[-1]


if len(sys.argv) == 3 and sys.argv[1] == "find":
    tree = json.loads(fetch("https://api.github.com/repos/game-icons/icons/git/trees/master?recursive=1"))["tree"]
    print("\n".join(t["path"][:-4] for t in tree if t["path"].endswith(".svg") and sys.argv[2] in t["path"].split("/")[-1]))
    sys.exit()
rows = [a.split("=") for a in sys.argv[1:]]
if not rows or any(len(r) != 2 for r in rows):
    sys.exit(__doc__)
new = {r[0] for r in rows}
have = {}
for f in glob.glob("assets/icons/*.svg"):
    name = os.path.basename(f)[:-4]
    if name not in new:
        have[shape(open(f, encoding="utf-8").read())] = name
for name, source in rows:
    d = shape(fetch("https://raw.githubusercontent.com/game-icons/icons/master/%s.svg" % source))
    if d in have:
        print("NOT TAKEN, same picture as %s: %s" % (have[d], source))
        continue
    have[d] = name
    with open("assets/icons/%s.svg" % name, "w", newline="\n") as f:
        f.write('<svg width="128" height="128" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><path fill="#fff" d="%s"/></svg>\n' % d)
    print("assets/icons/%s.svg" % name)
