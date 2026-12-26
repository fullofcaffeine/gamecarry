// Draws the journey of one world as an SVG picture, with GameCarry's look.
//
// The data (`run.json`) says which devices and steps there are, what each step
// answered, and if it ran or is planned. This file owns everything that a
// person sees: the pretend game, the devices, the captions, and the timing.
import {
  AT_ONCE,
  between,
  createClock,
  createWords,
  during,
  hexBlock,
} from './motion.mjs';

export const WIDTH = 800;
export const HEIGHT = 450;
/** The loop in seconds, and a second at which the summary does not move. */
export const LENGTH = 31;
export const SUMMARY_AT = 29.5;

/** The caption of each step and its first second. The order is the story. */
const STORY = {
  build: [0, 'Build a world on the tablet.'],
  export: [3.4, 'Export it, and share it with GameCarry.'],
  cut: [6, 'The transfer stops too early.'],
  refuse: [8.5, 'GameCarry refuses the incomplete file.'],
  resend: [11, 'Send it again. All of it arrives.'],
  check: [12.6, 'GameCarry checks every byte.'],
  import: [14.8, 'Import the world, and start the game.'],
  continue: [17.5, 'The same world. Keep building.'],
  'back-up': [20.7, 'Close the game. Back it up. Check it.'],
  carry: [24, 'Carry the file to the Mac.'],
  keep: [25.5, 'The Mac keeps a checked backup.'],
};
const SUMMARY = 27.7;
const RETURN = 30.1;
const start = (id) => STORY[id][0];

/** The colours of the Shelf design (`ShelfTheme`), and the case of the brand. */
const THEMES = {
  light: {
    background: '#e9ecf8',
    surface: '#ffffff',
    raised: '#f3f5fc',
    border: '#cfd5ea',
    line: '#6f79a5',
    text: '#141936',
    muted: '#4a5278',
    accent: '#3a44c0',
    onAccent: '#ffffff',
    good: ['#136845', '#dcf3e7'],
    planned: ['#7d4a00', '#fbeacd'],
    bad: ['#ad2218', '#fde3df'],
    device: '#2a3052',
    deviceEdge: '#141936',
    box: '#1f3a4d',
    onBox: '#f4f1e8',
  },
  dark: {
    background: '#10142b',
    surface: '#191f3d',
    raised: '#232a4f',
    border: '#353e6b',
    line: '#6c77ae',
    text: '#f1f3ff',
    muted: '#b1b8dc',
    accent: '#a9b4ff',
    onAccent: '#10142b',
    good: ['#6fdaa5', '#153a33'],
    planned: ['#f5bd6b', '#40301a'],
    bad: ['#ff9a8f', '#4a1f24'],
    device: '#465089',
    deviceEdge: '#6c77ae',
    box: '#f4f1e8',
    onBox: '#1f3a4d',
  },
};

// The pretend game. All drawings use a screen of 400 x 250 around (0, 0).
const SCREEN = { width: 400, height: 250 };
const CORAL = '#e4573f';
const CREAM = '#fbf1dc';
const INDIGO = '#3d3f8f';
const GOLD = '#f6bd3c';
const GRASS = '#5fb98c';
const SAND = '#ecd29b';
const LIGHTHOUSE = [-45, -23];
const MILL = [45, 3];

const rect = (x, y, width, height, radius, fill, more = '') =>
  `<rect x="${x}" y="${y}" width="${width}" height="${height}" rx="${radius}" fill="${fill}" ${more}/>`;
const circle = (x, y, radius, fill, more = '') =>
  `<circle cx="${x}" cy="${y}" r="${radius}" fill="${fill}" ${more}/>`;
const line = (path, colour, width, more = '') =>
  `<path d="${path}" fill="none" stroke="${colour}" stroke-width="${width}" stroke-linecap="round" stroke-linejoin="round" ${more}/>`;
const at = (x, y, content, scale = 1) =>
  `<g transform="translate(${x},${y}) scale(${scale})">${content}</g>`;
const use = (id) => `<use href="#${id}"/>`;

