import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const frozen = '9f19a957da2f4be0f6e72251837c27624c669614';
const repo = 'crgasparoto-br/training-system';
const branch = 'diagnostics/issue-559-prisma-owner-ci';
const schema = 'apps/api/prisma/schema.prisma';
const migrations = 'apps/api/prisma/migrations';
const output = 'artifacts/issue-559-reference';
const frozenRoleUniverse = 'b46e853b13482cbbc28a8287778b40ed790f3d3728064deac888ad179b8fdd97';
const sha40 = /^[0-9a-f]{40}$/;
const sha64 = /^[0-9a-f]{64}$/;
const digest = b => createHash('sha256').update(b).digest('hex');
const need = (ok, label) => { if (!ok) throw Error(label); };
const json = x => JSON.stringify(x, null, 2) + '\n';
const canonical = x => Array.isArray(x) ? x.map(canonical) :
  x && typeof x === 'object' ? Object.fromEntries(Object.keys(x).sort().map(k => [k,canonical(x[k])])) : x;

function command(bin, args, label, input) {
  const r = spawnSync(bin, args, { input, timeout: 120000, maxBuffer: 24 * 1024 * 1024 });
  need(r.status === 0 && !r.error, label);
  return r.stdout;
}

export function validateIdentity(e) {
  need(e.GITHUB_ACTIONS === 'true' && e.RUNNER_ENVIRONMENT === 'github-hosted' &&
    e.GITHUB_EVENT_NAME === 'pull_request' && e.GITHUB_REPOSITORY === repo &&
    e.GITHUB_HEAD_REF === branch && e.GITHUB_BASE_REF === 'develop' &&
    e.ISSUE559_PR_NUMBER === '604' && e.GITHUB_REF === 'refs/pull/604/merge', 'runner-identity');
  need(sha40.test(e.ISSUE559_HEAD ?? '') && sha40.test(e.GITHUB_SHA ?? '') &&
    sha40.test(e.GITHUB_WORKFLOW_SHA ?? '') && /^[0-9]+$/.test(e.GITHUB_RUN_ID ?? '') &&
    /^[0-9]+$/.test(e.GITHUB_RUN_ATTEMPT ?? '') &&
    sha64.test(e.CI_POSTGRES_CONTAINER_ID ?? ''), 'runner-metadata');
  need(e.ISSUE559_BASE === frozen && e.ISSUE559_VERIFIED_PREVIEW === e.GITHUB_SHA &&
    e.ISSUE559_PREVIEW_BASE === frozen && e.ISSUE559_PREVIEW_HEAD === e.ISSUE559_HEAD, 'exact-preview');
}

export function verifyLedger(catalog, inventory) {
  const d = catalog.identity;
  need(d?.database === 'training_system_test' && d.current === 'postgres' &&
    d.session === 'postgres' && d.owner === 'postgres' && d.superuser === true &&
    d.readOnly === true && Number.isInteger(d.serverVersion) && d.serverVersion >= 160000 &&
    d.serverVersion < 170000, 'reference-db');
  need(Array.isArray(catalog.ledger) && catalog.ledger.length === inventory.length &&
    inventory.length === 191, 'ledger-count');
  for (const [i,w] of inventory.entries()) {
    const x = catalog.ledger[i];
    need(x?.name === w.name && x.checksum === w.sha256 && x.appliedSteps === 1 &&
      x.rolledBackAt === null && Number.isFinite(Date.parse(x.startedAt)) &&
      Number.isFinite(Date.parse(x.finishedAt)) &&
      Date.parse(x.finishedAt) >= Date.parse(x.startedAt), 'ledger-entry');
  }
  need(digest(JSON.stringify(canonical({roles:catalog.roles,memberships:catalog.memberships}))) === frozenRoleUniverse,
    'reference-role-universe-residual-or-drift');
  need(Array.isArray(catalog.appTableCountRlsActive) && catalog.appTableCountRlsActive.length === 0,
    'reference-count-visibility');
  const tables = catalog.relationAcl?.filter(r => ['r','p'].includes(r.kind) &&
    !(r.schema === 'public' && r.name === '_prisma_migrations')).map(r => r.schema + '.' + r.name).sort();
  const census = catalog.appTableRowCounts;
  need(tables?.length === 137 && new Set(tables).size === 137 && census &&
    JSON.stringify(Object.keys(census).sort()) === JSON.stringify(tables) &&
    Object.values(census).every(x => Number.isSafeInteger(x) && x >= 0), 'reference-row-count-shape');
  const expected = new Set(['GUEDES_ADULT', 'GUEDES_1991_ADULT_YOUNG', 'SLAUGHTER']);
  need(Array.isArray(catalog.sourceGlobalProtocols) && catalog.sourceGlobalProtocols.length === expected.size &&
    catalog.sourceGlobalProtocols.every(x => expected.delete(x.code) && x.version === 1 &&
      ['DRAFT','DISABLED'].includes(x.status) && x.hasApproval === false && typeof x.definition === 'object' &&
      x.definition !== null), 'reference-global-records');
}

