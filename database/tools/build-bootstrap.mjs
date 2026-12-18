// Usage: node build-bootstrap.mjs [--no-demo] [--out <file>]
// Concatenates snapshot/*.sql, migrations/<timestamp>_*.sql (not .rollback) and seed/*.sql into ONE file, database/build/sophra-bootstrap.sql,
// that can be pasted into the Supabase SQL editor or fed to psql. No dependencies, no network.
// Order is the numeric file-name prefix, so the build and CI always run the same sequence.
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const args = process.argv.slice(2);
const noDemo = args.includes('--no-demo');
const outIdx = args.indexOf('--out');
const out = outIdx >= 0 ? args[outIdx + 1] : join(root, 'build', 'sophra-bootstrap.sql');

const list = (dir) => readdirSync(join(root, dir)).filter((f) => /^\d+.*\.sql$/.test(f)).sort();
const migrations = readdirSync(join(root, 'migrations')).filter((f) => /^\d{14}_.+\.sql$/.test(f) && !f.endsWith('.rollback.sql')).sort();
const parts = [
  ...list('snapshot').map((f) => ['snapshot', f]),
  ...migrations.map((f) => ['migrations', f]),
  ...list('seed').filter((f) => !(noDemo && f.includes('demo'))).map((f) => ['seed', f]),
];

const body = parts
  .map(([d, f]) => `\n-- ==================== ${d}/${f} ====================\n${readFileSync(join(root, d, f), 'utf8').replace(/\r\n/g, '\n')}`)
  .join('\n');

mkdirSync(dirname(out), { recursive: true });
writeFileSync(out, `-- Sophra bootstrap, built ${new Date().toISOString()}. Empty database only.\nbegin;\n${body}\ncommit;\n`);
console.log(`wrote ${out} (${parts.length} files${noDemo ? ', no demo data' : ''})`);
