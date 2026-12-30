import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  access,
  mkdir,
  mkdtemp,
  readFile,
  rm,
  writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { PLACES } from '../../apps/cli/test/journey/journey.mjs';
import { verificationSelectionsFromPackageScripts } from '../../tools/verification/ci-parity.mjs';
import {
  readPackageScripts,
  reviewedScripts,
  undescribedScripts,
} from '../../tools/verification/script-inventory.mjs';
import {
  cafeteraClassPathArgs,
  parseCanonicalJson,
  projectRoot,
  runChecked,
  sourceLock,
  withSelectedCafetera,
} from '../../tools/cafetera-contract/source.mjs';

/** Spells the facts of the Android test as the references that the CML uses. */
function androidRefs({ device, tools }, androidPackage, expoVersion) {
  const image = `caf:gamecarry:tool-family:android-system-image-${device.apiLevel}-${device.imageTag.replaceAll('_', '-')}-${device.abi}-r${device.imageRevision}`;
  const app = `caf:gamecarry:android-package:${androidPackage}`;
  return {
    application: [app],
    devbox: [
      image,
      ...Object.entries(tools).map(
        ([name, version]) =>
          `caf:gamecarry:tool-family:${name}-${version.replaceAll('.', '-')}`,
      ),
    ].sort(),
    phone: [
      image,
      `caf:gamecarry:android-memory:${device.memoryMb}-mb`,
      `caf:gamecarry:android-cores:${device.cores}`,
      `caf:gamecarry:android-data:${device.dataMb}-mb`,
      `caf:gamecarry:android-display:${device.screenWidth}x${device.screenHeight}-${device.screenDensity}-dpi`,
    ].sort(),
    runtimes: [`caf:gamecarry:runtime-family:android-${device.apiLevel}`],
    target: [
      `caf:application-target:family:expo-react-native:${expoVersion}`,
      app,
    ],
  };
}

