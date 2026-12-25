// A small GIF89a writer for `capture.mjs`. It has no dependency, so the README
// pictures can be made again without an extra tool.
//
// It does three things: selects one 255-colour palette for all frames (median
// cut on the colour range), stores only the rectangle that changed between two frames, and
// compresses the pixels with LZW as the GIF format requires.

const colourKey = (r, g, b) => ((r >> 2) << 12) | ((g >> 2) << 6) | (b >> 2);

/** Selects up to `limit` colours from all frames. Frames hold BGRA bytes. */
function buildPalette(frames, limit) {
  const bins = new Map();
  for (const { bgra } of frames) {
    for (let i = 0; i < bgra.length; i += 4) {
      const key = colourKey(bgra[i + 2], bgra[i + 1], bgra[i]);
      let bin = bins.get(key);
      if (bin === undefined) bins.set(key, (bin = [0, 0, 0, 0]));
      bin[0] += 1;
      bin[1] += bgra[i + 2];
      bin[2] += bgra[i + 1];
      bin[3] += bgra[i];
    }
  }
  const colours = [...bins.values()].map(([n, r, g, b]) => ({
    n,
    c: [r / n, g / n, b / n],
  }));

  const boxes = [colours];
  while (boxes.length < limit) {
    let best = null;
    for (const box of boxes) {
      if (box.length < 2) continue;
      for (let channel = 0; channel < 3; channel += 1) {
        let low = 255;
        let high = 0;
        for (const colour of box) {
          low = Math.min(low, colour.c[channel]);
          high = Math.max(high, colour.c[channel]);
        }
        if (high > low && (best === null || high - low > best.range))
          best = { box, channel, range: high - low };
      }
    }
    if (best === null) break;
    // Cut in the middle of the colour range, not at the median pixel. A large
    // background then cannot take the palette from a small coloured panel.
    const { box, channel, range } = best;
    const middle =
      Math.min(...box.map((colour) => colour.c[channel])) + range / 2;
    boxes.splice(
      boxes.indexOf(box),
      1,
      box.filter((colour) => colour.c[channel] <= middle),
      box.filter((colour) => colour.c[channel] > middle),
    );
  }

  return boxes
    .filter((box) => box.length > 0)
    .map((box) => {
      const total = box.reduce((sum, colour) => sum + colour.n, 0);
      return [0, 1, 2].map((channel) =>
        Math.round(
          box.reduce((sum, colour) => sum + colour.c[channel] * colour.n, 0) /
            total,
        ),
      );
    });
}

/** Changes BGRA pixels into palette indexes. */
function indexFrame(bgra, palette, cache) {
  const indexes = new Uint8Array(bgra.length / 4);
  for (let i = 0, p = 0; i < bgra.length; i += 4, p += 1) {
    const r = bgra[i + 2];
    const g = bgra[i + 1];
    const b = bgra[i];
    const key = colourKey(r, g, b);
    let index = cache.get(key);
    if (index === undefined) {
      let nearest = Infinity;
      for (let candidate = 0; candidate < palette.length; candidate += 1) {
        const [pr, pg, pb] = palette[candidate];
        const distance = (pr - r) ** 2 + (pg - g) ** 2 + (pb - b) ** 2;
        if (distance < nearest) {
          nearest = distance;
          index = candidate;
        }
      }
      cache.set(key, index);
    }
    indexes[p] = index;
  }
  return indexes;
}

/** GIF LZW with 8-bit symbols, split into blocks of at most 255 bytes. */
function lzw(indexes) {
  const bytes = [];
  let bits = 0;
  let bitCount = 0;
  let codeSize = 9;
  let nextCode = 258;
  let table = new Map();
  const put = (code) => {
    bits |= code << bitCount;
    bitCount += codeSize;
    while (bitCount >= 8) {
      bytes.push(bits & 0xff);
      bits >>>= 8;
      bitCount -= 8;
    }
  };

  put(256);
  let prefix = indexes[0];
  for (let i = 1; i < indexes.length; i += 1) {
    const symbol = indexes[i];
    const key = (prefix << 8) | symbol;
    const known = table.get(key);
    if (known !== undefined) {
      prefix = known;
      continue;
    }
    put(prefix);
    if (nextCode === 4096) {
      put(256);
      table = new Map();
      codeSize = 9;
      nextCode = 258;
    } else {
      table.set(key, nextCode);
      if (nextCode === 1 << codeSize) codeSize += 1;
      nextCode += 1;
    }
    prefix = symbol;
  }
  put(prefix);
  put(257);
  if (bitCount > 0) bytes.push(bits & 0xff);

  const blocks = [];
  for (let start = 0; start < bytes.length; start += 255) {
    const block = bytes.slice(start, start + 255);
    blocks.push(Buffer.from([block.length, ...block]));
  }
  return Buffer.concat([Buffer.from([8]), ...blocks, Buffer.from([0])]);
}

const u16 = (value) => [value & 0xff, value >> 8];

/**
 * Makes one looping GIF.
 *
 * @param frames Frames of equal size: `{ width, height, bgra, delayMs }`.
 */
export function encodeGif(frames) {
  const { width, height } = frames[0];
  const palette = buildPalette(frames, 255);
  const cache = new Map();
  const table = Buffer.alloc(256 * 3);
  palette.forEach((colour, index) => table.set(colour, index * 3));

  const parts = [
    Buffer.from('GIF89a', 'latin1'),
    Buffer.from([...u16(width), ...u16(height), 0xf7, 0, 0]),
    table,
    Buffer.from([0x21, 0xff, 11]),
    Buffer.from('NETSCAPE2.0', 'latin1'),
    Buffer.from([3, 1, 0, 0, 0]),
  ];

  let previous = null;
  for (const frame of frames) {
    const indexes = indexFrame(frame.bgra, palette, cache);
    let top = 0;
    let bottom = height - 1;
    let left = 0;
    let right = width - 1;
    if (previous !== null) {
      top = height;
      bottom = -1;
      left = width;
      right = -1;
      for (let y = 0; y < height; y += 1) {
        for (let x = 0; x < width; x += 1) {
          if (indexes[y * width + x] === previous[y * width + x]) continue;
          top = Math.min(top, y);
          bottom = Math.max(bottom, y);
          left = Math.min(left, x);
          right = Math.max(right, x);
        }
      }
      if (bottom < 0) top = bottom = left = right = 0;
    }
    const w = right - left + 1;
    const h = bottom - top + 1;
    const region = new Uint8Array(w * h);
    for (let y = 0; y < h; y += 1)
      region.set(
        indexes.subarray(
          (top + y) * width + left,
          (top + y) * width + left + w,
        ),
        y * w,
      );
    const delay = Math.max(2, Math.round(frame.delayMs / 10));
    parts.push(
      Buffer.from([0x21, 0xf9, 4, 0x04, ...u16(delay), 0, 0]),
      Buffer.from([0x2c, ...u16(left), ...u16(top), ...u16(w), ...u16(h), 0]),
      lzw(region),
    );
    previous = indexes;
  }
  parts.push(Buffer.from([0x3b]));
  return Buffer.concat(parts);
}
