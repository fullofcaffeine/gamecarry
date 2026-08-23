import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  chmod,
  lstat,
  mkdir,
  mkdtemp,
  readFile,
  realpath,
  readdir,
  rm,
  symlink,
  writeFile,
} from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  runChecked,
  withSelectedCafetera,
} from '../../tools/cafetera-contract/source.mjs';

const appRoot = fileURLToPath(new URL('./', import.meta.url));
const projectRoot = path.resolve(appRoot, '../..');

function run(args, environment = process.env) {
  return spawnSync(
    process.execPath,
    [path.join(appRoot, 'dist/index.js'), ...args],
    {
      cwd: projectRoot,
      encoding: 'utf8',
      env: environment,
    },
  );
}

async function stateEntries(root) {
  return (await readdir(root, { recursive: true })).sort();
}

const build = spawnSync('pnpm', ['run', 'build'], {
  cwd: appRoot,
  encoding: 'utf8',
});
assert.equal(build.status, 0, `${build.stdout}\n${build.stderr}`);

const version = run(['version']);
assert.equal(version.status, 0, version.stderr);
const report = JSON.parse(version.stdout);
assert.equal(report.schema, 'gamecarry.cafops-version@1');
assert.match(report.implementationDigest, /^sha256:[0-9a-f]{64}$/u);
assert.match(report.cafeteriaRevision, /^[0-9a-f]{40}$/u);
assert.equal(JSON.stringify(report).includes(projectRoot), false);

const help = run(['--help']);
assert.equal(help.status, 0, help.stderr);
assert.match(help.stdout, /cafops dev plan/u);

const packageManagerHelp = run(['--', '--help']);
assert.equal(packageManagerHelp.status, 0, packageManagerHelp.stderr);
assert.equal(packageManagerHelp.stdout, help.stdout);

const unknown = run(['shell']);
assert.equal(unknown.status, 2);
assert.match(unknown.stderr, /unrecognized command/u);

const unsafeState = run(['dev', 'setup'], {
  ...process.env,
  CAFOPS_STATE_ROOT: '/etc/gamecarry-cafops',
  GAMECARRY_PROJECT_ROOT: projectRoot,
});
assert.equal(unsafeState.status, 1);
assert.match(unsafeState.stderr, /local setup state may need inspection/u);

const sourceDirectoryState = run(['dev', 'setup'], {
  ...process.env,
  CAFOPS_STATE_ROOT: path.join(projectRoot, 'apps'),
  GAMECARRY_PROJECT_ROOT: projectRoot,
});
assert.equal(sourceDirectoryState.status, 1);
assert.match(
  sourceDirectoryState.stderr,
  /local setup state may need inspection/u,
);
await assert.rejects(
  lstat(path.join(projectRoot, 'apps', 'bindings')),
  'a rejected source-directory state root created managed state',
);

