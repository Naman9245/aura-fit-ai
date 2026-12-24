# Josh and Jeet in 3D: the shared spec

Two original characters for AURA FIT AI, from the owner's own sheets:

- `reference/josh.webp`: **Josh**, the round one. He's the app's companion from day 1.
- `reference/jeet.webp`: **Jeet**, the slim one. He joins at a 60-day streak.

Each sheet shows four poses: working out, happy, sad and dancing. The sheets are the design, so match them.

Josh and Jeet are built separately and then animated together in one scene. Everything here is the same for both unless it says otherwise. Don't edit this file: if something in it can't work, say so in your pull request.

They replace the panda in `design/josh3d`. His script, `app/tool/josh3d/build_josh.py`, is worth reading first for the render settings, the shadow catcher, the denoiser and the WebP step, but these two need a different body: one soft skin on a skeleton, not separate parts.

## Units
1 Blender unit is 1 metre. Z is up, he faces -Y (the camera), and his origin is on the ground between his feet. `.L` is his own left, at +X.

## Body
One smooth shape with no neck: the head is the top of the body. The arms and legs flow out of it with no crease or seam.

`t` runs from the top of the body (0) to its underside (1). Half width in metres, seen from the front:

| t | 0.02 | 0.05 | 0.10 | 0.15 | 0.20 | 0.25 | 0.30 | 0.40 | 0.50 | 0.60 | 0.70 | 0.80 | 0.86 | 0.93 | 0.97 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Josh | .133 | .197 | .267 | .304 | .332 | .351 | .363 | .402 | .459 | .481 | .495 | .474 | .438 | .36 | .27 |
| Jeet | .118 | .171 | .222 | .243 | .253 | .259 | .259 | .260 | .275 | .284 | .300 | .307 | .293 | .24 | .17 |

| | Josh | Jeet |
|---|---|---|
| Height, standing | 1.36 | 1.60 |
| Body, underside to top | 0.12 to 1.36 | 0.13 to 1.60 |
| Depth, against the width | 0.93, the tummy a little forward | 0.95 |
| Eyes: height, half the gap | 1.06, 0.150 | 1.30, 0.109 |
| One open eye, width x height | 0.070 x 0.087 | 0.065 x 0.079 |
| Mouth: height, flat width, laughing | 1.015, 0.055, 0.128 x 0.070 | 1.247, 0.060, 0.110 x 0.062 |
| Shoulder: height, x | 0.84, 0.40 | 0.91, 0.24 |
| Arm: length outside the body | 0.42 | 0.43 |
| Arm radius: shoulder, wrist, hand | 0.115, 0.095, 0.100 | 0.070, 0.060, 0.066 |
| Leg: x, radius, length showing | 0.21, 0.143, 0.12 | 0.12, 0.080, 0.13 |
| Foot: width, length, height | 0.27, 0.30, 0.11 | 0.18, 0.22, 0.09 |

These were measured from the sheets, so trust the sheet when the two disagree. Hands are mittens with one small thumb bump. Feet are short and rounded with flat soles.

## Face
- **Eyes:** plain glossy black ovals (`#0B0C14`) that sit slightly proud of the skin, with one soft highlight. No whites.
- **Mouth:** a tiny line, a smile, or an open laugh with a darker blue inside (`#1B2FB0`). No teeth and no tongue.
- **Brows:** only for sad and determined.
- No nose, ears or hair.

## Material
A satin vinyl toy: smooth, no texture and no outline, soft broad highlights and a little light bleeding through the skin.

Start from `#2F4BE0` at roughness 0.45. Then adjust until the lit body reads like the sheet: about `#3955DC` in the middle, `#7A91F1` in the highlights and `#2036B6` in the shade.

Gear, only in the moves that use it:
- a white towelling headband (`#F6F7FC`);
- a dumbbell with white plates and, for Josh, a dark handle (`#33384E`); Jeet's is all white;
- white headphones with periwinkle pads (`#8E8FF2`);
- a white towel;
- a sweat drop and a tear, clear pale blue;
- a periwinkle mat and a folded towel, only in the four pose stills.

Confetti, stars and music notes aren't rendered: the app draws those.

## Camera, light and shadow
- **Camera:** 70 mm on a 36 mm sensor, front on, 1.05 m up and tilted down about 5 degrees. The same position, angle and lens for both characters.
- **Scale:** 273 pixels to the metre at his depth, for both, so Jeet really is taller. Only the canvas differs: 480 x 480 for Josh and 560 x 560 for Jeet. The ground line is 40 px above the bottom edge, and his origin is centred.
- **Light:** bright and soft, as on the sheets. A big key from the upper right in front, a big fill from the left, a soft rim from behind, and a pale lilac sky (`#DDE3F5`).
- **Background:** transparent, with a soft contact shadow in the alpha that falls to the left. Tint the shadow blue (`#3A49B8`), never grey or black.

