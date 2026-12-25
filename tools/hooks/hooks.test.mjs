// Tests for the Git hooks. Each test builds a temporary repository, copies the
// real hook files and scripts into it, installs them with the real installer,
// and then runs ordinary `git commit` and `git push` commands.
//
// Only Beads is replaced: a small stub records how it was called, so the
// tests can prove that the Beads part of each hook still runs.
//
// The fake secret and the fake home paths are built at run time. No such
// value is written in this file, so this file passes the scan itself.

import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import {
  chmodSync,
  cpSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  realpathSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, test } from 'node:test';
import { fileURLToPath } from 'node:url';

const source = fileURLToPath(new URL('../../', import.meta.url));
const scratch = realpathSync(mkdtempSync(path.join(tmpdir(), 'gc-hooks-')));
after(() => rmSync(scratch, { recursive: true, force: true }));

// 36 letters and digits derived from a hash: the shape of a GitHub token.
const tail = createHash('sha256')
  .update('gamecarry hooks test')
  .digest('base64')
  .replace(/[^A-Za-z0-9]/gu, '')
  .slice(0, 36);
const fakeToken = ['gh', 'p_', tail].join('');
const homePath = (...parts) => parts.join('');

// A clean environment: no variable of an outer Git command, no CI flag, and
// no global or system Git configuration of the machine that runs the tests.
const emptyConfig = path.join(scratch, 'empty.gitconfig');
writeFileSync(emptyConfig, '');
const baseEnv = Object.fromEntries(
  Object.entries(process.env).filter(
    ([name]) => !name.startsWith('GIT_') && name !== 'CI',
  ),
);
Object.assign(baseEnv, {
  GIT_CONFIG_GLOBAL: emptyConfig,
  GIT_CONFIG_NOSYSTEM: '1',
  GIT_AUTHOR_NAME: 'Test Author',
  GIT_AUTHOR_EMAIL: 'author@example.com',
  GIT_COMMITTER_NAME: 'Test Author',
  GIT_COMMITTER_EMAIL: 'author@example.com',
});

function run(cwd, command, args, env = {}) {
  const result = spawnSync(command, args, {
    cwd,
    encoding: 'utf8',
    env: { ...baseEnv, ...env },
  });
  return {
    status: result.status,
    output: `${result.stdout}${result.stderr}`,
  };
}

function ok(cwd, command, args, env) {
  const result = run(cwd, command, args, env);
  assert.equal(
    result.status,
    0,
    `${command} ${args.join(' ')}\n${result.output}`,
  );
  return result.output;
}

let counter = 0;
/** A new repository with the real hooks and scripts, and a stub for Beads. */
function newRepo({ install = true } = {}) {
  counter += 1;
  const repo = path.join(scratch, `repo-${counter}`);
  mkdirSync(repo);
  ok(repo, 'git', ['init', '--quiet', '--initial-branch=main']);
  for (const item of [
    '.beads/hooks',
    'tools/hooks',
    'config/hooks',
    '.gitleaks.toml',
  ]) {
    cpSync(path.join(source, item), path.join(repo, item), { recursive: true });
  }
  const stub = path.join(repo, 'scripts/beads/bd.sh');
  mkdirSync(path.dirname(stub), { recursive: true });
  writeFileSync(
    stub,
    '#!/bin/sh\n' +
      'printf "call: %s\\n" "$*" >> "$BD_STUB_LOG"\n' +
      'if [ "$3" = pre-push ]; then sed "s/^/stdin: /" >> "$BD_STUB_LOG"; fi\n',
  );
  chmodSync(stub, 0o755);
  const log = path.join(scratch, `beads-${counter}.log`);
  const env = { BD_STUB_LOG: log };
  if (install) {
    ok(repo, 'node', ['tools/hooks/install.mjs'], env);
    ok(repo, 'git', ['add', '-A'], env);
    ok(repo, 'git', ['commit', '--quiet', '-m', 'chore: start'], env);
  }
  return { repo, env, log };
}

function write(repo, relative, content) {
  const file = path.join(repo, relative);
  mkdirSync(path.dirname(file), { recursive: true });
  writeFileSync(file, content);
}

