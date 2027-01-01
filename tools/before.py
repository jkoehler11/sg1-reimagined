"""For tools that draw over the picture they start from: before.first(file, size) gives the picture as it was, however often the tool runs and wherever it was stopped."""
import os
import shutil

from PIL import Image

KEPT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content/build/before")


def first(file, size):
    """The file itself while it still has the size that enhance.py gives it, and then a copy of it is laid aside; later the copy."""
    copy = os.path.join(KEPT, os.path.basename(file))
    if os.path.exists(file) and os.path.getsize(file) and Image.open(file).size == size:
        os.makedirs(KEPT, exist_ok=True)
        shutil.copyfile(file, copy + ".part")
        os.replace(copy + ".part", copy)
    if not os.path.exists(copy):
        raise SystemExit("%s is drawn anew already and nobody kept what it was made from: delete it and run enhance.py" % file)
    return copy


def save(im, file):
    """Whole or not at all."""
    im.save(file + ".part", "PNG")
    os.replace(file + ".part", file)
