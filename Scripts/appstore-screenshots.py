#!/usr/bin/env python3
"""Setzt die Bildschirmfotos für den Mac App Store als zusammenhängende Galerie (6 × 2880 × 1800, PNG).

Die sechs Bilder werden auf einem langen Streifen gestaltet und dann zerschnitten: Bauhaus-Formen liegen
genau auf den Schnittkanten, ein Band läuft durch alle Bilder. Hell und dunkel wechseln sich ab.

Grundlage sind die Aufnahmen von Scripts/appstore-capture.sh, die Überschriften stehen in
AppStore/headlines.json (Text der App, wo es ihn gibt):
    Scripts/appstore-capture.sh de en …
    python3 Scripts/appstore-screenshots.py [build/appstore-capture] [Sprachen …]
Ergebnis: AppStore/screenshots/<Sprache>/01-….png
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

W, H = 2880, 1800
PAPER, PAPER_DARK = (243, 238, 227), (28, 29, 31)
INK, INK_DARK = (26, 26, 26), (236, 231, 221)
RED, BLUE, YELLOW = (217, 58, 43), (31, 95, 191), (242, 183, 5)
RENDER = Path("build/tools/render-titles")

SHOTS = [  # (Aufnahme, dunkel?) – Reihenfolge und Erscheinungsbild wie in appstore-capture.sh
    ("onboarding-1", False),
    ("onboarding-5", True),
    ("onboarding-6", False),
    ("onboarding-4", True),
    ("onboarding-7", False),
    ("settings-gestures", True),
]


def ensure_renderer():
    if not RENDER.exists():
        RENDER.parent.mkdir(parents=True, exist_ok=True)
        sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
        # ohne CPATH: Header unter /usr/local/include stören swiftc auf diesem Mac
        env = {k: v for k, v in os.environ.items() if k not in ("CPATH", "C_INCLUDE_PATH")}
        subprocess.check_call(["xcrun", "swiftc", "-O", "-sdk", sdk, "Scripts/render-titles.swift", "-o", str(RENDER)], env=env)


def render_titles(titles, tmp: Path):
    jobs = []
    for i, (text, dark) in enumerate(titles):
        jobs.append({"text": text, "size": 112, "minSize": 78, "width": 2560,
                     "color": list(INK_DARK if dark else INK), "out": str(tmp / f"t{i}.png")})
    (tmp / "jobs.json").write_text(json.dumps(jobs, ensure_ascii=False))
    subprocess.check_call([str(RENDER), str(tmp / "jobs.json")])
    return [Image.open(j["out"]).convert("RGBA") for j in jobs]


def strip_background() -> Image.Image:
    """Der lange Streifen: Hintergründe, Formen über den Schnittkanten, durchlaufendes Band."""
    n = len(SHOTS)
    s = Image.new("RGB", (W * n, H), PAPER)
    d = ImageDraw.Draw(s)
    for i, (_, dark) in enumerate(SHOTS):
        d.rectangle((i * W, 0, (i + 1) * W, H), fill=PAPER_DARK if dark else PAPER)
    # Formen genau auf den Kanten – sie verbinden je zwei Bilder
    seam = lambda k: k * W
    d.ellipse((seam(1) - 300, 980, seam(1) + 300, 1580), fill=RED)                 # Kreis
    d.polygon([(seam(2) - 330, 1500), (seam(2) + 330, 1500), (seam(2), 900)], fill=YELLOW)  # Dreieck
    d.rectangle((seam(3) - 250, 300, seam(3) + 250, 800), fill=BLUE)                 # Quadrat
    d.pieslice((seam(4) - 320, 1060, seam(4) + 320, 1700), 180, 360, fill=RED)       # Halbkreis
    d.ellipse((seam(5) - 230, 420, seam(5) + 230, 880), fill=YELLOW)                 # Kreis
    # Anfang und Ende
    d.ellipse((-260, -260, 380, 380), fill=YELLOW)
    d.rectangle((W * n - 300, H - 420, W * n + 40, H + 40), fill=RED)
    # Band durch alle Bilder: Tinte auf hell, Papier auf dunkel
    for i, (_, dark) in enumerate(SHOTS):
        d.rectangle((i * W, 1748, (i + 1) * W, 1764), fill=INK_DARK if dark else INK)
    return s


def place_window(canvas: Image.Image, shot: Image.Image, x0: int, dark: bool):
    scale = min(2400 / shot.width, 1330 / shot.height)
    shot = shot.resize((round(shot.width * scale), round(shot.height * scale)), Image.LANCZOS)
    x, y = x0 + (W - shot.width) // 2, 385 + (1330 - shot.height) // 2
    shadow = Image.new("RGBA", (shot.width + 200, shot.height + 200), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((100, 125, shot.width + 100, shot.height + 100), 40,
                                             fill=(0, 0, 0, 130 if dark else 80))
    shadow = shadow.filter(ImageFilter.GaussianBlur(42))
    canvas.paste(shadow, (x - 100, y - 100), shadow)
    canvas.paste(shot, (x, y), shot)


def compose(src: Path, titles: list[str], out: Path, tmp: Path):
    strip = strip_background()
    heads = render_titles([(t, dark) for t, (_, dark) in zip(titles, SHOTS)], tmp)
    for i, ((name, dark), head) in enumerate(zip(SHOTS, heads)):
        x0 = i * W
        strip.paste(head, (x0 + (W - head.width) // 2, 175 - head.height // 2), head)
        ImageDraw.Draw(strip).rectangle((x0 + (W - 160) // 2, 300, x0 + (W + 160) // 2, 312), fill=RED)
        place_window(strip, Image.open(src / f"{name}.png").convert("RGBA"), x0, dark)
    out.mkdir(parents=True, exist_ok=True)
    for i, (name, _) in enumerate(SHOTS):
        target = out / f"{i + 1:02d}-{name}.png"
        strip.crop((i * W, 0, (i + 1) * W, H)).save(target, optimize=True)
        print(target)


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/appstore-capture")
    wanted = set(sys.argv[2:])
    headlines = json.loads(Path("AppStore/headlines.json").read_text())
    ensure_renderer()
    with tempfile.TemporaryDirectory() as t:
        for lang_dir in sorted(p for p in root.iterdir() if p.is_dir()):
            lang = lang_dir.name
            if (wanted and lang not in wanted) or lang not in headlines:
                continue
            if not all((lang_dir / f"{n}.png").exists() for n, _ in SHOTS):
                print(f"{lang}: Aufnahmen unvollständig", file=sys.stderr)
                continue
            compose(lang_dir, headlines[lang], Path("AppStore/screenshots") / lang, Path(t))


if __name__ == "__main__":
    main()
