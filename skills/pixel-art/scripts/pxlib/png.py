"""Dependency-free PNG encoder/decoder.

Everything is kept as 8-bit RGBA in a flat ``bytearray`` of length
``width * height * 4``. Only the standard library (``zlib``, ``struct``) is
used, so the toolchain runs anywhere Python does.
"""

import struct
import zlib

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"


class PNGError(Exception):
    pass


# --------------------------------------------------------------------------
# encoding
# --------------------------------------------------------------------------

def _chunk(tag, data):
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def encode(width, height, pixels):
    """Encode a flat RGBA buffer into PNG bytes."""
    expected = width * height * 4
    if len(pixels) != expected:
        raise PNGError(
            "pixel buffer is %d bytes, expected %d for %dx%d RGBA"
            % (len(pixels), expected, width, height)
        )

    stride = width * 4
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type 0 (None) keeps the encoder simple and fast
        raw += pixels[y * stride:(y + 1) * stride]

    out = bytearray(PNG_MAGIC)
    out += _chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    out += _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    out += _chunk(b"IEND", b"")
    return bytes(out)


def save(path, width, height, pixels):
    with open(path, "wb") as fh:
        fh.write(encode(width, height, pixels))


# --------------------------------------------------------------------------
# decoding
# --------------------------------------------------------------------------

def _unfilter(raw, width, height, bpp, stride):
    out = bytearray(height * stride)
    prev = bytearray(stride)
    pos = 0
    for y in range(height):
        if pos >= len(raw):
            raise PNGError("truncated image data")
        ftype = raw[pos]
        pos += 1
        line = bytearray(raw[pos:pos + stride])
        if len(line) != stride:
            raise PNGError("truncated scanline %d" % y)
        pos += stride

        if ftype == 0:
            pass
        elif ftype == 1:  # Sub
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 0xFF
        elif ftype == 2:  # Up
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif ftype == 3:  # Average
            for i in range(stride):
                left = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:  # Paeth
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                if pa <= pb and pa <= pc:
                    pr = a
                elif pb <= pc:
                    pr = b
                else:
                    pr = c
                line[i] = (line[i] + pr) & 0xFF
        else:
            raise PNGError("unknown scanline filter %d" % ftype)

        out[y * stride:(y + 1) * stride] = line
        prev = line
    return out


def _unpack_bits(line, width, depth, channels):
    """Expand sub-byte samples into one value per sample."""
    values = []
    per_byte = 8 // depth
    mask = (1 << depth) - 1
    needed = width * channels
    for byte in line:
        for k in range(per_byte):
            shift = 8 - depth * (k + 1)
            values.append((byte >> shift) & mask)
            if len(values) == needed:
                return values
    return values


def decode(data):
    """Decode PNG bytes into ``(width, height, bytearray RGBA)``."""
    if not data.startswith(PNG_MAGIC):
        raise PNGError("not a PNG file (bad signature)")

    pos = len(PNG_MAGIC)
    width = height = depth = ctype = interlace = None
    plte = b""
    trns = None
    idat = bytearray()

    while pos + 8 <= len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        tag = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length  # length + tag + body + crc

        if tag == b"IHDR":
            (width, height, depth, ctype, _comp, _filt, interlace) = struct.unpack(
                ">IIBBBBB", body
            )
        elif tag == b"PLTE":
            plte = body
        elif tag == b"tRNS":
            trns = body
        elif tag == b"IDAT":
            idat += body
        elif tag == b"IEND":
            break

    if width is None:
        raise PNGError("missing IHDR chunk")
    if interlace:
        raise PNGError("interlaced PNGs are not supported; re-save without Adam7")

    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(ctype)
    if channels is None:
        raise PNGError("unsupported colour type %d" % ctype)
    if depth not in (1, 2, 4, 8, 16):
        raise PNGError("unsupported bit depth %d" % depth)
    if ctype == 3 and not plte:
        raise PNGError("palette image without a PLTE chunk")

    bits_per_pixel = depth * channels
    stride = (width * bits_per_pixel + 7) // 8
    bpp = max(1, bits_per_pixel // 8)
    raw = _unfilter(zlib.decompress(bytes(idat)), width, height, bpp, stride)

    out = bytearray(width * height * 4)
    smax = (1 << depth) - 1

    for y in range(height):
        line = raw[y * stride:(y + 1) * stride]
        if depth == 16:
            samples = [
                (line[i] << 8) | line[i + 1] for i in range(0, len(line), 2)
            ]
        elif depth == 8:
            samples = line
        else:
            samples = _unpack_bits(line, width, depth, channels)

        for x in range(width):
            base = (x * channels)
            o = (y * width + x) * 4
            if ctype == 0:  # greyscale
                v = samples[base]
                v = v >> 8 if depth == 16 else (v * 255 // smax if depth != 8 else v)
                out[o] = out[o + 1] = out[o + 2] = v
                out[o + 3] = 255
            elif ctype == 2:  # RGB
                r, g, b = samples[base], samples[base + 1], samples[base + 2]
                if depth == 16:
                    r, g, b = r >> 8, g >> 8, b >> 8
                out[o], out[o + 1], out[o + 2], out[o + 3] = r, g, b, 255
            elif ctype == 3:  # indexed
                idx = samples[base]
                if idx * 3 + 2 >= len(plte):
                    raise PNGError("palette index %d out of range" % idx)
                out[o] = plte[idx * 3]
                out[o + 1] = plte[idx * 3 + 1]
                out[o + 2] = plte[idx * 3 + 2]
                out[o + 3] = trns[idx] if trns and idx < len(trns) else 255
            elif ctype == 4:  # grey + alpha
                v, a = samples[base], samples[base + 1]
                if depth == 16:
                    v, a = v >> 8, a >> 8
                out[o] = out[o + 1] = out[o + 2] = v
                out[o + 3] = a
            else:  # RGBA
                r, g, b, a = samples[base:base + 4]
                if depth == 16:
                    r, g, b, a = r >> 8, g >> 8, b >> 8, a >> 8
                out[o], out[o + 1], out[o + 2], out[o + 3] = r, g, b, a

    return width, height, out


def load(path):
    with open(path, "rb") as fh:
        return decode(fh.read())
