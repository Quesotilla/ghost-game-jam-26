#!/usr/bin/env python3
"""Turn a cut-out picture (transparent background) into a palette-locked pixel-art sprite.

Usage (needs numpy + Pillow):
  pixelize.py IN_cut.png NAME --canvas 24x32 [--fit 22x29] [--colors 12] [--no-shadow]
              [--exclude e0c06a,b8903f] [--palette FILE] [--outline HEX] [--no-outline]
              [--base-width N] [--out-dir DIR] [--scale 3]

Steps: snap every source pixel to the palette, shrink to the native canvas by taking the most
common colour per cell, merge rarely used colours down to the colour budget, remove stray
pixels, redraw the outer outline, add a flat shadow oval.
Writes OUT_DIR/NAME_1x.png (native) and NAME_<scale>x.png (nearest-neighbour game size), and
prints the speck score (lower = cleaner). Palette, outline, shadow, scale and OUT_DIR default to
the project's pixel_art.json (see pxcommon.py).
"""
import argparse, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from pxcommon import load_config, load_palette, outline_hex, hex_rgb, snap, to_native, speck_score  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src")
    ap.add_argument("name")
    ap.add_argument("--canvas", default="16x16", help="native canvas WxH")
    ap.add_argument("--fit", help="max content size inside the canvas (default: canvas minus margin)")
    ap.add_argument("--colors", type=int, default=12, help="colour budget, outline not counted")
    ap.add_argument("--no-shadow", action="store_true")
    ap.add_argument("--no-outline", action="store_true", help="keep the snapped edge colours instead of redrawing an outline")
    ap.add_argument("--base-width", type=int,
                    help="scale so the bottom of the sprite (rows at 85-95%% of its height) is this many native px wide, "
                         "instead of fitting; keeps a building's growth stages the same size")
    ap.add_argument("--exclude", default="", help="comma-separated palette hexes to leave out, e.g. brass on skin")
    ap.add_argument("--palette", help="palette name from the config's palettes, or a .hex/.gpl file")
    ap.add_argument("--outline", help="outline hex; overrides the config")
    ap.add_argument("--out-dir", help="overrides the config's out_dir")
    ap.add_argument("--scale", type=int, help="game-size scale; overrides the config")
    a = ap.parse_args()

    cfg = load_config()
    out_dir = pathlib.Path(a.out_dir) if a.out_dir else cfg.path("out_dir")
    scale_up = a.scale or int(cfg["scale"])
    outline_rgb = hex_rgb(outline_hex(cfg, a.outline, a.palette))
    shadow_alpha = int(cfg["shadow_alpha"])

    cw, ch = (int(v) for v in a.canvas.split("x"))
    fw, fh = (int(v) for v in a.fit.split("x")) if a.fit else (max(1, cw - 4), max(1, ch - 4))
    _, pal = load_palette(cfg, a.palette, a.exclude.split(","))
    out_idx = len(pal)
    pal_ext = np.vstack([pal, np.array(outline_rgb, dtype=np.float32)])

    src = Image.open(a.src).convert("RGBA")
    box = src.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
    if box is None:
        sys.exit(f"{a.src} is fully transparent")
    src = src.crop(box)
    arr = np.asarray(src)
    opaque = arr[:, :, 3] > 128
    idx = snap(arr[:, :, :3], pal)

    shadow_rows = 0 if a.no_shadow else 3
    if a.base_width:
        spans = []
        for y in range(int(src.height * 0.85), int(src.height * 0.95)):
            xs_o = np.where(opaque[y])[0]
            if len(xs_o):
                spans.append(xs_o[-1] - xs_o[0] + 1)
        scale = a.base_width / float(np.median(spans))
        if src.width * scale > cw or src.height * scale > ch - shadow_rows:
            print(f"warning: at base width {a.base_width} the sprite is {src.width * scale:.0f}x{src.height * scale:.0f}, "
                  f"bigger than the {cw}x{ch} canvas; fitting instead")
            scale = min(fw / src.width, fh / src.height)
    else:
        scale = min(fw / src.width, fh / src.height)
    nw, nh = max(1, round(src.width * scale)), max(1, round(src.height * scale))
    if nw > cw or nh > ch:
        sys.exit(f"content {nw}x{nh} is bigger than the {cw}x{ch} canvas; lower --fit")
    native = to_native(idx, opaque, nw, nh, pal, out_idx, a.colors, outline=not a.no_outline)

    # Centred horizontally, standing `shadow_rows` px above the bottom (clamped at 0 so a
    # full-height content never wraps around with a negative index).
    canvas = np.zeros((ch, cw, 4), dtype=np.uint8)
    ox, oy = max(0, (cw - nw) // 2), max(0, ch - shadow_rows - nh)
    rows = np.where((native >= 0).any(axis=1))[0]
    if not a.no_shadow and len(rows):
        bx = np.where(native[rows[-1]] >= 0)[0]
        sw = max(4, bx[-1] - bx[0] - 1)
        cx = ox + (bx[0] + bx[-1]) / 2
        cy = oy + rows[-1] + 0.5
        yy, xx = np.mgrid[0:ch, 0:cw]
        ell = ((xx + 0.5 - cx) / (sw / 2)) ** 2 + ((yy + 0.5 - cy) / 2) ** 2 <= 1
        canvas[ell] = (*outline_rgb, shadow_alpha)
    m = native >= 0
    canvas[oy:oy + nh, ox:ox + nw][m] = np.concatenate(
        [pal_ext[native[m]].astype(np.uint8), np.full((m.sum(), 1), 255, np.uint8)], axis=1)

    out_dir.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray(canvas, "RGBA")
    out1 = out_dir / f"{a.name}_1x.png"
    img.save(out1)
    img.resize((cw * scale_up, ch * scale_up), Image.NEAREST).save(out_dir / f"{a.name}_{scale_up}x.png")
    n_colors = len(np.unique(native[native >= 0]))
    print(f"{cfg.rel(out1)}  content {nw}x{nh} on {cw}x{ch}, {n_colors} colours incl. outline, "
          f"specks {speck_score(img, outline_rgb):.1f}")


if __name__ == "__main__":
    main()
