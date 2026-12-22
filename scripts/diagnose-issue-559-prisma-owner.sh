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
printf 'validator_fixture=validated\n'

# Distinguish target-function ACL during CREATE validation, not callee ACL
# at invocation. No user migration, Prisma, role elevation or validator setting change.
probe_rc=0
as_owner -qAt -v VERBOSITY=sqlstate >"$scratch/probe.out" 2>"$scratch/probe.err" <<'SQL' || probe_rc=$?
BEGIN;
CREATE SCHEMA issue559_fixture;
CREATE FUNCTION issue559_fixture.dummy_target(integer DEFAULT 1)
RETURNS TABLE(n integer) LANGUAGE plpgsql AS $fn$
BEGIN RETURN QUERY SELECT $1; END;
$fn$;
SELECT current_setting('check_function_bodies') = 'on'
       AND current_user = session_user AND current_user = pg_get_userbyid(p.proowner)
       AND NOT p.prosecdef AND has_function_privilege(current_user,p.oid,'EXECUTE')
       AS fixture_ok
FROM pg_proc p WHERE p.oid = 'issue559_fixture.dummy_target(integer)'::regprocedure \gset
\if :fixture_ok
\else
  SELECT 1 / 0;
\endif
CREATE OR REPLACE FUNCTION issue559_fixture.dummy_target(integer DEFAULT 1)
RETURNS TABLE(n integer) LANGUAGE plpgsql AS $fn$
BEGIN RETURN QUERY SELECT $1 + 1; END;
$fn$;
\set positive_state :SQLSTATE
COMMIT;
\echo positive_definition_sqlstate :positive_state

BEGIN;
REVOKE EXECUTE ON FUNCTION issue559_fixture.dummy_target(integer) FROM PUBLIC, CURRENT_USER;
COMMIT;

BEGIN READ ONLY;
SELECT p.oid::text AS prior_oid, p.proacl::text AS prior_acl, p.prosrc AS prior_src,
       current_setting('check_function_bodies') = 'on'
       AND current_user = session_user AND current_user = pg_get_userbyid(p.proowner)
       AND NOT p.prosecdef AND NOT has_function_privilege(current_user,p.oid,'EXECUTE')
       AND NOT EXISTS (
         SELECT FROM aclexplode(coalesce(p.proacl, acldefault('f',p.proowner))) a
         WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'
       ) AS fixture_ok
FROM pg_proc p WHERE p.oid = 'issue559_fixture.dummy_target(integer)'::regprocedure \gset
\if :fixture_ok
\else
  SELECT 1 / 0;
\endif
COMMIT;

BEGIN;
\set ON_ERROR_STOP off
CREATE OR REPLACE FUNCTION issue559_fixture.dummy_target(integer DEFAULT 1)
RETURNS TABLE(n integer) LANGUAGE plpgsql AS $fn$
BEGIN RETURN QUERY SELECT $1 + 2; END;
$fn$;
\set negative_state :SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK;
\echo revoked_definition_sqlstate :negative_state

BEGIN READ ONLY;
SELECT p.oid::text = :'prior_oid' AND p.proacl::text = :'prior_acl' AND p.prosrc = :'prior_src'
       AND current_user = session_user AND current_user = pg_get_userbyid(p.proowner)
       AND NOT p.prosecdef AND NOT has_function_privilege(current_user,p.oid,'EXECUTE')
       AND NOT EXISTS (
         SELECT FROM aclexplode(coalesce(p.proacl, acldefault('f',p.proowner))) a
         WHERE a.grantee = 0 AND a.privilege_type = 'EXECUTE'
       ) AS fixture_unchanged
FROM pg_proc p WHERE p.oid = 'issue559_fixture.dummy_target(integer)'::regprocedure \gset
COMMIT;
\echo revoked_target_unchanged :fixture_unchanged
SQL

# Do not relay psql stderr, query text, passwords or malformed fixture output.
mapfile -t result < "$scratch/probe.out"
if (( probe_rc != 0 || ${#result[@]} != 3 )); then
  printf 'validator_probe=unavailable\n'
  exit 67
fi
[[ ${result[0]} == 'positive_definition_sqlstate 00000' &&
   ${result[1]} =~ ^revoked_definition_sqlstate\ ([0-9A-Z]{5})$ &&
   ${result[2]} =~ ^revoked_target_unchanged\ ([tf])$ ]] || {
  printf 'validator_probe=unavailable\n'
  exit 67
}
printf '%s\n' "${result[@]}"
[[ ${result[1]} == 'revoked_definition_sqlstate 42501' &&
   ${result[2]} == 'revoked_target_unchanged t' ]]
