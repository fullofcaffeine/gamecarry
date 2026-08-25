import { lstat, readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const ignoredDirectories = new Set([
  '.git',
  '.beads',
  '.genes',
  'node_modules',
  'dist',
  'src-gen',
  'coverage',
]);
const rules = [
  ['private-key', /-----BEGIN (?:[A-Z ]+ )?PRIVATE KEY-----/],
  [
    'github-token',
    /\b(?:github_pat_[A-Za-z0-9_]{40,}|gh[pousr]_[A-Za-z0-9]{36,})\b/,
  ],
  ['aws-access-key', /\bAKIA[0-9A-Z]{16}\b/],
  ['slack-token', /\bxox[baprs]-[A-Za-z0-9-]{20,}\b/],
  ['openai-key', /\bsk-[A-Za-z0-9_-]{40,}\b/],
];

async function visit(directory) {
  const findings = [];
  for (const entry of await readdir(directory, { withFileTypes: true })) {
    if (entry.isDirectory() && ignoredDirectories.has(entry.name)) continue;

    const absolute = path.join(directory, entry.name);
    const relative = path.relative(root, absolute).replaceAll(path.sep, '/');
    if (entry.isDirectory()) {
      findings.push(...(await visit(absolute)));
      continue;
    }
    if (!entry.isFile()) continue;
    if (
      entry.name === '.env' ||
      (entry.name.startsWith('.env.') && entry.name !== '.env.example')
    ) {
      findings.push({ path: relative, rule: 'environment-file' });
      continue;
    }

    const metadata = await lstat(absolute);
    if (metadata.size > 1024 * 1024) continue;
    const contents = await readFile(absolute);
    if (contents.includes(0)) continue;
    const text = contents.toString('utf8');
    for (const [rule, pattern] of rules) {
      if (pattern.test(text)) findings.push({ path: relative, rule });
    }
  }
  return findings;
}

const findings = await visit(root);
if (findings.length > 0) {
  for (const finding of findings) {
    process.stderr.write(
      `Potential secret (${finding.rule}) in ${finding.path}\n`,
    );
  }
  process.exit(1);
}

process.stdout.write('Verified no high-confidence secrets in the workspace.\n');
