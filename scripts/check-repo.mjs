// Repo hygiene checks (no dependencies). Exits 1 with a list of problems.
import { readFileSync, readdirSync, existsSync, statSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';

const problems = [];
const walk = (d, out = []) => {
  for (const f of readdirSync(d)) {
    if (['.git', 'node_modules', 'apps'].includes(f)) continue;
    const p = join(d, f);
    statSync(p).isDirectory() ? walk(p, out) : out.push(p);
  }
  return out;
};

// 1. every GitHub Action is pinned to a full commit SHA
for (const f of readdirSync('.github/workflows')) {
  readFileSync(join('.github/workflows', f), 'utf8').split('\n').forEach((line, i) => {
    const m = line.match(/uses:\s*([^\s#]+)/);
    if (m && !m[1].startsWith('./') && !/@[0-9a-f]{40}$/.test(m[1])) problems.push(`${f}:${i + 1} action not pinned to a SHA: ${m[1]}`);
  });
}

// 2. relative markdown links resolve (docs/, READMEs)
for (const f of walk('.').filter((p) => p.endsWith('.md'))) {
  const text = readFileSync(f, 'utf8').replace(/```[\s\S]*?```/g, '');
  for (const m of text.matchAll(/\]\((?!https?:|mailto:|#)((?:[^()\s]|\([^()]*\))+)\)/g)) {
    const target = resolve(dirname(f), decodeURI(m[1].split('#')[0]));
    if (m[1].split('#')[0] && !existsSync(target)) problems.push(`${f}: broken link ${m[1]}`);
  }
}

// 3. the four submodules are declared
const gm = existsSync('.gitmodules') ? readFileSync('.gitmodules', 'utf8') : '';
for (const a of ['launcher', 'schedule', 'beverage', 'website']) if (!gm.includes(`path = apps/${a}`)) problems.push(`.gitmodules missing apps/${a}`);

// 4. no env files or data exports tracked
for (const f of walk('.')) if (/(^|[\\/])\.env(\.(?!example$).+)?$/.test(f) || /\.(xlsx|csv|pptx)$/i.test(f)) problems.push(`must not be committed: ${f}`);

if (problems.length) { console.error(problems.join('\n')); process.exit(1); }
console.log('repo checks ok');
