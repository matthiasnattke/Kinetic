"""TouchBridge-App-Icon: digitales Flipchart auf Rollständer, handgeschriebene Schleife, Touch-Punkt.

Erzeugt
- Resources/TouchBridge.icon  – Icon-Composer-Dokument (macOS 26: Hell, Dunkel, Getönt, Klar macht das System)
- docs/icon/*.png             – Vorschauen Hell/Dunkel/Getönt (gerendert mit headless Chrome, wie in LocalWeather+)

Aufruf:  python3 tools/icon_art.py
"""
import json, os, shutil, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
S = 1024  # Zeichenfläche von Icon Composer

# Farben
BG_TOP, BG_BOTTOM = "#3B5BDB", "#14A3C7"           # Hell: Indigo → Petrol
BG_DARK_TOP, BG_DARK_BOTTOM = "#0E1530", "#0B3240"  # Dunkel: Nachtblau
INK = "#F0503C"                                    # Strich: Whiteboard-Marker rot
TOUCH_COLOR = "#2F6BFF"                            # Touch-Punkt: kräftiges Blau
WHITE = "#FFFFFF"

# Motiv (1024er Raster): digitales Flipchart – hochkantes Touch-Display mit dunklem Rahmen auf einem
# Rollständer (Gerätegattung wie Samsung Flip, ohne Marke). Darauf eine geschriebene Schleife,
# Notizzeilen und der Finger, der gerade schreibt.
FRAME = dict(x=282, y=136, w=460, h=660, r=36)
SCREEN = dict(x=302, y=156, w=420, h=620, r=20)
COLUMN = dict(x=496, y=796, w=32, h=64)
BASE = dict(x=362, y=856, w=300, h=24, r=12)
WHEELS = [(388, 898), (636, 898)]
STROKE = ("M340 440 C 380 350, 440 318, 478 354 C 516 390, 470 456, 442 438 "
          "C 414 420, 458 316, 540 308 C 600 302, 612 396, 640 356")
NOTES = ["M350 520 C 450 508, 580 508, 672 518", "M350 600 L590 600", "M350 670 L500 670"]
TOUCH = (640, 356)
CENTER_Y = 524  # Mitte von Rahmenoberkante bis Rollen

MOTIF_SCALE = 1.0


def svg(body, defs="", scale=MOTIF_SCALE):
    g = (f'<g transform="translate(512 512) scale({scale}) translate(-512 -{CENTER_Y})">{body}</g>'
         if scale != 1 else f'<g transform="translate(0 {512 - CENTER_Y})">{body}</g>')
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
            f'<defs>{defs}</defs>{g}</svg>')


def layer_board(screen=WHITE, frame="#262B36", stand="#E9EDF5"):
    """Display (Rahmen + Fläche) und Rollständer."""
    f, sc, c, ba = FRAME, SCREEN, COLUMN, BASE
    wheels = "".join(f'<circle cx="{x}" cy="{y}" r="17" fill="{stand}"/>' for x, y in WHEELS)
    return svg(f'<rect x="{c["x"]}" y="{c["y"]}" width="{c["w"]}" height="{c["h"]}" fill="{stand}"/>'
               f'<rect x="{ba["x"]}" y="{ba["y"]}" width="{ba["w"]}" height="{ba["h"]}" rx="{ba["r"]}" fill="{stand}"/>{wheels}'
               f'<rect x="{f["x"]}" y="{f["y"]}" width="{f["w"]}" height="{f["h"]}" rx="{f["r"]}" fill="{frame}"/>'
               f'<rect x="{sc["x"]}" y="{sc["y"]}" width="{sc["w"]}" height="{sc["h"]}" rx="{sc["r"]}" fill="{screen}"/>')


def layer_stroke(color=INK):
    notes = "".join(f'<path d="{d}" stroke-width="22"/>' for d in NOTES)
    return svg(f'<g fill="none" stroke="{color}" stroke-linecap="round" stroke-linejoin="round">'
               f'<path d="{STROKE}" stroke-width="36"/>{notes}</g>')


def layer_touch(color=TOUCH_COLOR):
    x, y = TOUCH
    return svg(f'<circle cx="{x}" cy="{y}" r="70" fill="none" stroke="{color}" stroke-width="12" opacity=".5"/>'
               f'<circle cx="{x}" cy="{y}" r="36" fill="{color}"/>')


def background(top, bottom):
    return bg_svg('<rect width="1024" height="1024" fill="url(#g)"/>',
               f'<linearGradient id="g" x1="0" y1="0" x2="0" y2="1">'
               f'<stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>')


def bg_svg(body, defs):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
            f'<defs>{defs}</defs>{body}</svg>')


