from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math, os, sys
import numpy as np

output = sys.argv[1] if len(sys.argv) > 1 else "build/cab-work"
os.makedirs(output, exist_ok=True)
os.chdir(output)
rng = np.random.default_rng(68)
n = 256
y, x = np.mgrid[:n, :n]


def random_field(bins):
    a = rng.integers(0, 255, (bins, bins), dtype=np.uint8)
    a = np.tile(a, (3, 3))
    b = np.array(
        Image.fromarray(a).resize((n * 3, n * 3), Image.Resampling.BICUBIC), dtype=float
    )[n : 2 * n, n : 2 * n]
    return b / 255 - 0.5


broad = random_field(6)
fine = random_field(37)
grain = rng.random((n, n)) - 0.5
mottle = random_field(14)
for name, rgb, k, pattern in [
    ("headliner", (95, 82, 68), (0.12, 0.24, 0.12), "felt"),
    ("dash", (66, 59, 50), (0.21, 0.13, 0.16), "plastic"),
    ("vinyl", (71, 46, 35), (0.17, 0.21, 0.13), "leather"),
    ("cloth", (90, 62, 49), (0.2, 0.22, 0.16), "felt"),
    ("rubber", (43, 42, 39), (0.22, 0.13, 0.12), "groove"),
    ("paint", (68, 74, 71), (0.23, 0.14, 0.13), "paint"),
    ("wood", (96, 55, 38), (0.33, 0.24, 0.1), "wood"),
]:
    f = 1 + broad * k[0] + fine * k[1] + grain * k[2]
    if pattern == "felt":
        f += (
            0.042 * np.sin(x * math.pi)
            + 0.08 * ((x + y) % 4 == 0)
            - 0.065 * ((x - y) % 4 == 0)
        )
    if pattern == "leather":
        f += 0.045 * np.sin(5.0 * x + 9.0 * mottle) + 0.055 * np.sin(
            5.0 * y + 7.0 * mottle
        )
    if pattern == "groove":
        f -= 0.11 * ((x % 12) < 2) + 0.07 * ((y % 12) < 2)
    if pattern == "wood":
        stretched = (
            np.array(
                Image.fromarray(rng.integers(0, 255, (128, 5), dtype=np.uint8)).resize(
                    (n, n), Image.Resampling.BICUBIC
                ),
                dtype=float,
            )
            / 255
            - 0.5
        )
        f += 0.19 * np.sin(2 * np.pi * y / 13 + 9 * stretched) + 0.16 * stretched
    if pattern == "paint":
        f += 0.18 * mottle - 0.17 * (broad + fine > 0.55)
    a = np.clip(np.array(rgb)[None, None, :] * f[:, :, None], 0, 255).astype(np.uint8)
    Image.fromarray(a).save(name + ".png")

fonts = "/usr/share/fonts/truetype/dejavu/"


def font(size, kind="Mono"):
    return ImageFont.truetype(fonts + "DejaVuSans" + kind + ".ttf", size)


def centered(d, loc, value, fill, size=17, kind="Mono"):
    d.text(loc, value, fill=fill, font=font(size, kind), anchor="mm")


photo = np.clip(15 + grain * 8 + broad * 14, 0, 255).astype(np.uint8)
dial_base = np.stack([photo, photo - 1, photo - 2], axis=-1)
hot = (217, 180, 113)
pale = (228, 200, 149)


def gauge(name, nums, unit, main=True):
    im = Image.fromarray(dial_base.copy(), "RGB")
    d = ImageDraw.Draw(im)
    d.ellipse((6, 6, 250, 250), outline=(48, 39, 31), width=3)
    d.ellipse((11, 11, 245, 245), outline=(91, 64, 37), width=2)
    for i in range(49 if main else 25):
        count = 49 if main else 25
        a = math.radians(225 - 270 * i / (count - 1))
        end = (128 + 111 * math.cos(a), 128 - 111 * math.sin(a))
        inner = 96 if i % (6 if main else 4) == 0 else (104 if i % 2 == 0 else 107)
        start = (128 + inner * math.cos(a), 128 - inner * math.sin(a))
        d.line(
            [start, end],
            fill=hot if i % 2 == 0 else (171, 143, 92),
            width=3 if inner == 96 else 2,
        )
    for i, label in enumerate(nums):
        a = math.radians(225 - 270 * i / (len(nums) - 1))
        centered(
            d,
            (128 + 77 * math.cos(a), 128 - 77 * math.sin(a)),
            str(label),
            pale,
            17 if main else 25,
        )
    centered(d, (128, 172), unit, (160, 127, 82), 16 if main else 24)
    if main:
        d.rounded_rectangle(
            (83, 194, 173, 219), 3, fill=(29, 26, 20), outline=(62, 48, 35)
        )
        centered(d, (128, 206), "198 406" if name == "speed" else "DIESEL", hot, 13)
    d.ellipse((119, 119, 137, 137), fill=(47, 36, 29), outline=(92, 68, 44), width=2)
    im.save(name + ".png")


gauge("speed", list(range(0, 121, 20)), "KM/H")
gauge("rpm", list(range(0, 7)), "RPM ×1000")
gauge("fuel", ["E", "¼", "½", "¾", "F"], "FUEL", False)
# The originally authored text on the truck's metal switch plate and door tag.
im = Image.new("RGB", (512, 120), (35, 31, 26))
d = ImageDraw.Draw(im)
d.rounded_rectangle(
    (3, 3, 509, 117), 8, fill=(45, 40, 32), outline=(125, 109, 80), width=2
)
d.line((16, 47, 496, 47), fill=(89, 70, 45), width=2)
for x, s in [(76, "IGNITION"), (255, "LIGHTS"), (420, "WIPERS")]:
    centered(d, (x, 28), s, (220, 197, 146), 22)
im.save("switch_panel.png")
im = Image.new("RGB", (240, 98), (106, 83, 53))
d = ImageDraw.Draw(im)
d.rounded_rectangle(
    (3, 3, 236, 94), 5, fill=(96, 75, 48), outline=(180, 150, 92), width=2
)
centered(d, (120, 26), "NIGHT HAUL", (235, 205, 140), 22)
centered(d, (120, 63), "FLEET UNIT 064", (211, 183, 130), 18)
im.save("badge.png")
im = Image.new("RGB", (380, 248), (83, 73, 54))
d = ImageDraw.Draw(im)
d.rectangle((10, 9, 369, 239), fill=(135, 120, 89), outline=(46, 38, 27), width=3)
d.line((25, 57, 353, 57), fill=(88, 67, 37), width=2)
centered(d, (185, 34), "COUNTY ROAD 06", (60, 46, 29), 21)
for i, s in enumerate(
    (
        "FLEET   /   064",
        "CARGO   /   SEALED",
        "DELIVER BEFORE 03:00",
        "CH. 19  /  DISPATCH",
    )
):
    d.text((36, 72 + 36 * i), s, fill=(68, 51, 32), font=font(18))
im.save("permit.png")
