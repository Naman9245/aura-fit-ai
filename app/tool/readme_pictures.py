"""Makes the README's pictures, in docs/pictures. Run it from app/:

    python tool/readme_pictures.py                  # all of them, in about ten minutes
    python tool/readme_pictures.py pages            # only the pages, or art, or clips
    python tool/readme_pictures.py clips --drawn    # from what was drawn last time

It has the app draw itself first, with made-up data: every page
(tool/screenshots_test.dart), Josh and Jeet (tool/readme_art_test.dart), and
each clip frame by frame (tool/clips), all to build/. Then it puts the pages
of each part of the app on a card, and joins the frames into clips that show
each tap.

A card comes in two shapes, and the README picks one by the width of the
screen: four pages across, or two across (-tall) for a phone.

Needs Pillow.
"""

import argparse
import json
import os
import shutil
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BUILD = Path("build")
OUT = Path("../docs/pictures")
LETTERS = "assets/fonts/AnekLatin-Bold.ttf"

# As in lib/core/theme/aura_colors.dart.
WHITE = (0xFF, 0xFF, 0xFF)
ICE = (0xE8, 0xED, 0xFE)
MIST = (0xD3, 0xDC, 0xFD)
INK = (0x06, 0x0A, 0x33)

# Each part of the app: what its pages are called, and which screenshots they
# are.
CARDS = {
    "four-tabs": [
        ("Today", "20_today"),
        ("Train", "26_train"),
        ("Food", "22_food"),
        ("Progress", "27_pending_road"),
    ],
    "getting-started": [
        ("Josh says hello", "01_hello"),
        ("Six questions", "05b_body"),
        ("Your plan", "08_plan"),
        ("Your streak", "09_streak"),
    ],
    "today": [
        ("The day so far", "20_today"),
        ("Goals and cards", "21_today_more"),
        ("The next meal", "21a_today_end"),
        ("Water", "40_water"),
    ],
    "food": [
        ("Type it or say it", "22_food"),
        ("AI reads it, you check it", "39_check"),
        ("Build a plate", "30_log_start"),
        ("Portions and oil", "34_dish"),
        ("One card for eggs", "32_eggs"),
        ("Build an omelette", "33_omelette"),
        ("Added as you go", "35_tray"),
        ("The day's meals", "23_food_meals"),
    ],
    "train": [
        ("Today's workout", "26_train"),
        ("Set by set", "27a_workout_rest"),
        ("How to do it", "27b_how_to"),
        ("Done", "27c_workout_done"),
        ("Set it up", "26d_training_sheet"),
        ("Make it yours", "26b_edit_workout"),
        ("115 exercises", "26c_exercise_picker"),
        ("Rest days", "26z_train_rest"),
    ],
    "progress": [
        ("The road to day 60", "27_pending_road"),
        ("Calendar and weight", "25_progress_weight"),
        ("Any day again", "24a_progress_day"),
        ("Weighing in", "41_weigh_in"),
    ],
    "account": [
        ("Only on this phone", "50_account_local"),
        ("My details", "51_my_details"),
        ("The working, shown", "55_how"),
        ("Signing in", "56_sign_in"),
    ],
    "jeets-app": [
        ("Jeet on Today", "60_jeet_today"),
        ("Training with Jeet", "63_jeet_train"),
        ("The road to 365", "62_jeet_progress"),
        ("A workout done", "65_jeet_workout_done"),
    ],
}

# Each clip: what it's called, and the parts it was filmed in (tool/clips).
CLIPS = {
    "opening": ("The opening", ["opening_1", "opening_2", "opening_3", "opening_4"]),
    "log-a-meal": ("Logging lunch", ["log_a_meal"]),
    "streak-day": ("A day that counts", ["streak_day"]),
    "day-60": ("Day 60", ["day_sixty_1", "day_sixty_2"]),
}
FRAME_MS = 50
LAST_MS = 1400


def save(name: str, picture: Image.Image) -> str:
    """As WebP: it looks the same as PNG here, at a third of the size."""
    path = OUT / f"{name}.webp"
    picture.save(path, quality=92, method=6, alpha_quality=100)
    return f"{name}: {path.stat().st_size / 1000:.0f} KB"


