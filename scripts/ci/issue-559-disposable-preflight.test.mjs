import test from 'node:test';
import assert from 'node:assert/strict';
import {EventEmitter} from 'node:events';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {validateContext,checkImage,checkIsolation,PIN,runReview,verifyUpstream,verifyIntroduction,verifyRuns,verifyMergedPull,waitForProbeExit,writeEvidence} from './issue-559-disposable-preflight.mjs';
import {inspectPair,inspectObservationShape,compareCensus,validateCensus,normalizeFreshSchemaDump,parseJsonLines,CATALOGS,zeroTables,COUNT_KEYS,TRUE_KEYS,censusQuery,localInspectionQuery,checkAdminReady,ADMIN_READY_SQL} from './issue-559-disposable-catalog.mjs';
const c={GITHUB_REPOSITORY:'crgasparoto-br/training-system',GITHUB_EVENT_NAME:'workflow_run',GITHUB_REF:'refs/heads/main',GITHUB_REF_PROTECTED:'true',RUNNER_ENVIRONMENT:'github-hosted',RUNNER_OS:'Linux',RUNNER_ARCH:'X64',GITHUB_SHA:'a'.repeat(40),GITHUB_WORKFLOW_SHA:'a'.repeat(40),GITHUB_WORKFLOW_REF:'crgasparoto-br/training-system/.github/workflows/issue-559-disposable-preflight.yml@refs/heads/main',GITHUB_RUN_ID:'1234',GITHUB_RUN_ATTEMPT:'1',GITHUB_RUN_NUMBER:'1',GITHUB_WORKSPACE:'/work',RUNNER_TEMP:'/temp'};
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
 identity(_,control){return control?{...target,database:'i559_control_123456abcdef',databaseOid:'56789'}:target},census(_,control){calls.push('census');const x=clone(mockCensus);if(fault==='census'&&!control)x.pg_proc.sha256='b'.repeat(64);return x;},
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

test('expired diagnostic lease stops before provision',async()=>{const a=fake();let n=0;const e=await runReview(a,()=>n++<2?1700000000000:1700000120000);assert.equal(e.state,'inconclusive');assert.equal(e.failure,'C0:lease-expired');assert.ok(!a.calls.some(x=>x.startsWith('provision:')));});

test('host function, no CIDR mask in loopback proof',()=>{assert.match(localInspectionQuery,/pg_catalog\.host\(pg_catalog\.inet_server_addr\(\)\)/);assert.throws(()=>inspectObservationShape({...obs,serverAddress:'127.0.0.1/32'},target),/C0:/);});
const admin={cluster:target.cluster,database:'postgres',databaseOid:'5',owner:'postgres',sessionOwner:'postgres',roleOid:'10',superuser:true,backendPid:9,postmasterStarted:'2026-12-23 20:00:00+00',version:160016,socketSession:true,listenAddresses:'127.0.0.1',port:5432};
test('final TCP plus local authenticated identity shape',()=>{assert.match(ADMIN_READY_SQL,/pg_postmaster_start_time/);assert.equal(checkAdminReady(admin,{...admin,backendPid:10}).tcpReady,true);});
for(const [k,v] of [['listenAddresses',''],['socketSession',false],['owner','other'],['version',160015],['port',5433],['superuser',false]])test('reject unfinished or wrong admin '+k,()=>assert.throws(()=>checkAdminReady({...admin,[k]:v},admin),/C0:admin-final-identity/));
test('reject postmaster replacement',()=>assert.throws(()=>checkAdminReady(admin,{...admin,postmasterStarted:'different'}),/C0:admin-postmaster-drift/));
test('reject false control identity',async()=>{const a=fake();a.identity=()=>target;assert.equal((await runReview(a)).failure,'C0:control-target-identity');});
test('both independent census digests and control identity in evidence',async()=>{const e=await runReview(fake());assert.equal(e.positive.census.targetSha256,e.positive.census.controlSha256);assert.notEqual(e.positive.controlIdentity.databaseOid,e.positive.targetIdentity.databaseOid);});

