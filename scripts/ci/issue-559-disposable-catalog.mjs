// #559 C0: fixed SQL catalog metadata only; no process, URL, data-row reads or secrets.
import {createHash} from 'node:crypto';
export const need=(v,r)=>{if(!v)throw Error('C0:'+r);};
export const sha=b=>createHash('sha256').update(b).digest('hex');
export const exact=(x,ks)=>x&&typeof x==='object'&&!Array.isArray(x)&&Object.keys(x).length===ks.length&&ks.every(k=>Object.hasOwn(x,k));
const nat=n=>Number.isSafeInteger(n)&&n>=0;
const oid=s=>typeof s==='string'&&/^[1-9][0-9]{0,9}$/.test(s);
const exactOid=x=>exact(x,['cluster','databaseOid','ownerOid','database','owner'])&&typeof x.cluster==='string'&&/^[1-9][0-9]{10,24}$/.test(x.cluster)&&oid(x.databaseOid)&&oid(x.ownerOid)&&/^i559_empty_[a-f0-9]{12}$/.test(x.database)&&/^i559_owner_[a-f0-9]{12}$/.test(x.owner)&&x.database.slice(-12)===x.owner.slice(-12);
export const localInspectionQuery = String.raw`
SELECT pg_catalog.jsonb_build_object(
  'database',pg_catalog.current_database(),
  'owner',current_user::text,
  'sessionOwner',session_user::text,
  'sessionPid',pg_catalog.pg_backend_pid(),
  'serverAddress',pg_catalog.host(pg_catalog.inet_server_addr()),
  'serverPort',pg_catalog.inet_server_port(),
  'capturedAtMs',floor(extract(epoch FROM pg_catalog.clock_timestamp())*1000)::bigint,
  'databaseOid',d.oid::text,
  'ownerOid',r.oid::text,
  'ownerOfDatabase',d.datdba=r.oid,
  'sessionReadOnly',pg_catalog.current_setting('transaction_read_only')='on',
  'snapshotIsolation',pg_catalog.current_setting('transaction_isolation'),
  'serverVersionNum',pg_catalog.current_setting('server_version_num')::int,
  'checkFunctionBodies',pg_catalog.current_setting('check_function_bodies')='on',
  'rowSecurity',pg_catalog.current_setting('row_security')='on',
  'ownerElevated',r.rolsuper OR r.rolcreatedb OR r.rolcreaterole OR r.rolreplication OR r.rolbypassrls,
  'ownerCanLogin',r.rolcanlogin,
  'ownerMemberships',(SELECT count(*) FROM pg_catalog.pg_auth_members WHERE member=r.oid OR roleid=r.oid),
  'otherLoginRoles',(SELECT count(*) FROM pg_catalog.pg_roles WHERE rolcanlogin AND rolname NOT IN ('postgres',current_user)),
  'adminRoleShape',(SELECT count(*)=1 AND bool_and(rolsuper AND rolcanlogin) FROM pg_catalog.pg_roles WHERE rolname='postgres'),
  'unexpectedSuperusers',(SELECT count(*) FROM pg_catalog.pg_roles WHERE rolsuper AND rolname<>'postgres'),
  'otherSessions',(SELECT count(*) FROM pg_catalog.pg_stat_activity WHERE datid=d.oid AND pid<>pg_catalog.pg_backend_pid()),
  'databaseAclDefault',d.datacl IS NULL,
  'publicSchemaBaseline',(SELECT count(*)=1 AND bool_and(
    n.nspowner=(SELECT oid FROM pg_catalog.pg_roles WHERE rolname='pg_database_owner')
    AND (SELECT pg_catalog.jsonb_agg(x::text ORDER BY x::text COLLATE "C") FROM pg_catalog.unnest(n.nspacl) x)
      ='["=U/pg_database_owner","pg_database_owner=UC/pg_database_owner"]'::jsonb
  ) FROM pg_catalog.pg_namespace n WHERE nspname='public'),
  'unexpectedSchemas',(SELECT count(*) FROM pg_catalog.pg_namespace WHERE nspname NOT IN ('public','pg_catalog','pg_toast','information_schema')),
  'unexpectedExtensions',(SELECT count(*) FROM pg_catalog.pg_extension WHERE extname<>'plpgsql'),
  'plpgsqlPresent',(SELECT count(*)=1 FROM pg_catalog.pg_extension WHERE extname='plpgsql'),
  'defaultAcls',(SELECT count(*) FROM pg_catalog.pg_default_acl),
  'publicRelations',(SELECT count(*) FROM pg_catalog.pg_class WHERE relnamespace='public'::regnamespace),
  'publicTypes',(SELECT count(*) FROM pg_catalog.pg_type WHERE typnamespace='public'::regnamespace),
  'publicRoutines',(SELECT count(*) FROM pg_catalog.pg_proc WHERE pronamespace='public'::regnamespace),
  'ledgerAbsent',pg_catalog.to_regclass('public._prisma_migrations') IS NULL,
  'publicOperators',(SELECT count(*) FROM pg_catalog.pg_operator WHERE oprnamespace='public'::regnamespace),
  'publicCollations',(SELECT count(*) FROM pg_catalog.pg_collation WHERE collnamespace='public'::regnamespace),
  'publicConversions',(SELECT count(*) FROM pg_catalog.pg_conversion WHERE connamespace='public'::regnamespace),
  'publicTextSearchObjects',(
    (SELECT count(*) FROM pg_catalog.pg_ts_config WHERE cfgnamespace='public'::regnamespace)+
    (SELECT count(*) FROM pg_catalog.pg_ts_dict WHERE dictnamespace='public'::regnamespace)+
    (SELECT count(*) FROM pg_catalog.pg_ts_parser WHERE prsnamespace='public'::regnamespace)+
    (SELECT count(*) FROM pg_catalog.pg_ts_template WHERE tmplnamespace='public'::regnamespace)),
  'publicOperatorFamilies',(SELECT count(*) FROM pg_catalog.pg_opfamily WHERE opfnamespace='public'::regnamespace),
  'publicOperatorClasses',(SELECT count(*) FROM pg_catalog.pg_opclass WHERE opcnamespace='public'::regnamespace),
  'publicStatisticsExt',(SELECT count(*) FROM pg_catalog.pg_statistic_ext WHERE stxnamespace='public'::regnamespace),
  'publicConstraints',(SELECT count(*) FROM pg_catalog.pg_constraint WHERE connamespace='public'::regnamespace),
  'eventTriggers',(SELECT count(*) FROM pg_catalog.pg_event_trigger),
  'foreignServers',(SELECT count(*) FROM pg_catalog.pg_foreign_server),
  'foreignWrappers',(SELECT count(*) FROM pg_catalog.pg_foreign_data_wrapper),
  'publications',(SELECT count(*) FROM pg_catalog.pg_publication),
  'largeObjects',(SELECT count(*) FROM pg_catalog.pg_largeobject_metadata),
  'dbRoleSettings',(SELECT count(*) FROM pg_catalog.pg_db_role_setting WHERE setdatabase=d.oid OR setrole=r.oid)
) AS observation
FROM pg_catalog.pg_database d JOIN pg_catalog.pg_roles r ON r.rolname=current_user
WHERE d.datname=pg_catalog.current_database();
`;
export const COUNT_KEYS=['ownerMemberships','otherLoginRoles','unexpectedSuperusers','otherSessions','unexpectedSchemas','unexpectedExtensions','defaultAcls','publicRelations','publicTypes','publicRoutines','publicOperators','publicCollations','publicConversions','publicTextSearchObjects','publicOperatorFamilies','publicOperatorClasses','publicStatisticsExt','publicConstraints','eventTriggers','foreignServers','foreignWrappers','publications','largeObjects','dbRoleSettings'];
export const TRUE_KEYS=['ownerOfDatabase','sessionReadOnly','checkFunctionBodies','rowSecurity','ownerCanLogin','adminRoleShape','databaseAclDefault','publicSchemaBaseline','plpgsqlPresent','ledgerAbsent'];
const OBS_KEYS=['database','owner','sessionOwner','sessionPid','serverAddress','serverPort','capturedAtMs','databaseOid','ownerOid','snapshotIsolation','serverVersionNum','ownerElevated',...COUNT_KEYS,...TRUE_KEYS];
/** Query projection checks, NOT execution permission. */
export function inspectObservationShape(obs,target){
 need(exact(obs,OBS_KEYS)&&exactOid(target),'query-result-incomplete');
 need(obs.database===target.database&&obs.owner===target.owner&&obs.sessionOwner===target.owner&&
   obs.databaseOid===target.databaseOid&&obs.ownerOid===target.ownerOid,'sql-target-identity');
 need(obs.snapshotIsolation==='repeatable read'&&obs.serverVersionNum===160016&&nat(obs.sessionPid)&&obs.sessionPid>0&&obs.serverAddress==='127.0.0.1'&&obs.serverPort===5432&&nat(obs.capturedAtMs),'sql-version-or-snapshot');
 need(obs.ownerElevated===false&&TRUE_KEYS.every(k=>obs[k]===true)&&COUNT_KEYS.every(k=>nat(obs[k])&&obs[k]===0),'sql-not-pristine');
 return Object.freeze({state:'pristine-shape-only',executionAuthorized:false});
}

