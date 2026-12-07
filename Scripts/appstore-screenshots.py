#!/usr/bin/env python3
"""Setzt die Bildschirmfotos für den Mac App Store zusammen (2880 × 1800, PNG).

Grundlage sind die Aufnahmen in voller Auflösung von Scripts/screenshots.sh:
    PNG_DIR=build/shots-png Scripts/screenshots.sh de en
    python3 Scripts/appstore-screenshots.py build/shots-png
Ergebnis: AppStore/screenshots/<Sprache>/01-….png
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2880, 1800
PAPER = (243, 238, 227)
PAPER_DARK = (28, 29, 31)
INK = (26, 26, 26)
INK_DARK = (236, 231, 221)
RED, BLUE, YELLOW = (217, 58, 43), (31, 95, 191), (242, 183, 5)
FONT = "/System/Library/Fonts/Supplemental/Futura.ttc"

SHOTS = [  # (Aufnahme, dunkel?, {Sprache: Überschrift})
    ("onboarding-1", False, {"de": "Die Tafel wird zum Mac", "en": "Your board becomes a Mac"}),
    ("onboarding-5", False, {"de": "Tippen, scrollen, zoomen, drehen", "en": "Tap, scroll, zoom and rotate"}),
    ("onboarding-6", False, {"de": "Feines Ende schreibt, breites radiert", "en": "Fine tip writes, broad end erases"}),
    ("onboarding-4", False, {"de": "Genau kalibriert – für jede Tafel", "en": "Precisely calibrated for every board"}),
    ("onboarding-7", True, {"de": "Alles, was die Tafel versteht", "en": "Everything the board understands"}),
    ("settings-gestures", False, {"de": "Jede Geste einstellen und üben", "en": "Adjust and practise every gesture"}),
]


def compose(src: Path, dark: bool, title: str) -> Image.Image:
    bg, ink = (PAPER_DARK, INK_DARK) if dark else (PAPER, INK)
    canvas = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(canvas)
    # Bauhaus-Formen in den Ecken
    d.ellipse((W - 330, -150, W + 150, 330), fill=RED)
    d.rectangle((-60, H - 260, 200, H + 60), fill=BLUE)
    d.polygon([(W - 420, H), (W - 120, H), (W - 270, H - 260)], fill=YELLOW)
    font = ImageFont.truetype(FONT, 112, index=2)  # Futura Bold
    tw = d.textlength(title, font=font)
    d.text(((W - tw) / 2, 110), title, font=font, fill=ink)
    d.rectangle(((W - 160) / 2, 290, (W + 160) / 2, 302), fill=RED)

    shot = Image.open(src).convert("RGBA")
    scale = min(2480 / shot.width, 1360 / shot.height)
    shot = shot.resize((round(shot.width * scale), round(shot.height * scale)), Image.LANCZOS)
    x, y = (W - shot.width) // 2, 370 + (1360 - shot.height) // 2
    shadow = Image.new("RGBA", (shot.width + 160, shot.height + 160), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((80, 100, shot.width + 80, shot.height + 80), 40,
                                             fill=(0, 0, 0, 110 if dark else 70))
    shadow = shadow.filter(ImageFilter.GaussianBlur(40))
    canvas.paste(shadow, (x - 80, y - 80), shadow)
    canvas.paste(shot, (x, y), shot)
    return canvas


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/shots-png")
    for lang_dir in sorted(p for p in root.iterdir() if p.is_dir()):
        lang = lang_dir.name
        out = Path("AppStore/screenshots") / lang
        out.mkdir(parents=True, exist_ok=True)
        for i, (name, dark, titles) in enumerate(SHOTS, 1):
            src = lang_dir / f"{name}{'-dark' if dark else ''}.png"
            if not src.exists() or lang not in titles:
                continue
            target = out / f"{i:02d}-{name}.png"
            compose(src, dark, titles[lang]).save(target, optimize=True)
            print(target)


if __name__ == "__main__":
    main()