function commit(repo, env, message = 'test: change', extra = []) {
  return run(repo, 'git', ['commit', '--quiet', ...extra, '-m', message], env);
}

function stageAndCommit(repo, env, relative, content) {
  write(repo, relative, content);
  ok(repo, 'git', ['add', '--', relative], env);
  return commit(repo, env);
}

function unstage(repo, env) {
  ok(repo, 'git', ['reset', '--quiet', '--hard'], env);
  ok(repo, 'git', ['clean', '--quiet', '-fd'], env);
}

test('a staged secret stops the commit and its value is not shown', () => {
  const { repo, env } = newRepo();
  const result = stageAndCommit(repo, env, 'notes.txt', `token ${fakeToken}\n`);
  assert.notEqual(result.status, 0, result.output);
  assert.match(result.output, /github-pat/u);
  assert.match(result.output, /notes\.txt/u);
  assert.ok(!result.output.includes(fakeToken), 'the value was printed');
  assert.ok(
    !result.output.includes(tail.slice(0, 12)),
    'part of the value was printed',
  );
  assert.equal(
    ok(repo, 'git', ['rev-list', '--count', 'HEAD'], env).trim(),
    '1',
  );
});

test('only staged content counts, and it is read from the index', () => {
  const { repo, env } = newRepo();
  // Secret only in the working tree, not staged: the commit continues.
  write(repo, 'notes.txt', 'clean\n');
  ok(repo, 'git', ['add', 'notes.txt'], env);
  write(repo, 'notes.txt', `clean\n${fakeToken}\n`);
  assert.equal(commit(repo, env).status, 0);

  // Secret staged, then removed from the working tree: the commit stops.
  ok(repo, 'git', ['add', 'notes.txt'], env);
  write(repo, 'notes.txt', 'clean\n');
  const blocked = commit(repo, env);
  assert.notEqual(blocked.status, 0, blocked.output);
  assert.match(blocked.output, /github-pat/u);
});

test('a secret committed with --no-verify stops the push', () => {
  const { repo, env, log } = newRepo();
  const remote = path.join(scratch, `remote-${counter}.git`);
  ok(scratch, 'git', ['init', '--quiet', '--bare', remote]);
  ok(repo, 'git', ['remote', 'add', 'origin', remote], env);

  // A clean first push continues, and Beads receives the list of refs too.
  ok(repo, 'git', ['push', '--quiet', 'origin', 'main'], env);
  const beads = readFileSync(log, 'utf8');
  assert.match(beads, /call: hooks run pre-push origin /u);
  assert.match(
    beads,
    /stdin: refs\/heads\/main [0-9a-f]{40} refs\/heads\/main 0{40}/u,
  );

  // An existing branch: the range is <remote commit>..<local commit>.
  write(repo, 'notes.txt', `${fakeToken}\n`);
  ok(repo, 'git', ['add', 'notes.txt'], env);
  assert.equal(
    commit(repo, env, 'test: skip the hook', ['--no-verify']).status,
    0,
  );
  const pushed = run(repo, 'git', ['push', '--quiet', 'origin', 'main'], env);
  assert.notEqual(pushed.status, 0, pushed.output);
  assert.match(pushed.output, /github-pat/u);
  assert.ok(!pushed.output.includes(fakeToken), 'the value was printed');

  // A new branch: every commit that the remote does not have is checked,
  // also when a later commit removed the secret again.
  ok(repo, 'git', ['switch', '--quiet', '-c', 'feature'], env);
  ok(repo, 'git', ['rm', '--quiet', 'notes.txt'], env);
  assert.equal(commit(repo, env, 'test: remove it again').status, 0);
  const branch = run(
    repo,
    'git',
    ['push', '--quiet', 'origin', 'feature'],
    env,
  );
  assert.notEqual(branch.status, 0, branch.output);

  const remoteRefs = ok(remote, 'git', ['for-each-ref', '--format=%(refname)']);
  assert.equal(remoteRefs.trim(), 'refs/heads/main');
  assert.equal(
    ok(remote, 'git', ['rev-list', '--count', 'main']).trim(),
    '1',
    'the remote received the secret commit',
  );
});

