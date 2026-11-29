from io import BytesIO
from pathlib import Path
from urllib.request import urlretrieve
from zipfile import ZipFile
from PIL import Image, ImageDraw, ImageFont
import math, os, sys
import numpy as np

output = sys.argv[1] if len(sys.argv) > 1 else "build/cab-work"
sources = Path(sys.argv[2] if len(sys.argv) > 2 else "build/cab-sources").resolve()
sources.mkdir(parents=True, exist_ok=True)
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


def scanned_maps(asset):
    archive = sources / (asset + ".zip")
    stem = asset + "_1K-JPG"
    if not archive.exists():
        urlretrieve("https://ambientcg.com/get?file=" + stem + ".zip", archive)
    with ZipFile(archive) as bundle:
        return [
            Image.open(BytesIO(bundle.read(stem + "_" + channel + ".jpg")))
            .convert(mode)
            .resize((n, n), Image.Resampling.LANCZOS)
            for channel, mode in [("Color", "L"), ("NormalGL", "RGB"), ("Roughness", "L")]
        ]


for asset, surfaces in [
    ("Fabric030", [("headliner", (136, 121, 109), 0.85), ("cloth", (106, 53, 47), 0.75)]),
    ("Plastic001", [("dash", (99, 95, 83), 0.65), ("insert", (57, 63, 62), 0.55)]),
    ("Leather001", [("vinyl", (102, 58, 45), 0.58), ("rubber", (57, 53, 47), 0.80)]),
    ("Metal032", [("paint", (89, 101, 104), 0.58)]),
]:
    color, normal, rough = (np.asarray(image, dtype=float) for image in scanned_maps(asset))
    contrast = np.clip((color - np.mean(color)) / 120.0, -0.34, 0.34)
    for name, tint, roughness in surfaces:
        patina = 1.0 + contrast + 0.20 * broad + 0.16 * fine
        if name == "cloth":
            patina += 0.13 * ((x + 3 * y) % 32 > 25) - 0.12 * ((x + 3 * y) % 16 < 2)
        color_map = np.clip(np.asarray(tint) * patina[:, :, None], 0, 255)
        Image.fromarray(color_map.astype(np.uint8)).save(name + ".png")
        strength = 0.44 if name in ("dash", "insert", "rubber") else 0.58
        normal_map = np.asarray([128.0, 128.0, 255.0]) + strength * (
            normal - np.asarray([128.0, 128.0, 255.0])
        )
        Image.fromarray(normal_map.astype(np.uint8)).save(name + "_normal.png")
        rough_map = np.clip(255 * roughness + 0.50 * (rough - np.mean(rough)), 0, 255)
        Image.fromarray(rough_map.astype(np.uint8)).save(name + "_rough.png")

fonts = "/usr/share/fonts/truetype/dejavu/"


def font(size, kind="Mono"):
    return ImageFont.truetype(fonts + "DejaVuSans" + kind + ".ttf", size)


def centered(d, loc, value, fill, size=17, kind="Mono"):
    d.text(loc, value, fill=fill, font=font(size, kind), anchor="mm")


photo = np.clip(14 + grain * 7 + broad * 10, 0, 255).astype(np.uint8)
dial_base = np.stack([photo - 3, photo + 2, photo + 1], axis=-1)
hot = (252, 204, 123)
pale = (255, 226, 177)


def gauge(name, nums, unit, main=True):
    im = Image.fromarray(dial_base.copy(), "RGB")
    d = ImageDraw.Draw(im)
    d.ellipse((6, 6, 250, 250), outline=(48, 39, 31), width=3)
    d.ellipse((11, 11, 245, 245), outline=(105, 90, 68), width=2)
    if name in ("rpm", "temperature"):
        d.arc((16, 16, 240, 240), 14, 45, fill=(237, 105, 61), width=7)
    for i in range(49 if main else 25):
        count = 49 if main else 25
        a = math.radians(225 - 270 * i / (count - 1))
        end = (128 + 111 * math.cos(a), 128 - 111 * math.sin(a))
        inner = 96 if i % (6 if main else 4) == 0 else (104 if i % 2 == 0 else 107)
        start = (128 + inner * math.cos(a), 128 - inner * math.sin(a))
        d.line(
            [start, end],
            fill=hot if i % 2 == 0 else (196, 171, 124),
            width=(5 if main else 7) if inner == 96 else (2 if main else 3),
        )
    for i, label in enumerate(nums):
        a = math.radians(225 - 270 * i / (len(nums) - 1))
        centered(
            d,
            (128 + 77 * math.cos(a), 128 - 77 * math.sin(a)),
            str(label),
            pale,
            22 if main else 32,
        )
    centered(d, (128, 165), unit, (224, 185, 119), 18 if main else 31)
    if main:
        d.rounded_rectangle(
            (83, 194, 173, 219), 3, fill=(29, 26, 20), outline=(62, 48, 35)
        )
        centered(d, (128, 206), "198406" if name == "speed" else "DIESEL", hot, 17)
    d.ellipse((119, 119, 137, 137), fill=(47, 36, 29), outline=(92, 68, 44), width=2)
    im.save(name + ".png")


gauge("speed", list(range(0, 121, 20)), "KM/H")
gauge("rpm", list(range(0, 5)), "×1000 RPM")
gauge("fuel", ["E", "½", "F"], "FUEL", False)
gauge("temperature", ["C", "H"], "TEMP", False)
# The originally authored text on the truck's metal switch plate and door tag.
im = Image.new("RGB", (512, 120), (35, 31, 26))
d = ImageDraw.Draw(im)
d.rounded_rectangle(
    (3, 3, 509, 117), 8, fill=(44, 50, 50), outline=(94, 103, 103), width=2
)
d.line((16, 47, 496, 47), fill=(89, 70, 45), width=2)
for x, s in [(76, "IGNITION"), (255, "LIGHTS"), (420, "WIPERS")]:
    centered(d, (x, 28), s, (220, 197, 146), 22)
im.save("switch_panel.png")

im = Image.new("RGB", (360, 112), (27, 33, 34))
d = ImageDraw.Draw(im)
d.rectangle((3, 3, 356, 108), outline=(95, 104, 101), width=2)
for j, text in enumerate(("FAN", "TEMP", "DEFROST")):
    a = 60 + j * 120
    centered(d, (a, 26), text, (236, 217, 181), 18)
    d.arc((a - 29, 39, a + 29, 98), 160, 381, fill=(185, 196, 180), width=3)
d.arc((151, 39, 209, 98), 172, 235, fill=(86, 134, 166), width=4)
d.arc((151, 39, 209, 98), 286, 377, fill=(173, 86, 51), width=4)
im.save("climate.png")

im = Image.new("RGB", (430, 52), (36, 43, 41))
d = ImageDraw.Draw(im)
for j, text in enumerate(("BRAKE", "OIL", "CHARGE", "BEAM")):
    left = 5 + j * 107
    d.rounded_rectangle((left, 4, left + 98, 46), 6, fill=(28, 33, 31), outline=(85, 93, 75), width=2)
    centered(d, (left + 49, 25), text, (171, 171, 131), 18)
im.save("telltales.png")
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
