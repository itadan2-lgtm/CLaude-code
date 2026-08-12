# Pixel art technique

Everything here is about small canvases, where every pixel is a decision you can
see. The rules below are the difference between "a small picture" and "pixel
art".

## 1. Silhouette first

Draw the shape in one flat colour and squint at it. If you cannot tell what it
is, no amount of shading will save it. Fix the silhouette before adding a single
second colour.

A good silhouette has **distinct extremities**: a hat that breaks the head's
outline, a tail that leaves the body, a weapon that sticks out. Blobs read as
blobs.

Test it by asking what the shape would look like as a black shadow. Game sprites
are recognised at a glance, not studied.

## 2. Size

| Size | Fits |
| --- | --- |
| 8x8 | A single readable idea: a heart, a key, a coin, one tile |
| 16x16 | An item with shading, a simple creature, a UI icon |
| 24x24 | A character with a face and a pose |
| 32x32 | A character with clothing details, a small vehicle |
| 64x64 | A portrait, a boss, an illustrated object |

Choose the smallest size that fits the idea. Detail you cannot afford turns into
noise, and noise at 16x16 looks like a mistake rather than a style.

Odd widths have a true centre column; even widths have a seam down the middle.
Pick odd when a sprite must be symmetric about a spine, even when it is built
from 2px units.

## 3. Palette

Use 4-16 colours for a sprite. More colours make choices harder, not the art
better.

Build **ramps**: 3-5 shades of one hue, from shadow to highlight. A ramp is the
unit of shading; a sprite usually needs one ramp per material (skin, cloth,
metal) plus a shared dark for outlines.

Two rules make ramps look painted rather than computed:

- **Shift the hue as value changes.** Shadows move toward blue/purple,
  highlights toward yellow/orange. A ramp that only changes brightness looks
  like grey paint tinted one colour.

  ```
  flat:    #6b2f2f  #a34747  #d46a6a   (same hue, dead)
  shifted: #5c2b45  #a34747  #e0995e   (purple shadow, warm highlight)
  ```

- **Keep the value steps even.** If two ramp colours are nearly the same
  brightness, one of them is doing no work. Delete it.

Reuse colours across ramps. Letting the shadow of one material double as the
midtone of another is what gives a limited palette its coherence.

See `palettes.md` for choosing a starting palette.

## 4. Outlines

Three approaches, in rising order of sophistication:

- **Full outline** in a single dark colour. Reads clearly at any size, looks
  like a cartoon or a Game Boy sprite. The safe default.
- **Selective outline**: outline only where the sprite meets the background or
  where forms overlap; drop it where the light hits. The sprite feels lit rather
  than drawn.
- **No outline**: the silhouette is defined by value contrast alone. Needs a
  controlled background and is easy to get wrong.

Never outline in pure black unless the palette is deliberately harsh. A dark
version of the sprite's own hue (a plum for red, a deep teal for green) sits in
the picture instead of cutting a hole in it.

Outlines should be **one pixel**. A two-pixel outline eats a 16x16 canvas alive.

## 5. Shading

Pick a light direction and keep it for the whole sprite — upper left is the
convention. Then:

- **Two or three values** per material. Shadow, base, light. Add a fourth only
  where the form genuinely needs it.
- **Shade the form, not the outline.** Shadow follows the surface turning away
  from the light, not a fixed offset from the edge.
- **Avoid pillow shading**, the most common beginner error: shading that rings
  the sprite's edge evenly and lights the centre, as if the object were a
  cushion. It flattens everything.

  ```
  pillow (wrong)        directional (right)
  kkkkkkkk              kkkkkkkk
  kddddddk              kllllldk
  kdllllsk              klllgddk
  kdllllsk              kllggddk
  kddddddk              kgggdddk
  kkkkkkkk              kkkkkkkk
  ```

- **Keep a hard terminator.** The line where light meets shadow should be a
  decisive shape, not a gradient. Gradients need more colours than you have.
- **Cast shadows sell contact.** One darker pixel row under a sprite tells the
  viewer it is standing on something rather than floating.

## 6. Banding

Banding is shading in even parallel strips, so a surface reads as stacked slabs
instead of a curve. It is what you get for free from any rule of the form "the
first two pixels are the dark one, the next is the mid one".

```
banded (wrong)        broken up (right)
kaabbccddee           kaabbcddcbb
kaabbccddee           kabbccddcbb
kaabbccddee           kaabccdddcb
kaabbccddee           kabbcddddcb
```

Three fixes, in order of effect:

- **Vary the band widths.** A ramp step that is 3 pixels wide here and 1 pixel
  wide there reads as a surface turning at different rates, which is what a
  curved surface actually does.
- **Break the run.** Let a band skip a row, or push one pixel of the next value
  into it. Perfectly parallel edges are the tell.
