-- Experimental C1 failure on the SAME successfully initialized and upgraded database.
BEGIN;
DO $c1_guard$
BEGIN
  IF current_database() !~ '^i559_empty_[0-9a-f]{12}$'
     OR current_user !~ '^i559_owner_[0-9a-f]{12}$'
     OR right(current_database(), 12) <> right(current_user, 12)
     OR current_user <> session_user
     OR current_setting('server_version_num') <> '160016'
     OR NOT EXISTS (
       SELECT FROM pg_catalog.pg_roles r JOIN pg_catalog.pg_database d ON d.datdba=r.oid
       WHERE r.rolname=current_user AND d.datname=current_database()
         AND NOT (r.rolsuper OR r.rolbypassrls OR r.rolcreaterole OR r.rolcreatedb OR r.rolreplication)
     )
     OR EXISTS (SELECT FROM pg_catalog.pg_auth_members m JOIN pg_catalog.pg_roles r ON r.oid=m.member WHERE r.rolname=current_user)
     OR (SELECT count(*) FROM public._prisma_migrations) <> 3
     OR (SELECT count(*) FROM public._prisma_migrations WHERE migration_name='20261223010000_issue_559_empty_install_v4'
          AND checksum='b6a3e1ae1d81191a58c85589bdf11f41695d42059fae707f17fba32c028c8739'
          AND finished_at IS NOT NULL AND rolled_back_at IS NULL AND applied_steps_count=1) <> 1
     OR (SELECT count(*) FROM public._prisma_migrations WHERE migration_name='20261228083000_issue_559_c1_upgrade'
          AND checksum='074dc5cd69edec56af86522f39b035f106df569f1870c909ca322fa4942a288f' AND finished_at IS NOT NULL AND rolled_back_at IS NULL AND applied_steps_count=1) <> 1
     OR (SELECT count(*) FROM public._prisma_migrations WHERE migration_name='20261228083100_issue_559_c1_failed_upgrade'
          AND finished_at IS NULL AND rolled_back_at IS NULL AND applied_steps_count=0) <> 1
     OR (SELECT count(*) FROM public.issue559_c1_witness) <> 1
     OR NOT EXISTS (SELECT FROM public.issue559_c1_witness WHERE id=1 AND value='synthetic-original')
  THEN RAISE EXCEPTION 'Issue 559 C1: invalid isolated failed-upgrade identity or ledger'; END IF;
END;
$c1_guard$;
CREATE TABLE public.issue559_c1_rollback_witness (id integer PRIMARY KEY);
INSERT INTO public.issue559_c1_rollback_witness VALUES (1);
UPDATE public.issue559_c1_witness SET value='synthetic-mutated' WHERE id=1;
DO $intentional_failure$
BEGIN
  RAISE EXCEPTION USING ERRCODE='P0001', MESSAGE='Issue 559 C1: intentional upgrade failure [' || current_database() || ']';
END;
$intentional_failure$;
COMMIT;