@lru_cache
def corners(w: int, h: int, radius: float, line: float = 0) -> Image.Image:
    """A mask of a round-cornered box, or of a [line] just inside its edge."""
    k = 4  # drawn bigger first, for a smooth edge
    mask = Image.new("L", (w * k, h * k), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, w * k - 1, h * k - 1),
        radius * k,
        **({"outline": 255, "width": round(line * k)} if line else {"fill": 255}),
    )
    return mask.resize((w, h), Image.LANCZOS)


def phone(page: Image.Image) -> Image.Image:
    """The page with round corners and a thin line round it, clear outside."""
    w, h = page.size
    out = page.convert("RGB")
    out.paste(MIST, (0, 0), corners(w, h, w * 0.075, w * 0.006))
    out.putalpha(corners(w, h, w * 0.075))
    return out


def card(w: int, h: int, radius: float) -> Image.Image:
    """An ice card, clear outside its corners, so it looks right on a light
    page and a dark one."""
    out = Image.new("RGBA", (w, h), (*ICE, 255))
    out.putalpha(corners(w, h, radius))
    return out


def title(picture: Image.Image, text: str, middle: float, y: float, size: float):
    ImageDraw.Draw(picture).text(
        (middle, y),
        text,
        font=ImageFont.truetype(LETTERS, size),
        fill=(*INK, 255),
        anchor="mm",
    )