test('a real home folder path is refused and a placeholder is accepted', () => {
  const { repo, env } = newRepo();
  const placeholders = [
    homePath('/Us', 'ers/', 'example', '/world'),
    homePath('/ho', 'me/', 'alice', '/world'),
    homePath('C:', '\\Us', 'ers\\', 'owner', '\\world'),
    // Machine names that are nobody's account.
    homePath('/ho', 'me/', 'runner', '/work'),
    homePath('/Us', 'ers/', 'Shared', '/games'),
    homePath('C:', '\\Us', 'ers\\', 'Public', '\\games'),
  ].join('\n');
  const accepted = stageAndCommit(repo, env, 'doc.md', `${placeholders}\n`);
  assert.equal(accepted.status, 0, accepted.output);

  const real = [
    homePath('/Us', 'ers/', 'jsmith', '/world'),
    homePath('/ho', 'me/', 'jsmith', '/world'),
    homePath('C:', '\\Us', 'ers\\', 'jsmith', '\\world'),
    homePath('C:', '\\\\Us', 'ers\\\\', 'jsmith', '\\\\world'),
  ];
  for (const [index, line] of real.entries()) {
    const refused = stageAndCommit(repo, env, `real-${index}.md`, `${line}\n`);
    assert.notEqual(refused.status, 0, `${line} was accepted`);
    assert.match(refused.output, /gamecarry-personal-path/u);
    assert.ok(!refused.output.includes('jsmith'), 'the name was printed');
    unstage(repo, env);
  }
});

test('the example UUID exception is limited to the cloud RPC tests', () => {
  const { repo, env } = newRepo();
  const line = `const idempotencyKey = '${['123e4567', 'e89b', '42d3', 'a456', '426614174000'].join('-')}';\n`;
  const inside = stageAndCommit(
    repo,
    env,
    'packages/cloud-rpc-hx/test/a.ts',
    line,
  );
  assert.equal(inside.status, 0, inside.output);
  const outside = stageAndCommit(repo, env, 'packages/other/a.ts', line);
  assert.notEqual(
    outside.status,
    0,
    'the exception applied outside its folder',
  );
});

test('game saves, key files, .env files and large files are refused', () => {
  const { repo, env } = newRepo();
  const refused = {
    'saves/level.dat': 'game-save',
    'saves/level.dat_old': 'game-save',
    'export/My World.mcworld': 'game-save',
    'export/pack.mcpack': 'game-save',
    'export/base.mctemplate': 'game-save',
    'export/backup.gpb': 'game-save',
    'world/db/000005.ldb': 'game-save',
    'world/db/CURRENT': 'game-save',
    'world/db/MANIFEST-000004': 'game-save',
    'world/db/000003.log': 'game-save',
    'apps/web/.env': 'environment-file',
    'apps/web/.env.production': 'environment-file',
    'deploy/server.pem': 'private-key-file',
    'deploy/id_ed25519': 'private-key-file',
  };
  for (const [relative, rule] of Object.entries(refused)) {
    write(repo, relative, 'synthetic\n');
    // -f: the real repository ignores some of these names; the hook must
    // refuse them also when somebody forces them in.
    ok(repo, 'git', ['add', '-f', '--', relative], env);
    // The working-tree file is removed: the check must read the staged blob.
    rmSync(path.join(repo, relative));
    const result = commit(repo, env);
    assert.notEqual(result.status, 0, `${relative} was accepted`);
    assert.ok(
      result.output.includes(`Refused file (${rule}): ${relative}`),
      result.output,
    );
    unstage(repo, env);
  }

  write(repo, 'big.bin', Buffer.alloc(3 * 1024 * 1024, 'a'));
  ok(repo, 'git', ['add', 'big.bin'], env);
  const big = commit(repo, env);
  assert.notEqual(big.status, 0);
  assert.match(big.output, /Refused file \(file-above-2-MiB\): big\.bin/u);
  unstage(repo, env);

  // Accepted: a synthetic fixture, ordinary files with similar names, and a
  // file just below the limit.
  const fixture = 'packages/minecraft-bedrock-hx/test/fixtures/world-a/';
  write(repo, `${fixture}level.dat`, 'synthetic\n');
  write(repo, `${fixture}db/CURRENT`, 'synthetic\n');
  write(repo, 'logs/000003.log', 'ordinary\n');
  write(repo, 'apps/web/.env.example', 'NAME=value\n');
  write(repo, 'ok.bin', Buffer.alloc(2 * 1024 * 1024, 'a'));
  ok(repo, 'git', ['add', '-A'], env);
  const accepted = commit(repo, env);
  assert.equal(accepted.status, 0, accepted.output);
});