def render(markup, size=S):
    """SVG → RGBA-Bild (headless Chrome mit transparentem Hintergrund)."""
    with tempfile.TemporaryDirectory() as d:
        html, png = os.path.join(d, "a.html"), os.path.join(d, "a.png")
        open(html, "w").write('<!doctype html><style>html,body{margin:0;background:transparent}'
                              f'svg{{display:block;width:{S}px;height:{S}px}}</style>{markup}')
        subprocess.run([CHROME, "--headless", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--default-background-color=00000000", f"--window-size={S},{S}", f"--screenshot={png}",
                        "file://" + html], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        im = Image.open(png).convert("RGBA")
        return im if size == S else im.resize((size, size), Image.LANCZOS)


def squircle(im):
    """macOS-Raster: Inhalt 824 px mit abgerundeten Ecken auf 1024er Fläche (wie vor macOS 26)."""
    inner = int(S * 0.805)
    off = (S - inner) // 2
    pic = im.resize((inner, inner), Image.LANCZOS)
    mask = Image.new("L", (inner, inner), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, inner - 1, inner - 1], radius=int(inner * 0.225), fill=255)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(pic, (off, off), mask)
    return out


def compose(*layers):
    out = layers[0]
    for l in layers[1:]:
        out = Image.alpha_composite(out, l)
    return out


def p3(hex_color, alpha=1.0):
    r, g, b = (int(hex_color[i:i + 2], 16) / 255 for i in (1, 3, 5))
    return f"srgb:{r:.5f},{g:.5f},{b:.5f},{alpha:.5f}"


def write_icon_document():
    """Icon-Composer-Dokument: drei Glas-Ebenen über einem Verlauf, mit eigener Füllung für Dunkel."""
    path = os.path.join(ROOT, "Resources", "TouchBridge.icon")
    shutil.rmtree(path, ignore_errors=True)
    assets = os.path.join(path, "Assets")
    os.makedirs(assets)
    for name, markup in [("board.svg", layer_board()), ("stroke.svg", layer_stroke()), ("touch.svg", layer_touch())]:
        open(os.path.join(assets, name), "w").write(markup)

    def layer(name, image, glass=True):
        return {"name": name, "image-name": image, "glass": glass}

    doc = {
        "fill-specializations": [
            {"value": {"linear-gradient": [p3(BG_TOP), p3(BG_BOTTOM)]}},
            {"appearance": "dark", "value": {"linear-gradient": [p3(BG_DARK_TOP), p3(BG_DARK_BOTTOM)]}},
        ],
        "groups": [
            {
                "name": "Vordergrund",
                "layers": [layer("Touch", "touch.svg"), layer("Strich", "stroke.svg")],
                "shadow": {"kind": "layer-color", "opacity": 0.5},
                "translucency": {"enabled": True, "value": 0.4},
            },
            {
                "name": "Flipchart",
                "layers": [layer("Flipchart", "board.svg")],
                "shadow": {"kind": "neutral", "opacity": 0.5},
                "translucency": {"enabled": True, "value": 0.5},
            },
        ],
        "supported-platforms": {"squares": ["macOS"]},
    }
    with open(os.path.join(path, "icon.json"), "w") as f:
        json.dump(doc, f, indent=2)
    return path


def write_previews():
    out = os.path.join(ROOT, "docs", "icon")
    os.makedirs(out, exist_ok=True)
    board, stroke, touch = render(layer_board()), render(layer_stroke()), render(layer_touch())
    light = squircle(compose(render(background(BG_TOP, BG_BOTTOM)), board, stroke, touch))
    dark = squircle(compose(render(background(BG_DARK_TOP, BG_DARK_BOTTOM)),
                            render(layer_board("#DCE4F5", "#3A4356", "#AFC0DE")), render(layer_stroke(INK)), render(layer_touch(TOUCH_COLOR))))
    # Getönt: Graustufen-Motiv auf dunklem Grund; das System legt die Akzentfarbe darüber
    mono = compose(render(background("#1A1A1A", "#0D0D0D")), render(layer_board("#D9D9D9", "#4A4A4A", "#9A9A9A")),
                   render(layer_stroke("#3A3A3A")), render(layer_touch("#6E6E6E")))
    tinted = squircle(ImageOps.grayscale(mono.convert("RGB")).convert("RGBA"))
    for name, im in [("hell", light), ("dunkel", dark), ("getoent", tinted)]:
        im.save(os.path.join(out, f"icon-{name}.png"))
    # Übersicht nebeneinander, auf hellem und dunklem Grund
    sheet = Image.new("RGBA", (3 * 340 + 40, 2 * 340 + 40), (0, 0, 0, 0))
    for row, bg in enumerate([(236, 236, 240, 255), (30, 30, 34, 255)]):
        ImageDraw.Draw(sheet).rectangle([0, row * 360, sheet.width, row * 360 + 360], fill=bg)
        for col, im in enumerate([light, dark, tinted]):
            sheet.alpha_composite(im.resize((320, 320), Image.LANCZOS), (20 + col * 340, 20 + row * 360))
    sheet.save(os.path.join(out, "uebersicht.png"))
    return out


if __name__ == "__main__":
    print(write_icon_document())
    print(write_previews())
