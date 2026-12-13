# Art brief: "Leaks" — a small arcade game for iPhone

Generate a set of ORIGINAL 2D game art images with your image generation tool and save each one as a PNG
in THIS folder with exactly the file names below. Do not write any code. When done, list the files you saved.

## The game
A cozy, slightly moody basement at night. A pipe along the ceiling leaks water drops from 4 joints.
A plumber walks left and right on the floor holding a metal bucket OVER THEIR HEAD to catch the drops,
then empties it into a barrel at either end of the floor. It is our own game: do NOT imitate any existing
game, character or brand (no Nintendo, no Game & Watch look, no Mario-like red cap and moustache).

## Common style for ALL images (they must look like one set)
- Polished modern mobile-game illustration: clean vector shapes, soft shading, gentle highlights,
  subtle rim light, no outlines thicker than 2 px, no text, no logos, no watermark, no signature.
- Palette: night-blue and plum basement tones (#2A2331, #3A3142, #1F3A4A), warm brick, steel greys
  (#8D97A8, #5E687A), water in light blue (#6FB7F2) with white glints, accents in warm yellow (#F2C14E)
  and teal (#3FD3C6).
- Light comes from the upper right (a small moonlit window).
- Sprites: front view, centred, the whole object inside the canvas with ~6% empty margin, on a
  TRANSPARENT background. If you cannot produce real transparency, use a perfectly flat, pure magenta
  #FF00FF background with NO shadow, gradient or texture on it (it will be keyed out), and never use
  magenta inside the sprite itself.

## Files
1. `bg_basement.png` — portrait 1024×1536, NO transparency. Basement interior, straight-on view:
   brick wall with damp stains, a small barred window with moonlight in the upper right, a wooden shelf
   with jars on the left, maybe a boiler or old crates in the shadows near the walls. The TOP 14% is a
   dark ceiling band (concrete) left EMPTY (the game draws the pipe there). The floor (grey tiles seen in
   slight perspective) starts at exactly 86% of the height and runs to the bottom. Keep the middle of the
   wall calm and fairly dark (gameplay happens there): no people, no barrels, no pipe, no drops.
2. `plumber.png` — 1024×1024 sprite. Full-body friendly plumber character, gender-neutral, teal overalls,
   yellow hard hat, sturdy boots, standing facing the viewer, BOTH arms raised holding an EMPTY grey metal
   bucket above their head. The bucket is seen slightly from above so its round opening (empty inside,
   no water) is clearly visible and is the topmost thing in the image. Feet at the bottom of the figure.
3. `plumber_soaked.png` — same character, same pose, same size and framing as `plumber.png`, but
   drenched and startled (water splashing on the hard hat, eyes wide). Keep it as identical as possible
   to plumber.png apart from that.
4. `barrel.png` — 512×512 sprite. Open wooden barrel with metal hoops, seen slightly from above, the top
   opening showing dark water inside. Upright, centred.
5. `drop.png` — 256×256 sprite. A single glossy water droplet (classic teardrop, point up), light blue
   with a white glint.
6. `splash.png` — 512×256 sprite. A flat water puddle with a small splash crown, seen from the side
   (wide and low), light blue.
7. `joint.png` — 256×256 sprite. A brass pipe coupling/valve joint seen from the front, horizontal
   orientation (as if a horizontal pipe passes through it left to right), with a small dripping lip
   underneath. Only the joint, no pipe segments.
