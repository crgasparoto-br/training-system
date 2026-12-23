import test from 'node:test';
import assert from 'node:assert/strict';
import {validateContext,checkImage,checkIsolation,PIN,runReview} from './issue-559-disposable-preflight.mjs';
import {inspectPair,inspectObservationShape,compareCensus,validateCensus,normalizeFreshSchemaDump,parseJsonLines,CATALOGS,zeroTables,COUNT_KEYS,TRUE_KEYS,censusQuery,localInspectionQuery} from './issue-559-disposable-catalog.mjs';
const c={GITHUB_REPOSITORY:'crgasparoto-br/training-system',GITHUB_EVENT_NAME:'workflow_dispatch',GITHUB_REF:'refs/heads/main',GITHUB_REF_PROTECTED:'true',RUNNER_ENVIRONMENT:'github-hosted',RUNNER_OS:'Linux',RUNNER_ARCH:'X64',GITHUB_SHA:'a'.repeat(40),GITHUB_WORKFLOW_SHA:'a'.repeat(40),GITHUB_WORKFLOW_REF:'crgasparoto-br/training-system/.github/workflows/issue-559-disposable-preflight.yml@refs/heads/main',GITHUB_RUN_ID:'1234',GITHUB_RUN_ATTEMPT:'1',GITHUB_WORKSPACE:'/work',RUNNER_TEMP:'/temp'};
const clone=x=>JSON.parse(JSON.stringify(x));
test('exact trusted context and one attempt',()=>assert.equal(validateContext(c).attempt,1));
for(const [key,value] of [['GITHUB_REF','refs/heads/develop'],['GITHUB_REF_PROTECTED','false'],['GITHUB_EVENT_NAME','pull_request'],['GITHUB_WORKFLOW_SHA','b'.repeat(40)],['GITHUB_RUN_ATTEMPT','2'],['RUNNER_ENVIRONMENT','self-hosted'],['RUNNER_ARCH','ARM64'],['DATABASE_URL','secret'],['PRODUCTION_DATABASE_URL','secret'],['DOCKER_HOST','tcp://other'],['DOCKER_CONTEXT','remote']])test('reject context '+key,()=>assert.throws(()=>validateContext({...c,[key]:value}),/C0:/));
const image={id:PIN.config,os:'linux',arch:'amd64',repoDigests:['postgres@'+PIN.manifest]};
test('separate manifest and config pins',()=>assert.doesNotThrow(()=>checkImage(image)));
for(const [key,value] of [['id',PIN.index],['id',PIN.manifest],['arch','arm64'],['repoDigests',['postgres@'+PIN.index]],['repoDigests',['other@'+PIN.manifest]]])test('reject image '+key,()=>assert.throws(()=>checkImage({...image,[key]:value}),/C0:image-pin/));
const db={id:'1'.repeat(64),image:PIN.config,pid:123,running:true,user:'70:70',host:{Privileged:false,ReadonlyRootfs:true,PidMode:'',IpcMode:'private',UTSMode:'',PublishAllPorts:false,CapDrop:['ALL'],SecurityOpt:['no-new-privileges'],Binds:[],Devices:[],VolumesFrom:[],PortBindings:{},NetworkMode:'none',Tmpfs:{'/tmp':'rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70','/var/lib/postgresql/data':'rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70','/run/postgresql':'rw,nosuid,nodev,mode=0770,uid=70,gid=70'}},mounts:[],ports:{'5432/tcp':null}};
const side={...clone(db),id:'2'.repeat(64),pid:124,host:{...clone(db.host),NetworkMode:'container:'+db.id}};
const all=[db.id,side.id],ns=['net:[12345]','net:[12345]'];
test('exact two containers in same isolated namespace',()=>assert.equal(checkIsolation(db,side,all,ns).containerCount,2));
for(const [key,value] of [['Privileged',true],['ReadonlyRootfs',false],['PidMode','host'],['IpcMode','host'],['UTSMode','host'],['PublishAllPorts',true],['CapDrop',[]],['SecurityOpt',[]],['Binds',['/host:/host']],['Devices',[{}]],['PortBindings',{'5432/tcp':[{}]}],['NetworkMode','bridge'],['Tmpfs',{}]])test('reject isolation '+key,()=>assert.throws(()=>checkIsolation({...db,host:{...db.host,[key]:value}},side,all,ns),/C0:/));
test('reject third container',()=>assert.throws(()=>checkIsolation(db,side,[...all,'3'.repeat(64)],ns),/C0:unexpected-container/));
test('reject other namespace',()=>assert.throws(()=>checkIsolation(db,side,all,[ns[0],'net:[12346]']),/C0:network-namespace/));
test('reject published port',()=>assert.throws(()=>checkIsolation({...db,ports:{'5432/tcp':[{}]}},side,all,ns),/C0:mount-or-published-port/));
test('reject bind mount',()=>assert.throws(()=>checkIsolation({...db,mounts:[{Type:'bind',Destination:'/tmp'}]},side,all,ns),/C0:mount-or-published-port/));
const target={cluster:'1234567890123456789',databaseOid:'12345',ownerOid:'23456',database:'i559_empty_123456abcdef',owner:'i559_owner_123456abcdef'};
const obs={database:target.database,owner:target.owner,sessionOwner:target.owner,sessionPid:123,serverAddress:'127.0.0.1',serverPort:5432,capturedAtMs:1700000000000,databaseOid:target.databaseOid,ownerOid:target.ownerOid,snapshotIsolation:'repeatable read',serverVersionNum:160016,ownerElevated:false,...Object.fromEntries(COUNT_KEYS.map(k=>[k,0])),...Object.fromEntries(TRUE_KEYS.map(k=>[k,true]))};
const pair=()=>[obs,{...obs,capturedAtMs:obs.capturedAtMs+3}];
test('two stable ordinary read-only samples not authority',()=>assert.equal(inspectPair(...pair(),target).executionAuthorized,false));
for(const k of COUNT_KEYS)test('catalog count '+k,()=>assert.throws(()=>inspectObservationShape({...obs,[k]:1},target),/C0:sql-not-pristine/));
for(const k of TRUE_KEYS)test('catalog predicate '+k,()=>assert.throws(()=>inspectObservationShape({...obs,[k]:false},target),/C0:sql-not-pristine/));
for(const [k,v] of [['ownerElevated',true],['serverAddress','10.0.0.1'],['serverPort',5433],['databaseOid','999'],['snapshotIsolation','read committed'],['serverVersionNum',160015]])test('reject sql identity '+k,()=>assert.throws(()=>inspectObservationShape({...obs,[k]:v},target),/C0:/));
test('partial SQL result',()=>{const x=clone(obs);delete x.databaseAclDefault;assert.throws(()=>inspectObservationShape(x,target),/C0:query-result-incomplete/);});
test('same simulated session not changed',()=>assert.throws(()=>inspectPair(obs,{...obs,sessionPid:999},target),/C0:snapshot-session-race/));
test('stale snapshot',()=>assert.throws(()=>inspectPair(obs,{...obs,capturedAtMs:obs.capturedAtMs+20000},target),/C0:snapshot-session-race/));
const mockCensus={...Object.fromEntries(Object.keys(CATALOGS).map(k=>[k,{count:1,sha256:'a'.repeat(64)}])),...Object.fromEntries(zeroTables.map(k=>[k,0]))};
test('compare exact control census',()=>assert.match(compareCensus(mockCensus,clone(mockCensus)),/^[a-f0-9]{64}$/));
test('missing census table',()=>{let t=clone(mockCensus);delete t.pg_class;assert.throws(()=>validateCensus(t),/C0:census-shape/);});
test('changed full catalog digest',()=>{let t=clone(mockCensus);t.pg_proc.sha256='b'.repeat(64);assert.throws(()=>compareCensus(mockCensus,t),/C0:census-mismatch/);});
test('foreign object reject',()=>assert.throws(()=>validateCensus({...mockCensus,pg_subscription:1}),/C0:unexpected-catalog-object/));
const dump='-- PostgreSQL database dump\n\\restrict TOKEN123\nSET statement_timeout = 0;\n\\unrestrict TOKEN123\n';
test('normalized pristine dump same except random token',()=>assert.equal(normalizeFreshSchemaDump(dump),normalizeFreshSchemaDump(dump.replaceAll('TOKEN123','TOKEN456'))));
test('reject mismatched restrict',()=>assert.throws(()=>normalizeFreshSchemaDump(dump.replace('\\unrestrict TOKEN123','\\unrestrict TOKEN999')),/C0:dump-meta-shape/));
test('reject app DDL dump',()=>assert.throws(()=>normalizeFreshSchemaDump(dump.replace('SET statement_timeout = 0;','CREATE TABLE public.test (id int);')),/C0:non-pristine-dump/));
test('reject malformed query result',()=>assert.throws(()=>parseJsonLines('not-json',1),/C0:result-json/));
test('fixed queries only metadata and SELECT',()=>{assert.match(censusQuery,/^SELECT /);assert.match(localInspectionQuery.trim(),/^SELECT /);assert.ok(!censusQuery.includes('pg_authid')&&!censusQuery.includes('subconninfo')&&!censusQuery.includes('umoptions'));});
function fake(fault=''){
 const calls=[];let extra=false,nonempty=false,stage=0;
 const boundary={networkNamespace:ns[0],containerCount:2};
 const a={calls,async prepare(){calls.push('prepare');if(fault==='prepare')throw Error('secret-DO-NOT-LOG');},
 boundary(){calls.push('boundary');if(extra&&fault!=='extra-not-rejected')throw Error('C0:unexpected-container');return boundary;},
 async provision(_,control){calls.push('provision:'+control);stage++;nonempty=false;return {tag:'123456abcdef'};},
 identity(){return target},census(_,control){calls.push('census');const x=clone(mockCensus);if(fault==='census'&&!control)x.pg_proc.sha256='b'.repeat(64);return x;},
 schema(){return dump},
 samples(){calls.push('samples');return pair().map(x=>({...x,publicRelations:nonempty?1:0}));},
 verifyAdminDenied(){calls.push('admin-denied');return fault!=='admin'},
 async competing(){calls.push('competing');return pair().map(x=>({...x,otherSessions:fault==='concurrent'?0:1}));},
 extraContainer(){calls.push('extra');extra=true},clearExtra(){calls.push('clear-extra');extra=false;},
 dropFixture(){calls.push('drop');return true},
 async makeNonempty(){calls.push('nonempty');nonempty=fault!=='nonempty';},
 cleanup(){calls.push('cleanup');return {complete:fault!=='cleanup',disposableOnly:true};}
 };return a;
}
test('complete C0 mock never authorizes',async()=>{const a=fake(),e=await runReview(a);assert.equal(e.state,'diagnostic-proven');assert.equal(e.executionAuthorized,false);assert.equal(e.negative.length,4);assert.equal(a.calls.at(-1),'cleanup');assert.ok(!a.calls.some(x=>x.includes('prisma')));});
for(const f of ['prepare','census','admin','concurrent','extra-not-rejected','nonempty','cleanup'])test('fail closed orchestration '+f,async()=>{const a=fake(f),e=await runReview(a);assert.equal(e.state,'inconclusive');assert.equal(e.executionAuthorized,false);assert.equal(a.calls.at(-1),'cleanup');assert.ok(!JSON.stringify(e).includes('secret-DO-NOT-LOG'));});

test('expired diagnostic lease stops before provision',async()=>{const a=fake();let n=0;const e=await runReview(a,()=>n++===0?1700000000000:1700000120000);assert.equal(e.state,'inconclusive');assert.equal(e.failure,'C0:lease-expired');assert.ok(!a.calls.some(x=>x.startsWith('provision:')));});