test('boundary drift invalidates positive evidence',async()=>{const a=fake();let n=0;const old=a.boundary;a.boundary=()=>({...old(),nonce:++n});assert.equal((await runReview(a)).failure,'C0:boundary-drift');});

const producer=validateContext(c), repo={full_name:producer.repository};
const upRun={id:998,workflow_id:277560379,path:'.github/workflows/validate-pr.yml',name:'Validate PR',head_sha:producer.producerSha,head_branch:'main',event:'push',status:'completed',conclusion:'success',run_attempt:1,repository:repo,head_repository:repo};
const evt={action:'completed',repository:repo,workflow_run:upRun};
const dw={id:444,path:producer.workflow};
const downRun={id:Number(producer.runId),workflow_id:dw.id,path:dw.path,head_sha:producer.producerSha,head_branch:'main',event:'workflow_run',status:'in_progress',run_attempt:1,run_number:1,repository:repo,head_repository:repo};
const listing=r=>({total_count:1,workflow_runs:[r]});
test('exact upstream and new downstream first run',()=>{assert.equal(verifyUpstream(evt,producer),998);assert.equal(verifyRuns(listing(upRun),listing(downRun),producer,998,dw).downstreamRunNumber,1);});
for(const [k,v] of [['event','pull_request'],['head_sha','b'.repeat(40)],['conclusion','failure'],['head_branch','develop'],['run_attempt',2],['workflow_id',9],['head_repository',{full_name:'fork/repo'}]])test('reject upstream '+k,()=>assert.throws(()=>verifyUpstream({...evt,workflow_run:{...upRun,[k]:v}},producer),/C0:upstream-identity/));
for(const [k,v] of [['run_number',2],['run_attempt',2],['id',567],['path','foreign.yml'],['status','queued']])test('reject downstream '+k,()=>assert.throws(()=>verifyRuns(listing(upRun),listing({...downRun,[k]:v}),producer,998,dw),/C0:downstream-api-mismatch/));
test('duplicate visible run or pagination ambiguity consumes authorization',()=>assert.throws(()=>verifyRuns(listing(upRun),{total_count:2,workflow_runs:[downRun]},producer,998,dw),/ambiguous-run-history/));
test('manual and rerun context rejected',()=>{for(const x of [{GITHUB_EVENT_NAME:'workflow_dispatch'},{GITHUB_RUN_NUMBER:'2'}])assert.throws(()=>validateContext({...c,...x}),/C0:/);});
test('introduction must be exact',()=>assert.throws(()=>verifyIntroduction('b'.repeat(40),'A\tforeign','241e59f62a4e9e8029e78bda7f8231c7e42037da'),/first-introduction/));


