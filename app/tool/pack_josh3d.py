"""Packs 3D Josh's rendered frames into the app's clips.

Run from app/ after the renders in ../design/josh3d change:

    python tool/pack_josh3d.py

It reads:
- ../design/josh3d/frames/<move>/NNN.webp: the intro's big clips, 24 a second;
- ../design/josh3d/app/<build>/<move>/NNN.webp and manifest.json: the clips
  for every screen, 12 a second, in four builds.

It writes:
- assets/josh3d/hero/<move>.webp and assets/josh3d/<build>/<move>.webp,
  each one animated WebP;
- lib/widgets/josh_clips.g.dart: every clip's frames, speed, size and the
  frame to hold still on.

Every frame of a set is cropped to the same box round Josh, so he stands in
the same place whichever clip plays. The soft shadow is faded out where the
box cuts it.
"""

import json
from pathlib import Path

from PIL import Image, ImageChops

APP = Path(__file__).resolve().parent.parent
DESIGN = APP.parent / "design" / "josh3d"
OUT = APP / "assets" / "josh3d"
DART = APP / "lib" / "widgets" / "josh_clips.g.dart"

# The intro's clips, and the frame each holds still on: standing, eyes open.
HERO = {
    "idle": 0,
    "jump": 0,
    "dance": 0,
    "punch": 0,
    "happy": 0,
    "motivated": 0,
}
HERO_FPS = 24


def frames(folder: Path) -> list[Image.Image]:
    files = sorted(folder.glob("*.webp"))
    if not files:
        raise SystemExit(f"no frames in {folder}")
    return [Image.open(f).convert("RGBA") for f in files]


def box(clips: list[list[Image.Image]], margin: int) -> tuple[int, int, int, int]:
    """One crop box for a whole set: round his body in every frame,
    centred on him, with room for his shadow under his feet."""
    left = top = 10**6
    right = bottom = 0
    for clip in clips:
        for im in clip:
            body = im.getchannel("A").point(lambda a: 255 if a > 128 else 0).getbbox()
            if body:
                left, top = min(left, body[0]), min(top, body[1])
                right, bottom = max(right, body[2]), max(bottom, body[3])
    width, height = clips[0][0].size
    centre = (left + right) / 2
    half = max(centre - left, right - centre) + margin
    x0 = max(0, round(centre - half))
    x1 = min(width, round(centre + half))
    return x0, max(0, top - margin), x1, min(height, bottom + margin)


def fade_edges(im: Image.Image, fade: int) -> Image.Image:
    """Fades the alpha to nothing at the box's left and right edges, so a
    cut shadow never shows a hard line."""
    alpha = im.getchannel("A")
    w, h = im.size
    ramp = Image.new("L", (w, 1))
    ramp.putdata([round(255 * min(1, x / fade, (w - 1 - x) / fade)) for x in range(w)])
    ramp = ramp.resize((w, h))
    im.putalpha(ImageChops.multiply(alpha, ramp))
    return im


def save(clip: list[Image.Image], crop, fps: int, path: Path, quality: int) -> int:
    out = [fade_edges(im.crop(crop), fade=10) for im in clip]
    path.parent.mkdir(parents=True, exist_ok=True)
    out[0].save(
        path,
        "WEBP",
        save_all=True,
        append_images=out[1:],
        duration=round(1000 / fps),
        loop=0,
        quality=quality,
        alpha_quality=70,
        method=6,
        minimize_size=True,
    )
    return path.stat().st_size


def main() -> None:
    manifest = json.loads((DESIGN / "app" / "manifest.json").read_text())

    hero = {move: frames(DESIGN / "frames" / move) for move in HERO}
    hero_box = box(list(hero.values()), margin=6)
    app = {
        (c["build"], c["move"]): frames(DESIGN / "app" / c["build"] / c["move"])
        for c in manifest["clips"]
    }
    app_box = box(list(app.values()), margin=4)

    total = 0
    lines = []
    hw, hh = hero_box[2] - hero_box[0], hero_box[3] - hero_box[1]
    for move, rest in HERO.items():
        clip = hero[move]
        total += save(clip, hero_box, HERO_FPS, OUT / "hero" / f"{move}.webp", 72)
        lines.append(
            f"  '{move}': JoshClip('assets/josh3d/hero/{move}.webp', "
            f"fps: {HERO_FPS}, frames: {len(clip)}, rest: {rest}, "
            f"width: {hw}, height: {hh}),"
        )
    hero_dart = "\n".join(lines)

    lines = []
    aw, ah = app_box[2] - app_box[0], app_box[3] - app_box[1]
    for c in manifest["clips"]:
        key = f"{c['build']}/{c['move']}"
        clip = app[(c["build"], c["move"])]
        if len(clip) != c["frames"]:
            raise SystemExit(f"{key}: {len(clip)} frames, the manifest says {c['frames']}")
        total += save(clip, app_box, c["fps"], OUT / f"{key}.webp", 70)
        lines.append(
            f"  '{key}': JoshClip('assets/josh3d/{key}.webp', "
            f"fps: {c['fps']}, frames: {c['frames']}, rest: {c['rest']}, "
            f"width: {aw}, height: {ah}),"
        )
    app_dart = "\n".join(lines)

    DART.write_text(
        "// Written by tool/pack_josh3d.py from design/josh3d. Don't edit it by\n"
        "// hand: change the renders and run the tool again.\n\n"
        "part of 'josh_clips.dart';\n\n"
        "const _heroClips = <String, JoshClip>{\n"
        f"{hero_dart}\n"
        "};\n\n"
        "const _appClips = <String, JoshClip>{\n"
        f"{app_dart}\n"
        "};\n",
        encoding="utf-8",
    )
    print(f"hero box {hero_box} ({hw}x{hh}), app box {app_box} ({aw}x{ah})")
    print(f"{len(HERO) + len(app)} clips, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    main()
