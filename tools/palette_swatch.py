#!/usr/bin/env python3
"""Render a palette as a swatch image, optionally grouped by material/use.

Usage (needs Pillow):
  palette_swatch.py OUT.png [--palette FILE] [--groups GROUPS.txt] [--cols 8] [--labels]

Without --groups: a plain grid, --cols wide (--labels writes each hex under its chip).
GROUPS.txt: one group per line, "Name: hex hex hex ..." (split at the last colon) (blank lines and # comments ignored).
Colours in the palette but in no group go to an "Ungrouped" row; colours in a group but not in
the palette are flagged, so the groups file and palette can't silently drift apart.
"""
import argparse, pathlib, re, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from PIL import Image, ImageDraw  # noqa: E402
from pxcommon import load_config, read_palette_hexes, luminance, palette_entry  # noqa: E402

S, GAP = 40, 8


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out")
    ap.add_argument("--palette")
    ap.add_argument("--groups")
    ap.add_argument("--cols", type=int, default=8)
    ap.add_argument("--labels", action="store_true")
    a = ap.parse_args()

    cfg = load_config()
    hexes = read_palette_hexes(palette_entry(cfg, a.palette)[0])
    bg = (24, 20, 30)
    if a.groups:
        groups = []
        for line in pathlib.Path(a.groups).read_text().splitlines():
            line = line.strip()
            if line.startswith("#"):
                continue
            if ":" in line:
                name, hs = line.rsplit(":", 1)  # the name may contain colons
                cols = []
                for t in hs.split():
                    if re.fullmatch(r"#?[0-9a-fA-F]{6}", t):
                        cols.append(t.lstrip("#").lower())
                    else:
                        print(f"warning: {t!r} in group {name.strip()!r} is not a hex colour, skipped")
                groups.append((name.strip(), cols))
        grouped = {h for _, hs in groups for h in hs}
        if missing := [h for h in hexes if h not in grouped]:
            groups.append(("Ungrouped", missing))
        unknown = grouped - set(hexes)
        for h in sorted(unknown):
            print(f"warning: {h} is in a group but not in the palette")
        lw, width = 200, max(len(hs) for _, hs in groups)
        im = Image.new("RGB", (lw + width * S + 20, len(groups) * (S + GAP) + 2 * GAP), bg)
        d = ImageDraw.Draw(im)
        for i, (name, hs) in enumerate(groups):
            y = GAP + i * (S + GAP)
            d.text((10, y + 14), name, fill=(220, 220, 210))
            for j, h in enumerate(hs):
                x = lw + j * S
                d.rectangle([x, y, x + S - 2, y + S - 1], fill="#" + h)
                if h in unknown:
                    d.line([x, y, x + S - 2, y + S - 1], fill=(255, 0, 0), width=2)
    else:
        lab = 14 if a.labels else 0
        rows = (len(hexes) + a.cols - 1) // a.cols
        im = Image.new("RGB", (a.cols * (S + 4) + 8, rows * (S + 4 + lab) + 8), bg)
        d = ImageDraw.Draw(im)
        for i, h in enumerate(hexes):
            x, y = 4 + (i % a.cols) * (S + 4), 4 + (i // a.cols) * (S + 4 + lab)
            d.rectangle([x, y, x + S - 1, y + S - 1], fill="#" + h)
            if a.labels:
                d.text((x, y + S + 1), h, fill=(220, 220, 210) if luminance(h) < 200 else (255, 255, 255))
    out = pathlib.Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)
    print(f"saved: {cfg.rel(out)} ({len(hexes)} colours)")


if __name__ == "__main__":
    main()
