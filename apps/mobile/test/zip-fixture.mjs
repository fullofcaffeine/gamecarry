import { crc32, deflateRawSync } from 'node:zlib';

/** One extra field of a ZIP entry. */
export function extraField(id, content) {
  const head = Buffer.alloc(4);
  head.writeUInt16LE(id, 0);
  head.writeUInt16LE(content.length, 2);
  return Buffer.concat([head, content]);
}

function commonFields(facts, name, extra) {
  const bytes = Buffer.alloc(26);
  bytes.writeUInt16LE(20, 0);
  bytes.writeUInt16LE(facts.flags, 2);
  bytes.writeUInt16LE(facts.method, 4);
  bytes.writeUInt32LE(facts.crc, 10);
  bytes.writeUInt32LE(facts.packedSize, 14);
  bytes.writeUInt32LE(facts.size, 18);
  bytes.writeUInt16LE(name.length, 22);
  bytes.writeUInt16LE(extra.length, 24);
  return bytes;
}

/** The bytes in front of a content. */
export function localHeader(facts, name, extra = Buffer.alloc(0)) {
  const mark = Buffer.from('PK\x03\x04', 'latin1');
  return Buffer.concat([mark, commonFields(facts, name, extra), name, extra]);
}

/**
 * Makes a ZIP file from a list, also a wrong one. Each entry has a name and a
 * content, and it can replace each fact in the list. `local` replaces facts in
 * its local header only. An entry with an `offset` is only in the list.
 *
 * `order` has the places of the entries in the file, when they are not in the
 * order of the list. `gap` is between the list and the end record.
 */
export function makeZip(
  entries,
  { prefix = Buffer.alloc(0), gap = Buffer.alloc(0), order } = {},
) {
  const parts = [prefix];
  let at = prefix.length;
  const all = entries.map((entry) => {
    const content = Buffer.from(entry.content ?? '');
    const method = entry.method ?? (content.length > 0 ? 8 : 0);
    const packed =
      entry.packed ?? (method === 8 ? deflateRawSync(content) : content);
    return {
      flags: 0x800 | (entry.descriptor ? 8 : 0),
      crc: crc32(content),
      size: content.length,
      packedSize: packed.length,
      attributes: 0,
      system: 0,
      extra: Buffer.alloc(0),
      ...entry,
      method,
      packed,
      name: Buffer.from(entry.name),
    };
  });
  for (const place of order ?? all.keys()) {
    const facts = all[place];
    if (facts.offset !== undefined) continue;
    facts.offset = at;
    const unknown = facts.descriptor ? { crc: 0, packedSize: 0, size: 0 } : {};
    const written = [
      localHeader(
        { ...facts, ...unknown, ...facts.local },
        Buffer.from(facts.localName ?? facts.name),
        facts.localExtra,
      ),
      facts.packed,
    ];
    if (facts.descriptor) {
      const values = Buffer.alloc(12);
      values.writeUInt32LE(facts.crc, 0);
      values.writeUInt32LE(facts.packedSize, 4);
      values.writeUInt32LE(facts.size, 8);
      if (facts.descriptor !== 'without a mark')
        written.push(Buffer.from('PK\x07\x08', 'latin1'));
      written.push(values);
    }
    for (const part of written) at += part.length;
    parts.push(...written);
  }
  const list = all.map((facts) => {
    const line = Buffer.alloc(46);
    line.writeUInt32LE(0x02014b50, 0);
    line.writeUInt16LE((facts.system << 8) | 20, 4);
    commonFields(facts, facts.name, facts.extra).copy(line, 6);
    line.writeUInt32LE((facts.attributes * 65536 + (facts.dos ?? 0)) >>> 0, 38);
    line.writeUInt32LE(facts.offset, 42);
    return Buffer.concat([line, facts.name, facts.extra]);
  });
  const bytes = Buffer.concat(list);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(entries.length, 8);
  end.writeUInt16LE(entries.length, 10);
  end.writeUInt32LE(bytes.length, 12);
  end.writeUInt32LE(at, 16);
  return Buffer.concat([...parts, bytes, gap, end]);
}
