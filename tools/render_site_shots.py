"""Fake Whisperwell screenshots for the site. Demo names only."""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Whisperwell" / "Media"
SITE = ROOT / "site" / "assets"
SHOTS = ROOT / "screenshots"

PANEL = (14, 18, 24, 255)
PANEL_2 = (22, 28, 36, 255)
ROW = (28, 40, 48, 255)
EDGE = (82, 209, 184, 255)
TEXT = (230, 240, 245, 255)
MUTED = (143, 158, 168, 255)
GOLD = (230, 191, 111, 255)
FIELD = (8, 10, 14, 255)

CLASS_RGB = {
    "mage": (105, 204, 240),
    "druid": (255, 125, 10),
    "warlock": (148, 130, 201),
    "paladin": (245, 140, 186),
}

PEOPLE = [
    ("Liriel", "Area52", "mage", "omw, just grabbing flasks"),
    ("Thorn", "Stormrage", "druid", "can you craft max rank bracers?"),
    ("Vesper", "MoonGuard", "warlock", "summon pls, still at the bank"),
    ("Kael", "Silvermoon", "paladin", "raid starts in 10, inv when ready"),
]


def cog(draw, cx, cy, radius, color):
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), outline=color, width=2)
    inner = radius // 2
    draw.ellipse((cx - inner, cy - inner, cx + inner, cy + inner), outline=color, width=2)
    for step in range(8):
        angle = step * math.pi / 4
        x1 = cx + math.cos(angle) * (radius - 1)
        y1 = cy + math.sin(angle) * (radius - 1)
        x2 = cx + math.cos(angle) * (radius + 5)
        y2 = cy + math.sin(angle) * (radius + 5)
        draw.line((x1, y1, x2, y2), fill=color, width=3)


def font(size, bold=False):
    name = "segoeuib.ttf" if bold else "segoeui.ttf"
    return ImageFont.truetype(str(Path(r"C:\Windows\Fonts") / name), size)


def icon(name, size):
    image = Image.open(MEDIA / "Classes" / ("%s.png" % name)).convert("RGBA")
    return image.resize((size, size), Image.Resampling.LANCZOS)


def logo(size):
    image = Image.open(MEDIA / "logo-ui.png").convert("RGBA")
    return image.resize((size, size), Image.Resampling.LANCZOS)


def paste(base, image, xy):
    base.alpha_composite(image, xy)


def rr(draw, box, radius, fill, outline=None, width=1):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def label(draw, xy, text, face, fill):
    draw.text(xy, text, font=face, fill=fill)


def chip(draw, box, text, face):
    rr(draw, box, 6, FIELD, (48, 60, 68, 255), 1)
    tw = draw.textlength(text, font=face)
    x = box[0] + (box[2] - box[0] - tw) / 2
    y = box[1] + 4
    label(draw, (x, y), text, face, TEXT)


def action_icons(image, draw, right, top, height):
    """Invite, guild invite and Who, left of the Pin chip. right = the Pin chip's left edge."""
    x = right - 8
    for file in ("who.tga", "guild.tga", "invite.tga"):
        box = (x - 30, top, x, top + height)
        rr(draw, box, 6, FIELD, (48, 60, 68, 255), 1)
        glyph = Image.open(MEDIA / "Actions" / file).convert("RGBA").resize((18, 18), Image.Resampling.LANCZOS)
        gx = box[0] + (30 - 18) // 2
        gy = box[1] + (height - 18) // 2
        paste(image, glyph, (gx, gy))
        x = box[0] - 4


def window_chrome(image, draw, box, title):
    rr(draw, box, 12, PANEL, EDGE, 2)
    x0, y0, x1, y1 = box
    mark = logo(36)
    paste(image, mark, (x0 + 12, y0 + 8))
    label(draw, (x0 + 56, y0 + 14), title, font(18, True), TEXT)
    label(draw, (x1 - 28, y0 + 10), "x", font(18), MUTED)
    return y0 + 52


