"""Builds the small in-game Whisperwell mark from site/assets/logo.png.

The site keeps the large illustration. The strip, windows, and minimap use this
128-pixel mark, with the gold and cyan pushed harder than the site logo.

Run from the repo root:  python tools/render_logo_ui.py
"""
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "site" / "assets" / "logo.png"
OUT = ROOT / "Whisperwell" / "Media"


def tight(image):
    alpha = image.getchannel("A")
    mask = alpha.point(lambda p: 255 if p > 24 else 0)
    box = mask.getbbox()
    crop = image.crop(box)
    side = max(crop.size)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(crop, ((side - crop.size[0]) // 2, (side - crop.size[1]) // 2), crop)
    return square


def punch(image):
    rgb = image.convert("RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(1.55)
    rgb = ImageEnhance.Color(rgb).enhance(1.7)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.08)
    out = rgb.convert("RGBA")
    out.putalpha(image.getchannel("A"))
    return out


def ui_logo(size):
    """The 128-pixel in-game mark, or that same treatment at another size."""
    base = punch(tight(Image.open(SRC).convert("RGBA")))
    big = base.resize((size * 4, size * 4), Image.Resampling.LANCZOS)
    big = big.filter(ImageFilter.UnsharpMask(radius=2.2, percent=220, threshold=1))
    small = big.resize((size, size), Image.Resampling.LANCZOS)
    return small.filter(ImageFilter.UnsharpMask(radius=0.8, percent=160, threshold=1))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    png = ui_logo(128)
    tga = ui_logo(128)
    png.save(OUT / "logo-ui.png")
    tga.save(OUT / "logo-ui.tga")
    print("logo-ui.png", png.size)
    print("logo-ui.tga", tga.size)


if __name__ == "__main__":
    main()
