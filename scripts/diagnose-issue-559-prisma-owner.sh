#!/usr/bin/env bash
# #559: PostgreSQL diagnostic only. Never invoke this against a product endpoint.
set +x
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted &&
   ${GITHUB_EVENT_NAME:-} == pull_request &&
   ${GITHUB_REPOSITORY:-} == crgasparoto-br/training-system &&
   ${GITHUB_REF:-} == refs/pull/604/merge &&
   ${GITHUB_BASE_REF:-} == develop &&
   ${GITHUB_HEAD_REF:-} == diagnostics/issue-559-prisma-owner-ci ]] || exit 64
[[ ${CI_POSTGRES_CONTAINER_ID:-} =~ ^[a-f0-9]{64}$ &&
   ${EXPECTED_COMMIT_SHA:-} =~ ^[a-f0-9]{40}$ ]] || exit 64
[[ "$(git rev-parse HEAD)" == "$EXPECTED_COMMIT_SHA" ]] || exit 65

service_identity=$(docker inspect --format '{{.Id}}|{{.Config.Image}}|{{.State.Running}}|{{.Image}}' "$CI_POSTGRES_CONTAINER_ID")
[[ $service_identity == "$CI_POSTGRES_CONTAINER_ID|postgres:16-alpine|true|sha256:e7642ac3e515e24afb33f63eb6a21f3326e4c0ae6110129f5ef206ee48502c93" ]] || exit 65
port=$(docker port "$CI_POSTGRES_CONTAINER_ID" 5432/tcp | sed -nE 's/^0\.0\.0\.0:([0-9]+)$/\1/p')
[[ $port =~ ^[0-9]{1,5}$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )) || exit 65

