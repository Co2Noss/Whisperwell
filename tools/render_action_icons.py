"""Draws the chat header action icons (invite, guild invite, who) as 32x32 TGA files.

Run from the repo root:  python tools/render_action_icons.py
Writes Whisperwell/Media/Actions/*.tga and a preview PNG in the temp folder.
"""
import os
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Whisperwell" / "Media" / "Actions"
SIZE = 32
SCALE = 8  # draw large, then shrink for smooth edges
WHITE = (255, 255, 255, 255)


def finish(image):
    return image.resize((SIZE, SIZE), Image.LANCZOS)


def person(draw, cx, top, scale):
    head_r = 4.2 * scale
    draw.ellipse((cx - head_r, top, cx + head_r, top + 2 * head_r), fill=WHITE)
    body_top = top + 2 * head_r + 1.2 * scale
    draw.pieslice(
        (cx - 7.6 * scale, body_top, cx + 7.6 * scale, body_top + 15 * scale),
        180, 360, fill=WHITE,
    )


def invite_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    person(draw, 13 * s, 3 * s, s)
    # plus sign, bottom right
    px, py, arm, w = 25 * s, 22 * s, 5 * s, 2.4 * s
    draw.rectangle((px - arm, py - w, px + arm, py + w), fill=WHITE)
    draw.rectangle((px - w, py - arm, px + w, py + arm), fill=WHITE)
    return finish(img)


def guild_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    # shield
    pts = [
        (16 * s, 2 * s),
        (27 * s, 6 * s),
        (27 * s, 15 * s),
        (16 * s, 30 * s),
        (5 * s, 15 * s),
        (5 * s, 6 * s),
    ]
    draw.polygon(pts, fill=WHITE)
    # crown cut-out in the middle
    crown = [
        (9.5 * s, 18 * s),
        (10.5 * s, 11 * s),
        (13.5 * s, 14.5 * s),
        (16 * s, 10 * s),
        (18.5 * s, 14.5 * s),
        (21.5 * s, 11 * s),
        (22.5 * s, 18 * s),
    ]
    draw.polygon(crown, fill=(0, 0, 0, 0))
    draw.rectangle((9.5 * s, 19.5 * s, 22.5 * s, 21.5 * s), fill=(0, 0, 0, 0))
    return finish(img)


def who_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    cx, cy, r = 13 * s, 13 * s, 8.5 * s
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), outline=WHITE, width=int(2.6 * s))
    # handle
    draw.line((cx + r * 0.72, cy + r * 0.72, 28 * s, 28 * s), fill=WHITE, width=int(3.6 * s))
    return finish(img)


def copy_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    w = int(2.4 * s)
    # back page, top left
    draw.rounded_rectangle((4 * s, 3 * s, 21 * s, 23 * s), radius=2 * s, outline=WHITE, width=w)
    # front page, bottom right, with a solid backing so the back page lines stop behind it
    draw.rounded_rectangle((10 * s, 9 * s, 28 * s, 29 * s), radius=2 * s, fill=(0, 0, 0, 0))
    draw.rounded_rectangle((10 * s, 9 * s, 28 * s, 29 * s), radius=2 * s, outline=WHITE, width=w)
    return finish(img)


def pin_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    # top cap
    draw.rounded_rectangle((9 * s, 3 * s, 23 * s, 7.5 * s), radius=2 * s, fill=WHITE)
    # body
    draw.rectangle((11.5 * s, 7 * s, 20.5 * s, 15.5 * s), fill=WHITE)
    # collar
    draw.rounded_rectangle((7 * s, 15 * s, 25 * s, 19.5 * s), radius=2 * s, fill=WHITE)
    # needle
    draw.polygon([(14 * s, 19.5 * s), (18 * s, 19.5 * s), (16 * s, 29.5 * s)], fill=WHITE)
    return finish(img)


def note_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    w = int(2.4 * s)
    draw.rounded_rectangle((5 * s, 3 * s, 27 * s, 29 * s), radius=2.5 * s, outline=WHITE, width=w)
    # three short text lines
    draw.rectangle((10 * s, 10 * s, 22 * s, 12.2 * s), fill=WHITE)
    draw.rectangle((10 * s, 15 * s, 22 * s, 17.2 * s), fill=WHITE)
    draw.rectangle((10 * s, 20 * s, 18 * s, 22.2 * s), fill=WHITE)
    return finish(img)


def clear_icon():
    img = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    s = SCALE
    # lid handle
    draw.rounded_rectangle((12 * s, 3 * s, 20 * s, 6.5 * s), radius=1.5 * s, fill=WHITE)
    # lid bar
    draw.rounded_rectangle((5 * s, 6.5 * s, 27 * s, 9.8 * s), radius=1.5 * s, fill=WHITE)
    # bin
    draw.polygon([(7.5 * s, 11.5 * s), (24.5 * s, 11.5 * s), (22.5 * s, 29 * s), (9.5 * s, 29 * s)], fill=WHITE)
    # cut-out slats
    draw.rectangle((12.5 * s, 14.5 * s, 14.5 * s, 26 * s), fill=(0, 0, 0, 0))
    draw.rectangle((17.5 * s, 14.5 * s, 19.5 * s, 26 * s), fill=(0, 0, 0, 0))
    return finish(img)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    icons = {
        "invite": invite_icon(),
        "guild": guild_icon(),
        "who": who_icon(),
        "copy": copy_icon(),
        "pin": pin_icon(),
        "note": note_icon(),
        "clear": clear_icon(),
    }
    for name, image in icons.items():
        path = OUT / (name + ".tga")
        image.save(path)
        print(path.relative_to(ROOT), image.size)

    # Preview sheet on a dark background, for checking by eye.
    sheet = Image.new("RGBA", (len(icons) * 116 + 20, 136), (12, 14, 18, 255))
    for i, image in enumerate(icons.values()):
        big = image.resize((96, 96), Image.NEAREST)
        sheet.alpha_composite(big, (20 + i * 116, 20))
    preview = Path(tempfile.gettempdir()) / "whisperwell_action_icons.png"
    sheet.save(preview)
    print("preview:", preview)


if __name__ == "__main__":
    main()