## Skeleton
One armature per character, named `Josh_rig` or `Jeet_rig`, in a collection named `Josh` or `Jeet`, so another file can append the whole character.

Bones, the same names in both:

`root`, `hips`, `spine.01`, `spine.02`, `head`, `upper_arm.L/R`, `forearm.L/R`, `hand.L/R`, `thigh.L/R`, `shin.L/R`, `foot.L/R`, and the controls `ik_hand.L/R` and `ik_foot.L/R`.

- The arms bend in a smooth curve, like noodles, with no sharp elbow (bendy bones are one way).
- The whole body bends and leans like a bean, as in the sad and dancing poses.
- It has to take strong squash and stretch and keep its volume: later, Josh gets squashed flat against the glass.

One way to get the soft joins: model the parts, join them with a voxel remesh in the rest pose, smooth the joins, then skin the single mesh and add a Corrective Smooth.

## Controls
Custom properties on the armature object, the same names in both, from 0 to 1 unless it says otherwise. They can be keyed, and drivers do the rest.

| | |
|---|---|
| Gaze | `look_x`, `look_y` (-1 to 1: the eyes slide a little on the face), `blink` |
| Eyes | `eyes_happy` (thick arches), `eyes_shut` (asleep), `eyes_squeeze` (> <), `eyes_wide` (alarmed) |
| Mouth | `mouth_smile`, `mouth_laugh`, `mouth_sad`, `mouth_oh`; all at 0 is the tiny line |
| Brows | `brows_sad`, `brows_firm` |
| Drops | `tear`, `sweat` |
| Gear | `gear_headband`, `gear_headphones`, `gear_dumbbell`, `gear_towel` |

## Moves
At 24 fps. Every one loops without a jump, with real weight: squash and stretch, follow-through in the arms, a tummy that settles a beat late. Save each as an action named `josh.idle`, `jeet.idle` and so on.

| Move | Frames | What he does |
|---|---|---|
| `idle` | 48 | Breathes, blinks once, sways a little. |
| `wave` | 36 | A big friendly hello with his right arm, smiling. |
| `talk` | 72 | Explains something with both hands, his mouth moving, his gaze going to you and to the side. |
| `workout` | 48 | The sheet's pose: headband on, curling the dumbbell, a sweat drop rolling. |
| `happy` | 36 | The sheet's pose: crouches, jumps with both arms up, lands, settles. |
| `dance` | 48 | The sheet's pose: headphones on, rocking from foot to foot, one arm up and then the other. |
| `sad` | 72 | The sheet's pose: sits slumped with his towel, a tear rolling, one small sniff. |
| `sleep` | 72 | Sits asleep, his head sinking and nodding back up. |
| `walk` | 24 | Walks on the spot, turned about 35 degrees to the camera's right. |
| `run` | 16 | Runs on the spot, turned about 60 degrees to the camera's right, arms pumping. Josh bounces; Jeet is light. |

Each has a rest frame: the one to hold as a still, on the ground and not mid-blink.

## What each session delivers
For Josh (Jeet's is the same with `jeet`):

- `app/tool/duo3d/josh.py`: builds him, his skeleton, his moves, the renders and the sheets. It stands alone and imports nothing of Jeet's.
- `design/duo3d/josh/josh.blend`: the character, with every move as an action. Made with Blender 5.3 (`pip install bpy==5.3.0 Pillow`; download.blender.org is blocked in the cloud).
- `design/duo3d/josh/match.png`: his four sheet poses, each next to its tile from the reference, at the same size.
- `design/duo3d/josh/clips/<move>/NNN.webp`: every frame with alpha, quality 80.
- `design/duo3d/josh/manifest.json`: `fps`, `px_per_m`, `canvas`, `ground` (the 40 px), and for each clip its `move`, `frames`, `seconds` and `rest`.
- `design/duo3d/josh/sheet.png`: the rest frame of every move, half on `#E8ECFB` and half on `#0628FD`.
- `design/duo3d/josh/preview.gif`: the moves one after another, under 3 MB.

## Checks
- Next to its tile in `match.png`, each pose reads as the same character: outline, face, limbs, colour and light.
- No crease, seam or pinch where the limbs join, in any move. Hands and props never sink into the body.
- The last frame of every loop flows into the first.
- No pale or dark fringe round him on `#E8ECFB` or on `#0628FD`.
