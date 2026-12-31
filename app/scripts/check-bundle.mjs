// Stops a build that holds a secret or the made-up data. Usage: node scripts/check-bundle.mjs <folder> [demo]
import fs from 'node:fs';
import path from 'node:path';

export function check(dir, demo = false) {
  const bad = [];
  const jwtRole = (t) => { try { return JSON.parse(Buffer.from(t.split('.')[1], 'base64url')).role; } catch { return null; } };
  for (const f of fs.readdirSync(dir, { recursive: true })) {
    const p = path.join(dir, f);
    if (/(^|[\\/])node_modules$/.test(f)) bad.push(`${f}: Vercel does not upload folders with this name`);
    if (!fs.statSync(p).isFile() || /\.(png|webp|ttf|jpg|ico)$/.test(p)) continue;
    const s = fs.readFileSync(p, 'latin1');
    if (/sb_secret_\w{8,}|sbp_[a-f0-9]{20,}|rzp_live_\w{8,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|sk-proj-\w{10,}|rnd_\w{20,}/.test(s)) bad.push(`${f}: looks like a secret key`);
    for (const t of s.match(/eyJ[\w-]{10,}\.eyJ[\w-]{10,}\.[\w-]+/g) ?? []) if (jwtRole(t) !== 'anon') bad.push(`${f}: holds a token`);
    if (!demo && s.includes('Shree Ganesh Residency')) bad.push(`${f}: holds the made-up data`);
  }
  if (bad.length) throw new Error(bad.join('\n'));
}
if (process.argv[1]?.endsWith('check-bundle.mjs')) { check(process.argv[2], process.argv[3] === 'demo'); console.log('no secrets found'); }