// Rows are converted to deterministic *hashes server-side*; no catalog body/credentials uploaded.
// Projection excludes physical/statistical churn from pg_class and excludes database-specific ids from db row/shared dependencies.
// Control and target cloned from same pristine template0, same owner, verified fresh; any difference fails.
export const CATALOGS={
 pg_namespace:'*',pg_extension:'*',pg_class:"oid,relname,relnamespace,reltype,reloftype,relowner,relam,reltablespace,relkind,relpersistence,relispartition,relrowsecurity,relforcerowsecurity,relreplident,relacl,reloptions",
 pg_attribute:'*',pg_type:'*',pg_proc:'*',pg_operator:'*',pg_collation:'*',pg_conversion:'*',pg_cast:'*',pg_constraint:'*',pg_trigger:'*',pg_policy:'*',pg_event_trigger:'*',
 pg_ts_config:'*',pg_ts_config_map:'*',pg_ts_dict:'*',pg_ts_parser:'*',pg_ts_template:'*',pg_language:'*',pg_opfamily:'*',pg_opclass:'*',pg_am:'*',
 pg_amop:'*',pg_amproc:'*',pg_range:'*',pg_enum:'*',pg_index:'*',pg_inherits:'*',pg_partitioned_table:'*',pg_attrdef:'*',pg_rewrite:'*',pg_sequence:'*',
 pg_statistic_ext:'*',pg_default_acl:'*',pg_depend:'*',pg_description:'*',pg_seclabel:'*',pg_aggregate:'*',pg_transform:'*',
 // pg_roles NEVER pg_authid/password. Use no rolpassword column.
 pg_roles:'oid,rolname,rolsuper,rolinherit,rolcreaterole,rolcreatedb,rolcanlogin,rolreplication,rolconnlimit,rolvaliduntil,rolbypassrls,rolconfig',
 pg_auth_members:'*',
 pg_parameter_acl:'*',pg_init_privs:'*',pg_shdescription:'*',pg_shseclabel:'*',
 pg_shdepend:"CASE WHEN dbid=0 THEN 'global' ELSE 'this_db' END AS db_scope,classid,objid,objsubid,refclassid,refobjid,deptype FROM pg_catalog.pg_shdepend WHERE dbid=0 OR dbid=(SELECT oid FROM pg_catalog.pg_database WHERE datname=pg_catalog.current_database())",
 pg_database:"datdba,encoding,datlocprovider,datistemplate,datallowconn,datconnlimit,dattablespace,datcollate,datctype,daticulocale,daticurules,datcollversion,datacl FROM pg_catalog.pg_database WHERE datname=pg_catalog.current_database()"
};
export const zeroTables=['pg_subscription','pg_foreign_server','pg_foreign_data_wrapper','pg_user_mapping','pg_publication','pg_largeobject_metadata','pg_db_role_setting','pg_replication_origin','pg_subscription_rel','pg_publication_rel','pg_publication_namespace','pg_foreign_table'];
function digestPart(name,cols){
 const body=cols.includes(' FROM pg_catalog.')?'SELECT '+cols:'SELECT '+cols+' FROM pg_catalog.'+name;
 return "'"+name+"',(SELECT pg_catalog.jsonb_build_object('count',count(*),'sha256',pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(COALESCE(pg_catalog.string_agg(pg_catalog.to_jsonb(t)::text,E'\\n' ORDER BY pg_catalog.to_jsonb(t)::text COLLATE \"C\"),''),'UTF8')),'hex')) FROM ("+body+") t)";
}
const censusParts=[...Object.entries(CATALOGS).map(([n,c])=>digestPart(n,c)),...zeroTables.map(n=>"'"+n+"',(SELECT count(*) FROM pg_catalog."+n+")")];
export const censusQuery='SELECT '+[censusParts.slice(0,25),censusParts.slice(25)].map(a=>'pg_catalog.jsonb_build_object('+a.join(',')+')').join(' || ')+';';
const DIG=/^[a-f0-9]{64}$/;
export function validateCensus(x){
 need(exact(x,[...Object.keys(CATALOGS),...zeroTables]),'census-shape');
 for(const k of Object.keys(CATALOGS))need(exact(x[k],['count','sha256'])&&nat(x[k].count)&&DIG.test(x[k].sha256),'census-field');
 need(zeroTables.every(k=>x[k]===0),'unexpected-catalog-object');
 // Canonical order fixed by source list, not arbitrary JSON object insertion order.
 return sha(Buffer.from(JSON.stringify(Object.fromEntries([...Object.keys(CATALOGS),...zeroTables].map(k=>[k,x[k]])))));
}
export function compareCensus(control,target){const a=validateCensus(control),b=validateCensus(target);need(a===b,'census-mismatch');return a;}
export function normalizeFreshSchemaDump(text){
 need(typeof text==='string'&&text.length<=1000000,'dump-shape');
 const starts=[...text.matchAll(/^\\restrict ([A-Za-z0-9]+)$/gm)],ends=[...text.matchAll(/^\\unrestrict ([A-Za-z0-9]+)$/gm)];
 need(starts.length===1&&ends.length===1&&starts[0][1]===ends[0][1],'dump-meta-shape');
 // Pristine template only. No user CREATE/ALTER object statements expected; standard session SETs and ACL/schema scaffolding only.
 const n=text.replace(starts[0][0],'\\restrict <BOUND>').replace(ends[0][0],'\\unrestrict <BOUND>');
 need(!/^CREATE (?:TABLE|VIEW|FUNCTION|TYPE|SCHEMA|EXTENSION) /m.test(n),'non-pristine-dump');
 return sha(Buffer.from(n));
}
export function parseJsonLines(text,count){
 need(typeof text==='string'&&text.length<=1000000,'result-size');
 const lines=text.trim().split('\n');need(lines.length===count,'result-lines');
 try{return lines.map(s=>JSON.parse(s));}catch{throw Error('C0:result-json');}
}
export function inspectPair(a,b,target){
 inspectObservationShape(a,target);inspectObservationShape(b,target);
 need(a.sessionPid===b.sessionPid&&b.capturedAtMs>=a.capturedAtMs&&b.capturedAtMs-a.capturedAtMs<=10000,'snapshot-session-race');
 const {capturedAtMs:_,...one}=a,{capturedAtMs:__,...two}=b;
 const keys=OBS_KEYS.filter(k=>k!=='capturedAtMs');
 need(keys.every(k=>one[k]===two[k]),'snapshot-drift');
 return {snapshotCount:2,readOnly:true,ledgerAbsent:true,executionAuthorized:false};
}
export const IDENTITY_SQL=String.raw`SELECT pg_catalog.jsonb_build_object('cluster',(pg_catalog.pg_control_system()).system_identifier::text,'databaseOid',d.oid::text,'ownerOid',r.oid::text,'database',d.datname,'owner',r.rolname) FROM pg_catalog.pg_database d JOIN pg_catalog.pg_roles r ON d.datdba=r.oid WHERE d.datname=pg_catalog.current_database();`;

