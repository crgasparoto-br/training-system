"""C1 read-only query projections and strict decoding for the future producer.

The actual trusted producer must obtain these observations in fresh isolated
sessions; applying this decoder to synthetic data is not a database proof.
No credentials, data rows, process launch or production target selection here.
"""
from __future__ import annotations

import hashlib
import json

from issue_559_c1_boundary import DIGEST, pattern, positive_int
from issue_559_c1_material import require

# Reuse the audited 60-facet query from the protected C0 integration as a
# *referenced source*, never its run, lease, authority or execution.
CENSUS_SOURCE_COMMIT = "2dfe833da88e5171308374c0f1c032faf1e2bb8d"
CENSUS_SOURCE_PATH = "scripts/ci/issue-559-disposable-catalog.mjs"
CENSUS_SOURCE_SHA256 = "2f664c912908561f0f176c293b9dc26fe9d710bd8d5fb1480bc80bd29dc5faee"
CATALOGS = tuple("""pg_namespace pg_extension pg_class pg_attribute pg_type pg_proc
pg_operator pg_collation pg_conversion pg_cast pg_constraint pg_trigger pg_policy pg_event_trigger
pg_ts_config pg_ts_config_map pg_ts_dict pg_ts_parser pg_ts_template pg_language pg_opfamily pg_opclass pg_am
pg_amop pg_amproc pg_range pg_enum pg_index pg_inherits pg_partitioned_table pg_attrdef pg_rewrite pg_sequence
pg_statistic_ext pg_default_acl pg_depend pg_description pg_seclabel pg_aggregate pg_transform pg_roles
pg_auth_members pg_parameter_acl pg_init_privs pg_shdescription pg_shseclabel pg_shdepend pg_database""".split())
ZERO_TABLES = tuple("""pg_subscription pg_foreign_server pg_foreign_data_wrapper pg_user_mapping pg_publication
pg_largeobject_metadata pg_db_role_setting pg_replication_origin pg_subscription_rel pg_publication_rel
pg_publication_namespace pg_foreign_table""".split())

READONLY = "BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY; SET LOCAL search_path=pg_catalog; SET LOCAL TIME ZONE 'UTC';"
END = "COMMIT;"
ADMIN_QUERY = """
SELECT pg_catalog.jsonb_build_object(
 'cluster',(pg_catalog.pg_control_system()).system_identifier::text,
 'database',d.datname,'databaseOid',d.oid::text,'owner',r.rolname,'ownerOid',r.oid::text,
 'postmasterStart',pg_catalog.pg_postmaster_start_time()::text,
 'version',pg_catalog.current_setting('server_version_num')::int,
 'readOnly',pg_catalog.current_setting('transaction_read_only')='on',
 'snapshot',pg_catalog.current_setting('transaction_isolation'),
 'localAdmin',current_user='postgres' AND session_user='postgres' AND pg_catalog.inet_server_addr() IS NULL,
 'capturedMs',floor(extract(epoch FROM pg_catalog.clock_timestamp())*1000)::bigint)
FROM pg_catalog.pg_database d JOIN pg_catalog.pg_roles r ON d.datdba=r.oid
WHERE d.datname=pg_catalog.current_database();
"""
OWNER_QUERY = """
SELECT pg_catalog.jsonb_build_object(
 'database',d.datname,'databaseOid',d.oid::text,'owner',r.rolname,'ownerOid',r.oid::text,
 'sessionOwner',session_user::text,'ownerOfDatabase',d.datdba=r.oid,'ownerCanLogin',r.rolcanlogin,
 'version',pg_catalog.current_setting('server_version_num')::int,
 'serverAddress',pg_catalog.host(pg_catalog.inet_server_addr()),'serverPort',pg_catalog.inet_server_port(),
 'postmasterStart',pg_catalog.pg_postmaster_start_time()::text,
 'readOnly',pg_catalog.current_setting('transaction_read_only')='on',
 'snapshot',pg_catalog.current_setting('transaction_isolation'),
 'roleFlags',pg_catalog.jsonb_build_object(
   'superuser',r.rolsuper,'createdb',r.rolcreatedb,'createrole',r.rolcreaterole,
   'replication',r.rolreplication,'bypassrls',r.rolbypassrls),
 'membershipCount',(SELECT count(*) FROM pg_catalog.pg_auth_members WHERE member=r.oid OR roleid=r.oid),
 'otherSessions',(SELECT count(*) FROM pg_catalog.pg_stat_activity WHERE datid=d.oid AND pid<>pg_catalog.pg_backend_pid()),
 'ledgerPresent',pg_catalog.to_regclass('public._prisma_migrations') IS NOT NULL,
 'capturedMs',floor(extract(epoch FROM pg_catalog.clock_timestamp())*1000)::bigint)
FROM pg_catalog.pg_database d JOIN pg_catalog.pg_roles r ON r.rolname=current_user
WHERE d.datname=pg_catalog.current_database();
"""
# Use only after the same read-only owner snapshot confirms a present ledger.
# Hash failure logs in SQL; do not output their content. No app/user rows.
LEDGER_QUERY = """
SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
 'id',id,'name',migration_name,'checksum',checksum,
 'started',started_at,'finished',finished_at,'rolledBack',rolled_back_at,
 'steps',applied_steps_count,'logsSha256',CASE WHEN logs IS NULL THEN NULL
 ELSE pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(logs,'UTF8')),'hex') END)
 ORDER BY started_at,id COLLATE "C"),'[]'::jsonb)
FROM public._prisma_migrations;
"""
COMMON = {"database", "databaseOid", "owner", "ownerOid", "postmasterStart",
          "version", "readOnly", "snapshot", "capturedMs"}
