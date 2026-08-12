#!/usr/bin/env python3
"""pixelart - author, render and animate pixel art from plain text.

    pixelart.py new sprite.pxa --size 16x16 --palette sweetie16
    pixelart.py preview sprite.pxa
    pixelart.py render sprite.pxa -o sprite.png --scale 12
    pixelart.py animate sprite.pxa -o sprite.gif
    pixelart.py import photo.png -o photo.pxa --size 32
    pixelart.py palettes

Runs on a bare Python 3 install: no third-party packages required.
"""

import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from pxlib import gif, palettes, png, preview, pxa, quantize, render  # noqa: E402


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------

def fail(message):
    sys.stderr.write("pixelart: %s\n" % message)
    raise SystemExit(1)


def load_art(path):
    if not os.path.exists(path):
        fail("no such file: %s" % path)
    try:
        return pxa.load(path)
    except pxa.ParseError as exc:
        fail("%s: %s" % (path, exc))
    except palettes.ColorError as exc:
        fail("%s: %s" % (path, exc))


def parse_size(text, default=None):
    """Accept ``16``, ``16x16`` or ``16X24``."""
    if not text:
        return default
    token = text.lower().replace("×", "x")
    if "x" in token:
        left, right = token.split("x", 1)
        return int(left), int(right)
    value = int(token)
    return value, value


def select_frames(art, wanted, all_frames):
    if all_frames or not wanted:
        return art.frames if all_frames else [art.frames[0]]
    out = []
    for name in wanted:
        try:
            out.append(art.frame_by_name(name))
        except KeyError:
            fail("frame %r not found. Available: %s"
                 % (name, ", ".join(f.name for f in art.frames)))
    return out


def default_output(path, extension, suffix=""):
    base = os.path.splitext(path)[0]
    return "%s%s%s" % (base, suffix, extension)


def display_path(path):
    """Show a short path when the file is nearby, an absolute one otherwise."""
    try:
        relative = os.path.relpath(path)
    except ValueError:  # different drive on Windows
        return os.path.abspath(path)
    return relative if not relative.startswith("..") else os.path.abspath(path)


def report(path):
    print("wrote %s" % display_path(path))


def supports_color():
    if os.environ.get("NO_COLOR"):
        return False
    if os.environ.get("FORCE_COLOR") or os.environ.get("CLICOLOR_FORCE"):
        return True
    return True  # Claude Code renders ANSI, and files are unaffected either way


# --------------------------------------------------------------------------
# commands
# --------------------------------------------------------------------------

def cmd_new(args):
    width, height = parse_size(args.size, (16, 16))
    if width < 1 or height < 1:
        fail("size must be positive")

    name = args.name or os.path.splitext(os.path.basename(args.output))[0]
    art = pxa.blank(name=name, width=width, height=height,
                    palette_name=args.palette, frames=args.frames,
                    scale=args.scale)
    if args.palette:
        art.note = "palette: %s" % args.palette

    if os.path.exists(args.output) and not args.force:
        fail("%s already exists (pass --force to overwrite)" % args.output)

    pxa.save(args.output, art)
    report(args.output)
    print("%dx%d, %d frame(s), %d palette entries"
          % (width, height, len(art.frames), len(art.order)))
    print("Draw by replacing '.' cells with palette characters, then run:")
    print("  pixelart.py preview %s" % args.output)


def cmd_check(args):
    art = load_art(args.file)
    used = art.used_chars()
    unused = [k for k in art.order if k not in used]

    print("%s - %s" % (display_path(args.file), art.name))
    print("  size    %dx%d" % (art.width, art.height))
    print("  frames  %d (%s)" % (len(art.frames),
                                 ", ".join(f.name for f in art.frames)))
    print("  palette %d colours, %d used" % (len(art.order), len(used)))
    if art.background is not None:
        print("  bg      %s" % palettes.format_color(art.background))
    if unused:
        print("  unused  %s" % " ".join(unused))
    if supports_color():
        print(preview.palette_swatches(art))
    print("ok")


def cmd_preview(args):
    art = load_art(args.file)
    frames = select_frames(art, args.frame, args.all)
    backdrop = palettes.parse_color(args.bg) if args.bg else None

    for frame in frames:
        if len(frames) > 1 or args.guides:
            print("%s  [%s]  %dx%d" % (art.name, frame.name, art.width, art.height))
        if args.ascii:
            print(preview.render_ascii(art, frame, guides=args.guides))
        else:
            print(preview.render(art, frame, backdrop=backdrop,
                                 guides=args.guides, zoom=args.zoom))
        if len(frames) > 1:
            print()


