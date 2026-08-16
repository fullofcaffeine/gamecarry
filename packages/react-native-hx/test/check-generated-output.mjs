import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const proof = await readFile(
  new URL('../src-gen/reactnativehx/test/BuildMain.tsx', import.meta.url),
  'utf8',
);

assert.match(
  proof,
  /import \{StyleSheet, View, Text, Pressable\} from "react-native"/,
);
assert.match(proof, /export function ProofScreen\(\): JSX\.Element/);
assert.match(
  proof,
  /const inspect: \(\(_event: import\('react-native'\)\.GestureResponderEvent\) => void\) = function/,
);
assert.match(proof, /accessibilityRole="header"/);
assert.match(proof, /accessibilityRole="button"/);
assert.doesNotMatch(proof, /\bany\b|\bDynamic\b|unsafeCast|gamecarry/i);

process.stdout.write('React Native Haxe imports and props are exact.\n');
