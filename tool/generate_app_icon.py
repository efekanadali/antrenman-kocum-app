"""Uygulama simgesinin PNG'lerini üretir (Android 7.1 ve altı + iOS).

Android 8+ vektör simgeyi kullanır; geometri ic_launcher_foreground.xml ile
aynıdır. Çalıştırma (proje kökünden, Pillow gerekir):
    python tool/generate_app_icon.py
"""
import math
import re
from pathlib import Path

from PIL import Image, ImageDraw

RES = Path("android/app/src/main/res")
IOS = Path("ios/Runner/Assets.xcassets/AppIcon.appiconset")
START, END = (0x23, 0x2A, 0x3A), (0x09, 0x0B, 0x10)
WHITE, EMERALD = (255, 255, 255), (0x10, 0xB9, 0x81)
VISIBLE = 72  # 108 birimlik tuvalin simgede görünen orta bölümü
GAP = 1.8  # harf ile halter barı arasındaki boşluk
S = 2048


def artwork() -> Image.Image:
    ramp = Image.linear_gradient("L").resize((S, S))
    diagonal = Image.blend(ramp, ramp.transpose(Image.Transpose.ROTATE_90), 0.5)
    img = Image.composite(
        Image.new("RGB", (S, S), END), Image.new("RGB", (S, S), START), diagonal
    )
    background = img.copy()
    draw = ImageDraw.Draw(img)
    k = S / VISIBLE
    offset = (108 - VISIBLE) / 2

    def line(points, width, color, caps=True):
        pts = [((x - offset) * k, (y - offset) * k) for x, y in points]
        r = width * k / 2
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            length = math.hypot(x1 - x0, y1 - y0)
            nx, ny = (y0 - y1) / length * r, (x1 - x0) / length * r
            draw.polygon(
                [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny),
                 (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)],
                fill=color,
            )
        for x, y in pts if caps else []:
            draw.ellipse((x - r, y - r, x + r, y + r), fill=color)

    line([(36, 74), (54, 34), (72, 74)], 8.5, WHITE)
    # Bar harfin önünden geçerken arada zemin görünür (boyanmış kontur değil).
    top, bottom = (round((60 + d * (2.25 + GAP) - offset) * k) for d in (-1, 1))
    img.paste(background.crop((0, top, S, bottom)), (0, top))
    line([(23.7, 60), (84.3, 60)], 4.5, EMERALD, caps=False)
    for x in (29.5, 78.5):
        line([(x, 53), (x, 67)], 4.5, EMERALD)
    for x in (23.7, 84.3):
        line([(x, 56.5), (x, 63.5)], 3.6, EMERALD)
    return img


def main() -> None:
    art = artwork()
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), S * 0.22, fill=255)
    rounded = art.convert("RGBA")
    rounded.putalpha(mask)
    for density, size in {
        "mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192,
    }.items():
        rounded.resize((size, size), Image.Resampling.LANCZOS).save(
            RES / f"mipmap-{density}" / "ic_launcher.png"
        )
    # iOS köşeleri kendisi yuvarlar ve saydamlık kabul etmez.
    for path in IOS.glob("Icon-App-*.png"):
        points, scale = re.match(r"Icon-App-([\d.]+)x.*@(\d)x", path.name).groups()
        size = round(float(points) * int(scale))
        art.resize((size, size), Image.Resampling.LANCZOS).save(path)


if __name__ == "__main__":
    main()
