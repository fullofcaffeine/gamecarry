import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const checksumFile = path.join(root, 'CHECKSUMS.sha256');
const lines = (await readFile(checksumFile, 'utf8'))
  .split(/\r?\n/u)
  .filter(Boolean);

for (const line of lines) {
  const match = /^([0-9a-f]{64})  (.+)$/u.exec(line);
  if (!match) throw new Error(`Malformed checksum entry: ${line}`);

  const [, expected, relative] = match;
  const contents = await readFile(path.join(root, relative));
  const actual = createHash('sha256').update(contents).digest('hex');
  if (actual !== expected) {
    throw new Error(
      `${relative} checksum is stale: expected ${expected}, got ${actual}`,
    );
  }
}

process.stdout.write(`Verified ${lines.length} bootstrap checksums.\n`);
