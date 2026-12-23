"""Times the drawing of Josh and Jeet on a phone's own graphics chip.

    flutter test tool/time_buddies_test.dart
    python tool/time_buddies.py --keep   # before a change to shaders/buddy.glsl
    python tool/time_buddies.py          # after it

It draws them off the screen, so the phone can stay locked, and nothing is
installed or left behind. With a kept run to compare to, it says how much of
each picture changed. A locked phone's chip saves power, so the times are two
to three times what they are in use: compare them with each other.

It needs adb, Android's NDK, Pillow and numpy.
"""

import os
import pathlib
import shutil
import struct
import subprocess
import sys

import numpy as np
from PIL import Image

APP = pathlib.Path(__file__).parent.parent
WORK = APP / "build" / "time_buddies"
SDK = pathlib.Path(
    os.environ.get("ANDROID_HOME")
    or pathlib.Path(os.environ["LOCALAPPDATA"], "Android", "Sdk")
)
THERE = "/data/local/tmp/time_buddies"
HEAD = """#version 310 es
precision highp float;
precision highp int;
uniform float uHigh;
#define FlutterFragCoord() vec4(gl_FragCoord.x, uHigh - gl_FragCoord.y, 0.0, 1.0)
"""


def adb(*args: str) -> str:
    done = subprocess.run(
        [SDK / "platform-tools" / "adb", *args],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    return done.stdout + done.stderr


def build() -> None:
    clang = sorted(SDK.glob("ndk/*/toolchains/llvm/prebuilt/*/bin/clang*"))
    clang = [c for c in clang if c.stem == "clang"][-1]
    subprocess.run(
        [clang, "--target=aarch64-linux-android31", "-O2", "-o",
         WORK / "time_buddies", APP / "tool" / "time_buddies.c",
         "-lEGL", "-lGLESv3"],
        check=True,
    )
    shared = (APP / "shaders" / "buddy.glsl").read_text(encoding="utf-8")
    shared = shared.replace("#include <flutter/runtime_effect.glsl>\n", "")
    for version in (APP / "shaders").glob("*.frag"):
        code = version.read_text(encoding="utf-8")
        code = code.replace("#version 460 core\n", HEAD)
        code = code.replace('#include "buddy.glsl"\n', shared)
        (WORK / version.name).write_text(code, encoding="utf-8", newline="\n")
    light = Image.open(APP / "assets" / "buddies" / "light.png").convert("RGBA")
    (WORK / "light.rgba").write_bytes(
        struct.pack("<ii", *light.size) + light.tobytes()
    )


def picture(path: pathlib.Path) -> np.ndarray:
    data = path.read_bytes()
    wide, high = struct.unpack("<ii", data[:8])
    pixels = np.frombuffer(data[8:], np.uint8).reshape(high, wide, 4)[::-1]
    pixels = pixels.astype(int)
    return (pixels[:, :, :3] + 255 - pixels[:, :, 3:]).clip(0, 255)


def main() -> None:
    build()
    names = [
        line.split()[0]
        for line in (WORK / "moments.txt").read_text().splitlines()
    ]
    adb("shell", f"mkdir -p {THERE}")
    for file in ["time_buddies", "light.rgba", "moments.txt", "josh.frag",
                 "jeet.frag", "josh_gear.frag", "jeet_gear.frag"]:
        adb("push", str(WORK / file), f"{THERE}/{file}")
    print(adb("shell", f"chmod 755 {THERE}/time_buddies; {THERE}/time_buddies {THERE}"))
    for name in names:
        adb("pull", f"{THERE}/{name}.rgba", str(WORK / f"{name}.rgba"))
    adb("shell", f"rm -r {THERE}")

    kept = WORK / "kept"
    for name in names:
        now = WORK / f"{name}.rgba"
        if "--keep" in sys.argv:
            kept.mkdir(exist_ok=True)
            shutil.copy(now, kept / now.name)
        new = picture(now)
        Image.fromarray(new.astype(np.uint8)).save(WORK / f"{name}.png")
        if (kept / now.name).exists():
            old = picture(kept / now.name)
            if old.shape != new.shape:
                print(f"{name}: another size")
                continue
            changed = np.abs(old - new).max(axis=2)
            print(
                f"{name}: {changed.mean():.2f} of 255 off on average, "
                f"{(changed > 24).mean() * 100:.3f}% of it by a lot"
            )


if __name__ == "__main__":
    main()