def one_window():
    w, h = 1280, 640
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    rr(draw, (0, 0, w - 1, h - 1), 16, PANEL, EDGE, 3)
    paste(image, logo(44), (16, 12))
    label(draw, (70, 20), "Whisperwell", font(22, True), TEXT)
    label(draw, (w - 36, 16), "x", font(22), MUTED)

    left = 16
    top = 72
    list_w = 420
    rr(draw, (left, top, left + list_w, top + 36), 8, FIELD, (40, 52, 60, 255), 1)
    label(draw, (left + 12, top + 7), "Search", font(16), MUTED)

    row_y = top + 52
    for i, (name, realm, klass, preview) in enumerate(PEOPLE):
        box = (left, row_y, left + list_w, row_y + 64)
        if i == 0:
            rr(draw, box, 8, ROW)
            draw.rectangle((left, row_y + 8, left + 3, row_y + 56), fill=EDGE)
        paste(image, icon(klass, 36), (left + 12, row_y + 14))
        color = CLASS_RGB[klass]
        label(draw, (left + 58, row_y + 8), name, font(16, True), color)
        label(draw, (left + 58, row_y + 32), preview, font(14), MUTED)
        row_y += 72

    rr(draw, (left, h - 56, left + 150, h - 20), 8, FIELD, (40, 52, 60, 255), 1)
    label(draw, (left + 36, h - 50), "Clear all", font(15), TEXT)
    cog(draw, left + list_w - 18, h - 38, 8, GOLD)

    div = left + list_w + 18
    draw.rectangle((div, top, div + 2, h - 20), fill=GOLD)

    rx = div + 20
    paste(image, icon("mage", 32), (rx, top))
    label(draw, (rx + 42, top + 4), "Liriel", font(20, True), CLASS_RGB["mage"])
    chip(draw, (w - 250, top, w - 176, top + 28), "Pin", font(14))
    chip(draw, (w - 166, top, w - 86, top + 28), "Note", font(14))
    chip(draw, (w - 76, top, w - 16, top + 28), "Clear", font(14))
    action_icons(image, draw, w - 250, top, 28)

    lines = [
        ("6:27 PM", "Liriel", CLASS_RGB["mage"], "got room for a +10? need lust :)"),
        ("6:27 PM", "You", EDGE, "yep, one dps spot left"),
        ("6:28 PM", "Liriel", CLASS_RGB["mage"], "nice, what key is it?"),
        ("6:28 PM", "You", EDGE, "priory, sending inv now"),
        ("6:29 PM", "Liriel", CLASS_RGB["mage"], "give me a sec, at the ah"),
        ("6:31 PM", "Liriel", CLASS_RGB["mage"], "omw, just grabbing flasks"),
        ("6:31 PM", "You", EDGE, "all good, we have a stone"),
    ]
    small = font(15)
    y = top + 64
    for stamp, who, color, text in lines:
        label(draw, (rx, y), stamp, small, MUTED)
        label(draw, (rx + 78, y), who, small, color)
        gap = draw.textlength(who + " ", font=small)
        label(draw, (rx + 78 + gap, y), text, small, TEXT)
        y += 28

    rr(draw, (rx, h - 56, w - 16, h - 20), 8, FIELD, (40, 52, 60, 255), 1)
    label(draw, (rx + 12, h - 48), "Reply to Liriel", font(15), MUTED)
    return image


