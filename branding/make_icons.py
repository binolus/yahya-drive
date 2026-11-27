from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

here = Path(__file__).parent
src = Image.open(here / "icon_source.png").convert("RGB")

# The tile sits on a near-white background: crop to it, then cut the corners.
bg = Image.new("RGB", src.size, (252, 252, 252))
diff = ImageChops.difference(src, bg).convert("L").point(lambda v: 255 if v > 30 else 0)
tile = src.crop(diff.getbbox())
side = max(tile.size)
tile = tile.resize((side, side), Image.LANCZOS)

scale = 4
mask = Image.new("L", (side * scale, side * scale), 0)
ImageDraw.Draw(mask).rounded_rectangle(
    (0, 0, side * scale - 1, side * scale - 1), radius=int(side * scale * 0.22), fill=255
)
mask = mask.resize((side, side), Image.LANCZOS)

icon = tile.convert("RGBA")
icon.putalpha(mask)
icon = icon.resize((1024, 1024), Image.LANCZOS)
icon.save(here / "icon_1024.png")
icon.resize((512, 512), Image.LANCZOS).save(here / "mark.png")
icon.resize((64, 64), Image.LANCZOS).save(here / "tray.png")
icon.save(here / "app_icon.ico", sizes=[(s, s) for s in (16, 20, 24, 32, 40, 48, 64, 128, 256)])
icon.save(here / "tray.ico", sizes=[(16, 16), (20, 20), (24, 24), (32, 32), (48, 48)])
icon.convert("RGB").resize((640, 640), Image.LANCZOS).save(here / "channel_photo.jpg", quality=92)
print("tile bbox", diff.getbbox())
