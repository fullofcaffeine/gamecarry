import path from 'node:path';

function sourceModules(delta) {
  return [...delta.created, ...delta.updated, ...delta.deleted].filter((file) =>
    /\.[cm]?[jt]sx?$/u.test(file),
  );
}

export function chooseViteUpdate(accepted, generatedPrefix = '') {
  const modules = sourceModules(accepted.files);
  const structuralChange =
    accepted.files.created.length > 0 || accepted.files.deleted.length > 0;
  if (!accepted.entryChanged && !structuralChange && modules.length === 0) {
    return { kind: 'none' };
  }
  if (
    accepted.entryChanged ||
    structuralChange ||
    modules.length !== 1 ||
    !modules[0].endsWith('.tsx')
  ) {
    return { kind: 'full-reload' };
  }
  const relative =
    generatedPrefix === ''
      ? modules[0]
      : path.posix.relative(generatedPrefix, modules[0]);
  return { kind: 'react-update', path: `/src-gen/${relative}` };
}

export function notifyVite(server, accepted, projectRoot, generatedPrefix) {
  const decision = chooseViteUpdate(accepted, generatedPrefix);
  if (decision.kind === 'none') return decision;
  if (decision.kind === 'full-reload') {
    server.ws.send({ type: 'full-reload', path: '*' });
    return decision;
  }

  const absolutePath = path.resolve(
    projectRoot,
    generatedPrefix,
    decision.path.slice('/src-gen/'.length),
  );
  const modules = server.moduleGraph.getModulesByFile(absolutePath);
  if (modules === undefined || modules.size === 0) {
    server.ws.send({ type: 'full-reload', path: '*' });
    return { kind: 'full-reload' };
  }
  const timestamp = Date.now();
  const updates = [];
  for (const module of modules) {
    server.moduleGraph.invalidateModule(module);
    updates.push({
      type: 'js-update',
      path: module.url,
      acceptedPath: module.url,
      timestamp,
    });
  }
  server.ws.send({
    type: 'update',
    updates,
  });
  return decision;
}
