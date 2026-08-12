"""The ``.pxa`` pixel-art source format: parser, model and serialiser.

A ``.pxa`` file is plain text a language model (or a human) can write directly:
a small palette that maps single characters to colours, followed by one or more
frames drawn as a character grid.

    name: heart
    scale: 16

    palette:
      . transparent
      k #45283c
      r #d95763
      w #ffffff

    frame idle
      ..kkk..kkk..
      .kkrrkkrrkk.

Grammar notes
-------------
* ``key: value`` lines at column 0 set document metadata.
* ``palette:`` opens an indented block of ``CHAR COLOUR [label]`` entries.
* ``frame [name] [delay=ms]`` opens a block; every following non-blank line is
  a pixel row until a blank line or the next directive.
* ``#`` starts a comment *outside* pixel rows only, so ``#`` stays usable as a
  palette character inside art.
* A row may be prefixed with ``|`` to force literal interpretation. Use it if a
  row would otherwise look like a directive, or if trailing spaces matter.
"""

import re

from . import palettes

# Characters handed out when a palette is generated rather than authored.
# Ordered light to dark so the raw text grid reads like a rough sketch of the
# image, which makes the source far easier to edit by eye. '#' is reserved for
# comments, '|' for the literal-row escape and '.' for transparency, so none of
# them appear here.
RAMP_PRIMARY = "'`,:;~-+=iltrscvxnaoyzuqewbdpkhmOQ0DGB8&$%MW@"
RAMP_EXTRA = "^_<>!?/()[]{}*\"\\1723456IJLTYCSUAEKRPHNVXZFf"
DENSITY_RAMP = RAMP_PRIMARY + RAMP_EXTRA
TRANSPARENT_KEY = "."

META_KEYS = {"name", "scale", "delay", "loop", "background", "author", "note"}

_META = re.compile(r"^([A-Za-z][A-Za-z0-9_-]*)\s*:\s*(.*)$")
_FRAME = re.compile(r"^frame\b\s*:?\s*(.*)$")
_KWARG = re.compile(r"^([A-Za-z][A-Za-z0-9_-]*)=(.+)$")


class ParseError(Exception):
    pass


class Frame:
    def __init__(self, name, rows=None, delay=None):
        self.name = name
        self.rows = rows if rows is not None else []
        self.delay = delay

    @property
    def width(self):
        return len(self.rows[0]) if self.rows else 0

    @property
    def height(self):
        return len(self.rows)


class Art:
    """A parsed pixel-art document."""

    def __init__(self):
        self.name = "untitled"
        self.scale = 8
        self.delay = 120
        self.loop = True
        self.background = None
        self.note = None
        self.author = None
        self.palette = {}       # char -> (r, g, b, a)
        self.order = []         # palette chars in declaration order
        self.frames = []
        self.path = None

    # -- geometry ---------------------------------------------------------
    @property
    def width(self):
        return self.frames[0].width if self.frames else 0

    @property
    def height(self):
        return self.frames[0].height if self.frames else 0

    def frame_by_name(self, name):
        for frame in self.frames:
            if frame.name == name:
                return frame
        raise KeyError(name)

    def frame_delay(self, frame):
        return frame.delay if frame.delay is not None else self.delay

    # -- pixel access -----------------------------------------------------
    def rgba(self, frame):
        """Flat RGBA buffer for one frame at 1:1 scale."""
        out = bytearray(frame.width * frame.height * 4)
        pos = 0
        for row in frame.rows:
            for ch in row:
                out[pos:pos + 4] = bytes(self.palette[ch])
                pos += 4
        return out

    def indices(self, frame, key_order):
        """Frame as palette indices, for the GIF encoder."""
        lookup = {ch: i for i, ch in enumerate(key_order)}
        return bytes(lookup[ch] for row in frame.rows for ch in row)

    def used_chars(self):
        seen = set()
        for frame in self.frames:
            for row in frame.rows:
                seen.update(row)
        return seen


