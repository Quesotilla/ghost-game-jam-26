#!/usr/bin/env python3
"""Comparison sheet: for each NAME, the raw cut-out on top and the pixelized sprite below (the
1x sprite at up to --zoom, on a checker floor), labelled with its speck score.

Usage (needs numpy + Pillow):
  concept_sheet.py OUT.png name1 name2 ... [--cols 5] [--zoom 3] [--floor HEX,HEX]
                   [--raw-dir DIR] [--sprite-dir DIR]

Reads RAW_DIR/NAME_cut.png and SPRITE_DIR/NAME_1x.png (config raw_dir / out_dir); a missing
file leaves its slot empty. The checker uses the config's sheet_floor (two hexes), else the 2nd
and 3rd darkest palette colours; its squares are one tile (config tile) at the zoom used.
Speck score: single-pixel noise per 100 opaque pixels (lower = cleaner), for ranking a batch.
"""
import argparse, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from PIL import Image, ImageDraw  # noqa: E402
from pxcommon import load_config, read_palette_hexes, luminance, hex_rgb, outline_hex, speck_score  # noqa: E402

CELL_W, RAW_H, SPR_H, LABEL_H, PAD = 240, 200, 290, 18, 8


def floor(w, h, cols, tile):
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(0, h, tile):
        for x in range(0, w, tile):
            d.rectangle([x, y, x + tile - 1, y + tile - 1], fill=cols[(x // tile + y // tile) % 2])
    return im


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out")
    ap.add_argument("names", nargs="+")
    ap.add_argument("--cols", type=int, default=5)
    ap.add_argument("--zoom", type=int, help="max integer zoom of the 1x sprite (default: config scale)")
    ap.add_argument("--floor", help="two comma-separated hexes for the checker floor")
    ap.add_argument("--raw-dir")
    ap.add_argument("--sprite-dir")
    a = ap.parse_args()

    cfg = load_config()
    raw_dir = pathlib.Path(a.raw_dir) if a.raw_dir else cfg.path("raw_dir")
    spr_dir = pathlib.Path(a.sprite_dir) if a.sprite_dir else cfg.path("out_dir")
    zoom = a.zoom or int(cfg["scale"])
    if a.floor:
        fl_hex = a.floor.split(",")
    elif cfg.get("sheet_floor"):
        fl_hex = cfg["sheet_floor"]
    else:
        fl_hex = sorted(read_palette_hexes(cfg.path("palette")), key=luminance)[1:3]
    fl_cols = [(*hex_rgb(h), 255) for h in fl_hex]
    outline_rgb = hex_rgb(outline_hex(cfg))
    bg = (*[max(0, c - 20) for c in hex_rgb(sorted(fl_hex, key=luminance)[0])], 255)

    rows = (len(a.names) + a.cols - 1) // a.cols
    ch = LABEL_H + RAW_H + SPR_H + 2 * PAD
    sheet = Image.new("RGBA", (a.cols * CELL_W, rows * ch), bg)
    d = ImageDraw.Draw(sheet)
    for i, name in enumerate(a.names):
        cx, cy = (i % a.cols) * CELL_W, (i // a.cols) * ch
        label = name
        raw = raw_dir / f"{name}_cut.png"
        if raw.exists():
            r = Image.open(raw).convert("RGBA")
            k = min((CELL_W - 2 * PAD) / r.width, (RAW_H - PAD) / r.height)
            r = r.resize((max(1, int(r.width * k)), max(1, int(r.height * k))), Image.LANCZOS)
            sheet.alpha_composite(r, (cx + (CELL_W - r.width) // 2, cy + LABEL_H))
        spr = spr_dir / f"{name}_1x.png"
        s = Image.open(spr).convert("RGBA") if spr.exists() else None
        fw = CELL_W - 2 * PAD
        k = max(1, min(zoom, fw // s.width, SPR_H // s.height)) if s else zoom
        fl = floor(fw, SPR_H, fl_cols, int(cfg["tile"]) * k)
        if s:
            label += f"  specks {speck_score(s, outline_rgb):.1f}"
            s = s.resize((s.width * k, s.height * k), Image.NEAREST)
            fl.alpha_composite(s, ((fl.width - s.width) // 2, (fl.height - s.height) // 2))
        sheet.alpha_composite(fl, (cx + PAD, cy + LABEL_H + RAW_H + PAD))
        d.text((cx + PAD, cy + 3), label, fill=(220, 220, 210, 255))
    out = pathlib.Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)
    print("saved:", cfg.rel(out))


if __name__ == "__main__":
    main()
