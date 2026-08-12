# pixel-art

A Claude Code skill that lets Claude **draw pixel art directly** — sprites,
icons, tilesets and looping animations — instead of describing one and handing
the job to an image generator.

<p align="center">
  <img src="docs/images/heart.png" width="128" alt="a shaded 16x16 pixel heart">
  <img src="docs/images/mushroom.png" width="128" alt="a 16x16 pixel mushroom">
  <img src="docs/images/slime.gif" width="128" alt="a two-frame slime idle animation">
  <img src="docs/images/coin.gif" width="128" alt="a four-frame spinning coin">
</p>

Every pixel above was placed deliberately, one character at a time, by writing a
text file and rendering it.

## Why this works

A sprite is a small grid of colour choices. A grid of characters is text. So
pixel art is the one visual medium a language model can author natively — the
only missing piece is something that turns the text into an actual image and
lets the model look at what it made.

That is what this repository is:

- a **skill** that teaches Claude the craft (silhouette, palettes, shading,
  jaggies, animation timing) and the workflow;
- a **zero-dependency renderer** that turns the text into PNGs, animated GIFs and
  sprite sheets — pure Python 3 standard library, no Pillow, no install step.

The feedback loop matters more than any of it: Claude renders the sprite, opens
the PNG, sees it, and fixes the pixels that are wrong.

## Install

**As a plugin** (recommended):

```
/plugin marketplace add itadan2-lgtm/CLaude-code
/plugin install pixel-art
```

**As a skill**, for every project:

```bash
git clone https://github.com/itadan2-lgtm/CLaude-code.git
cd CLaude-code
./install.sh            # symlinks into ~/.claude/skills
./install.sh --project  # or install into the current project only
```

**Or just clone it.** The repository carries `.claude/skills/pixel-art`, so
opening this directory in Claude Code activates the skill immediately.

## Use it

Ask, in plain language:

> draw me a 16x16 pixel art mushroom

> make a spinning coin animation for my game

> turn this logo into a 32x32 sprite with a Game Boy palette

> give the slime a hat

Or run the slash command:

```
/pixel-art a 24x24 wizard holding a staff, sweetie16 palette
```

Claude picks a size and palette, writes the source, renders it, looks at the
result, and revises before showing you anything.

## The format

Art is written as `.pxa` — a palette, then a grid, one character per pixel:

```
name: heart
scale: 16

palette:
  . transparent
  k #3a2438   # outline
  d #a2263a   # shadow
  r #d43d51   # base
  l #f26a72   # light
  p #ffb3b8   # rim light
  w #ffffff   # gloss

frame idle
  ....kk....kk....
  ...kwwk..krrk...
  ..kpwplkkrrddk..
  ..kpplllrrrddk..
  ..kplllrrrrddk..
  ..klllrrrrdddk..
  ...kllrrrrddk...
  ....klrrrddk....
  .....krrrdk.....
  ......krdk......
  .......kk.......
```

Because the source is text, editing it is editing text. "Make the outline
warmer" is a one-line change; "add a third frame" is a copy and a nudge. Nothing
about that is true of a PNG.

## The tool

```bash
PIXELART=skills/pixel-art/scripts/pixelart.py

python3 $PIXELART new sprite.pxa --size 16x16 --palette sweetie16
python3 $PIXELART check sprite.pxa            # validate, with row/column errors
python3 $PIXELART patch sprite.pxa --at 21,24 --rows "kk,wk"   # local edit
python3 $PIXELART extract sprite.pxa -o parts/face.pxa --at 16,7 --size 16x19
python3 $PIXELART mirror sprite.pxa --source left
python3 $PIXELART preview sprite.pxa --guides # colour preview in the terminal
python3 $PIXELART render sprite.pxa -o out.png --scale 12
python3 $PIXELART animate sprite.pxa -o out.gif
python3 $PIXELART sheet sprite.pxa -o sheet.png --json
python3 $PIXELART import photo.png -o photo.pxa --size 32
python3 $PIXELART inspect sprite.png -o sprite.pxa
python3 $PIXELART palettes
```

Highlights:

- **`patch` edits in place.** Revising a sprite means changing the pixels you
  meant to change, not regenerating the whole thing. Blocks can come from
  literal rows, a fill, or another `.pxa` file — and `--from` merges palettes
  **by colour**, so a part drawn anywhere drops into any sprite.
- **`extract` saves a region as a reusable part**, with a minimal palette. Draw
  a good face once; stamp it forever.
- **Nearest-neighbour scaling only.** Pixel art is never smoothed.
- **`--guides`** overlays a numbered grid so you can count cells and land an edit
  on an exact coordinate:

  <p><img src="docs/images/guides.png" width="220" alt="the slime with a numbered pixel grid overlay"></p>

- **`animate`** writes real animated GIFs, including the LZW compressor.
- **`sheet`** packs frames with JSON metadata a game engine can slice:

  <p><img src="docs/images/coin-sheet.png" width="266" alt="a four-frame coin sprite sheet"></p>

- **`import`** converts any PNG into editable pixel art (median-cut palette,
  optional Floyd–Steinberg dithering).
- **`inspect`** reads a rendered PNG *back* into `.pxa` source, auto-detecting
  the upscale factor — so art made earlier can be edited later.

Eleven palettes are built in, from `1bit` and `gameboy` through `pico8`,
`sweetie16`, `db32` and `endesga32` to a 64-entry `nes` approximation.

## Layout

```
skills/pixel-art/
  SKILL.md              what Claude reads: workflow and craft essentials
  references/
    format.md           the .pxa grammar and full CLI reference
    technique.md        silhouette, shading, jaggies, animation
    palettes.md         choosing and building a palette
  parts/                reusable components, stamped by colour
  scripts/
    pixelart.py         the CLI
    pxlib/              png, gif, pxa, render, preview, quantize, palettes
  examples/             heart.pxa, mushroom.pxa, slime.pxa, coin.pxa
commands/pixel-art.md   the /pixel-art slash command
tests/                  67 tests, standard library only
```

## Tests

```bash
python3 -m unittest discover -s tests -v
```

The suite includes reference decoders written independently of the encoders — a
GIF LZW decompressor and a GIF parser — so an animation is verified by decoding
it back to the exact palette indices it was built from, not by checking that the
file has a plausible header. PNG decoding is tested against hand-built files
covering greyscale, indexed colour with transparency, sub-byte bit depths and all
five scanline filters.

## Requirements

Python 3.6 or newer. Nothing else.

## License

MIT
