/**
 * Runs the real `run-android-smoke.mjs` with programs that only write down how
 * they are called. It needs no Android tools, no emulator, and no network.
 */
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import {
  cp,
  mkdir,
  mkdtemp,
  readdir,
  readFile,
  realpath,
  rm,
  symlink,
  writeFile,
} from 'node:fs/promises';
import net from 'node:net';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { describe, test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { run, stopGroup } from './smoke/process.mjs';

const mobileRoot = fileURLToPath(new URL('../', import.meta.url));
const phones = ['R58N12ABCDE', '192.168.1.20:5555', 'emulator-5554'];
const wait = (milliseconds) =>
  new Promise((resolve) => {
    setTimeout(resolve, milliseconds);
  });

/** One computer: its home folder, its SDK, its programs, and its phones. */
async function computer(t, { sdkPlace } = {}) {
  const root = await realpath(
    await mkdtemp(path.join(tmpdir(), 'gamecarry-android-test-')),
  );
  const at = (...parts) => path.join(root, ...parts);
  const sdk = at(...(sdkPlace ?? ['sdk']));
  const mobile = at('apps/mobile');
  const devices = at('home/.android/avd');
  const tool = path.join(mobileRoot, 'test/fake-android/tool.mjs');

  await cp(
    path.join(mobileRoot, 'test/smoke'),
    path.join(mobile, 'test/smoke'),
    {
      recursive: true,
    },
  );
  await cp(path.join(mobileRoot, 'app.json'), path.join(mobile, 'app.json'));
  for (const relative of [
    'tools/cafetera-contract/source.mjs',
    'tools/cafetera-contract/source.lock.json',
    'apps/cli/test/command.mjs',
    'apps/cli/test/world-fixture.mjs',
    'apps/mobile/test/zip-fixture.mjs',
  ]) {
    await cp(path.join(mobileRoot, '../..', relative), at(relative));
  }
  // The description names one processor. The copy names the one of this
  // computer, so the test runs on each of them.
  const descriptionFile = path.join(mobile, 'test/smoke/android-device.json');
  const description = JSON.parse(await readFile(descriptionFile, 'utf8'));
  description.device.abi = process.arch === 'x64' ? 'x86_64' : 'arm64-v8a';
  const { device, tools } = description;
  await writeFile(descriptionFile, JSON.stringify(description, null, 2) + '\n');

  await mkdir(at('state'));
  await mkdir(devices, { recursive: true });
  await writeFile(path.join(devices, 'personal.ini'), 'untouched');
  await mkdir(at('bin'));
  await symlink(tool, at('bin/adb'));
  await writeFile(
    at('state/devices'),
    `${phones[0]}\tdevice usb:1-2\n${phones[1]}\tdevice\n${phones[2]}\tdevice\n`,
  );
  await writeFile(
    at('state', phones[2]),
    JSON.stringify({ name: 'Somebody_Else', pid: 0 }),
  );
  for (const name of ['java', 'maestro', 'pnpm', 'expo', 'gradle'])
    await symlink(tool, at('bin', name));
  const image = `system-images/android-${device.apiLevel}/${device.imageTag}/${device.abi}`;
  for (const [folder, revision, program] of [
    [
      'cmdline-tools/latest',
      tools['android-command-line-tools'],
      'bin/avdmanager',
    ],
    ['platform-tools', tools['android-platform-tools'], 'adb'],
    ['emulator', tools['android-emulator'], 'emulator'],
    [image, device.imageRevision],
  ]) {
    await mkdir(path.join(sdk, folder, 'bin'), { recursive: true });
    await writeFile(
      path.join(sdk, folder, 'source.properties'),
      `Pkg.UserSrc=false\nPkg.Revision=${revision}\n`,
    );
    if (program) await symlink(tool, path.join(sdk, folder, program));
  }

  const env = {
    PATH: `${at('bin')}:${path.dirname(process.execPath)}:/usr/bin:/bin`,
    HOME: at('home'),
    TMPDIR: root,
    ANDROID_AVD_HOME: devices,
    FAKE_STATE: at('state'),
    FAKE_GRADLE: at('bin/gradle'),
    // A shell can select a phone. The test must not use that selection.
    ANDROID_SERIAL: phones[0],
    ANDROID_ADB_SERVER_PORT: '5999',
    ...(sdkPlace ? {} : { ANDROID_HOME: sdk }),
  };
  const calls = async () =>
    (await readFile(at('state/log'), 'utf8').catch(() => ''))
      .split('\n')
      .filter(Boolean)
      .map((line) => JSON.parse(line));

  const active = new Map();
  const start = () => {
    const child = spawn(
      process.execPath,
      [path.join(mobile, 'test/smoke/run-android-smoke.mjs')],
      { env, stdio: ['ignore', 'pipe', 'pipe'], timeout: 180_000 },
    );
    let output = '';
    for (const stream of [child.stdout, child.stderr])
      stream.on('data', (chunk) => {
        output += chunk;
      });
    const ended = new Promise((resolve) => {
      child.once('close', (code) => {
        active.delete(child);
        resolve({ code, output });
      });
    });
    active.set(child, ended);
    return { child, ended };
  };
  const until = async (tool, word) => {
    const deadline = Date.now() + 120_000;
    while (Date.now() < deadline) {
      const found = (await calls()).find(
        (call) => call.tool === tool && call.args.includes(word),
      );
      if (found) return found;
      await wait(25);
    }
    throw new Error(`${tool} ${word} was not called`);
  };
  /** The emulators that still run, without the one of another person. */
  const running = async () => {
    const alive = [];
    for (const call of await calls())
      if (call.tool === 'emulator')
        try {
          process.kill(call.pid, 0);
          alive.push(call.pid);
        } catch {
          // This one ended.
        }
    return alive;
  };
  t.after(async () => {
    for (const child of active.keys()) child.kill('SIGTERM');
    await Promise.all(active.values());
    await rm(root, { force: true, recursive: true });
  });

  return {
    ...{ at, calls, description, devices, env, image, mobile, running, sdk },
    ...{ start, until },
    temporary: async () =>
      (await readdir(root)).filter((name) => name.startsWith('gc-smoke-')),
    run: async () => start().ended,
    set: (name, text = 'yes') => writeFile(at('state', name), text),
    unset: (name) => rm(at('state', name)),
  };
}

/**
 * The emulator at the address that Maestro gets. A device name alone is not
 * sufficient, because Maestro then looks at each device that ADB knows.
 */
function addressOf(args) {
  const port = /^--port=(\d+)$/u.exec(args[1])?.[1];
  if (args[0] !== '--host=127.0.0.1' || port === undefined) return undefined;
  if (args[2] !== `--device=127.0.0.1:${port}`) return undefined;
  return `emulator-${port - 1}`;
}

function assertOnlyOwnEmulator(calls) {
  const starts = calls.filter((call) => call.tool === 'emulator');
  const serials = starts.map(
    ({ args }) => `emulator-${args[args.indexOf('-ports') + 1].split(',')[0]}`,
  );
  const usesDevice = calls.filter(
    ({ tool, args }) =>
      tool === 'adb' || (tool === 'maestro' && args[0] !== '--version'),
  );
  for (const { tool, args, serial } of usesDevice) {
    const named =
      tool === 'adb' && args[0] === '-s' ? args[1] : addressOf(args);
    assert.ok(serials.includes(named), `${tool} ${args.join(' ')}`);
    assert.equal(serial, named, 'ANDROID_SERIAL names another device');
  }
  for (const { args, serial } of calls)
    for (const phone of phones) {
      assert.ok(!args.join(' ').includes(phone), args.join(' '));
      assert.notEqual(serial, phone);
    }
  return usesDevice;
}

const options = {
  skip:
    process.platform === 'win32' && 'the Android test does not run on Windows',
};

// Node can report the group as unavailable before it delivers the child's exit.
// Run outside the concurrent SDK suite so the mock cannot affect another test.
test(
  'a closing probe preserves the reason for cancellation',
  options,
  async (t) => {
    const calls = [];
    t.mock.method(process, 'kill', (pid, signal) => {
      calls.push({ pid, signal });
      throw Object.assign(new Error('group unavailable'), { code: 'EPERM' });
    });
    const controller = new AbortController();
    const reason = new Error('emulator stopped');
    const probe = run(process.execPath, ['-e', ''], {
      signal: controller.signal,
      capture: true,
    });
    controller.abort(reason);
    await assert.rejects(probe, (error) => error === reason);
    assert.equal(calls.length, 1);
    assert.ok(calls[0].pid < 0);
    assert.equal(calls[0].signal, 'SIGTERM');
  },
);

test(
  'a live group that denies both signals reports the forced stop error',
  options,
  async (t) => {
    const calls = [];
    const child = { pid: 2 ** 32, exitCode: null, signalCode: null };
    const denied = Object.assign(new Error('forced stop denied'), {
      code: 'EPERM',
    });
    t.mock.method(process, 'kill', (pid, signal) => {
      calls.push([pid, signal]);
      if (signal === 'SIGKILL') throw denied;
      throw Object.assign(new Error('stop denied'), { code: 'EPERM' });
    });
    const failure = await new Promise((resolve) =>
      stopGroup(child, 1, resolve),
    );
    assert.equal(failure, denied);
    assert.deepEqual(calls, [
      [-child.pid, 'SIGTERM'],
      [-child.pid, 'SIGKILL'],
    ]);
  },
);

// Each test has its own computer, so they can run at the same time.
describe('Android smoke test', { concurrency: 4 }, () => {
  test(
    'a phone by cable, a phone by Wi-Fi, and another emulator are never used',
    options,
    async (t) => {
      const pc = await computer(t);
      const { code, output } = await pc.run();
      assert.equal(code, 0, output);
      const calls = await pc.calls();
      const used = assertOnlyOwnEmulator(calls);
      const started = calls
        .find(({ tool }) => tool === 'emulator')
        .args.join(' ');
      for (const words of [
        '-avd gc-smoke-',
        '-memory 2048 -cores 2 ',
        '-wipe-data',
        '-no-snapshot',
        '-no-window',
      ])
        assert.ok(started.includes(words), words);
      const commands = used.map(({ args }) => args.slice(2, 4).join(' '));
      assert.ok(commands.includes('install --no-streaming'));
      const pushed = used.filter(({ args }) => args[2] === 'push');
      assert.equal(pushed.length, 1);
      assert.equal(pushed[0].args[4], '/sdcard/Download/Orchard.mcworld');
      assert.equal(path.basename(pushed[0].args[3]), 'Orchard.mcworld');
      assert.ok(!used.some(({ args }) => args.includes('kill')));
      const flow = used.find(({ tool }) => tool === 'maestro');
      assert.deepEqual(flow.args.slice(3, 6), [
        'test',
        '-e',
        'APP_ID=co.f12.gamecarry',
      ]);
      const build = calls.find(({ tool }) => tool === 'gradle').args;
      assert.ok(build.includes('app:assembleRelease'));
      assert.ok(build.includes('--max-workers=2'));
      assert.ok(
        build.includes(
          `-PreactNativeArchitectures=${pc.description.device.abi}`,
        ),
      );
      assert.deepEqual(await pc.running(), []);
      assert.deepEqual(await pc.temporary(), []);
    },
  );

  test(
    'repeated runs use distinct names and leave other AVDs alone',
    options,
    async (t) => {
      const pc = await computer(t);
      for (let i = 0; i < 2; i++) {
        const { code, output } = await pc.run();
        assert.equal(code, 0, output);
        assert.deepEqual(await pc.temporary(), []);
        assert.deepEqual(await readdir(pc.devices), ['personal.ini']);
        assert.equal(
          await readFile(path.join(pc.devices, 'personal.ini'), 'utf8'),
          'untouched',
        );
      }
      const names = (await pc.calls())
        .filter((c) => c.tool === 'emulator')
        .map((c) => c.args[1]);
      assert.equal(new Set(names).size, 2);
    },
  );

  for (const [tool, word] of [
    ['maestro', 'test'],
    ['avdmanager', 'create'],
  ]) {
    test(
      'loss of the parent during ' + tool + ' cleans up without a later run',
      options,
      async (t) => {
        const pc = await computer(t);
        await pc.set(tool + '-hangs');
        const first = pc.start();
        await pc.until(tool, word);
        first.child.kill('SIGKILL');
        await first.ended;
        assert.deepEqual(await pc.temporary(), []);
        assert.deepEqual(await pc.running(), []);
      },
    );
  }

  test(
    'losing the emulator cancels an active Maestro flow',
    options,
    async (t) => {
      const pc = await computer(t);
      await pc.set('maestro-loses-device');
      const { code, output } = await pc.run();
      assert.equal(code, 1, output);
      assert.match(output, /test emulator stopped unexpectedly/u);
      assert.doesNotMatch(output, /passed/u);
      assert.deepEqual(await pc.temporary(), []);
    },
  );

  test('a stop request stops the emulator', options, async (t) => {
    const pc = await computer(t);
    await pc.set('maestro-hangs');
    const stopped = pc.start();
    await pc.until('maestro', 'test');
    stopped.child.kill('SIGINT');
    const { code, output } = await stopped.ended;
    assert.equal(code, 130, output);
    assert.deepEqual(await pc.running(), []);
  });

  test('two runs at the same time are safe', options, async (t) => {
    const pc = await computer(t);
    await pc.set('maestro-hangs');
    const first = pc.start();
    await pc.until('maestro', 'test');
    const before = (await pc.calls()).length;
    const second = await pc.run();
    assert.equal(second.code, 1);
    assert.match(second.output, /Another run of the Android test/u);
    const added = (await pc.calls()).slice(before);
    assert.deepEqual(added.map(({ tool }) => tool).sort(), ['java', 'maestro']);
    assert.equal((await pc.running()).length, 1);
    first.child.kill('SIGTERM');
    assert.equal((await first.ended).code, 143);
    assert.deepEqual(await pc.running(), []);
  });

  test(
    'a malformed record stops the run before any SDK command',
    options,
    async (t) => {
      const pc = await computer(t);
      const file = path.join(pc.mobile, 'test/smoke/android-device.json');
      await writeFile(file, '{"device": {}, "device": {}}');
      assert.equal((await pc.run()).code, 1);
      assert.deepEqual(await pc.calls(), []);
      assert.deepEqual(await pc.temporary(), []);
    },
  );

  test(
    'a live transport on a free port is never adopted',
    options,
    async (t) => {
      const pc = await computer(t);
      await pc.set('already-online');
      const { code, output } = await pc.run();
      assert.equal(code, 1, output);
      assert.match(output, /already online/u);
      assert.ok(!(await pc.calls()).some(({ tool }) => tool === 'emulator'));
      assert.deepEqual(await pc.temporary(), []);
    },
  );

  test(
    'a failed tool probe is distinct from a missing installation',
    options,
    async (t) => {
      const pc = await computer(t);
      await pc.set('version-fails');
      const { code, output } = await pc.run();
      assert.equal(code, 2, output);
      assert.match(output, /Cannot verify maestro/u);
      assert.doesNotMatch(output, /Install Maestro/u);
      assert.deepEqual(await pc.temporary(), []);
    },
  );

  test(
    'a different ABI cannot get an install or a flow',
    options,
    async (t) => {
      const pc = await computer(t);
      await pc.set('wrong-abi');
      const { code, output } = await pc.run();
      assert.equal(code, 1, output);
      assert.match(output, /Unexpected emulator ABI/u);
      assert.ok(
        !(await pc.calls()).some(
          ({ args }) => args.includes('install') || args.includes('test'),
        ),
      );
      assert.deepEqual(await pc.running(), []);
    },
  );

  for (const [file, reason] of [
    ['console-name', 'the console'],
    ['adb-name', 'a phone behind a tunnel to the ADB port'],
  ])
    test(
      `another device at ${reason} gets no application`,
      options,
      async (t) => {
        const pc = await computer(t);
        await pc.set(file, 'Somebody_Else');
        const { code, output } = await pc.run();
        assert.equal(code, 1);
        assert.match(output, /is not the emulator .* of this run/u);
        const calls = await pc.calls();
        assertOnlyOwnEmulator(calls);
        const words = calls.flatMap(({ args }) => args);
        assert.ok(!words.includes('install') && !words.includes('test'));
        // `emu kill` would stop the emulator that has the port.
        if (file === 'console-name') assert.ok(!words.includes('kill'));
        assert.deepEqual(await pc.running(), []);
        assert.deepEqual(await pc.temporary(), []);
      },
    );

  test(
    'a device that changes during the installation gets no flow',
    options,
    async (t) => {
      const pc = await computer(t);
      await pc.set('install-changes-device');
      assert.equal((await pc.run()).code, 1);
      const words = (await pc.calls()).flatMap(({ args }) => args);
      assert.ok(words.includes('install') && !words.includes('test'));
    },
  );

  test('a used port is not taken', options, async (t) => {
    const pc = await computer(t);
    const server = net.createServer();
    const taken = await new Promise((resolve) => {
      server.once('error', () => resolve(false));
      server.listen({ host: '127.0.0.1', port: 5601 }, () => resolve(true));
    });
    t.after(() => taken && server.close());
    const { code, output } = await pc.run();
    assert.equal(code, 0, output);
    assert.doesNotMatch(output, /emulator-5600\n/u);
  });

  test(
    'an emulator or a flow that fails gives a failure and leaves nothing',
    options,
    async (t) => {
      const pc = await computer(t);
      await pc.set('emulator-fails');
      const early = await pc.run();
      assert.equal(early.code, 1);
      assert.match(
        early.output,
        /stopped during its start[\s\S]*invented reason/u,
      );
      assert.deepEqual(await pc.temporary(), []);
      await pc.unset('emulator-fails');
      await pc.set('maestro-fails');
      const late = await pc.run();
      assert.equal(late.code, 1);
      assert.doesNotMatch(late.output, /passed/u);
      assert.deepEqual(await pc.running(), []);
      assert.deepEqual(await pc.temporary(), []);
    },
  );

  test(
    'the default place of the SDK is used without ANDROID_HOME',
    options,
    async (t) => {
      const pc = await computer(t, {
        sdkPlace:
          process.platform === 'darwin'
            ? ['home', 'Library', 'Android', 'sdk']
            : ['home', 'Android', 'Sdk'],
      });
      const { code, output } = await pc.run();
      assert.equal(code, 0, output);
    },
  );

  test(
    'missing tools give one message, the command, and exit code 2',
    options,
    async (t) => {
      const pc = await computer(t);
      await rm(path.join(pc.sdk, pc.image), { recursive: true });
      await rm(path.join(pc.sdk, 'emulator'), { recursive: true });
      await rm(pc.at('bin/maestro'));
      const { code, output } = await pc.run();
      assert.equal(code, 2, output);
      const image = pc.image.replaceAll('/', ';');
      assert.ok(
        output.includes(
          `Run: "${pc.sdk}/cmdline-tools/latest/bin/sdkmanager" "emulator" "${image}"`,
        ),
        output,
      );
      assert.match(output, /get\.maestro\.mobile\.dev/u);
      assert.deepEqual(
        (await pc.calls()).map(({ tool }) => tool),
        ['java'],
      );
    },
  );

  test(
    'another revision of the image is refused, and of a tool is reported',
    options,
    async (t) => {
      const pc = await computer(t);
      const properties = (folder) =>
        path.join(pc.sdk, folder, 'source.properties');
      await writeFile(properties('emulator'), 'Pkg.Revision=99.0.0\n');
      const reported = await pc.run();
      assert.equal(reported.code, 0, reported.output);
      assert.match(
        reported.output,
        /android-emulator is 99\.0\.0, and the reviewed/u,
      );
      await writeFile(properties(pc.image), 'Pkg.Revision=99\n');
      const refused = await pc.run();
      assert.equal(refused.code, 2);
      assert.match(
        refused.output,
        /has the revision 99, and the test needs 8/u,
      );
    },
  );
});
