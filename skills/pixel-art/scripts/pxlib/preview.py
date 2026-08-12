"""Terminal preview.

Half-block characters let one text cell carry two pixels, so art shows up in
the terminal at roughly square proportions. This is the fast feedback loop:
draw, preview, fix, without ever leaving the shell.
"""

RESET = "\x1b[0m"
UPPER_HALF = "▀"

CHECK_LIGHT = (58, 62, 74)
CHECK_DARK = (44, 47, 57)


def _fg(rgb):
    return "\x1b[38;2;%d;%d;%dm" % rgb


def _bg(rgb):
    return "\x1b[48;2;%d;%d;%dm" % rgb


def _resolve(rgba, x, y, backdrop):
    """Flatten one pixel against the chosen backdrop."""
    r, g, b, a = rgba
    if a == 255:
        return (r, g, b)
    if backdrop is None:
        base = CHECK_LIGHT if ((x // 2) + (y // 2)) % 2 == 0 else CHECK_DARK
    else:
        base = backdrop[:3]
    if a == 0:
        return base
    alpha = a / 255.0
    return tuple(int(c * alpha + base[i] * (1 - alpha)) for i, c in enumerate((r, g, b)))


def render(art, frame, backdrop=None, guides=False, zoom=1):
    """Return an ANSI string showing one frame."""
    width, height = frame.width, frame.height
    lines = []

    def pixel(x, y):
        if y >= height:
            return _resolve((0, 0, 0, 0), x, y, backdrop)
        return _resolve(art.palette[frame.rows[y][x]], x, y, backdrop)

    if guides:
        tens = "   " + "".join(str((x // 10) % 10) if x % 5 == 0 else " "
                               for x in range(width) for _ in range(zoom))
        ones = "   " + "".join(str(x % 10) if x % 5 == 0 else "·"
                               for x in range(width) for _ in range(zoom))
        lines.append(tens.rstrip())
        lines.append(ones)

    for y in range(0, height, 2):
        cells = []
        for x in range(width):
            top = pixel(x, y)
            bottom = pixel(x, y + 1)
            cells.append(_fg(top) + _bg(bottom) + UPPER_HALF * zoom)
        prefix = "%2d " % y if guides else ""
        lines.append(prefix + "".join(cells) + RESET)

    return "\n".join(lines)


def render_ascii(art, frame, guides=False):
    """Plain character grid, for when colour is not wanted or not available."""
    lines = []
    if guides:
        width = frame.width
        lines.append("    " + "".join(str((x // 10) % 10) if x % 5 == 0 else " "
                                      for x in range(width)))
        lines.append("    " + "".join(str(x % 10) if x % 5 == 0 else "·"
                                      for x in range(width)))
    for y, row in enumerate(frame.rows):
        lines.append(("%3d " % y if guides else "") + row)
    return "\n".join(lines)


def palette_swatches(art):
    """One line per palette entry: swatch, character and hex value."""
    from . import palettes

    lines = []
    used = art.used_chars()
    for key in art.order:
        rgba = art.palette[key]
        if rgba[3] == 0:
            swatch = "\x1b[2m[ ]" + RESET
        else:
            swatch = _bg(rgba[:3]) + "   " + RESET
        mark = " " if key in used else " (unused)"
        lines.append("  %s  %s  %s%s" % (swatch, key, palettes.format_color(rgba), mark))
    return "\n".join(lines)
