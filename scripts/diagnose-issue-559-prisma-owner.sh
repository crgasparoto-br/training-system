#!/usr/bin/env bash
# Issue 559: diagnostics in one disposable GitHub-hosted service only.
set +x
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted &&
   ${GITHUB_EVENT_NAME:-} == pull_request &&
   ${GITHUB_HEAD_REF:-} == diagnostics/issue-559-prisma-owner-ci ]] || exit 64
[[ ${CI_POSTGRES_CONTAINER_ID:-} =~ ^[a-f0-9]{64}$ &&
   ${EXPECTED_COMMIT_SHA:-} =~ ^[a-f0-9]{40}$ ]] || exit 64
[[ "$(git rev-parse HEAD)" == "$EXPECTED_COMMIT_SHA" ]] || exit 65
service_identity=$(docker inspect --format '{{.Id}}|{{.Config.Image}}|{{.State.Running}}' "$CI_POSTGRES_CONTAINER_ID")
[[ $service_identity == "$CI_POSTGRES_CONTAINER_ID|postgres:16-alpine|true" ]] || exit 65
port=$(docker port "$CI_POSTGRES_CONTAINER_ID" 5432/tcp | sed -nE 's/^0\.0\.0\.0:([0-9]+)$/\1/p')
[[ $port =~ ^[0-9]{1,5}$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )) || exit 65

secret=$(openssl rand -hex 24)
tag=$(openssl rand -hex 6)
[[ $secret =~ ^[a-f0-9]{48}$ && $tag =~ ^[a-f0-9]{12}$ ]] || exit 65
owner="i559_owner_$tag"
db="i559_fixture_$tag"
umask 077
scratch=$(mktemp -d)
admin() {
  docker exec -i "$CI_POSTGRES_CONTAINER_ID" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres "$@"
}
as_owner() {
  docker exec -i -e "PGPASSWORD=$secret" "$CI_POSTGRES_CONTAINER_ID" psql \
    -X -h 127.0.0.1 -v ON_ERROR_STOP=1 -U "$owner" -d "$db" "$@"
}
db_created=false
role_created=false
cleanup() {
  if $db_created; then admin -qc "DROP DATABASE IF EXISTS $db WITH (FORCE);" >/dev/null 2>&1 || true; fi
  if $role_created; then admin -qc "DROP ROLE IF EXISTS $owner;" >/dev/null 2>&1 || true; fi
  rm -rf -- "$scratch"
}
trap cleanup EXIT
# DDL here creates the isolated fixture, not the migration objects. Do not echo it.
printf "CREATE ROLE %s LOGIN NOSUPERUSER NOCREATEROLE NOCREATEDB NOREPLICATION NOBYPASSRLS PASSWORD '%s';\n" "$owner" "$secret" |
  admin -q >/dev/null 2>&1
role_created=true
admin -qc "CREATE DATABASE $db OWNER $owner TEMPLATE template0;" >/dev/null 2>&1
db_created=true
facts=$(as_owner -Atc "
SELECT (current_user=session_user)::text || '|' || current_setting('server_version_num')
  || '|' || rol.rolsuper::text || '|' || rol.rolbypassrls::text
  || '|' || (pg_get_userbyid(db.datdba)=current_user)::text
  || '|' || (to_regclass('public._prisma_migrations') IS NULL)::text
  || '|' || (NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname='public'))::text
FROM pg_roles rol JOIN pg_database db ON db.datname=current_database()
WHERE rol.rolname=current_user;" 2>"$scratch/fixture.err")
[[ $facts =~ ^true\|16[0-9]{4}\|false\|false\|true\|true\|true$ ]] || exit 66
printf 'source=%s\nsame-session-user|version|superuser|bypassrls|db-owner|no-ledger|no-tables=%s\n' "$EXPECTED_COMMIT_SHA" "$facts"
printf 'versioned_migrations=%s\n' "$(git ls-files 'apps/api/prisma/migrations/*/migration.sql' | wc -l | tr -d ' ')"

unset DIRECT_URL SHADOW_DATABASE_URL MIGRATION_DATABASE_URL
export DATABASE_URL="postgresql://$owner:$secret@127.0.0.1:$port/$db?schema=public"
deploy_rc=0
pnpm --filter @corrida/api db:migrate:prod >"$scratch/deploy.log" 2>&1 || deploy_rc=$?
printf 'deploy_exit=%s\n' "$deploy_rc"
# No raw Prisma log, host, credentials or ledger logs. Only allow-listed codes.
grep -Eo 'P[[:digit:]]{4}|(^|[^[:alnum:]])(42501|25P02|2BP01)([^[:alnum:]]|$)' "$scratch/deploy.log" |
  grep -Eo 'P[[:digit:]]{4}|42501|25P02|2BP01' | sort -u |
  sed 's/^/deploy_code=/' || true

# Each inspection uses a new session/read-only transaction, never the failed
# migration transaction. A missing ledger is reported, not hand-written.
ledger_rc=0
as_owner -qAt >"$scratch/ledger.safe" 2>"$scratch/ledger.err" <<'SQL' || ledger_rc=$?
BEGIN READ ONLY;
SELECT (to_regclass('public._prisma_migrations') IS NOT NULL) AS ledger_exists \gset
\if :ledger_exists
SELECT 'ledger_totals', count(*) FILTER (WHERE finished_at IS NOT NULL AND rolled_back_at IS NULL),
       count(*) FILTER (WHERE finished_at IS NULL AND rolled_back_at IS NULL)
