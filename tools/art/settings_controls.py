"""Draws the switch, the round knob and the slider bars of the UI kit (settings, 31/12).
python3 tools/art/settings_controls.py   # from the repository root"""
from PIL import Image

OUT = "assets/sprites/ui/kit/%s.png"
INK, WOOD, WOOD_LIGHT = (26, 16, 16), (122, 80, 48), (176, 122, 72)
DARK, DARK_TOP = (44, 30, 28), (30, 20, 20)
GREEN, GREEN_TOP, GREEN_LOW = (104, 168, 80), (76, 132, 66), (146, 204, 104)
CREAM, CREAM_LOW, WHITE = (250, 226, 170), (222, 172, 100), (255, 246, 220)
GREY, GREY_LOW, GREY_TOP = (128, 104, 92), (96, 76, 70), (156, 130, 114)
FLAME, FLAME_CORE = (232, 112, 48), (255, 206, 92)
MOON = (76, 58, 56)


def pill(image, x, y, w, h, shade):
    """`shade(row, column, depth)`: the colour at `depth` pixels from the edge."""
    r = h / 2.0
    for j in range(h):
        for i in range(w):
            cx = min(max(i + 0.5, r), w - r)
            d = r - ((i + 0.5 - cx) ** 2 + (j + 0.5 - r) ** 2) ** 0.5
            if d > 0.0:
                image.putpixel((x + i, y + j), shade(j, i, d) + (255,))


def stamp(image, x, y, rows, colours):
    for j, row in enumerate(rows):
        for i, char in enumerate(row):
            if char in colours:
                image.putpixel((x + i, y + j), colours[char] + (255,))


def ball(image, x, y, size, base, low, top):
    pill(image, x, y, size, size, lambda j, i, d: INK if d < 1.0 else
         top if j < 3 or (j < 5 and i < 5) else low if j > size - 5 else base)


def save(image, name):
    image.resize((image.width * 2, image.height * 2), 0).save(OUT % name)


def switch(on):
    image = Image.new("RGBA", (28, 16))
    base, top, low = (GREEN, GREEN_TOP, GREEN_LOW) if on else (DARK, DARK_TOP, DARK)
    pill(image, 0, 1, 28, 14, lambda j, i, d: INK if d < 1.0 else
         (WOOD_LIGHT if j < 6 else WOOD) if d < 2.0 else
         INK if d < 2.8 else top if j < 5 else low if j > 9 and on else base)
    if on:
        ball(image, 12, 0, 16, CREAM, CREAM_LOW, WHITE)
        stamp(image, 17, 3, ["..f...", "..ff..", ".fff..", ".fcff.", "ffccff", "fccccf", ".fccf."],
              {"f": FLAME, "c": FLAME_CORE})
    else:
        ball(image, 0, 0, 16, GREY, GREY_LOW, GREY_TOP)
        stamp(image, 5, 4, ["..mm..", ".mm...", "mmm...", "mmm..m", ".mmmmm", "..mmm."], {"m": MOON})
    save(image, "switch_on" if on else "switch_off")


def knob():
    image = Image.new("RGBA", (15, 15))
    ball(image, 0, 0, 15, CREAM, CREAM_LOW, WHITE)
    stamp(image, 5, 5, [".aaa.", "abbba", "abbba", "abbba", ".aaa."],
          {"a": CREAM_LOW, "b": FLAME_CORE})
    save(image, "knob")


def bars():
    for name, base, top, low in [("slider_back", DARK, DARK_TOP, DARK),
                                 ("slider_fill", (232, 163, 61), (255, 206, 110), (190, 116, 44))]:
        image = Image.new("RGBA", (16, 8))
        pill(image, 0, 0, 16, 8, lambda j, i, d: INK if d < 1.0 else
             WOOD if d < 1.9 and name == "slider_back" else
             top if j < 3 else low if j > 5 else base)
        save(image, name)


for state in (True, False):
    switch(state)
knob()
bars()