function main(e) {
  validateIdentity(e);
  const git = (...args) => command('git', args, 'git-object');
  const head = git('rev-parse', 'HEAD').toString().trim();
  need(head === e.ISSUE559_HEAD, 'checkout-head');
  const files = [schema, migrations, 'pnpm-lock.yaml', 'apps/api/package.json'];
  command('git', ['diff','--quiet',frozen,'HEAD','--',...files], 'frozen-tree-diff');
  command('git', ['diff','--quiet','HEAD','--',...files], 'working-tree-diff');
  const listing = git('ls-tree','-rz',frozen,'--',migrations).toString().split('\0').filter(Boolean);
  const inventory = [];
  for (const entry of listing.sort()) {
    const found = entry.match(/^100644 blob ([0-9a-f]{40})\t(.+)$/);
    need(found, 'migration-object-mode');
    const [, blob, file] = found;
    if (file === migrations + '/migration_lock.toml') continue;
    const info = file.slice(migrations.length + 1).match(/^([0-9]{14}_[a-zA-Z0-9_]+)\/migration\.sql$/);
    need(info && fs.lstatSync(file).isFile(), 'migration-regular-path');
    const original = git('cat-file','blob',blob);
    need(original.equals(fs.readFileSync(file)), 'migration-bytes');
    inventory.push({ name: info[1], path: file, blob, sha256: digest(original) });
  }
  inventory.sort((a,b) => a.name < b.name ? -1 : a.name > b.name ? 1 : 0);
  need(inventory.length === 191 && new Set(inventory.map(x=>x.name)).size === 191, 'migration-count');
  const tracked = Object.fromEntries([schema, migrations + '/migration_lock.toml', 'pnpm-lock.yaml', 'apps/api/package.json']
    .map(file => {
      const blob = git('rev-parse',frozen + ':' + file).toString().trim();
      const bytes = git('cat-file','blob',blob);
      need(fs.lstatSync(file).isFile() && bytes.equals(fs.readFileSync(file)), 'source-bytes');
      return [file, { blob, sha256: digest(bytes) }];
    }));
  const extra = git('ls-files','--others','--',migrations);
  need(extra.length === 0, 'untracked-migrations');

  const id = e.CI_POSTGRES_CONTAINER_ID;
  const docker = (a,input) => command('docker',a,'reference-service-read',input);
  const inspection = docker(['inspect','--format','{{.Id}}|{{.Config.Image}}|{{.State.Running}}|{{.Image}}',id])
    .toString().trim().split('|');
  need(inspection.length === 4 && inspection[0] === id && inspection[1] === 'postgres:16-alpine' &&
    inspection[2] === 'true' && /^sha256:[0-9a-f]{64}$/.test(inspection[3]), 'reference-service');
  const read = ['exec','-i','-e','PGOPTIONS=-c default_transaction_read_only=on',id];
  const sql = fs.readFileSync('scripts/collect-issue-559-reference.sql');
  const catalogBytes = docker([...read,'psql','-X','-qAt','-v','ON_ERROR_STOP=1',
    '-U','postgres','-d','training_system_test'],sql);
  verifyLedger(JSON.parse(catalogBytes), inventory);
  const ddl = docker([...read,'pg_dump','--schema-only','--no-password','-U','postgres','-d','training_system_test']);
  need(ddl.length > 0, 'empty-schema-dump');
  const payload = {
    'catalog.json': catalogBytes,
    'schema.sql': ddl,
    'migrations.json': Buffer.from(json(inventory)),
  };
  const manifest = {
    schemaVersion: 1, kind: 'training-559-privileged-ci-reference-not-candidate',
    repository: repo, pr: 604, commit: head, base: frozen, preview: e.GITHUB_SHA,
    workflowCommit: e.GITHUB_WORKFLOW_SHA, runId: e.GITHUB_RUN_ID, runAttempt: e.GITHUB_RUN_ATTEMPT,
    postgresImage: inspection[3], preExistingStandardDeploy: true, tracked,
    collector: {
      scriptSha256: digest(fs.readFileSync('scripts/collect-issue-559-reference.mjs')),
      querySha256: digest(sql),
    },
    payload: Object.fromEntries(Object.entries(payload).map(([n,b])=>[n,{sha256:digest(b),size:b.length}])),
    limits: ['reference-only','no ordinary-owner result','no H406','only three source protocol records plus exact app table row counts'],
  };
  need(e.RUNNER_TEMP && path.isAbsolute(e.RUNNER_TEMP), 'runner-temp');
  const temp = fs.mkdtempSync(path.join(e.RUNNER_TEMP,'issue-559-reference-'));
  try {
    for (const [name,value] of Object.entries(payload)) fs.writeFileSync(path.join(temp,name),value,{mode:0o600});
    fs.writeFileSync(path.join(temp,'manifest.json'),json(manifest),{mode:0o600});
    fs.mkdirSync('artifacts',{recursive:true});
    need(fs.lstatSync('artifacts').isDirectory() && !fs.existsSync(output), 'artifact-path');
    fs.renameSync(temp,output);
  } finally {
    fs.rmSync(temp,{recursive:true,force:true});
  }
  console.log('issue559_reference=collected rows=191 head=' + head + ' base=' + frozen);
}
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try { main(process.env); } catch (e) {
    console.error('issue559_reference=unavailable code=' + (/^[a-z0-9-]+$/.test(e.message) ? e.message : 'read-failed'));
    process.exitCode = 1;
  }
}
