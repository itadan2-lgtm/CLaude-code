---
description: Draw pixel art from a description, then render it to PNG or GIF
argument-hint: [what to draw, e.g. "a 16x16 wizard, gameboy palette"]
---

Draw pixel art for this request: **$ARGUMENTS**

Use the `pixel-art` skill. Follow its workflow rather than improvising:

1. Choose a canvas size and palette that fit the request. If the request does not
   specify, pick sensible defaults and say what you picked.
2. Write the `.pxa` source: silhouette first, then outline, then shading.
3. Run `check` to validate.
4. Render a PNG and **read the image file** to look at it. Compare it with what
   was asked for, fix what is wrong, and render again. Do at least one revision
   pass — the first attempt is rarely right.
5. If the request implies motion, add frames and produce a GIF.
6. Send the final image to the user with SendUserFile, and tell them where the
   `.pxa` source is so they can ask for changes.

Write files into the current working directory unless the user says otherwise.
