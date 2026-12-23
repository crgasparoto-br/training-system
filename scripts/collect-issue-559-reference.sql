BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
-- Build only COUNT(*) projections with quoted names from the same read-only snapshot.
SELECT string_agg(format('SELECT %L AS table_key, count(*)::bigint AS n FROM ONLY %I.%I',
       n.nspname || '.' || c.relname, n.nspname, c.relname), ' UNION ALL '
       ORDER BY n.nspname COLLATE "C", c.relname COLLATE "C") AS issue559_count_select
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname NOT LIKE 'pg_%' AND n.nspname <> 'information_schema'
  AND c.relkind IN ('r','p')
  AND NOT (n.nspname='public' AND c.relname='_prisma_migrations')
\gset
SELECT jsonb_build_object(
  'identity', (SELECT jsonb_build_object('database', current_database(), 'session', session_user,
    'current', current_user, 'serverVersion', current_setting('server_version_num')::int,
    'readOnly', current_setting('transaction_read_only') = 'on',
    'owner', pg_get_userbyid(d.datdba), 'superuser', r.rolsuper)
    FROM pg_database d CROSS JOIN pg_roles r WHERE d.datname=current_database() AND r.rolname=current_user),
  'ledger', (SELECT jsonb_agg(jsonb_build_object('name', migration_name, 'checksum', checksum,
    'startedAt', started_at, 'finishedAt', finished_at, 'rolledBackAt', rolled_back_at,
    'appliedSteps', applied_steps_count) ORDER BY migration_name COLLATE "C") FROM public._prisma_migrations),
  'roles', (SELECT jsonb_agg(jsonb_build_object('name', rolname, 'superuser', rolsuper, 'inherit', rolinherit,
    'createRole', rolcreaterole, 'createDb', rolcreatedb, 'canLogin', rolcanlogin,
    'replication', rolreplication, 'bypassRls', rolbypassrls) ORDER BY rolname COLLATE "C") FROM pg_roles),
  'memberships', (SELECT coalesce(jsonb_agg(jsonb_build_object('role', pg_get_userbyid(roleid),
    'member', pg_get_userbyid(member), 'grantor', pg_get_userbyid(grantor), 'admin', admin_option,
    'inherit', inherit_option, 'set', set_option) ORDER BY pg_get_userbyid(roleid)::text COLLATE "C",
    pg_get_userbyid(member)::text COLLATE "C", pg_get_userbyid(grantor)::text COLLATE "C"),'[]'::jsonb) FROM pg_auth_members),
  'databaseAcl', (SELECT datacl FROM pg_database WHERE datname=current_database()),
  'schemaAcl', (SELECT coalesce(jsonb_agg(jsonb_build_object('schema', nspname, 'owner', pg_get_userbyid(nspowner),
    'acl', nspacl) ORDER BY nspname COLLATE "C"),'[]'::jsonb) FROM pg_namespace
    WHERE nspname NOT LIKE 'pg_%' AND nspname <> 'information_schema'),
  'defaultAcl', (SELECT coalesce(jsonb_agg(jsonb_build_object('schema', n.nspname, 'owner', pg_get_userbyid(a.defaclrole),
    'kind', a.defaclobjtype, 'acl', a.defaclacl) ORDER BY pg_get_userbyid(a.defaclrole)::text COLLATE "C",
    n.nspname COLLATE "C", a.defaclobjtype),'[]'::jsonb) FROM pg_default_acl a LEFT JOIN pg_namespace n ON n.oid=a.defaclnamespace),
  'relationAcl', (SELECT coalesce(jsonb_agg(jsonb_build_object('schema', n.nspname, 'name', c.relname, 'kind', c.relkind,
    'owner', pg_get_userbyid(c.relowner), 'acl', c.relacl, 'rls', c.relrowsecurity, 'forceRls', c.relforcerowsecurity)
    ORDER BY n.nspname COLLATE "C",c.relname COLLATE "C"),'[]'::jsonb)
    FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname NOT LIKE 'pg_%' AND n.nspname <> 'information_schema' AND c.relkind IN ('r','p','v','m','f','S')),
  'routines', (SELECT coalesce(jsonb_agg(jsonb_build_object('schema', n.nspname, 'name', p.proname,
    'args', pg_get_function_identity_arguments(p.oid), 'owner', pg_get_userbyid(p.proowner), 'acl', p.proacl,
    'securityDefiner', p.prosecdef, 'config', p.proconfig, 'language', l.lanname, 'volatility', p.provolatile)
    ORDER BY n.nspname COLLATE "C",p.proname COLLATE "C",pg_get_function_identity_arguments(p.oid) COLLATE "C"),'[]'::jsonb)
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace JOIN pg_language l ON l.oid=p.prolang
    WHERE n.nspname NOT LIKE 'pg_%' AND n.nspname <> 'information_schema'),
  'policies', (SELECT coalesce(jsonb_agg(to_jsonb(p) ORDER BY schemaname COLLATE "C",
    tablename COLLATE "C",policyname COLLATE "C"),'[]'::jsonb) FROM pg_policies p
    WHERE schemaname NOT LIKE 'pg_%' AND schemaname <> 'information_schema'),
  'triggers', (SELECT coalesce(jsonb_agg(jsonb_build_object('schema', n.nspname, 'table', c.relname,
    'name', t.tgname, 'enabled', t.tgenabled, 'definition', pg_get_triggerdef(t.oid,false))
    ORDER BY n.nspname COLLATE "C",c.relname COLLATE "C",t.tgname COLLATE "C"),'[]'::jsonb)
    FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE NOT t.tgisinternal AND n.nspname NOT LIKE 'pg_%' AND n.nspname <> 'information_schema'),
  'extensions', (SELECT jsonb_agg(jsonb_build_object('name', e.extname, 'version', e.extversion, 'schema', n.nspname)
    ORDER BY e.extname COLLATE "C") FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace),
  'appTableCountRlsActive', (SELECT coalesce(jsonb_agg(n.nspname||'.'||c.relname ORDER BY n.nspname COLLATE "C",
    c.relname COLLATE "C"),'[]'::jsonb) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname NOT LIKE 'pg_%' AND n.nspname <> 'information_schema' AND c.relkind IN ('r','p')
      AND NOT (n.nspname='public' AND c.relname='_prisma_migrations') AND row_security_active(c.oid)),
  'appTableRowCounts', (SELECT jsonb_object_agg(table_key,n) FROM (:issue559_count_select) AS fixture_counts),
  'sourceGlobalProtocols', (SELECT jsonb_agg(jsonb_build_object('id', id, 'code', code, 'version', version, 'name', name,
    'status', status, 'definition', "definitionSnapshot", 'reference', reference,
    'hasApproval', ("approvedAt" IS NOT NULL OR "approvedByUserId" IS NOT NULL)) ORDER BY code COLLATE "C",version)
    FROM public."AdipometryProtocol" WHERE (id,code,version) IN (
      ('adpt_protocol_guedes_adult_v1','GUEDES_ADULT',1),
      ('adpt_protocol_guedes_1991_adult_young_v1','GUEDES_1991_ADULT_YOUNG',1),
      ('adpt_protocol_slaughter_v1','SLAUGHTER',1)
    ))
);
COMMIT;