function island() {
  const tiles = [];
  for (let q = -2; q <= 2; q += 1)
    for (let r = -2; r <= 2; r += 1)
      if (Math.abs(q + r) <= 2)
        tiles.push({ q, r, x: q * 45, y: 36 + 26 * (r + q / 2) });
  tiles.sort((a, b) => a.y - b.y);
  const path = ['-1,1', '0,1', '0,2', '1,0'];
  const foam = tiles
    .map(({ x, y }) => hexBlock(x, y + 17, 37, 0, '#7cc6d6'))
    .join('');
  const land = tiles
    .map(({ q, r, x, y }) => {
      const hill = q === -1 && r === 0;
      const colour = path.includes(`${q},${r}`) ? SAND : GRASS;
      return hexBlock(x, y + 14, 30, hill ? 24 : 14, colour);
    })
    .join('');
  const tree = (x, y, size) =>
    hexBlock(x, y, 4 * size, 7 * size, '#8a5a44') +
    hexBlock(x, y - 6 * size, 14 * size, 20 * size, '#2f8f76', 0) +
    hexBlock(x, y - 17 * size, 11 * size, 18 * size, '#38a184', 0);
  return (
    foam +
    land +
    tree(0, -16, 1) +
    tree(90, 10, 1.15) +
    tree(-90, 36, 1.15) +
    tree(-82, 62, 0.8) +
    tree(56, 82, 0.9)
  );
}

/** The lighthouse in six pieces, from the ground up. */
function lighthousePieces() {
  const [x, y] = LIGHTHOUSE;
  const ring = (index, colour) =>
    hexBlock(x, y + 36 - index * 19, 20 - index, 19, colour, 19 - index);
  const top = y + 36 - 4 * 19;
  return [
    ring(0, CORAL),
    ring(1, CREAM),
    ring(2, CORAL),
    ring(3, CREAM),
    hexBlock(x, top, 20, 4, INDIGO) + hexBlock(x, top - 4, 11, 15, GOLD),
    hexBlock(x, top - 19, 16, 15, CORAL, 0),
  ];
}
const LAMP = [LIGHTHOUSE[0], LIGHTHOUSE[1] + 36 - 4 * 19 - 11];

/** The windmill in four pieces. The sails turn around `SAILS`. */
const SAILS = [MILL[0], MILL[1] - 20];
function millPieces() {
  const [x, y] = MILL;
  const arm = `<path d="M-2.5 0L-2 -36H2L2.5 0z" fill="#8a5a44"/><path d="M2 -36H13V-10H2z" fill="${GOLD}"/>`;
  const sails = [0, 90, 180, 270]
    .map((turn) => `<g transform="rotate(${turn + 20})">${arm}</g>`)
    .join('');
  return [
    hexBlock(x, y + 36, 20, 24, CREAM, 18),
    hexBlock(x, y + 12, 18, 24, CREAM, 15),
    hexBlock(x, y - 12, 19, 20, INDIGO, 0),
    sails + circle(0, 0, 4, INDIGO),
  ];
}

const sentence = (words) => {
  const text = words === words.toUpperCase() ? words.toLowerCase() : words;
  return text[0].toUpperCase() + text.slice(1);
};
/** `verify: one. Two.` becomes `['One.', 'Two.']`. */
const sentences = (words) =>
  words
    .replace(/^\w+: /u, '')
    .match(/[^.]+\./gu)
    .map((part) => sentence(part.trim()));
/** Splits a text into lines of similar length, with at most `limit` letters. */
const wrap = (text, limit) => {
  const split = (width) => {
    const lines = [''];
    for (const word of text.split(' ')) {
      const longer = `${lines.at(-1)} ${word}`.trim();
      if (longer.length <= width || lines.at(-1) === '')
        lines[lines.length - 1] = longer;
      else lines.push(word);
    }
    return lines;
  };
  const count = split(limit).length;
  let width = limit;
  while (width > 1 && split(width - 1).length === count) width -= 1;
  return split(width);
};

/**
 * Draws the picture.
 *
 * @param run The data of `run.json`.
 * @param find Gives the outline of a text, see `createWords`.
 * @param options `theme` is `light` or `dark`. `still` draws only the summary.
 */