test('a refused file committed with --no-verify stops the push', () => {
  const { repo, env } = newRepo();
  const remote = path.join(scratch, `remote-${counter}.git`);
  ok(scratch, 'git', ['init', '--quiet', '--bare', remote]);
  ok(repo, 'git', ['remote', 'add', 'origin', remote], env);
  write(repo, 'saves/level.dat', 'synthetic\n');
  ok(repo, 'git', ['add', '-A'], env);
  assert.equal(commit(repo, env, 'test: skip', ['--no-verify']).status, 0);
  const pushed = run(repo, 'git', ['push', '--quiet', 'origin', 'main'], env);
  assert.notEqual(pushed.status, 0, pushed.output);
  assert.match(pushed.output, /Refused file \(game-save\): saves\/level\.dat/u);
  assert.equal(ok(remote, 'git', ['for-each-ref']).trim(), '');
});

test('a missing gitleaks stops the commit and names the install command', () => {
  const { repo, env } = newRepo();
  // A PATH with git and node, and without any folder that holds gitleaks.
  const bin = path.join(scratch, 'bin-without-gitleaks');
  mkdirSync(bin, { recursive: true });
  const find = (tool) =>
    execFileSync('sh', ['-c', `command -v ${tool}`], {
      encoding: 'utf8',
    }).trim();
  for (const tool of ['git', 'node']) {
    if (!existsSync(path.join(bin, tool))) {
      symlinkSync(realpathSync(find(tool)), path.join(bin, tool));
    }
  }
  const folders = process.env.PATH.split(path.delimiter).filter(
    (folder) => folder !== '' && !existsSync(path.join(folder, 'gitleaks')),
  );
  const limited = { ...env, PATH: [bin, ...folders].join(path.delimiter) };

  const result = stageAndCommit(repo, limited, 'notes.txt', 'clean\n');
  assert.notEqual(result.status, 0, 'the commit continued without a scan');
  assert.match(result.output, /gitleaks is not installed/u);
  assert.match(result.output, /brew install gitleaks/u);
});

test('the hooks change neither the index nor the working tree', () => {
  const { repo, env } = newRepo();
  write(repo, 'staged.txt', `${fakeToken}\n`);
  write(repo, 'untracked.txt', 'left alone\n');
  ok(repo, 'git', ['add', 'staged.txt'], env);
  write(repo, 'staged.txt', 'different in the working tree\n');
  const state = () =>
    ok(repo, 'git', ['write-tree'], env) +
    ok(repo, 'git', ['status', '--porcelain'], env) +
    readFileSync(path.join(repo, 'staged.txt'), 'utf8');

  const before = state();
  assert.notEqual(run(repo, 'sh', ['.beads/hooks/pre-commit'], env).status, 0);
  assert.equal(state(), before);

  ok(repo, 'git', ['reset', '--quiet'], env);
  ok(repo, 'git', ['add', 'untracked.txt'], env);
  const clean = state();
  assert.equal(run(repo, 'sh', ['.beads/hooks/pre-commit'], env).status, 0);
  assert.equal(state(), clean);
});