# --------------------------------------------------------------------------
# parsing
# --------------------------------------------------------------------------

def _parse_bool(value, lineno):
    lowered = value.strip().lower()
    if lowered in ("true", "yes", "on", "1"):
        return True
    if lowered in ("false", "no", "off", "0"):
        return False
    raise ParseError("line %d: expected true/false, got %r" % (lineno, value))


def _parse_int(value, lineno, field):
    try:
        return int(value.strip())
    except ValueError:
        raise ParseError("line %d: %s must be a whole number, got %r"
                         % (lineno, field, value))


def _set_meta(art, key, value, lineno):
    if key == "name":
        art.name = value.strip() or art.name
    elif key == "scale":
        art.scale = _parse_int(value, lineno, "scale")
        if art.scale < 1:
            raise ParseError("line %d: scale must be at least 1" % lineno)
    elif key == "delay":
        art.delay = _parse_int(value, lineno, "delay")
    elif key == "loop":
        art.loop = _parse_bool(value, lineno)
    elif key == "background":
        try:
            art.background = palettes.parse_color(value)
        except palettes.ColorError as exc:
            raise ParseError("line %d: %s" % (lineno, exc))
    elif key == "note":
        art.note = value.strip()
    elif key == "author":
        art.author = value.strip()


def _parse_palette_entry(art, line, lineno):
    """Read one ``CHAR COLOUR [label]`` line.

    ``k #101010``, ``k = #101010`` and ``k=#101010`` are all accepted. The key
    is always the first character, so punctuation like ``,`` or ``=`` works as
    a palette character too.
    """
    body = line.strip()
    if not body:
        return

    key = body[0]
    rest = body[1:].strip()
    if rest.startswith("="):
        rest = rest[1:].strip()

    tokens = rest.split()
    if not tokens:
        raise ParseError(
            "line %d: palette entry %r needs a colour, e.g. `%s #ff8844`"
            % (lineno, body, key)
        )

    try:
        rgba = palettes.parse_color(tokens[0])
    except palettes.ColorError as exc:
        raise ParseError("line %d: %s" % (lineno, exc))

    if key not in art.palette:
        art.order.append(key)
    art.palette[key] = rgba


def _parse_frame_header(text, lineno, index):
    name = None
    delay = None
    for token in text.split():
        kwarg = _KWARG.match(token)
        if kwarg:
            field, value = kwarg.group(1).lower(), kwarg.group(2)
            if field == "delay":
                delay = _parse_int(value, lineno, "delay")
            elif field == "name":
                name = value
            else:
                raise ParseError("line %d: unknown frame option %r" % (lineno, field))
        elif name is None:
            name = token
        else:
            raise ParseError("line %d: unexpected text %r in frame header"
                             % (lineno, token))
    return Frame(name or "frame%d" % (index + 1), delay=delay)


