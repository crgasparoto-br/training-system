BEGIN;
-- Synthetic fixture only; explicit ordinary owner, matched disposable database and own ledger.
DO $fixture_guard$
BEGIN
  IF current_database() !~ '^i559_empty_[0-9a-f]{12}$'
     OR current_user !~ '^i559_owner_[0-9a-f]{12}$'
     OR current_database() !~ (right(current_user,12) || '$')
     OR session_user <> current_user
     OR NOT EXISTS (SELECT FROM pg_catalog.pg_roles r JOIN pg_catalog.pg_database d ON d.datdba=r.oid
                    WHERE r.rolname=current_user AND d.datname=current_database()
                      AND NOT (r.rolsuper OR r.rolbypassrls OR r.rolcreaterole OR r.rolcreatedb OR r.rolreplication))
     OR current_setting('server_version_num') <> '160016'
     OR EXISTS (SELECT FROM pg_catalog.pg_auth_members m JOIN pg_catalog.pg_roles r ON r.oid=m.member WHERE r.rolname=current_user)
     OR (SELECT count(*) FROM public._prisma_migrations) <> 2
     OR (SELECT count(*) FROM public._prisma_migrations WHERE migration_name='20261223010000_issue_559_empty_install_v4' AND checksum='b6a3e1ae1d81191a58c85589bdf11f41695d42059fae707f17fba32c028c8739' AND finished_at IS NOT NULL AND rolled_back_at IS NULL AND applied_steps_count=1) <> 1
     OR (SELECT count(*) FROM public._prisma_migrations WHERE migration_name='20261223011000_issue_559_synthetic_upgrade' AND finished_at IS NULL AND rolled_back_at IS NULL AND applied_steps_count=0) <> 1
  THEN RAISE EXCEPTION 'Issue 559: synthetic fixture guard'; END IF;
END;
$fixture_guard$;
CREATE TABLE public.issue559_upgrade_witness (id integer PRIMARY KEY CHECK (id=1));
INSERT INTO public.issue559_upgrade_witness VALUES (1);
COMMIT;
