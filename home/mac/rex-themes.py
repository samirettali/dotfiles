"""Write a preferences file holding Rex's custom themes.

Rex keeps every custom theme in one preference, as JSON inside a data value,
which home-manager's `targets.darwin.defaults` cannot write.
"""

import json
import plistlib
import sys

# xterm's levels for colors 16 to 231. Colors 232 to 255 are its grays.
CUBE = (0, 95, 135, 175, 215, 255)


def color(red: int, green: int, blue: int) -> dict:
    return {
        "colorSpace": "srgb",
        "red": red / 255,
        "green": green / 255,
        "blue": blue / 255,
        "alpha": 1,
    }


def parse(value: str) -> dict:
    return color(*bytes.fromhex(value.removeprefix("#")))


def xterm() -> dict:
    colors = [color(r, g, b) for r in CUBE for g in CUBE for b in CUBE]
    colors += [color(level, level, level) for level in range(8, 248, 10)]
    return {str(index): value for index, value in enumerate(colors, start=16)}


def theme(spec: dict) -> dict:
    palette = {key: parse(value) for key, value in spec["colors"].items()}
    return {
        "id": spec["id"],
        "name": spec["name"],
        "appearance": spec["appearance"],
        "createdAt": spec["createdAt"],
        "source": {"manual": {}},
        "palette": palette
        | {
            "ansi": [parse(value) for value in spec["ansi"]],
            "paletteBase": xterm(),
            "paletteGenerate": False,
            "paletteHarmonious": False,
            "paletteOverrides": {},
        },
    }


def main() -> None:
    source, target = sys.argv[1:]
    with open(source) as file:
        themes = [theme(spec) for spec in json.load(file)]
    with open(target, "wb") as file:
        plistlib.dump({"Workspace.customThemes": json.dumps(themes).encode()}, file)


if __name__ == "__main__":
    main()
