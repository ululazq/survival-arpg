"""Puts several pictures of a run on one sheet, so many can be looked at together. Needs ffmpeg.

Usage: python sheet.py <run> <name> [name ...]        names as in shots/ci/<run>/, without .png. "map-*-2" works too
"""
import glob
import os
import subprocess
import sys

root = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, encoding="utf-8", cwd=os.path.dirname(os.path.abspath(__file__))).stdout.strip()
if len(sys.argv) < 3:
    sys.exit(__doc__)
os.chdir(os.path.join(root, "shots/ci", sys.argv[1]))
files = [f for name in sys.argv[2:] for f in sorted(glob.glob(name + ".png"))]
if not files:
    sys.exit("no such picture")
for part in range(0, len(files), 6):
    some = files[part:part + 6]
    out = "sheet-%d.png" % (part // 6 + 1)
    if len(some) == 1:
        print(os.path.abspath(some[0]))
        continue
    scale = "".join("[%d]scale=800:450:force_original_aspect_ratio=decrease,pad=800:450[v%d];" % (i, i) for i in range(len(some)))
    place = "|".join("%d_%d" % (i % 2 * 800, i // 2 * 450) for i in range(len(some)))
    joined = "".join("[v%d]" % i for i in range(len(some)))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y"] + [x for f in some for x in ("-i", f)]
                   + ["-filter_complex", "%s%sxstack=inputs=%d:layout=%s:fill=black" % (scale, joined, len(some), place), out], check=True)
    print(os.path.abspath(out), "=", ", ".join(some))
