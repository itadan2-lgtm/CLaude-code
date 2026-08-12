"""Built-in colour palettes and colour parsing helpers.

Working inside a fixed, small palette is the single biggest thing that makes
pixel art read as pixel art, so the renderer ships with a set of classic ones.
"""

import re

TRANSPARENT = (0, 0, 0, 0)

PALETTES = {
    # 2 colours -------------------------------------------------------------
    "1bit": ["#000000", "#ffffff"],
    "ink": ["#161616", "#f2f0e5"],

    # 4 colours -------------------------------------------------------------
    "gameboy": ["#0f380f", "#306230", "#8bac0f", "#9bbc0f"],
    "gameboy-pocket": ["#181818", "#4a4a4a", "#8c8c8c", "#c5c5c5"],

    # 16 colours ------------------------------------------------------------
    "pico8": [
        "#000000", "#1d2b53", "#7e2553", "#008751",
        "#ab5236", "#5f574f", "#c2c3c7", "#fff1e8",
        "#ff004d", "#ffa300", "#ffec27", "#00e436",
        "#29adff", "#83769c", "#ff77a8", "#ffccaa",
    ],
    "cga": [
        "#000000", "#0000aa", "#00aa00", "#00aaaa",
        "#aa0000", "#aa00aa", "#aa5500", "#aaaaaa",
        "#555555", "#5555ff", "#55ff55", "#55ffff",
        "#ff5555", "#ff55ff", "#ffff55", "#ffffff",
    ],
    "sweetie16": [
        "#1a1c2c", "#5d275d", "#b13e53", "#ef7d57",
        "#ffcd75", "#a7f070", "#38b764", "#257179",
        "#29366f", "#3b5dc9", "#41a6f6", "#73eff7",
        "#f4f4f4", "#94b0c2", "#566c86", "#333c57",
    ],
    "db16": [
        "#140c1c", "#442434", "#30346d", "#4e4a4e",
        "#854c30", "#346524", "#d04648", "#757161",
        "#597dce", "#d27d2c", "#8595a1", "#6daa2c",
        "#d2aa99", "#6dc2ca", "#dad45e", "#deeed6",
    ],

    # 32 colours ------------------------------------------------------------
    "db32": [
        "#000000", "#222034", "#45283c", "#663931",
        "#8f563b", "#df7126", "#d9a066", "#eec39a",
        "#fbf236", "#99e550", "#6abe30", "#37946e",
        "#4b692f", "#524b24", "#323c39", "#3f3f74",
        "#306082", "#5b6ee1", "#639bff", "#5fcde4",
        "#cbdbfc", "#ffffff", "#9badb7", "#847e87",
        "#696a6a", "#595652", "#76428a", "#ac3232",
        "#d95763", "#d77bba", "#8f974a", "#8a6f30",
    ],
    "endesga32": [
        "#be4a2f", "#d77643", "#ead4aa", "#e4a672",
        "#b86f50", "#733e39", "#3e2731", "#a22633",
        "#e43b44", "#f77622", "#feae34", "#fee761",
        "#63c74d", "#3e8948", "#265c42", "#193c3e",
        "#124e89", "#0099db", "#2ce8f5", "#ffffff",
        "#c0cbdc", "#8b9bb4", "#5a6988", "#3a4466",
        "#262b44", "#181425", "#ff0044", "#68386c",
        "#b55088", "#f6757a", "#e8b796", "#c28569",
    ],

    # 64 colours: approximation of the NES 2C02 output ----------------------
    "nes": [
        "#7c7c7c", "#0000fc", "#0000bc", "#4428bc",
        "#940084", "#a80020", "#a81000", "#881400",
        "#503000", "#007800", "#006800", "#005800",
        "#004058", "#000000", "#000000", "#000000",
        "#bcbcbc", "#0078f8", "#0058f8", "#6844fc",
        "#d800cc", "#e40058", "#f83800", "#e45c10",
        "#ac7c00", "#00b800", "#00a800", "#00a844",
        "#008888", "#000000", "#000000", "#000000",
        "#f8f8f8", "#3cbcfc", "#6888fc", "#9878f8",
        "#f878f8", "#f85898", "#f87858", "#fca044",
        "#f8b800", "#b8f818", "#58d854", "#58f898",
        "#00e8d8", "#787878", "#000000", "#000000",
        "#fcfcfc", "#a4e4fc", "#b8b8f8", "#d8b8f8",
        "#f8b8f8", "#f8a4c0", "#f0d0b0", "#fce0a8",
        "#f8d878", "#d8f878", "#b8f8b8", "#b8f8d8",
        "#00fcfc", "#f8d8f8", "#000000", "#000000",
    ],
}