def parse(text, path=None):
    """Parse ``.pxa`` source into an :class:`Art`."""
    art = Art()
    art.path = path

    state = "top"      # top | palette | frame
    frame = None
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")

    def close_frame():
        nonlocal frame
        if frame is not None:
            if not frame.rows:
                raise ParseError("frame %r has no pixel rows" % frame.name)
            art.frames.append(frame)
            frame = None

    for i, raw in enumerate(lines):
        lineno = i + 1
        line = raw.rstrip("\n")

        if state == "frame":
            body = line.strip()
            if not body:
                close_frame()
                state = "top"
                continue
            if body.startswith("|"):
                # Literal row: everything after the bar is kept verbatim, which
                # preserves trailing spaces and defuses directive-like rows.
                frame.rows.append(line[line.index("|") + 1:])
                continue
            if _FRAME.match(body) or body.lower().startswith("palette:"):
                close_frame()
                state = "top"  # fall through and re-dispatch this line below
            else:
                frame.rows.append(body)
                continue

        if state == "palette":
            body = line.strip()
            if not body:
                state = "top"
                continue
            if body.startswith("#"):
                continue  # comment inside the palette block
            meta = _META.match(body)
            is_directive = (
                body.lower().startswith("palette:")
                or _FRAME.match(body)
                or (meta and meta.group(1).lower() in META_KEYS)
            )
            if not is_directive:
                _parse_palette_entry(art, line, lineno)
                continue
            state = "top"  # a directive ends the block; re-dispatch below

        # -- top level ----------------------------------------------------
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue

        if stripped.lower().startswith("palette:"):
            trailing = stripped.split(":", 1)[1].strip()
            if trailing:
                # "palette: pico8" seeds the block from a built-in palette.
                _seed_palette(art, trailing, lineno)
            state = "palette"
            continue

        frame_match = _FRAME.match(stripped)
        if frame_match:
            frame = _parse_frame_header(frame_match.group(1), lineno, len(art.frames))
            state = "frame"
            continue

        meta = _META.match(stripped)
        if meta and meta.group(1).lower() in META_KEYS:
            _set_meta(art, meta.group(1).lower(), meta.group(2), lineno)
            continue

        raise ParseError(
            "line %d: cannot understand %r. Expected a `key: value` setting, "
            "`palette:`, or `frame <name>`." % (lineno, stripped)
        )

    close_frame()
    validate(art)
    return art


def _seed_palette(art, spec, lineno):
    """Fill the palette from a built-in set, assigning ramp characters."""
    try:
        colours = palettes.get_palette(spec)
    except palettes.ColorError as exc:
        raise ParseError("line %d: %s" % (lineno, exc))
    keys = assign_keys(colours)
    for key, colour in zip(keys, colours):
        if key not in art.palette:
            art.order.append(key)
        art.palette[key] = colour


def validate(art):
    if not art.frames:
        raise ParseError("no frames found; add a `frame <name>` block")

    first = art.frames[0]
    for frame in art.frames:
        widths = {len(row) for row in frame.rows}
        if len(widths) > 1:
            counts = sorted(widths)
            offenders = [str(n + 1) for n, row in enumerate(frame.rows)
                         if len(row) != len(frame.rows[0])]
            raise ParseError(
                "frame %r has rows of different widths (%s); row(s) %s do not match "
                "the first row's width of %d"
                % (frame.name, ", ".join(str(w) for w in counts),
                   ", ".join(offenders[:8]), len(frame.rows[0]))
            )
        if (frame.width, frame.height) != (first.width, first.height):
            raise ParseError(
                "frame %r is %dx%d but frame %r is %dx%d; all frames must match"
                % (frame.name, frame.width, frame.height,
                   first.name, first.width, first.height)
            )

    known = set(art.palette)
    for frame in art.frames:
        for y, row in enumerate(frame.rows):
            for x, ch in enumerate(row):
                if ch not in known:
                    raise ParseError(
                        "frame %r uses %r at column %d, row %d but it is not in the "
                        "palette. Declared characters: %s"
                        % (frame.name, ch, x, y, " ".join(sorted(known)) or "(none)")
                    )
    return art


def load(path):
    with open(path, "r", encoding="utf-8") as fh:
        return parse(fh.read(), path=path)


# --------------------------------------------------------------------------
# serialising
# --------------------------------------------------------------------------

