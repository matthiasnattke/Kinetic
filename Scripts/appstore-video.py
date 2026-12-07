#!/usr/bin/env python3
"""Schneidet die App-Vorschau für den Mac App Store (1920 × 1080, H.264, 30 fps, unter 30 Sekunden).

Vier Clips von Scripts/appstore-capture.sh – echte Aufnahmen der App mit ihren Animationen – auf
Bauhaus-Hintergrund mit Überschrift, verbunden durch kurze Überblendungen. Stille Stereo-Tonspur, weil der
App Store eine Tonspur erwartet.
    python3 Scripts/appstore-video.py [build/appstore-capture] [Sprachen …]
Ergebnis: AppStore/previews/<Sprache>.mp4
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
from importlib import import_module
shots = import_module("appstore-screenshots")

W, H, FPS, FADE = 1920, 1080, 30, 0.5
CLIPS = [  # (Nummer, dunkel?, Index der Überschrift in headlines.json, Sekunden, Bildschirmfoto derselben Seite)
    (1, False, 0, 6, "onboarding-1"),
    (2, True, 4, 8, "onboarding-7-dark"),
    (3, False, 2, 7, "onboarding-6"),
    (4, True, 5, 7, "settings-gestures"),
]
CLIP_H, CLIP_Y = 840, 205
CORNER = (0, 0, 96, 34)  # Fensterknöpfe oben links (Punkte)


def background(dark: bool, title: Image.Image, k: int) -> Image.Image:
    bg = Image.new("RGB", (W, H), shots.PAPER_DARK if dark else shots.PAPER)
    d = ImageDraw.Draw(bg)
    # je Clip eine andere Form am Rand
    if k == 0:
        d.ellipse((-170, 640, 330, 1140), fill=shots.RED)
        d.ellipse((W - 220, -220, W + 220, 220), fill=shots.YELLOW)
    elif k == 1:
        d.rectangle((W - 260, 620, W + 40, 1120), fill=shots.BLUE)
        d.ellipse((-200, -200, 260, 260), fill=shots.RED)
    elif k == 2:
        d.polygon([(-40, H + 10), (360, H + 10), (160, 720)], fill=shots.YELLOW)
        d.rectangle((W - 230, -30, W + 30, 230), fill=shots.BLUE)
    else:
        d.pieslice((W - 380, 760, W + 20, 1160), 180, 360, fill=shots.RED)
        d.ellipse((-180, -180, 240, 240), fill=shots.YELLOW)
    bg.paste(title, ((W - title.width) // 2, 92 - title.height // 2), title)
    d.rectangle(((W - 110) // 2, 172, (W + 110) // 2, 180), fill=shots.RED)
    return bg


def render(lang: str, src: Path, titles: list[str], out: Path, tmp: Path):
    jobs = [{"text": titles[t], "size": 74, "minSize": 52, "width": 1700,
             "color": list(shots.INK_DARK if dark else shots.INK), "out": str(tmp / f"t{k}.png")}
            for k, (_, dark, t, _, _) in enumerate(CLIPS)]
    (tmp / "jobs.json").write_text(json.dumps(jobs, ensure_ascii=False))
    subprocess.check_call([str(shots.RENDER), str(tmp / "jobs.json")])
    inputs, filters = [], []
    for k, (n, dark, _, secs, shot) in enumerate(CLIPS):
        bg = tmp / f"bg{k}.png"
        background(dark, Image.open(jobs[k]["out"]).convert("RGBA"), k).save(bg)
        # Die Fensterknöpfe fehlen in der Fensteraufnahme (macOS zeigt dort ein Aufnahme-Symbol):
        # Ecke aus dem Bildschirmfoto derselben Seite darüberlegen
        photo = Image.open(src / f"{shot}.png").convert("RGBA")
        f = CLIP_H / photo.height
        corner = photo.crop(tuple(round(c * photo.width / 1240) for c in CORNER))
        corner = corner.resize((round(corner.width * f), round(corner.height * f)), Image.LANCZOS)
        cpath = tmp / f"corner{k}.png"
        corner.save(cpath)
        x = (W - round(photo.width * f / 2) * 2) // 2
        inputs += ["-loop", "1", "-t", str(secs), "-i", str(bg), "-t", str(secs), "-i", str(src / f"clip-{n}.mov"),
                   "-loop", "1", "-t", str(secs), "-i", str(cpath)]
        a, b, c = 3 * k, 3 * k + 1, 3 * k + 2
        filters.append(f"[{b}:v]fps={FPS},scale=-2:{CLIP_H}:flags=lanczos,setsar=1[w{k}];"
                       f"[{a}:v]fps={FPS},format=yuv420p[b{k}];"
                       f"[b{k}][w{k}]overlay=(W-w)/2:{CLIP_Y}[o{k}];"
                       f"[o{k}][{c}:v]overlay={x}:{CLIP_Y},format=yuv420p,trim=duration={secs},setpts=PTS-STARTPTS[s{k}]")
    chain, last, offset = [], "s0", 0.0
    for k in range(1, len(CLIPS)):
        offset += CLIPS[k - 1][3] - FADE
        chain.append(f"[{last}][s{k}]xfade=transition=fade:duration={FADE}:offset={offset:.2f}[x{k}]")
        last = f"x{k}"
    total = sum(c[3] for c in CLIPS) - FADE * (len(CLIPS) - 1)
    graph = ";".join(filters + chain)
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.check_call(["ffmpeg", "-v", "error", "-y", *inputs,
                           "-f", "lavfi", "-t", f"{total:.2f}", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100",
                           "-filter_complex", graph, "-map", f"[{last}]", "-map", f"{3 * len(CLIPS)}:a",
                           "-c:v", "libx264", "-profile:v", "high", "-level", "4.0", "-pix_fmt", "yuv420p",
                           "-r", str(FPS), "-b:v", "10M", "-maxrate", "12M", "-bufsize", "20M",
                           "-c:a", "aac", "-b:a", "256k", "-shortest", "-movflags", "+faststart", str(out)])
    print(out)


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/appstore-capture")
    wanted = set(sys.argv[2:])
    headlines = json.loads(Path("AppStore/headlines.json").read_text())
    shots.ensure_renderer()
    with tempfile.TemporaryDirectory() as t:
        for lang_dir in sorted(p for p in root.iterdir() if p.is_dir()):
            lang = lang_dir.name
            if (wanted and lang not in wanted) or lang not in headlines:
                continue
            if not all((lang_dir / f"clip-{c[0]}.mov").exists() and (lang_dir / f"{c[4]}.png").exists() for c in CLIPS):
                print(f"{lang}: Clips unvollständig", file=sys.stderr)
                continue
            render(lang, lang_dir, headlines[lang], Path("AppStore/previews") / f"{lang}.mp4", Path(t))


if __name__ == "__main__":
    main()
