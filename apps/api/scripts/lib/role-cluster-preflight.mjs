import { randomBytes, timingSafeEqual } from 'node:crypto';
import { captureWitness, compareWitnesses } from './role-cluster-guard.mjs';

const PURPOSE = 'issue-587-role-cluster-readonly-preflight';
const HEX_256 = /^[a-f0-9]{64}$/;
const inconclusive = () => ({ status: 'inconclusive' });

/**
 * Builds a disconnected preflight. Dependencies are capabilities injected by an
 * already-trusted caller, never request data. No production provider or issuer
 * is installed here. Admission is metadata-only and must not open a connection.
 * An admission returns a distinct process-local Symbol, not an attestation flag
 * from JSON. The caller owns scoped client leases and bounded I/O for callbacks.
 */
export function createRoleClusterPreflight(dependencies) {
  const { verifyAdmission, acquireClient, verifyReceipt } = dependencies ?? {};
  if (![verifyAdmission, acquireClient, verifyReceipt].every(fn => typeof fn === 'function')) {
    return async () => inconclusive();
  }

  async function readRoute(request, grant, context) {
    const lease = await acquireClient(Object.freeze({ ...request, grant }));
    if (typeof lease?.release !== 'function') return null;
    try {
      if (typeof lease.client?.$transaction !== 'function') return null;
      const witness = await captureWitness(lease.client, request.route, context);
      if (!witness) return null;

      // The trusted issuer compares authenticated route/provider evidence and
      // binds its receipt to this witness. Boolean or unbound claims never pass.
      const receipt = await verifyReceipt(Object.freeze({
        ...request, grant, witnessSeal: witness.seal,
      }));
      const { verifiedWitnessSeal, verifiedProviderDatabaseTag } = receipt ?? {};
      if (typeof verifiedWitnessSeal !== 'string' || !HEX_256.test(verifiedWitnessSeal)
        || typeof verifiedProviderDatabaseTag !== 'string' || !HEX_256.test(verifiedProviderDatabaseTag)
        || !timingSafeEqual(Buffer.from(verifiedWitnessSeal, 'hex'), Buffer.from(witness.seal, 'hex'))) {
        return null;
      }
      return { witness, receipt: { verifiedWitnessSeal, verifiedProviderDatabaseTag } };
    } finally {
      await lease.release();
    }
  }

  return async function runRoleClusterPreflight(...args) {
    if (args.length !== 0) return inconclusive();
    let context;
    try {
      context = { key: randomBytes(32), batch: randomBytes(16).toString('hex') };
      const request = route => Object.freeze({
        route, batch: context.batch, purpose: PURPOSE, access: 'read-only',
      });
      const renderRequest = request('render');
      const actionsRequest = request('actions');

      // Admit both routes before acquiring even the first client.
      const renderGrant = await verifyAdmission(renderRequest);
      if (typeof renderGrant !== 'symbol') return inconclusive();
      const actionsGrant = await verifyAdmission(actionsRequest);
      if (typeof actionsGrant !== 'symbol' || actionsGrant === renderGrant) return inconclusive();

      const render = await readRoute(renderRequest, renderGrant, context);
      if (!render) return inconclusive();
      const actions = await readRoute(actionsRequest, actionsGrant, context);
      if (!actions) return inconclusive();
      return compareWitnesses(render.witness, actions.witness, context, {
        render: render.receipt, actions: actions.receipt,
      });
    } catch {
      return inconclusive();
    } finally {
      context?.key.fill(0);
    }
  };
}