PALETTE_NOTES = {
    "1bit": "Pure black and white. Forces you to solve form with shape alone.",
    "ink": "Softened 1-bit: warm paper, soft ink. Kinder on the eyes.",
    "gameboy": "Original DMG green. 4 shades, no hue choices at all.",
    "gameboy-pocket": "Later grey DMG screen. 4 neutral shades.",
    "pico8": "The PICO-8 fantasy console palette. Punchy, friendly, very legible.",
    "cga": "IBM CGA 16. Harsh, nostalgic, unmistakably 1984.",
    "sweetie16": "Balanced 16 with clean ramps. A great all-purpose default.",
    "db16": "DawnBringer 16. Muted and painterly, strong for environments.",
    "db32": "DawnBringer 32. Wide coverage with usable ramps in every hue.",
    "endesga32": "EDG32. Saturated and modern, built for game sprites.",
    "nes": "Approximation of the NES 2C02 output. Use 3 colours + transparent per sprite for authenticity.",
}

# A handful of plain-English names so palette blocks stay readable.
NAMED_COLORS = {
    "transparent": TRANSPARENT,
    "none": TRANSPARENT,
    "clear": TRANSPARENT,
    "empty": TRANSPARENT,
    "black": (0, 0, 0, 255),
    "white": (255, 255, 255, 255),
    "red": (255, 0, 0, 255),
    "green": (0, 128, 0, 255),
    "blue": (0, 0, 255, 255),
    "yellow": (255, 255, 0, 255),
    "cyan": (0, 255, 255, 255),
    "magenta": (255, 0, 255, 255),
    "orange": (255, 128, 0, 255),
    "purple": (128, 0, 128, 255),
    "brown": (139, 69, 19, 255),
    "pink": (255, 128, 170, 255),
    "grey": (128, 128, 128, 255),
    "gray": (128, 128, 128, 255),
}

_HEX = re.compile(r"^#([0-9a-fA-F]{3,8})$")
_PALETTE_REF = re.compile(r"^@([a-zA-Z0-9_-]+):(\d+)$")


class ColorError(Exception):
    pass


def parse_color(text):
    """Parse ``#rgb``, ``#rgba``, ``#rrggbb``, ``#rrggbbaa``, a colour name or
    a ``@palette:index`` reference into an ``(r, g, b, a)`` tuple."""
    token = text.strip()
    lowered = token.lower()

    if lowered in NAMED_COLORS:
        return NAMED_COLORS[lowered]

    ref = _PALETTE_REF.match(token)
    if ref:
        name, index = ref.group(1).lower(), int(ref.group(2))
        if name not in PALETTES:
            raise ColorError("unknown palette %r (try: %s)" % (name, ", ".join(sorted(PALETTES))))
        entries = PALETTES[name]
        if index >= len(entries):
            raise ColorError("palette %s has %d colours, index %d is out of range"
                             % (name, len(entries), index))
        return parse_color(entries[index])

    match = _HEX.match(token)
    if not match:
        raise ColorError("cannot read colour %r; use #rrggbb, a colour name, or @palette:index" % text)

    digits = match.group(1)
    if len(digits) in (3, 4):
        digits = "".join(ch * 2 for ch in digits)
    if len(digits) == 6:
        digits += "ff"
    if len(digits) != 8:
        raise ColorError("colour %r has an odd number of hex digits" % text)

    return tuple(int(digits[i:i + 2], 16) for i in range(0, 8, 2))


def format_color(rgba):
    r, g, b, a = rgba
    if a == 0:
        return "transparent"
    if a == 255:
        return "#%02x%02x%02x" % (r, g, b)
    return "#%02x%02x%02x%02x" % (r, g, b, a)


def get_palette(name):
    key = name.lower()
    if key not in PALETTES:
        raise ColorError("unknown palette %r (available: %s)"
                         % (name, ", ".join(sorted(PALETTES))))
    return [parse_color(c) for c in PALETTES[key]]


def luminance(rgba):
    r, g, b = rgba[0], rgba[1], rgba[2]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b