test('the installer is safe to repeat and respects another hooks path', () => {
  const { repo, env } = newRepo({ install: false });
  const install = (...args) =>
    run(repo, 'node', ['tools/hooks/install.mjs', ...args], env);
  const hooksPath = () =>
    run(repo, 'git', ['config', '--get', 'core.hooksPath'], env).output.trim();

  assert.notEqual(
    install('--status').status,
    0,
    'status reported installed hooks',
  );
  assert.equal(install().status, 0);
  assert.equal(hooksPath(), `${repo}/.beads/hooks`);
  const config = readFileSync(path.join(repo, '.git/config'), 'utf8');
  const again = install();
  assert.equal(again.status, 0);
  assert.match(again.output, /already installed/u);
  assert.equal(readFileSync(path.join(repo, '.git/config'), 'utf8'), config);
  assert.equal(install('--status').status, 0);

  // Another tool owns core.hooksPath: refuse, and do not change the value.
  ok(repo, 'git', ['config', 'core.hooksPath', '.husky'], env);
  const refused = install();
  assert.notEqual(refused.status, 0);
  assert.match(refused.output, /not changed/u);
  // From `pnpm install` the same case must not fail the installation.
  assert.equal(install('--auto').status, 0);
  assert.equal(hooksPath(), '.husky');
  assert.notEqual(install('--status').status, 0);

  // In CI the installer does nothing.
  ok(repo, 'git', ['config', '--unset', 'core.hooksPath'], env);
  const inCi = run(repo, 'node', ['tools/hooks/install.mjs', '--auto'], {
    ...env,
    CI: 'true',
  });
  assert.equal(inCi.status, 0);
  assert.equal(hooksPath(), '');

  // Outside a Git checkout the installer does nothing and does not fail.
  const outside = run(
    scratch,
    'node',
    [path.join(repo, 'tools/hooks/install.mjs'), '--auto'],
    env,
  );
  assert.equal(outside.status, 0);
});

test('a linked worktree runs the hooks, also on a branch without the scripts', () => {
  const { repo, env, log } = newRepo();
  const linked = path.join(scratch, `linked-${counter}`);
  ok(repo, 'git', ['worktree', 'add', '--quiet', '-b', 'side', linked], env);

  const installed = run(linked, 'node', ['tools/hooks/install.mjs'], env);
  assert.match(installed.output, /already installed/u);

  const blocked = stageAndCommit(linked, env, 'notes.txt', `${fakeToken}\n`);
  assert.notEqual(blocked.status, 0, blocked.output);
  assert.match(blocked.output, /github-pat/u);
  unstage(linked, env);

  // Like a worktree of a branch that is older than the hooks: it has no
  // tools/hooks folder, so the scripts of the primary checkout are used.
  ok(
    linked,
    'git',
    ['rm', '--quiet', '-r', 'tools/hooks', 'config/hooks', '.gitleaks.toml'],
    env,
  );
  assert.equal(commit(linked, env, 'test: old branch').status, 0);
  const old = stageAndCommit(linked, env, 'saves/level.dat', 'synthetic\n');
  assert.notEqual(old.status, 0, old.output);
  unstage(linked, env);
  const oldSecret = stageAndCommit(linked, env, 'notes.txt', `${fakeToken}\n`);
  assert.notEqual(oldSecret.status, 0, oldSecret.output);
  assert.match(oldSecret.output, /github-pat/u);

  assert.match(readFileSync(log, 'utf8'), /call: hooks run pre-commit/u);
});

test('Beads still runs and its managed section is intact', () => {
  const { repo, env, log } = newRepo();
  assert.equal(stageAndCommit(repo, env, 'notes.txt', 'clean\n').status, 0);
  const calls = readFileSync(log, 'utf8').match(/call: hooks run pre-commit/gu);
  assert.equal(calls.length, 2, 'Beads did not run once for each commit');

  for (const hook of ['pre-commit', 'pre-push']) {
    const text = readFileSync(path.join(source, '.beads/hooks', hook), 'utf8');
    const position = (marker) => {
      assert.equal(
        text.split(marker).length,
        2,
        `${hook}: one "${marker}" expected`,
      );
      return text.indexOf(marker);
    };
    const ours = position('# --- BEGIN GAMECARRY CHECKS ---');
    const oursEnd = position('# --- END GAMECARRY CHECKS ---');
    const beads = position('# --- BEGIN BEADS INTEGRATION v1.1.0 ---');
    const beadsEnd = position('# --- END BEADS INTEGRATION v1.1.0 ---');
    assert.ok(ours < oursEnd && oursEnd < beads && beads < beadsEnd, hook);
    assert.ok(text.endsWith('# --- END BEADS INTEGRATION v1.1.0 ---\n'), hook);
    assert.ok(
      text
        .slice(beads, beadsEnd)
        .includes(`"$BD_WRAPPER" hooks run ${hook} "$@"`),
      hook,
    );
  }

  const modes = ok(source, 'git', [
    'ls-files',
    '--stage',
    '.beads/hooks/pre-commit',
    '.beads/hooks/pre-push',
    'tools/hooks/git-hook.sh',
    'tools/hooks/scan-secrets.sh',
  ]);
  const lines = modes.trim().split('\n');
  assert.equal(lines.length, 4, modes);
  for (const line of lines) assert.ok(line.startsWith('100755 '), line);
});

