# Parts

Reusable components. A good face, hand, wing or prop is expensive to draw once
and free to use forever — this is where the second use comes from.

## Using a part

```bash
pixelart.py patch sprite.pxa --at 17,10 --from parts/face-vampire.pxa --outline k
```

Parts are stamped **by colour, not by character**. The part's palette is merged
into the target file, reusing characters that already hold the same colour and
allocating new ones for the rest, so a part drawn with `k a s n` drops cleanly
into a sprite that happens to use `. o q w` for those same colours.

Fully transparent cells in a part mean "leave whatever is underneath", so a part
with a transparent margin will not punch a hole around itself. `--outline CHAR`
rings the stamped region, which is what separates a head from the cape behind it.

## Saving a part

When something comes out well, cut it out and keep it:

```bash
pixelart.py extract boss.pxa -o parts/claw-left.pxa --at 6,38 --size 7x6 --name claw-left
```

`extract` rebuilds a minimal palette containing only the colours the region
actually uses.

## Conventions

- **Name by what it is, then the variant**: `face-vampire`, `face-knight`,
  `hand-claw`, `wing-bat`. Prefixes group related parts when the directory grows.
- **Keep a transparent margin** of at least one pixel so `--outline` has
  somewhere to draw and the part does not fuse with its surroundings.
- **Leave parts unoutlined** where they will sit against something else. Let the
  stamp add the outline at composition time, so the same face works on a light
  robe and a dark one.
- **Set `note:`** to say what the part is for and what size sprite it suits.

## Contents

| Part | Size | Notes |
| --- | --- | --- |
| `face-vampire.pxa` | 16x19 | Gaunt face, heavy brow, glowing eyes, fangs. Suits a 48px+ character |
