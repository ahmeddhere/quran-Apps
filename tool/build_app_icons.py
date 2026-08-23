"""Build the app-icon source images from assets/image.png.

The source logo is a small opaque PNG: white page, black disc, white calligraphy
inside the disc. This upscales it, isolates the calligraphy as a white-on-
transparent layer, and writes the three sources flutter_launcher_icons consumes:

  assets/icon/icon.png             full-bleed black + calligraphy (iOS / web / legacy)
  assets/icon/icon_foreground.png  calligraphy inside the Android adaptive safe zone
  assets/icon/icon_monochrome.png  same silhouette, for Android 13 themed icons

Usage:
    pip install pillow
    python tool/build_app_icons.py
    dart run flutter_launcher_icons
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "image.png"
OUT = ROOT / "assets" / "icon"

WORK = 4096  # working resolution for the upscale
FINAL = 1024  # emitted icon size

# Android masks every adaptive icon down to the inner 66% of the layer (72dp of
# 108dp), so 0.47 of the canvas puts the calligraphy at ~70% of the visible area
# — inside the keyline for a round mark, and safe under any launcher mask.
# pubspec.yaml sets adaptive_icon_foreground_inset: 0 so this is the only padding.
FULL_COVERAGE = 0.70
ADAPTIVE_COVERAGE = 0.47


def load_calligraphy() -> Image.Image:
    """Return the calligraphy as a cropped 8-bit coverage mask."""
    big = Image.open(SRC).convert("L").resize((WORK, WORK), Image.LANCZOS)

    # The black disc is the only dark region, so its bounding box locates it.
    bbox = big.point(lambda v: 255 if v < 128 else 0).getbbox()
    cx = (bbox[0] + bbox[2]) / 2
    cy = (bbox[1] + bbox[3]) / 2
    radius = min(bbox[2] - bbox[0], bbox[3] - bbox[1]) / 2 * 0.985

    # Inside the disc, luminance is the ink coverage (white ink on black).
    # Steepen the ramp to undo the softness the upscale introduced.
    alpha = big.point(
        lambda v: 0 if v < 40 else (255 if v > 215 else int((v - 40) * 255 / 175))
    )

    disc = Image.new("L", (WORK, WORK), 0)
    ImageDraw.Draw(disc).ellipse(
        [cx - radius, cy - radius, cx + radius, cy + radius], fill=255
    )
    alpha = Image.composite(alpha, Image.new("L", (WORK, WORK), 0), disc)

    return alpha.crop(alpha.getbbox())


def render(ink: Image.Image, coverage: float, background) -> Image.Image:
    """Center the ink on a FINAL-sized canvas at the given coverage ratio."""
    w, h = ink.size
    scale = int(FINAL * coverage) / max(w, h)
    sw, sh = max(1, round(w * scale)), max(1, round(h * scale))

    tinted = Image.new("RGBA", (sw, sh), (255, 255, 255, 255))
    tinted.putalpha(ink.resize((sw, sh), Image.LANCZOS))

    layer = Image.new("RGBA", (FINAL, FINAL), (0, 0, 0, 0))
    layer.paste(tinted, ((FINAL - sw) // 2, (FINAL - sh) // 2), tinted)

    if background is None:
        return layer
    return Image.alpha_composite(Image.new("RGBA", (FINAL, FINAL), background), layer)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    ink = load_calligraphy()

    render(ink, FULL_COVERAGE, (0, 0, 0, 255)).convert("RGB").save(OUT / "icon.png")
    render(ink, ADAPTIVE_COVERAGE, None).save(OUT / "icon_foreground.png")
    # Themed icons are tinted by the system; only the alpha channel is read.
    render(ink, ADAPTIVE_COVERAGE, None).save(OUT / "icon_monochrome.png")

    for path in sorted(OUT.glob("*.png")):
        with Image.open(path) as im:
            print(f"{path.name}: {im.size[0]}x{im.size[1]} {im.mode}")


if __name__ == "__main__":
    main()