ADMIN_KEYS = COMMON | {"cluster", "localAdmin"}
OWNER_KEYS = COMMON | {"sessionOwner", "ownerOfDatabase", "ownerCanLogin",
                       "serverAddress", "serverPort", "roleFlags", "membershipCount",
                       "otherSessions", "ledgerPresent"}

def exact(x, keys):
    return type(x) is dict and set(x) == set(keys)

def parse_json(raw):
    require(type(raw) is bytes and 0 < len(raw) <= 1_000_000, "invalid response size")
    def pairs(values):
        x = {}
        for key, value in values:
            require(key not in x, "duplicate JSON key")
            x[key] = value
        return x
    def constant(_):
        raise ValueError("non-finite JSON number")
    return json.loads(raw.decode("utf-8"), object_pairs_hook=pairs, parse_constant=constant)

def verify_census_source(raw):
    require(type(raw) is bytes and hashlib.sha256(raw).hexdigest() == CENSUS_SOURCE_SHA256,
            "wrong census query source")

def census_digest(census):
    require(exact(census, CATALOGS + ZERO_TABLES), "incomplete census")
    for key in CATALOGS:
        item = census[key]
        require(exact(item, {"count", "sha256"}) and type(item["count"]) is int
                and item["count"] >= 0 and pattern(DIGEST, item["sha256"]), "invalid census facet")
    require(all(type(census[key]) is int and census[key] == 0 for key in ZERO_TABLES),
            "unexpected catalog object")
    return hashlib.sha256(json.dumps(census, sort_keys=True, separators=(",", ":")).encode()).hexdigest()

def assemble(admin, owner, census, ledger, now):
    """Join independently captured admin/owner identity, never expected strings.

    The producer has to run the exact source query in a read-only transaction
    on the same isolated instance and validate boundaries before and after.
    """
    require(exact(admin, ADMIN_KEYS) and exact(owner, OWNER_KEYS), "incomplete identity")
    require(admin["localAdmin"] is True and owner["ownerOfDatabase"] is True
            and owner["ownerCanLogin"] is True, "untrusted role or ownership")
    require(all(admin[key] == owner[key] for key in COMMON - {"capturedMs"}), "admin/owner mismatch")
    for obs in (admin, owner):
        require(obs["readOnly"] is True and obs["snapshot"] == "repeatable read"
                and positive_int(obs["capturedMs"]) and positive_int(now)
                and 0 <= now - obs["capturedMs"] <= 10000, "stale or mutable observation")
    require(type(owner["membershipCount"]) is int and owner["membershipCount"] == 0,
            "unexpected role membership")
    present = owner["ledgerPresent"]
    require(type(present) is bool and ((present and type(ledger) is list) or
            (not present and ledger is None)), "inconsistent ledger existence")
    # Boundary module further checks identity, version, flags, sessions, freshness,
    # phase-specific ledger and exact catalog digest against control/prior snapshots.
    return {key: owner[key] for key in COMMON | {"sessionOwner", "serverAddress",
              "serverPort", "roleFlags", "otherSessions"}} | {
        "cluster": admin["cluster"], "memberships": [], "ledger": ledger,
        "catalogDigest": census_digest(census)}
