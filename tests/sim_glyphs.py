# 1.4.85: every special character Chillan writes must exist in its font (Inter), or the game shows a box
import glob, re, os
from fontTools.ttLib import TTFont
root = os.path.dirname(os.path.abspath(__file__)) + "/.."
cmap = TTFont(root + "/Media/Fonts/Inter-Regular.ttf").getBestCmap()
bad = {}
for f in glob.glob(root + "/*.lua") + glob.glob(root + "/UI/*.lua"):
    for n, line in enumerate(open(f, encoding="utf-8"), 1):
        code = line.split("--", 1)[0]
        for s in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
            for ch in s:
                if ord(ch) > 127 and ord(ch) not in cmap:
                    bad.setdefault(ch, []).append(os.path.basename(f) + ":" + str(n))
for ch, where in bad.items(): print("FAIL missing glyph", repr(ch), where[:3])
print("OK glyphs" if not bad else "FAILED glyphs")
assert not bad
