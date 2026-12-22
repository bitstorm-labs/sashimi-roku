"""Draws the player's transport icons (images/osd_ic_*.png), the scrubber's
capsule (images/scrub_capsule.9.png) and the dim under the transport
(images/player_scrim_bottom.png). White on transparent, so the player tints
them with blendColor (dark on the focused white circle).

    uv run --with pillow python scripts/make-player-icons.py
"""
import math
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "images")
S = 4            # supersample factor
N = 48           # final icon size
W = (255, 255, 255, 255)


def canvas():
    im = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def p(v):
    return v * S


def save(im, name):
    im.resize((N, N), Image.LANCZOS).save(os.path.join(OUT, name))


def play():
    im, d = canvas()
    d.polygon([(p(15), p(10)), (p(15), p(38)), (p(38), p(24))], fill=W)
    save(im, "osd_ic_play.png")


def pause():
    im, d = canvas()
    d.rounded_rectangle((p(13), p(11), p(20), p(37)), p(2), fill=W)
    d.rounded_rectangle((p(28), p(11), p(35), p(37)), p(2), fill=W)
    save(im, "osd_ic_pause.png")


def skip_to(name, flip):
    """Two triangles against a bar: next episode, or mirrored, previous."""
    im, d = canvas()
    for x in (8, 22):
        d.polygon([(p(x), p(9)), (p(x), p(39)), (p(x + 15), p(24))], fill=W)
    d.rounded_rectangle((p(37), p(9), p(41), p(39)), p(1), fill=W)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    save(im, name)


def next_episode():
    skip_to("osd_ic_next.png", False)


def previous_episode():
    skip_to("osd_ic_previous.png", True)


def episodes():
    """A stack of cards, the front one with a play mark cut out of it."""
    im, d = canvas()
    d.rounded_rectangle((p(12), p(6), p(36), p(10)), p(2), fill=W)
    d.rounded_rectangle((p(8), p(13), p(40), p(17)), p(2), fill=W)
    d.rounded_rectangle((p(4), p(20), p(44), p(42)), p(4), fill=W)
    d.polygon([(p(20), p(25)), (p(20), p(37)), (p(30), p(31))], fill=(0, 0, 0, 0))
    save(im, "osd_ic_episodes.png")


def restart():
    im, d = canvas()
    d.arc((p(10), p(10), p(38), p(38)), 215, 505, fill=W, width=p(4))
    # arrow head at the arc's open end (upper left)
    d.polygon([(p(6), p(9)), (p(18), p(10)), (p(9), p(20))], fill=W)
    save(im, "osd_ic_restart.png")


def subs():
    im, d = canvas()
    d.rounded_rectangle((p(6), p(11), p(42), p(37)), p(5), outline=W, width=p(3))
    d.rounded_rectangle((p(12), p(27), p(22), p(30)), p(1), fill=W)
    d.rounded_rectangle((p(25), p(27), p(36), p(30)), p(1), fill=W)
    d.rounded_rectangle((p(12), p(20), p(30), p(23)), p(1), fill=W)
    save(im, "osd_ic_subs.png")


def audio():
    im, d = canvas()
    for i, h in enumerate([10, 20, 30, 18, 8]):
        x = 10 + i * 7
        d.rounded_rectangle((p(x), p(24 - h / 2), p(x + 3.5), p(24 + h / 2)), p(1.75), fill=W)
    save(im, "osd_ic_audio.png")


def chapters():
    im, d = canvas()
    for i in range(3):
        y = 13 + i * 11
        d.ellipse((p(7), p(y - 3), p(13), p(y + 3)), fill=W)
        d.rounded_rectangle((p(18), p(y - 1.5), p(41), p(y + 1.5)), p(1.5), fill=W)
    save(im, "osd_ic_chapters.png")


def quality():
    im, d = canvas()
    d.arc((p(6), p(10), p(42), p(46)), 180, 360, fill=W, width=p(4))
    a = math.radians(-50)
    cx, cy = 24, 28
    d.line((p(cx), p(cy), p(cx + 13 * math.cos(a)), p(cy + 13 * math.sin(a))), fill=W, width=p(4))
    d.ellipse((p(cx - 3.5), p(cy - 3.5), p(cx + 3.5), p(cy + 3.5)), fill=W)
    save(im, "osd_ic_quality.png")


def view_mode():
    im, d = canvas()
    d.rounded_rectangle((p(5), p(11), p(43), p(37)), p(4), outline=W, width=p(3))
    d.polygon([(p(11), p(16)), (p(21), p(16)), (p(11), p(25))], fill=W)
    d.polygon([(p(37), p(32)), (p(27), p(32)), (p(37), p(23))], fill=W)
    save(im, "osd_ic_viewmode.png")


def scrub_capsule():
    """A 10px-high white capsule as a 9-patch: 1px guide border, the middle
    column stretches, so any width >= 10 keeps round ends."""
    h, r = 10, 5
    big = Image.new("RGBA", (12 * S, h * S), (0, 0, 0, 0))
    ImageDraw.Draw(big).rounded_rectangle((0, 0, 12 * S - 1, h * S - 1), r * S, fill=W)
    body = big.resize((12, h), Image.LANCZOS)
    out = Image.new("RGBA", (14, h + 2), (0, 0, 0, 0))
    out.paste(body, (1, 1))
    black = (0, 0, 0, 255)
    for x in (6, 7):
        out.putpixel((x, 0), black)
    for y in (5, 6):
        out.putpixel((0, y), black)
    out.save(os.path.join(OUT, "scrub_capsule.9.png"))


def scrim_bottom():
    """The dim under the transport (as tvOS darkens below its transport bar):
    440px tall from y 640, clear at its top, ~60% black behind the buttons
    (~240px down) and 85% at the screen's bottom edge. Eased so it has no
    visible start line."""
    h = 440
    im = Image.new("RGBA", (8, h), (0, 0, 0, 0))
    for y in range(h):
        t = y / (h - 1)
        ease = t * t * (3 - 2 * t)          # smoothstep
        a = int(255 * 0.85 * min(1.0, (0.5 * t + 0.5 * ease) ** 0.6))
        for x in range(8):
            im.putpixel((x, y), (0, 0, 0, a))
    im.save(os.path.join(OUT, "player_scrim_bottom.png"))

for f in (play, pause, previous_episode, next_episode, episodes, restart, subs, audio, chapters, quality, view_mode, scrub_capsule, scrim_bottom):
    f()
print("ok")