const temporaryProjectParent = await mkdtemp(
  process.platform === 'darwin'
    ? '/private/tmp/gamecarry-cafops-project-overlap-'
    : path.join(os.tmpdir(), 'gamecarry-cafops-project-overlap-'),
);
try {
  const temporaryProject = path.join(temporaryProjectParent, 'project');
  await mkdir(path.join(temporaryProject, 'caf'), { recursive: true });
  await mkdir(path.join(temporaryProject, 'bootstrap'));
  await mkdir(path.join(temporaryProject, 'apps'));
  await writeFile(path.join(temporaryProject, 'package.json'), '{}\n');
  await writeFile(
    path.join(temporaryProject, 'caf', 'Workspace.hx'),
    'class Workspace {}\n',
  );
  await writeFile(
    path.join(temporaryProject, 'bootstrap', 'bootstrap.lock'),
    '{}\n',
  );

  for (const state of [
    path.join(temporaryProject, 'apps'),
    path.join(temporaryProject, 'apps', 'missing', 'state'),
    temporaryProjectParent,
  ]) {
    const overlap = run(['dev', 'setup'], {
      ...process.env,
      CAFOPS_STATE_ROOT: state,
      GAMECARRY_PROJECT_ROOT: temporaryProject,
    });
    assert.equal(
      overlap.status,
      1,
      `${state}\n${overlap.stdout}\n${overlap.stderr}`,
    );
    assert.match(overlap.stderr, /local setup state may need inspection/u);
  }

  assert.deepEqual(await stateEntries(path.join(temporaryProject, 'apps')), []);
  assert.equal(
    (await readdir(temporaryProjectParent)).includes('bindings'),
    false,
  );

  const admittedProjectState = path.join(
    temporaryProject,
    '.caf',
    'test-state',
  );
  const projectStateSetup = run(['dev', 'setup'], {
    ...process.env,
    CAFOPS_STATE_ROOT: admittedProjectState,
    GAMECARRY_PROJECT_ROOT: temporaryProject,
  });
  assert.equal(projectStateSetup.status, 0, projectStateSetup.stderr);
  assert.equal(
    (await lstat(path.join(admittedProjectState, 'bindings'))).isDirectory(),
    true,
  );

  if (
    process.platform === 'darwin' &&
    temporaryProject.startsWith('/private/tmp/')
  ) {
    const aliasedState = temporaryProject.replace(
      /^\/private\/tmp\//u,
      '/tmp/',
    );
    const aliasOverlap = run(['dev', 'setup'], {
      ...process.env,
      CAFOPS_STATE_ROOT: path.join(aliasedState, 'apps'),
      GAMECARRY_PROJECT_ROOT: temporaryProject,
    });
    assert.equal(aliasOverlap.status, 1, aliasOverlap.stderr);
    assert.match(aliasOverlap.stderr, /local setup state may need inspection/u);
  }
} finally {
  await rm(temporaryProjectParent, { force: true, recursive: true });
}

const linkedAncestorParent = await mkdtemp(
  path.join(os.tmpdir(), 'gamecarry-cafops-linked-ancestor-'),
);
try {
  const outside = path.join(linkedAncestorParent, 'outside');
  const linkedParent = path.join(linkedAncestorParent, 'linked-parent');
  await mkdir(outside);
  await symlink(outside, linkedParent);
  const linkedAncestorSetup = run(['dev', 'setup'], {
    ...process.env,
    CAFOPS_STATE_ROOT: path.join(linkedParent, 'state'),
    GAMECARRY_PROJECT_ROOT: projectRoot,
  });
  assert.equal(linkedAncestorSetup.status, 1);
  assert.match(
    linkedAncestorSetup.stderr,
    /local setup state may need inspection/u,
  );
  assert.deepEqual(await stateEntries(outside), []);
} finally {
  await rm(linkedAncestorParent, { force: true, recursive: true });
}

const linkedStateParent = await mkdtemp(
  path.join(os.tmpdir(), 'gamecarry-cafops-linked-state-'),
);
try {
  const outside = path.join(linkedStateParent, 'outside');
  const linkedState = path.join(linkedStateParent, 'state');
  await mkdir(outside);
  await symlink(outside, linkedState);
  const linkedStateSetup = run(['dev', 'setup'], {
    ...process.env,
    CAFOPS_STATE_ROOT: linkedState,
    GAMECARRY_PROJECT_ROOT: projectRoot,
  });
  assert.equal(linkedStateSetup.status, 1);
  assert.match(
    linkedStateSetup.stderr,
    /local setup state may need inspection/u,
  );
  assert.deepEqual(await stateEntries(outside), []);
} finally {
  await rm(linkedStateParent, { force: true, recursive: true });
}

const linkedBindingsParent = await mkdtemp(
  path.join(os.tmpdir(), 'gamecarry-cafops-linked-bindings-'),
);
try {
  const state = path.join(linkedBindingsParent, 'state');
  const outside = path.join(linkedBindingsParent, 'outside');
  await mkdir(state);
  await mkdir(outside);
  await symlink(outside, path.join(state, 'bindings'));
  const linkedBindingsSetup = run(['dev', 'setup'], {
    ...process.env,
    CAFOPS_STATE_ROOT: state,
    GAMECARRY_PROJECT_ROOT: projectRoot,
  });
  assert.equal(linkedBindingsSetup.status, 1);
  assert.match(
    linkedBindingsSetup.stderr,
    /local setup state may need inspection/u,
  );
  assert.deepEqual(await stateEntries(outside), []);
} finally {
  await rm(linkedBindingsParent, { force: true, recursive: true });
}