- **Cut across with a fold or a form line.** On cloth especially, a shadow that
  runs *against* the ramp direction destroys the striping instantly.

This is the single biggest reason a generated sprite looks generated. Any rule
that maps "distance from the edge" straight onto "palette index" will band, so
place the values by hand on anything the viewer is meant to look at.

## 7. Pose and asymmetry

A character drawn front-on and mirrored down the middle reads as an icon, not a
creature — the eye recognises perfect symmetry as manufactured. Mirroring is a
fine way to *draft* a shape. It is not a way to finish one.

Break it deliberately, cheapest first:

- **One thing raised.** A lifted arm, a cocked shoulder, a tilted head. One
  shifted limb is enough.
- **Weight on one side.** Move the hips or the base one or two pixels off
  centre and let the silhouette lean.
- **Asymmetric detail.** A cape swept to one side, a scar, one closed eye, hair
  falling across one half of the face.
- **Offset the light.** Even on a symmetric shape, shading from the upper left
  breaks the mirror — as long as you do not mirror the shading with it.

For a boss, the pose *is* the character. Decide what it is doing before you
decide what it looks like.

## 8. Jaggies

A diagonal is made of runs of pixels. When run lengths jump around, the eye sees
a lumpy line — "jaggies", the clearest sign of careless work.

```
bad                good
..xx......         ...xx.....
....x.....         .....xx...
.....xxx..         .......xx.
........x.         .........x
```

Rules for clean lines:

- Keep runs **consistent** (2,2,2,2) or **monotonic** (4,3,2,1). Never
  3,1,3 or 2,4,2.
- A 45-degree line is 1,1,1,1. A shallow line is 2,2,2,2 or 3,3,3,3.
- Where run length must change, change it once and keep going in the same
  direction.

This applies to outlines, to the edge of a shadow, and to every curve. Most of
the difference between amateur and professional pixel art lives here.

## 9. Anti-aliasing

Manual anti-aliasing means placing an intermediate colour at the inside corner of
a hard step to soften it. Use it sparingly and only:

- on curves that will be viewed at 1:1
- against a known background colour
- with a colour already in your palette

Do not anti-alias a sprite that will be upscaled — the whole point of nearest
neighbour scaling is that hard edges stay hard. And never anti-alias the outer
edge of a sprite with transparency behind it; you get a halo when it moves.

## 10. Dithering

Alternating two colours in a checker pattern fakes a third. It buys gradients on
a tiny palette and gives a deliberately retro texture.

```
gggggggg
gdgdgdgd
dddddddd
```

Use it for large flat areas — skies, floors, metal — not for 16x16 sprites,
where there is no room for the pattern to resolve and it just looks like noise.
Keep the pattern regular; scattered dithering reads as dirt.

## 11. Readability

- **Contrast against the background it will sit on.** A dark sprite on a dark
  level disappears. Render with `--bg` set to the intended background and check.
- **Eyes are the anchor.** On a character, place the eyes first and build the
  head around them. Two dark pixels with one lighter pixel of separation is
  usually enough; a single white pixel in a dark eye gives it life.
- **Check at 1:1.** Zoom in to work, then look at the sprite small. Details that
  vanish at 1:1 should be deleted, not kept "just in case".

## 12. Animation

Frames are cheap in a text format; timid frames are the problem. Push the
extremes.

**Useful frame counts**

| Frames | Motion |
| --- | --- |
| 2 | Idle bob, blink, flicker, a two-state toggle |
| 4 | Coin spin, bounce, simple attack, water |
| 6-8 | Walk cycle, run cycle, a swing with anticipation |

**Squash and stretch.** A bouncing object is taller and narrower rising, shorter
and wider on impact. Preserve the rough area: one row shorter, one column wider.
This single trick is most of what makes 2-frame animation feel alive.

**Anticipation.** Before a big move, go a little the other way. One frame of
crouch before a jump does more than three frames of the jump.

**Walk cycle in 4 frames** — contact, down, pass, up — then mirror the legs for
the second half. Move the whole body up and down by one pixel; a walk where only
the legs move looks like sliding.

**Timing carries weight.** Hold the extremes longer than the in-betweens. A slow
idle wants 200-300ms per frame; a spin wants 80-100ms. Per-frame `delay=` exists
precisely so the timing can be uneven, which is what makes it read as
deliberate.

**Secondary motion.** Hair, a cape and a tail lag one frame behind the body. Move
them a frame later than the thing they hang from.

## 13. Tiles

For a seamlessly tiling texture, the right edge must continue into the left edge
and the bottom into the top. Work in the middle, then check the seams by
rendering a 2x2 grid of the tile and looking at the joins.

Avoid a single distinctive feature in a tile — a bright flower, a crack — because
the eye picks it out and the repetition becomes obvious. Spread the interest
evenly, or make several variant tiles.