migration=20261223010000_issue_559_empty_install_v4
migration_sha=b6a3e1ae1d81191a58c85589bdf11f41695d42059fae707f17fba32c028c8739
fixture="scripts/fixtures/issue-559/migrations/$migration/migration.sql"
upgrade_migration=20261223011000_issue_559_synthetic_upgrade
upgrade_sha=16fd6afca3931ab0179d6cddd3e5bd0e1cfd93c8cd682980e2d9a05b0f432993
rollback_migration=20261223013000_issue_559_synthetic_rollback_v2
rollback_sha=6d381680e88468fb5ab5bdef8aca3a72882c1b8dae97221fa85561e3a15eb23f
upgrade_fixture="scripts/fixtures/issue-559/migrations/$upgrade_migration/migration.sql"
rollback_fixture="scripts/fixtures/issue-559/migrations/$rollback_migration/migration.sql"
schema=apps/api/prisma/schema.prisma
lock=apps/api/prisma/migrations/migration_lock.toml
frozen=9f19a957da2f4be0f6e72251837c27624c669614
git diff --quiet "$frozen" HEAD -- "$schema" "$lock" pnpm-lock.yaml apps/api/package.json apps/api/prisma/migrations
git diff --quiet HEAD -- "$schema" "$lock" "$fixture" pnpm-lock.yaml apps/api/package.json
[[ -f "$fixture" && ! -L "$fixture" ]] || exit 65
[[ "$(sha256sum "$fixture" | cut -d' ' -f1)" == "$migration_sha" ]] || exit 65
for item in "$upgrade_fixture:$upgrade_sha" "$rollback_fixture:$rollback_sha"; do
  f=${item%:*}; digest=${item##*:}
  [[ -f "$f" && ! -L "$f" ]] && git show "HEAD:$f" | cmp -s - "$f" || exit 65
  [[ "$(sha256sum "$f" | cut -d' ' -f1)" == "$digest" ]] || exit 65
done
for f in "$schema" "$lock"; do
  [[ -f "$f" && ! -L "$f" ]] && git show "$frozen:$f" | cmp -s - "$f" || exit 65
done

run_case() (
set -e
phase=$1
[[ $phase == upgrade || $phase == rollback ]] || exit 64
secret=$(openssl rand -hex 24)
tag=$(openssl rand -hex 6)
[[ $secret =~ ^[a-f0-9]{48}$ && $tag =~ ^[a-f0-9]{12}$ ]] || exit 65
owner="i559_owner_$tag"
db="i559_empty_$tag"
umask 077
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
admin() {
  docker exec -i "$CI_POSTGRES_CONTAINER_ID" psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres "$@"
}
read_owner() {
  PGPASSWORD="$secret" docker exec -i -e PGPASSWORD -e 'PGOPTIONS=-c default_transaction_read_only=on' "$CI_POSTGRES_CONTAINER_ID" "$@" \
    -h 127.0.0.1 -U "$owner" -d "$db"
}
pre_provision=$(admin -qAtc "SELECT NOT EXISTS(SELECT FROM pg_roles WHERE rolname='$owner') AND NOT EXISTS(SELECT FROM pg_database WHERE datname='$db');" 2>"$scratch/provision.err")
[[ $pre_provision == t ]] || { rm -rf -- "$scratch"; exit 66; }
cleanup() {
  local original_rc=$? cleanup_ok=true remaining=""
  trap - EXIT
  set +e
  admin -qc "DROP DATABASE IF EXISTS $db WITH (FORCE);" >/dev/null 2>&1 || cleanup_ok=false
  admin -qc "DROP ROLE IF EXISTS $owner;" >/dev/null 2>&1 || cleanup_ok=false
  remaining=$(admin -qAtc "SELECT NOT EXISTS(SELECT FROM pg_roles WHERE rolname='$owner') AND NOT EXISTS(SELECT FROM pg_database WHERE datname='$db');" 2>/dev/null) || cleanup_ok=false
  rm -rf -- "$scratch" || cleanup_ok=false
  if [[ $cleanup_ok == true && $remaining == t ]]; then
    printf 'issue559_candidate_cleanup=role-and-database-absent phase=%s\n' "$phase"
    exit "$original_rc"
  fi
  printf 'issue559_candidate_cleanup=unverified phase=%s\n' "$phase"
  exit 71
}
trap cleanup EXIT
printf "CREATE ROLE %s LOGIN NOSUPERUSER NOCREATEROLE NOCREATEDB NOREPLICATION NOBYPASSRLS PASSWORD '%s';\n" "$owner" "$secret" |
  admin -q >/dev/null 2>&1
admin -qc "CREATE DATABASE $db OWNER $owner TEMPLATE template0;" >/dev/null 2>&1
identity_ok=$(read_owner psql -X -qAt -v ON_ERROR_STOP=1 2>"$scratch/preflight.err" <<'SQL'
SELECT (current_setting('server_version_num')='160016'
  AND current_setting('transaction_read_only')='on'
  AND current_setting('check_function_bodies')='on'
  AND current_setting('row_security')='on'
  AND current_user=session_user AND d.datdba=r.oid
  AND NOT (r.rolsuper OR r.rolbypassrls OR r.rolcreaterole OR r.rolcreatedb OR r.rolreplication)
  AND NOT EXISTS (SELECT FROM pg_auth_members WHERE member=r.oid)
  AND NOT EXISTS (SELECT FROM pg_stat_activity WHERE datid=d.oid AND pid<>pg_backend_pid())
  AND NOT EXISTS (SELECT FROM pg_namespace WHERE nspname NOT IN ('public','pg_catalog','pg_toast','information_schema'))
  AND NOT EXISTS (SELECT FROM pg_extension WHERE extname<>'plpgsql')
  AND NOT EXISTS (SELECT FROM pg_default_acl)
  AND NOT EXISTS (SELECT FROM pg_class WHERE relnamespace='public'::regnamespace)
  AND NOT EXISTS (SELECT FROM pg_type WHERE typnamespace='public'::regnamespace)
  AND NOT EXISTS (SELECT FROM pg_proc WHERE pronamespace='public'::regnamespace))
FROM pg_database d CROSS JOIN pg_roles r WHERE d.datname=current_database() AND r.rolname=current_user;
SQL
)
[[ $identity_ok == t ]] || exit 66
if [[ $phase == rollback ]]; then
  printf 'issue559_rollback_fixture=ordinary-owner-empty-pg16 head=%s migration_sha256=%s\n' "$EXPECTED_COMMIT_SHA" "$rollback_sha"
else
  printf 'issue559_candidate_fixture=ordinary-owner-empty-pg16 head=%s migration_sha256=%s\n' "$EXPECTED_COMMIT_SHA" "$migration_sha"
fi

mkdir -p "$scratch/prisma/migrations"
staged_migration=$migration
staged_fixture=$fixture
if [[ $phase == rollback ]]; then
  staged_migration=$rollback_migration
  staged_fixture=$rollback_fixture
fi
mkdir -p "$scratch/prisma/migrations/$staged_migration"
cp "$schema" "$scratch/prisma/schema.prisma"
cp "$lock" "$scratch/prisma/migrations/migration_lock.toml"
cp "$staged_fixture" "$scratch/prisma/migrations/$staged_migration/migration.sql"
migrate() {
  DATABASE_URL="postgresql://$owner:$secret@127.0.0.1:$port/$db?schema=public" \
    pnpm --filter @corrida/api exec prisma migrate "$@" --schema "$scratch/prisma/schema.prisma"
}
ledger() {
  read_owner psql -X -qAt -v ON_ERROR_STOP=1 <<'SQL'
SELECT jsonb_build_object('id',id,'name',migration_name,'checksum',checksum,'started',started_at,
  'finished',finished_at,'rolledBack',rolled_back_at,'steps',applied_steps_count,
  'logsSha256',encode(sha256(convert_to(logs,'UTF8')),'hex'))
FROM public._prisma_migrations ORDER BY migration_name COLLATE "C",id;
SQL
}
if [[ $phase == rollback ]]; then
  rollback_start=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
  if migrate deploy >/dev/null 2>&1; then
    echo 'issue559_rollback=unexpected-success'; exit 72
  fi
  rollback_end=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
  # The server can raise the intended error before Prisma can persist its log.
  # Stream only this authenticated, time-bounded container log; never print raw lines.
  docker logs --since "$rollback_start" --until "$rollback_end" "$CI_POSTGRES_CONTAINER_ID" 2>&1 |
    python3 -c 'import re, sys
db = sys.argv[1].encode("ascii")
if re.fullmatch(rb"i559_empty_[0-9a-f]{12}", db) is None:
    sys.exit(72)
pattern = re.compile(rb"[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3} UTC \[([0-9]+)\] ERROR:  Issue 559: intentional synthetic failure \[" + re.escape(db) + rb"\]")
count = sum(pattern.fullmatch(line.rstrip(b"\r\n")) is not None for line in sys.stdin.buffer)
sys.exit(0 if count == 1 else 72)
' "$db" || {
    echo 'issue559_rollback=unattributed-failure'; exit 72;
  }
  echo 'issue559_rollback_attribution=unique-tagged-server-error'
  ledger >"$scratch/ledger-rollback.jsonl"
  python3 scripts/verify-issue-559-synthetic-ledger.py rollback "$scratch/ledger-rollback.jsonl" "$rollback_migration" "$rollback_sha"
  rollback_ok=$(read_owner psql -X -qAt -v ON_ERROR_STOP=1 2>"$scratch/rollback-state.err" <<'SQL'
SELECT count(*)=1 AND bool_and(ledger.relowner=(SELECT oid FROM pg_roles WHERE rolname=current_user))
FROM pg_class ledger JOIN pg_type row_t ON row_t.oid=ledger.reltype AND row_t.typrelid=ledger.oid
JOIN pg_type array_t ON array_t.oid=row_t.typarray AND array_t.typelem=row_t.oid
WHERE ledger.relnamespace='public'::regnamespace AND ledger.relname='_prisma_migrations'
AND ledger.relkind='r' AND ledger.relpersistence='p' AND row_t.typnamespace=ledger.relnamespace
AND array_t.typnamespace=ledger.relnamespace AND row_t.typowner=ledger.relowner AND array_t.typowner=ledger.relowner
AND NOT EXISTS (SELECT FROM pg_class WHERE relnamespace=ledger.relnamespace AND relname NOT IN ('_prisma_migrations','_prisma_migrations_pkey'))
AND NOT EXISTS (SELECT FROM pg_type WHERE typnamespace=ledger.relnamespace AND oid NOT IN(row_t.oid,array_t.oid))
AND NOT EXISTS (SELECT FROM pg_proc WHERE pronamespace=ledger.relnamespace)
AND NOT EXISTS (SELECT FROM pg_namespace WHERE nspname NOT IN ('public','pg_catalog','pg_toast','information_schema'))
AND NOT EXISTS (SELECT FROM pg_extension WHERE extname<>'plpgsql');
SQL
)
  [[ $rollback_ok == t ]] || { echo 'issue559_rollback=partial-or-unverified'; exit 72; }
  echo 'issue559_rollback=intentional-failure-one-real-unapplied-ledger-zero-partial-objects'
  exit 0
fi
# Do not print raw Prisma logs containing internal SQL/URL or product nouns.
if ! migrate deploy >"$scratch/prisma-bootstrap.log" 2>&1; then
  code=$(sed -nE 's/^Error: (P[0-9]{4})[[:space:]]*$/\1/p' "$scratch/prisma-bootstrap.log" | head -1)
  state=$(sed -nE 's/^Database error code: ([0-9A-Z]{5})[[:space:]]*$/\1/p' "$scratch/prisma-bootstrap.log" | head -1)
  static_guard=unavailable
  if grep -Eq '^[[:space:]]*(ERROR:|Message:|Database error:)[[:space:]]*(ERROR:[[:space:]]*)?Issue 559: invalid Prisma ledger type pair[[:space:]]*$' "$scratch/prisma-bootstrap.log"; then
    static_guard=ledger-type-pair
  elif grep -Eq '^[[:space:]]*(ERROR:|Message:|Database error:)[[:space:]]*(ERROR:[[:space:]]*)?Issue 559: unexpected public catalog type[[:space:]]*$' "$scratch/prisma-bootstrap.log"; then
    static_guard=extra-public-type
  elif grep -Eq '^[[:space:]]*(ERROR:|Message:|Database error:)[[:space:]]*(ERROR:[[:space:]]*)?Issue 559: refusing non-fixture or non-empty lineage[[:space:]]*$' "$scratch/prisma-bootstrap.log"; then
    static_guard=fixture-or-lineage
  fi
  printf 'issue559_candidate_bootstrap=failed prisma=%s sqlstate=%s static_guard=%s\n' "${code:-unavailable}" "${state:-unavailable}" "$static_guard"
  if failed_state=$(read_owner psql -X -qAt -v ON_ERROR_STOP=1 2>"$scratch/failed-state.err" <<'SQL'
SELECT to_regclass('public._prisma_migrations') IS NOT NULL AS issue559_has_ledger \gset
\if :issue559_has_ledger
SELECT 'ledger=' || count(*) || ',failed=' ||
       count(*) FILTER (WHERE finished_at IS NULL AND rolled_back_at IS NULL)
FROM public._prisma_migrations;
\else
SELECT 'ledger=absent';
\endif
SELECT 'app-relations=' || count(*)
FROM pg_class WHERE relnamespace='public'::regnamespace
  AND relkind IN ('r','p','v','m') AND relname<>'_prisma_migrations';
SQL
  ); then
    printf '%s\n' "$failed_state" |
      grep -E '^(ledger=(absent|[0-9]+,failed=[0-9]+)|app-relations=[0-9]+)$' |
      sed 's/^/issue559_candidate_failure_state /' || true
  fi
  exit 67
fi
echo 'issue559_candidate_bootstrap=applied'
migrate status >"$scratch/prisma-status.log" 2>&1 || exit 68
ledger >"$scratch/ledger-applied.jsonl"
migrate deploy >"$scratch/prisma-noop.log" 2>&1 || exit 68
ledger >"$scratch/ledger-noop.jsonl"
cmp -s "$scratch/ledger-applied.jsonl" "$scratch/ledger-noop.jsonl" || exit 68
migrate status >"$scratch/prisma-final-status.log" 2>&1 || exit 68
printf 'issue559_candidate_status=up-to-date-and-noop-ledger-identical\n'
read_owner psql -X -qAt -v ON_ERROR_STOP=1 < scripts/collect-issue-559-reference.sql >"$scratch/catalog.json" 2>"$scratch/catalog.err" || {
  echo 'issue559_candidate_capture=catalog-unavailable'; exit 69;
}
read_owner pg_dump --schema-only --no-password >"$scratch/schema.sql" 2>"$scratch/schema.err" || {
  echo 'issue559_candidate_capture=schema-unavailable'; exit 69;
}
python3 scripts/verify-issue-559-empty-install.py "$scratch/ledger-noop.jsonl" "$scratch/catalog.json" "$scratch/schema.sql" "$owner" "$db"

# Existing strict reference match above remains a distinct prerequisite.
mkdir -p "$scratch/prisma/migrations/$upgrade_migration"
cp "$upgrade_fixture" "$scratch/prisma/migrations/$upgrade_migration/migration.sql"
migrate deploy >"$scratch/prisma-upgrade.log" 2>&1 || { echo 'issue559_upgrade=deploy-failed'; exit 72; }
ledger >"$scratch/ledger-upgraded.jsonl"
python3 scripts/verify-issue-559-synthetic-ledger.py upgrade "$scratch/ledger-noop.jsonl" "$scratch/ledger-upgraded.jsonl" "$migration" "$migration_sha" "$upgrade_migration" "$upgrade_sha"
migrate status >"$scratch/prisma-upgrade-status.log" 2>&1
witness() {
  read_owner psql -X -qAt -v ON_ERROR_STOP=1 -c "SELECT count(*)=1 AND bool_and(id=1) FROM public.issue559_upgrade_witness;" 2>"$scratch/witness.err"
}
[[ "$(witness)" == t ]] || exit 72
migrate deploy >"$scratch/prisma-upgrade-noop.log" 2>&1 || exit 72
ledger >"$scratch/ledger-upgrade-noop.jsonl"
cmp -s "$scratch/ledger-upgraded.jsonl" "$scratch/ledger-upgrade-noop.jsonl" || exit 72
[[ "$(witness)" == t ]] || exit 72
migrate status >"$scratch/prisma-upgrade-final-status.log" 2>&1
echo 'issue559_upgrade=prior-ledger-identical-next-ledger-applied-witness-noop'
)
set +e
run_case upgrade
upgrade_rc=$?
# Never continue if the first tagged fixture could not be proven removed.
[[ $upgrade_rc != 71 ]] || exit 71
run_case rollback
rollback_rc=$?
set -e
[[ $rollback_rc == 0 ]] || exit "$rollback_rc"
exit "$upgrade_rc"