const stateRoot = await mkdtemp(
  path.join(os.tmpdir(), 'gamecarry-cafops-test-'),
);
try {
  const environment = {
    ...process.env,
    CAFOPS_STATE_ROOT: stateRoot,
    GAMECARRY_PROJECT_ROOT: projectRoot,
  };

  const missingBinding = run(['dev', 'plan'], environment);
  assert.equal(missingBinding.status, 1);
  assert.match(
    missingBinding.stderr,
    /failed closed; no effect was attempted/u,
  );
  assert.deepEqual(await stateEntries(stateRoot), []);

  const firstSetup = run(['dev', 'setup'], environment);
  assert.equal(firstSetup.status, 0, firstSetup.stderr);
  const firstSetupReport = JSON.parse(firstSetup.stdout);
  assert.equal(firstSetupReport.schema, 'gamecarry.cafops-devbox-setup@1');
  assert.equal(firstSetupReport.status, 'binding-created');
  assert.match(firstSetupReport.target, /^caf:gamecarry:devbox-target:/u);
  assert.match(firstSetupReport.targetFingerprint, /^sha256:[0-9a-f]{64}$/u);
  assert.equal(firstSetup.stdout.includes(projectRoot), false);
  assert.equal(firstSetup.stdout.includes(stateRoot), false);

  const bindingPath = path.join(stateRoot, 'bindings', 'devbox-target.json');
  const firstBinding = await readFile(bindingPath, 'utf8');
  const firstState = await stateEntries(stateRoot);

  const secondSetup = run(['dev', 'setup'], environment);
  assert.equal(secondSetup.status, 0, secondSetup.stderr);
  const secondSetupReport = JSON.parse(secondSetup.stdout);
  assert.equal(secondSetupReport.status, 'already-configured');
  assert.equal(secondSetupReport.target, firstSetupReport.target);
  assert.equal(
    secondSetupReport.targetFingerprint,
    firstSetupReport.targetFingerprint,
  );
  assert.equal(await readFile(bindingPath, 'utf8'), firstBinding);
  assert.deepEqual(await stateEntries(stateRoot), firstState);

  const beforePlan = await stateEntries(stateRoot);

  const impostorRoot = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-cafops-impostor-tools-'),
  );
  try {
    const marker = path.join(impostorRoot, 'executed');
    for (const name of ['git', 'haxe', 'pnpm']) {
      const executable = path.join(impostorRoot, name);
      await writeFile(
        executable,
        `#!/bin/sh\nprintf '%s\\n' '${name}' >> '${marker}'\nprintf '22.22.0\\n'\n`,
      );
      await chmod(executable, 0o700);
    }
    const impostorPlan = run(['dev', 'plan'], {
      ...environment,
      PATH: impostorRoot,
    });
    assert.equal(impostorPlan.status, 0, impostorPlan.stderr);
    const impostorReport = JSON.parse(impostorPlan.stdout);
    for (const fact of impostorReport.toolFacts) {
      if (!fact.requirementRef.endsWith(':node')) {
        assert.equal(fact.sourceDigest, null);
      }
    }
    await assert.rejects(
      lstat(marker),
      'read-only planning executed an unadmitted tool',
    );
  } finally {
    await rm(impostorRoot, { force: true, recursive: true });
  }

  const plan = run(['dev', 'plan'], environment);
  assert.equal(plan.status, 0, plan.stderr);
  const planReport = JSON.parse(plan.stdout);
  assert.equal(planReport.schema, 'gamecarry.cafops-devbox-plan-report@1');
  assert.equal(planReport.status, 'blocked');
  assert.equal(planReport.planDecision, 'blocked');
  assert.equal(planReport.approvalRequired, false);
  assert.equal(planReport.changePlanDigest, null);
  assert.deepEqual(planReport.effects, []);
  assert.match(planReport.inspectionDigest, /^sha256:[0-9a-f]{64}$/u);
  assert.match(planReport.stableStateDigest, /^sha256:[0-9a-f]{64}$/u);
  assert.equal(plan.stdout.includes(projectRoot), false);
  assert.equal(plan.stdout.includes(stateRoot), false);
  assert.deepEqual(await stateEntries(stateRoot), beforePlan);

  const inspection = run(['dev', 'inspect'], environment);
  assert.equal(inspection.status, 0, inspection.stderr);
  assert.equal(JSON.parse(inspection.stdout).status, 'observed');
  assert.deepEqual(await stateEntries(stateRoot), beforePlan);

  const verification = run(['dev', 'verify'], environment);
  const verificationReport = JSON.parse(verification.stdout);
  assert.ok([0, 1].includes(verification.status));
  assert.equal(
    verificationReport.status,
    verification.status === 0 ? 'converged' : 'not-converged',
  );
  assert.deepEqual(await stateEntries(stateRoot), beforePlan);

  const unavailableApply = run(['dev', 'apply'], environment);
  assert.equal(unavailableApply.status, 2);
  assert.match(unavailableApply.stderr, /unrecognized command/u);
  assert.deepEqual(await stateEntries(stateRoot), beforePlan);
} finally {
  await rm(stateRoot, { force: true, recursive: true });
}

