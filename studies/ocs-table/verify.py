"""Verify RGB4 palette, bitmap size and all pixels with an independent decoder."""
import subprocess
from pathlib import Path

from PIL import Image

data = Path("table.iff").read_bytes()
if len(data) != 32104 or data[8:12] != b"ILBM" or data[28] != 4:
    raise ValueError("Expected the uncompressed four-plane fixture")
if any(channel % 17 for channel in data[48:96]):
    raise ValueError("Palette has colours outside RGB4")

raw = subprocess.check_output([
    "ffmpeg", "-v", "error", "-i", "table.iff",
    "-pix_fmt", "rgb24", "-f", "rawvideo", "-",
])
with Image.open("preview.png") as preview:
    expected = preview.convert("RGB").resize((320, 200), Image.Resampling.NEAREST)
if raw != expected.tobytes():
    raise ValueError("ILBM differs from the preview")
print("Verified 64,000 pixels via FFmpeg")