export const ADMIN_READY_SQL=String.raw`SELECT pg_catalog.jsonb_build_object('cluster',(pg_catalog.pg_control_system()).system_identifier::text,'database',pg_catalog.current_database(),'databaseOid',d.oid::text,'owner',current_user::text,'sessionOwner',session_user::text,'roleOid',r.oid::text,'superuser',r.rolsuper,'backendPid',pg_catalog.pg_backend_pid(),'postmasterStarted',pg_catalog.pg_postmaster_start_time()::text,'version',pg_catalog.current_setting('server_version_num')::int,'socketSession',pg_catalog.inet_server_addr() IS NULL,'listenAddresses',pg_catalog.current_setting('listen_addresses'),'port',pg_catalog.current_setting('port')::int) FROM pg_catalog.pg_database d JOIN pg_catalog.pg_roles r ON r.rolname=current_user WHERE d.datname=pg_catalog.current_database();`;
export function checkAdminReady(a,b){
 const keys=['cluster','database','databaseOid','owner','sessionOwner','roleOid','superuser','backendPid','postmasterStarted','version','socketSession','listenAddresses','port'];
 for(const x of [a,b])need(exact(x,keys)&&/^[1-9][0-9]{10,24}$/.test(x.cluster)&&oid(x.databaseOid)&&oid(x.roleOid)&&x.database==='postgres'&&x.owner==='postgres'&&x.sessionOwner==='postgres'&&x.superuser===true&&x.socketSession===true&&x.version===160016&&x.listenAddresses==='127.0.0.1'&&x.port===5432&&Number.isSafeInteger(x.backendPid)&&x.backendPid>0&&typeof x.postmasterStarted==='string'&&x.postmasterStarted.length>0,'admin-final-identity');
 need(keys.filter(k=>k!=='backendPid').every(k=>a[k]===b[k]),'admin-postmaster-drift');return {cluster:a.cluster,databaseOid:a.databaseOid,roleOid:a.roleOid,postmasterStarted:a.postmasterStarted,version:a.version,tcpReady:true,localAuthenticated:true};
}
