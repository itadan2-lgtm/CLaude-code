"""Tests for the pixel-art toolkit.

Run with:  python3 -m unittest discover -s tests -v
No third-party packages required.
"""

import os
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.join(HERE, os.pardir, "skills", "pixel-art", "scripts")
EXAMPLES = os.path.join(HERE, os.pardir, "skills", "pixel-art", "examples")
sys.path.insert(0, SCRIPTS)

from pxlib import gif, palettes, png, pxa, quantize, render  # noqa: E402

CLI = os.path.join(SCRIPTS, "pixelart.py")


# --------------------------------------------------------------------------
# reference decoders, used to verify what the encoders produce
# --------------------------------------------------------------------------

class BitReader:
    def __init__(self, data):
        self.data = data
        self.pos = 0
        self.bit = 0

    def read(self, count):
        value = 0
        for i in range(count):
            if self.pos >= len(self.data):
                raise EOFError("ran out of bits")
            bit = (self.data[self.pos] >> self.bit) & 1
            value |= bit << i
            self.bit += 1
            if self.bit == 8:
                self.bit = 0
                self.pos += 1
        return value


def lzw_decode(data, min_code_size, expected):
    """Reference GIF LZW decoder."""
    clear_code = 1 << min_code_size
    end_code = clear_code + 1
    reader = BitReader(data)
    out = bytearray()

    def fresh():
        return {i: bytes([i]) for i in range(clear_code)}, min_code_size + 1, end_code + 1

    table, code_size, next_code = fresh()
    previous = None

    while len(out) < expected:
        code = reader.read(code_size)
        if code == clear_code:
            table, code_size, next_code = fresh()
            previous = None
            continue
        if code == end_code:
            break

        if code in table:
            entry = table[code]
        elif previous is not None and code == next_code:
            entry = previous + previous[:1]
        else:
            raise ValueError("bad LZW code %d" % code)

        out += entry
        if previous is not None:
            if next_code <= 4095:
                table[next_code] = previous + entry[:1]
                next_code += 1
                if next_code == (1 << code_size) and code_size < 12:
                    code_size += 1
        previous = entry

    return bytes(out)


def parse_gif(data):
    """Minimal GIF parser returning (width, height, palette, frames, delays)."""
    assert data[:6] == b"GIF89a"
    width, height, packed, _bg, _ar = struct.unpack("<HHBBB", data[6:13])
    pos = 13
    table = []
    if packed & 0x80:
        size = 1 << ((packed & 0x07) + 1)
        for i in range(size):
            table.append(tuple(data[pos + i * 3:pos + i * 3 + 3]))
        pos += size * 3

    frames, delays = [], []
    delay = 0
    while pos < len(data):
        block = data[pos]
        if block == 0x3B:
            break
        if block == 0x21:  # extension
            label = data[pos + 1]
            pos += 2
            if label == 0xF9:
                size = data[pos]
                delay = struct.unpack("<H", data[pos + 2:pos + 4])[0] * 10
                pos += size + 1
            while data[pos] != 0:  # skip remaining sub-blocks
                pos += data[pos] + 1
            pos += 1
        elif block == 0x2C:  # image descriptor
            fx, fy, fw, fh, fpacked = struct.unpack("<HHHHB", data[pos + 1:pos + 10])
            assert not (fpacked & 0x80), "local colour tables not expected"
            pos += 10
            min_code_size = data[pos]
            pos += 1
            chunks = bytearray()
            while data[pos] != 0:
                length = data[pos]
                chunks += data[pos + 1:pos + 1 + length]
                pos += length + 1
            pos += 1
            frames.append(lzw_decode(bytes(chunks), min_code_size, fw * fh))
            delays.append(delay)
        else:
            raise ValueError("unexpected GIF block 0x%02X at %d" % (block, pos))

    return width, height, table, frames, delays


def make_png(color_type, depth, width, height, rows, plte=b"", trns=None):
    """Hand-build a PNG so the decoder can be tested on formats we never write."""
    def chunk(tag, body):
        return (struct.pack(">I", len(body)) + tag + body
                + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF))

    raw = b"".join(b"\x00" + bytes(row) for row in rows)
    out = png.PNG_MAGIC
    out += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, depth,
                                      color_type, 0, 0, 0))
    if plte:
        out += chunk(b"PLTE", plte)
    if trns is not None:
        out += chunk(b"tRNS", trns)
    out += chunk(b"IDAT", zlib.compress(raw))
    out += chunk(b"IEND", b"")
    return out


