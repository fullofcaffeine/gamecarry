import path from 'node:path';
import ts from 'typescript';

function cancelled(signal) {
  if (signal.aborted) throw signal.reason ?? new Error('validation cancelled');
}

function portable(value) {
  return value.split(path.sep).join('/');
}

function formatDiagnostic(diagnostic, projectRoot) {
  const message = ts.flattenDiagnosticMessageText(diagnostic.messageText, '\n');
  if (diagnostic.file === undefined || diagnostic.start === undefined) {
    return { code: diagnostic.code, message };
  }

  const position = diagnostic.file.getLineAndCharacterOfPosition(
    diagnostic.start,
  );
  return {
    code: diagnostic.code,
    message,
    path: portable(path.relative(projectRoot, diagnostic.file.fileName)),
    line: position.line + 1,
    column: position.character + 1,
  };
}

/**
 * Checks a private Genes candidate as if it already lived at its public paths.
 * TypeScript can resolve normal dependencies, but it cannot fall back to an
 * older generated file in `src-gen` when the candidate does not contain it.
 */
export function validateTypeScriptCandidate({
  tree,
  projectRoot,
  tsconfigPath,
  presentationOutputRoot = tree.logicalOutputRoot,
  signal,
}) {
  cancelled(signal);

  const configFile = ts.readConfigFile(tsconfigPath, ts.sys.readFile);
  if (configFile.error !== undefined) {
    return {
      ok: false,
      diagnostic: {
        code: 'TSCONFIG_INVALID',
        message: ts.flattenDiagnosticMessageText(
          configFile.error.messageText,
          '\n',
        ),
      },
    };
  }

  const parsed = ts.parseJsonConfigFileContent(
    configFile.config,
    ts.sys,
    path.dirname(tsconfigPath),
    undefined,
    tsconfigPath,
  );
  if (parsed.errors.length > 0) {
    return {
      ok: false,
      diagnostic: {
        code: 'TSCONFIG_INVALID',
        message: parsed.errors
          .map((entry) =>
            ts.flattenDiagnosticMessageText(entry.messageText, '\n'),
          )
          .join('\n'),
      },
    };
  }

  const generatedRoot = path.resolve(projectRoot, presentationOutputRoot);
  const candidateLogicalRoot = path.resolve(
    projectRoot,
    tree.logicalOutputRoot,
  );
  const candidates = new Map(
    tree.files.map((file) => [
      path.resolve(
        generatedRoot,
        path.relative(
          candidateLogicalRoot,
          path.resolve(projectRoot, file.logicalPath),
        ),
      ),
      file.physicalPath,
    ]),
  );
  const roots = [...candidates.keys()].filter((file) =>
    /\.[cm]?tsx?$/u.test(file),
  );
  const host = ts.createCompilerHost(parsed.options, true);
  const originalFileExists = host.fileExists.bind(host);
  const originalReadFile = host.readFile.bind(host);
  const originalRealpath = host.realpath?.bind(host);

  function candidatePath(fileName) {
    return candidates.get(path.resolve(fileName));
  }

  host.fileExists = (fileName) => {
    cancelled(signal);
    const resolved = path.resolve(fileName);
    if (candidates.has(resolved)) return true;
    if (
      resolved === generatedRoot ||
      resolved.startsWith(`${generatedRoot}${path.sep}`)
    ) {
      return false;
    }
    return originalFileExists(fileName);
  };
  host.readFile = (fileName) => {
    cancelled(signal);
    const physical = candidatePath(fileName);
    if (physical !== undefined) return ts.sys.readFile(physical);
    const resolved = path.resolve(fileName);
    if (
      resolved === generatedRoot ||
      resolved.startsWith(`${generatedRoot}${path.sep}`)
    ) {
      return undefined;
    }
    return originalReadFile(fileName);
  };
  host.realpath = (fileName) => {
    const resolved = path.resolve(fileName);
    if (candidates.has(resolved)) return resolved;
    return originalRealpath?.(fileName) ?? resolved;
  };

  const program = ts.createProgram({
    rootNames: roots,
    options: parsed.options,
    host,
  });
  cancelled(signal);
  const diagnostics = ts.getPreEmitDiagnostics(program);
  cancelled(signal);
  if (diagnostics.length === 0) return { ok: true };

  return {
    ok: false,
    diagnostic: {
      code: 'STRICT_TYPESCRIPT_REJECTED',
      message: 'Strict TypeScript rejected the generated candidate.',
      errors: diagnostics.map((entry) => formatDiagnostic(entry, projectRoot)),
    },
  };
}
