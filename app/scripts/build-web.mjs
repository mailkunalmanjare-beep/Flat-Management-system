// Builds one website. Usage: node scripts/build-web.mjs <owner|tenant|ops> <output folder> [demo]
// `demo` fills it with made-up data: only for looking at it on this computer.
import { execSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { check } from './check-bundle.mjs';

const [site, out, demo] = process.argv.slice(2);
const SITES = {
  owner: { title: 'FlatDesk', description: 'Flats, tenants, rent and maintenance bills for flat owners.', robots: 'index, follow' },
  tenant: { title: 'FlatDesk', description: 'Your flat: bills, payments, complaints and notices.', robots: 'index, follow' },
  ops: { title: 'FlatDesk Ops', description: 'FlatDesk operator console.', robots: 'noindex, nofollow' },
};
if (!SITES[site] || !out) throw new Error('usage: node scripts/build-web.mjs <owner|tenant|ops> <output folder> [demo]');
const app = path.resolve(import.meta.dirname, '..');
execSync(`npx expo export -p web --output-dir "${out}" --clear`, { cwd: app, stdio: 'inherit', env: { ...process.env, EXPO_PUBLIC_APP: site, EXPO_PUBLIC_DEMO: demo ? site : '' } });
// Vercel never uploads a folder called node_modules
if (fs.existsSync(path.join(out, 'assets/node_modules'))) fs.renameSync(path.join(out, 'assets/node_modules'), path.join(out, 'assets/packages'));
const js = path.join(out, '_expo/static/js/web');
for (const f of fs.readdirSync(js)) fs.writeFileSync(path.join(js, f), fs.readFileSync(path.join(js, f), 'utf8').replaceAll('assets/node_modules/', 'assets/packages/'));
for (const f of ['index.html', 'manifest.json']) {
  const p = path.join(out, f);
  fs.writeFileSync(p, fs.readFileSync(p, 'utf8').replace(/\{\{(\w+)\}\}/g, (_, k) => SITES[site][k]));
}
// Google Play links to this page; it must stay at the same address
if (site === 'tenant') fs.copyFileSync(path.join(app, 'assets/privacy.html'), path.join(out, 'privacy.html'));
check(out, !!demo);
console.log(`${site} website ready in ${out}`);
