import assert from 'node:assert/strict';
import test from 'node:test';
import { captureWitness, compareWitnesses } from './role-cluster-guard.mjs';

const context = { key: Buffer.alloc(32, 7), batch: 'a'.repeat(32) };
const roleRow = {
  database_oid: '1', effective_role_oid: '2', session_role_oid: '3',
  effective_superuser: false, session_superuser: false, readonly: 'on',
};
const expectedPrefix = [
  'SET TRANSACTION READ ONLY',
  "SET LOCAL statement_timeout = '2500ms'",
  "SET LOCAL lock_timeout = '1000ms'",
];
const verified = (witness, target = 'e') => ({
  verifiedWitnessSeal: witness.seal, verifiedProviderDatabaseTag: target.repeat(64),
});

function client({ cluster = '12', permitted = true, row = roleRow } = {}) {
  const calls = [];
  const run = {
    async $transaction(fn, options) {
      calls.push(options);
      return fn({
        async $executeRawUnsafe(query) { calls.push(query); },
        async $queryRawUnsafe(query) {
          calls.push(query);
          if (query.includes('session_superuser')) return [row];
          if (query.includes('has_function_privilege')) return [{ allowed: permitted }];
          if (query.includes('system_identifier')) return [{ system_identifier: cluster }];
          assert.fail('unexpected query');
        },
      });
    },
  };
  return { run, calls };
}

test('read-only setup, bounded timeouts and role permission precede system identifier query', async () => {
  const { run, calls } = client();
  assert.ok(await captureWitness(run, 'render', context));
  assert.deepEqual(calls[0], { maxWait: 3000, timeout: 5000 });
  assert.deepEqual(calls.slice(1, 4), expectedPrefix);
  assert.equal(calls.length, 7);
  assert.match(calls[4], /CURRENT_USER AND connected\.rolname=SESSION_USER$/);
  assert.match(calls[5], /has_function_privilege/);
  assert.match(calls[6], /system_identifier.*pg_control_system/);
});

test('absent control permission returns inconclusive without a control-system read', async () => {
  const { run, calls } = client({ permitted: false });
  assert.equal(await captureWitness(run, 'render', context), null);
  assert.equal(calls.length, 6);
  assert.match(calls[5], /has_function_privilege/);
});

test('invalid route and context do not open a transaction; malformed OIDs stop downstream reads', async () => {
  const { run, calls } = client({ row: { ...roleRow, database_oid: '0' } });
  assert.equal(await captureWitness(run, 'unknown', context), null);
  assert.equal(await captureWitness(run, 'actions', { key: Buffer.alloc(8), batch: context.batch }), null);
  assert.deepEqual(calls, []);
  assert.equal(await captureWitness(run, 'actions', context), null);
  assert.equal(calls.length, 5);
});

test('equal role OIDs cannot claim equivalence across clusters or independently verified destinations', async () => {
  const render = await captureWitness(client().run, 'render', context);
  const otherCluster = await captureWitness(client({ cluster: '13' }).run, 'actions', context);
  assert.deepEqual(compareWitnesses(render, otherCluster, context, {
    render: verified(render), actions: verified(otherCluster),
  }), { status: 'different_cluster' });
  const actions = await captureWitness(client().run, 'actions', context);
  assert.deepEqual(compareWitnesses(render, actions, context, {
    render: verified(render), actions: verified(actions, 'f'),
  }), { status: 'different_provider_target' });
});

test('database/effective/session comparisons and contradictory role attributes fail safely', async () => {
  const render = await captureWitness(client().run, 'render', context);
  const compare = async row => {
    const actions = await captureWitness(client({ row }).run, 'actions', context);
    return compareWitnesses(render, actions, context, {
      render: verified(render), actions: verified(actions),
    });
  };
  assert.deepEqual(await compare({ ...roleRow, database_oid: '4' }), { status: 'different_database' });
  assert.deepEqual(await compare({ ...roleRow, effective_role_oid: '4' }), {
    status: 'different_role', effective: 'different', session: 'same',
  });
  assert.deepEqual(await compare({ ...roleRow, session_role_oid: '4' }), {
    status: 'different_role', effective: 'same', session: 'different',
  });
  assert.deepEqual(await compare({ ...roleRow, session_superuser: true }), { status: 'inconclusive' });
});

test('altered seals, wrong routes, different batches and nonexistent external receipts never compare', async () => {
  const render = await captureWitness(client().run, 'render', context);
  const actions = await captureWitness(client().run, 'actions', context);
  const receipts = { render: verified(render), actions: verified(actions) };
  assert.deepEqual(compareWitnesses(render, actions, context, receipts), {
    status: 'same_role', effective: 'same', session: 'same',
  });
  assert.deepEqual(compareWitnesses({ ...render, seal: '1'.repeat(64) }, actions, context, receipts), { status: 'inconclusive' });
  assert.deepEqual(compareWitnesses(actions, render, context, receipts), { status: 'inconclusive' });
  assert.deepEqual(compareWitnesses(render, actions, { ...context, batch: 'f'.repeat(32) }, receipts), { status: 'inconclusive' });
  assert.deepEqual(compareWitnesses(render, actions, context, { render: true, actions: true }), { status: 'inconclusive' });
});
