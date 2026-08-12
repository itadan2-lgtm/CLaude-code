---
name: pixel-art
description: Draw pixel art, sprites and animated sprites directly - 8-bit/16-bit icons, characters, items, tilesets, avatars, and looping GIF animations. Use whenever someone asks for pixel art, a sprite, a retro or 8-bit/16-bit style image, a game character/item/icon, an animated sprite or sprite sheet, a pixel avatar, or wants an existing image turned into pixel art. Also use to edit, recolour, resize or animate pixel art that already exists.
---

# Pixel art

Pixel art is the one visual medium you can author directly. A sprite is a small
grid of deliberate colour choices, and a grid of characters is text. Write the
text, render it, look at the result, fix it.

Do not describe a sprite and hand it off. Draw it.

## Say what it will cost before you start

Effort scales steeply with canvas area, and a request for "a detailed boss" is
not the same job as "an icon". State the budget up front, and confirm before
spending the big one.

| Size | Revision rounds | Realistically |
| --- | --- | --- |
| 8x8 - 16x16 | 1-2 | a couple of minutes; the workflow below is cheap and reliable here |
| 24x24 - 32x32 | 2-4 | five to ten minutes |
| 48x48 and up | 5+ | twenty minutes or more |

Above 32x32 the size only pays off if you also spend what it demands: a pose
rather than a front-on stance, asymmetry, hand-placed shading, and hue-shifted
ramps. A large sprite with formula shading and mirrored symmetry costs the full
twenty minutes and still looks cheap — you get the price of detail without the
detail.

So when someone asks for a big, detailed character: tell them the rough cost,
say what you plan to do with the space, and let them choose. Do not silently
start a twenty-minute job.

## Draw the grid, do not generate it

Write the pixel rows literally, by hand. A script that fills row-spans and
shades from a formula looks like a shortcut and is the opposite of one:

- **Every fix becomes global.** A wrong pixel means changing a parameter,
  regenerating the whole sprite and re-checking all of it. Ten local edits turn
  into ten full rebuilds.
- **Formula shading bands.** Rules like "the first two pixels are dark, the
  third is mid" produce flat stacked slabs, which is exactly the banding error
  `references/technique.md` tells you to avoid.
- **Most of the bugs are not art bugs.** Cropping shifts your row indices,
  carved edges slice a shape into pieces, a rim width leaves no room for the
  colour underneath. You pay for debugging a generator instead of drawing.

Author the grid once, then edit it locally with `patch` (see Revising). Reach
for a script only for genuinely repetitive geometry — a tiling pattern, an
ellipse sweep for a spin cycle — never for a character.

## The tool

