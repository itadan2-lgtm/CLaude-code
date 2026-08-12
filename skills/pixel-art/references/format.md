# The `.pxa` format and CLI reference

## File structure

A `.pxa` file has three parts, in this order: metadata, a palette block, and one
or more frame blocks.

```
name: slime
scale: 12
delay: 260
loop: true
background: transparent
note: two-frame idle

palette:
  . transparent
  k #123a2a   # outline
  d #1f6b3f   # shadow
  g #2fa055   # base
  l #5fd47a   # light

frame idle-1
  ......kkkk......
  ....kkllllkk....
  ...klllggggdk...
  ..kgggggggddk...
  ..kkkkkkkkkkk...

frame idle-2 delay=180
  ................
  ....kkkkkkkk....
  ...kllllggggk...
  ..kgggggggddk...
  ..kkkkkkkkkkk...
```

## Metadata keys

| Key | Meaning | Default |
| --- | --- | --- |
| `name` | Artwork name, used in output | file name |
| `scale` | Default upscale factor for `render` | 8 |
| `delay` | Default frame delay in milliseconds | 120 |
| `loop` | Whether the GIF loops | `true` |
| `background` | Colour to flatten transparency onto | none |
| `note` | Free text, for your own notes | none |
| `author` | Free text | none |

Anything else at the top level is an error, so a typo like `sclae: 12` is caught
rather than silently ignored.

## Palette block

`palette:` opens an indented block. Each entry is one character, then a colour,
then optional free text:

```
palette:
  . transparent
  k #101418        # both of these forms work
  r = #d43d51
  b @pico8:12      # entry 12 of the built-in PICO-8 palette
```

Accepted colour forms:

- `#rgb`, `#rgba`, `#rrggbb`, `#rrggbbaa`
- `transparent` (also `none`, `clear`, `empty`)
- plain names: `black`, `white`, `red`, `green`, `blue`, `yellow`, `cyan`,
  `magenta`, `orange`, `purple`, `brown`, `pink`, `grey`
- `@palette:index` to borrow from a built-in palette

`palette: pico8` on one line seeds the whole block from a built-in palette; run
`pixelart.py palettes pico8` to print the block it generates.

Any single character can be a palette key except `#` (starts a comment inside a
palette block). `.` is transparent by convention but you can map it to anything.

## Frame blocks

`frame <name>` opens a block. Optional `delay=<ms>` overrides the file default:

```
frame walk-2 delay=90
  ..kk..
  .kggk.
```

Every non-blank line after the header is a pixel row, until a blank line or the
next directive. Rows are stripped of surrounding whitespace, so indent them
however reads best.

Two escapes exist for unusual art:

- A row starting with `|` is taken literally: `|frame` is a row, not a header,
  and trailing spaces after a `|` are preserved.
- `#` only starts a comment outside pixel rows, so `#` is usable inside art if
  you map it in the palette (write the palette entry for it as a literal row
  colour instead — `#` cannot be a palette key).

## Validation rules

`pixelart.py check` enforces all of these and reports the exact row and column:

- at least one frame
- all rows in a frame are the same width
- all frames are the same size
- every character used appears in the palette

## Commands

### `new`

```bash
pixelart.py new sprite.pxa --size 24x24 --palette db32 --frames 4
```

| Flag | Effect |
| --- | --- |
| `--size WxH` | Canvas size; a single number means square |
| `--palette NAME` | Seed the palette from a built-in set |
| `--frames N` | Create N empty frames |
| `--scale N` | Default upscale factor |
| `--name TEXT` | Artwork name |
| `--force` | Overwrite an existing file |

### `check`

```bash
pixelart.py check sprite.pxa
```

Validates and prints size, frame names, palette swatches, and which colours are
declared but never used.

### `preview`

```bash
pixelart.py preview sprite.pxa --guides
```

| Flag | Effect |
| --- | --- |
| `--frame NAME` | Preview one frame (repeatable) |
| `--all` | Preview every frame |
| `--guides` | Add numbered row/column rulers |
| `--ascii` | Print the raw character grid instead of colour |
| `--zoom N` | Repeat each column N times (wider, easier to read) |
| `--bg COLOUR` | Flatten transparency onto a colour |

### `render`

```bash
pixelart.py render sprite.pxa -o sprite.png --scale 12
```

| Flag | Effect |
| --- | --- |
| `-o PATH` | Output path (defaults to the source name with `.png`) |
| `--scale N` | Upscale factor; defaults to the file's `scale` |
| `--frame NAME` | Render one frame (repeatable) |
| `--all` | Render every frame to `name-frame.png` |
| `--bg COLOUR` | Flatten transparency onto a colour |
| `--guides` | Overlay a numbered pixel grid for editing |
| `--major N` | Highlight every N cells in the guide grid (default 8) |
| `--preview` | Also print to the terminal |