test('a secret that exists only in a merge commit stops the push', () => {
  const { repo, env } = newRepo();
  const remote = path.join(scratch, `remote-${counter}.git`);
  ok(scratch, 'git', ['init', '--quiet', '--bare', remote]);
  ok(repo, 'git', ['remote', 'add', 'origin', remote], env);
  ok(repo, 'git', ['push', '--quiet', 'origin', 'main'], env);

  ok(repo, 'git', ['switch', '--quiet', '-c', 'side'], env);
  assert.equal(stageAndCommit(repo, env, 'side.txt', 'clean\n').status, 0);
  ok(repo, 'git', ['switch', '--quiet', 'main'], env);
  assert.equal(stageAndCommit(repo, env, 'main.txt', 'clean\n').status, 0);
  // The merge itself adds the secret; neither parent has it.
  ok(repo, 'git', ['merge', '--quiet', '--no-ff', '--no-commit', 'side'], env);
  write(repo, 'merged.txt', `${fakeToken}\n`);
  ok(repo, 'git', ['add', 'merged.txt'], env);
  assert.equal(commit(repo, env, 'test: merge', ['--no-verify']).status, 0);

  const pushed = run(repo, 'git', ['push', '--quiet', 'origin', 'main'], env);
  assert.notEqual(pushed.status, 0, 'the merge commit was pushed');
  assert.match(pushed.output, /github-pat/u);
  assert.ok(!pushed.output.includes(fakeToken), 'the value was printed');
});

test('a remote path with a space is checked like any other remote', () => {
  const { repo, env, log } = newRepo();
  const remote = path.join(scratch, `remote with space ${counter}`, 'r.git');
  mkdirSync(path.dirname(remote));
  ok(scratch, 'git', ['init', '--quiet', '--bare', remote]);

  // A clean push to such a remote continues.
  ok(repo, 'git', ['push', '--quiet', remote, 'main'], env);
  assert.match(readFileSync(log, 'utf8'), /stdin: refs\/heads\/main /u);

  // A new branch with a secret is stopped.
  ok(repo, 'git', ['switch', '--quiet', '-c', 'feature'], env);
  write(repo, 'notes.txt', `${fakeToken}\n`);
  ok(repo, 'git', ['add', 'notes.txt'], env);
  assert.equal(commit(repo, env, 'test: skip', ['--no-verify']).status, 0);
  const pushed = run(repo, 'git', ['push', '--quiet', remote, 'feature'], env);
  assert.notEqual(pushed.status, 0, 'the secret commit was pushed');
  assert.match(pushed.output, /github-pat/u);
  assert.equal(
    ok(remote, 'git', ['for-each-ref', '--format=%(refname)']).trim(),
    'refs/heads/main',
  );
});

test('the secret scan stops when its revisions are not valid', () => {
  const { repo, env } = newRepo();
  const scan = (...args) =>
    run(repo, 'sh', ['tools/hooks/scan-secrets.sh', ...args], env);
  assert.equal(scan('--range', 'HEAD').status, 0);
  assert.notEqual(scan('--range', 'no-such-branch..HEAD').status, 0);
  assert.notEqual(scan('--range', 'HEAD', '--not', '--remotes=a b').status, 0);
  assert.notEqual(scan('--range', '--bogus-option').status, 0);
});

test('a secret in a commit message stops the push', () => {
  const { repo, env } = newRepo();
  const remote = path.join(scratch, `remote-${counter}.git`);
  ok(scratch, 'git', ['init', '--quiet', '--bare', remote]);
  ok(repo, 'git', ['remote', 'add', 'origin', remote], env);
  write(repo, 'notes.txt', 'clean\n');
  ok(repo, 'git', ['add', 'notes.txt'], env);
  assert.equal(commit(repo, env, `test: use ${fakeToken}`).status, 0);
  const pushed = run(repo, 'git', ['push', '--quiet', 'origin', 'main'], env);
  assert.notEqual(pushed.status, 0, 'the message was pushed');
  assert.match(pushed.output, /github-pat/u);
  assert.ok(!pushed.output.includes(fakeToken), 'the value was printed');
});

