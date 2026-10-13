# Steam achievement icons (64x64, unlocked and locked) for data/steam.json, into dev/out/store/achievements.
# uv run --with pillow python3 tools/store/achievement_icons.py "$PWD"
import sys, json, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = sys.argv[1]
OUT = ROOT + "/dev/out/store/achievements/"
import os; os.makedirs(OUT, exist_ok=True)
FONT = ROOT + "/assets/fonts/BarlowCondensed-SemiBold.ttf"
# Each achievement: a symbol drawn as a phosphor trace on the CRT tile, and its colour.
SPEC = {
	"NIGHT1_CROSSING": ("bridge", (120, 230, 150)),
	"NIGHT1_LONG_WAY": ("path", (120, 230, 150)),
	"NIGHT2_CUT": ("cut", (240, 120, 90)),
	"NIGHT3_AURORA": ("fire", (255, 170, 80)),
	"NIGHT3_ALIVE": ("people", (120, 230, 150)),
	"NIGHT4_MASTER_TAPE": ("tape", (200, 220, 255)),
	"NIGHT4_ROBOT_HOME": ("robot", (200, 220, 255)),
	"ENSAIO_SILENCED": ("zero", (240, 120, 90)),
	"ENDING_SILENCE": ("flat", (220, 220, 220)),
	"ENDING_ON_AIR": ("antenna", (255, 90, 70)),
	"ENDING_OPERATOR": ("chair", (180, 180, 160)),
	"ENDING_BEFORE": ("frame", (255, 230, 150)),
	"THE_WEEK": ("seven", (120, 230, 150)),
	"ALL_ENDINGS": ("waves", (255, 230, 150)),
}
S = 256
def tile():
	im = Image.new("RGBA", (S, S), (0, 0, 0, 255))
	d = ImageDraw.Draw(im)
	d.rounded_rectangle([6, 6, S - 6, S - 6], radius=40, fill=(40, 44, 38, 255))
	d.rounded_rectangle([22, 22, S - 22, S - 22], radius=30, fill=(8, 22, 14, 255))
	return im
def symbol(kind, c):
	L = Image.new("RGBA", (S, S), (0, 0, 0, 0))
	d = ImageDraw.Draw(L)
	w = 10
	if kind == "bridge":
		d.arc([50, 110, 206, 250], 200, 340, fill=c, width=w); d.line([40, 140, 216, 140], fill=c, width=w)
		for x in (80, 128, 176): d.line([x, 140, x, 190], fill=c, width=6)
	elif kind == "path":
		d.line([(50, 200), (90, 150), (70, 110), (130, 90), (170, 130), (206, 60)], fill=c, width=w, joint="curve")
	elif kind == "cut":
		d.line([128, 40, 128, 105], fill=c, width=14); d.line([128, 150, 128, 216], fill=c, width=14)
		d.line([90, 128, 166, 128], fill=c, width=4)
	elif kind == "fire":
		d.polygon([(128, 50), (168, 120), (182, 170), (160, 205), (96, 205), (74, 170), (92, 128), (112, 150)], outline=c, width=w)
		d.polygon([(128, 130), (148, 168), (140, 192), (116, 192), (108, 168)], fill=c)
		d.line([60, 212, 196, 212], fill=c, width=w)
	elif kind == "people":
		for i, x in enumerate((84, 128, 172)):
			y = 96 if i == 1 else 110
			d.ellipse([x - 16, y - 16, x + 16, y + 16], outline=c, width=8); d.line([x, y + 18, x, y + 80], fill=c, width=w)
	elif kind == "tape":
		for x in (88, 168): d.ellipse([x - 38, 90, x + 38, 166], outline=c, width=w); d.ellipse([x - 8, 120, x + 8, 136], fill=c)
		d.line([88, 166, 168, 166], fill=c, width=6)
	elif kind == "robot":
		d.rounded_rectangle([70, 120, 186, 180], radius=10, outline=c, width=w); d.line([128, 120, 128, 85], fill=c, width=8)
		d.ellipse([110, 60, 146, 96], outline=c, width=8)
		for x in (90, 128, 166): d.ellipse([x - 14, 182, x + 14, 210], outline=c, width=6)
	elif kind == "zero":
		d.ellipse([76, 56, 180, 200], outline=c, width=14)
	elif kind == "flat":
		d.line([40, 128, 216, 128], fill=c, width=w)
	elif kind == "antenna":
		d.line([128, 100, 128, 210], fill=c, width=w); d.line([90, 210, 166, 210], fill=c, width=w)
		for r in (24, 46, 68): d.arc([128 - r, 100 - r, 128 + r, 100 + r], 215, 325, fill=c, width=6)
	elif kind == "chair":
		d.line([90, 70, 90, 140], fill=c, width=w); d.line([90, 140, 170, 140], fill=c, width=w)
		d.line([128, 140, 128, 190], fill=c, width=w); d.line([88, 205, 168, 205], fill=c, width=w)
	elif kind == "frame":
		d.rectangle([60, 70, 196, 186], outline=c, width=w)
		d.polygon([(110, 100), (110, 156), (158, 128)], fill=c)
	elif kind == "seven":
		font = ImageFont.truetype(FONT, 170); d.text((128, 132), "7", font=font, fill=c, anchor="mm")
	elif kind == "waves":
		for i, a in enumerate((70, 50, 30, 12)):
			pts = [(x, 60 + i * 44 + a * math.sin((x - 40) / 176 * 2 * math.pi * 2) * 0.4) for x in range(40, 217, 4)]
			d.line(pts, fill=c, width=7, joint="curve")
	glow = L.filter(ImageFilter.GaussianBlur(9))
	return glow, L
for aid, (kind, c) in SPEC.items():
	im = tile()
	glow, sym = symbol(kind, c + (255,))
	im.alpha_composite(glow); im.alpha_composite(glow); im.alpha_composite(sym)
	lines = Image.new("RGBA", (S, S), (0, 0, 0, 0)); ld = ImageDraw.Draw(lines)
	for y in range(22, S - 22, 6): ld.line([22, y, S - 22, y], fill=(0, 0, 0, 60), width=2)
	im.alpha_composite(lines)
	small = im.resize((64, 64), Image.LANCZOS).convert("RGB")
	small.save(OUT + aid + ".png")
	grey = small.convert("L").point(lambda v: int(v * 0.45)).convert("RGB")
	grey.save(OUT + aid + "_locked.png")
# A contact sheet to look at.
names = list(SPEC)
sheet = Image.new("RGB", (len(names) * 140, 290), (30, 30, 34))
for i, n in enumerate(names):
	sheet.paste(Image.open(OUT + n + ".png").resize((128, 128), Image.NEAREST), (i * 140 + 6, 6))
	sheet.paste(Image.open(OUT + n + "_locked.png").resize((128, 128), Image.NEAREST), (i * 140 + 6, 150))
sheet.save(OUT + "_sheet.png")
print(len(names), "icons")
