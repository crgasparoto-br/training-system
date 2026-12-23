// #559 C0 trusted diagnostics only. Never invoke Prisma, candidate code, app DB or provider.
import {execFileSync,spawn} from 'node:child_process';
import {randomBytes,generateKeyPairSync,sign} from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
import {need,sha,exact,localInspectionQuery,censusQuery,validateCensus,compareCensus,normalizeFreshSchemaDump,parseJsonLines,inspectPair,inspectObservationShape,IDENTITY_SQL} from './issue-559-disposable-catalog.mjs';
export const PIN=Object.freeze({
 index:'sha256:e7642ac3e515e24afb33f63eb6a21f3326e4c0ae6110129f5ef206ee48502c93',
 manifest:'sha256:a21b89cba8b1d2fde2c32d6bf5b50d540ab370ac05e93dfc63ad36a8893341ae',
 config:'sha256:f67ed0fd71923a18e1e67a6a1a3592056b3b85616fdff9c8dc17ef2ea0ebc729',
 platform:'linux/amd64'
});
const REPO='crgasparoto-br/training-system',WORKFLOW='.github/workflows/issue-559-disposable-preflight.yml';
const CUT='9f19a957da2f4be0f6e72251837c27624c669614';
const IMAGE='docker.io/library/postgres@'+PIN.manifest;
const SHA40=/^[a-f0-9]{40}$/,ID=/^[a-f0-9]{64}$/,TAG=/^[a-f0-9]{12}$/;
const dbName=t=>'i559_empty_'+t,ownerName=t=>'i559_owner_'+t,controlName=t=>'i559_control_'+t;
const FILES=['inspection.json','negative-controls.json','cleanup.json','transcript.sig','signing-public.pem'];
export function validateContext(e){
 need(e.GITHUB_REPOSITORY===REPO&&e.GITHUB_EVENT_NAME==='workflow_dispatch'&&e.GITHUB_REF==='refs/heads/main'&&e.GITHUB_REF_PROTECTED==='true'&&e.RUNNER_ENVIRONMENT==='github-hosted'&&e.RUNNER_OS==='Linux'&&e.RUNNER_ARCH==='X64','context');
 need(SHA40.test(e.GITHUB_SHA||'')&&e.GITHUB_WORKFLOW_SHA===e.GITHUB_SHA&&e.GITHUB_WORKFLOW_REF===REPO+'/'+WORKFLOW+'@refs/heads/main'&&/^[1-9][0-9]*$/.test(e.GITHUB_RUN_ID||'')&&e.GITHUB_RUN_ATTEMPT==='1','trusted-producer-or-attempt');
 need(!['DATABASE_URL','MIGRATION_DATABASE_URL','PRODUCTION_DATABASE_URL','RENDER_API_DEPLOY_HOOK_URL','DOCKER_HOST','DOCKER_TLS_VERIFY','DOCKER_CERT_PATH','DOCKER_CONTEXT'].some(k=>!!e[k]),'foreign-endpoint-or-secret');
 need(typeof e.GITHUB_WORKSPACE==='string'&&path.isAbsolute(e.GITHUB_WORKSPACE)&&typeof e.RUNNER_TEMP==='string'&&path.isAbsolute(e.RUNNER_TEMP),'workspace');
 return Object.freeze({repository:REPO,workflow:WORKFLOW,producerSha:e.GITHUB_SHA,runId:e.GITHUB_RUN_ID,attempt:1,cut:CUT,workspace:e.GITHUB_WORKSPACE,temp:e.RUNNER_TEMP});
}
export function checkImage(x){
 need(x&&x.id===PIN.config&&x.os==='linux'&&x.arch==='amd64'&&Array.isArray(x.repoDigests)&&x.repoDigests.some(v=>['postgres@','library/postgres@','docker.io/library/postgres@'].includes(v.slice(0,v.lastIndexOf('@')+1))&&v.endsWith(PIN.manifest)),'image-pin');
}
export function checkIsolation(db,side,all,namespace){
 need(db&&side&&ID.test(db.id)&&ID.test(side.id)&&db.id!==side.id&&Array.isArray(all)&&[...all].sort().join(',')===[db.id,side.id].sort().join(','),'unexpected-container');
 for(const x of [db,side]){
  need(x.image===PIN.config&&x.running===true&&Number.isInteger(x.pid)&&x.pid>0&&x.user==='70:70'&&x.host.Privileged===false&&x.host.ReadonlyRootfs===true&&x.host.PidMode===''&&x.host.IpcMode==='private'&&x.host.UTSMode===''&&x.host.PublishAllPorts===false&&x.host.CapDrop?.includes('ALL')&&x.host.SecurityOpt?.some(y=>y==='no-new-privileges'||y==='no-new-privileges:true'),'container-security');
  need(!x.host.Binds?.length&&!x.host.Devices?.length&&!x.host.VolumesFrom?.length&&!Object.keys(x.host.PortBindings||{}).length&&Object.values(x.ports||{}).every(v=>v===null||Array.isArray(v)&&v.length===0)&&Array.isArray(x.mounts)&&x.mounts.every(m=>m.Type==='tmpfs'&&['/var/lib/postgresql/data','/run/postgresql','/tmp'].includes(m.Destination)),'mount-or-published-port');
  const tm=x.host.Tmpfs||{};need(Object.keys(tm).sort().join(',')==='/run/postgresql,/tmp,/var/lib/postgresql/data'&&Object.entries(tm).every(([k,v])=>{const set=String(v).split(',');return ['rw','nosuid','nodev','uid=70','gid=70',k==='/run/postgresql'?'mode=0770':'mode=0700',...(k==='/run/postgresql'?[]:['noexec'])].every(f=>set.includes(f));}),'tmpfs-boundary');
 }
 need(db.host.NetworkMode==='none'&&side.host.NetworkMode==='container:'+db.id&&/^net:\[[1-9][0-9]*\]$/.test(namespace[0])&&namespace[0]===namespace[1],'network-namespace');
 return {dbContainer:db.id,observerContainer:side.id,networkNamespace:namespace[0],network:'none+same-container-namespace',hostMounts:0,publishedPorts:0,containerCount:2,config:PIN.config,platform:PIN.platform};
}
const childEnv={PATH:'/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',HOME:'/tmp',LC_ALL:'C'};
const labels='org.training-system.issue559.c0';
const dockerSocket='/run/docker.sock';
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
function makeDocker(c){
 const resources={db:null,observer:null,extra:null,fixture:null,probe:null,temp:null};const runLabel=labels+'='+c.runId+'-'+randomBytes(6).toString('hex');
 const exec=(bin,args,input,limit=30000)=>{
  try{return execFileSync(bin,args,{input,encoding:'utf8',timeout:limit,maxBuffer:2*1024*1024,env:childEnv,stdio:['pipe','pipe','pipe']}).trim();}
  catch{throw Error('C0:trusted-command-failed');}
 };
 const docker=(args,input,timeout)=>exec('/usr/bin/docker',['--host','unix:///run/docker.sock',...args],input,timeout);
 const toJson=x=>JSON.parse(x);
 function inspect(id){
  need(ID.test(id),'container-id');
  const f='{{.Id}}\t{{.Image}}\t{{.State.Pid}}\t{{.State.Running}}\t{{json .HostConfig}}\t{{json .Mounts}}\t{{.Config.User}}\t{{json .NetworkSettings.Ports}}';
  const v=docker(['inspect','--format',f,id]).split('\t');need(v.length===8&&v[0]===id,'inspect-format');
  return {id:v[0],image:v[1],pid:Number(v[2]),running:v[3]==='true',host:toJson(v[4]),mounts:toJson(v[5]),user:v[6],ports:toJson(v[7])};
 }
 function list(all=false){const s=docker(['ps',...(all?['--all']:[]),'--quiet','--no-trunc']);return s?s.split('\n'):[];}
 function labelled(){const s=docker(['ps','--all','--quiet','--no-trunc','--filter','label='+runLabel]);return s?s.split('\n'):[];}
 function namespace(pid){need(Number.isSafeInteger(pid)&&pid>0,'pid');const p='/proc/'+pid+'/ns/net';try{return fs.readlinkSync(p);}catch{return exec('/usr/bin/sudo',['-n','/usr/bin/readlink',p]);}}
 const common=['--detach','--read-only','--ipc','private','--user','70:70','--cap-drop','ALL','--security-opt','no-new-privileges','--tmpfs','/var/lib/postgresql/data:rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70','--tmpfs','/run/postgresql:rw,nosuid,nodev,mode=0770,uid=70,gid=70','--tmpfs','/tmp:rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70'];
 function admin(database,sql){need(database==='postgres'||/^i559_(?:empty|control)_[a-f0-9]{12}$/.test(database),'admin-db');return docker(['exec','-i','--user','70:70',resources.db,'psql','-X','-qAt','-v','ON_ERROR_STOP=1','-U','postgres','-d',database],sql+'\n');}
 const readSQL=q=>'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\n'+q+'\nCOMMIT;\n';
 function observerArgs(f,app='issue559_c0_reader'){
  need(TAG.test(f.tag)&&/^[a-f0-9]{48}$/.test(f.secret),'fixture-secret-shape');
  return ['exec','-i','--user','70:70',resources.observer,'sh','-c','IFS= read -r p || exit 64; export PGPASSWORD="$p"; export PGAPPNAME="$1"; shift; exec psql -X -qAt -v ON_ERROR_STOP=1 -h 127.0.0.1 -p 5432 "$@"','sh',app,'-U',ownerName(f.tag),'-d',dbName(f.tag)];
 }
 function obs(f,sql){return docker(observerArgs(f),f.secret+'\n'+sql+'\n');}
 return {
 async prepare(){
   need(fs.realpathSync(dockerSocket)===dockerSocket&&fs.lstatSync(dockerSocket).isSocket(),'local-docker-socket');
   need(exec('/usr/bin/git',['-C',c.workspace,'rev-parse','HEAD'])===c.producerSha,'checkout-head');
   need(exec('/usr/bin/git',['-C',c.workspace,'diff','--name-only','HEAD','--',WORKFLOW,'scripts/ci','docs/execution-plans/active/2026-12-issue-559-disposable-preflight.md'])==='','producer-working-tree');
   need(docker(['info','--format','{{.OSType}}/{{.Architecture}}'])==='linux/x86_64'&&list(true).length===0,'dedicated-host-job');
   docker(['pull','--platform','linux/amd64',IMAGE],undefined,120000);
   const v=docker(['image','inspect','--format','{{.Id}}\t{{.Os}}\t{{.Architecture}}\t{{json .RepoDigests}}',IMAGE]).split('\t');
   checkImage({id:v[0],os:v[1],arch:v[2],repoDigests:toJson(v[3])});
   resources.temp=fs.mkdtempSync(path.join(c.temp,'i559-c0-'));fs.chmodSync(resources.temp,0o700);
   const envFile=path.join(resources.temp,'postgres.env');
   fs.writeFileSync(envFile,'POSTGRES_PASSWORD='+randomBytes(24).toString('hex')+'\nPOSTGRES_HOST_AUTH_METHOD=scram-sha-256\nPOSTGRES_INITDB_ARGS=--auth-host=scram-sha-256 --auth-local=peer\n',{flag:'wx',mode:0o600});
   need((fs.lstatSync(envFile).mode&0o777)===0o600,'private-env-file');
   try{
    resources.db=docker(['run',...common,'--network','none','--label',runLabel,'--env-file',envFile,IMAGE,'postgres','-c','listen_addresses=127.0.0.1'],undefined,30000);
   }finally{fs.rmSync(envFile,{force:true});}
   need(ID.test(resources.db),'db-container-id');
   let ready=false;for(let i=0;i<30;i++){try{docker(['exec','--user','70:70',resources.db,'pg_isready','-U','postgres','-d','postgres']);ready=true;break;}catch{await sleep(1000);}}
   need(ready,'pg-not-ready');
   resources.observer=docker(['run',...common,'--network','container:'+resources.db,'--label',runLabel,'--entrypoint','sleep',IMAGE,'600']);
   need(ID.test(resources.observer),'observer-container-id');
 },
 boundary(){
   const a=inspect(resources.db),b=inspect(resources.observer);
   return checkIsolation(a,b,list(),[namespace(a.pid),namespace(b.pid)]);
 },
 async provision(tag=randomBytes(6).toString('hex'),withControl=false){
   need(TAG.test(tag)&&!resources.fixture,'fixture-state');
   const owner=ownerName(tag),db=dbName(tag),control=controlName(tag);
   const found=admin('postgres',readSQL("SELECT count(*) FROM pg_catalog.pg_roles WHERE rolname='"+owner+"'; SELECT count(*) FROM pg_catalog.pg_database WHERE datname IN ('"+db+"','"+control+"');"));
   need(found==='0\n0','preexisting-target');
   // Track only exact names after positive absence proof, so cleanup never touches other targets.
   const secret=randomBytes(24).toString('hex');resources.fixture={tag,secret,withControl};
   admin('postgres',"CREATE ROLE "+owner+" LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD '"+secret+"';\nCREATE DATABASE "+db+" OWNER "+owner+" TEMPLATE template0;"+(withControl?"\nCREATE DATABASE "+control+" OWNER "+owner+" TEMPLATE template0;":""));
   return resources.fixture;
 },
 verifyAdminDenied(){
   let denied=false;try{execFileSync('/usr/bin/docker',['--host','unix:///run/docker.sock','exec','--env','PGPASSFILE=/dev/null','--user','70:70',resources.observer,'psql','-X','-w','-qAt','-h','127.0.0.1','-p','5432','-U','postgres','-d','postgres','-c','SELECT 1'],{encoding:'utf8',timeout:10000,maxBuffer:65536,env:childEnv,stdio:['ignore','pipe','pipe']});}catch(e){denied=Number.isInteger(e.status)&&e.status!==0&&typeof e.stderr==='string'&&/no password supplied/i.test(e.stderr);}
   need(denied,'admin-auth-not-proven-denied');return true;
 },
 identity(f){return parseJsonLines(admin(dbName(f.tag),readSQL(IDENTITY_SQL)),1)[0];},
 census(f,control=false){need(!control||f.withControl,'no-control');return parseJsonLines(admin(control?controlName(f.tag):dbName(f.tag),readSQL(censusQuery)),1)[0];},
 schema(f,control=false){need(!control||f.withControl,'no-control');return docker(['exec','--user','70:70',resources.db,'pg_dump','-U','postgres','--schema-only','--no-password',control?controlName(f.tag):dbName(f.tag)]);},
 samples(f){return parseJsonLines(obs(f,readSQL(localInspectionQuery)+'\n'+readSQL(localInspectionQuery)),2);},
 async competing(f){
   // Trusted read-only sleeping observer in an ordinary session, no writer or external port.
   const args=['--host','unix:///run/docker.sock',...observerArgs(f,'issue559_c0_probe')];
   const p=spawn('/usr/bin/docker',args,{env:childEnv,stdio:['pipe','ignore','ignore']});resources.probe=p;
   let processError=false;p.on('error',()=>{processError=true;});p.stdin.on('error',()=>{processError=true;});
   p.stdin.end(f.secret+'\nBEGIN READ ONLY; SELECT pg_catalog.pg_sleep(20); COMMIT;\n');
   let seen=false;try{
     for(let i=0;i<20;i++){need(!processError&&p.exitCode===null,'probe-process');if(admin(dbName(f.tag),readSQL("SELECT count(*) FROM pg_catalog.pg_stat_activity WHERE application_name='issue559_c0_probe' AND datname=pg_catalog.current_database();"))==='1'){seen=true;break;}await sleep(250);}
     need(seen,'probe-not-observed');
     const o=this.samples(f);need(o.every(x=>x.otherSessions>=1),'competing-session-not-seen');
     return o;
   }finally{p.kill('SIGTERM');await new Promise(r=>{if(p.exitCode!==null||p.signalCode!==null||processError)return r();p.once('exit',r);setTimeout(r,3000);});resources.probe=null;}
 },
 async makeNonempty(f){obs(f,'CREATE TABLE public.issue559_c0_probe (id integer);');},
 extraContainer(){
   resources.extra=docker(['run',...common,'--network','container:'+resources.db,'--label',runLabel,'--entrypoint','sleep',IMAGE,'60']);need(ID.test(resources.extra),'extra-container-id');
 },
 clearExtra(){if(resources.extra){docker(['rm','-f',resources.extra]);need(!list(true).includes(resources.extra),'extra-still-live');resources.extra=null;}},
 dropFixture(){
   if(!resources.fixture)return true;
   const {tag,withControl}=resources.fixture;need(TAG.test(tag),'cleanup-tag');
   admin('postgres','DROP DATABASE IF EXISTS '+dbName(tag)+' WITH (FORCE);'+(withControl?'\nDROP DATABASE IF EXISTS '+controlName(tag)+' WITH (FORCE);':'')+'\nDROP ROLE IF EXISTS '+ownerName(tag)+';');
   const proof=admin('postgres',readSQL("SELECT count(*) FROM pg_catalog.pg_roles WHERE rolname='"+ownerName(tag)+"'; SELECT count(*) FROM pg_catalog.pg_database WHERE datname IN ('"+dbName(tag)+"','"+controlName(tag)+"');"));
   need(proof==='0\n0','cleanup-fixture-unverified');resources.fixture=null;return true;
 },
 cleanup(){
   let complete=true;
   if(resources.probe)try{resources.probe.kill('SIGTERM');}catch{complete=false;}
   if(resources.fixture)try{this.dropFixture();}catch{complete=false;}
   let leftovers=[];try{leftovers=labelled();}catch{complete=false;}
   for(const id of new Set([resources.extra,resources.observer,resources.db,...leftovers])){
     if(!id)continue;try{need(ID.test(id),'cleanup-container-id');docker(['rm','-f','-v',id]);need(!list(true).includes(id),'cleanup-container-unverified');}catch{complete=false;}
   }
   try{need(labelled().length===0,'labelled-resource-remains');}catch{complete=false;}
   if(resources.temp)try{fs.rmSync(resources.temp,{recursive:true,force:true});need(!fs.existsSync(resources.temp),'cleanup-temp');}catch{complete=false;}
   return {complete,disposableOnly:true};
 }
 };
}
function reject(fn,marker){let ok=false;try{fn();}catch(e){ok=String(e?.message)==='C0:'+marker;}need(ok,'negative-not-rejected-'+marker);}
export async function runReview(adapter,clock=Date.now){
 const evidence={state:'inconclusive',positive:null,negative:[],cleanup:{complete:false},executionAuthorized:false,lease:null};
 try{
  await adapter.prepare();const start=clock(),expires=start+120000;let previous=start;const leaseCheck=()=>{const now=clock();need(Number.isSafeInteger(now)&&now>=previous&&now<expires,'lease-expired');previous=now;};evidence.lease={nonce:randomBytes(16).toString('hex'),startMs:start,expiresMs:expires,scope:'single-C0-disposable-run',activation:false};leaseCheck();const boundary=adapter.boundary();const f=await adapter.provision(undefined,true);
  const identity=adapter.identity(f),control=adapter.census(f,true),target=adapter.census(f,false);
  const censusSha=compareCensus(control,target);
  const dumpA=normalizeFreshSchemaDump(adapter.schema(f,true)),dumpB=normalizeFreshSchemaDump(adapter.schema(f,false));need(dumpA===dumpB,'schema-pristine-mismatch');
  leaseCheck();const samples=adapter.samples(f),pair=inspectPair(...samples,identity);
  need(adapter.verifyAdminDenied(),'admin-auth-not-proven-denied');evidence.negative.push({control:'admin-credential-absent',kind:'actual-fixture',result:'rejected'});
  need(adapter.boundary().networkNamespace===boundary.networkNamespace,'namespace-race');
  evidence.positive={boundary,targetIdentity:identity,snapshots:samples,censusSha256:censusSha,schemaDumpSha256:dumpA,querySha256:sha(Buffer.from(localInspectionQuery)),censusQuerySha256:sha(Buffer.from(censusQuery)),...pair};
  leaseCheck();const concurrent=await adapter.competing(f);reject(()=>inspectPair(...concurrent,identity),'sql-not-pristine');evidence.negative.push({control:'extra-session',kind:'actual-fixture',result:'rejected',observedOtherSessions:concurrent.map(x=>x.otherSessions)});
  leaseCheck();adapter.extraContainer();try{reject(()=>adapter.boundary(),'unexpected-container');evidence.negative.push({control:'third-container',kind:'actual-fixture',result:'rejected'});}finally{adapter.clearExtra();}
  need(adapter.boundary().networkNamespace===boundary.networkNamespace,'namespace-race');
  need(adapter.dropFixture(),'positive-fixture-cleanup');
  leaseCheck();const n=await adapter.provision(undefined,false),nIdentity=adapter.identity(n);
  await adapter.makeNonempty(n);need(adapter.boundary().networkNamespace===boundary.networkNamespace,'namespace-race');const negativeSamples=adapter.samples(n);need(negativeSamples.every(x=>x.publicRelations>0),'fixture-object-not-observed');
  reject(()=>inspectPair(...negativeSamples,nIdentity),'sql-not-pristine');evidence.negative.push({control:'nonempty-catalog',kind:'actual-fixture',result:'rejected',observedRelations:negativeSamples.map(x=>x.publicRelations)});
  leaseCheck();need(adapter.dropFixture(),'negative-fixture-cleanup');
  evidence.state='diagnostic-proven';
 }catch(e){const msg=typeof e?.message==='string'&&/^C0:[a-z0-9-]+$/.test(e.message)?e.message:'C0:unclassified-failure';evidence.failure=msg;}
 finally{try{evidence.cleanup=adapter.cleanup();}catch{evidence.cleanup={complete:false};}
 if(!evidence.cleanup.complete){evidence.state='inconclusive';evidence.failure='C0:cleanup-unverified';}}
 return evidence;
}
function writeEvidence(c,e){
 const parent=path.join(c.workspace,'artifacts');if(!fs.existsSync(parent))fs.mkdirSync(parent,{mode:0o700});
 need(fs.realpathSync(parent)===parent&&fs.lstatSync(parent).isDirectory()&&!fs.lstatSync(parent).isSymbolicLink(),'artifact-parent');
 const out=path.join(parent,'issue-559-c0');fs.mkdirSync(out,{mode:0o700});
 const write=(n,b)=>fs.writeFileSync(path.join(out,n),b,{flag:'wx',mode:0o600});
 const json=x=>Buffer.from(JSON.stringify(x)+'\n');
 const inspection=json({state:e.state,positive:e.positive,failure:e.failure||null,lease:e.lease,executionAuthorized:false});
 const neg=json(e.negative),cleanup=json(e.cleanup);
 const publicContext={repository:c.repository,workflow:c.workflow,producerSha:c.producerSha,runId:c.runId,attempt:c.attempt,cut:c.cut,controllerSha256:sha(fs.readFileSync(path.join(c.workspace,'scripts/ci/issue-559-disposable-preflight.mjs'))),catalogSha256:sha(fs.readFileSync(path.join(c.workspace,'scripts/ci/issue-559-disposable-catalog.mjs'))),workflowSha256:sha(fs.readFileSync(path.join(c.workspace,WORKFLOW)))};
 const manifestBody={schemaVersion:1,kind:'issue559-c0-only',...publicContext,image:PIN,state:e.state,executionAuthorized:false,members:{'inspection.json':{sha256:sha(inspection),size:inspection.length},'negative-controls.json':{sha256:sha(neg),size:neg.length},'cleanup.json':{sha256:sha(cleanup),size:cleanup.length}}};
 const {privateKey,publicKey}=generateKeyPairSync('ed25519');
 const signed=json(manifestBody),signature=sign(null,signed,privateKey),pem=publicKey.export({type:'spki',format:'pem'});
 write('inspection.json',inspection);write('negative-controls.json',neg);write('cleanup.json',cleanup);write('transcript.sig',signature);write('signing-public.pem',pem);
 // Manifest has exact canonical signed bytes; signature/public key are authenticated by origin artifact, not a human identity.
 write('manifest.json',json({signedBody:manifestBody,signedBodySha256:sha(signed),signature:{sha256:sha(signature),size:signature.length},publicKey:{sha256:sha(Buffer.from(pem)),size:Buffer.byteLength(pem)},algorithm:'Ed25519',keyTrust:'authenticated-ci-artifact-only'}));
 need(FILES.every(n=>fs.lstatSync(path.join(out,n)).isFile())&&fs.readdirSync(out).sort().join(',')===[...FILES,'manifest.json'].sort().join(','),'artifact-allowlist');
}
async function main(){
 const c=validateContext(process.env);need(process.platform==='linux'&&process.arch==='x64','platform');
 const e=await runReview(makeDocker(c));writeEvidence(c,e);
 console.log('issue559_c0_state='+e.state+' cleanup='+String(e.cleanup.complete));
 if(e.state!=='diagnostic-proven')process.exitCode=1;
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href)main().catch(()=>{console.error('issue559_c0_state=inconclusive');process.exitCode=1;});
