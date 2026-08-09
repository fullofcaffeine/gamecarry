#!/usr/bin/env node

import { createHash } from 'node:crypto';
import { link, mkdir, open, unlink } from 'node:fs/promises';
import { basename, join } from 'node:path';

const RECEIPT_SCHEMA = 'gamecarry.cafops-bootstrap-receipt@1';
const NODE_VERSION = '22.22.0';
const SHA256 = /^[0-9a-f]{64}$/u;
const SAFE_TOKEN = /^[a-z0-9](?:[a-z0-9._-]{0,126}[a-z0-9])?$/u;

function fail(message) {
  process.stderr.write(`cafops bootstrap: ${message}\n`);
  process.exitCode = 1;
}

function requiredEnvironment(name, pattern = SAFE_TOKEN) {
  const value = process.env[name];
  if (value === undefined || !pattern.test(value)) {
    throw new Error(`${name} is missing or invalid`);
  }
  return value;
}

function canonicalReceipt(receipt) {
  return `${JSON.stringify(receipt, Object.keys(receipt).sort(), 2)}\n`;
}

async function writeExclusive(directory, filename, bytes) {
  await mkdir(directory, { mode: 0o700, recursive: true });
  const temporary = join(directory, `.${filename}.${process.pid}.candidate`);
  const target = join(directory, filename);
  const file = await open(temporary, 'wx', 0o600);
  try {
    await file.writeFile(bytes, 'utf8');
    await file.sync();
  } finally {
    await file.close();
  }
  try {
    await link(temporary, target);
  } finally {
    await unlink(temporary);
  }
}

async function setup() {
  if (process.versions.node !== NODE_VERSION) {
    throw new Error(
      `expected Node ${NODE_VERSION}, observed ${process.versions.node}`,
    );
  }

  const receiptDirectory = process.env.CAFOPS_BOOTSTRAP_RECEIPT_DIRECTORY;
  if (receiptDirectory === undefined || receiptDirectory.length === 0) {
    throw new Error('CAFOPS_BOOTSTRAP_RECEIPT_DIRECTORY is required');
  }

  const platform = requiredEnvironment('CAFOPS_BOOTSTRAP_PLATFORM');
  const architecture = requiredEnvironment('CAFOPS_BOOTSTRAP_ARCHITECTURE');
  const nodeArchiveSha256 = requiredEnvironment(
    'CAFOPS_BOOTSTRAP_NODE_ARCHIVE_SHA256',
    SHA256,
  );
  const nodeExecutableSha256 = requiredEnvironment(
    'CAFOPS_BOOTSTRAP_NODE_EXECUTABLE_SHA256',
    SHA256,
  );
  const bundleSha256 = requiredEnvironment(
    'CAFOPS_BOOTSTRAP_BUNDLE_SHA256',
    SHA256,
  );
  const signerFingerprint = requiredEnvironment(
    'CAFOPS_BOOTSTRAP_SIGNER_FINGERPRINT',
    /^[0-9A-F]{40}$/u,
  );
  const signedChecksumsSha256 = requiredEnvironment(
    'CAFOPS_BOOTSTRAP_SIGNED_CHECKSUMS_SHA256',
    SHA256,
  );
  const requestedStatus = requiredEnvironment('CAFOPS_BOOTSTRAP_STATUS');
  if (
    requestedStatus !== 'bootstrap-installed' &&
    requestedStatus !== 'already-converged'
  ) {
    throw new Error('CAFOPS_BOOTSTRAP_STATUS is not recognized');
  }
  const appliedAt = new Date().toISOString();
  const receiptBody = {
    architecture,
    appliedAt,
    bundleSha256: `sha256:${bundleSha256}`,
    nodeArchiveSha256: `sha256:${nodeArchiveSha256}`,
    nodeExecutableSha256: `sha256:${nodeExecutableSha256}`,
    nodeVersion: NODE_VERSION,
    platform,
    schema: RECEIPT_SCHEMA,
    signedChecksumsSha256: `sha256:${signedChecksumsSha256}`,
    signerFingerprint,
    status: requestedStatus,
  };
  const receiptId = createHash('sha256')
    .update(JSON.stringify(receiptBody, Object.keys(receiptBody).sort()))
    .digest('hex');
  const receipt = { ...receiptBody, receiptId: `sha256:${receiptId}` };
  const filename = `${appliedAt.replaceAll(/[^0-9A-Za-z]/gu, '-')}-${receiptId.slice(0, 16)}.json`;
  await writeExclusive(
    receiptDirectory,
    basename(filename),
    canonicalReceipt(receipt),
  );
  process.stdout.write(`${canonicalReceipt(receipt)}`);
}

const [command, section] = process.argv.slice(2);
if (command !== 'dev' || section !== 'setup') {
  fail('this stage-zero bundle supports only: dev setup');
} else {
  setup().catch((error) => {
    fail(error instanceof Error ? error.message : 'unknown bootstrap failure');
  });
}
