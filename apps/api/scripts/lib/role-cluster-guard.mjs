import { createHmac, timingSafeEqual } from 'node:crypto';

// Exact catalog query from the authenticated lab baseline (47138417309).
const ROLE_SQL = 'SELECT db.oid::text AS database_oid, active.oid::text AS effective_role_oid, connected.oid::text AS session_role_oid, active.rolsuper AS effective_superuser, connected.rolsuper AS session_superuser, pg_catalog.current_setting(\'transaction_read_only\') AS readonly FROM pg_catalog.pg_database db CROSS JOIN pg_catalog.pg_roles active CROSS JOIN pg_catalog.pg_roles connected WHERE db.datname=pg_catalog.current_database() AND active.rolname=CURRENT_USER AND connected.rolname=SESSION_USER';
const ALLOW_SQL = "SELECT pg_catalog.has_function_privilege(CURRENT_USER, 'pg_catalog.pg_control_system()', 'EXECUTE') AS allowed";
const CONTROL_SQL = 'SELECT system_identifier::text AS system_identifier FROM pg_catalog.pg_control_system()';
const HEX = /^[a-f0-9]{64}$/;
const BATCH = /^[a-f0-9]{32}$/;
const ROUTES = new Set(['render', 'actions']);
const FIELDS = ['v','batch','route','cluster','database','effective','session','effective_superuser','session_superuser','seal'];

const oid = v => {
  if (typeof v !== 'string' || !/^[1-9][0-9]{0,9}$/.test(v) || Number(v) > 4294967295) throw new Error();
  return v;
};
const id64 = v => {
  if (typeof v !== 'string' || !/^-?[1-9][0-9]{0,18}$/.test(v)) throw new Error();
  const n = BigInt(v);
  if (n < -9223372036854775808n || n > 9223372036854775807n) throw new Error();
  return v;
};
const validContext = ({key, batch} = {}) => Buffer.isBuffer(key) && key.length === 32 && typeof batch === 'string' && BATCH.test(batch);
const single = rows => {
  if (!Array.isArray(rows) || rows.length !== 1 || !rows[0] || typeof rows[0] !== 'object') throw new Error();
  return rows[0];
};
const tag = (key, ...fields) => createHmac('sha256', key)
  .update(JSON.stringify(['training587-v1', ...fields])).digest('hex');
const same = (a,b) => typeof a === 'string' && typeof b === 'string' && HEX.test(a) && HEX.test(b)
  && timingSafeEqual(Buffer.from(a, 'hex'), Buffer.from(b, 'hex'));
const seal = (key, w) => tag(key, 'witness', ...FIELDS.slice(0,-1).map(k => w[k]));

/**
 * Accept an already-approved dependency-injected client only. No env, DSN,
 * connection construction, permissions change, migration, or log output.
 * Do not publish the sealed witness; it is for private comparison only.
 */
export async function captureWitness(client, route, context) {
  try {
    if (!ROUTES.has(route) || !validContext(context)) return null;
    const {key,batch}=context;
    return await client.$transaction(async tx => {
      await tx.$executeRawUnsafe('SET TRANSACTION READ ONLY');
      await tx.$executeRawUnsafe("SET LOCAL statement_timeout = '2500ms'");
      await tx.$executeRawUnsafe("SET LOCAL lock_timeout = '1000ms'");
      const r=single(await tx.$queryRawUnsafe(ROLE_SQL));
      if (r.readonly !== 'on' ||
          typeof r.effective_superuser !== 'boolean' || typeof r.session_superuser !== 'boolean') return null;
      const db=oid(r.database_oid), effective=oid(r.effective_role_oid), session=oid(r.session_role_oid);
      if (single(await tx.$queryRawUnsafe(ALLOW_SQL)).allowed !== true) return null;
      const system=id64(single(await tx.$queryRawUnsafe(CONTROL_SQL)).system_identifier);
      const clusterTag=tag(key, 'cluster', batch, system);
      const databaseTag=tag(key, 'database', batch, clusterTag, db);
      const roleTag = identity => tag(key, 'role', batch, clusterTag, identity);
      const payload={
        v:1, batch, route, cluster:clusterTag, database:databaseTag,
        effective:roleTag(effective), session:roleTag(session),
        effective_superuser:r.effective_superuser, session_superuser:r.session_superuser
      };
      return Object.freeze({...payload, seal:seal(key,payload)});
    }, {maxWait:3000, timeout:5000});
  } catch {
    // Prisma errors, row values and routing metadata must never be serialized.
    return null;
  }
}

function verified(w, route, context, receipt) {
  if (!w || Object.getPrototypeOf(w) !== Object.prototype ||
      Object.keys(w).sort().join(',') !== [...FIELDS].sort().join(',') ||
      w.v !== 1 || w.route !== route || w.batch !== context.batch ||
      ![w.cluster,w.database,w.effective,w.session,w.seal].every(x => typeof x === 'string' && HEX.test(x)) ||
      typeof w.effective_superuser !== 'boolean' || typeof w.session_superuser !== 'boolean') return false;
  return same(w.seal,seal(context.key,w))
    && same(w.seal,receipt?.verifiedWitnessSeal)
    && typeof receipt?.verifiedProviderDatabaseTag === 'string' && HEX.test(receipt.verifiedProviderDatabaseTag);
}

/**
 * "receipts" must come from the caller's independent, authenticated route and
 * provider identity verification. They are not assertions extracted from JSON.
 * Physical clones can share PostgreSQL catalog identity and role OIDs.
 * Return a small status-only object, safe for a pre-approved public report.
 */
export function compareWitnesses(render, actions, context, receipts) {
  try {
    if (!validContext(context) ||
        !verified(render,'render',context,receipts?.render) ||
        !verified(actions,'actions',context,receipts?.actions)) return {status:'inconclusive'};
    if (!same(render.cluster,actions.cluster)) return {status:'different_cluster'};
    if (!same(render.database,actions.database)) return {status:'different_database'};
    if (!same(receipts.render.verifiedProviderDatabaseTag,receipts.actions.verifiedProviderDatabaseTag)) return {status:'different_provider_target'};
    const effective = same(render.effective,actions.effective);
    const session = same(render.session,actions.session);
    if ((effective && render.effective_superuser !== actions.effective_superuser) ||
        (session && render.session_superuser !== actions.session_superuser)) return {status:'inconclusive'};
    return {status:effective && session ? 'same_role' : 'different_role',
      effective:effective?'same':'different', session:session?'same':'different'};
  } catch {
    return {status:'inconclusive'};
  }
}
