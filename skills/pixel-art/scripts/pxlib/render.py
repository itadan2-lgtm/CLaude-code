"""Rasterising helpers: nearest-neighbour scaling, guides and sprite sheets."""

from . import png

# 3x5 bitmap digits, used to label the guide ruler.
_DIGITS = {
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "111", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "010", "010", "010"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
}


class Canvas:
    """A mutable RGBA image."""

    def __init__(self, width, height, fill=(0, 0, 0, 0), data=None):
        self.width = width
        self.height = height
        if data is not None:
            self.data = bytearray(data)
        else:
            self.data = bytearray(bytes(fill) * (width * height))

    def set(self, x, y, rgba):
        if 0 <= x < self.width and 0 <= y < self.height:
            offset = (y * self.width + x) * 4
            self.data[offset:offset + 4] = bytes(rgba)

    def get(self, x, y):
        offset = (y * self.width + x) * 4
        return tuple(self.data[offset:offset + 4])

    def blend(self, x, y, rgba):
        """Alpha-composite ``rgba`` over the existing pixel."""
        if not (0 <= x < self.width and 0 <= y < self.height):
            return
        sr, sg, sb, sa = rgba
        if sa == 0:
            return
        if sa == 255:
            self.set(x, y, rgba)
            return
        dr, dg, db, da = self.get(x, y)
        a = sa / 255.0
        out_a = sa + int(da * (1 - a))
        self.set(x, y, (
            int(sr * a + dr * (1 - a)),
            int(sg * a + dg * (1 - a)),
            int(sb * a + db * (1 - a)),
            min(255, out_a),
        ))

    def paste(self, other, x0, y0):
        for y in range(other.height):
            row = other.data[y * other.width * 4:(y + 1) * other.width * 4]
            ty = y0 + y
            if not (0 <= ty < self.height):
                continue
            start = (ty * self.width + x0) * 4
            self.data[start:start + len(row)] = row

    def save(self, path):
        png.save(path, self.width, self.height, self.data)


def scale(width, height, pixels, factor):
    """Nearest-neighbour upscale. The only correct way to enlarge pixel art."""
    if factor == 1:
        return width, height, bytearray(pixels)
    out_w, out_h = width * factor, height * factor
    out = bytearray(out_w * out_h * 4)
    for y in range(height):
        row = bytearray()
        for x in range(width):
            px = pixels[(y * width + x) * 4:(y * width + x) * 4 + 4]
            row += px * factor
        for k in range(factor):
            start = ((y * factor + k) * out_w) * 4
            out[start:start + len(row)] = row
    return out_w, out_h, out


def flatten(width, height, pixels, background):
    """Composite onto an opaque background colour."""
    if background is None:
        return bytearray(pixels)
    out = bytearray(pixels)
    br, bg, bb, ba = background
    for i in range(0, len(out), 4):
        a = out[i + 3]
        if a == 255:
            continue
        alpha = a / 255.0
        out[i] = int(out[i] * alpha + br * (1 - alpha))
        out[i + 1] = int(out[i + 1] * alpha + bg * (1 - alpha))
        out[i + 2] = int(out[i + 2] * alpha + bb * (1 - alpha))
        out[i + 3] = max(a, ba)
    return out


def checkerboard(width, height, pixels, cell=8,
                 light=(224, 224, 224, 255), dark=(192, 192, 192, 255)):
    """Composite over a checkerboard so transparency is visible in a preview."""
    canvas = Canvas(width, height)
    for y in range(height):
        for x in range(width):
            canvas.set(x, y, light if ((x // cell) + (y // cell)) % 2 == 0 else dark)
    for y in range(height):
        for x in range(width):
            offset = (y * width + x) * 4
            canvas.blend(x, y, tuple(pixels[offset:offset + 4]))
    return canvas.data


def _draw_digit(canvas, ch, x, y, colour):
    glyph = _DIGITS.get(ch)
    if not glyph:
        return
    for row, bits in enumerate(glyph):
        for col, bit in enumerate(bits):
            if bit == "1":
                canvas.set(x + col, y + row, colour)


def _draw_number(canvas, value, x, y, colour):
    for i, ch in enumerate(str(value)):
        _draw_digit(canvas, ch, x + i * 4, y, colour)


def with_guides(grid_w, grid_h, pixels, factor, major=8):
    """Render with a pixel grid and a numbered ruler.

    This is the view to look at while editing: it makes it possible to count
    cells and land an edit on an exact coordinate.
    """
    margin = 14
    line_minor = (255, 255, 255, 40)
    line_major = (255, 90, 90, 120)
    ruler_bg = (28, 30, 38, 255)
    ruler_fg = (170, 178, 200, 255)

    art_w, art_h, art = scale(grid_w, grid_h, pixels, factor)
    art = checkerboard(art_w, art_h, art, cell=max(4, factor))

    canvas = Canvas(art_w + margin, art_h + margin, fill=ruler_bg)
    canvas.paste(Canvas(art_w, art_h, data=art), margin, margin)

    for gx in range(grid_w + 1):
        x = margin + gx * factor
        colour = line_major if gx % major == 0 else line_minor
        for y in range(margin, canvas.height):
            canvas.blend(min(x, canvas.width - 1), y, colour)
    for gy in range(grid_h + 1):
        y = margin + gy * factor
        colour = line_major if gy % major == 0 else line_minor
        for x in range(margin, canvas.width):
            canvas.blend(x, min(y, canvas.height - 1), colour)

    step = major if factor * major >= 24 else major * 2
    for gx in range(0, grid_w, step):
        _draw_number(canvas, gx, margin + gx * factor + 2, 4, ruler_fg)
    for gy in range(0, grid_h, step):
        _draw_number(canvas, gy, 2, margin + gy * factor + 2, ruler_fg)

    return canvas.width, canvas.height, canvas.data


def sprite_sheet(art, factor=1, columns=None, padding=0,
                 background=(0, 0, 0, 0)):
    """Pack every frame into one image. Returns ``(canvas, metadata)``."""
    count = len(art.frames)
    columns = columns or count
    columns = max(1, min(columns, count))
    rows = (count + columns - 1) // columns

    cell_w = art.width * factor
    cell_h = art.height * factor
    sheet_w = columns * cell_w + padding * (columns + 1)
    sheet_h = rows * cell_h + padding * (rows + 1)

    canvas = Canvas(sheet_w, sheet_h, fill=background)
    meta = {
        "name": art.name,
        "image": None,
        "frameWidth": cell_w,
        "frameHeight": cell_h,
        "scale": factor,
        "columns": columns,
        "frames": [],
    }

    for index, frame in enumerate(art.frames):
        col, row = index % columns, index // columns
        x = padding + col * (cell_w + padding)
        y = padding + row * (cell_h + padding)
        _, _, pixels = scale(art.width, art.height, art.rgba(frame), factor)
        canvas.paste(Canvas(cell_w, cell_h, data=pixels), x, y)
        meta["frames"].append({
            "name": frame.name,
            "x": x, "y": y, "w": cell_w, "h": cell_h,
            "delay": art.frame_delay(frame),
        })

    return canvas, meta
