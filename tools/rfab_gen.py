#!/usr/bin/env python3
"""Generate one picture with the rfab.ai API (raw, not game-ready). Standard library only.

Usage:
  rfab_gen.py NAME "subject prompt" [--cutout] [--size 1024x1536] [--model ID | --recipe ID]
              [--negative "..."] [--no-style] [--style-file FILE]
              [--source IMAGE_URL | --source-file LOCAL.png] [--dry-run]

- The project's style paragraph goes in front of the prompt (unless --no-style). It comes from
  `style_file` in pixel_art.json: in a .md file, the blockquote under a heading that starts with
  "### Prompt style paragraph"; any other file is used whole.
- --source edits one of OUR earlier pictures by URL (img2img, config `edit_model`); --source-file
  does the same with a local image of our own (put on white, scaled up nearest-neighbour to about
  1000 px, sent as base64). Never send bought/pack art.
- --cutout also saves NAME_cut.png via isolate-figure (generate on plain white for this).
- --dry-run prints the final prompt and request body and spends nothing.
- Saves RAW_DIR/NAME.png (+ NAME_cut.png) and appends model, size, measured token cost, URL and
  prompt to the config's log (tsv).
- Key: RFAB_API_KEY from the environment or ~/.config/rfab/.env (never copied anywhere).
  API notes: ~/.claude/rfab-api.md
"""
import argparse, base64, json, os, pathlib, sys, time, urllib.request, urllib.error
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from pxcommon import load_config  # noqa: E402

BASE = "https://api.rfab.ai"


def api_key():
    if os.environ.get("RFAB_API_KEY"):
        return os.environ["RFAB_API_KEY"]
    env = pathlib.Path.home() / ".config/rfab/.env"
    if env.exists():
        for line in env.read_text().splitlines():
            if line.startswith("RFAB_API_KEY="):
                return line.split("=", 1)[1].strip()
    sys.exit("RFAB_API_KEY not set (environment or ~/.config/rfab/.env)")


def request(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method, headers={
        "X-API-Key": api_key(), "Content-Type": "application/json"})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503) and attempt < 2:
                time.sleep(3)
                continue
            sys.exit(f"{method} {path} -> {e.code}: {e.read().decode()[:800]}")


def balance():
    return request("GET", "/api/tokens/balance")["tokenBalance"]


def wait_job(job_id):
    for _ in range(150):
        job = request("GET", f"/api/image-generation/job/{job_id}")
        status = job.get("status") or job.get("job", {}).get("status")
        if status == "completed":
            return job
        if status in ("failed", "error", "cancelled"):
            sys.exit(f"job {job_id} {status}: {json.dumps(job)[:800]}")
        time.sleep(4)
    sys.exit(f"job {job_id} timed out")


def find_url(obj):
    if isinstance(obj, dict):
        for k in ("imageUrl", "url"):
            if isinstance(obj.get(k), str) and obj[k].startswith(("http", "data:")):
                return obj[k]
        for k in ("result", "images", "job"):
            if k in obj and (u := find_url(obj[k])):
                return u
    if isinstance(obj, list):
        for v in obj:
            if u := find_url(v):
                return u
    if isinstance(obj, str) and obj.startswith("http"):
        return obj
    return None


def download(url, out):
    if url.startswith("data:"):
        out.write_bytes(base64.b64decode(url.split(",", 1)[1]))
    else:
        with urllib.request.urlopen(url, timeout=180) as r:
            out.write_bytes(r.read())