def cmd_render(args):
    art = load_art(args.file)
    frames = select_frames(art, args.frame, args.all)
    factor = args.scale or art.scale
    background = palettes.parse_color(args.bg) if args.bg else art.background

    multiple = len(frames) > 1
    for frame in frames:
        pixels = render.flatten(art.width, art.height, art.rgba(frame), background)
        if args.guides:
            width, height, pixels = render.with_guides(
                art.width, art.height, pixels, factor, major=args.major)
        else:
            width, height, pixels = render.scale(art.width, art.height, pixels, factor)

        if args.output and not multiple:
            out_path = args.output
        else:
            suffix = "-%s" % frame.name if multiple else ""
            base = args.output or args.file
            out_path = default_output(base, ".png", suffix)

        png.save(out_path, width, height, pixels)
        report(out_path)

    print("%dx%d source, %dx upscale" % (art.width, art.height, factor))
    if args.preview:
        print(preview.render(art, frames[0]))


def cmd_animate(args):
    art = load_art(args.file)
    if len(art.frames) < 2 and not args.force:
        fail("%s has a single frame; add more `frame` blocks or pass --force"
             % display_path(args.file))

    factor = args.scale or art.scale
    keys = list(art.order)
    table = [art.palette[k] for k in keys]

    transparent_index = None
    for i, colour in enumerate(table):
        if colour[3] == 0:
            transparent_index = i
            break

    rgb_table = [(c[0], c[1], c[2]) for c in table]
    width, height = art.width * factor, art.height * factor

    buffers = []
    delays = []
    for frame in art.frames:
        indices = art.indices(frame, keys)
        if factor == 1:
            buffers.append(indices)
        else:
            scaled = bytearray()
            for y in range(art.height):
                row = bytearray()
                for x in range(art.width):
                    row += bytes([indices[y * art.width + x]]) * factor
                scaled += row * factor
            buffers.append(bytes(scaled))
        delays.append(art.frame_delay(frame))

    out_path = args.output or default_output(args.file, ".gif")
    gif.save(out_path, width, height, rgb_table, buffers, delays,
             transparent_index=transparent_index,
             loop=art.loop if args.loop is None else args.loop)
    report(out_path)
    total = sum(delays)
    print("%d frames, %dx%d, %d ms loop (%.1f fps)"
          % (len(buffers), width, height, total,
             (1000.0 * len(buffers) / total) if total else 0))


def cmd_sheet(args):
    art = load_art(args.file)
    factor = args.scale or 1
    canvas, meta = render.sprite_sheet(
        art, factor=factor, columns=args.columns, padding=args.padding)

    out_path = args.output or default_output(args.file, ".png", "-sheet")
    canvas.save(out_path)
    meta["image"] = os.path.basename(out_path)
    report(out_path)

    if args.json:
        json_path = args.json if isinstance(args.json, str) else \
            default_output(out_path, ".json")
        with open(json_path, "w", encoding="utf-8") as fh:
            json.dump(meta, fh, indent=2)
        report(json_path)

    print("%d frames, %dx%d per cell, sheet %dx%d"
          % (len(art.frames), meta["frameWidth"], meta["frameHeight"],
             canvas.width, canvas.height))


