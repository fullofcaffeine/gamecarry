// Small helpers that write one looping SVG: motion, words, and hexagonal blocks.
// They know nothing about the story.

const EASE = 'cubic-bezier(.45,0,.2,1)';
const num = (value) => String(Math.round(value * 100) / 100);

/**
 * Collects the motion of one drawing. All motion uses one clock and repeats
 * after `length` seconds. With `stillAt`, the drawing has no motion: each part
 * has its value of that second, and invisible parts are left out.
 */
export function createClock(length, stillAt = null) {
  const names = new Map();

  const animate = (rules) => {
    let name = names.get(rules);
    if (name === undefined) names.set(rules, (name = `k${names.size}`));
    return name;
  };
  const complete = (keys) => {
    const all = [...keys];
    if (all[0][0] > 0) all.unshift([0, all[0][1]]);
    if (all.at(-1)[0] < length) all.push([length, all.at(-1)[1]]);
    return all;
  };
  /** The value at one second. A still is taken while nothing moves. */
  const valueAt = (keys, second) =>
    complete(keys).findLast(([time]) => time <= second)[1];

  const track = (keys, css, ease, content) => {
    const rules = complete(keys)
      .map(([time, value, own], index, all) => {
        const next = all[index + 1];
        const moves = next && String(next[1]) !== String(value);
        const timing = moves ? `;animation-timing-function:${own ?? ease}` : '';
        return `${num((time * 100) / length)}%{${css(value)}${timing}}`;
      })
      .join('');
    return `<g class="m" style="animation-name:${animate(rules)}">${content}</g>`;
  };

  const transform = ([x, y, scale = 1, turn = 0], unit) =>
    `translate(${num(x)}${unit},${num(y)}${unit})` +
    (turn === 0 && unit === '' ? '' : ` rotate(${num(turn)}${unit && 'deg'})`) +
    ` scale(${Math.round(scale * 1e4) / 1e4})`;

  return {
    /** Opacity. Keys are `[second, opacity]`. */
    fade(keys, content) {
      if (stillAt === null)
        return track(keys, (value) => `opacity:${value}`, 'linear', content);
      const value = valueAt(keys, stillAt);
      return value === 0 ? '' : `<g opacity="${value}">${content}</g>`;
    },
    /** Place, size and turn. Keys are `[second, [x, y, scale, turn], ease]`. */
    move(keys, content) {
      if (stillAt === null)
        return track(
          keys,
          (value) => `transform:${transform(value, 'px')}`,
          EASE,
          content,
        );
      return `<g transform="${transform(valueAt(keys, stillAt), '')}">${content}</g>`;
    },
    css() {
      if (stillAt !== null) return '';
      const rules = [...names].map(
        ([body, name]) => `@keyframes ${name}{${body}}`,
      );
      return `.m{animation:${length}s infinite}${rules.join('')}`;
    },
  };
}

/** Visible from `from` to `to`, with a short fade at each end. */
export const during = (from, to, soft = 0.2) => [
  [from, 0],
  [from + soft, 1],
  [to - soft, 1],
  [to, 0],
];

/** Changes at once. Two parts that change together never overlap. */
export const AT_ONCE = 'step-end';

/** Visible from `from` to `to`, without a fade. */
export const between = (from, to) => [
  ...(from > 0 ? [[0, 0, AT_ONCE]] : []),
  [from, 1, AT_ONCE],
  [to, 0],
];

/**
 * Words as outlines, so that they look the same on each computer. `find` gives
 * the outline of a text at a size of 100 units. `outlines(drawing)` gives
 * each outline that the drawing uses once, for its `<defs>`.
 */
export function createWords(find) {
  const used = new Map();
  const words = (
    text,
    { x, y, size, fill, weight = 800, anchor = 'start', opacity = 1 },
  ) => {
    const { path, left, right } = find(text, weight);
    if (!used.has(path)) used.set(path, `w${used.size}`);
    const scale = size / 100;
    const shift = { start: left, middle: (left + right) / 2, end: right };
    const faint = opacity === 1 ? '' : ` opacity="${opacity}"`;
    return `<use href="#${used.get(path)}" fill="${fill}"${faint} transform="translate(${num(x - shift[anchor] * scale)},${num(y)}) scale(${scale})"/>`;
  };
  words.outlines = (drawing) =>
    [...used]
      .filter(([, id]) => drawing.includes(`"#${id}"`))
      .map(([path, id]) => `<path id="${id}" d="${path}"/>`)
      .join('');
  return words;
}

/** Makes a `#rrggbb` colour darker (below 1) or lighter (above 1). */
export function shade(colour, factor) {
  const parts = [1, 3, 5].map((at) => parseInt(colour.slice(at, at + 2), 16));
  const changed = parts.map((part) =>
    Math.round(
      factor <= 1 ? part * factor : part + (255 - part) * (factor - 1),
    ),
  );
  return `#${changed.map((part) => part.toString(16).padStart(2, '0')).join('')}`;
}

const FLAT = 0.5;
const corners = (x, y, radius) =>
  [0, 60, 120, 180, 240, 300].map((angle) => {
    const turn = (angle * Math.PI) / 180;
    return [x + Math.cos(turn) * radius, y + Math.sin(turn) * radius * FLAT];
  });
const shape = (points, fill) =>
  `<path fill="${fill}" stroke="${fill}" stroke-width=".4" d="M${points.map(([x, y]) => `${num(x)} ${num(y)}`).join('L')}z"/>`;

/** A six-sided block. `y` is the middle of its floor, and it is `high` tall. */
export function hexBlock(x, y, radius, high, colour, topRadius = radius) {
  const low = corners(x, y, radius);
  const top = corners(x, y - high, topRadius);
  const side = (a, b, light) =>
    shape([top[a], top[b], low[b], low[a]], shade(colour, light));
  return (
    side(2, 3, 0.94) +
    side(1, 2, 0.84) +
    side(0, 1, 0.7) +
    (topRadius > 0 ? shape(top, shade(colour, 1.18)) : '')
  );
}
