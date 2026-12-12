#!/usr/bin/env python3
"""Slice a generated icon sheet (a grid of icons on plain white) into palette-locked icons:
palette snap, most-common-colour shrink, colour budget, outline (the pixelize.py steps, no shadow).

Usage (needs numpy + Pillow):
  icon_sheet.py SHEET.png name1,name2,... [--grid 4x4] [--size 16] [--colors 7] [--out DIR]
                [--palette FILE] [--outline HEX] [--no-outline]

Names go row by row; "-" skips a cell. The white background is removed by flood-filling
near-white from each cell's edges (the rfab cut-out bites pieces off icons on a sheet), so white
highlights inside an icon stay. Writes OUT/<name>.png at native size (OUT defaults to the
config's icons_dir) and OUT/<sheet>_preview.png (all icons at 4x, for checking by eye).
"""
import argparse, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from pxcommon import load_config, load_palette, outline_hex, hex_rgb, snap, to_native  # noqa: E402


def remove_white(cell, threshold=232):
    """Makes the near-white area connected to the cell's edges transparent."""
    arr = np.asarray(cell.convert("RGBA")).copy()
    white = (arr[:, :, :3] >= threshold).all(axis=2)
    bg = np.zeros_like(white)
    bg[0, :], bg[-1, :], bg[:, 0], bg[:, -1] = white[0, :], white[-1, :], white[:, 0], white[:, -1]
    while True:
        pad = np.pad(bg, 1)
        grown = (bg | pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]) & white
        if (grown == bg).all():
            break
        bg = grown
    arr[bg, 3] = 0
    return Image.fromarray(arr, "RGBA")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sheet")
    ap.add_argument("names")
    ap.add_argument("--grid", default="4x4")
    ap.add_argument("--size", type=int, default=16, help="native icon size in px (square)")
    ap.add_argument("--colors", type=int, default=7, help="colour budget per icon, outline not counted")
    ap.add_argument("--out", help="output folder; overrides the config's icons_dir")
    ap.add_argument("--palette")
    ap.add_argument("--outline")
    ap.add_argument("--no-outline", action="store_true")
    a = ap.parse_args()

    cfg = load_config()
    cols, rows = (int(v) for v in a.grid.split("x"))
    names = a.names.split(",")
    if len(names) != cols * rows:
        sys.exit(f"{len(names)} names for a {cols}x{rows} grid")
    _, pal = load_palette(cfg, a.palette)
    out_idx = len(pal)
    pal_ext = np.vstack([pal, np.array(hex_rgb(outline_hex(cfg, a.outline, a.palette)), dtype=np.float32)])
    out_dir = pathlib.Path(a.out) if a.out else cfg.path("icons_dir")
    out_dir.mkdir(parents=True, exist_ok=True)

    sheet = Image.open(a.sheet).convert("RGBA")
    cw, ch = sheet.width / cols, sheet.height / rows
    z = 4
    preview = Image.new("RGBA", (cols * a.size * z + (cols + 1) * 8, rows * a.size * z + (rows + 1) * 8), (199, 220, 208, 255))
    for n, name in enumerate(names):
        r, c = divmod(n, cols)
        if name == "-":
            continue
        cell = remove_white(sheet.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch))))
        box = cell.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
        if box is None:
            print(f"{name}: empty cell, skipped")
            continue
        cell = cell.crop(box)
        arr = np.asarray(cell)
        opaque = arr[:, :, 3] > 128
        idx = snap(arr[:, :, :3], pal)
        scale = a.size / max(cell.width, cell.height)
        nw, nh = max(1, round(cell.width * scale)), max(1, round(cell.height * scale))
        native = to_native(idx, opaque, nw, nh, pal, out_idx, a.colors, outline=not a.no_outline)
        icon = np.zeros((a.size, a.size, 4), dtype=np.uint8)
        ox, oy = (a.size - nw) // 2, (a.size - nh) // 2
        m = native >= 0
        icon[oy:oy + nh, ox:ox + nw][m] = np.concatenate(
            [pal_ext[native[m]].astype(np.uint8), np.full((m.sum(), 1), 255, np.uint8)], axis=1)
        img = Image.fromarray(icon, "RGBA")
        img.save(out_dir / f"{name}.png")
        preview.alpha_composite(img.resize((a.size * z, a.size * z), Image.NEAREST),
                                (8 + c * (a.size * z + 8), 8 + r * (a.size * z + 8)))
        print(f"{name}: {nw}x{nh}")
    out = out_dir / (pathlib.Path(a.sheet).stem + "_preview.png")
    preview.save(out)
    print("preview:", cfg.rel(out))


if __name__ == "__main__":
    main()
