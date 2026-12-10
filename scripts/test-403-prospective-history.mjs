// Dedicated test entry point; does not invoke the existing prepare-403 tests.
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

if (process.argv.includes('--ci-only') && process.env.GITHUB_ACTIONS !== 'true') {
  console.info('Prospective-history suite is part of GitHub CI; run pnpm audit:prospective-history:test locally.');
  process.exit(0);
}

const root = fileURLToPath(new URL('../', import.meta.url));
const launcher = process.platform === 'win32' ? 'py' : 'python3';
const prefix = process.platform === 'win32' ? ['-3'] : [];
const result = spawnSync(launcher, [
  ...prefix, '-B', '-m', 'unittest', 'discover', '-s', 'scripts',
  '-p', 'test_resolve_403_prospective_history.py', '-v',
], { cwd: root, stdio: 'inherit' });
if (result.error) {
  console.error('Python 3.11+ and Git are required for the prospective history test:', result.error.message);
}
process.exitCode = result.status ?? 1;