Scaling is always nearest-neighbour. Pixel art must never be smoothed.

### `animate`

```bash
pixelart.py animate sprite.pxa -o sprite.gif --scale 8
```

| Flag | Effect |
| --- | --- |
| `-o PATH` | Output path |
| `--scale N` | Upscale factor |
| `--loop` / `--no-loop` | Override the file's `loop` setting |
| `--force` | Allow a single-frame GIF |

The first transparent palette entry becomes the GIF's transparent colour.

### `sheet`

```bash
pixelart.py sheet sprite.pxa -o sheet.png --columns 4 --padding 2 --json
```

| Flag | Effect |
| --- | --- |
| `--columns N` | Frames per row (default: all in one row) |
| `--padding N` | Pixels of space between cells |
| `--scale N` | Upscale factor (default 1) |
| `--json [PATH]` | Write frame coordinates and delays as JSON |

The JSON gives `frameWidth`, `frameHeight` and per-frame `x`/`y`/`w`/`h`/`delay`,
which is what a game engine needs to slice the sheet.

### `patch`

Edits part of a sprite in place. This is how you revise — never redraw a whole
sprite to change a few pixels.

```bash
pixelart.py patch sprite.pxa --at 21,24 --rows "kk,wk"
pixelart.py patch sprite.pxa --at 17,10 --from parts/face-vampire.pxa --outline k
pixelart.py patch sprite.pxa --at 4,4 --fill e --size 6x3 --dry-run
```

| Flag | Effect |
| --- | --- |
| `--at X,Y` | Top-left corner of the block (required) |
| `--rows` | Comma-separated rows, e.g. `"kk,rr"` |
| `--from PART.pxa` | Stamp a part from another file, matched by colour |
| `--part-frame NAME` | Which frame of the part to use (default: the first) |
| `--fill CHAR --size WxH` | Fill a rectangle |
| `--skip CHAR` | Character meaning "leave what is underneath" (default `?`) |
| `--outline CHAR` | Ring the patched region with this colour |
| `--frame NAME` | Frame to patch (repeatable; default: **every** frame) |
| `--dry-run` | Show the result without saving |

Exactly one of `--rows`, `--from` or `--fill` is required. Cells that fall
outside the canvas are dropped and reported rather than silently lost.

When stamping with `--from`, the part's palette is merged into the target by
colour: characters already holding that colour are reused, and new ones are
allocated for the rest. Fully transparent cells in a part are treated as skip,
so a part with a transparent margin does not punch a hole around itself.

### `extract`

Saves a region as a reusable part, with a minimal palette.

```bash
pixelart.py extract boss.pxa -o parts/claw.pxa --at 6,38 --size 7x6 --name claw
```

| Flag | Effect |
| --- | --- |
| `--at X,Y` | Top-left corner (required) |
| `--size WxH` | Region size (required) |
| `--frame NAME` | Frame to take (repeatable) |
| `--all` | Keep every frame |
| `--name TEXT` | Name for the part |

### `mirror`

Copies one half of a sprite onto the other. Useful for drafting a symmetric
shape; finish by breaking the symmetry with `patch`.

```bash
pixelart.py mirror sprite.pxa --source left
```

| Flag | Effect |
| --- | --- |
| `--axis vertical\|horizontal` | Mirror across the vertical (default) or horizontal centre |
| `--source left\|right` | Which side to keep; `left` means top for a horizontal axis |
| `--frame NAME` | Frame to mirror (repeatable; default: every frame) |

On odd-sized canvases the true centre row or column is preserved.

### `import`

```bash
pixelart.py import photo.png -o photo.pxa --size 48 --colors 12 --dither
```

| Flag | Effect |
| --- | --- |
| `--size` | Target grid: `WxH`, or one number for the long edge |
| `--palette NAME` | Quantise to a built-in palette instead of deriving one |
| `--colors N` | Palette size when deriving from the image (default 16) |
| `--dither` | Floyd-Steinberg dithering |
| `--quiet` | Skip the terminal preview |

Input must be a non-interlaced PNG. The generated palette characters are ordered
by brightness, so the text grid itself reads like a rough sketch of the picture.

### `inspect`

```bash
pixelart.py inspect sprite.png -o sprite.pxa
```

Reads a rendered PNG back into editable text. The upscale factor is detected
automatically by looking for uniform blocks; pass `--cell N` to force it. Refuses
images with more than 64 distinct colours unless given `--force`, since that
usually means the file is a photo and `import` is the right command.

### `palettes`

```bash
pixelart.py palettes          # list them all with swatches
pixelart.py palettes pico8    # print a ready-to-paste palette block
```
