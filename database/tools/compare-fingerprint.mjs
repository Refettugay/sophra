// Usage: node compare-fingerprint.mjs <expected.json> <actual.json>
// Prints every key that differs and exits 1 if any do. No dependencies.
import { readFileSync } from 'node:fs';

const [expectedPath, actualPath] = process.argv.slice(2);
if (!expectedPath || !actualPath) {
  console.error('usage: node compare-fingerprint.mjs <expected.json> <actual.json>');
  process.exit(2);
}
const read = (p) => JSON.parse(readFileSync(p, 'utf8'));
const expected = read(expectedPath);
const actual = read(actualPath);

const keys = [...new Set([...Object.keys(expected), ...Object.keys(actual)])].sort();
const bad = keys.filter((k) => JSON.stringify(expected[k]) !== JSON.stringify(actual[k]));

for (const k of keys) {
  const ok = !bad.includes(k);
  console.log(`${ok ? 'ok  ' : 'DIFF'} ${k}${ok ? '' : `\n       expected: ${JSON.stringify(expected[k])}\n       actual:   ${JSON.stringify(actual[k])}`}`);
}
if (bad.length) {
  console.error(`\n${bad.length} fingerprint key(s) differ. The bootstrap no longer matches database/fingerprint.json.`);
  process.exit(1);
}
console.log('\nschema fingerprint matches');