export function draw(run, find, { theme, still = false }) {
  const ids = run.steps.map((step) => step.id);
  if (String(ids) !== String(Object.keys(STORY)))
    throw new Error(`The drawing does not know these steps: ${ids}`);
  const step = Object.fromEntries(run.steps.map((each) => [each.id, each]));
  const colour = THEMES[theme];
  const clock = createClock(LENGTH, still ? SUMMARY_AT : null);
  const { fade, move } = clock;
  const words = createWords(find);
  const widthOf = (text, size, weight = 800) => {
    const { left, right } = find(text, weight);
    return ((right - left) * size) / 100;
  };
  const end = (id) => {
    const index = ids.indexOf(id) + 1;
    return index < ids.length ? start(ids[index]) : SUMMARY;
  };

  // ---- Status labels: they come from the data, never from the drawing.
  const statusOf = ({ backing, actor }) => {
    if (backing === 'planned') return 'planned';
    return { game: 'game', person: 'person', app: 'works' }[actor];
  };
  const label = (kind, x, y, size = 14) => {
    const [text, ink, paper] = {
      planned: ['PLANNED, NOT BUILT YET', ...colour.planned],
      works: ['WORKS TODAY, FROM SOURCE', ...colour.good],
      game: ['PRETEND GAME', colour.muted, colour.raised],
      person: ['YOU MOVE THE FILE', colour.muted, colour.raised],
    }[kind];
    const width = widthOf(text, size) + size * 1.7;
    const height = size * 1.7;
    const dash = kind === 'planned' ? 'stroke-dasharray="5 4"' : '';
    const edge = kind === 'planned' || kind === 'works' ? ink : colour.line;
    return (
      rect(
        x - width / 2,
        y - height / 2,
        width,
        height,
        height / 2,
        paper,
        `stroke="${edge}" stroke-width="1.5" ${dash}`,
      ) +
      words(text, { x, y: y + size * 0.36, size, fill: ink, anchor: 'middle' })
    );
  };

  // ---- The world in the pretend game.
  const lighthouse = lighthousePieces();
  const mill = millPieces();
  const spin = move(
    [
      [0, [0, 0, 1, 0], 'linear'],
      [LENGTH, [0, 0, 1, 360 * 6], 'linear'],
    ],
    mill[3],
  );
  const beam =
    `<path d="M${LAMP}L-200 ${LAMP[1] - 34}V${LAMP[1] + 22}z" fill="#fff3b8" opacity=".5"/>` +
    circle(...LAMP, 21, '#fff3b8', 'opacity=".45"');
  const symbols =
    `<g id="sky">${rect(-200, -125, 400, 250, 0, '#a9dcee')}` +
    circle(118, -80, 19, GOLD) +
    `<path fill="#e6f5f8" d="M14 -76a13 13 0 0 1 15-13a18 18 0 0 1 34-1a12 12 0 0 1 14 14zM-176 -106a9 9 0 0 1 11-9a13 13 0 0 1 24 0a9 9 0 0 1 10 9z"/>` +
    `${rect(-200, -34, 400, 159, 0, '#4aa9c6')}` +
    line(
      'M-178 0h26M150 -14h30M-150 96h22M146 84h34M-190 58h16',
      '#7cc6d6',
      4,
    ) +
    `</g><g id="isle">${island()}</g>` +
    `<g id="tower">${lighthouse.join('')}</g>` +
    `<g id="mill">${mill.slice(0, 3).join('')}${at(...SAILS, mill[3])}</g>` +
    `<clipPath id="screen">${rect(-200, -125, 400, 250, 6, '#000')}</clipPath>`;
  const onScreen = (content) => `<g clip-path="url(#screen)">${content}</g>`;
  const landscape = use('sky') + use('isle');

  // ---- The case: a backup file that carries a small picture of the world.
  const PICTURE = 0.295;
  const caseBody =
    line(
      'M-22 -48v-11a11 11 0 0 1 11-11h22a11 11 0 0 1 11 11v11',
      colour.box,
      9,
    ) +
    `<path fill="${colour.box}" fill-rule="evenodd" d="M-58 -51H58a14 14 0 0 1 14 14V49a14 14 0 0 1-14 14H-58a14 14 0 0 1-14-14V-37a14 14 0 0 1 14-14zM-53 -37a6 6 0 0 0-6 6V31a6 6 0 0 0 6 6H53a6 6 0 0 0 6-6V-31a6 6 0 0 0-6-6z"/>` +
    words(run.subject, {
      x: 0,
      y: 55,
      size: 14.5,
      fill: colour.onBox,
      anchor: 'middle',
    });
  const caseOutline = line(
    'M-22 -51v-8a11 11 0 0 1 11-11h22a11 11 0 0 1 11 11v8M-58 -51H58a14 14 0 0 1 14 14V49a14 14 0 0 1-14 14H-58a14 14 0 0 1-14-14V-37a14 14 0 0 1 14-14z',
    colour.bad[0],
    2.5,
    'stroke-dasharray="6 6"',
  );

  // ---- The GameCarry window. The case stands in the left part.
  const SLOT = [-112, 13];
  const mark = at(
    -183,
    -110,
    `<circle cx="3.5" cy="3.5" r="3" fill="${GOLD}"/><path fill="${colour.box}" fill-rule="evenodd" d="M-10 -6h20a4 4 0 0 1 4 4v12a4 4 0 0 1-4 4h-20a4 4 0 0 1-4-4v-12a4 4 0 0 1 4-4zM-9 8v-7.5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2V7Q-1 1.5-9 8z"/>${line('M-4.500 -6v-3a2.500 2.500 0 0 1 2.500-2.500h4a2.500 2.500 0 0 1 2.500 2.500v3', colour.box, 3)}`,
    0.72,
  );
  const appBar =
    rect(-200, -125, 400, 250, 0, colour.surface) +
    rect(-200, -125, 400, 31, 0, colour.raised) +
    line('M-200 -94H200', colour.border, 1) +
    mark +
    words('GameCarry', { x: -166, y: -104, size: 15, fill: colour.text });
  const appWindow =
    appBar +
    rect(
      -192,
      -76,
      160,
      190,
      14,
      colour.raised,
      `stroke="${colour.border}" stroke-width="1.5"`,
    );
  const verdict = (kind, title, notes) => {
    const [ink, paper] =
      kind === 'busy' ? [colour.text, colour.raised] : colour[kind];
    const icon = {
      good: line('M-8 1l6 6L9 -7', colour.surface, 4.5),
      bad: line('M-6 -6L6 6M6 -6L-6 6', colour.surface, 4.5),
      busy: line('M-4 -7a8 8 0 1 0 10 1', colour.surface, 3.5),
    }[kind];
    const lines = wrap(title, 16);
    return (
      rect(-20, -76, 206, 190, 14, paper) +
      at(6, -46, circle(0, 0, 17, ink) + icon) +
      lines
        .map((text, index) =>
          words(text, { x: -6, y: -2 + index * 26, size: 23, fill: ink }),
        )
        .join('') +
      notes
        .flatMap((note) => wrap(note, 24))
        .map((text, index) =>
          words(text, {
            x: -6,
            y: 8 + lines.length * 26 + index * 20,
            size: 15.5,
            weight: 600,
            fill: colour.text,
          }),
        )
        .join('')
    );
  };
  const goodVerdict = (id) => {
    const [title, ...notes] = sentences(step[id].result.words);
    return verdict('good', title, notes);
  };
  /** The program reads the file, and then it shows its answer. */
  const checking = (id, from, until, seconds = 0.75) =>
    fade(
      between(from, from + seconds + 0.1),
      verdict('busy', 'Checking every byte', [
        `${step[id].result.files} files`,
      ]) +
        rect(-6, 82, 176, 10, 5, colour.border) +
        `<g transform="translate(-6,82)"><clipPath id="bar-${id}">${rect(0, 0, 176, 10, 5, '#000')}</clipPath><g clip-path="url(#bar-${id})">${move(
          [
            [from, [-176, 0]],
            [from + seconds, [0, 0]],
          ],
          rect(0, 0, 176, 10, 5, colour.accent),
        )}</g></g>`,
    ) + fade(between(from + seconds + 0.1, until), goodVerdict(id));

  // ---- What each device shows.
  const [tablet, pc, mac] = run.devices;
  const DISTANCE = 660;
  const place = { [tablet.id]: 0, [pc.id]: DISTANCE, [mac.id]: 2 * DISTANCE };
  const pcSlot = [DISTANCE + SLOT[0], SLOT[1]];
  const macSlot = [2 * DISTANCE + SLOT[0], SLOT[1]];

  const drop = (pieces, from, pause) =>
    pieces
      .map((piece, index) => {
        const time = from + index * pause;
        return fade(
          [
            [time, 0],
            [time + 0.08, 1],
          ],
          move(
            [
              [time, [0, -46], 'cubic-bezier(.5,0,.9,.6)'],
              [time + 0.26, [0, 0], 'ease-out'],
              [time + 0.33, [0, -4], 'ease-in'],
              [time + 0.4, [0, 0]],
            ],
            piece,
          ),
        );
      })
      .join('');
  const share =
    rect(152, -115, 38, 38, 11, INDIGO) +
    line(
      'M171 -89v-15M165 -98.500l6-6l6 6M162 -92v5a3 3 0 0 0 3 3h12a3 3 0 0 0 3-3v-5',
      '#fff',
      3,
    );

  const built = 0.7;
  const builtPause = 2 / step.build.result.saves;
  const out = start('export') + 1;
  const tabletScreen =
    landscape +
    fade(
      [
        [built + 2.2, 0],
        [built + 2.5, 1],
        [RETURN, 1],
        [RETURN + 0.4, 0],
      ],
      beam,
    ) +
    fade(
      [
        [0, 1],
        [RETURN, 1],
        [RETURN + 0.6, 0],
      ],
      drop(lighthouse.slice(0, step.build.result.saves), built, builtPause),
    ) +
    share +
    fade(
      [
        [out, 0],
        [out + 0.15, 1],
        [start('refuse'), 1],
        [start('refuse') + 0.1, 0],
      ],
      appBar,
    );

  const gameStart = start('continue');
  const playAt = gameStart - 0.75;
  const closeAt = start('back-up') + 0.2;
  const more = step.continue.result.saves - step.build.result.saves;
  const millFrom = gameStart + 0.7;
  const percent = step.cut.result.percent;
  const [badTitle] = sentences(step.refuse.result.words);
  const pcScreen =
    appWindow +
    fade(
      between(start('refuse'), start('resend')),
      verdict('bad', badTitle, [`Only ${percent}% of the file arrived.`]),
    ) +
    checking('check', start('check'), start('import') + 0.2) +
    checking('back-up', closeAt + 0.8, start('carry') + 3) +
    fade(
      during(start('import') + 0.3, gameStart + 0.1),
      rect(-200, -125, 400, 250, 0, INDIGO) +
        words('PRETEND GAME', { x: -178, y: -89, size: 21, fill: '#fff' }) +
        rect(-184, -64, 368, 150, 14, '#54569f') +
        words(run.subject, { x: 14, y: -14, size: 21, fill: '#fff' }) +
        rect(14, 12, 120, 44, 22, GOLD) +
        `<path d="M42 24.500v19l15-9.500z" fill="#141936"/>` +
        words('Play', { x: 66, y: 41, size: 20, fill: '#141936' }),
    ) +
    fade(
      [
        [0, 1],
        [0.1, 0],
        [gameStart - 0.05, 0],
        [gameStart, 1],
        [closeAt, 1],
        [closeAt + 0.15, 0],
        [SUMMARY - 1.5, 0],
        [SUMMARY - 1.4, 1],
      ],
      landscape +
        beam +
        use('tower') +
        drop(
          [...mill.slice(0, 3), at(...SAILS, spin)].slice(0, more),
          millFrom,
          0.5,
        ),
    );
  const macScreen = appWindow + checking('keep', start('keep'), LENGTH);

  // ---- The devices: plain shapes without a brand.
  const edge = `stroke="${colour.deviceEdge}" stroke-width="2"`;
  const bodies = {
    [tablet.id]:
      rect(-222, -142, 444, 284, 24, colour.device, edge) +
      circle(-211, 0, 3, colour.deviceEdge),
    [pc.id]:
      `<path d="M-38 134H38L46 158H-46z" fill="${colour.deviceEdge}"/>` +
      rect(-86, 155, 172, 8, 4, colour.device, edge) +
      rect(-211, -136, 422, 272, 13, colour.device, edge),
    [mac.id]:
      rect(-212, -137, 424, 276, 16, colour.device, edge) +
      `<path d="M-250 136H250V141a10 10 0 0 1-10 10H-240a-10 10 0 0 1-10-10z" fill="${colour.device}" ${edge}/>` +
      rect(-36, 137, 72, 5, 2.5, colour.deviceEdge),
  };
  const screens = {
    [tablet.id]: tabletScreen,
    [pc.id]: pcScreen,
    [mac.id]: macScreen,
  };
  const devices = run.devices
    .map(({ id }) => at(place[id], 0, bodies[id] + onScreen(screens[id])))
    .join('');
  const roads = run.links
    .map(({ from, to }) =>
      line(
        `M${place[from] + 246} 0H${place[to] - 262}`,
        colour.line,
        5,
        'stroke-dasharray="1 14"',
      ),
    )
    .join('');

  // ---- The case travels. At `FULL`, its picture covers the whole screen.
  const FULL = 1 / PICTURE;
  const cutAt = start('cut') + 1;
  const importAt = start('import') + 0.3;
  const route = move(
    [
      [out, [0, 0, FULL]],
      [out + 0.8, [0, 22, 1.3]],
      [start('cut') - 0.1, [0, 22, 1.3]],
      [cutAt, [DISTANCE / 2, 4, 1.25]],
      [start('refuse') - 0.75, [DISTANCE / 2, 4, 1.25]],
      [start('refuse') - 0.05, [...pcSlot, 1]],
      [start('resend') + 0.1, [...pcSlot, 1], 'step-end'],
      [start('resend') + 0.2, [DISTANCE - 500, 4, 1.25]],
      [start('check') - 0.2, [...pcSlot, 1]],
      [importAt, [...pcSlot, 1]],
      [importAt + 0.7, [DISTANCE - 90, 11, 1.4]],
      [playAt + 0.1, [DISTANCE - 90, 11, 1.4]],
      [gameStart, [DISTANCE, 0, FULL]],
      [closeAt, [DISTANCE, 0, FULL]],
      [closeAt + 0.8, [...pcSlot, 1]],
      [start('carry'), [...pcSlot, 1]],
      [start('carry') + 0.75, [1.5 * DISTANCE, 4, 1.25], 'ease-out'],
      [start('keep') - 0.1, [...macSlot, 1]],
    ],
    fade(
      [
        [0, 0],
        [out - 0.02, 0],
        [out, 1],
        [start('resend') - 0.2, 1],
        [start('resend') + 0.05, 0],
        [start('resend') + 0.2, 0],
        [start('resend') + 0.25, 1],
        [gameStart, 1],
        [gameStart + 0.1, 0],
        [closeAt - 0.02, 0],
        [closeAt, 1],
      ],
      carriedCase(),
    ),
  );

  function carriedCase() {
    const world = landscape + beam + use('tower');
    const picture = (content) => at(0, 0, onScreen(content), PICTURE);
    const millAdded = [
      [closeAt - 0.1, 0],
      [closeAt - 0.05, 1],
    ];
    const frame = fade(
      [
        [out + 0.45, 0],
        [out + 0.75, 1],
        [importAt + 0.1, 1],
        [importAt + 0.4, 0],
        [closeAt + 0.45, 0],
        [closeAt + 0.75, 1],
      ],
      use('case'),
    );
    const whole = picture(world + fade(millAdded, use('mill'))) + frame;
    if (still) return whole;

    // The left part of the case arrives. The right part gets lost.
    const again = start('resend') + 0.1;
    const split = -72 + (144 * percent) / 100;
    const box = picture(world) + use('case');
    const note = `${percent}% arrived`;
    const noteWidth = widthOf(note, 17) + 24;
    const broken =
      `<clipPath id="kept"><path d="M-90 -90H${split}V90H-90z"/></clipPath>` +
      `<clipPath id="lost"><path d="M${split} -90H90V90H${split}z"/></clipPath>` +
      `<g clip-path="url(#kept)">${box}</g>` +
      fade(
        [
          [cutAt, 1],
          [cutAt + 0.25, 0],
        ],
        `<g clip-path="url(#lost)">${box}</g>`,
      ) +
      fade(
        [
          [cutAt, 0],
          [cutAt + 0.25, 1],
        ],
        `<g clip-path="url(#lost)">${caseOutline}</g>` +
          line(`M${split} -62V63`, colour.bad[0], 3) +
          at(
            0,
            82,
            rect(-noteWidth / 2, -13, noteWidth, 26, 13, colour.bad[0]) +
              words(note, {
                x: 0,
                y: 6,
                size: 17,
                fill: colour.surface,
                anchor: 'middle',
              }),
          ),
      );
    return (
      fade(
        [
          [cutAt - 0.01, 1],
          [cutAt, 0],
          [again, 0],
          [again + 0.01, 1],
        ],
        whole,
      ) +
      fade(
        [
          [cutAt - 0.01, 0],
          [cutAt, 1],
          [again, 1],
          [again + 0.01, 0],
        ],
        broken,
      )
    );
  }

  // ---- The person: a finger on the tablet, a pointer on the PC.
  const finger = circle(
    0,
    0,
    18,
    '#ffffff',
    'fill-opacity=".55" stroke="#141936" stroke-width="2.5"',
  );
  const tap = (time) =>
    move(
      [
        [time - 0.5, [171, -40]],
        [time, [171, -96]],
        [time + 0.12, [171, -96, 0.75]],
        [time + 0.3, [171, -96]],
      ],
      fade(during(time - 0.6, time + 0.5), finger),
    );
  const pointer = at(
    DISTANCE,
    0,
    move(
      [
        [importAt + 0.9, [150, 90]],
        [playAt - 0.15, [112, 46]],
        [playAt, [112, 46, 0.8]],
        [playAt + 0.15, [112, 46]],
        [gameStart + 0.1, [112, 46]],
        [millFrom - 0.05, [84, -36]],
        [millFrom + more * 0.5, [84, -36]],
        [closeAt - 0.4, [150, -60]],
      ],
      fade(
        during(importAt + 0.8, closeAt),
        `<path d="M0 0V27L7 21L12 32L17.500 29.500L12.500 19H21z" fill="#fff" stroke="#141936" stroke-width="2.500" stroke-linejoin="round"/>`,
      ),
    ),
  );

  const fingerBuilds = fade(
    during(0.35, built + 2.3),
    move(
      lighthouse.map((_, index) => [
        built - 0.1 + index * builtPause,
        [LIGHTHOUSE[0] + 42, 6 - index * 15],
      ]),
      finger,
    ),
  );
  /** A line that reads the case from left to right during a check. */
  const reading = (from, seconds, [x, y]) =>
    fade(
      during(from, from + seconds, 0.08),
      move(
        [
          [from, [x - 72, y], 'linear'],
          [from + seconds, [x + 72, y]],
        ],
        line('M0 -60V72', GOLD, 5),
      ),
    );
  const checks =
    reading(start('check'), 0.75, pcSlot) +
    reading(closeAt + 0.8, 0.75, pcSlot) +
    reading(start('keep'), 0.75, macSlot);

  // ---- The camera follows the case, and shows all devices at the end.
  const see = (x, scale = 1, middle = 197) => [
    WIDTH / 2 - x * scale,
    middle,
    scale,
  ];
  const ALL = 0.42;
  const camera = move(
    [
      [0, see(0)],
      [start('cut') - 0.1, see(0)],
      [cutAt, see(DISTANCE / 2)],
      [start('refuse') - 0.75, see(DISTANCE / 2)],
      [start('refuse') - 0.05, see(DISTANCE)],
      [start('carry'), see(DISTANCE)],
      [start('keep') - 0.1, see(2 * DISTANCE)],
      [SUMMARY - 0.1, see(2 * DISTANCE)],
      [SUMMARY + 0.9, see(DISTANCE, ALL, 126)],
      [RETURN, see(DISTANCE, ALL, 126)],
      [LENGTH, see(0)],
    ],
    roads + devices + route + checks + fingerBuilds + tap(out) + pointer,
  );

  // ---- Fixed parts: the honest label, the route, and the captions.
  const HONEST = 'SIMULATION WITH A PRETEND GAME';
  const honestWidth = widthOf(HONEST, 14.5) + 26;
  const badge =
    rect(16, 12, honestWidth, 27, 13.5, colour.text) +
    words(HONEST, { x: 29, y: 30.8, size: 14.5, fill: colour.background });

  let cursor = WIDTH - 20;
  const stops = [];
  for (const device of [...run.devices].reverse()) {
    const width = widthOf(device.name, 15);
    stops.unshift({ ...device, x: cursor - width, width });
    cursor -= width + 44;
  }
  const arrive = [
    [0, start('refuse') - 0.3],
    [start('refuse') - 0.3, start('keep') - 0.3],
    [start('keep') - 0.3, SUMMARY],
  ];
  const guide = stops
    .map(({ name, x, width }, index) => {
      const place = { x, y: 31, size: 15 };
      const [from, to] = arrive[index];
      const next = stops[index + 1];
      const shown = [
        ...(from === 0
          ? [[0, 1]]
          : [
              [from, 0],
              [from + 0.2, 1],
            ]),
        [to, 1],
        [to + 0.2, index === 2 ? 1 : 0],
        ...(index === 0
          ? [
              [SUMMARY + 1, 0],
              [SUMMARY + 1.1, 1],
            ]
          : [
              [SUMMARY + 1, index === 2 ? 1 : 0],
              [SUMMARY + 1.1, 0],
            ]),
      ];
      return (
        words(name, { ...place, fill: colour.muted, opacity: 0.85 }) +
        fade(
          shown,
          words(name, { ...place, fill: colour.text }) +
            rect(x, 37, width, 3.5, 1.75, GOLD),
        ) +
        (next
          ? line(
              `M${x + width + 13} 26H${next.x - 14}m-5 -5l5 5l-5 5`,
              colour.line,
              2.5,
            )
          : '')
      );
    })
    .join('');

  // One caption replaces the other at once, so no frame is without a status.
  const summaryFrom = SUMMARY + 0.8;
  const summaryTo = RETURN + 0.1;
  const captionTimes = (id) => {
    if (start(id) === 0)
      return [
        [0, 1, AT_ONCE],
        [end(id), 0, AT_ONCE],
        [summaryTo, 1],
      ];
    return between(start(id), id === ids.at(-1) ? summaryFrom : end(id));
  };
  const captions = ids
    .map((id) =>
      fade(
        captionTimes(id),
        '<g class="caption">' +
          label(statusOf(step[id]), WIDTH / 2, 384) +
          words(STORY[id][1], {
            x: WIDTH / 2,
            y: 430,
            size: 28,
            fill: colour.text,
            anchor: 'middle',
          }) +
          '</g>',
      ),
    )
    .join('');

  const facts = {
    [tablet.id]: [['export', 'Export the world']],
    [pc.id]: [
      ['back-up', 'Check and back up'],
      ['import', 'Import the world'],
    ],
    [mac.id]: [['keep', 'Keep and check']],
  };
  const summary = fade(
    between(summaryFrom, summaryTo),
    '<g class="caption">' +
      run.devices
        .map(({ id, name }) => {
          const x = WIDTH / 2 + (place[id] - DISTANCE) * ALL;
          return (
            words(name, {
              x,
              y: 222,
              size: 20,
              fill: colour.text,
              anchor: 'middle',
            }) +
            facts[id]
              .map(
                ([fact, text], index) =>
                  label(statusOf(step[fact]), x, 249 + index * 62, 13) +
                  words(text, {
                    x,
                    y: 281 + index * 62,
                    size: 17,
                    weight: 600,
                    fill: colour.text,
                    anchor: 'middle',
                  }),
              )
              .join('')
          );
        })
        .join('') +
      words('Carry the world. Keep the proof.', {
        x: WIDTH / 2,
        y: 412,
        size: 30,
        fill: colour.text,
        anchor: 'middle',
      }) +
      '</g>',
  );

  const title = `The journey of one world: ${run.devices.map(({ name }) => name).join(', ')}`;
  const about =
    'A simulation with a pretend game. ' +
    run.steps
      .map(
        ({ id, backing }) =>
          `${STORY[id][1]}${backing === 'planned' ? ' (Planned.)' : ''}`,
      )
      .join(' ');
  const content =
    rect(0, 0, WIDTH, HEIGHT, 0, colour.background) +
    camera +
    rect(0, 0, WIDTH, 48, 0, colour.background) +
    badge +
    fade(
      [
        [SUMMARY, 1],
        [SUMMARY + 0.3, 0],
        [LENGTH - 0.4, 0],
        [LENGTH, 1],
      ],
      guide,
    ) +
    captions +
    summary;
  const parts =
    symbols +
    `<g id="case">${caseBody}</g>` +
    `<clipPath id="card">${rect(0, 0, WIDTH, HEIGHT, 18, '#000')}</clipPath>`;
  const body =
    `<defs>${parts}${words.outlines(parts + content)}</defs>` +
    `<g clip-path="url(#card)">${content}</g>`;
  const css = still
    ? ''
    : `<style>${clock.css()}@media (prefers-reduced-motion:reduce){.m{animation-play-state:paused;animation-delay:-${SUMMARY_AT}s}}</style>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${WIDTH} ${HEIGHT}" width="${WIDTH}" height="${HEIGHT}" role="img" aria-labelledby="t d"><title id="t">${title}</title><desc id="d">${about}</desc>${css}${body}</svg>\n`;
}