`scripts/pixelart.py` (in this skill's directory) turns a `.pxa` text file into
PNGs, animated GIFs and sprite sheets. Pure Python 3, no packages to install.

```bash
PIXELART=<this skill's directory>/scripts/pixelart.py

python3 $PIXELART new sprite.pxa --size 16x16 --palette sweetie16
python3 $PIXELART check sprite.pxa                  # validate + describe
python3 $PIXELART preview sprite.pxa                # look at it in the terminal
python3 $PIXELART render sprite.pxa -o sprite.png --scale 12
python3 $PIXELART animate sprite.pxa -o sprite.gif  # multi-frame files
python3 $PIXELART sheet sprite.pxa -o sheet.png --json
python3 $PIXELART import photo.png -o photo.pxa --size 32
python3 $PIXELART inspect existing-sprite.png       # PNG back into editable text
python3 $PIXELART palettes                          # list built-in palettes
```

If the skill is installed as a plugin, use
`${CLAUDE_PLUGIN_ROOT}/skills/pixel-art/scripts/pixelart.py`.

## The source format

```
name: slime
scale: 12          # default upscale factor when rendering
delay: 260         # default frame delay in ms

palette:
  . transparent
  k #123a2a
  g #2fa055
  l #5fd47a

frame idle-1
  ....kkkk....
  ..kkllggkk..
  ..kgggggdk..
  ...kkkkkk...
```

One character per pixel. `.` is transparent by convention. Every row in a file
must be the same width, and every frame the same size. Colours accept
`#rgb`, `#rrggbb`, `#rrggbbaa`, `transparent`, plain names like `red`, and
`@pico8:11` to pull entry 11 from a built-in palette.

Full spec and every CLI flag: `references/format.md`.

## Workflow

1. **Pick a size.** 16x16 for an icon or item, 24x24 or 32x32 for a character
   with a face, 8x8 for a tiny tile. Bigger is not better: a 32x32 sprite needs
   four times the pixels of a 16x16 to be decided, and vagueness shows.

2. **Pick a palette.** 4-16 colours. Run `palettes` and use a built-in unless
   the request implies specific colours. A tight palette is what makes pixel art
   look like pixel art rather than a small photo.

3. **Write the silhouette first**, in one flat colour, and check that the shape
   alone is recognisable. Everything else is decoration on top of this.

4. **Add the outline, then shade** — see `references/technique.md`. Two or three
   values per hue is usually enough.

5. **Look at your work.** This is the step that matters:

   ```bash
   python3 $PIXELART render sprite.pxa -o /tmp/check.png --scale 12
   ```

   Then read `/tmp/check.png` with the Read tool. You will see the rendered
   image. Compare it against what you intended, fix the pixels that are wrong,
   and render again. Two or three rounds is normal; the first pass is rarely
   right.

   `preview` prints to the terminal for a quick check, and
   `render --guides` adds a numbered grid when you need to count cells to land
   an edit on an exact coordinate.

6. **Deliver.** Render a final PNG at a scale that makes it comfortable to look
   at (10-16x for a 16x16 sprite), and send it to the user with SendUserFile.
   Keep the `.pxa` next to it — that is the editable source, and it is what
   makes the next request ("give it a hat") a two-line change.

## Revising

Never redraw a sprite to change part of it. `patch` writes a small block at an
exact coordinate, leaving everything else alone:

```bash
# fix two pixels of the mouth
python3 $PIXELART patch sprite.pxa --at 21,24 --rows "kk,wk"

# '?' means "leave whatever is underneath"
python3 $PIXELART patch sprite.pxa --at 8,12 --rows "?k?,kwk,?k?"

# stamp a part from another file; colours are matched, so the palettes merge
python3 $PIXELART patch sprite.pxa --at 17,10 --from parts/face-vampire.pxa --outline k

# check before committing to it
python3 $PIXELART patch sprite.pxa --at 4,4 --fill e --size 6x3 --dry-run
```

By default a patch applies to every frame, which is what you want for a fix.
Pass `--frame NAME` to change one frame of an animation.

`mirror` copies one half onto the other, for drafting a symmetric shape:

```bash
python3 $PIXELART mirror sprite.pxa --source left
```

Draft with it, then break the symmetry by hand — a perfectly mirrored character
reads as a logo, not a creature.

Reusable components live in `parts/`. When you draw a good face, hand or prop,
save it there; `patch --from` will stamp it into any future sprite regardless of
which palette characters either file uses.

## Getting the grid right

Rows must be exactly equal length. When a row is one character short the file
will not validate, so run `check` after every edit — it reports the row and
column of any problem.

- **Count in blocks.** Write a 16-wide row as four groups of four while drafting.
- **Mirror for symmetry.** Build the left half, then reverse it. A sprite that is
  one pixel off-centre reads as broken.
- **Odd widths centre cleanly**, even widths do not. A 15-wide canvas has a true
  middle column; a 16-wide one has a seam.
- **Never anti-alias by accident.** Every pixel is a decision. If a colour
  appears in one lonely pixel, it is usually a mistake.

## Animation

Add more `frame` blocks. Every frame is the same size, so movement is a matter of
moving pixels, not moving the canvas.

```
frame idle-1 delay=260
...
frame idle-2 delay=180
...
```

Then `animate` writes a looping GIF. Useful frame counts: 2 for an idle bob or a
blink, 4 for a spin or a bounce, 6-8 for a walk cycle. Fewer frames with bigger
changes beat more frames with timid ones.

`references/technique.md` covers squash and stretch, walk cycles and timing.

## Converting an existing image

`import` downsamples and quantises any PNG into a `.pxa` file:

```bash
python3 $PIXELART import photo.png -o photo.pxa --size 48 --colors 16
```

The result is a starting point, not a finished sprite — automated conversion
produces mush at the edges. Clean up the silhouette by hand afterwards, which is
easy because the output is text.

## Examples

`examples/heart.pxa` (16x16 shaded icon), `examples/mushroom.pxa` (two materials
sharing one outline), `examples/slime.pxa` (2-frame idle), `examples/coin.pxa`
(4-frame spin). Read them before drawing your first sprite — they show the amount
of shading a small canvas actually wants.

## References

- `references/format.md` - the `.pxa` grammar and the full CLI reference
- `references/technique.md` - silhouette, outlines, shading, hue shifting,
  dithering, anti-aliasing, animation
- `references/palettes.md` - choosing and building a palette
