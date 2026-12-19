# Art brief: glossy "candy" tiles for a puzzle app's home screen

Generate ORIGINAL images with your image generation tool and save each one as a PNG in THIS folder with exactly
the file names below. Do not write any code. When done, list the files you saved.

## The look we want
The app icon shows chunky rounded-square tiles that look like glossy hard candy / jelly sweets: a vivid, almost flat
colour; a soft, puffy, pillow-like bevel all around the edge (lighter on the top-left, a little darker on the
bottom-right); a thin bright specular line along the top edge; a soft wet-looking white highlight band across the
upper part; and a visible darker "thickness" lip along the bottom edge, as if the tile were a thick slab of candy.
Clean modern mobile-game rendering, smooth, no noise, no texture, no outlines.

## Strict rules (the images will be sliced and stretched by the app)
- NO text, NO letters, NO symbols, NO icons on the tiles. Just the empty candy tile.
- Colour: coral, based on #D9604F but more saturated and luminous (a juicy coral like #F2674F). One colour only.
- The tile must be perfectly straight (not rotated), centred, seen exactly from the front, with ~8% empty margin.
- The image will be stretched with 9-slice scaling: everything that is special (corner curves, bevel) must live
  near the edges; the MIDDLE of each side must be perfectly uniform along its length. The top highlight band must
  run evenly across the whole width (no blob or reflection in just one place), and the face in the middle must be a
  smooth even colour that can be stretched horizontally and vertically without visible change.
- Background: TRANSPARENT. If you cannot produce real transparency, use a perfectly flat pure magenta #FF00FF
  background with NO drop shadow, glow, gradient or texture on it (it will be keyed out). No magenta inside the tile.
  Do not draw any shadow outside the tile: the app adds its own.

## Files
1. `trocitos_tile.png` — 1024×1024. A rounded square tile, corner radius about 28% of its side.
2. `trocitos_card.png` — 1536×1024. A wide rounded rectangle (about 3 : 1, width to height), same finish, same
   colour, corner radius about 24% of its height, bevel and lip the same absolute thickness as in the square tile.