def assign_keys(colours):
    """Pick palette characters for a list of colours.

    Fully transparent colours get ``.``; the rest are handed characters from a
    light-to-dark density ramp ordered by luminance, so the text grid roughly
    resembles the picture.
    """
    opaque = [c for c in colours if c[3] != 0]
    ranked = sorted(range(len(opaque)), key=lambda i: -palettes.luminance(opaque[i]))

    # Small palettes get the friendlier characters, spread across the ramp so
    # the contrast between them is obvious. Large ones fall back to everything.
    ramp = RAMP_PRIMARY if len(opaque) <= len(RAMP_PRIMARY) else DENSITY_RAMP
    if len(opaque) > len(ramp):
        raise ValueError("too many colours (%d) for the character ramp (%d)"
                         % (len(opaque), len(ramp)))

    chars = [None] * len(opaque)
    step = max(1, len(ramp) // max(1, len(opaque)))
    for slot, idx in enumerate(ranked):
        chars[idx] = ramp[min(len(ramp) - 1, slot * step)] if len(opaque) > 1 else ramp[0]

    # Clamping at the end of the ramp can collide; repair by scanning for a
    # character nobody has taken yet.
    used = set()
    for i, ch in enumerate(chars):
        if ch in used:
            for candidate in ramp:
                if candidate not in used:
                    ch = candidate
                    break
        used.add(ch)
        chars[i] = ch

    out = []
    cursor = 0
    for colour in colours:
        if colour[3] == 0:
            out.append(TRANSPARENT_KEY)
        else:
            out.append(chars[cursor])
            cursor += 1
    return out


def next_key(art):
    """Pick a palette character nobody is using yet."""
    used = set(art.palette)
    for ch in DENSITY_RAMP:
        if ch not in used:
            return ch
    raise ValueError("the palette is full (%d colours); no characters left"
                     % len(art.palette))


def key_for_color(art, rgba):
    """Return the character for a colour, adding it to the palette if new.

    This is what lets a part drawn in one file be stamped into another: parts
    are matched by colour, not by which character happened to be used.
    """
    for key in art.order:
        if art.palette[key] == rgba:
            return key
    key = next_key(art)
    art.palette[key] = rgba
    art.order.append(key)
    return key


def transparent_keys(art):
    return {key for key, colour in art.palette.items() if colour[3] == 0}


def dumps(art):
    """Serialise an :class:`Art` back to ``.pxa`` source."""
    lines = []
    lines.append("name: %s" % art.name)
    lines.append("scale: %d" % art.scale)
    if len(art.frames) > 1:
        lines.append("delay: %d" % art.delay)
        lines.append("loop: %s" % ("true" if art.loop else "false"))
    if art.background is not None:
        lines.append("background: %s" % palettes.format_color(art.background))
    if art.note:
        lines.append("note: %s" % art.note)
    lines.append("")

    lines.append("palette:")
    width = max((len(palettes.format_color(art.palette[k])) for k in art.order), default=8)
    for key in art.order:
        colour = art.palette[key]
        label = "transparent" if colour[3] == 0 else ""
        entry = "  %s %-*s" % (key, width, palettes.format_color(colour))
        lines.append((entry + ("  # " + label if label else "")).rstrip())
    lines.append("")

    for frame in art.frames:
        header = "frame %s" % frame.name
        if frame.delay is not None:
            header += " delay=%d" % frame.delay
        lines.append(header)
        for row in frame.rows:
            lines.append("  " + row)
        lines.append("")

    return "\n".join(lines).rstrip() + "\n"


def save(path, art):
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(dumps(art))


def blank(name="untitled", width=16, height=16, palette_name=None, frames=1,
          scale=None):
    """Create an empty document ready to be drawn into."""
    art = Art()
    art.name = name
    art.scale = scale or max(1, min(24, 256 // max(width, height) or 1))
    art.palette[TRANSPARENT_KEY] = palettes.TRANSPARENT
    art.order.append(TRANSPARENT_KEY)

    if palette_name:
        colours = palettes.get_palette(palette_name)
        for key, colour in zip(assign_keys(colours), colours):
            if key == TRANSPARENT_KEY:
                continue
            if key not in art.palette:
                art.order.append(key)
            art.palette[key] = colour

    for i in range(frames):
        rows = [TRANSPARENT_KEY * width for _ in range(height)]
        art.frames.append(Frame("frame%d" % (i + 1), rows))
    return art
