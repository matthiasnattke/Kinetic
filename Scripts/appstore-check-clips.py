#!/usr/bin/env python3
"""Prüft die Clips von Scripts/appstore-capture.sh: Zeigt jeder wirklich die richtige Seite von Kinetic?

Vergleicht drei Bilder jedes Clips mit dem passenden Bildschirmfoto derselben Sprache (Clip 2 mit dem
deutschen Clip 2, weil es von dieser Seite kein dunkles Foto gibt). Gibt die Sprachen und Clips aus, die neu
aufgenommen werden müssen:
    python3 Scripts/appstore-check-clips.py [build/appstore-capture]
"""
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image, ImageChops, ImageOps, ImageStat

REF = {1: "onboarding-1.png", 3: "onboarding-6.png", 4: "settings-gestures.png"}
LIMIT = 30  # mittlere Abweichung in Graustufen; Animationen und Text bleiben deutlich darunter
RTL = {"ar", "he"}  # gespiegelte Oberfläche: Clip 2 mit dem gespiegelten deutschen Clip vergleichen


def frame(clip: Path, t: float, out: Path):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(t), "-i", str(clip), "-frames:v", "1",
                    "-vf", "scale=160:-1", str(out)], check=False)
    return Image.open(out).convert("L") if out.exists() else None


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/appstore-capture")
    bad = {}
    with tempfile.TemporaryDirectory() as t:
        tmp = Path(t)
        de2 = frame(root / "de/clip-2.mov", 3, tmp / "de2.png")
        for lang in sorted(p.name for p in root.iterdir() if p.is_dir()):
            for n in (1, 2, 3, 4):
                clip = root / lang / f"clip-{n}.mov"
                worst = 999.0 if not clip.exists() else 0.0
                for s in (0.5, 3.0, 5.5):
                    if not clip.exists():
                        break
                    im = frame(clip, s, tmp / f"{lang}-{n}-{s}.png")
                    if im is None:
                        worst = 999.0
                        break
                    ref = (ImageOps.mirror(de2) if lang in RTL else de2) if n == 2 else Image.open(root / lang / REF[n]).convert("L")
                    d = ImageStat.Stat(ImageChops.difference(im, ref.resize(im.size))).mean[0]
                    worst = max(worst, d)
                if worst > LIMIT:
                    bad.setdefault(lang, []).append(f"clip-{n}")
                    print(f"{lang} clip-{n}: {worst:.0f}", file=sys.stderr)
    for lang, clips in bad.items():
        print(lang, " ".join(clips))


if __name__ == "__main__":
    main()