# --------------------------------------------------------------------------
# PNG
# --------------------------------------------------------------------------

class TestPNG(unittest.TestCase):
    def test_round_trip(self):
        width, height = 7, 5
        pixels = bytearray()
        for y in range(height):
            for x in range(width):
                pixels += bytes((x * 30 % 256, y * 50 % 256, (x + y) * 20 % 256,
                                 255 if (x + y) % 3 else 0))
        data = png.encode(width, height, pixels)
        out_w, out_h, out = png.decode(data)
        self.assertEqual((out_w, out_h), (width, height))
        self.assertEqual(bytes(out), bytes(pixels))

    def test_rejects_wrong_buffer_size(self):
        with self.assertRaises(png.PNGError):
            png.encode(2, 2, bytearray(3))

    def test_rejects_non_png(self):
        with self.assertRaises(png.PNGError):
            png.decode(b"definitely not a png")

    def test_decode_greyscale(self):
        data = make_png(0, 8, 2, 2, [[0, 128], [255, 64]])
        _, _, out = png.decode(data)
        self.assertEqual(tuple(out[0:4]), (0, 0, 0, 255))
        self.assertEqual(tuple(out[4:8]), (128, 128, 128, 255))
        self.assertEqual(tuple(out[12:16]), (64, 64, 64, 255))

    def test_decode_indexed_with_transparency(self):
        plte = bytes((255, 0, 0, 0, 255, 0))
        data = make_png(3, 8, 2, 1, [[0, 1]], plte=plte, trns=bytes((0, 255)))
        _, _, out = png.decode(data)
        self.assertEqual(tuple(out[0:4]), (255, 0, 0, 0))
        self.assertEqual(tuple(out[4:8]), (0, 255, 0, 255))

    def test_decode_sub_byte_depth(self):
        # 1-bit greyscale: bits 1,0,1,1 packed into a single byte per row.
        data = make_png(0, 1, 4, 1, [[0b10110000]])
        _, _, out = png.decode(data)
        self.assertEqual([out[i] for i in (0, 4, 8, 12)], [255, 0, 255, 255])

    def test_decode_all_filters(self):
        # Encode with every filter type by hand, then check we recover the data.
        width, height = 4, 5
        original = [[(x * 17 + y * 3) % 256 for x in range(width * 3)]
                    for y in range(height)]

        def chunk(tag, body):
            return (struct.pack(">I", len(body)) + tag + body
                    + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF))

        raw = bytearray()
        prev = [0] * (width * 3)
        for y, row in enumerate(original):
            ftype = y % 5
            raw.append(ftype)
            bpp = 3
            encoded = []
            for i, value in enumerate(row):
                a = row[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                if ftype == 0:
                    encoded.append(value)
                elif ftype == 1:
                    encoded.append((value - a) & 0xFF)
                elif ftype == 2:
                    encoded.append((value - b) & 0xFF)
                elif ftype == 3:
                    encoded.append((value - ((a + b) >> 1)) & 0xFF)
                else:
                    p = a + b - c
                    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                    pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                    encoded.append((value - pr) & 0xFF)
            raw += bytes(encoded)
            prev = row

        data = (png.PNG_MAGIC
                + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(raw)))
                + chunk(b"IEND", b""))

        _, _, out = png.decode(data)
        for y in range(height):
            for x in range(width):
                offset = (y * width + x) * 4
                self.assertEqual(list(out[offset:offset + 3]),
                                 original[y][x * 3:x * 3 + 3],
                                 "filter %d, pixel (%d,%d)" % (y % 5, x, y))


# --------------------------------------------------------------------------
# GIF
# --------------------------------------------------------------------------