FROM public._prisma_migrations;
WITH expected(name) AS (VALUES
  ('20260730180000_restrict_legacy_adipometry_draft_overloads'),
  ('20260730190000_close_issue_246_persistence_bypasses')
)
SELECT 'migration_ledger', expected.name, count(m.id),
       count(m.id) FILTER (WHERE m.finished_at IS NOT NULL AND m.rolled_back_at IS NULL),
       count(m.id) FILTER (WHERE m.finished_at IS NULL AND m.rolled_back_at IS NULL),
       count(m.id) FILTER (WHERE m.rolled_back_at IS NOT NULL),
       coalesce(max(m.applied_steps_count), 0)
FROM expected LEFT JOIN public._prisma_migrations m ON m.migration_name = expected.name
GROUP BY expected.name ORDER BY expected.name;

-- Keep ledger.logs inside PostgreSQL. The adapter emits only approved bounded
-- tokens for the sole unfinished row of the exact failed migration.
WITH failed AS (
  SELECT logs FROM public._prisma_migrations
  WHERE migration_name = '20260730190000_close_issue_246_persistence_bypasses'
    AND finished_at IS NULL AND rolled_back_at IS NULL
), one_log AS (
  SELECT logs FROM failed WHERE (SELECT count(*) FROM failed) = 1
    AND logs IS NOT NULL AND octet_length(logs) <= 1048576
), debug AS (
  SELECT regexp_replace(hit[2], $re$"(?:[^"\\]|\\.)*"$re$, '""', 'g') AS fields
  FROM one_log CROSS JOIN LATERAL regexp_matches(
    logs, $re$(^|\n)(DbError \{[^\r\n]*\})\r?(?=\n|$)$re$, 'g') AS match_row(hit)
), hits(kind, token) AS (
  SELECT 'sqlstate', hit[2] FROM one_log CROSS JOIN LATERAL regexp_matches(
    logs, $re$(^|\n)Database error code:[ \t]*([0-9A-Z]{5})[ \t\r]*(?=\n|$)$re$, 'g') AS match_row(hit)
  UNION ALL
  SELECT 'sqlstate', hit[1] FROM debug CROSS JOIN LATERAL regexp_matches(
    fields, $re$, code: SqlState\(E([0-9A-Z]{5})\),$re$, 'g') AS match_row(hit)
  UNION ALL
  SELECT 'original_position', hit[1] FROM debug CROSS JOIN LATERAL regexp_matches(
    fields, $re$, position: Some\(Original\(([1-9][0-9]{0,8})\)\),$re$, 'g') AS match_row(hit)
  UNION ALL
  SELECT 'statement_ordinal', hit[2] FROM one_log CROSS JOIN LATERAL regexp_matches(
    logs, $re$(^|\n)Please check the query number ([1-9][0-9]{0,8}) from the migration file\.\r?(?=\n|$)$re$, 'g') AS match_row(hit)
), result AS (
  SELECT k.name,
         CASE count(DISTINCT hits.token)
           WHEN 0 THEN 'unknown'
           WHEN 1 THEN min(hits.token)
           ELSE 'conflict'
         END AS value
  FROM (VALUES ('sqlstate'), ('original_position'), ('statement_ordinal')) AS k(name)
  LEFT JOIN hits ON hits.kind = k.name
  GROUP BY k.name
)
SELECT 'target_failure_diagnostic', '20260730190000', (SELECT count(*) FROM failed),
       (SELECT value FROM result WHERE name = 'sqlstate'),
       (SELECT value FROM result WHERE name = 'original_position'),
       (SELECT value FROM result WHERE name = 'statement_ordinal');
\else
\echo ledger_absent
\echo target_failure_diagnostic|20260730190000|0|unknown|unknown|unknown
\endif
COMMIT;
SQL
acl_rc=0
as_owner -qAt >"$scratch/acl.safe" 2>"$scratch/acl.err" <<'SQL' || acl_rc=$?
BEGIN READ ONLY;
SELECT 'public_schema', has_schema_privilege(current_user, 'public', 'USAGE'),
       has_schema_privilege(current_user, 'public', 'CREATE');
SELECT 'function_acl', p.proname, pg_get_function_identity_arguments(p.oid),
       pg_get_userbyid(p.proowner) = current_user,
       has_function_privilege(current_user, p.oid, 'EXECUTE'),
       EXISTS (SELECT 1 FROM aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
               WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE')
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('createAdipometryDraft', 'roundAdipometryValue',
    'allocateAdipometryAssessmentIdentity', 'canonicalizeAdipometryCompletion',
    'validateAdipometryAuditEvent', 'recordAdipometryAuditEvent')
ORDER BY p.proname, pg_get_function_identity_arguments(p.oid);
SELECT 'audit_event_table', c.oid IS NOT NULL,
       coalesce(pg_get_userbyid(c.relowner) = current_user, false),
       coalesce(has_table_privilege(current_user, c.oid, 'INSERT'), false),
       EXISTS (SELECT 1 FROM aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) a
               WHERE a.grantee = 0 AND a.privilege_type = 'INSERT')
FROM (VALUES (to_regclass('public."AdipometryAuditEvent"'))) t(oid)
LEFT JOIN pg_class c ON c.oid = t.oid;
COMMIT;
SQL
printf 'ledger_capture_exit=%s\nacl_capture_exit=%s\n' "$ledger_rc" "$acl_rc"
# Only projections above are emitted, never stderr or unsanitized migration output.
cat "$scratch/ledger.safe" "$scratch/acl.safe"

status_rc=0
pnpm --filter @corrida/api exec prisma migrate status --schema prisma/schema.prisma >"$scratch/status.log" 2>&1 || status_rc=$?
printf 'status_exit=%s\n' "$status_rc"
(( deploy_rc == 0 && status_rc == 0 && ledger_rc == 0 && acl_rc == 0 ))
