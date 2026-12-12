"""Shared helpers for the pixel-art-pipeline scripts: project config, palettes, palette snapping,
the native-size shrink and the speck score. Needs numpy + Pillow.

Project config: a `pixel_art.json` in the project root (found by walking up from the current
directory). Every key is optional; relative paths resolve against the folder holding the file.
Without a config file the defaults below apply, relative to the current directory.
"""
import json, os, pathlib, re
try:  # rfab_gen.py only needs the config part, so it runs without numpy
    import numpy as np
except ImportError:
    np = None

SKILL_DIR = pathlib.Path(__file__).resolve().parent.parent
CONFIG_NAME = "pixel_art.json"

DEFAULTS = {
    "raw_dir": "art_wip/raw",          # raw generations + cut-outs (git-ignore this)
    "out_dir": "art_wip/sprites",      # pixelized NAME_1x.png / NAME_<scale>x.png
    "icons_dir": "art_wip/icons",      # icon_sheet.py output
    "log": "art_wip/sources.tsv",      # prompt / model / cost log
    "style_file": None,                # .md with a "### Prompt style paragraph" blockquote, or a .txt
    "palette": str(SKILL_DIR / "palettes/resurrect-64.hex"),  # default palette: .hex (one per line) or .gpl
    "palettes": {},                    # named palettes for --palette NAME: "file" or {"file", "outline"}
    "outline": None,                   # hex; None = darkest palette colour
    "shadow_alpha": 90,                # 0-255; shadow oval uses the outline colour
    "scale": 3,                        # game-size scale for the NAME_<scale>x.png copy
    "tile": 16,                        # native tile size (used by the comparison sheet floor)
    "model": "openai:gpt-image-2",     # rfab model for fresh pictures
    "edit_model": "seegen:gpt-image-2",  # rfab model for img2img edits
    "sheet_floor": None,               # two hexes for the sheet's checker floor; None = from palette
}


class Config(dict):
    root: pathlib.Path
    file: pathlib.Path | None

    def path(self, key):
        v = self.get(key)
        if v is None:
            return None
        p = pathlib.Path(v).expanduser()
        return p if p.is_absolute() else self.root / p

    def rel(self, p):
        try:
            return pathlib.Path(p).resolve().relative_to(self.root)
        except ValueError:
            return p


def load_config(start=None):
    start = pathlib.Path(start or os.getcwd()).resolve()
    for d in [start, *start.parents]:
        f = d / CONFIG_NAME
        if f.is_file():
            cfg = Config({**DEFAULTS, **json.loads(f.read_text())})
            cfg.root, cfg.file = d, f
            return cfg
    cfg = Config(DEFAULTS)
    cfg.root, cfg.file = start, None
    return cfg


# ---------- palettes ----------

def hex_rgb(h):
    h = h.strip().lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def read_palette_hexes(path):
    """Hex strings (lower case, no #) from a .hex/.txt file (any whitespace-separated #rrggbb)
    or a GIMP/Aseprite .gpl file. Duplicates are dropped, order kept."""
    path = pathlib.Path(path)
    text = path.read_text()
    out = []
    if path.suffix.lower() == ".gpl":
        for line in text.splitlines():
            parts = line.split()
            if len(parts) >= 3 and all(p.isdigit() for p in parts[:3]):
                out.append("%02x%02x%02x" % tuple(int(p) for p in parts[:3]))
    else:
        out = [t.lstrip("#").lower() for t in text.split() if re.fullmatch(r"#?[0-9a-fA-F]{6}", t)]
    return list(dict.fromkeys(out))


def luminance(h):
    r, g, b = hex_rgb(h)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def palette_entry(cfg, name_or_path=None):
    """(path, outline hex or None) for a palette given by name (a key of the config's
    "palettes": {"name": "file.hex"} or {"name": {"file": "file.hex", "outline": "0d2147"}}),
    by file path, or None for the config's default "palette"."""
    if not name_or_path:
        return cfg.path("palette"), None
    named = cfg.get("palettes") or {}
    if name_or_path in named:
        e = named[name_or_path]
        f, o = (e, None) if isinstance(e, str) else (e["file"], e.get("outline"))
        p = pathlib.Path(f).expanduser()
        return (p if p.is_absolute() else cfg.root / p), o
    p = pathlib.Path(name_or_path).expanduser()
    if not p.exists():
        raise SystemExit(f"no palette {name_or_path!r}: not a file, and named palettes are {sorted(named) or 'none'}")
    return p, None


