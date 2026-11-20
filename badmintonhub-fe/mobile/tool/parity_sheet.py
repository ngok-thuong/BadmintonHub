"""Compose parity captures into side-by-side sheets.
Usage: python3 tool/parity_sheet.py /tmp/parity   → /tmp/parity/<name>.png  (+ /tmp/parity/_index.png overview)
Each sheet: one row per scroll step; left = prototype (HTML), right = Flutter. Images are downscaled to 393×852.
"""
import json
import pathlib
import sys

from PIL import Image, ImageDraw

root = pathlib.Path(sys.argv[1])
W, H, GAP, HEAD = 393, 852, 12, 28
thumbs = []
for d in sorted(p for p in root.iterdir() if p.is_dir()):
    meta = json.loads((d / "meta.json").read_text()) if (d / "meta.json").exists() else {"frames": 1}
    n = int(meta.get("frames", 1))
    sheet = Image.new("RGB", (W * 2 + GAP, HEAD + n * (H + GAP)), "white")
    draw = ImageDraw.Draw(sheet)
    draw.text((6, 8), f"{d.name}  ·  PROTOTYPE", fill="black")
    draw.text((W + GAP + 6, 8), "FLUTTER" + ("  ⚠ errors: %d" % len(meta.get("flutterErrors", [])) if meta.get("flutterErrors") else ""), fill="black")
    for i in range(n):
        for col, side in enumerate(("proto", "flutter")):
            f = d / f"{side}_{i}.png"
            if f.exists():
                sheet.paste(Image.open(f).convert("RGB").resize((W, H)), (col * (W + GAP), HEAD + i * (H + GAP)))
    out = root / f"{d.name}.png"
    sheet.save(out)
    thumbs.append((d.name, sheet.crop((0, 0, W * 2 + GAP, HEAD + H))))
    print(out)
if thumbs:
    cols = 4
    tw, th = (W * 2 + GAP) // 3, (HEAD + H) // 3
    rows = (len(thumbs) + cols - 1) // cols
    idx = Image.new("RGB", (cols * (tw + 8), rows * (th + 8)), "#DDE1EC")
    for k, (name, im) in enumerate(thumbs):
        idx.paste(im.resize((tw, th)), ((k % cols) * (tw + 8), (k // cols) * (th + 8)))
    idx.save(root / "_index.png")