test('the file policy ignores case and refuses scan-ignore files', () => {
  const { repo, env } = newRepo();
  const refused = {
    '.gitleaksignore': 'scan-ignore-file',
    'saves/LEVEL.DAT': 'game-save',
    'world/region/r.0.0.mca': 'game-save',
    'export/Pack.McAddon': 'game-save',
    'world/db/000007.sst': 'game-save',
    'world/DB/current': 'game-save',
    'deploy/prod.env': 'environment-file',
    'deploy/.ENV': 'environment-file',
    '.envrc': 'environment-file',
    'deploy/id_ed25519_work': 'private-key-file',
    'deploy/ID_RSA': 'private-key-file',
    'deploy/Server.PEM': 'private-key-file',
  };
  for (const [relative, rule] of Object.entries(refused)) {
    write(repo, relative, 'synthetic\n');
    ok(repo, 'git', ['add', '-f', '--', relative], env);
    const result = commit(repo, env);
    assert.notEqual(result.status, 0, `${relative} was accepted`);
    assert.ok(
      result.output.includes(`Refused file (${rule}): ${relative}`),
      result.output,
    );
    unstage(repo, env);
  }
  for (const relative of [
    'deploy/id_ed25519_work.pub',
    'deploy/id_rsa.pub',
    'apps/web/.env.example',
    'apps/web/.env.sample',
    'apps/web/example.env',
    'src/environment.ts',
  ]) {
    write(repo, relative, 'public\n');
  }
  ok(repo, 'git', ['add', '-A'], env);
  const accepted = commit(repo, env);
  assert.equal(accepted.status, 0, accepted.output);
});

/** The real Beads wrapper in place of the stub, and a PATH without `bd`. */
function useRealWrapper(repo, env) {
  for (const item of [
    'scripts/beads/bd.sh',
    '.codex/hooks.json',
    '.claude/settings.json',
  ]) {
    cpSync(path.join(source, item), path.join(repo, item), { recursive: true });
  }
  const directories = process.env.PATH.split(path.delimiter);
  const tools = path.join(repo, '..', `${path.basename(repo)}-tools`);
  mkdirSync(tools);
  for (const tool of ['gitleaks', 'node', 'git']) {
    const found = directories.find((directory) =>
      existsSync(path.join(directory, tool)),
    );
    if (found) symlinkSync(path.join(found, tool), path.join(tools, tool));
  }
  return {
    ...env,
    PATH: [
      tools,
      ...directories.filter(
        (directory) => !existsSync(path.join(directory, 'bd')),
      ),
    ].join(path.delimiter),
  };
}

test('a public clone without Beads can commit, and the scan still runs', () => {
  const { repo, env } = newRepo();
  const publicEnv = useRealWrapper(repo, env);
  assert.notEqual(run(repo, 'bd', ['version'], publicEnv).status, 0);

  write(repo, 'notes.txt', 'ordinary text\n');
  ok(repo, 'git', ['add', 'notes.txt'], publicEnv);
  const accepted = commit(repo, publicEnv);
  assert.equal(accepted.status, 0, accepted.output);
  ok(repo, 'git', ['checkout', '-b', 'topic'], publicEnv);

  write(repo, 'config.txt', `token = "${fakeToken}"\n`);
  ok(repo, 'git', ['add', 'config.txt'], publicEnv);
  const refused = commit(repo, publicEnv);
  assert.notEqual(refused.status, 0, 'a secret was accepted without Beads');
  assert.ok(!refused.output.includes(fakeToken), 'the secret was shown');
  unstage(repo, publicEnv);

  const remote = path.join(scratch, `public-remote-${counter}.git`);
  ok(repo, 'git', ['init', '--quiet', '--bare', remote], publicEnv);
  ok(repo, 'git', ['push', '--quiet', remote, 'topic'], publicEnv);
  write(repo, 'config.txt', `token = "${fakeToken}"\n`);
  ok(repo, 'git', ['add', 'config.txt'], publicEnv);
  const skipped = commit(repo, publicEnv, 'test: skip', ['--no-verify']);
  assert.equal(skipped.status, 0, skipped.output);
  const push = run(repo, 'git', ['push', remote, 'topic'], publicEnv);
  assert.notEqual(push.status, 0, 'a secret was pushed without Beads');
  assert.match(push.output, /github-pat/u);
});