class TestGIF(unittest.TestCase):
    def test_lzw_round_trip(self):
        cases = [
            bytes([0, 1, 2, 3] * 40),
            bytes([7] * 300),
            bytes(range(16)) * 50,
            bytes([0]),
            bytes(),
        ]
        for payload in cases:
            encoded = gif.lzw_encode(payload, 4)
            decoded = lzw_decode(encoded, 4, len(payload))
            self.assertEqual(decoded, payload, "round trip failed for %d bytes"
                             % len(payload))

    def test_lzw_survives_table_overflow(self):
        # A long non-repeating stream forces the code table past 4095 entries.
        payload = bytes((i * 7 + (i // 251)) % 256 for i in range(60000))
        encoded = gif.lzw_encode(payload, 8)
        self.assertEqual(lzw_decode(encoded, 8, len(payload)), payload)

    def test_animation_round_trip(self):
        width, height = 4, 3
        palette = [(0, 0, 0), (255, 0, 0), (0, 255, 0), (0, 0, 255)]
        frames = [
            bytes([0, 1, 2, 3, 3, 2, 1, 0, 0, 1, 2, 3]),
            bytes([3, 3, 3, 3, 0, 0, 0, 0, 1, 1, 1, 1]),
        ]
        data = gif.encode(width, height, palette, frames, [100, 250],
                          transparent_index=0)

        out_w, out_h, table, decoded, delays = parse_gif(data)
        self.assertEqual((out_w, out_h), (width, height))
        self.assertEqual(table[:4], palette)
        self.assertEqual(decoded, frames)
        self.assertEqual(delays, [100, 250])

    def test_rejects_oversized_palette(self):
        with self.assertRaises(gif.GIFError):
            gif.encode(1, 1, [(0, 0, 0)] * 257, [bytes([0])], [100])


# --------------------------------------------------------------------------
# the .pxa format
# --------------------------------------------------------------------------

SAMPLE = """
name: dot
scale: 4
delay: 200

palette:
  . transparent
  k #101010
  r #ff0000

frame one
  .k.
  krk
  .k.

frame two delay=50
  k.k
  .r.
  k.k
"""


class TestPXA(unittest.TestCase):
    def test_parse(self):
        art = pxa.parse(SAMPLE)
        self.assertEqual(art.name, "dot")
        self.assertEqual(art.scale, 4)
        self.assertEqual((art.width, art.height), (3, 3))
        self.assertEqual([f.name for f in art.frames], ["one", "two"])
        self.assertEqual(art.frame_delay(art.frames[0]), 200)
        self.assertEqual(art.frame_delay(art.frames[1]), 50)
        self.assertEqual(art.palette["r"], (255, 0, 0, 255))
        self.assertEqual(art.palette["."], (0, 0, 0, 0))

    def test_round_trip_through_text(self):
        art = pxa.parse(SAMPLE)
        again = pxa.parse(pxa.dumps(art))
        self.assertEqual([f.rows for f in art.frames], [f.rows for f in again.frames])
        self.assertEqual(art.palette, again.palette)
        self.assertEqual(art.name, again.name)

    def test_rgba_matches_palette(self):
        art = pxa.parse(SAMPLE)
        buffer = art.rgba(art.frames[0])
        self.assertEqual(len(buffer), 3 * 3 * 4)
        self.assertEqual(tuple(buffer[0:4]), (0, 0, 0, 0))       # '.'
        self.assertEqual(tuple(buffer[4:8]), (16, 16, 16, 255))  # 'k'

    def test_ragged_rows_rejected(self):
        with self.assertRaises(pxa.ParseError) as ctx:
            pxa.parse("palette:\n  k #fff\n\nframe a\n  kk\n  kkk\n")
        self.assertIn("different widths", str(ctx.exception))

    def test_unknown_character_rejected(self):
        with self.assertRaises(pxa.ParseError) as ctx:
            pxa.parse("palette:\n  k #fff\n\nframe a\n  kz\n")
        self.assertIn("'z'", str(ctx.exception))

    def test_frame_size_mismatch_rejected(self):
        source = "palette:\n  k #fff\n\nframe a\n  kk\n\nframe b\n  kkk\n"
        with self.assertRaises(pxa.ParseError) as ctx:
            pxa.parse(source)
        self.assertIn("all frames must match", str(ctx.exception))

    def test_missing_frame_rejected(self):
        with self.assertRaises(pxa.ParseError):
            pxa.parse("name: nothing\npalette:\n  k #fff\n")

    def test_palette_syntax_variants(self):
        art = pxa.parse(
            "palette:\n"
            "  k #fff\n"
            "  r = #ff0000\n"
            "  g=#00ff00\n"
            "  b @pico8:12\n"
            "  , transparent\n"
            "\nframe a\n  krgb,\n"
        )
        self.assertEqual(art.palette["k"], (255, 255, 255, 255))
        self.assertEqual(art.palette["r"], (255, 0, 0, 255))
        self.assertEqual(art.palette["g"], (0, 255, 0, 255))
        self.assertEqual(art.palette["b"], (41, 173, 255, 255))
        self.assertEqual(art.palette[","], (0, 0, 0, 0))

    def test_literal_row_escape(self):
        art = pxa.parse("palette:\n  f #fff\n  r #f00\n  a #0f0\n  m #00f\n"
                        "  e #ff0\n\nframe x\n  |frame\n  |ammer\n")
        self.assertEqual(art.frames[0].rows, ["frame", "ammer"])

    def test_comments_and_blank_lines(self):
        art = pxa.parse("# leading comment\nname: c\n\npalette:\n"
                        "  # the ramp\n  k #000\n\nframe a\n  kk\n\n# trailing\n")
        self.assertEqual(art.frames[0].rows, ["kk"])
        self.assertEqual(art.name, "c")

    def test_seeded_palette_block(self):
        art = pxa.parse("palette: gameboy\n\nframe a\n  " +
                        "".join(pxa.assign_keys(palettes.get_palette("gameboy"))) + "\n")
        self.assertEqual(len(art.order), 4)

    def test_colour_parsing(self):
        self.assertEqual(palettes.parse_color("#abc"), (0xAA, 0xBB, 0xCC, 255))
        self.assertEqual(palettes.parse_color("#12345678"), (0x12, 0x34, 0x56, 0x78))
        self.assertEqual(palettes.parse_color("transparent"), (0, 0, 0, 0))
        with self.assertRaises(palettes.ColorError):
            palettes.parse_color("#xyz")
        with self.assertRaises(palettes.ColorError):
            palettes.parse_color("@nosuchpalette:0")
        with self.assertRaises(palettes.ColorError):
            palettes.parse_color("@gameboy:99")

    def test_assign_keys_are_unique(self):
        for name in palettes.PALETTES:
            colours = palettes.get_palette(name)
            keys = pxa.assign_keys(colours)
            self.assertEqual(len(keys), len(colours), name)
            self.assertEqual(len(set(keys)), len(colours),
                             "duplicate keys generated for %s: %s" % (name, keys))


# --------------------------------------------------------------------------
# rendering
# --------------------------------------------------------------------------

class TestRender(unittest.TestCase):
    def test_nearest_neighbour_scale(self):
        pixels = bytearray([255, 0, 0, 255, 0, 255, 0, 255])  # 2x1
        width, height, out = render.scale(2, 1, pixels, 3)
        self.assertEqual((width, height), (6, 3))
        for y in range(3):
            for x in range(6):
                offset = (y * 6 + x) * 4
                expected = (255, 0, 0, 255) if x < 3 else (0, 255, 0, 255)
                self.assertEqual(tuple(out[offset:offset + 4]), expected)

    def test_scale_of_one_is_a_copy(self):
        pixels = bytearray([1, 2, 3, 4])
        _, _, out = render.scale(1, 1, pixels, 1)
        self.assertEqual(bytes(out), bytes(pixels))
        self.assertIsNot(out, pixels)

    def test_flatten_over_background(self):
        pixels = bytearray([255, 255, 255, 0, 255, 255, 255, 255])
        out = render.flatten(2, 1, pixels, (0, 0, 0, 255))
        self.assertEqual(tuple(out[0:4]), (0, 0, 0, 255))
        self.assertEqual(tuple(out[4:8]), (255, 255, 255, 255))

    def test_sprite_sheet_layout(self):
        art = pxa.parse(SAMPLE)
        canvas, meta = render.sprite_sheet(art, factor=2, columns=2, padding=1)
        self.assertEqual(meta["frameWidth"], 6)
        self.assertEqual(canvas.width, 2 * 6 + 3)
        self.assertEqual(canvas.height, 6 + 2)
        self.assertEqual([f["name"] for f in meta["frames"]], ["one", "two"])
        self.assertEqual(meta["frames"][1]["x"], 8)

    def test_guides_add_a_margin(self):
        art = pxa.parse(SAMPLE)
        width, height, _ = render.with_guides(
            art.width, art.height, art.rgba(art.frames[0]), 4)
        self.assertEqual((width, height), (3 * 4 + 14, 3 * 4 + 14))


# --------------------------------------------------------------------------
# import / quantise
# --------------------------------------------------------------------------

class TestQuantize(unittest.TestCase):
    def test_downsample_averages_blocks(self):
        # 4x4 image: left half white, right half black.
        pixels = bytearray()
        for _ in range(4):
            pixels += bytes([255, 255, 255, 255]) * 2
            pixels += bytes([0, 0, 0, 255]) * 2
        out = quantize.downsample(4, 4, pixels, 2, 2)
        self.assertEqual(tuple(out[0:4]), (255, 255, 255, 255))
        self.assertEqual(tuple(out[4:8]), (0, 0, 0, 255))

    def test_downsample_keeps_transparency(self):
        pixels = bytearray([0, 0, 0, 0] * 4)
        out = quantize.downsample(2, 2, pixels, 1, 1)
        self.assertEqual(tuple(out), (0, 0, 0, 0))

    def test_nearest_ignores_transparent_entries(self):
        table = [(0, 0, 0, 0), (250, 250, 250, 255), (10, 10, 10, 255)]
        self.assertEqual(quantize.nearest((255, 255, 255), table), 1)
        self.assertEqual(quantize.nearest((0, 0, 0), table), 2)

    def test_build_palette_finds_the_obvious_colours(self):
        pixels = bytearray()
        for colour in ((255, 0, 0, 255), (0, 0, 255, 255)):
            pixels += bytes(colour) * 8
        table = quantize.build_palette(4, 4, pixels, colours=2)
        self.assertEqual(len(table), 2)
        self.assertIn((255, 0, 0, 255), table)
        self.assertIn((0, 0, 255, 255), table)

    def test_quantize_marks_transparent_pixels(self):
        pixels = bytearray([255, 0, 0, 255, 0, 0, 0, 0])
        table = [(255, 0, 0, 255)]
        indices = quantize.quantize(2, 1, pixels, table)
        self.assertEqual(indices, [0, -1])


# --------------------------------------------------------------------------
# command line
# --------------------------------------------------------------------------

def run_cli(*args):
    result = subprocess.run([sys.executable, CLI] + list(args),
                            capture_output=True, text=True)
    if result.returncode != 0:
        raise AssertionError("pixelart %s failed:\n%s%s"
                             % (" ".join(args), result.stdout, result.stderr))
    return result.stdout


class TestCLI(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()

    def path(self, name):
        return os.path.join(self.dir, name)

    def test_new_then_render(self):
        source = self.path("s.pxa")
        run_cli("new", source, "--size", "8x6", "--palette", "pico8")
        art = pxa.load(source)
        self.assertEqual((art.width, art.height), (8, 6))

        out = self.path("s.png")
        run_cli("render", source, "-o", out, "--scale", "5")
        width, height, _ = png.load(out)
        self.assertEqual((width, height), (40, 30))

    def test_new_refuses_to_clobber(self):
        source = self.path("s.pxa")
        run_cli("new", source)
        result = subprocess.run([sys.executable, CLI, "new", source],
                                capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already exists", result.stderr)

    def test_check_reports_geometry(self):
        out = run_cli("check", os.path.join(EXAMPLES, "heart.pxa"))
        self.assertIn("16x16", out)
        self.assertIn("ok", out)

    def test_render_all_frames(self):
        run_cli("render", os.path.join(EXAMPLES, "coin.pxa"),
                "-o", self.path("coin.png"), "--all", "--scale", "2")
        for name in ("spin-1", "spin-2", "spin-3", "spin-4"):
            self.assertTrue(os.path.exists(self.path("coin-%s.png" % name)), name)

    def test_animate_produces_matching_frames(self):
        out = self.path("coin.gif")
        run_cli("animate", os.path.join(EXAMPLES, "coin.pxa"), "-o", out,
                "--scale", "1")
        art = pxa.load(os.path.join(EXAMPLES, "coin.pxa"))
        with open(out, "rb") as fh:
            width, height, table, frames, delays = parse_gif(fh.read())

        self.assertEqual((width, height), (art.width, art.height))
        self.assertEqual(len(frames), len(art.frames))
        keys = list(art.order)
        for source_frame, decoded in zip(art.frames, frames):
            self.assertEqual(decoded, art.indices(source_frame, keys))
        for colour, key in zip(table, keys):
            expected = art.palette[key]
            if expected[3] != 0:
                self.assertEqual(colour, expected[:3])

    def test_animate_refuses_single_frame(self):
        result = subprocess.run(
            [sys.executable, CLI, "animate", os.path.join(EXAMPLES, "heart.pxa"),
             "-o", self.path("h.gif")], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("single frame", result.stderr)

    def test_sheet_with_metadata(self):
        run_cli("sheet", os.path.join(EXAMPLES, "slime.pxa"),
                "-o", self.path("sheet.png"), "--json")
        self.assertTrue(os.path.exists(self.path("sheet.json")))

    def test_inspect_recovers_the_source_grid(self):
        source = os.path.join(EXAMPLES, "heart.pxa")
        rendered = self.path("heart.png")
        run_cli("render", source, "-o", rendered, "--scale", "7")

        recovered = self.path("heart.pxa")
        run_cli("inspect", rendered, "-o", recovered, "--quiet")

        original = pxa.load(source)
        back = pxa.load(recovered)
        self.assertEqual((back.width, back.height), (original.width, original.height))
        self.assertEqual(back.scale, 7)
        # Same picture, even though the palette characters may differ.
        self.assertEqual(back.rgba(back.frames[0]), original.rgba(original.frames[0]))

    def test_import_reduces_an_image(self):
        # A 16x16 image of four solid quadrants.
        colours = [(200, 30, 40), (30, 200, 40), (40, 30, 200), (230, 220, 20)]
        pixels = bytearray()
        for y in range(16):
            for x in range(16):
                r, g, b = colours[(y // 8) * 2 + (x // 8)]
                pixels += bytes((r, g, b, 255))
        source = self.path("blocks.png")
        png.save(source, 16, 16, pixels)

        out = self.path("blocks.pxa")
        run_cli("import", source, "-o", out, "--size", "4x4", "--colors", "4",
                "--quiet")
        art = pxa.load(out)
        self.assertEqual((art.width, art.height), (4, 4))
        self.assertEqual(len(art.used_chars()), 4)

    def test_import_keeps_aspect_ratio_for_a_single_number(self):
        png.save(self.path("wide.png"), 40, 20, bytearray([120, 60, 30, 255] * 800))
        run_cli("import", self.path("wide.png"), "-o", self.path("wide.pxa"),
                "--size", "20", "--quiet")
        art = pxa.load(self.path("wide.pxa"))
        self.assertEqual((art.width, art.height), (20, 10))

    def test_parse_error_is_reported_with_a_line_number(self):
        source = self.path("bad.pxa")
        with open(source, "w") as fh:
            fh.write("palette:\n  k #fff\n\nframe a\n  kk\n  kkk\n")
        result = subprocess.run([sys.executable, CLI, "check", source],
                                capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("different widths", result.stderr)

    def test_palettes_listing(self):
        out = run_cli("palettes")
        self.assertIn("pico8", out)
        self.assertIn("gameboy", out)


class TestPatch(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.source = os.path.join(self.dir, "s.pxa")
        with open(self.source, "w") as fh:
            fh.write("name: s\n\npalette:\n  . transparent\n  k #000000\n"
                     "  r #ff0000\n\nframe one\n  ....\n  ....\n  ....\n"
                     "\nframe two\n  ....\n  ....\n  ....\n")

    def path(self, name):
        return os.path.join(self.dir, name)

    def test_patch_rows_hits_every_frame_by_default(self):
        run_cli("patch", self.source, "--at", "1,1", "--rows", "kk,rr")
        art = pxa.load(self.source)
        for frame in art.frames:
            self.assertEqual(frame.rows[1], ".kk.")
            self.assertEqual(frame.rows[2], ".rr.")
        self.assertEqual(art.frames[0].rows[0], "....")

    def test_patch_can_target_one_frame(self):
        run_cli("patch", self.source, "--at", "0,0", "--rows", "kk", "--frame", "two")
        art = pxa.load(self.source)
        self.assertEqual(art.frame_by_name("one").rows[0], "....")
        self.assertEqual(art.frame_by_name("two").rows[0], "kk..")

    def test_skip_character_leaves_pixels_alone(self):
        run_cli("patch", self.source, "--at", "0,0", "--rows", "kkk")
        run_cli("patch", self.source, "--at", "0,0", "--rows", "?r?")
        self.assertEqual(pxa.load(self.source).frames[0].rows[0], "krk.")

    def test_fill_rectangle(self):
        run_cli("patch", self.source, "--at", "1,0", "--fill", "r", "--size", "2x3")
        art = pxa.load(self.source)
        self.assertEqual([r for r in art.frames[0].rows], [".rr.", ".rr.", ".rr."])

    def test_out_of_bounds_is_clipped_and_reported(self):
        out = run_cli("patch", self.source, "--at", "3,2", "--rows", "kk,kk")
        self.assertIn("fell outside", out)
        art = pxa.load(self.source)
        self.assertEqual(art.frames[0].rows[2], "...k")
        self.assertEqual((art.width, art.height), (4, 3))

    def test_dry_run_leaves_the_file_untouched(self):
        with open(self.source) as fh:
            before = fh.read()
        out = run_cli("patch", self.source, "--at", "0,0", "--fill", "k",
                      "--size", "2x2", "--dry-run")
        self.assertIn("dry run", out)
        with open(self.source) as fh:
            self.assertEqual(fh.read(), before)

    def test_requires_exactly_one_source(self):
        for extra in ([], ["--rows", "kk", "--fill", "k", "--size", "1x1"]):
            result = subprocess.run(
                [sys.executable, CLI, "patch", self.source, "--at", "0,0"] + extra,
                capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("exactly one", result.stderr)

    def test_stamp_from_part_merges_palettes_by_colour(self):
        part = self.path("part.pxa")
        with open(part, "w") as fh:
            # Same red as the target, plus a colour the target does not have,
            # both under different characters.
            fh.write("palette:\n  , transparent\n  z #ff0000\n  q #00ff00\n"
                     "\nframe main\n  ,z\n  qz\n")

        run_cli("patch", self.source, "--at", "1,1", "--from", part)
        art = pxa.load(self.source)

        self.assertEqual(art.frames[0].rows[1], "..r.")   # transparent skipped
        green = [k for k in art.order if art.palette[k] == (0, 255, 0, 255)]
        self.assertEqual(len(green), 1, "green should be added exactly once")
        self.assertEqual(art.frames[0].rows[2][1:3], green[0] + "r")
        # The existing red key was reused rather than duplicated.
        reds = [k for k in art.order if art.palette[k] == (255, 0, 0, 255)]
        self.assertEqual(reds, ["r"])

    def test_outline_rings_the_stamped_region(self):
        run_cli("patch", self.source, "--at", "0,0", "--fill", "r", "--size", "4x3")
        run_cli("patch", self.source, "--at", "1,1", "--rows", "r", "--outline", "k")
        rows = pxa.load(self.source).frames[0].rows
        self.assertEqual(rows[0][1], "k")   # above
        self.assertEqual(rows[2][1], "k")   # below
        self.assertEqual(rows[1], "krkr")   # left and right, centre untouched

    def test_outline_does_not_paint_onto_transparency(self):
        run_cli("patch", self.source, "--at", "1,1", "--rows", "r", "--outline", "k")
        rows = pxa.load(self.source).frames[0].rows
        self.assertEqual(rows[1], ".r..")
        self.assertEqual(rows[0], "....")

    def test_rejects_ragged_rows(self):
        result = subprocess.run(
            [sys.executable, CLI, "patch", self.source, "--at", "0,0",
             "--rows", "kk,k"], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("characters", result.stderr)

    def test_rejects_unknown_fill_colour(self):
        result = subprocess.run(
            [sys.executable, CLI, "patch", self.source, "--at", "0,0",
             "--fill", "Z", "--size", "1x1"], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not in the palette", result.stderr)


class TestExtractAndMirror(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()

    def path(self, name):
        return os.path.join(self.dir, name)

    def test_extract_round_trips_through_patch(self):
        source = os.path.join(EXAMPLES, "heart.pxa")
        part = self.path("part.pxa")
        run_cli("extract", source, "-o", part, "--at", "4,4", "--size", "8x6",
                "--quiet")

        extracted = pxa.load(part)
        self.assertEqual((extracted.width, extracted.height), (8, 6))

        original = pxa.load(source)
        target = self.path("blank.pxa")
        run_cli("new", target, "--size", "8x6")
        run_cli("patch", target, "--at", "0,0", "--from", part)

        # The stamped copy should be pixel-identical to the region it came from.
        stamped = pxa.load(target)
        for y in range(6):
            for x in range(8):
                self.assertEqual(
                    stamped.palette[stamped.frames[0].rows[y][x]],
                    original.palette[original.frames[0].rows[y + 4][x + 4]],
                    "mismatch at %d,%d" % (x, y))

    def test_extract_builds_a_minimal_palette(self):
        source = os.path.join(EXAMPLES, "heart.pxa")
        part = self.path("corner.pxa")
        # A fully transparent corner should reduce to just the transparent key.
        run_cli("extract", source, "-o", part, "--at", "0,0", "--size", "2x2",
                "--quiet")
        self.assertEqual(pxa.load(part).order, ["."])

    def test_mirror_vertical(self):
        source = self.path("m.pxa")
        with open(source, "w") as fh:
            fh.write("palette:\n  . transparent\n  k #000\n  r #f00\n"
                     "\nframe a\n  kr..\n  rk..\n")
        run_cli("mirror", source)
        rows = pxa.load(source).frames[0].rows
        self.assertEqual(rows, ["krrk", "rkkr"])

    def test_mirror_keeps_the_centre_column_when_odd(self):
        source = self.path("odd.pxa")
        with open(source, "w") as fh:
            fh.write("palette:\n  . transparent\n  k #000\n  r #f00\n"
                     "\nframe a\n  kr...\n")
        run_cli("mirror", source)
        self.assertEqual(pxa.load(source).frames[0].rows, ["kr.rk"])

    def test_mirror_from_the_right(self):
        source = self.path("r.pxa")
        with open(source, "w") as fh:
            fh.write("palette:\n  . transparent\n  k #000\n  r #f00\n"
                     "\nframe a\n  ..kr\n")
        run_cli("mirror", source, "--source", "right")
        self.assertEqual(pxa.load(source).frames[0].rows, ["rkkr"])

    def test_mirror_horizontal(self):
        source = self.path("h.pxa")
        with open(source, "w") as fh:
            fh.write("palette:\n  . transparent\n  k #000\n"
                     "\nframe a\n  kk\n  ..\n  ..\n  ..\n")
        run_cli("mirror", source, "--axis", "horizontal")
        self.assertEqual(pxa.load(source).frames[0].rows, ["kk", "..", "..", "kk"])


class TestPaletteHelpers(unittest.TestCase):
    def test_key_for_color_reuses_and_allocates(self):
        art = pxa.parse(SAMPLE)
        self.assertEqual(pxa.key_for_color(art, (255, 0, 0, 255)), "r")
        before = len(art.order)
        new_key = pxa.key_for_color(art, (1, 2, 3, 255))
        self.assertEqual(len(art.order), before + 1)
        self.assertNotIn(new_key, ("k", "r", "."))
        self.assertEqual(art.palette[new_key], (1, 2, 3, 255))
        # Asking again returns the same key rather than allocating another.
        self.assertEqual(pxa.key_for_color(art, (1, 2, 3, 255)), new_key)

    def test_transparent_keys(self):
        art = pxa.parse(SAMPLE)
        self.assertEqual(pxa.transparent_keys(art), {"."})


class TestExamples(unittest.TestCase):
    def test_every_example_parses(self):
        names = [n for n in os.listdir(EXAMPLES) if n.endswith(".pxa")]
        self.assertTrue(names, "no examples found")
        for name in names:
            art = pxa.load(os.path.join(EXAMPLES, name))
            self.assertGreater(len(art.frames), 0, name)
            self.assertGreater(art.width, 0, name)
            unused = set(art.order) - art.used_chars()
            self.assertFalse(unused, "%s declares unused colours: %s" % (name, unused))


if __name__ == "__main__":
    unittest.main()