def separate_windows():
    w, h = 1280, 640
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)

    def whisper(box, name, realm, klass, lines):
        x0, y0, x1, y1 = box
        rr(draw, box, 14, PANEL, EDGE, 3)
        paste(image, logo(32), (x0 + 12, y0 + 8))
        title = "%s-%s" % (name, realm)
        label(draw, (x0 + 52, y0 + 12), title, font(18, True), TEXT)
        label(draw, (x1 - 28, y0 + 8), "x", font(18), MUTED)
        paste(image, icon(klass, 28), (x0 + 16, y0 + 56))
        label(draw, (x0 + 52, y0 + 58), title, font(16, True), CLASS_RGB[klass])
        chip(draw, (x1 - 216, y0 + 54, x1 - 150, y0 + 82), "Pin", font(14))
        chip(draw, (x1 - 142, y0 + 54, x1 - 70, y0 + 82), "Note", font(14))
        chip(draw, (x1 - 62, y0 + 54, x1 - 14, y0 + 82), "Clear", font(14))
        action_icons(image, draw, x1 - 216, y0 + 54, 28)
        small = font(14)
        y = y0 + 104
        for stamp, who, color, text in lines:
            label(draw, (x0 + 16, y), stamp, small, MUTED)
            label(draw, (x0 + 86, y), who, small, color)
            gap = draw.textlength(who + " ", font=small)
            label(draw, (x0 + 86 + gap, y), text, small, TEXT)
            y += 26
        rr(draw, (x0 + 14, y1 - 52, x1 - 14, y1 - 16), 8, FIELD, (40, 52, 60, 255), 1)
        label(draw, (x0 + 26, y1 - 44), "Reply to " + name, font(14), MUTED)

    whisper(
        (0, 0, 626, 639),
        "Liriel",
        "Area52",
        "mage",
        [
            ("6:27 PM", "Liriel", CLASS_RGB["mage"], "got room for a +10? need lust"),
            ("6:27 PM", "You", EDGE, "yep, one dps spot left"),
            ("6:28 PM", "Liriel", CLASS_RGB["mage"], "nice, what key is it?"),
            ("6:28 PM", "You", EDGE, "priory, sending inv now"),
            ("6:31 PM", "Liriel", CLASS_RGB["mage"], "omw, just grabbing flasks"),
        ],
    )
    whisper(
        (654, 0, 1279, 639),
        "Kael",
        "Silvermoon",
        "paladin",
        [
            ("6:29 PM", "Kael", CLASS_RGB["paladin"], "raid starts in 10, inv when ready"),
            ("6:29 PM", "You", EDGE, "finishing a key, be right there"),
            ("6:30 PM", "Kael", CLASS_RGB["paladin"], "no rush, still filling healer"),
            ("6:30 PM", "You", EDGE, "cool, I can swap if needed"),
        ],
    )
    return image


def strip():
    size = 104
    gap = 14
    tiles = [
        ("logo", 5, EDGE),
        ("mage", 2, CLASS_RGB["mage"]),
        ("druid", None, None),
        ("warlock", None, None),
        ("paladin", 1, CLASS_RGB["paladin"]),
    ]
    w = size + 24
    h = 12 + len(tiles) * (size + gap)
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    y = 8
    x = (w - size) // 2
    for kind, count, color in tiles:
        rr(draw, (x, y, x + size, y + size), 12, (20, 20, 23, 242), EDGE, 2)
        if kind == "logo":
            paste(image, logo(size - 10), (x + 5, y + 5))
        else:
            paste(image, icon(kind, size - 18), (x + 9, y + 9))
        if count:
            face = font(22, True)
            text = str(count)
            tw = draw.textlength(text, font=face)
            tx = x + size - 8 - tw
            ty = y + size - 30
            draw.rectangle((tx - 3, ty, tx + tw + 3, ty + 24), fill=(8, 8, 10, 180))
            label(draw, (tx, ty), text, face, color)
        y += size + gap
    return image


def byte(channel):
    return int(round(channel * 255))


def solid(color):
    return (byte(color[0]), byte(color[1]), byte(color[2]), 255)


THEMES = [
    ("blizzard", "BLIZZARD", False, False),
    ("elvui", "ELVUI", False, True),
    ("ellesmere", "ELLESMERE", True, True),
    ("gw2", "GW2", False, True),
    ("w2ui", "W2UI", False, True),
    ("realui", "REALUI", False, True),
    ("minimal", "MINIMAL", False, True),
]

