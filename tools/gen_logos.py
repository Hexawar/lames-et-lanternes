"""Logos « L&L » via ComfyUI : plusieurs styles x graines, puis une planche (256 px et 64 px).

Usage : python gen_logos.py <dossier_sortie>   (ComfyUI lancé, voir gen_minis.py)
Logo retenu : style « b », graine 2 -> assets/logo.png ; assets/icon.png et icon.ico en sont recadrés ;
assets/logo_menu.png (menu principal) en est détouré par écart à la couleur du fond (15, 17, 20).
"""
import sys, time, json, urllib.request, urllib.parse
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_minis as g
from PIL import Image, ImageDraw, ImageFont
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
for _ in range(180):
    try:
        urllib.request.urlopen(g.SERVER + "/system_stats", timeout=2); break
    except Exception:
        time.sleep(2)
BASE = ("Fantasy video game logo emblem, hand-painted digital art, rich gold and dark steel colors, centered, symmetrical, "
        "bold and readable even when very small, plain dark background. The only text is the monogram \"L&L\" "
        "written in large ornate medieval gold capital letters. ")
STYLES = {
    "a": "Behind the monogram, a steel longsword stands vertically, and a small glowing oil lantern hangs from its crossguard, casting warm orange light.",
    "b": "The monogram sits on a round dark blue shield with a gold rim, two crossed swords behind the shield, a glowing lantern at the top.",
    "c": "The ampersand is shaped like a glowing hanging lantern, the two L letters are forged steel blades with gold edges.",
    "d": "The monogram is engraved on a dark stone dungeon keystone, lit from below by a warm lantern glow, with a sword crossing behind it.",
}
seeds = [1, 2]
files = []
for k, desc in STYLES.items():
    for s in seeds:
        pid = g.post("/prompt", {"prompt": g.workflow(BASE + desc, s, f"logo_{k}")})["prompt_id"]
        while True:
            h = json.loads(g.get(f"/history/{pid}"))
            if pid in h: break
            time.sleep(1)
        img = h[pid]["outputs"]["9"]["images"][0]
        q = urllib.parse.urlencode({"filename": img["filename"], "subfolder": img["subfolder"], "type": img["type"]})
        f = out / f"logo_{k}{s}.png"; f.write_bytes(g.get(f"/view?{q}")); files.append(f)
        print("ok", f.name, flush=True)
font = ImageFont.truetype("arialbd.ttf", 26)
W = 280
sheet = Image.new("RGB", (W * len(files), 370), (38, 38, 46)); d = ImageDraw.Draw(sheet)
for i, f in enumerate(files):
    im = Image.open(f).convert("RGB")
    sheet.paste(im.resize((256, 256), Image.LANCZOS), (i * W + 12, 36))
    sheet.paste(im.resize((64, 64), Image.LANCZOS), (i * W + 108, 300))
    d.text((i * W + 12, 4), f.stem[5:], fill=(255, 215, 94), font=font)
sheet.save(out / "planche_logos.png"); print("planche")
