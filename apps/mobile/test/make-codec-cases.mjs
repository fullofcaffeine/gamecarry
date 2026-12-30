// Writes `codec-cases.txt`. The Haxe codec and the Kotlin codec read this file,
// so both must give the same facts for the same bytes. Run it only to add a case.
//
// One line is: name | method | limit | compressed bytes | expected facts
import { createHash } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import { constants, crc32, deflateRawSync, inflateRawSync } from 'node:zlib';

const facts = (content) =>
  `${content.length} sha256:${createHash('sha256').update(content).digest('hex')} ${crc32(content) | 0}`;
const lines = [];
const add = (name, method, limit, packed, expected) =>
  lines.push([name, method, limit, packed.toString('hex'), expected].join('|'));
const good = (name, content, options, limit = content.length) =>
  add(name, 8, limit, deflateRawSync(content, options), facts(content));
const refused = (name, packed, limit = 1000, method = 8) =>
  add(name, method, limit, packed, 'refused');

const text = Buffer.from(
  'GameCarry keeps the world of Größe 世界. '.repeat(40),
);
const noise = Buffer.alloc(20_000);
for (let index = 0, seed = 1; index < noise.length; index++) {
  seed = (seed * 48271) % 2147483647;
  noise[index] = seed >> 8;
}
const zeros = Buffer.alloc(3 * 1024 * 1024);

add('stored, empty', 0, 0, Buffer.alloc(0), facts(Buffer.alloc(0)));
add('stored', 0, text.length, text, facts(text));
add('stored, shorter than stated', 0, 5000, text, facts(text));
refused('stored, longer than stated', text, text.length - 1, 0);
good('empty', Buffer.alloc(0));
good('dynamic codes', text);
good('fixed codes', text, { strategy: constants.Z_FIXED });
good('no compression', noise, { level: 0 });
good('noise', noise);
good('shorter than stated', text, {}, 5000);
good('a very large content', zeros);

const packed = deflateRawSync(text);
refused('longer than stated', packed, text.length - 1);
refused('a bomb', deflateRawSync(zeros), 100);
refused('no bytes', Buffer.alloc(0));
refused('no end', packed.subarray(0, -1), text.length);
refused('half', packed.subarray(0, packed.length >> 1), text.length);
refused('hidden bytes', Buffer.concat([packed, text]), text.length);
refused(
  'one hidden zero',
  Buffer.concat([packed, Buffer.alloc(1)]),
  text.length,
);
refused('two streams', Buffer.concat([packed, packed]), 2 * text.length);
refused('unknown block type', Buffer.from('07', 'hex'));
refused('wrong length of a stored block', Buffer.from('0105000000', 'hex'));
refused('distance before the start', Buffer.from('030200', 'hex'));
refused('noise as DEFLATE', noise, 1_000_000);
refused(
  'a stream with the zlib header',
  Buffer.concat([Buffer.from('789c', 'hex'), packed]),
);

/** RFC 1951 permits one distance code. No usual program writes it. */
function oneDistanceCode() {
  const bits = [];
  const number = (value, count) => {
    for (let bit = 0; bit < count; bit++) bits.push((value >> bit) & 1);
  };
  const code = (value, count) => {
    for (let bit = count - 1; bit >= 0; bit--) bits.push((value >> bit) & 1);
  };
  number(1, 1); // the last block
  number(2, 2); // dynamic codes
  number(1, 5); // 258 codes for bytes and lengths
  number(0, 5); // 1 code for distances
  number(14, 4); // 18 code lengths follow
  // The lengths of the codes 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1.
  for (const length of [0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 2])
    number(length, 3);
  // The code 18 is `0`, the code 1 is `10`, and the code 2 is `11`.
  const zerosFor = (count) => (code(0, 1), number(count - 11, 7));
  zerosFor(97);
  code(2, 2); // the byte `a` has a code of 1 bit
  zerosFor(138);
  zerosFor(20);
  code(3, 2); // the end has a code of 2 bits
  code(3, 2); // the length 3 has a code of 2 bits
  code(2, 2); // the distance 1 has a code of 1 bit
  code(0, 1); // a
  code(3, 2); // three times
  code(0, 1); // from one byte before
  code(2, 2); // the end
  const bytes = Buffer.alloc(Math.ceil(bits.length / 8));
  bits.forEach((bit, index) => (bytes[index >> 3] |= bit << (index & 7)));
  return bytes;
}
const rare = oneDistanceCode();
add('one distance code', 8, 4, rare, facts(inflateRawSync(rare)));

writeFileSync(
  new URL('./codec-cases.txt', import.meta.url),
  `${lines.join('\n')}\n`,
);