def load_palette(cfg, override=None, exclude=()):
    """(hexes, float32 Nx3 array). `override` is a palette name or path (see palette_entry).
    `exclude` drops colours, e.g. brass on skin."""
    path = palette_entry(cfg, override)[0]
    excl = {e.strip().lower().lstrip("#") for e in exclude if e.strip()}
    hexes = [h for h in read_palette_hexes(path) if h not in excl]
    if not hexes:
        raise SystemExit(f"no colours in palette {path}")
    return hexes, np.array([hex_rgb(h) for h in hexes], dtype=np.float32)


def outline_hex(cfg, override=None, palette=None):
    """Outline colour: explicit override > the named palette's own outline > the config's
    "outline" > the darkest colour of the palette in use."""
    path, own = palette_entry(cfg, palette)
    h = override or own or cfg.get("outline")
    if h:
        return h.lstrip("#").lower()
    return min(read_palette_hexes(path), key=luminance)


# ---------- snapping and shrinking ----------

def snap(rgb, pal):
    """Index of the nearest palette colour for each pixel (redmean distance)."""
    flat = rgb.reshape(-1, 3).astype(np.float32)
    best = np.zeros(len(flat), dtype=np.int32)
    best_d = np.full(len(flat), np.inf, dtype=np.float32)
    for i, p in enumerate(pal):
        r = (flat[:, 0] + p[0]) / 2
        d = flat - p
        dist = (2 + r / 256) * d[:, 0] ** 2 + 4 * d[:, 1] ** 2 + (2 + (255 - r) / 256) * d[:, 2] ** 2
        m = dist < best_d
        best[m] = i
        best_d[m] = dist[m]
    return best.reshape(rgb.shape[:2])


def pal_dist(a, b):
    r = (a[0] + b[0]) / 2
    d = a - b
    return (2 + r / 256) * d[0] ** 2 + 4 * d[1] ** 2 + (2 + (255 - r) / 256) * d[2] ** 2


def to_native(idx, opaque, nw, nh, pal, out_idx, colors, outline=True):
    """Shrinks palette indices `idx` (mask `opaque`) to nw x nh by taking the most common colour
    per cell, folds rare colours down to `colors`, drops stray pixels and (if `outline`) redraws
    the outer edge as index `out_idx`. Returns the native index array (-1 = transparent)."""
    src_h, src_w = idx.shape
    xs = np.linspace(0, src_w, nw + 1).astype(int)
    ys = np.linspace(0, src_h, nh + 1).astype(int)

    native = np.full((nh, nw), -1, dtype=np.int32)
    for y in range(nh):
        for x in range(nw):
            cell_o = opaque[ys[y]:ys[y + 1], xs[x]:xs[x + 1]]
            if cell_o.size == 0 or cell_o.mean() < 0.5:
                continue
            vals = idx[ys[y]:ys[y + 1], xs[x]:xs[x + 1]][cell_o]
            native[y, x] = np.bincount(vals).argmax()

    # Colour budget: fold the least-used colour into its nearest used neighbour.
    while True:
        used, counts = np.unique(native[native >= 0], return_counts=True)
        if len(used) <= colors:
            break
        worst = used[counts.argmin()]
        others = [u for u in used if u != worst]
        target = min(others, key=lambda u: pal_dist(pal[worst], pal[u]))
        native[native == worst] = target

    # Stray pixels: opaque pixels with no opaque 4-neighbour go.
    o = native >= 0
    pad = np.pad(o, 1)
    neigh = pad[:-2, 1:-1].astype(int) + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:]
    native[o & (neigh == 0)] = -1

    if outline:
        o = native >= 0
        pad = np.pad(o, 1)
        edge = o & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
        native[edge] = out_idx
    return native


def speck_score(rgba, outline_rgb):
    """Opaque, non-outline pixels whose colour matches none of their four neighbours, per 100
    opaque pixels. Lower is cleaner; use it to rank candidates of one batch."""
    a = np.asarray(rgba).astype(np.int32)
    opaque = a[:, :, 3] > 128
    key = np.where(opaque, (a[:, :, 0] << 16) | (a[:, :, 1] << 8) | a[:, :, 2], -1)
    pad = np.pad(key, 1, constant_values=-1)
    same = (pad[:-2, 1:-1] == key) | (pad[2:, 1:-1] == key) | (pad[1:-1, :-2] == key) | (pad[1:-1, 2:] == key)
    o = outline_rgb
    is_outline = key == ((o[0] << 16) | (o[1] << 8) | o[2])
    return 100.0 * (opaque & ~is_outline & ~same).sum() / max(1, opaque.sum())