test('interruption prevents prepare and provision',async()=>{const a=fake(),e=await runReview(a,()=>NaN);assert.equal(e.failure,'C0:interrupted-before-prepare');assert.equal(e.state,'inconclusive');assert.ok(!a.calls.some(x=>x==='prepare'||x.startsWith('provision:')));});
test('lease expiry during final drop cannot report success',async()=>{const a=fake(),original=a.dropFixture;let now=1700000000000;let drops=0;a.dropFixture=()=>{const result=original();if(++drops===2)now+=120000;return result;};const e=await runReview(a,()=>now);assert.equal(e.state,'inconclusive');assert.equal(e.failure,'C0:lease-expired');assert.equal(a.calls.at(-1),'cleanup');});
test('probe timeout cannot be mistaken for exit',async()=>{const p=new EventEmitter();p.exitCode=null;p.signalCode=null;assert.equal(await waitForProbeExit(p,1),false);assert.equal(p.listenerCount('exit'),0);});
test('confirmed probe exit permits verified cleanup',async()=>{const p=new EventEmitter();p.exitCode=null;p.signalCode=null;setTimeout(()=>{p.signalCode='SIGTERM';p.emit('exit',null,'SIGTERM');},1);assert.equal(await waitForProbeExit(p,50),true);});
const parents=['ee90765029dbc7d7b92fe405aebd9c0e507ce901','b'.repeat(40)],mergeTree='c'.repeat(40);
const merged={number:605,state:'closed',merged:true,merge_commit_sha:producer.producerSha,base:{ref:'main',repo},head:{ref:'ci/559-disposable-preflight',sha:parents[1],repo}};
test('proof of regular two-parent merge and material tree',()=>assert.equal(verifyMergedPull(merged,producer,parents,mergeTree,mergeTree).materialHead,parents[1]));
test('reject squash/rebase or different material tree',()=>{assert.throws(()=>verifyMergedPull(merged,producer,[parents[0]],mergeTree,mergeTree),/integrated-material-tree/);assert.throws(()=>verifyMergedPull(merged,producer,parents,mergeTree,'d'.repeat(40)),/integrated-material-tree/);});
for (const mutant of [{...merged,merged:false},{...merged,number:604},{...merged,merge_commit_sha:'d'.repeat(40)},{...merged,head:{...merged.head,sha:'e'.repeat(40)}},{...merged,head:{...merged.head,repo:{full_name:'fork/repo'}}}])test('reject mismatched merged PR identity '+JSON.stringify(mutant).slice(0,55),()=>assert.throws(()=>verifyMergedPull(mutant,producer,parents,mergeTree,mergeTree),/integrated-pr-identity/));
function evidenceFixture(){const workspace=fs.mkdtempSync(path.join(os.tmpdir(),'c0-mock-'));const p=path.join(workspace,'scripts/ci');fs.mkdirSync(p,{recursive:true});fs.writeFileSync(path.join(p,'issue-559-disposable-preflight.mjs'),'fake controller');fs.mkdirSync(path.join(workspace,'.github/workflows'),{recursive:true});fs.writeFileSync(path.join(workspace,'.github/workflows/issue-559-disposable-preflight.yml'),'fake workflow');return workspace;}
const mockEvidence={state:'inconclusive',positive:null,negative:[],cleanup:{complete:false},lease:null,authorizationReceipt:{mock:true}};
test('failed staging leaves no final output or staging residue',()=>{const workspace=evidenceFixture();try{assert.throws(()=>writeEvidence({...producer,workspace},mockEvidence));assert.deepEqual(fs.readdirSync(path.join(workspace,'artifacts')),[]);}finally{fs.rmSync(workspace,{recursive:true,force:true});}});
test('preexisting destination rejected without replacing bytes',()=>{const workspace=evidenceFixture();try{const out=path.join(workspace,'artifacts/issue-559-c0');fs.mkdirSync(out,{recursive:true});fs.writeFileSync(path.join(out,'original'),'keep');assert.throws(()=>writeEvidence({...producer,workspace},mockEvidence),/artifact-existing/);assert.equal(fs.readFileSync(path.join(out,'original'),'utf8'),'keep');}finally{fs.rmSync(workspace,{recursive:true,force:true});}});
test('final allowlisted artifact and workflow guards upload marker',()=>{const workspace=evidenceFixture();try{fs.writeFileSync(path.join(workspace,'scripts/ci/issue-559-disposable-catalog.mjs'),'fake catalog');writeEvidence({...producer,workspace},mockEvidence);assert.deepEqual(fs.readdirSync(path.join(workspace,'artifacts/issue-559-c0')).sort(),['cleanup.json','inspection.json','manifest.json','negative-controls.json','signing-public.pem','transcript.sig']);const workflow=fs.readFileSync(new URL('../../.github/workflows/issue-559-disposable-preflight.yml',import.meta.url),'utf8');assert.match(workflow,/if: always\(\) && steps\.preflight\.outputs\.artifact_complete == 'true'/);}finally{fs.rmSync(workspace,{recursive:true,force:true});}});