await withSelectedCafetera(async (cafeteraRoot) => {
  const baseHaxeArgs = [
    '-lib',
    'tink_hxx',
    ...cafeteraClassPathArgs(cafeteraRoot),
    '-cp',
    projectRoot,
    '-cp',
    path.join(projectRoot, 'packages/gamecarry-ops-hx/src'),
    '-cp',
    path.join(projectRoot, 'packages/gamecarry-ops-hx/test'),
    '-cp',
    path.join(projectRoot, 'packages/cloud-auth-hx/src'),
    '--macro',
    'nullSafety("caf", Strict)',
    '--macro',
    'nullSafety("gamecarry", Strict)',
  ];
  const environment = { ...process.env };
  delete environment.HAXE_SERVER;

  function runMain(main, environmentOverrides = {}) {
    return runChecked('haxe', [...baseHaxeArgs, '--main', main, '--interp'], {
      env: { ...environment, ...environmentOverrides },
    });
  }

  const first = runMain('gamecarry.ops.test.SchemaCompileMain');
  const second = runMain('gamecarry.ops.test.SchemaCompileMain');
  assert.equal(second, first, 'Cold GameCarry Ops workspace output changed.');
  const negativeFirst = runMain('gamecarry.ops.test.SchemaNegativeMain');
  const negativeSecond = runMain('gamecarry.ops.test.SchemaNegativeMain');
  assert.equal(
    negativeSecond,
    negativeFirst,
    'Cold GameCarry Ops negative-fixture output changed.',
  );
  const planningFirst = runMain('gamecarry.ops.test.PlanningCompileMain');
  const planningSecond = runMain('gamecarry.ops.test.PlanningCompileMain');
  assert.equal(
    planningSecond,
    planningFirst,
    'Cold GameCarry Ops planning output changed.',
  );
  const planningGolden = JSON.stringify(
    JSON.parse(
      await readFile(
        path.join(
          projectRoot,
          'packages/gamecarry-ops-hx/test/planning-golden.json',
        ),
        'utf8',
      ),
    ),
  );
  assert.equal(
    planningFirst,
    planningGolden,
    'GameCarry Ops canonical planning golden changed.',
  );
  const planningNegativeFirst = runMain(
    'gamecarry.ops.test.PlanningNegativeMain',
  );
  const planningNegativeSecond = runMain(
    'gamecarry.ops.test.PlanningNegativeMain',
  );
  assert.equal(
    planningNegativeSecond,
    planningNegativeFirst,
    'Cold GameCarry Ops planning negative-fixture output changed.',
  );
  const verificationFirst = runMain(
    'gamecarry.ops.test.VerificationCompileMain',
  );
  const verificationSecond = runMain(
    'gamecarry.ops.test.VerificationCompileMain',
  );
  assert.equal(
    verificationSecond,
    verificationFirst,
    'Cold GameCarry verification CML output changed.',
  );
  const verificationGolden = JSON.parse(
    await readFile(
      path.join(
        projectRoot,
        'packages/gamecarry-ops-hx/test/verification-golden.json',
      ),
      'utf8',
    ),
  );
  assert.deepEqual(
    JSON.parse(verificationFirst),
    verificationGolden,
    'GameCarry verification CML golden changed.',
  );
  const rootPackageJson = JSON.parse(
    await readFile(path.join(projectRoot, 'package.json'), 'utf8'),
  );
  assert.deepEqual(
    verificationSelectionsFromPackageScripts(rootPackageJson),
    verificationGolden.nativeSelections,
    'pnpm ci:verify no longer matches the CML verification selections.',
  );
  assert.throws(
    () =>
      verificationSelectionsFromPackageScripts({
        scripts: {
          ...rootPackageJson.scripts,
          'ci:verify': `${rootPackageJson.scripts['ci:verify']} && node surprise.mjs`,
        },
      }),
    /unsupported command/u,
    'An unmodeled verification command must fail closed.',
  );
  assert.deepEqual(
    verificationGolden.journeyPlaces,
    PLACES,
    'The device journey and its CML topology name other places.',
  );
  const [androidSmoke, appConfig] = await Promise.all(
    ['test/smoke/android-device.json', 'app.json'].map(async (file) =>
      parseCanonicalJson(
        await readFile(path.join(projectRoot, 'apps/mobile', file), 'utf8'),
      ),
    ),
  );
  const expoVersion = /^ {4}expo: (\S+)$/mu.exec(
    await readFile(path.join(projectRoot, 'pnpm-workspace.yaml'), 'utf8'),
  )?.[1];
  const nativeAndroidRefs = androidRefs(
    androidSmoke,
    appConfig.expo.android.package,
    expoVersion,
  );
  // A string in place of an integer, or a dash in place of an SDK
  // underscore, can otherwise produce the same reference.
  for (const name of [
    'apiLevel',
    'imageRevision',
    'memoryMb',
    'cores',
    'dataMb',
    'screenWidth',
    'screenHeight',
    'screenDensity',
  ]) {
    const value = androidSmoke.device[name];
    assert.ok(Number.isSafeInteger(value) && value > 0, name);
  }
  assert.match(androidSmoke.device.imageTag, /^[a-z0-9_]+$/u);
  for (const version of Object.values(androidSmoke.tools)) {
    assert.match(version, /^\d+(?:\.\d+)+$/u);
  }
  assert.deepEqual(
    verificationGolden.androidRefs,
    nativeAndroidRefs,
    'The CML of the Android test has other values than android-device.json, app.json, or the Expo pin.',
  );
  // Each fact that both sides contain must change the comparison.
  assert.notDeepEqual(
    androidRefs(androidSmoke, 'invalid.example', expoVersion),
    nativeAndroidRefs,
  );
  assert.notDeepEqual(
    androidRefs(androidSmoke, appConfig.expo.android.package, '0.0.0'),
    nativeAndroidRefs,
  );
  for (const [group, name] of [
    ...[
      'apiLevel',
      'imageTag',
      'abi',
      'imageRevision',
      'memoryMb',
      'cores',
      'dataMb',
      'screenWidth',
      'screenHeight',
      'screenDensity',
    ].map((name) => ['device', name]),
    ...Object.keys(androidSmoke.tools).map((name) => ['tools', name]),
  ]) {
    const changed = structuredClone(androidSmoke);
    changed[group][name] = `${changed[group][name]}9`;
    assert.notDeepEqual(
      androidRefs(changed, appConfig.expo.android.package, expoVersion),
      nativeAndroidRefs,
      `A change of ${group}.${name} is not compared with the CML.`,
    );
  }
  const packageScripts = await readPackageScripts(projectRoot);
  const undescribed = (scripts, reviewed = reviewedScripts) =>
    undescribedScripts(
      scripts,
      [
        ...verificationGolden.nativeSelections,
        ...verificationGolden.otherNativeSelections,
      ],
      reviewed,
    );
  assert.deepEqual(
    undescribed(packageScripts),
    [],
    'A package script has no lane in caf/workflows/GameCarryVerification.hx ' +
      'and no reason in tools/verification/script-inventory.mjs.',
  );
  // An invented script fails, also if it starts a described script too. A
  // second name for a described script passes.
  const invented = 'pnpm:@gamecarry/cli:invented';
  for (const command of ['node invented.mjs', 'pnpm test && node invented.mjs'])
    assert.deepEqual(
      undescribed(new Map([...packageScripts, [invented, command]])),
      [invented],
    );
  assert.deepEqual(
    undescribed(new Map([...packageScripts, [invented, 'pnpm run test']])),
    [],
  );
  for (const unnecessary of [invented, 'pnpm:@gamecarry/cli:test'])
    assert.throws(
      () =>
        undescribed(packageScripts, {
          ...reviewedScripts,
          [unnecessary]: 'x',
        }),
      /need no entry/u,
    );
  const testRunFirst = runMain(
    'gamecarry.ops.test.TestRunLifecycleCompileMain',
  );
  const testRunSecond = runMain(
    'gamecarry.ops.test.TestRunLifecycleCompileMain',
  );
  assert.equal(
    testRunSecond,
    testRunFirst,
    'Cold GameCarry test-run consumer evidence changed.',
  );
  const testRunSummary = JSON.parse(testRunFirst);
  const testRunGolden = JSON.parse(
    await readFile(
      path.join(
        projectRoot,
        'packages/gamecarry-ops-hx/test/test-run-lifecycle-golden.json',
      ),
      'utf8',
    ),
  );
  assert.deepEqual(
    testRunSummary,
    testRunGolden,
    'GameCarry test-run consumer conformance golden changed.',
  );
  assert.equal(testRunSummary.adapterSupported, false);
  assert.equal(testRunSummary.nativeExecutionAttempted, false);
  assert.equal(testRunSummary.receiptPublished, false);
  const testRunNegativeFirst = runMain(
    'gamecarry.ops.test.TestRunLifecycleNegativeMain',
  );
  const testRunNegativeSecond = runMain(
    'gamecarry.ops.test.TestRunLifecycleNegativeMain',
  );
  assert.equal(
    testRunNegativeSecond,
    testRunNegativeFirst,
    'Cold GameCarry test-run negative controls changed.',
  );
  const devboxFirst = runMain('gamecarry.ops.test.DevboxCompileMain');
  const devboxSecond = runMain('gamecarry.ops.test.DevboxCompileMain');
  assert.equal(
    devboxSecond,
    devboxFirst,
    'Cold GameCarry Ops devbox convergence output changed.',
  );
  const devboxGolden = JSON.stringify(
    JSON.parse(
      await readFile(
        path.join(
          projectRoot,
          'packages/gamecarry-ops-hx/test/devbox-golden.json',
        ),
        'utf8',
      ),
    ),
  );
  assert.equal(
    devboxFirst,
    devboxGolden,
    'GameCarry Ops canonical devbox golden changed.',
  );
  const devboxNegativeFirst = runMain('gamecarry.ops.test.DevboxNegativeMain');
  const devboxNegativeSecond = runMain('gamecarry.ops.test.DevboxNegativeMain');
  assert.equal(
    devboxNegativeSecond,
    devboxNegativeFirst,
    'Cold GameCarry Ops devbox negative-fixture output changed.',
  );
  const generationFirst = runMain('gamecarry.ops.test.GenerationCompileMain');
  const generationSecond = runMain('gamecarry.ops.test.GenerationCompileMain');
  assert.equal(
    generationSecond,
    generationFirst,
    'Cold GameCarry Ops generated artifacts changed.',
  );
  assert.equal(
    runMain('gamecarry.ops.test.GenerationCompileMain', { TZ: 'UTC' }),
    runMain('gamecarry.ops.test.GenerationCompileMain', {
      TZ: 'Pacific/Auckland',
    }),
    'Generated artifacts changed across time-zone environments.',
  );
  const generationGolden = JSON.stringify(
    JSON.parse(
      await readFile(
        path.join(
          projectRoot,
          'packages/gamecarry-ops-hx/test/generation-golden.json',
        ),
        'utf8',
      ),
    ),
  );
  assert.equal(
    generationFirst,
    generationGolden,
    'GameCarry Ops generation golden changed.',
  );
  const generationNegativeFirst = runMain(
    'gamecarry.ops.test.GenerationNegativeMain',
  );
  const generationNegativeSecond = runMain(
    'gamecarry.ops.test.GenerationNegativeMain',
  );
  assert.equal(
    generationNegativeSecond,
    generationNegativeFirst,
    'Cold GameCarry Ops generation negative-fixture output changed.',
  );
  const actionFirst = runMain('gamecarry.ops.test.ActionCompileMain');
  const actionSecond = runMain('gamecarry.ops.test.ActionCompileMain');
  assert.equal(
    actionSecond,
    actionFirst,
    'Cold GameCarry Ops action/evidence output changed.',
  );
  const actionNegativeFirst = runMain('gamecarry.ops.test.ActionNegativeMain');
  const actionNegativeSecond = runMain('gamecarry.ops.test.ActionNegativeMain');
  assert.equal(
    actionNegativeSecond,
    actionNegativeFirst,
    'Cold GameCarry Ops action/evidence negative fixtures changed.',
  );
  const nativePreview = JSON.parse(
    runMain('gamecarry.ops.test.GenerationPreviewDumpMain'),
  );
  const ansibleVersion = spawnSync('ansible-playbook', ['--version'], {
    encoding: 'utf8',
    env: environment,
  });
  if (ansibleVersion.error?.code !== 'ENOENT') {
    const previewRoot = await mkdtemp(
      path.join(tmpdir(), 'gamecarry-ansible-preview-'),
    );
    const previewPath = path.join(previewRoot, 'site.yml');
    const releasePath = path.join(previewRoot, 'release.zip');
    const releasesRoot = path.join(previewRoot, 'releases');
    const currentLink = path.join(previewRoot, 'current');
    const nginxTemplate = path.join(previewRoot, 'site.conf.j2');
    const nginxSitePath = path.join(previewRoot, 'site.conf');
    try {
      await mkdir(releasesRoot);
      await writeFile(previewPath, nativePreview.ansible, {
        encoding: 'utf8',
      });
      await writeFile(
        releasePath,
        Buffer.from(nativePreview.releaseBase64, 'base64'),
      );
      await writeFile(nginxTemplate, nativePreview.nginx, {
        encoding: 'utf8',
      });
      const ansibleSyntax = spawnSync(
        'ansible-playbook',
        ['--syntax-check', '-i', 'cafops_static_site,', previewPath],
        { encoding: 'utf8', env: environment },
      );
      assert.equal(
        ansibleSyntax.status,
        0,
        `Generated Ansible preview failed native syntax validation:\n${ansibleSyntax.stderr}`,
      );
      const ansibleCheck = spawnSync(
        'ansible-playbook',
        [
          '--check',
          '--diff',
          '-i',
          'cafops_static_site,',
          previewPath,
          '--extra-vars',
          JSON.stringify({
            ansible_become: false,
            ansible_connection: 'local',
            cafops_current_link: currentLink,
            cafops_nginx_site_path: nginxSitePath,
            cafops_nginx_template: nginxTemplate,
            cafops_release_archive: releasePath,
            cafops_release_digest: nativePreview.releaseDigest,
            cafops_release_root: path.join(
              releasesRoot,
              nativePreview.releaseDigest,
            ),
          }),
        ],
        { encoding: 'utf8', env: environment },
      );
      assert.equal(
        ansibleCheck.status,
        0,
        `Generated Ansible check/diff preview failed:\n${ansibleCheck.stdout}\n${ansibleCheck.stderr}`,
      );
      for (const forbiddenMutation of [currentLink, nginxSitePath]) {
        await assert.rejects(
          access(forbiddenMutation),
          `Ansible preview mutated ${forbiddenMutation}`,
        );
      }
    } finally {
      await rm(previewRoot, { force: true, recursive: true });
    }
  }
  const nginxVersion = spawnSync('nginx', ['-v'], {
    encoding: 'utf8',
    env: environment,
  });
  if (nginxVersion.error?.code !== 'ENOENT') {
    const previewRoot = await mkdtemp(
      path.join(tmpdir(), 'gamecarry-nginx-preview-'),
    );
    const releaseRoot = path.join(previewRoot, 'release');
    const sitePath = path.join(previewRoot, 'site.conf');
    const configPath = path.join(previewRoot, 'nginx.conf');
    try {
      await mkdir(releaseRoot);
      await writeFile(
        sitePath,
        nativePreview.nginx.replaceAll(
          '{{ cafops_release_root }}',
          releaseRoot,
        ),
        { encoding: 'utf8' },
      );
      await writeFile(
        configPath,
        [
          'error_log stderr;',
          `pid "${path.join(previewRoot, 'nginx.pid')}";`,
          'events {}',
          'http {',
          '  access_log off;',
          `  include "${sitePath}";`,
          '}',
          '',
        ].join('\n'),
        { encoding: 'utf8' },
      );
      const nginxSyntax = spawnSync(
        'nginx',
        ['-t', '-p', previewRoot, '-c', configPath],
        { encoding: 'utf8', env: environment },
      );
      assert.equal(
        nginxSyntax.status,
        0,
        `Generated nginx candidate failed native syntax validation:\n${nginxSyntax.stdout}\n${nginxSyntax.stderr}`,
      );
    } finally {
      await rm(previewRoot, { force: true, recursive: true });
    }
  }
  process.stdout.write(
    `Verified GameCarry Ops CML against Cafetera ${sourceLock.gitRevision}: ${first}; ${negativeFirst}; planning=${planningFirst}; ${planningNegativeFirst}; verification=${verificationFirst}; devbox=${devboxFirst}; ${devboxNegativeFirst}; generation=${generationFirst}; ${generationNegativeFirst}; actions=${actionFirst}; ${actionNegativeFirst}\n`,
  );
});
