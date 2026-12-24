"""Makes or checks the Normal Contrast tables, App/NopeUIResources/NormalContrast.json.

Usage: python3 scripts/build-normal-contrast.py           writes the file
       python3 scripts/build-normal-contrast.py --check   compares it, within 2 of 65,535 steps

The tables are OpenColorIO's conversion of Apple Log and Apple Log 2 to Rec. 709, from its built-in
studio config (App/NopeUI/Configs/NormalContrastConfig.swift describes them). Needs OpenColorIO's
Python module at the version below: pip install opencolorio==2.6.0. Run on the maintainer's machine;
not part of the app or CI. Makes no network requests.
"""
import base64
import json
import os
import struct
import sys

import PyOpenColorIO as ocio

VERSION = "2.6.0"
CONFIG = "ocio://studio-config-v5.0.0_aces-v2.1_ocio-v2.6"
DISPLAY, VIEW = "Rec.1886 Rec.709 - Display", "ACES 2.0 - SDR 100 nits (Rec.709)"
SIZE = 33
TOLERANCE = 2
PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "App", "NopeUIResources", "NormalContrast.json")


def table(config, space):
    """The table for a log color space: SIZE³ colors, red fastest, as 16-bit integers."""
    transform = ocio.DisplayViewTransform(src=space, display=DISPLAY, view=VIEW)
    processor = config.getProcessor(transform).getOptimizedCPUProcessor(ocio.OPTIMIZATION_LOSSLESS)
    steps = [index / (SIZE - 1) for index in range(SIZE)]
    return [round(min(max(value, 0), 1) * 65535)
            for blue in steps for green in steps for red in steps
            for value in processor.applyRGB([red, green, blue])]


def main():
    if not ocio.GetVersion().startswith(VERSION):
        sys.exit(f"needs OpenColorIO {VERSION}, found {ocio.GetVersion()}")
    config = ocio.Config.CreateFromFile(CONFIG)
    tables = {"appleLog": table(config, "Apple Log"), "appleLog2": table(config, "Apple Log 2")}
    layout = f"<{SIZE ** 3 * 3}H"
    if "--check" in sys.argv[1:]:
        with open(PATH, encoding="utf-8") as handle:
            file = json.load(handle)
        for name, values in tables.items():
            found = struct.unpack(layout, base64.b64decode(file[name]))
            worst = max(abs(a - b) for a, b in zip(values, found))
            print(f"{name}: within {worst} of 65535")
            if worst > TOLERANCE:
                sys.exit(f"{name} is not OpenColorIO {VERSION}'s conversion")
        return
    out = {"generator": f'OpenColorIO {VERSION}, view "{VIEW}", display "{DISPLAY}"', "size": SIZE}
    out.update({name: base64.b64encode(struct.pack(layout, *values)).decode() for name, values in tables.items()})
    with open(PATH, "w", encoding="utf-8") as handle:
        handle.write(json.dumps(out, indent=2) + "\n")


if __name__ == "__main__":
    main()
