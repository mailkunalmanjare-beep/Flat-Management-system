// Builds the Android app. Usage: node scripts/build-android.mjs <release|demo-owner|demo-tenant> [gradle options]
//   release = signed .aab for Google Play and .apk for a direct install; demo-* = an unsigned-for-Play test app with made-up data.
// Works in a copy with a short path (ROOMSONE_BUILD, default D:/dev/rn): Windows refuses the long file names of the native build.
import { execSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const [kind, ...extra] = process.argv.slice(2);
if (!['release', 'demo-owner', 'demo-tenant'].includes(kind)) throw new Error('usage: node scripts/build-android.mjs <release|demo-owner|demo-tenant>');
const app = path.resolve(import.meta.dirname, '..'), dir = process.env.ROOMSONE_BUILD ?? 'D:/dev/rn', demo = kind.startsWith('demo-') ? kind.slice(5) : '';
// robocopy: below 8 means it worked
if (spawnSync('robocopy', [app, dir, '/MIR', '/XD', path.join(app, 'android'), path.join(dir, 'android'), path.join(dir, '.expo'), '/NFL', '/NDL', '/NJH', '/NP', '/MT:16'], { stdio: 'inherit' }).status >= 8) throw new Error('copy failed');
const env = { ...process.env, EXPO_PUBLIC_APP: 'mobile', EXPO_PUBLIC_DEMO: demo, GRADLE_USER_HOME: process.env.GRADLE_USER_HOME ?? 'D:/dev/gradle', CI: '1', NODE_ENV: 'production' };
const run = (cmd, cwd) => execSync(cmd, { cwd, stdio: 'inherit', env });
run('npx expo prebuild -p android --clean --no-install', dir);
// EXPO_PUBLIC values are put in by Metro; without --reset-cache it would reuse the previous build's
fs.rmSync(path.join(dir, 'android/app/build/generated/assets'), { recursive: true, force: true });
fs.rmSync(path.join(process.env.TEMP ?? '/tmp', 'metro-cache'), { recursive: true, force: true });
run(`.\\gradlew.bat ${kind === 'release' ? ':app:bundleRelease ' : ''}:app:assembleRelease --no-daemon --console=plain ${extra.join(' ')}`, path.join(dir, 'android'));
const out = path.join(dir, 'android/app/build/outputs');
console.log(fs.readdirSync(out, { recursive: true }).filter((f) => /\.(aab|apk)$/.test(f)).map((f) => path.join(out, f)).join('\n'));
