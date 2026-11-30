#!/usr/bin/env python3
"""Cut Whisperwell's class icons out of the yogurt badge sheet.

The sheet is tools/class-icon-reference.jpg. Each badge is saved at
128x128. PNG is upright. TGA is uncompressed 32-bit and bottom-up,
which is the orientation WoW displays upright.

    python tools/build_class_icons.py
"""

import struct
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tools" / "class-icon-reference.jpg"
OUT = ROOT / "Whisperwell" / "Media" / "Classes"
SHEET = ROOT / "screenshots" / "class-icons.png"
OUT_SIZE = 128

# Inclusive bounds measured on the reference sheet, stored here as
# Pillow crop boxes (right and bottom are exclusive).
CROPS = [
    ("deathknight", "Death Knight", (77, 82, 198, 203)),
    ("demonhunter", "Demon Hunter", (264, 82, 385, 203)),
    ("druid", "Druid", (452, 82, 572, 203)),
    ("evoker", "Evoker", (639, 82, 760, 203)),
    ("hunter", "Hunter", (828, 82, 945, 203)),
    ("mage", "Mage", (77, 246, 198, 367)),
    ("monk", "Monk", (264, 246, 385, 367)),
    ("paladin", "Paladin", (452, 246, 572, 367)),
    ("priest", "Priest", (639, 246, 760, 367)),
    ("rogue", "Rogue", (828, 246, 945, 367)),
    ("shaman", "Shaman", (264, 408, 385, 530)),
    ("warlock", "Warlock", (452, 408, 572, 530)),
    ("warrior", "Warrior", (639, 408, 760, 530)),
]


def knock_out(im):
    im = im.convert("RGBA")
    pixels = im.load()
    width, height = im.size
    for y in range(height):
        for x in range(width):
            r, g, b, _a = pixels[x, y]
            dist = max(abs(r - 23), abs(g - 32), abs(b - 41))
            grid = r < 55 and b < 82 and b + 6 >= g >= r - 6
            if not grid or dist > 34:
                continue
            if dist < 16:
                pixels[x, y] = (r, g, b, 0)
            else:
                pixels[x, y] = (r, g, b, int((dist - 16) / 18 * 255))
    return im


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


def contact_sheet(icons):
    pad = 16
    label_h = 28
    small = 36
    cell = OUT_SIZE + pad
    width = pad + len(CROPS) * cell
    height = pad + OUT_SIZE + label_h + small + pad + 8
    sheet = Image.new("RGBA", (width, height), (22, 18, 16, 255))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("arial.ttf", 14)
    except OSError:
        font = ImageFont.load_default()
    for i, (_token, label, _box) in enumerate(CROPS):
        icon = icons[i]
        x = pad + i * cell
        y = pad
        sheet.alpha_composite(icon, (x, y))
        draw.text((x, y + OUT_SIZE + 4), label, fill=(236, 226, 206, 255), font=font)
        tiny = icon.resize((small, small), Image.Resampling.LANCZOS)
        sheet.alpha_composite(tiny, (x + (OUT_SIZE - small) // 2, y + OUT_SIZE + label_h))
    return sheet


def main():
    if not SOURCE.is_file():
        raise SystemExit(f"missing {SOURCE}")
    OUT.mkdir(parents=True, exist_ok=True)
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    sheet_src = Image.open(SOURCE).convert("RGB")
    icons = []
    for token, _label, box in CROPS:
        icon = knock_out(sheet_src.crop(box))
        icon = icon.resize((OUT_SIZE, OUT_SIZE), Image.Resampling.LANCZOS)
        icon.save(OUT / f"{token}.png")
        save_tga(icon, OUT / f"{token}.tga")
        loaded = Image.open(OUT / f"{token}.tga").convert("RGBA")
        if loaded.tobytes() != icon.tobytes():
            raise SystemExit(f"{token}.tga did not round-trip upright")
        icons.append(icon)
        print(f"wrote {token}.png and {token}.tga")
    contact_sheet(icons).save(SHEET)
    print(f"wrote {SHEET}")


if __name__ == "__main__":
    main()