def source_base64(path):
    """Our own sprite on white, scaled up (nearest) to about 1000 px, as a PNG data URI."""
    import io
    from PIL import Image
    im = Image.open(path).convert("RGBA")
    k = max(1, 1000 // max(im.size))
    im = im.resize((im.width * k, im.height * k), Image.NEAREST)
    bg = Image.new("RGBA", im.size, (255, 255, 255, 255))
    bg.alpha_composite(im)
    buf = io.BytesIO()
    bg.convert("RGB").save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def style_paragraph(path):
    if path is None:
        sys.exit("no style_file in pixel_art.json: set one, pass --style-file, or use --no-style")
    text = pathlib.Path(path).read_text()
    if pathlib.Path(path).suffix.lower() != ".md":
        return " ".join(text.split())
    lines = text.splitlines()
    try:
        i = next(n for n, l in enumerate(lines) if l.startswith("### Prompt style paragraph"))
    except StopIteration:
        sys.exit(f'{path} has no "### Prompt style paragraph" heading')
    quote = []
    for l in lines[i + 1:]:
        if l.startswith(">"):
            quote.append(l.lstrip("> ").strip())
        elif quote:
            break
    if not quote:
        sys.exit(f"{path}: no blockquote under the style heading")
    return " ".join(quote)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("name")
    p.add_argument("prompt")
    p.add_argument("--size", default="1024x1024")
    g = p.add_mutually_exclusive_group()
    g.add_argument("--model")
    g.add_argument("--recipe")
    p.add_argument("--negative")
    p.add_argument("--cutout", action="store_true")
    p.add_argument("--no-style", action="store_true")
    p.add_argument("--style-file", help="overrides the config's style_file")
    p.add_argument("--source", help="URL of one of OUR generated pictures to edit (img2img)")
    p.add_argument("--source-file", help="local image of OUR OWN art to edit (img2img, sent as base64)")
    p.add_argument("--out-dir", help="overrides the config's raw_dir")
    p.add_argument("--dry-run", action="store_true", help="print the request and spend nothing")
    a = p.parse_args()

    cfg = load_config()
    raw_dir = pathlib.Path(a.out_dir) if a.out_dir else cfg.path("raw_dir")
    style_path = a.style_file or cfg.path("style_file")
    prompt = a.prompt if a.no_style else f"{style_paragraph(style_path)}\n\nSubject: {a.prompt}"
    w, h = (int(v) for v in a.size.split("x"))
    edit = bool(a.source or a.source_file)
    body = {"prompt": prompt, "width": w, "height": h, "async": True}
    if a.recipe:
        body["recipeId"] = a.recipe
    else:
        body["modelId"] = a.model or (cfg["edit_model"] if edit else cfg["model"])
    endpoint = "/api/image-generation/img2img" if edit else "/api/image-generation/generate"
    if a.source:
        body["imageUrl"] = a.source
    if a.source_file:
        body["imageBase64"] = source_base64(a.source_file)
    if a.negative:
        body["negativePrompt"] = a.negative

    if a.dry_run:
        shown = {k: (v[:60] + "..." if k == "imageBase64" else v) for k, v in body.items()}
        print(f"POST {endpoint}\n{json.dumps(shown, indent=2)}\nsave to: {raw_dir / (a.name + '.png')}")
        return

    before = balance()
    r = request("POST", endpoint, body)
    url = find_url(wait_job(r["jobId"])) if r.get("jobId") else find_url(r)
    if not url:
        sys.exit(f"no image url: {json.dumps(r)[:800]}")
    raw_dir.mkdir(parents=True, exist_ok=True)
    out = raw_dir / f"{a.name}.png"
    download(url, out)
    print("saved:", cfg.rel(out), "\nimage:", url)
    cut = ""
    if a.cutout:
        c = request("POST", "/api/image-generation/isolate-figure", {"imageUrl": url})
        download(c["imageUrl"], raw_dir / f"{a.name}_cut.png")
        cut = "yes"
        print("cutout:", cfg.rel(raw_dir / f"{a.name}_cut.png"))
    time.sleep(2)
    after = balance()
    cost = before - after
    note = "" if cost > 0 else "  (balance rose during the job: a credit landed; real cost unknown)"
    print(f"cost: {cost} tokens (~${cost / 50000:.3f}), balance {after}{note}")
    log = cfg.path("log")
    log.parent.mkdir(parents=True, exist_ok=True)
    new = not log.exists()
    with open(log, "a") as f:
        if new:
            f.write("name\tmodel\tsize\tcutout\ttokens\turl\tprompt\n")
        src = f"[edit of {a.source or a.source_file}] " if edit else ""
        f.write("\t".join([a.name, f"recipe:{a.recipe}" if a.recipe else body["modelId"], a.size, cut, str(cost), url,
                           src + a.prompt.replace("\n", " ").replace("\t", " ")]) + "\n")


if __name__ == "__main__":
    main()
