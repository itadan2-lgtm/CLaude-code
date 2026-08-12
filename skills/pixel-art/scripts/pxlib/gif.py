"""Dependency-free animated GIF encoder (GIF89a + LZW).

Frames are supplied as index buffers over a shared colour table, which is
exactly how ``.pxa`` art is already stored, so no quantisation is needed.
"""

import struct

MAX_CODE = 4095


class GIFError(Exception):
    pass


class _BitWriter:
    """LSB-first bit packer, as required by the GIF variant of LZW."""

    def __init__(self):
        self.acc = 0
        self.nbits = 0
        self.out = bytearray()

    def write(self, code, size):
        self.acc |= code << self.nbits
        self.nbits += size
        while self.nbits >= 8:
            self.out.append(self.acc & 0xFF)
            self.acc >>= 8
            self.nbits -= 8

    def flush(self):
        if self.nbits:
            self.out.append(self.acc & 0xFF)
            self.acc = 0
            self.nbits = 0


def lzw_encode(indices, min_code_size):
    """Compress a sequence of palette indices into a GIF LZW bitstream."""
    clear_code = 1 << min_code_size
    end_code = clear_code + 1

    writer = _BitWriter()
    table = {}

    def reset_table():
        table.clear()
        for i in range(clear_code):
            table[bytes([i])] = i
        return min_code_size + 1, end_code + 1

    code_size, next_code = reset_table()
    writer.write(clear_code, code_size)

    if not indices:
        writer.write(end_code, code_size)
        writer.flush()
        return bytes(writer.out)

    prefix = bytes([indices[0]])
    for value in indices[1:]:
        candidate = prefix + bytes([value])
        if candidate in table:
            prefix = candidate
            continue

        writer.write(table[prefix], code_size)
        if next_code > MAX_CODE:
            writer.write(clear_code, code_size)
            code_size, next_code = reset_table()
        else:
            if next_code == (1 << code_size) and code_size < 12:
                code_size += 1
            table[candidate] = next_code
            next_code += 1
        prefix = bytes([value])

    writer.write(table[prefix], code_size)
    writer.write(end_code, code_size)
    writer.flush()
    return bytes(writer.out)


def _sub_blocks(data):
    out = bytearray()
    for i in range(0, len(data), 255):
        block = data[i:i + 255]
        out.append(len(block))
        out += block
    out.append(0)
    return out


def encode(width, height, palette, frames, delays, transparent_index=None,
           loop=True):
    """Build an animated GIF.

    ``palette``   list of ``(r, g, b)`` tuples, at most 256 entries.
    ``frames``    list of index buffers, each ``width * height`` long.
    ``delays``    per-frame delay in milliseconds.
    """
    if not frames:
        raise GIFError("no frames to encode")
    if len(palette) > 256:
        raise GIFError("GIF supports at most 256 colours, got %d" % len(palette))

    # The colour table size must be a power of two, minimum 2 entries.
    bits = max(1, (len(palette) - 1).bit_length())
    table_size = 1 << bits
    table = bytearray()
    for r, g, b in palette:
        table += bytes((r, g, b))
    table += bytes(3 * (table_size - len(palette)))

    out = bytearray(b"GIF89a")
    packed = 0x80 | ((bits - 1) << 4) | (bits - 1)  # GCT present, colour depth
    out += struct.pack("<HHBBB", width, height, packed, 0, 0)
    out += table

    if loop:
        out += b"\x21\xFF\x0BNETSCAPE2.0\x03\x01\x00\x00\x00"

    # Disposal 2 (restore to background) keeps transparent pixels from
    # smearing across frames; disposal 1 (leave in place) is fine otherwise.
    disposal = 2 if transparent_index is not None else 1
    min_code_size = max(2, bits)

    for frame, delay_ms in zip(frames, delays):
        if len(frame) != width * height:
            raise GIFError("frame buffer size does not match %dx%d" % (width, height))
        centiseconds = max(1, int(round(delay_ms / 10.0)))
        flags = (disposal << 2) | (1 if transparent_index is not None else 0)
        out += b"\x21\xF9\x04"
        out += struct.pack("<BHBB", flags, centiseconds, transparent_index or 0, 0)
        out += b"\x2C"
        out += struct.pack("<HHHHB", 0, 0, width, height, 0)
        out.append(min_code_size)
        out += _sub_blocks(lzw_encode(frame, min_code_size))

    out += b"\x3B"
    return bytes(out)


def save(path, width, height, palette, frames, delays, transparent_index=None,
         loop=True):
    data = encode(width, height, palette, frames, delays, transparent_index, loop)
    with open(path, "wb") as fh:
        fh.write(data)