PALETTES = {
    "BLIZZARD": {
        "bg": (0.09, 0.08, 0.07), "panel": (0.13, 0.12, 0.10), "card": (0.17, 0.155, 0.13),
        "border": (0.45, 0.36, 0.22), "accent": (1, 0.82, 0), "text": (1, 1, 1), "muted": (0.5, 0.5, 0.5),
    },
    "ELVUI": {
        "bg": (0.025, 0.025, 0.025), "panel": (0.045, 0.045, 0.045), "card": (0.065, 0.065, 0.065),
        "border": (0.42, 0.42, 0.42), "accent": (0.25, 0.75, 0.70), "text": (0.9, 0.9, 0.9), "muted": (0.58, 0.58, 0.58),
    },
    "ELLESMERE": {
        "bg": (0.02, 0.025, 0.035), "panel": (0.035, 0.045, 0.06), "card": (0.055, 0.07, 0.09),
        "border": (0.12, 0.2, 0.25), "accent": (0.32, 0.82, 0.72), "text": (0.9, 0.94, 0.96), "muted": (0.56, 0.62, 0.66),
    },
    "GW2": {
        "bg": (0.07, 0.05, 0.03), "panel": (0.11, 0.08, 0.05), "card": (0.15, 0.11, 0.07),
        "border": (0.45, 0.35, 0.22), "accent": (1, 0.93, 0.73), "text": (0.95, 0.92, 0.85), "muted": (0.62, 0.55, 0.45),
    },
    "W2UI": {
        "bg": (0.04, 0.05, 0.07), "panel": (0.08, 0.10, 0.14), "card": (0.10, 0.12, 0.17),
        "border": (0.20, 0.24, 0.31), "accent": (1, 0.68, 0.22), "text": (0.93, 0.95, 0.98), "muted": (0.57, 0.63, 0.73),
    },
    "REALUI": {
        "bg": (0.04, 0.04, 0.05), "panel": (0.07, 0.07, 0.08), "card": (0.10, 0.10, 0.11),
        "border": (0.40, 0.40, 0.42), "accent": (0.24, 0.57, 1), "text": (0.9, 0.9, 0.92), "muted": (0.55, 0.55, 0.58),
    },
    "MINIMAL": {
        "bg": (0.018, 0.02, 0.024), "panel": (0.028, 0.03, 0.035), "card": (0.04, 0.043, 0.05),
        "border": (0.12, 0.13, 0.15), "accent": (0.55, 0.65, 0.75), "text": (0.9, 0.9, 0.92), "muted": (0.55, 0.58, 0.62),
    },
}


def theme_window(key):
    palette = PALETTES[key]
    rounded = key == "ELLESMERE"
    accent_bar = key != "BLIZZARD"
    bg = solid(palette["bg"])
    panel = solid(palette["panel"])
    card = solid(palette["card"])
    border = solid(palette["border"])
    accent = solid(palette["accent"])
    text = solid(palette["text"])
    muted = solid(palette["muted"])
    title = text if key == "ELLESMERE" else accent
    radius = 12 if rounded else 0
    w, h = 720, 460
    image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    rr(draw, (0, 0, w - 1, h - 1), radius, bg, border, 3)
    if key == "BLIZZARD":
        rr(draw, (5, 5, w - 6, h - 6), 0, None, accent, 1)
    if accent_bar:
        draw.rectangle((16, 6, w - 16, 9), fill=accent)
    paste(image, logo(28), (14, 16))
    label(draw, (50, 18), "Whisperwell", font(18, True), title)
    label(draw, (w - 28, 14), "x", font(18), muted)

    rr(draw, (14, 56, 250, 86), 6 if rounded else 2, panel, border, 1)
    label(draw, (24, 60), "Search", font(14), muted)

    rows = PEOPLE[:3]
    y = 98
    for index, (name, _realm, klass, preview) in enumerate(rows):
        box = (14, y, 250, y + 52)
        if index == 0:
            rr(draw, box, 6 if rounded else 2, card)
            draw.rectangle((14, y + 8, 17, y + 44), fill=accent)
        paste(image, icon(klass, 28), (24, y + 12))
        label(draw, (60, y + 6), name, font(14, True), CLASS_RGB[klass])
        label(draw, (60, y + 26), preview, font(12), muted)
        y += 58

    draw.rectangle((266, 56, 268, h - 18), fill=border)
    paste(image, icon("mage", 26), (284, 56))
    label(draw, (318, 58), "Liriel", font(16, True), CLASS_RGB["mage"])
    lines = [
        ("6:27 PM", "Liriel", CLASS_RGB["mage"], "got room for a +10? need lust"),
        ("6:28 PM", "You", accent, "yep, sending inv now"),
        ("6:31 PM", "Liriel", CLASS_RGB["mage"], "omw, just grabbing flasks"),
    ]
    small = font(13)
    y = 100
    for stamp, who, color, body in lines:
        label(draw, (284, y), stamp, small, muted)
        label(draw, (352, y), who, small, color)
        gap = draw.textlength(who + " ", font=small)
        label(draw, (352 + gap, y), body, small, text)
        y += 24
    rr(draw, (284, h - 52, w - 16, h - 16), 6 if rounded else 2, panel, border, 1)
    label(draw, (296, h - 44), "Reply to Liriel", font(13), muted)
    return image


