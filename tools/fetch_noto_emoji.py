#!/usr/bin/env python3
"""Pull a small Noto Emoji set into Whisperwell/Media/Emoji.

Source is the png/128 tree of googlefonts/noto-emoji tag v2.038.
Those images are Apache-2.0. The script also saves that license.
Textures are 64x64 uncompressed 32-bit bottom-up TGA, which WoW
draws upright through |T escapes.
"""

import struct
import urllib.request
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Whisperwell" / "Media" / "Emoji"
TAG = "v2.038"
BASE = f"https://raw.githubusercontent.com/googlefonts/noto-emoji/{TAG}/png/128/"
SIZE = 64

# file name in the addon, then Noto filenames to try in order
FILES = [
    ("smile", ["emoji_u1f60a.png"]),
    ("grin", ["emoji_u1f603.png"]),
    ("laugh", ["emoji_u1f606.png"]),
    ("joy", ["emoji_u1f602.png"]),
    ("rofl", ["emoji_u1f923.png"]),
    ("wink", ["emoji_u1f609.png"]),
    ("tongue", ["emoji_u1f61b.png"]),
    ("heart_eyes", ["emoji_u1f60d.png"]),
    ("sunglasses", ["emoji_u1f60e.png"]),
    ("halo", ["emoji_u1f607.png"]),
    ("pleading", ["emoji_u1f97a.png"]),
    ("partying", ["emoji_u1f973.png"]),
    ("neutral", ["emoji_u1f610.png"]),
    ("sad", ["emoji_u1f641.png"]),
    ("cry", ["emoji_u1f622.png"]),
    ("sob", ["emoji_u1f62d.png"]),
    ("surprise", ["emoji_u1f62e.png"]),
    ("grimace", ["emoji_u1f62c.png"]),
    ("flushed", ["emoji_u1f633.png"]),
    ("thinking", ["emoji_u1f914.png"]),
    ("eyeroll", ["emoji_u1f644.png"]),
    ("angry", ["emoji_u1f621.png"]),
    ("thumbsup", ["emoji_u1f44d.png"]),
    ("thumbsdown", ["emoji_u1f44e.png"]),
    ("wave", ["emoji_u1f44b.png"]),
    ("pray", ["emoji_u1f64f.png"]),
    ("muscle", ["emoji_u1f4aa.png"]),
    ("eyes", ["emoji_u1f440.png"]),
    ("heart", ["emoji_u2764.png", "emoji_u2764_fe0f.png"]),
    ("broken", ["emoji_u1f494.png"]),
    ("fire", ["emoji_u1f525.png"]),
    ("tada", ["emoji_u1f389.png"]),
    ("hundred", ["emoji_u1f4af.png"]),
    ("sparkles", ["emoji_u2728.png"]),
    ("star", ["emoji_u2b50.png"]),
    ("check", ["emoji_u2705.png"]),
]


def save_tga(im, path):
    im = im.convert("RGBA")
    width, height = im.size
    raw = bytearray()
    pixels = im.load()
    for y in range(height - 1, -1, -1):
        for x in range(width):
            r, g, b, a = pixels[x, y]
            raw.extend((b, g, r, a))
    header = bytearray(18)
    header[2] = 2
    header[12:16] = struct.pack("<HH", width, height)
    header[16] = 32
    header[17] = 8
    path.write_bytes(header + raw)


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Whisperwell"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    license_url = f"https://raw.githubusercontent.com/googlefonts/noto-emoji/{TAG}/LICENSE"
    (OUT / "LICENSE").write_bytes(fetch(license_url))
    notice = (
        "Noto Emoji images\n"
        "Copyright 2013 Google LLC\n"
        "https://github.com/googlefonts/noto-emoji\n"
        f"Tag {TAG}, path png/128\n"
        "\n"
        "The textures in this folder are derived from those images and\n"
        "remain under the Apache License, Version 2.0. See LICENSE.\n"
        "The rest of Whisperwell is not covered by that license.\n"
    )
    (OUT / "NOTICE").write_text(notice, encoding="utf-8")

    icons = []
    for name, candidates in FILES:
        data = None
        used = None
        for candidate in candidates:
            try:
                data = fetch(BASE + candidate)
                used = candidate
                break
            except Exception as exc:
                print(f"miss {candidate}: {exc}")
        if data is None:
            raise SystemExit(f"no image for {name}")
        src = Image.open(__import__("io").BytesIO(data)).convert("RGBA")
        icon = src.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
        dest = OUT / f"{name}.tga"
        save_tga(icon, dest)
        loaded = Image.open(dest).convert("RGBA")
        if loaded.tobytes() != icon.tobytes():
            raise SystemExit(f"{name}.tga did not round-trip upright")
        icons.append((name, icon))
        print(f"wrote {name}.tga from {used}")

    cols = 6
    cell = SIZE + 8
    sheet = Image.new("RGBA", (cols * cell + 8, ((len(icons) + cols - 1) // cols) * cell + 8), (22, 18, 16, 255))
    for i, (_name, icon) in enumerate(icons):
        x = 8 + (i % cols) * cell
        y = 8 + (i // cols) * cell
        sheet.alpha_composite(icon, (x, y))
    preview = Path(__import__("tempfile").gettempdir()) / "ww-noto-emoji.png"
    sheet.save(preview)
    print(f"wrote {preview}")


if __name__ == "__main__":
    main()
