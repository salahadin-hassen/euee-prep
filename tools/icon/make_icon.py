"""Draw the launcher icons: an open book with a check mark, in the app's green. Run from anywhere: python3 tools/icon/make_icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
RES = ROOT / "android/app/src/main/res"
GREEN, CREAM, SHADE, GOLD = (47, 111, 79, 255), (247, 247, 245, 255), (214, 226, 218, 255), (229, 163, 59, 255)
N = 2048


def art(scale):
    """Book and check mark on a clear square; scale 1 fills the safe area of a legacy icon."""
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    p = lambda x, y: (N / 2 + x * N * scale, N / 2 + y * N * scale)
    for s in (-1, 1):
        d.polygon([p(0, -.16), p(s * .10, -.215), p(s * .33, -.215), p(s * .33, .205), p(s * .10, .205), p(0, .27)], fill=CREAM if s < 0 else SHADE)
    d.line([p(0, -.16), p(0, .27)], fill=GREEN, width=int(N * .018 * scale))
    tick = [p(-.15, .01), p(-.035, .125), p(.20, -.125)]
    for colour, w in ((GREEN, .115), (GOLD, .07)):
        r = N * w * scale / 2
        d.line(tick, fill=colour, width=int(2 * r), joint="curve")
        for x, y in tick:
            d.ellipse([x - r, y - r, x + r, y + r], fill=colour)
    return im


def save(im, path, px):
    path.parent.mkdir(parents=True, exist_ok=True)
    im.resize((px, px), Image.LANCZOS).save(path, optimize=True)


full = Image.new("RGBA", (N, N), GREEN)
full.alpha_composite(art(1.05))
rounded = Image.new("RGBA", (N, N), (0, 0, 0, 0))
mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, N - 1, N - 1], N * .2, fill=255)
rounded.paste(full, (0, 0), mask)
for name, k in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
    save(rounded, RES / f"mipmap-{name}/ic_launcher.png", int(48 * k))
    save(art(.66), RES / f"mipmap-{name}/ic_launcher_foreground.png", int(108 * k))
save(full.convert("RGB"), ROOT / "tools/icon/play-store-icon-512.png", 512)
