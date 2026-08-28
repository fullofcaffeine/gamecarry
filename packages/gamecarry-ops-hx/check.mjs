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
import { verificationSelectionsFromPackageScripts } from '../../tools/verification/ci-parity.mjs';
import {
  projectRoot,
  runChecked,
  sourceLock,
  withSelectedCafetera,
} from '../../tools/cafetera-contract/source.mjs';

await withSelectedCafetera(async (cafeteraRoot) => {
  const baseHaxeArgs = [
    '-lib',
    'tink_hxx',
    '-cp',
    path.join(cafeteraRoot, 'src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/actionflow/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/cml_authoring/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/cafops/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/agentspec/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/application_contract/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/application_profile/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/application_surface/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/craft_convention_profile/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/infra_profile/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/ops_intent/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/process_adapter_runtime/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/tool_plan/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/test_strategy/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/headless/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/generated_artifact_lineage/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/action_evidence/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/artifact_store/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/effect_policy/src'),
    '-cp',
    path.join(cafeteraRoot, 'modules/system/evidence_store/src'),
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
  const previewFirst = runMain('gamecarry.ops.test.PreviewCompileMain');
  const previewSecond = runMain('gamecarry.ops.test.PreviewCompileMain');
  assert.equal(
    previewSecond,
    previewFirst,
    'Cold GameCarry preview Action plan changed.',
  );
  const previewGolden = JSON.stringify(
    JSON.parse(
      await readFile(
        path.join(
          projectRoot,
          'packages/gamecarry-ops-hx/test/preview-golden.json',
        ),
        'utf8',
      ),
    ),
  );
  assert.equal(
    previewFirst,
    previewGolden,
    'GameCarry preview Action plan golden changed.',
  );
  const previewNegativeFirst = runMain(
    'gamecarry.ops.test.PreviewNegativeMain',
  );
  const previewNegativeSecond = runMain(
    'gamecarry.ops.test.PreviewNegativeMain',
  );
  assert.equal(
    previewNegativeSecond,
    previewNegativeFirst,
    'Cold GameCarry preview negative fixtures changed.',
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
