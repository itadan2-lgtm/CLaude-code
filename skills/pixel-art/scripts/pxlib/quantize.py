"""Turning an ordinary image into pixel art: downsample, then quantise.

Used by ``pixelart import``. The result is a ``.pxa`` document, so an imported
image becomes editable text that can be cleaned up by hand afterwards.
"""

from . import palettes

ALPHA_CUTOFF = 128


def downsample(width, height, pixels, target_w, target_h):
    """Box-average down to the target grid, weighting colour by alpha."""
    out = bytearray(target_w * target_h * 4)
    for ty in range(target_h):
        y0 = ty * height // target_h
        y1 = max(y0 + 1, (ty + 1) * height // target_h)
        for tx in range(target_w):
            x0 = tx * width // target_w
            x1 = max(x0 + 1, (tx + 1) * width // target_w)

            r = g = b = a = 0.0
            weight = 0.0
            count = 0
            for y in range(y0, y1):
                base = y * width * 4
                for x in range(x0, x1):
                    offset = base + x * 4
                    pa = pixels[offset + 3]
                    alpha = pa / 255.0
                    r += pixels[offset] * alpha
                    g += pixels[offset + 1] * alpha
                    b += pixels[offset + 2] * alpha
                    a += pa
                    weight += alpha
                    count += 1

            offset = (ty * target_w + tx) * 4
            if count == 0 or weight == 0:
                out[offset:offset + 4] = bytes((0, 0, 0, 0))
            else:
                out[offset] = min(255, int(r / weight))
                out[offset + 1] = min(255, int(g / weight))
                out[offset + 2] = min(255, int(b / weight))
                out[offset + 3] = min(255, int(a / count))
    return out


def _median_cut(samples, target):
    """Classic median-cut colour reduction over a list of (r, g, b) tuples."""
    if not samples:
        return [(0, 0, 0)]
    buckets = [samples]
    while len(buckets) < target:
        # Split the bucket with the widest single-channel spread.
        candidate = -1
        best_range = 0
        best_channel = 0
        for i, bucket in enumerate(buckets):
            if len(bucket) < 2:
                continue
            for channel in range(3):
                values = [p[channel] for p in bucket]
                spread = max(values) - min(values)
                if spread > best_range:
                    best_range, candidate, best_channel = spread, i, channel
        if candidate < 0 or best_range == 0:
            break
        bucket = sorted(buckets.pop(candidate), key=lambda p: p[best_channel])
        middle = len(bucket) // 2
        buckets.append(bucket[:middle])
        buckets.append(bucket[middle:])

    colours = []
    for bucket in buckets:
        if not bucket:
            continue
        n = len(bucket)
        colours.append(tuple(sum(p[c] for p in bucket) // n for c in range(3)))
    return colours or [(0, 0, 0)]


def build_palette(width, height, pixels, colours=16, sample_step=1):
    """Derive a palette from image content."""
    samples = []
    for i in range(0, len(pixels), 4 * sample_step):
        if pixels[i + 3] >= ALPHA_CUTOFF:
            samples.append((pixels[i], pixels[i + 1], pixels[i + 2]))
    picked = _median_cut(samples, colours)
    picked.sort(key=lambda c: -palettes.luminance(c))
    return [(r, g, b, 255) for r, g, b in picked]


def nearest(colour, table):
    """Index of the closest palette entry, weighted for human perception."""
    r, g, b = colour[0], colour[1], colour[2]
    best_index = 0
    best_distance = None
    for i, (pr, pg, pb, pa) in enumerate(table):
        if pa == 0:
            continue
        dr, dg, db = r - pr, g - pg, b - pb
        distance = 2 * dr * dr + 4 * dg * dg + 3 * db * db
        if best_distance is None or distance < best_distance:
            best_distance, best_index = distance, i
    return best_index


def quantize(width, height, pixels, table, dither=False):
    """Map every pixel to a palette index. ``-1`` marks a transparent pixel."""
    work = [float(v) for v in pixels] if dither else pixels
    result = [-1] * (width * height)

    for y in range(height):
        for x in range(width):
            offset = (y * width + x) * 4
            if pixels[offset + 3] < ALPHA_CUTOFF:
                continue
            colour = (work[offset], work[offset + 1], work[offset + 2])
            index = nearest(colour, table)
            result[y * width + x] = index

            if not dither:
                continue
            target = table[index]
            error = [colour[c] - target[c] for c in range(3)]
            for dx, dy, weight in ((1, 0, 7 / 16), (-1, 1, 3 / 16),
                                   (0, 1, 5 / 16), (1, 1, 1 / 16)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < width and 0 <= ny < height):
                    continue
                noffset = (ny * width + nx) * 4
                for c in range(3):
                    work[noffset + c] = max(0.0, min(255.0,
                                                     work[noffset + c] + error[c] * weight))
    return result


def to_rows(indices, width, height, keys, transparent_key="."):
    rows = []
    for y in range(height):
        row = []
        for x in range(width):
            index = indices[y * width + x]
            row.append(transparent_key if index < 0 else keys[index])
        rows.append("".join(row))
    return rows
