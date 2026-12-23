"""Makes the app's small font files from Google's variable ones.

    python tool/build_fonts.py Anybody[wdth,wght].ttf AnekLatin[wdth,wght].ttf

Both are free under the SIL Open Font License, from
https://github.com/google/fonts (ofl/anybody and ofl/aneklatin). Each file here
is one width and weight, with only the letters the app uses, so the eight
together stay small. Text in any other script falls back to the phone's font.
"""

import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

OUT = pathlib.Path(__file__).parent.parent / "assets" / "fonts"

# Latin letters and accents, punctuation, and the few signs the app writes.
KEEP = (
    [*range(0x20, 0x7F), *range(0xA0, 0x180)]
    + [0x2010, 0x2011, 0x2012, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D]
    + [0x2022, 0x2026, 0x202F, 0x20AC, 0x20B9, 0x2122, 0x2190, 0x2192, 0x2212]
    + [0x2215, 0x2248, 0x2264, 0x2265, 0x00D7, 0x00BD, 0x00BC, 0x00BE]
)

# What to make: file, family, style, and the width and weight to fix.
ANYBODY = [
    ("AnybodyWide.ttf", "Anybody Wide", "ExtraBold", 150, 860),
    ("AnybodyTall.ttf", "Anybody Tall", "Black", 50, 900),
    # As wide as the tall one, but lighter: a small 0 or 8 stays open.
    ("AnybodySmall.ttf", "Anybody Small", "ExtraBold", 58, 760),
    ("AnybodyBlack.ttf", "Anybody Black", "Black", 100, 900),
]
CLASSES = {
    "Regular": 400,
    "Medium": 500,
    "SemiBold": 600,
    "Bold": 700,
    "ExtraBold": 800,
    "Black": 900,
}
ANEK = [
    ("AnekLatin-Regular.ttf", "Anek Latin", "Regular", 100, 400),
    ("AnekLatin-Medium.ttf", "Anek Latin", "Medium", 100, 500),
    ("AnekLatin-SemiBold.ttf", "Anek Latin", "SemiBold", 100, 600),
    ("AnekLatin-Bold.ttf", "Anek Latin", "Bold", 100, 700),
]


def make(source: str, jobs: list[tuple[str, str, str, int, int]]) -> None:
    for file, family, style, width, weight in jobs:
        font = instancer.instantiateVariableFont(
            TTFont(source), {"wdth": width, "wght": weight}, inplace=True
        )
        options = subset.Options()
        options.layout_features = ["kern", "liga", "mark", "mkmk", "tnum"]
        options.name_IDs = ["*"]
        options.notdef_outline = True
        options.hinting = False
        cut = subset.Subsetter(options)
        cut.populate(unicodes=KEEP)
        cut.subset(font)
        names = font["name"]
        for name_id, text in {
            1: family,
            2: "Regular",
            4: f"{family} {style}",
            6: f"{family} {style}".replace(" ", ""),
            16: family,
            17: style,
        }.items():
            names.setName(text, name_id, 3, 1, 0x409)
        # STAT is for families that vary, and it has no name for the in-between
        # weights. Windows then takes them for regular and thickens them, so
        # test pictures wouldn't match the phone.
        font["OS/2"].usWeightClass = CLASSES[style]
        if "STAT" in font:
            del font["STAT"]
        font.save(OUT / file)
        size = (OUT / file).stat().st_size
        print(f"{file}: {size // 1024} KB, {len(font.getBestCmap())} letters")


if __name__ == "__main__":
    make(sys.argv[1], ANYBODY)
    make(sys.argv[2], ANEK)
