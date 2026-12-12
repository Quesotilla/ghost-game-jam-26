#!/usr/bin/env python3
"""Set up a project for the pixel-art pipeline. Never overwrites an existing file.

Usage (standard library only), run from the project root:
  init_project.py [--palette resurrect-64 | PATH] [--style-file notes_for_ai/art_style.md]
                  [--outline HEX] [--tile 16] [--scale 3]

Creates:
- pixel_art.json with paths and settings (edit it afterwards).
- the palette, copied into notes_for_ai/palette.hex from the skill's palettes/ or PATH.
- a style-guide template at --style-file with a "### Prompt style paragraph" blockquote to fill in.
- .gdignore in art_wip/ (Godot projects), and art_wip/raw/ added to .gitignore (git repos).
"""
import argparse, json, pathlib, shutil, sys

SKILL_DIR = pathlib.Path(__file__).resolve().parent.parent

STYLE_TEMPLATE = """# Art style guide

Setting, mood and look of the game in a few lines. The prompt paragraph below goes in front of
every rfab prompt (rfab_gen.py reads the blockquote under the heading), so keep it in step.

## Grid

| | Native | In game (x{scale}) |
|---|---|---|
| Tile | {tile} x {tile} | {game} x {game} |

## Palette

[palette.hex](palette.hex). Outline `#{outline}`.

### Prompt style paragraph

> Pixel art game sprite, <SETTING AND MOOD>, <PROPORTIONS>, top-down three-quarter view seen from above and slightly in front, facing the camera straight-on and symmetrical. Crisp 1-pixel <OUTLINE COLOUR> outline, flat colour shading in 2 to 3 tones per material, light from the top-left, no gradients, no dithering, no anti-aliasing, no text. Palette: <MAIN COLOURS>. Drawn as if shown only 48 pixels wide: few, big, readable details and smooth surfaces with one shadow band and one highlight strip, no textures or patterns. Single object centred on a plain white background with margin around it, no ground, no cast shadow, no scenery.
"""


def write_new(path, text):
    if path.exists():
        print("kept:", path)
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    print("wrote:", path)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--palette", default="resurrect-64", help="a name from the skill's palettes/ or a file path")
    ap.add_argument("--style-file", default="notes_for_ai/art_style.md")
    ap.add_argument("--outline", help="outline hex (default: darkest palette colour)")
    ap.add_argument("--tile", type=int, default=16)
    ap.add_argument("--scale", type=int, default=3)
    a = ap.parse_args()

    root = pathlib.Path.cwd()
    src = pathlib.Path(a.palette).expanduser()
    if not src.exists():
        src = next(iter(sorted((SKILL_DIR / "palettes").glob(a.palette + ".*"))), None)
        if src is None:
            sys.exit(f"no palette {a.palette!r}; available: " +
                     ", ".join(p.stem for p in (SKILL_DIR / "palettes").iterdir()))
    style = pathlib.Path(a.style_file)
    pal_dest = style.parent / ("palette" + src.suffix)
    if not (root / pal_dest).exists():
        (root / pal_dest).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(src, root / pal_dest)
        print("wrote:", pal_dest)

    sys.path.insert(0, str(SKILL_DIR / "scripts"))
    from pxcommon import read_palette_hexes, luminance
    outline = (a.outline or min(read_palette_hexes(root / pal_dest), key=luminance)).lstrip("#").lower()

    cfg = {
        "raw_dir": "art_wip/raw", "out_dir": "art_wip/sprites", "icons_dir": "art_wip/icons",
        "log": "art_wip/sources.tsv", "style_file": str(style), "palette": str(pal_dest),
        "outline": outline, "shadow_alpha": 90, "scale": a.scale, "tile": a.tile,
        "model": "openai:gpt-image-2", "edit_model": "seegen:gpt-image-2", "sheet_floor": None,
    }
    write_new(root / "pixel_art.json", json.dumps(cfg, indent=2) + "\n")
    write_new(root / style, STYLE_TEMPLATE.format(scale=a.scale, tile=a.tile, game=a.tile * a.scale, outline=outline))

    (root / "art_wip").mkdir(exist_ok=True)
    if (root / "project.godot").exists():
        write_new(root / "art_wip/.gdignore", "")
    gi = root / ".gitignore"
    if (root / ".git").exists() and "art_wip/raw/" not in (gi.read_text() if gi.exists() else ""):
        with open(gi, "a") as f:
            f.write("\nart_wip/raw/\n")
        print("added art_wip/raw/ to .gitignore")


if __name__ == "__main__":
    main()