def make_card(name: str, across: int) -> str:
    """The pages of one part of the app, with their names, on a card."""
    pages = CARDS[name]
    k = 2  # real pixels to one of the README's
    width, side, gap = (880, 24, 18) if across == 4 else (440, 18, 16)
    top, between = 46, 22
    w = (width - side * 2 - gap * (across - 1)) / across
    h = w * 915 / 412
    rows = -(-len(pages) // across)
    height = rows * (top + h) + (rows - 1) * (between - 14) + side
    out = card(round(width * k), round(height * k), 32 * k)
    for i, (words, shot) in enumerate(pages):
        x = side + (i % across) * (w + gap)
        y = (i // across) * (top + h + between - 14)
        title(out, words, (x + w / 2) * k, (y + top / 2 + 2) * k, 15.5 * k)
        page = Image.open(BUILD / "screenshots" / f"{shot}.png").convert("RGB")
        page = phone(page.resize((round(w * k), round(h * k)), Image.LANCZOS))
        out.alpha_composite(page, (round(x * k), round((y + top) * k)))
    return save(name if across == 4 else f"{name}-tall", out)


def make_art(name: str) -> str:
    return save(name, Image.open(BUILD / "readme" / f"{name}.png").convert("RGBA"))


def tapped(frame: Image.Image, x: float, y: float, since: int) -> Image.Image:
    """The frame with a fingertip at x, y: coming down before the tap, and a
    ring that opens and fades after it. [since] counts frames from the tap,
    whose own is the first one after it."""
    if not -5 <= since <= 5:
        return frame
    k = 3
    unit = frame.width / 412
    if since < 0:
        up = -since - 1
        r, fill, line = 17 + up * 2.5, 70 - up * 14, 200 - up * 40
    else:
        r, fill, line = 21 + since * 4, 0, round(200 * (1 - (since + 1) / 7))
    r *= unit
    box = (int(x - r - 4), int(y - r - 4), int(x + r + 5), int(y + r + 5))
    w, h = box[2] - box[0], box[3] - box[1]
    spot = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
    draw = ImageDraw.Draw(spot)
    cx, cy = (x - box[0]) * k, (y - box[1]) * k
    circle = (cx - r * k, cy - r * k, cx + r * k, cy + r * k)
    # White outside and dark inside, so it shows on blue keys and white pages.
    draw.ellipse(
        tuple(v + d * 1.6 * unit * k for v, d in zip(circle, (-1, -1, 1, 1))),
        outline=(*WHITE, line),
        width=round(1.8 * unit * k),
    )
    draw.ellipse(
        circle, fill=(*INK, fill), outline=(*INK, line), width=round(2 * unit * k)
    )
    spot = spot.resize((w, h), Image.LANCZOS)
    out = frame.convert("RGBA")
    out.alpha_composite(spot, (max(box[0], 0), max(box[1], 0)))
    return out.convert("RGB")


def frames_of(words: str, parts: list[str]) -> list[Image.Image]:
    """Every frame of a clip, one part after another, with its taps, on a card
    that says what it is."""
    frames, taps = [], []
    for part in parts:
        reel = BUILD / "clips" / part
        clip = json.loads((reel / "clip.json").read_text())
        start = len(frames)
        for i in range(clip["frames"]):
            frames.append(Image.open(reel / f"{i}.png").convert("RGB"))
        scale = frames[-1].width / clip["width"]
        taps += [(start + at, x * scale, y * scale) for at, x, y in clip["taps"]]
    w, h = frames[0].size
    side, top = round(w * 0.06), round(w * 0.2)
    empty = card(w + side * 2, top + h + side, w * 0.12)
    title(empty, words, empty.width / 2, top * 0.53, w * 0.082)
    out = []
    for i, frame in enumerate(frames):
        for at, x, y in taps:
            frame = tapped(frame, x, y, i - int(at))
        picture = empty.copy()
        picture.alpha_composite(phone(frame), (side, top))
        out.append(picture)
    return out


def make_clip(name: str) -> str:
    frames = frames_of(*CLIPS[name])
    # Where it ends, for people who'd rather not have things move.
    save(f"{name}-still", frames[-1])
    path = OUT / f"{name}.webp"
    frames[0].save(
        path,
        save_all=True,
        append_images=frames[1:],
        duration=[FRAME_MS] * (len(frames) - 1) + [LAST_MS],
        loop=0,
        quality=72,
        alpha_quality=90,
        method=4,
        minimize_size=True,
    )
    seconds = (FRAME_MS * (len(frames) - 1) + LAST_MS) / 1000
    size = path.stat().st_size / 1000
    return f"{name}: {len(frames)} frames, {seconds:.1f} s, {size:.0f} KB"


def draw(kinds: list[str]) -> None:
    """Has the app draw itself: up to four files at once, so it doesn't take
    over the computer."""
    files = {
        "pages": "tool/screenshots_test.dart",
        "art": "tool/readme_art_test.dart",
        "clips": "tool/clips",
    }
    done = subprocess.run(
        [
            shutil.which("flutter") or "flutter",
            "test",
            "--concurrency=4",
            *(files[kind] for kind in kinds),
        ],
        # Pages only at normal text, and clips at the size they're shown.
        env={**os.environ, "SHOTS_TEXT": "1", "FRAMES_SHARP": "0.8"},
        check=False,
    )
    if done.returncode:
        sys.exit("The app couldn't draw everything, so docs/pictures is as it was.")


def main() -> None:
    parser = argparse.ArgumentParser(description="Makes the README's pictures.")
    parser.add_argument("kinds", nargs="*", metavar="pages | art | clips")
    parser.add_argument("--drawn", action="store_true", help="don't draw them again")
    args = parser.parse_args()
    kinds = args.kinds or ["pages", "art", "clips"]
    if unknown := set(kinds) - {"pages", "art", "clips"}:
        parser.error(f"there's no {', '.join(sorted(unknown))}")
    if not args.drawn:
        draw(kinds)

    OUT.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        jobs = []
        if "clips" in kinds:
            jobs += [pool.submit(make_clip, name) for name in CLIPS]
        if "pages" in kinds:
            jobs += [pool.submit(make_card, name, n) for name in CARDS for n in (4, 2)]
        if "art" in kinds:
            art = sorted((BUILD / "readme").glob("*.png"))
            jobs += [pool.submit(make_art, picture.stem) for picture in art]
        for job in jobs:
            print(job.result())
    pictures = list(OUT.iterdir())
    size = sum(picture.stat().st_size for picture in pictures) / 1e6
    print(f"docs/pictures: {len(pictures)} files, {size:.1f} MB")


if __name__ == "__main__":
    main()