def debug_window():
    w, h = 760, 360
    image = Image.new("RGBA", (w, h), (10, 14, 21, 255))
    draw = ImageDraw.Draw(image, "RGBA")
    p = PALETTES["ELLESMERE"]
    bg, panel, border, text, muted, accent = solid(p["bg"]), solid(p["panel"]), solid(p["border"]), solid(p["text"]), solid(p["muted"]), solid(p["accent"])
    # Centered Ellesmere-styled WhisperwellDebug dialog
    dx, dy, dw, dh = 46, 34, w - 92, h - 68
    rr(draw, (dx, dy, dx + dw, dy + dh), 8, bg, accent, 2)
    draw.rectangle((dx + 1, dy + 1, dx + dw - 1, dy + 3), fill=accent)
    label(draw, (dx + 18, dy + 16), "Whisperwell Debug", font(18, True), text)
    label(draw, (dx + dw - 208, dy + 20), "Press Ctrl+C to copy", font(13), muted)
    # Inner EditBox panel with highlighted sample output
    ex, ey, ew, eh = dx + 16, dy + 50, dw - 32, dh - 104
    rr(draw, (ex, ey, ex + ew, ey + eh), 6, panel, border, 1)
    sample = [
        ("Whisperwell 1.0 | WoW 12.1.7 (120107) | Forever=false", text),
        ("AddOns: EllesmereUI=true EllesmereUIChat=true EUIStandaloneChat=false", text),
        ("Host=EllesmereUI ChatReady=true ChatFrame1=true", text),
        ("Init: skin=true options=true unlock=true", text),
        ("Look: theme=ELLESMERE look=AUTO mode=one fade=false", text),
        ("Convos=4 Errors=1", (255, 196, 94)),
        ("  RegisterSkin: attempt to call field 'OnLooksChanged' (a nil value)", (255, 118, 118)),
    ]
    mono = font(13)
    y = ey + 14
    for line, color in sample:
        draw.rectangle((ex + 10, y - 2, ex + ew - 10, y + 18), fill=(12, 210, 159, 28))
        label(draw, (ex + 14, y), line, mono, color)
        y += 23
    # Close button
    bx, by, bw, bh = dx + dw - 104, dy + dh - 40, 88, 28
    rr(draw, (bx, by, bx + bw, by + bh), 6, panel, accent, 1)
    label(draw, (bx + 25, by + 6), "Close", font(14, True), accent)
    return image


def main():
    SITE.mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    images = {
        "one-window.png": one_window(),
        "separate-windows.png": separate_windows(),
        "strip.png": strip(),
        "debug.png": debug_window(),
    }
    for slug, key, _rounded, _bar in THEMES:
        images["theme-%s.png" % slug] = theme_window(key)
    for name, image in images.items():
        image.save(SITE / name)
        image.save(SHOTS / name)
        print(name, image.size)


if __name__ == "__main__":
    main()
