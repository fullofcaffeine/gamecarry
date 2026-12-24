# GameCarry brand files

The mark is a carry case with a window. The window shows two hills, a path, and
a sun. The idea is "your world, carried safely".

## Origin

The idea was generated on 2026-12-24 with the image generator of Antigravity.
The generated image is not in this repository. Each file here was redrawn by
hand as SVG with simple geometry. No file contains a raster image or a trace.

The mark contains no Minecraft or Mojang art, font, or texture.

## Files

| File                            | Use                                                               |
| ------------------------------- | ----------------------------------------------------------------- |
| `gamecarry-mark.svg`            | Full mark for a light background, 32 px and larger.               |
| `gamecarry-mark-dark.svg`       | Full mark for a dark background. The case is light.               |
| `gamecarry-mark-small.svg`      | Simple mark for 16 px to 31 px: case, handle, one hill, and sun.  |
| `gamecarry-mark-small-dark.svg` | Simple mark for a dark background.                                |
| `gamecarry-mark-mono.svg`       | One colour. It uses `currentColor`, which is black in an `<img>`. |
| `gamecarry-wordmark-light.svg`  | Mark and name for a light background.                             |
| `gamecarry-wordmark-dark.svg`   | Mark and name for a dark background.                              |
| `social-preview.svg`            | Source of the social preview.                                     |
| `social-preview.png`            | Social preview, 1280 x 640 pixels, rendered from the SVG source.  |

These files do not replace the application icons.

## Colors

| Name  | Value     | Use                               |
| ----- | --------- | --------------------------------- |
| Slate | `#1f3a4d` | Case and text on light.           |
| Chalk | `#f4f1e8` | Case and text on dark.            |
| Sun   | `#e3a23c` | Sun on light. On dark: `#f0b24a`. |

Chalk is the `--chalk` value in
[`packages/design-tokens/tokens.css`](../../packages/design-tokens/tokens.css).

## Font

The name "GameCarry" and the text in the social preview are outlines, not live
text. The outlines come from Nunito Sans version 2.001, copyright 2016 The
Nunito Project Authors. Nunito Sans has the SIL Open Font License, version 1.1
(<https://openfontlicense.org>). That license permits this use and does not
apply to artwork that is made with the font. The font files are not in this
repository.

The wordmark uses the ExtraBold weight at 34 units on a 64-unit height. The
kerning of the font is applied, and the tracking is -0.012 em.

## How to replace the mark

1. Replace the mark shapes in the five `gamecarry-mark*.svg` files.
2. Copy the same shapes into the two wordmark files and into
   `social-preview.svg`. In each file, the mark is the first circle and the
   first two paths.
3. Render the PNG again:
   `rsvg-convert -w 1280 -h 640 social-preview.svg -o social-preview.png`.
4. Look at the result at 16, 32, and 64 pixels on white and on `#0d1117`.

## License

These files are part of GameCarry and have the license of the project,
`GPL-3.0-only`. See [LICENSE](../../LICENSE). The
[trademark note](../../README.md#trademarks) in the project README applies.