await withSelectedCafetera(async (cafeteraRoot) => {
  const proofCandidate = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-cafops-action-store-'),
  );
  const proofRoot = await realpath(proofCandidate);
  const generatedRoot = path.join(proofRoot, 'src-gen');
  const outputRoot = path.join(proofRoot, 'dist');
  const tsconfigPath = path.join(proofRoot, 'tsconfig.json');
  try {
    await mkdir(generatedRoot);
    await writeFile(
      path.join(proofRoot, 'package.json'),
      '{"private":true,"type":"module"}\n',
      'utf8',
    );
    runChecked('haxe', [
      '-lib',
      'genes-ts',
      '-lib',
      'hxnodejs',
      '-cp',
      path.join(cafeteraRoot, 'src'),
      '-cp',
      path.join(cafeteraRoot, 'modules/system/cafops/src'),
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
      path.join(projectRoot, 'packages/cloud-auth-hx/src'),
      '-cp',
      path.join(projectRoot, 'packages/gamecarry-ops-hx/src'),
      '-cp',
      path.join(projectRoot, 'packages/gamecarry-ops-hx/test'),
      '-cp',
      path.join(appRoot, 'src'),
      '-cp',
      path.join(appRoot, 'test'),
      '--main',
      'gamecarry.ops.cli.test.ActionRunStoreMain',
      '--macro',
      'nullSafety("caf", Strict)',
      '--macro',
      'nullSafety("gamecarry", Strict)',
      '-js',
      path.join(generatedRoot, 'index.ts'),
      '-D',
      'genes.ts',
      '-debug',
    ]);
    await writeFile(
      tsconfigPath,
      `${JSON.stringify(
        {
          compilerOptions: {
            target: 'ES2022',
            module: 'NodeNext',
            moduleResolution: 'NodeNext',
            types: ['node'],
            typeRoots: [path.join(projectRoot, 'node_modules/@types')],
            strict: true,
            declaration: true,
            sourceMap: true,
            rootDir: generatedRoot,
            outDir: outputRoot,
            verbatimModuleSyntax: true,
            skipLibCheck: false,
            noUncheckedIndexedAccess: true,
            exactOptionalPropertyTypes: true,
          },
          include: [path.join(generatedRoot, '**/*.ts')],
        },
        null,
        2,
      )}\n`,
      'utf8',
    );
    runChecked('pnpm', ['exec', 'tsc', '-p', tsconfigPath]);

    const runRoot = path.join(proofRoot, 'state');
    await mkdir(runRoot);
    const proof = spawnSync(
      process.execPath,
      [path.join(outputRoot, 'index.js'), runRoot],
      { cwd: projectRoot, encoding: 'utf8' },
    );
    assert.equal(proof.status, 0, `${proof.stdout}\n${proof.stderr}`);
    assert.deepEqual(JSON.parse(proof.stdout), {
      claim: 'new-attempt',
      interruptedRetry: 'recovery-required',
      terminalRetry: 'already-terminal',
      eventCount: 1,
      artifactCount: 1,
    });
    const records = await stateEntries(runRoot);
    assert.ok(records.some((entry) => entry.endsWith('/claim.json')));
    assert.ok(records.some((entry) => entry.endsWith('/event-00000001.json')));
    assert.ok(records.some((entry) => entry.endsWith('/terminal.json')));
    for (const relative of records) {
      const absolute = path.join(runRoot, relative);
      const metadata = await lstat(absolute);
      assert.equal(metadata.isSymbolicLink(), false);
      if (metadata.isFile()) assert.equal(metadata.nlink, 1);
    }

    const linkedState = path.join(proofRoot, 'linked-state');
    const outside = path.join(proofRoot, 'outside');
    await mkdir(linkedState);
    await mkdir(outside);
    await symlink(outside, path.join(linkedState, 'runs'));
    const linkedProof = spawnSync(
      process.execPath,
      [path.join(outputRoot, 'index.js'), linkedState],
      { cwd: projectRoot, encoding: 'utf8' },
    );
    assert.notEqual(linkedProof.status, 0);
    assert.deepEqual(await stateEntries(outside), []);
  } finally {
    await rm(proofRoot, { force: true, recursive: true });
  }
});