test('coding assistants start in a public clone without Beads', () => {
  const { repo, env } = newRepo();
  const publicEnv = useRealWrapper(repo, env);
  const wrapper = (...args) =>
    run(repo, 'sh', ['scripts/beads/bd.sh', ...args], publicEnv);
  const codex = wrapper('codex-hook', 'UserPromptSubmit');
  assert.deepEqual(codex, { status: 0, output: '' });
  const claude = wrapper('prime', '--hook-json');
  assert.equal(claude.status, 0, claude.output);
  assert.equal(
    JSON.parse(claude.output).hookSpecificOutput.hookEventName,
    'SessionStart',
  );
  // A command that a person types must not look successful.
  for (const typed of [['prime'], ['ready'], ['check'], ['hooks', 'list']])
    assert.equal(wrapper(...typed).status, 2, typed.join(' '));

  mkdirSync(path.join(repo, '.beads/embeddeddolt'), { recursive: true });
  assert.equal(wrapper('codex-hook', 'UserPromptSubmit').status, 2);
  assert.equal(wrapper('prime', '--hook-json').status, 2);
});

test('a linked worktree uses the database of the primary checkout', () => {
  const { repo, env } = newRepo();
  const noClient = useRealWrapper(repo, env);
  ok(repo, 'git', ['add', '-A'], noClient);
  assert.equal(commit(repo, noClient).status, 0);
  const linked = path.join(scratch, `database-linked-${counter}`);
  ok(
    repo,
    'git',
    ['worktree', 'add', '--quiet', '-b', 'side', linked],
    noClient,
  );
  assert.equal(stageAndCommit(linked, noClient, 'a.txt', 'a\n').status, 0);
  mkdirSync(path.join(repo, '.beads/embeddeddolt'), { recursive: true });
  const refused = stageAndCommit(linked, noClient, 'b.txt', 'b\n');
  assert.notEqual(refused.status, 0, 'the primary database was ignored');
});

test('a checkout with a Beads database still needs the reviewed client', () => {
  for (const database of ['dolt', 'embeddeddolt', 'dangling link']) {
    const { repo, env } = newRepo();
    const noClient = useRealWrapper(repo, env);
    if (database === 'dangling link')
      symlinkSync('missing', path.join(repo, '.beads/beads.db'));
    else mkdirSync(path.join(repo, '.beads', database), { recursive: true });
    write(repo, 'notes.txt', 'ordinary text\n');
    ok(repo, 'git', ['add', 'notes.txt'], noClient);
    const result = commit(repo, noClient);
    assert.notEqual(result.status, 0, `${database} was ignored`);
    assert.match(result.output, /reviewed bd executable is unavailable/u);
  }
});

test('Beads advice on standard error does not change the version check', () => {
  const { repo, env } = newRepo();
  const wrapperEnv = useRealWrapper(repo, env);
  const expected = readFileSync(
    path.join(repo, 'scripts/beads/bd.sh'),
    'utf8',
  ).match(/^EXPECTED_VERSION='([^']+)'$/mu)[1];
  const client = path.join(scratch, `client-${counter}`);
  const check = (version) => {
    writeFileSync(
      client,
      `#!/bin/sh\necho "advice: several clients" >&2\ncase "$*" in *version*) echo "${version}";; esac\n`,
    );
    chmodSync(client, 0o755);
    return run(repo, 'sh', ['scripts/beads/bd.sh', 'check'], {
      ...wrapperEnv,
      GAMECARRY_BD_BIN: client,
    });
  };
  const accepted = check(expected);
  assert.equal(accepted.status, 0, accepted.output);
  assert.equal(check('bd version 0.0.0 (other)').status, 2);
});
