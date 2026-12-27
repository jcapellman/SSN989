#!/usr/bin/env python3
"""Author the game's ship and aircraft meshes as GLB files.

    pip install numpy
    python tools/ship_models/build.py            # every model
    python tools/ship_models/build.py gato yasen # names containing these words
"""
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))

from submarines import CLASSES
from surface import SHIPS

OUTPUT = pathlib.Path(__file__).resolve().parents[2] / "godot" / "models"


def file_name(name, high):
    return "%s_%s.glb" % (re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_"), "high" if high else "low")


def main(words):
    OUTPUT.mkdir(exist_ok=True)
    for name, author in {**CLASSES, **SHIPS}.items():
        if words and not any(word.lower() in name.lower() for word in words):
            continue
        counts = [author(name, high).write(OUTPUT / file_name(name, high)) for high in (False, True)]
        print("%-20s low %6d  high %6d vertices" % (name, *counts))


if __name__ == "__main__":
    main(sys.argv[1:])