await withSelectedCafetera(async (cafeteraRoot) => {
  const proofRoot = await mkdtemp(
    path.join(os.tmpdir(), 'gamecarry-cafops-native-preview-compile-'),
  );
  const output = path.join(proofRoot, 'preview-runner.js');
  try {
    const classPaths = [
      path.join(cafeteraRoot, 'src'),
      path.join(cafeteraRoot, 'modules/system/action_evidence/src'),
      path.join(cafeteraRoot, 'modules/system/actionflow/src'),
      path.join(cafeteraRoot, 'modules/system/artifact_store/src'),
      path.join(cafeteraRoot, 'modules/system/cafops/src'),
      path.join(cafeteraRoot, 'modules/system/cafops/native-src'),
      path.join(cafeteraRoot, 'modules/system/cml_authoring/src'),
      path.join(cafeteraRoot, 'modules/system/effect_policy/src'),
      path.join(cafeteraRoot, 'modules/system/evidence_store/src'),
      path.join(cafeteraRoot, 'modules/system/generated_artifact_lineage/src'),
      path.join(cafeteraRoot, 'modules/system/infra_profile/src'),
      path.join(cafeteraRoot, 'modules/system/ops_intent/src'),
      path.join(cafeteraRoot, 'modules/system/process_adapter_runtime/src'),
      path.join(
        cafeteraRoot,
        'modules/system/process_adapter_runtime/native-src',
      ),
      path.join(cafeteraRoot, 'modules/system/tool_plan/src'),
      projectRoot,
      path.join(projectRoot, 'packages/gamecarry-ops-hx/src'),
      path.join(projectRoot, 'packages/gamecarry-ops-hx/test'),
      path.join(appRoot, 'src'),
      path.join(appRoot, 'test'),
    ];
    const arguments_ = ['-lib', 'hxnodejs', '-lib', 'tink_hxx'];
    for (const classPath of classPaths) arguments_.push('-cp', classPath);
    arguments_.push(
      '--main',
      'gamecarry.ops.cli.test.PreviewRunnerMain',
      '--macro',
      'nullSafety("caf", Strict)',
      '--macro',
      'nullSafety("gamecarry", Strict)',
      '-D',
      `gamecarry.ops.implementation_digest=${report.implementationDigest}`,
      '-D',
      `gamecarry.ops.cafetera_revision=${report.cafeteriaRevision}`,
      '-js',
      output,
    );
    runChecked('haxe', arguments_);
    runChecked(process.execPath, ['--check', output]);
  } finally {
    await rm(proofRoot, { force: true, recursive: true });
  }
});

async function generatedProductSources(root) {
  const files = [];
  for (const entry of await readdir(root, { withFileTypes: true })) {
    const absolute = path.join(root, entry.name);
    if (entry.isDirectory()) {
      files.push(...(await generatedProductSources(absolute)));
    } else if (entry.isFile() && entry.name.endsWith('.ts')) {
      files.push(absolute);
    }
  }
  return files;
}

const generatedFiles = [
  path.join(appRoot, 'src-gen/index.ts'),
  ...(await generatedProductSources(path.join(appRoot, 'src-gen/gamecarry'))),
];
for (const generatedFile of generatedFiles) {
  const generated = await readFile(generatedFile, 'utf8');
  assert.doesNotMatch(generated, /\bany\b/u);
  assert.equal(generated.includes('@ts-nocheck'), false);
  assert.equal(generated.includes(projectRoot), false);
}

process.stdout.write(
  `Verified Haxe cafops composition root: ${report.implementationDigest}; closed-command-boundary; preview-only-devbox\n`,
);
