# Palettes

Run `pixelart.py palettes` to see them all with swatches, or
`pixelart.py palettes pico8` to print a palette block ready to paste into a
`.pxa` file.

## Built in

| Name | Colours | Character |
| --- | --- | --- |
| `1bit` | 2 | Pure black and white. Forces you to solve form with shape alone |
| `ink` | 2 | Softened 1-bit: warm paper, soft ink |
| `gameboy` | 4 | Original DMG green. No hue choices at all |
| `gameboy-pocket` | 4 | The later grey screen |
| `cga` | 16 | IBM CGA. Harsh, nostalgic, unmistakably 1984 |
| `pico8` | 16 | Punchy, friendly, extremely legible. Great default |
| `sweetie16` | 16 | Clean ramps in every hue. The best all-purpose choice |
| `db16` | 16 | DawnBringer 16. Muted and painterly, strong for environments |
| `db32` | 32 | DawnBringer 32. Wide coverage, usable ramps everywhere |
| `endesga32` | 32 | Saturated and modern, built for game sprites |
| `nes` | 64 | Approximation of the NES 2C02 output |

## Choosing

- **A specific console look** — `gameboy` or `nes` for 8-bit, `db32` or
  `endesga32` for 16-bit.
- **A UI icon set** — `pico8` or `sweetie16`. High legibility at small sizes.
- **Something moody** — `db16`. It is deliberately desaturated, so anything
  bright you place reads as significant.
- **A constraint exercise** — `1bit` or `gameboy`. Limits produce better shapes.

If the request names colours ("a purple dragon"), write your own palette rather
than forcing a built-in to fit.

## Authenticity notes

Real hardware had rules, and honouring them is most of what makes a sprite look
period-correct:

- **NES**: each sprite got 3 colours plus transparent, from a fixed 64-colour
  set. Sprites were 8x8 or 8x16, composed into larger characters.
- **Game Boy**: 4 shades of one green, full stop. All form comes from value.
- **SNES / Mega Drive era**: 16 colours per sprite, and that is why `db32` and
  `endesga32` feel like that era even though they are modern palettes.

## Building your own

Start from the base colour of the largest area, then:

1. **Set the value range first.** Decide the darkest and lightest points, then
   fill in 1-3 steps between. Even spacing matters more than exact hues.
2. **Shift hue with value.** Shadows toward blue or purple, highlights toward
   yellow or orange. See `technique.md` section 3.
3. **Pick one dark for outlines** and use it everywhere. A shared outline colour
   is what makes a set of sprites look like a set.
4. **Add an accent** that appears nowhere else, for the thing you want looked at
   first — an eye, a gem, a flame.

A working sprite palette is often as small as:

```
palette:
  . transparent
  k #2b1d2e   # shared outline
  d #6b3a4a   # shadow
  b #b5566a   # base
  l #e88f8f   # light
  w #ffe8d6   # highlight / accent
```
