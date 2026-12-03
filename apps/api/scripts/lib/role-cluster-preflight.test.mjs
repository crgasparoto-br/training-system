import assert from 'node:assert/strict';
import test from 'node:test';
import { createRoleClusterPreflight } from './role-cluster-preflight.mjs';

const INCONCLUSIVE = { status: 'inconclusive' };
const MATCH = { status: 'same_role', effective: 'same', session: 'same' };
const PRIVATE = 'private-fixture-sentinel-should-not-escape';
const routeNames = ['render', 'actions'];

function fixture() {
  const grants = new Map();
  const messages = [];
  const batches = [];
  const dependencies = {
    async verifyAdmission(request) {
      assert.ok(Object.isFrozen(request));
      assert.deepEqual(Object.keys(request).sort(), ['access', 'batch', 'purpose', 'route']);
      assert.equal(request.access, 'read-only');
      assert.match(request.purpose, /^issue-587-role-cluster-readonly-preflight$/);
      assert.match(request.batch, /^[0-9a-f]{32}$/);
      assert.ok(routeNames.includes(request.route));
      batches.push(request.batch);
      messages.push(['admit', request.route]);
      const grant = Symbol();
      grants.set(request.route, grant);
      return grant;
    },
    async acquireClient(request) {
      assert.ok(Object.isFrozen(request));
      assert.equal(request.grant, grants.get(request.route));
      messages.push(['acquire', request.route]);
      return {
        client: {
          async $transaction(fn) {
            messages.push(['transaction', request.route]);
            return fn({
              async $executeRawUnsafe(query) { assert.match(query, /^SET (TRANSACTION READ ONLY|LOCAL)/); },
              async $queryRawUnsafe(query) {
                if (query.includes('session_superuser')) return [{
                  database_oid: '1', effective_role_oid: '2', session_role_oid: '2',
                  effective_superuser: false, session_superuser: false, readonly: 'on',
                }];
                if (query.includes('has_function_privilege')) return [{ allowed: true }];
                if (query.includes('system_identifier')) return [{ system_identifier: '17' }];
                assert.fail('unexpected query');
              },
            });
          },
        },
        async release() { messages.push(['release', request.route]); },
      };
    },
    async verifyReceipt(request) {
      assert.ok(Object.isFrozen(request));
      assert.deepEqual(Object.keys(request).sort(), ['access', 'batch', 'grant', 'purpose', 'route', 'witnessSeal']);
      assert.match(request.witnessSeal, /^[0-9a-f]{64}$/);
      assert.equal(request.batch, batches.at(-1));
      assert.equal(request.grant, grants.get(request.route));
      messages.push(['receipt', request.route]);
      return { verifiedWitnessSeal: request.witnessSeal, verifiedProviderDatabaseTag: 'e'.repeat(64) };
    },
  };
  return { dependencies, messages, batches };
}

test('requires both admissions before touching a provider, then releases both leases', async () => {
  const { dependencies, messages, batches } = fixture();
  const run = createRoleClusterPreflight(dependencies);
  assert.deepEqual(await run(), MATCH);
  assert.deepEqual(messages, [
    ['admit', 'render'], ['admit', 'actions'],
    ['acquire', 'render'], ['transaction', 'render'], ['receipt', 'render'], ['release', 'render'],
    ['acquire', 'actions'], ['transaction', 'actions'], ['receipt', 'actions'], ['release', 'actions'],
  ]);
  assert.equal(batches[0], batches[1]);
  assert.deepEqual(await run(), MATCH);
  assert.notEqual(batches[0], batches[2]);
});

test('missing capabilities or untrusted run arguments cannot invoke even admission', async () => {
  const { dependencies, messages } = fixture();
  assert.deepEqual(await createRoleClusterPreflight({ ...dependencies, verifyReceipt: null })(), INCONCLUSIVE);
  assert.deepEqual(await createRoleClusterPreflight(dependencies)({ DATABASE_URL: PRIVATE }), INCONCLUSIVE);
  assert.deepEqual(messages, []);
});

test('missing, denied or JSON admissions and reusing a grant cannot open any client', async () => {
  for (const denial of [null, false, true, { verified: true }, 'claim', Symbol.for('duplicate')]) {
    const { dependencies, messages } = fixture();
    const verifyAdmission = dependencies.verifyAdmission;
    dependencies.verifyAdmission = async request => {
      await verifyAdmission(request);
      return request.route === 'actions' ? denial : Symbol.for('duplicate');
    };
    assert.deepEqual(await createRoleClusterPreflight(dependencies)(), INCONCLUSIVE);
    assert.deepEqual(messages, [['admit', 'render'], ['admit', 'actions']]);
  }
});

test('invalid or mismatched receipt returns only inconclusive and cleans up the current lease', async () => {
  for (const receipt of [true, { verified: true }, { verifiedWitnessSeal: 'a'.repeat(64), verifiedProviderDatabaseTag: 'e'.repeat(64) }]) {
    const { dependencies, messages } = fixture();
    dependencies.verifyReceipt = async () => receipt;
    assert.deepEqual(await createRoleClusterPreflight(dependencies)(), INCONCLUSIVE);
    assert.ok(messages.some(([event, route]) => event === 'release' && route === 'render'));
    assert.ok(!messages.some(([event, route]) => event === 'acquire' && route === 'actions'));
  }
});

test('callback and release failures cannot leak errors or grant equivalence', async () => {
  for (const failure of ['admit', 'acquire', 'receipt', 'release']) {
    const { dependencies, messages } = fixture();
    const fail = async () => { throw new Error(PRIVATE); };
    if (failure === 'admit') dependencies.verifyAdmission = fail;
    if (failure === 'acquire') dependencies.acquireClient = fail;
    if (failure === 'receipt') dependencies.verifyReceipt = fail;
    if (failure === 'release') {
      const acquire = dependencies.acquireClient;
      dependencies.acquireClient = async req => ({ ...await acquire(req), release: fail });
    }
    const result = await createRoleClusterPreflight(dependencies)();
    assert.deepEqual(result, INCONCLUSIVE);
    assert.ok(!JSON.stringify(result).includes(PRIVATE));
    if (failure === 'receipt') assert.ok(messages.some(([step, route]) => step === 'release' && route === 'render'));
  }
});

test('observed provider destination difference is not same-role success', async () => {
  const { dependencies } = fixture();
  const verify = dependencies.verifyReceipt;
  dependencies.verifyReceipt = async request => {
    const receipt = await verify(request);
    return { ...receipt, verifiedProviderDatabaseTag: (request.route === 'render' ? 'e' : 'f').repeat(64) };
  };
  assert.deepEqual(await createRoleClusterPreflight(dependencies)(), { status: 'different_provider_target' });
});