def cmd_import(args):
    try:
        width, height, pixels = png.load(args.file)
    except png.PNGError as exc:
        fail("%s: %s" % (args.file, exc))
    except FileNotFoundError:
        fail("no such file: %s" % args.file)

    target = parse_size(args.size)
    if target is None:
        target_w, target_h = width, height
    else:
        target_w, target_h = target
        if args.size and "x" not in args.size.lower():
            # A single number sets the long edge and keeps the aspect ratio.
            longest = max(width, height)
            scale_factor = target_w / float(longest)
            target_w = max(1, int(round(width * scale_factor)))
            target_h = max(1, int(round(height * scale_factor)))

    small = quantize.downsample(width, height, pixels, target_w, target_h)

    if args.palette:
        table = palettes.get_palette(args.palette)
    else:
        table = quantize.build_palette(target_w, target_h, small,
                                       colours=args.colors)

    indices = quantize.quantize(target_w, target_h, small, table,
                                dither=args.dither)

    art = pxa.Art()
    art.name = args.name or os.path.splitext(os.path.basename(args.file))[0]
    art.scale = args.scale or max(1, min(16, 256 // max(target_w, target_h) or 1))
    art.note = "imported from %s" % os.path.basename(args.file)

    art.palette[pxa.TRANSPARENT_KEY] = palettes.TRANSPARENT
    art.order.append(pxa.TRANSPARENT_KEY)
    keys = pxa.assign_keys(table)
    for key, colour in zip(keys, table):
        if key not in art.palette:
            art.order.append(key)
        art.palette[key] = colour

    rows = quantize.to_rows(indices, target_w, target_h, keys,
                            transparent_key=pxa.TRANSPARENT_KEY)
    art.frames.append(pxa.Frame("main", rows))
    pxa.validate(art)

    out_path = args.output or default_output(args.file, ".pxa")
    pxa.save(out_path, art)
    report(out_path)
    print("%dx%d -> %dx%d, %d colours" % (width, height, target_w, target_h, len(table)))
    if not args.quiet:
        print(preview.render(art, art.frames[0]))


def _detect_cell_size(width, height, pixels):
    """Find the upscale factor of an image whose pixels are uniform blocks."""
    def divisors(n):
        return [d for d in range(1, n + 1) if n % d == 0]

    candidates = sorted(set(divisors(width)) & set(divisors(height)), reverse=True)
    for size in candidates:
        if size == 1:
            return 1
        uniform = True
        for by in range(height // size):
            for bx in range(width // size):
                offset = (by * size * width + bx * size) * 4
                first = pixels[offset:offset + 4]
                for y in range(size):
                    base = ((by * size + y) * width + bx * size) * 4
                    for x in range(size):
                        if pixels[base + x * 4:base + x * 4 + 4] != first:
                            uniform = False
                            break
                    if not uniform:
                        break
                if not uniform:
                    break
            if not uniform:
                break
        if uniform:
            return size
    return 1


def cmd_inspect(args):
    try:
        width, height, pixels = png.load(args.file)
    except png.PNGError as exc:
        fail("%s: %s" % (args.file, exc))
    except FileNotFoundError:
        fail("no such file: %s" % args.file)

    cell = args.cell or _detect_cell_size(width, height, pixels)
    grid_w, grid_h = width // cell, height // cell

    colours = []
    seen = {}
    grid = []
    for gy in range(grid_h):
        row = []
        for gx in range(grid_w):
            offset = ((gy * cell) * width + gx * cell) * 4
            rgba = tuple(pixels[offset:offset + 4])
            if rgba[3] == 0:
                rgba = palettes.TRANSPARENT
            if rgba not in seen:
                seen[rgba] = len(colours)
                colours.append(rgba)
            row.append(seen[rgba])
        grid.append(row)

    if len(colours) > 64 and not args.force:
        fail("image uses %d distinct colours; this looks like a photo rather than "
             "pixel art. Use `import` instead, or pass --force." % len(colours))

    art = pxa.Art()
    art.name = os.path.splitext(os.path.basename(args.file))[0]
    art.scale = cell if cell > 1 else 8
    art.note = "read back from %s (cell size %d)" % (os.path.basename(args.file), cell)

    art.palette[pxa.TRANSPARENT_KEY] = palettes.TRANSPARENT
    art.order.append(pxa.TRANSPARENT_KEY)
    keys = pxa.assign_keys(colours)
    for key, colour in zip(keys, colours):
        if key not in art.palette:
            art.order.append(key)
        art.palette[key] = colour

    art.frames.append(pxa.Frame("main", ["".join(keys[i] for i in row) for row in grid]))
    pxa.validate(art)

    out_path = args.output or default_output(args.file, ".pxa")
    pxa.save(out_path, art)
    report(out_path)
    print("%dx%d image, cell size %d -> %dx%d grid, %d colours"
          % (width, height, cell, grid_w, grid_h, len(colours)))
    if not args.quiet:
        print(preview.render(art, art.frames[0]))


def cmd_palettes(args):
    names = [args.name] if args.name else sorted(palettes.PALETTES)
    for name in names:
        try:
            colours = palettes.get_palette(name)
        except palettes.ColorError as exc:
            fail(str(exc))
        note = palettes.PALETTE_NOTES.get(name, "")
        print("%-16s %2d colours  %s" % (name, len(colours), note))
        if supports_color():
            strip = "".join("\x1b[48;2;%d;%d;%dm  \x1b[0m" % c[:3] for c in colours)
            print("  " + strip)
        if args.name:
            keys = pxa.assign_keys(colours)
            print("  palette block for a .pxa file:")
            print("  palette:")
            print("    . transparent")
            for key, colour in zip(keys, colours):
                print("      %s %s" % (key, palettes.format_color(colour)))


# --------------------------------------------------------------------------
# argument parsing
# --------------------------------------------------------------------------

def build_parser():
    parser = argparse.ArgumentParser(
        prog="pixelart",
        description="Author, render and animate pixel art from plain text.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__.split("\n", 2)[2],
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("new", help="create an empty .pxa file to draw into")
    p.add_argument("output")
    p.add_argument("--size", default="16x16", help="WxH or a single number (default 16x16)")
    p.add_argument("--palette", help="seed the palette from a built-in set")
    p.add_argument("--frames", type=int, default=1, help="number of frames")
    p.add_argument("--scale", type=int, help="default upscale factor")
    p.add_argument("--name", help="artwork name")
    p.add_argument("--force", action="store_true", help="overwrite an existing file")
    p.set_defaults(func=cmd_new)

    p = sub.add_parser("check", help="validate a .pxa file and describe it")
    p.add_argument("file")
    p.set_defaults(func=cmd_check)

    p = sub.add_parser("preview", help="draw the art in the terminal")
    p.add_argument("file")
    p.add_argument("--frame", action="append", help="frame name (repeatable)")
    p.add_argument("--all", action="store_true", help="show every frame")
    p.add_argument("--guides", action="store_true", help="add row/column rulers")
    p.add_argument("--ascii", action="store_true", help="print the raw character grid")
    p.add_argument("--zoom", type=int, default=1, help="repeat each column N times")
    p.add_argument("--bg", help="flatten transparency onto this colour")
    p.set_defaults(func=cmd_preview)

    p = sub.add_parser("render", help="write a PNG")
    p.add_argument("file")
    p.add_argument("-o", "--output")
    p.add_argument("--scale", type=int, help="upscale factor (default: file's scale)")
    p.add_argument("--frame", action="append", help="frame name (repeatable)")
    p.add_argument("--all", action="store_true", help="render every frame")
    p.add_argument("--bg", help="flatten transparency onto this colour")
    p.add_argument("--guides", action="store_true",
                   help="overlay a numbered pixel grid for editing")
    p.add_argument("--major", type=int, default=8, help="highlight every N cells")
    p.add_argument("--preview", action="store_true", help="also print to the terminal")
    p.set_defaults(func=cmd_render)

    p = sub.add_parser("animate", help="write an animated GIF")
    p.add_argument("file")
    p.add_argument("-o", "--output")
    p.add_argument("--scale", type=int)
    p.add_argument("--loop", dest="loop", action="store_true", default=None)
    p.add_argument("--no-loop", dest="loop", action="store_false")
    p.add_argument("--force", action="store_true", help="allow single-frame GIFs")
    p.set_defaults(func=cmd_animate)

    p = sub.add_parser("sheet", help="pack frames into a sprite sheet")
    p.add_argument("file")
    p.add_argument("-o", "--output")
    p.add_argument("--scale", type=int, default=1)
    p.add_argument("--columns", type=int)
    p.add_argument("--padding", type=int, default=0)
    p.add_argument("--json", nargs="?", const=True, default=False,
                   help="also write frame metadata")
    p.set_defaults(func=cmd_sheet)

    p = sub.add_parser("import", help="convert an image into editable pixel art")
    p.add_argument("file")
    p.add_argument("-o", "--output")
    p.add_argument("--size", help="target grid: WxH, or one number for the long edge")
    p.add_argument("--palette", help="quantise to a built-in palette")
    p.add_argument("--colors", "--colours", dest="colors", type=int, default=16,
                   help="palette size when deriving colours from the image")
    p.add_argument("--dither", action="store_true", help="Floyd-Steinberg dithering")
    p.add_argument("--scale", type=int)
    p.add_argument("--name")
    p.add_argument("--quiet", action="store_true")
    p.set_defaults(func=cmd_import)

    p = sub.add_parser("inspect", help="read a rendered PNG back into .pxa source")
    p.add_argument("file")
    p.add_argument("-o", "--output")
    p.add_argument("--cell", type=int, help="pixel size (default: auto-detect)")
    p.add_argument("--force", action="store_true")
    p.add_argument("--quiet", action="store_true")
    p.set_defaults(func=cmd_inspect)

    p = sub.add_parser("palettes", help="list the built-in palettes")
    p.add_argument("name", nargs="?")
    p.set_defaults(func=cmd_palettes)

    return parser


def main(argv=None):
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        args.func(args)
    except palettes.ColorError as exc:
        fail(str(exc))
    except pxa.ParseError as exc:
        fail(str(exc))
    except BrokenPipeError:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
