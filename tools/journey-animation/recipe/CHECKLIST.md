# Checklist

There is no score for beauty. A check passes, or there is a frame that fails.

## A program checks

`node tools/journey-animation/build.mjs --check`:

- [ ] The pictures are exactly what the data and the drawing give.
- [ ] The drawing knows each step, and the order is the same.

`node tools/journey-animation/check.mjs`:

- [ ] Each step is `ran` with a result, or `planned` without a result.
- [ ] Each file is at most 1.5 MB.
- [ ] No script, no live text, no embedded image, and no link to another host.
- [ ] The description names each planned step as planned.
- [ ] The animations have the rule for reduced motion.
- [ ] In each frame (50 for each second), one caption is fully visible.

These checks do not know if a caption is true, or if something covers a word.

## A reviewer looks

Make frames with `frames.mjs`, light and dark. Write the second of each fault.
Look also at the moments just before and after a change of the caption.

- [ ] Without the page around it, you know what the product does.
- [ ] You know the object again at each stop.
- [ ] The moment with the main value is clear without the caption.
- [ ] Each label is true. Compare it with the status page of the product.
- [ ] No text covers other text, also in the middle of a movement.
- [ ] No badge, pointer, or line covers a word that you must read.
- [ ] Each result stays long enough to read it aloud once.
- [ ] No screen is empty for so long that you ask what happens.
- [ ] The end goes into the start without a jump.
- [ ] The text is clear at 800 pixels. Look also at 375 pixels, and report what
      is too small.
- [ ] Nothing looks like the art or the logo of another company.
- [ ] The still picture tells the story alone.
- [ ] It moves in the engines of Chrome, Firefox, and Safari. First find out if
      your system asks for reduced motion: then you see only the still picture.
