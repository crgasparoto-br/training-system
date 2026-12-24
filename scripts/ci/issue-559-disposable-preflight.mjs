// #559 C0 trusted diagnostics only. Never invoke Prisma, candidate code, app DB or provider.
import {execFileSync,spawn} from 'node:child_process';
import {randomBytes,generateKeyPairSync,sign} from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
import {need,sha,exact,localInspectionQuery,censusQuery,validateCensus,compareCensus,normalizeFreshSchemaDump,parseJsonLines,inspectPair,inspectObservationShape,IDENTITY_SQL,ADMIN_READY_SQL,checkAdminReady} from './issue-559-disposable-catalog.mjs';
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
 need(e.GITHUB_REPOSITORY===REPO&&e.GITHUB_EVENT_NAME==='workflow_run'&&e.GITHUB_REF==='refs/heads/main'&&e.GITHUB_REF_PROTECTED==='true'&&e.RUNNER_ENVIRONMENT==='github-hosted'&&e.RUNNER_OS==='Linux'&&e.RUNNER_ARCH==='X64','context');
 need(SHA40.test(e.GITHUB_SHA||'')&&e.GITHUB_WORKFLOW_SHA===e.GITHUB_SHA&&e.GITHUB_WORKFLOW_REF===REPO+'/'+WORKFLOW+'@refs/heads/main'&&/^[1-9][0-9]*$/.test(e.GITHUB_RUN_ID||'')&&e.GITHUB_RUN_ATTEMPT==='1'&&e.GITHUB_RUN_NUMBER==='2','trusted-producer-or-attempt');
 need(!['DATABASE_URL','MIGRATION_DATABASE_URL','PRODUCTION_DATABASE_URL','RENDER_API_DEPLOY_HOOK_URL','DOCKER_HOST','DOCKER_TLS_VERIFY','DOCKER_CERT_PATH','DOCKER_CONTEXT','DOCKER_API_VERSION','DOCKER_CONFIG','DOCKER_DEFAULT_PLATFORM'].some(k=>!!e[k]),'foreign-endpoint-or-secret');
 need(typeof e.GITHUB_WORKSPACE==='string'&&path.isAbsolute(e.GITHUB_WORKSPACE)&&typeof e.RUNNER_TEMP==='string'&&path.isAbsolute(e.RUNNER_TEMP),'workspace');
 return Object.freeze({repository:REPO,workflow:WORKFLOW,producerSha:e.GITHUB_SHA,runId:e.GITHUB_RUN_ID,runNumber:2,attempt:1,cut:CUT,workspace:e.GITHUB_WORKSPACE,temp:e.RUNNER_TEMP});
}

// #605's first collection is consumed; #559 authorizes one distinct correction run.
// Keep the workflow identity and monotonic run ordinal, not a reset or a rerun.
const ORIGINAL_MERGE='dbd6ba3fe62cd55101ba15822e4b056c09389006',ORIGINAL_RUN=51454954667;
const DOWNSTREAM_ID=466081949,UPSTREAM_ID=277560379,UPSTREAM_PATH='.github/workflows/validate-pr.yml';
const CORRECTION_BRANCH='ci/559-c0-docker-identity-r1',CORRECTION_PR=606;
const CONTROLLER='scripts/ci/issue-559-disposable-preflight.mjs',CATALOG='scripts/ci/issue-559-disposable-catalog.mjs';
const CORRECTION_PATHS=[WORKFLOW,CONTROLLER,'scripts/ci/issue-559-disposable-preflight.test.mjs','docs/execution-plans/active/2026-12-issue-559-disposable-preflight.md'].sort();
export function verifyUpstream(event,c){
 const r=event?.workflow_run;
 need(event?.action==='completed'&&event.repository?.full_name===REPO&&r?.repository?.full_name===REPO&&r.head_repository?.full_name===REPO&&r.workflow_id===UPSTREAM_ID&&r.name==='Validate PR'&&r.head_branch==='main'&&r.head_sha===c.producerSha&&r.event==='push'&&r.status==='completed'&&r.conclusion==='success'&&r.run_attempt===1&&Number.isSafeInteger(r.id)&&r.id>0,'upstream-identity');
 return r.id;
}
export function verifyCorrection(parent,changes,oldWorkflow,oldUpstream,newUpstream,oldCatalog,newCatalog){
 need(parent===ORIGINAL_MERGE&&changes===CORRECTION_PATHS.map(p=>'M\t'+p).join('\n')&&oldWorkflow==='0cb1419a076c70f824a3fc50ff884d24b37c5e1c'&&oldUpstream==='241e59f62a4e9e8029e78bda7f8231c7e42037da'&&newUpstream===oldUpstream&&oldCatalog==='23171f7ae3eeab0d03998393322a2414f5c625b3'&&newCatalog===oldCatalog,'correction-identity');
}
export function uniqueCorrectionPull(list){
 need(Array.isArray(list)&&list.length===1&&list[0]?.number===CORRECTION_PR,'ambiguous-correction-pr');
 return list[0].number;
}
export function verifyMergedPull(pr,c,parents,integratedTree,headTree,number){
 need(Array.isArray(parents)&&parents.length===2&&parents[0]===ORIGINAL_MERGE&&SHA40.test(parents[1])&&SHA40.test(integratedTree)&&integratedTree===headTree,'integrated-material-tree');
 need(number===CORRECTION_PR&&pr?.number===CORRECTION_PR&&pr.state==='closed'&&pr.merged===true&&pr.merge_commit_sha===c.producerSha&&pr.base?.ref==='main'&&pr.base?.repo?.full_name===REPO&&pr.head?.repo?.full_name===REPO&&pr.head?.ref===CORRECTION_BRANCH&&pr.head.sha===parents[1],'integrated-pr-identity');
 return {pullRequest:number,materialHead:parents[1],materialTree:integratedTree,mergeMethod:'merge-two-parents'};
}
const downSubject=x=>x?.workflow_id===DOWNSTREAM_ID&&[WORKFLOW,WORKFLOW+'@main'].includes(x.path)&&x.head_branch==='main'&&x.event==='workflow_run'&&x.run_attempt===1&&x.repository?.full_name===REPO&&x.head_repository?.full_name===REPO;
export function verifyRuns(up,down,c,upstreamId,workflow){
 need(workflow?.path===WORKFLOW&&workflow.id===DOWNSTREAM_ID,'downstream-workflow');
 need(up?.total_count===1&&up.workflow_runs?.length===1&&down?.total_count===2&&down.workflow_runs?.length===2,'ambiguous-run-history');
 const u=up.workflow_runs[0],o=down.workflow_runs.find(r=>r.id===ORIGINAL_RUN),d=down.workflow_runs.find(r=>String(r.id)===c.runId);
 need(u.id===upstreamId&&u.workflow_id===UPSTREAM_ID&&[UPSTREAM_PATH,UPSTREAM_PATH+'@main'].includes(u.path)&&u.head_sha===c.producerSha&&u.head_branch==='main'&&u.event==='push'&&u.status==='completed'&&u.conclusion==='success'&&u.run_attempt===1&&u.repository?.full_name===REPO&&u.head_repository?.full_name===REPO,'upstream-api-mismatch');
 need(downSubject(o)&&o.head_sha===ORIGINAL_MERGE&&o.run_number===1&&o.status==='completed'&&o.conclusion==='failure','original-consumption-unverified');
 need(downSubject(d)&&d.id!==ORIGINAL_RUN&&d.head_sha===c.producerSha&&d.status==='in_progress'&&d.run_number===2&&c.runNumber===2,'downstream-api-mismatch');
 return {authorization:'issue-559-comment-8012509037',previousRun:ORIGINAL_RUN,previousConclusion:'failure',previousProducer:ORIGINAL_MERGE,upstreamId:u.id,upstreamWorkflowId:UPSTREAM_ID,upstreamPath:UPSTREAM_PATH,upstreamAttempt:1,downstreamId:d.id,downstreamWorkflowId:workflow.id,downstreamRunNumber:2,downstreamAttempt:1,producerSha:c.producerSha,firstParent:ORIGINAL_MERGE,upstreamCreatedAt:u.created_at,downstreamCreatedAt:d.created_at};
}
async function authorizeCollection(c){
 const git=(...a)=>execFileSync('/usr/bin/git',['-C',c.workspace,...a],{encoding:'utf8',env:childEnv,stdio:['ignore','pipe','pipe'],timeout:10000}).trim();
 need(git('rev-parse','HEAD')===c.producerSha,'producer-head');
 verifyCorrection(git('rev-parse','HEAD^1'),git('diff','--no-renames','--name-status','HEAD^1','HEAD').split('\n').sort().join('\n'),git('rev-parse','HEAD^1:'+WORKFLOW),git('rev-parse','HEAD^1:'+UPSTREAM_PATH),git('rev-parse','HEAD:'+UPSTREAM_PATH),git('rev-parse','HEAD^1:'+CATALOG),git('rev-parse','HEAD:'+CATALOG));
 const parents=git('rev-list','--parents','-n','1','HEAD').split(' ').slice(1),integratedTree=git('rev-parse','HEAD^{tree}');need(parents.length===2,'integrated-material-tree');const headTree=git('rev-parse','HEAD^2^{tree}');
 const event=JSON.parse(fs.readFileSync(process.env.GITHUB_EVENT_PATH,'utf8')),id=verifyUpstream(event,c);
 const token=process.env.GITHUB_TOKEN;need(typeof token==='string'&&token.length>0,'actions-read-token');
 const api=async p=>{const r=await fetch('https://api.github.com/repos/'+REPO+p,{redirect:'error',headers:{Authorization:'Bearer '+token,Accept:'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28'},signal:AbortSignal.timeout(10000)});need(r.ok&&!r.headers.get('link'),'api-pagination-or-status');return r.json();};
 const get=async()=>{const branch=await api('/branches/main');need(branch.protected===true&&branch.commit?.sha===c.producerSha,'current-main-drift');const upstream=await api('/actions/workflows/'+UPSTREAM_ID);need(upstream.id===UPSTREAM_ID&&upstream.path===UPSTREAM_PATH&&upstream.name==='Validate PR','upstream-workflow-api');const n=uniqueCorrectionPull(await api('/commits/'+c.producerSha+'/pulls?per_page=100'));const merged=verifyMergedPull(await api('/pulls/'+n),c,parents,integratedTree,headTree,n);const wf=await api('/actions/workflows/'+DOWNSTREAM_ID);const up=await api('/actions/workflows/'+UPSTREAM_ID+'/runs?head_sha='+c.producerSha+'&event=push&branch=main&per_page=100');const down=await api('/actions/workflows/'+DOWNSTREAM_ID+'/runs?per_page=100');return {...verifyRuns(up,down,c,id,wf),...merged};};
 const first=await get(),second=await get();need(JSON.stringify(first)===JSON.stringify(second),'run-history-drift');delete process.env.GITHUB_TOKEN;return first;
}

const OCI=Object.freeze({index:'application/vnd.oci.image.index.v1+json',manifest:'application/vnd.oci.image.manifest.v1+json',config:'application/vnd.oci.image.config.v1+json'});
const SIZES=Object.freeze({index:10301,manifest:2867,config:8871});
const DIGEST=/^sha256:[a-f0-9]{64}$/;
const dockerVersion=/^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$/;
const apiVersion=/^[0-9]{1,3}\.[0-9]{1,3}$/;
const cleanDigest=x=>typeof x==='string'&&DIGEST.test(x)?x:null;
const cleanVersion=(v,re)=>typeof v==='string'&&re.test(v)?v:null;
const descriptor=x=>({digest:cleanDigest(x?.digest),size:Number.isSafeInteger(x?.size)&&x.size>=0?x.size:null,mediaType:Object.values(OCI).includes(x?.mediaType)?x.mediaType:null,platform:x?.platform==null?null:{os:x.platform.os==='linux'?'linux':'other',arch:x.platform.architecture==='amd64'?'amd64':'other',variant:x.platform.variant==null||x.platform.variant===''?'none':'other'}});
const platformOK=x=>x?.os==='linux'&&x.architecture==='amd64'&&(x.variant==null||x.variant==='');
const descriptorOK=(x,pin,size,mediaType)=>x?.digest===pin&&x.size===size&&x.mediaType===mediaType;
const record=(o,predicate,value)=>{o.predicates[predicate]=value===true;return o.predicates[predicate];};
const guard=(o,checks,reason)=>{const values=Object.entries(checks).map(([k,v])=>record(o,k,v));need(values.every(Boolean),reason);};
export function newImageObservation(){return {phase:'not-started',verified:false,engine:null,registry:{},image:null,containers:{},cliInvocations:{},predicates:{}};}
// Moby docker-v29.4.2: classic img.ID() vs containerd target.Digest.
// Unknown or unreviewed API versions and contradictory storage signals fail shut.
export function verifyEngine(v,o){
 const status=v?.driverStatus;
 const valid=Array.isArray(status)&&status.length>0&&status.every(x=>Array.isArray(x)&&x.length===2&&x.every(y=>typeof y==='string'))&&new Set(status.map(x=>x[0])).size===status.length;
 const fields=new Map(valid?status:[]),marker=fields.get('driver-type');
 const classic=valid&&v.driver==='overlay2'&&!fields.has('driver-type')&&fields.has('Backing Filesystem')&&fields.get('Supports d_type')==='true';
 const modern=valid&&['overlayfs','overlay2'].includes(v.driver)&&marker==='io.containerd.snapshotter.v1'&&!fields.has('Backing Filesystem')&&!fields.has('Supports d_type');
 const backend=classic&&!modern?'classic':modern&&!classic?'containerd':null;
 o.engine={client:cleanVersion(v?.client,dockerVersion),server:cleanVersion(v?.server,dockerVersion),clientAPI:cleanVersion(v?.clientAPI,apiVersion),serverAPI:cleanVersion(v?.serverAPI,apiVersion),driver:['overlay2','overlayfs'].includes(v?.driver)?v.driver:'other',driverType:marker==='io.containerd.snapshotter.v1'?marker:marker===undefined?null:'other',classicBackingFilesystem:fields.has('Backing Filesystem'),classicSupportsDType:fields.get('Supports d_type')==='true',statusShape:valid,backend,os:v?.os==='linux'?'linux':'other',arch:v?.arch==='x86_64'?'x86_64':'other'};
 guard(o,{'version-reviewed':o.engine.client==='29.4.2'&&o.engine.server==='29.4.2'&&o.engine.clientAPI==='1.54'&&o.engine.serverAPI==='1.54','engine-platform':o.engine.os==='linux'&&o.engine.arch==='x86_64','backend-unambiguous':backend!==null},'engine-identity');
 return backend;
}
export function checkRegistryBytes(raw,o,pin=PIN,sizes=SIZES){
 const j={};
 for(const name of ['index','manifest','config']){
  const b=raw?.[name],digest=Buffer.isBuffer(b)?'sha256:'+sha(b):null,size=Buffer.isBuffer(b)?b.length:null;
  o.registry[name]={digest,size};
  guard(o,{['registry-'+name+'-digest']:digest===pin[name],['registry-'+name+'-size']:size===sizes[name]},'registry-bytes');
  try{j[name]=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(b));}catch{throw Error('C0:registry-json');}
  need(j[name]&&typeof j[name]==='object'&&!Array.isArray(j[name]),'registry-json');
 }
 const matches=Array.isArray(j.index.manifests)?j.index.manifests.filter(x=>x?.platform?.os==='linux'&&x.platform.architecture==='amd64'):[];
 const child=matches.length===1?matches[0]:null,config=j.manifest.config;
 o.registry.child=descriptor(child);o.registry.configDescriptor=descriptor(config);
 o.registry.configPlatform={os:j.config?.os==='linux'?'linux':'other',arch:j.config?.architecture==='amd64'?'amd64':'other',variant:j.config?.variant==null||j.config.variant===''?'none':'other'};
 guard(o,{'index-schema':j.index.schemaVersion===2&&j.index.mediaType===OCI.index,'sole-linux-amd64-child':matches.length===1&&platformOK(child?.platform),'index-to-manifest':descriptorOK(child,pin.manifest,sizes.manifest,OCI.manifest),'manifest-schema':j.manifest.schemaVersion===2&&j.manifest.mediaType===OCI.manifest,'manifest-to-config':descriptorOK(config,pin.config,sizes.config,OCI.config),'config-platform':platformOK(j.config)},'registry-chain');
 return true;
}
const repoDigest=x=>typeof x==='string'&&/^(postgres|library\/postgres|docker\.io\/library\/postgres)@sha256:[a-f0-9]{64}$/.test(x)?x:null;
export function checkImage(x,backend,o){
 const rd=Array.isArray(x?.repoDigests)?x.repoDigests:[];
 o.image={reference:IMAGE,id:cleanDigest(x?.id),os:x?.os==='linux'?'linux':'other',architecture:x?.arch==='amd64'?'amd64':'other',repoDigests:rd.slice(0,32).map(repoDigest),repoDigestCount:rd.length,descriptor:x?.descriptor==null?null:descriptor(x.descriptor)};
 const desc=x?.descriptor,descMatch=descriptorOK(desc,PIN.manifest,SIZES.manifest,OCI.manifest)&&(desc?.platform==null||platformOK(desc.platform));
 guard(o,{'image-platform':x?.os==='linux'&&x?.arch==='amd64','image-repository-manifest':rd.length<=32&&rd.some(v=>repoDigest(v)&&v.endsWith('@'+PIN.manifest)),'image-backend-id':(backend==='classic'&&x?.id===PIN.config)||(backend==='containerd'&&x?.id===PIN.manifest),'image-descriptor':backend==='containerd'?descMatch:backend==='classic'&&(desc==null||descMatch)},'image-pin');
 return Object.freeze({backend,id:x.id});
}
export function checkContainerIdentity(x,proof,o,name){
 const desc=x?.imageManifestDescriptor,match=descriptorOK(desc,PIN.manifest,SIZES.manifest,OCI.manifest)&&platformOK(desc?.platform);
 const idOK=proof?.backend==='containerd'?x?.image===PIN.manifest&&proof.id===PIN.manifest:proof?.backend==='classic'&&x?.image===PIN.config&&proof.id===PIN.config;
 const descriptorOKForBackend=proof?.backend==='containerd'?match:proof?.backend==='classic'&&(desc==null||match);
 // Keep only strictly bounded identity fields; not docker inspect Config.Env or raw error text.
 o.containers[name]={image:cleanDigest(x?.image),descriptor:desc==null?null:descriptor(desc),idMatch:idOK===true,descriptorMatch:descriptorOKForBackend===true};
 need(idOK&&descriptorOKForBackend,'container-image-pin');
}
const REGISTRY='https://registry-1.docker.io/v2/library/postgres';
export function permittedBlobRedirect(s){
 try{const u=new URL(s);return u.protocol==='https:'&&!u.username&&!u.password&&!u.port&&!u.hash&&u.hostname==='production.cloudfront.docker.com';}catch{return false;}
}
async function boundedBytes(response,limit){
 need(response.ok&&response.body,'registry-http');
 const reader=response.body.getReader();const parts=[];let count=0;
 try{while(true){const {value,done}=await reader.read();if(done)break;count+=value.byteLength;need(count<=limit,'registry-size-limit');parts.push(Buffer.from(value));}}finally{await reader.cancel().catch(()=>{});}
 return Buffer.concat(parts,count);
}
export async function readRegistry(o,active,fetcher=fetch){
 // Anonymous public read-only token scoped to the already permitted Docker Hub repo.
 // Never forward authorization to the CDN, persist a token/URL or log raw responses.
 active();o.registry.transportStage='anonymous-token';
 const t=await fetcher('https://auth.docker.io/token?service=registry.docker.io&scope=repository%3Alibrary%2Fpostgres%3Apull',{redirect:'error',signal:AbortSignal.timeout(15000)});o.registry.tokenStatus=t.status;
 const token=JSON.parse((await boundedBytes(t,65536)).toString('utf8')).token;
 need(typeof token==='string'&&token.length>0&&token.length<32768,'registry-anonymous-token');
 const get=async(name,resource,digest,accept,blob=false)=>{
  active();o.registry.transportStage=name;
  const r=await fetcher(REGISTRY+'/'+resource+'/'+digest,{redirect:'manual',headers:{Authorization:'Bearer '+token,Accept:accept,'Accept-Encoding':'identity'},signal:AbortSignal.timeout(20000)});
  o.registry[name+'Transport']={status:r.status,redirect:false};
  if(blob&&[302,307].includes(r.status)){
   const href=r.headers.get('location');const allowed=permittedBlobRedirect(href);o.registry[name+'Transport'].redirect=true;o.registry[name+'Transport'].approvedHost=allowed;need(allowed,'registry-redirect');await r.body?.cancel().catch(()=>{});
   const redirected=await fetcher(href,{redirect:'error',headers:{'Accept-Encoding':'identity'},signal:AbortSignal.timeout(20000)});o.registry[name+'Transport'].finalStatus=redirected.status;const b=await boundedBytes(redirected,SIZES[name]);o.registry[name]={digest:'sha256:'+sha(b),size:b.length};return b;
  }
  need(r.status===200,'registry-http');
  const b=await boundedBytes(r,SIZES[name]);o.registry[name]={digest:'sha256:'+sha(b),size:b.length};return b;
 };
 const out={index:await get('index','manifests',PIN.index,OCI.index),manifest:await get('manifest','manifests',PIN.manifest,OCI.manifest),config:await get('config','blobs',PIN.config,'application/octet-stream',true)};
 o.registry.transportStage='completed';return out;
}
export function checkIsolation(db,side,all,namespace,proof,o){
 need(db&&side&&ID.test(db.id)&&ID.test(side.id)&&db.id!==side.id&&Array.isArray(all)&&[...all].sort().join(',')===[db.id,side.id].sort().join(','),'unexpected-container');
 for(const [name,x] of [['db',db],['observer',side]]){
  checkContainerIdentity(x,proof,o,name);
  need(x.running===true&&Number.isInteger(x.pid)&&x.pid>0&&x.user==='70:70'&&x.host.Privileged===false&&x.host.ReadonlyRootfs===true&&x.host.PidMode===''&&x.host.IpcMode==='private'&&x.host.UTSMode===''&&x.host.PublishAllPorts===false&&x.host.CapDrop?.includes('ALL')&&x.host.SecurityOpt?.some(y=>y==='no-new-privileges'||y==='no-new-privileges:true'),'container-security');
  need(!x.host.Binds?.length&&!x.host.Devices?.length&&!x.host.VolumesFrom?.length&&!Object.keys(x.host.PortBindings||{}).length&&Object.values(x.ports||{}).every(v=>v===null||Array.isArray(v)&&v.length===0)&&Array.isArray(x.mounts)&&x.mounts.every(m=>m.Type==='tmpfs'&&['/var/lib/postgresql/data','/run/postgresql','/tmp'].includes(m.Destination)),'mount-or-published-port');
  const tm=x.host.Tmpfs||{};need(Object.keys(tm).sort().join(',')==='/run/postgresql,/tmp,/var/lib/postgresql/data'&&Object.entries(tm).every(([k,v])=>{const set=String(v).split(',');return ['rw','nosuid','nodev','uid=70','gid=70',k==='/run/postgresql'?'mode=0770':'mode=0700',...(k==='/run/postgresql'?[]:['noexec'])].every(f=>set.includes(f));}),'tmpfs-boundary');
 }
 need(db.host.NetworkMode==='none'&&side.host.NetworkMode==='container:'+db.id&&/^net:\[[1-9][0-9]*\]$/.test(namespace[0])&&namespace[0]===namespace[1],'network-namespace');
 return {dbContainer:db.id,observerContainer:side.id,networkNamespace:namespace[0],network:'none+same-container-namespace',hostMounts:0,publishedPorts:0,containerCount:2,config:PIN.config,manifest:PIN.manifest,backend:proof.backend,platform:PIN.platform};
}
// docker/cli v29.4.2 version output uses a tabwriter: never delimit it by tabs.
export const DOCKER_FORMATS=Object.freeze({
 version:'[{{json .Client.Version}},{{json .Server.Version}},{{json .Client.APIVersion}},{{json .Server.APIVersion}}]',
 info:'[{{json .Driver}},{{json .DriverStatus}},{{json .OSType}},{{json .Architecture}}]',
 image:'[{{json .ID}},{{json .Os}},{{json .Architecture}},{{json .RepoDigests}},{{json .Descriptor}}]',
 container:'[{{json .ID}},{{json .Image}},{{json .ImageManifestDescriptor}},{{json .State.Pid}},{{json .State.Running}},{{json .HostConfig}},{{json .Mounts}},{{json .Config.User}},{{json .NetworkSettings.Ports}}]'
});
// Use Go typed fields (.ID, not the JSON key .Id) so typed rendering handles
// nullable descriptor pointers; the CLI raw map fallback uses missingkey=error.
export function observeDockerFormat(o,kind,invoke){
 need(Object.hasOwn(DOCKER_FORMATS,kind),'docker-format-kind');
 const key=o.phase+':'+kind;
 try{const raw=invoke(DOCKER_FORMATS[kind]);o.cliInvocations[key]='ok';return raw;}
 catch{o.cliInvocations[key]='failed';throw Error('C0:docker-'+kind+'-invocation');}
}
function dockerArray(raw,length,reason){
 let a;try{a=JSON.parse(raw);}catch{throw Error('C0:'+reason);}
 need(Array.isArray(a)&&a.length===length,reason);return a;
}
export function parseEngineOutput(version,info){
 const v=dockerArray(version,4,'engine-format'),d=dockerArray(info,4,'engine-format');
 return {client:v[0],server:v[1],clientAPI:v[2],serverAPI:v[3],driver:d[0],driverStatus:d[1],os:d[2],arch:d[3]};
}
export function parseImageOutput(raw){
 const v=dockerArray(raw,5,'image-format');
 return {id:v[0],os:v[1],arch:v[2],repoDigests:v[3],descriptor:v[4]};
}
export function parseContainerOutput(raw,id){
 const v=dockerArray(raw,9,'inspect-format');
 need(ID.test(id)&&v[0]===id&&typeof v[4]==='boolean'&&Number.isSafeInteger(v[3])&&v[5]&&typeof v[5]==='object'&&!Array.isArray(v[5])&&Array.isArray(v[6])&&typeof v[7]==='string'&&(v[8]===null||typeof v[8]==='object'&&!Array.isArray(v[8])),'inspect-format');
 return {id:v[0],image:v[1],imageManifestDescriptor:v[2],pid:v[3],running:v[4],host:v[5],mounts:v[6],user:v[7],ports:v[8]};
}
const childEnv={PATH:'/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',HOME:'/tmp',LC_ALL:'C'};
const labels='org.training-system.issue559.c0';
const dockerSocket='/run/docker.sock';
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
export const probeExited=p=>Number.isInteger(p.exitCode)||typeof p.signalCode==='string'&&p.signalCode.length>0;
export async function waitForProbeExit(p,ms=3000){
 if(probeExited(p))return true;
 await new Promise(resolve=>{const done=()=>{clearTimeout(timer);p.removeListener('exit',done);resolve();};const timer=setTimeout(done,ms);p.once('exit',done);if(probeExited(p))done();});
 return probeExited(p);
}
function makeDocker(c,isActive=()=>true){
 const active=()=>need(isActive(),'interrupted');
 const resources={db:null,observer:null,extra:null,fixture:null,probe:null,temp:null,adminReady:null,records:[],ambiguous:false,started:false,imageProof:null,imageObservation:null};const runLabel=labels+'='+c.runId+'-'+randomBytes(6).toString('hex');
 const exec=(bin,args,input,limit=30000)=>{
  try{return execFileSync(bin,args,{input,encoding:'utf8',timeout:limit,maxBuffer:2*1024*1024,env:childEnv,stdio:['pipe','pipe','pipe']}).trim();}
  catch{throw Error('C0:trusted-command-failed');}
 };
 const docker=(args,input,timeout)=>{if(['run','pull'].includes(args[0]))active();try{return exec('/usr/bin/docker',['--host','unix:///run/docker.sock',...args],input,timeout);}catch(e){if(['run','rm'].includes(args[0]))resources.ambiguous=true;throw e;}};
 function inspect(id){
  need(ID.test(id),'container-id');
  return parseContainerOutput(observeDockerFormat(resources.imageObservation,'container',fmt=>docker(['container','inspect','--format',fmt,id])),id);
 }
 function list(all=false){const s=docker(['ps',...(all?['--all']:[]),'--quiet','--no-trunc']);return s?s.split('\n'):[];}
 function labelled(){const s=docker(['ps','--all','--quiet','--no-trunc','--filter','label='+runLabel]);return s?s.split('\n'):[];}
 function namespace(pid){need(Number.isSafeInteger(pid)&&pid>0,'pid');const p='/proc/'+pid+'/ns/net';try{return fs.readlinkSync(p);}catch{return exec('/usr/bin/sudo',['-n','/usr/bin/readlink',p]);}}
 const common=['--pull','never','--platform','linux/amd64','--detach','--read-only','--ipc','private','--user','70:70','--cap-drop','ALL','--security-opt','no-new-privileges','--tmpfs','/var/lib/postgresql/data:rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70','--tmpfs','/run/postgresql:rw,nosuid,nodev,mode=0770,uid=70,gid=70','--tmpfs','/tmp:rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70'];
 function admin(database,sql){need(database==='postgres'||/^i559_(?:empty|control)_[a-f0-9]{12}$/.test(database),'admin-db');return docker(['exec','-i','--user','70:70',resources.db,'psql','-X','-qAt','-v','ON_ERROR_STOP=1','-U','postgres','-d',database],sql+'\n');}
 const readSQL=q=>'BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\n'+q+'\nCOMMIT;\n';
 function observerArgs(f,app='issue559_c0_reader'){
  need(TAG.test(f.tag)&&/^[a-f0-9]{48}$/.test(f.secret),'fixture-secret-shape');
  return ['exec','-i','--user','70:70',resources.observer,'sh','-c','IFS= read -r p || exit 64; export PGPASSWORD="$p"; export PGAPPNAME="$1"; shift; exec psql -X -qAt -v ON_ERROR_STOP=1 -h 127.0.0.1 -p 5432 "$@"','sh',app,'-U',ownerName(f.tag),'-d',dbName(f.tag)];
 }
 function obs(f,sql){return docker(observerArgs(f),f.secret+'\n'+sql+'\n');}
 return {
 async prepareImage(o){
   active();o.phase='image-only';resources.imageObservation=o;
   need(fs.realpathSync(dockerSocket)===dockerSocket&&fs.lstatSync(dockerSocket).isSocket(),'local-docker-socket');
   need(exec('/usr/bin/git',['-C',c.workspace,'rev-parse','HEAD'])===c.producerSha,'checkout-head');
   need(exec('/usr/bin/git',['-C',c.workspace,'diff','--name-only','HEAD','--',WORKFLOW,'scripts/ci','docs/execution-plans/active/2026-12-issue-559-disposable-preflight.md'])==='','producer-working-tree');
   const engine=()=>parseEngineOutput(observeDockerFormat(o,'version',fmt=>docker(['version','--format',fmt])),observeDockerFormat(o,'info',fmt=>docker(['info','--format',fmt])));
   o.phase='engine-before-pull';const backend=verifyEngine(engine(),o);
   guard(o,{'host-containerless-before-pull':list(true).length===0},'dedicated-host-job');
   o.phase='registry-chain';checkRegistryBytes(await readRegistry(o,active),o);
   o.phase='pinned-pull';docker(['pull','--platform','linux/amd64',IMAGE],undefined,120000);
   o.phase='engine-after-pull';const after=newImageObservation();try{verifyEngine(engine(),after);}finally{o.engineAfterPull=after.engine;o.engineAfterPullPredicates=after.predicates;}
   guard(o,{'engine-stable':JSON.stringify(after.engine)===JSON.stringify(o.engine),'host-containerless-after-pull':list(true).length===0},'engine-drift');
   o.phase='image-inspect';
   resources.imageProof=checkImage(parseImageOutput(observeDockerFormat(o,'image',fmt=>docker(['image','inspect','--format',fmt,IMAGE]))),backend,o);
   o.verified=true;o.phase='image-verified';
   return resources.imageProof;
 },
 async prepare(proof){
   active();need(resources.imageProof===proof&&resources.imageObservation?.verified===true,'image-phase-unverified');
   resources.imageObservation.phase='c0-disposable';resources.started=true;
   resources.temp=fs.mkdtempSync(path.join(c.temp,'i559-c0-'));fs.chmodSync(resources.temp,0o700);
   const envFile=path.join(resources.temp,'postgres.env');
   fs.writeFileSync(envFile,'POSTGRES_PASSWORD='+randomBytes(24).toString('hex')+'\nPOSTGRES_HOST_AUTH_METHOD=scram-sha-256\nPOSTGRES_INITDB_ARGS=--auth-host=scram-sha-256 --auth-local=peer\n',{flag:'wx',mode:0o600});
   need((fs.lstatSync(envFile).mode&0o777)===0o600,'private-env-file');
   try{
    resources.db=docker(['run',...common,'--network','none','--label',runLabel,'--env-file',envFile,IMAGE,'postgres','-c','listen_addresses=127.0.0.1'],undefined,30000);
   }finally{fs.rmSync(envFile,{force:true});}
   need(ID.test(resources.db),'db-container-id');checkContainerIdentity(inspect(resources.db),resources.imageProof,resources.imageObservation,'db');
   let ready=false;for(let i=0;i<30;i++){try{docker(['exec','--user','70:70',resources.db,'pg_isready','-h','127.0.0.1','-p','5432','-U','postgres','-d','postgres']);ready=true;break;}catch{await sleep(1000);}}
   need(ready,'pg-final-tcp-not-ready');
   const first=parseJsonLines(admin('postgres',readSQL(ADMIN_READY_SQL)),1)[0];
   await sleep(1000);
   docker(['exec','--user','70:70',resources.db,'pg_isready','-h','127.0.0.1','-p','5432','-U','postgres','-d','postgres']);
   const second=parseJsonLines(admin('postgres',readSQL(ADMIN_READY_SQL)),1)[0];
   resources.adminReady=checkAdminReady(first,second);
   resources.observer=docker(['run',...common,'--network','container:'+resources.db,'--label',runLabel,'--entrypoint','sleep',IMAGE,'600']);
   need(ID.test(resources.observer),'observer-container-id');checkContainerIdentity(inspect(resources.observer),resources.imageProof,resources.imageObservation,'observer');
 },
 boundary(){
   const a=inspect(resources.db),b=inspect(resources.observer);
   return {...checkIsolation(a,b,list(),[namespace(a.pid),namespace(b.pid)],resources.imageProof,resources.imageObservation),adminReady:resources.adminReady};
 },
 async provision(tag=randomBytes(6).toString('hex'),withControl=false){
   need(TAG.test(tag)&&!resources.fixture,'fixture-state');
   const owner=ownerName(tag),db=dbName(tag),control=controlName(tag);
   need(resources.adminReady,'admin-final-not-proven');
   const now=parseJsonLines(admin('postgres',readSQL(ADMIN_READY_SQL)),1)[0];
   const rechecked=checkAdminReady(now,now);
   need(JSON.stringify(rechecked)===JSON.stringify(resources.adminReady),'admin-postmaster-drift');
   const found=admin('postgres',readSQL("SELECT count(*) FROM pg_catalog.pg_roles WHERE rolname='"+owner+"'; SELECT count(*) FROM pg_catalog.pg_database WHERE datname IN ('"+db+"','"+control+"');"));
   need(found==='0\n0','preexisting-target');
   // Track only exact names after positive absence proof, so cleanup never touches other targets.
   active();const secret=randomBytes(24).toString('hex');resources.fixture={tag,secret,withControl};
   admin('postgres',"CREATE ROLE "+owner+" LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD '"+secret+"';\nCREATE DATABASE "+db+" OWNER "+owner+" TEMPLATE template0;"+(withControl?"\nCREATE DATABASE "+control+" OWNER "+owner+" TEMPLATE template0;":""));
   return resources.fixture;
 },
 verifyAdminDenied(){
   let denied=false;try{execFileSync('/usr/bin/docker',['--host','unix:///run/docker.sock','exec','--env','PGPASSFILE=/dev/null','--user','70:70',resources.observer,'psql','-X','-w','-qAt','-h','127.0.0.1','-p','5432','-U','postgres','-d','postgres','-c','SELECT 1'],{encoding:'utf8',timeout:10000,maxBuffer:65536,env:childEnv,stdio:['ignore','pipe','pipe']});}catch(e){denied=Number.isInteger(e.status)&&e.status!==0&&typeof e.stderr==='string'&&/no password supplied/i.test(e.stderr);}
   need(denied,'admin-auth-not-proven-denied');return true;
 },
 identity(f,control=false){need(!control||f.withControl,'no-control');return parseJsonLines(admin(control?controlName(f.tag):dbName(f.tag),readSQL(IDENTITY_SQL)),1)[0];},
 census(f,control=false){need(!control||f.withControl,'no-control');return parseJsonLines(admin(control?controlName(f.tag):dbName(f.tag),readSQL(censusQuery)),1)[0];},
 schema(f,control=false){need(!control||f.withControl,'no-control');return docker(['exec','--user','70:70',resources.db,'pg_dump','-U','postgres','--schema-only','--no-password',control?controlName(f.tag):dbName(f.tag)]);},
 samples(f){return parseJsonLines(obs(f,readSQL(localInspectionQuery)+'\n'+readSQL(localInspectionQuery)),2);},
 async competing(f){
   // Trusted read-only sleeping observer in an ordinary session, no writer or external port.
   const args=['--host','unix:///run/docker.sock',...observerArgs(f,'issue559_c0_probe')];
   active();const p=spawn('/usr/bin/docker',args,{env:childEnv,stdio:['pipe','ignore','ignore']});resources.probe=p;
   let processError=false;p.on('error',()=>{processError=true;});p.stdin.on('error',()=>{processError=true;});
   p.stdin.end(f.secret+'\nBEGIN READ ONLY; SELECT pg_catalog.pg_sleep(20); COMMIT;\n');
   let seen=false;try{
     for(let i=0;i<20;i++){need(!processError&&p.exitCode===null,'probe-process');if(admin(dbName(f.tag),readSQL("SELECT count(*) FROM pg_catalog.pg_stat_activity WHERE application_name='issue559_c0_probe' AND datname=pg_catalog.current_database();"))==='1'){seen=true;break;}await sleep(250);}
     need(seen,'probe-not-observed');
     const o=this.samples(f);need(o.every(x=>x.otherSessions>=1),'competing-session-not-seen');
     return o;
   }finally{try{if(!probeExited(p))p.kill('SIGTERM');const stopped=await waitForProbeExit(p);resources.records.push({kind:'probe-process',verified:stopped});if(stopped)resources.probe=null;else{resources.ambiguous=true;throw Error('C0:probe-exit-unverified');}}catch(e){resources.ambiguous=true;throw e;}}
 },
 async makeNonempty(f){active();obs(f,'CREATE TABLE public.issue559_c0_probe (id integer);');},
 extraContainer(){
   resources.extra=docker(['run',...common,'--network','container:'+resources.db,'--label',runLabel,'--entrypoint','sleep',IMAGE,'60']);need(ID.test(resources.extra),'extra-container-id');checkContainerIdentity(inspect(resources.extra),resources.imageProof,resources.imageObservation,'extra');
 },
 clearExtra(){if(resources.extra){docker(['rm','-f',resources.extra]);need(!list(true).includes(resources.extra),'extra-still-live');resources.records.push({kind:'container',id:resources.extra,verified:true});resources.extra=null;}},
 dropFixture(){
   if(!resources.fixture)return true;
   const {tag,withControl}=resources.fixture;need(TAG.test(tag),'cleanup-tag');
   admin('postgres','DROP DATABASE IF EXISTS '+dbName(tag)+' WITH (FORCE);'+(withControl?'\nDROP DATABASE IF EXISTS '+controlName(tag)+' WITH (FORCE);':'')+'\nDROP ROLE IF EXISTS '+ownerName(tag)+';');
   const proof=admin('postgres',readSQL("SELECT count(*) FROM pg_catalog.pg_roles WHERE rolname='"+ownerName(tag)+"'; SELECT count(*) FROM pg_catalog.pg_database WHERE datname IN ('"+dbName(tag)+"','"+controlName(tag)+"');"));
   need(proof==='0\n0','cleanup-fixture-unverified');resources.records.push({kind:'fixture',tag,withControl,roleCount:0,databaseCount:0,verified:true});resources.fixture=null;return true;
 },
 cleanup(){
   if(!resources.started)return {complete:true,notStarted:true,disposableOnly:true,records:[]};
   let complete=!resources.ambiguous; if(resources.ambiguous)resources.records.push({kind:'daemon-mutation-outcome',verified:false});
   if(resources.probe)try{if(!probeExited(resources.probe))resources.probe.kill('SIGTERM');const verified=probeExited(resources.probe);resources.records.push({kind:'probe-process',verified});if(!verified)complete=false;}catch{complete=false;resources.records.push({kind:'probe-process',verified:false});}
   if(resources.fixture)try{this.dropFixture();}catch{complete=false;resources.records.push({kind:'fixture',tag:resources.fixture.tag,withControl:resources.fixture.withControl,verified:false});}
   let leftovers=[];try{leftovers=labelled();resources.records.push({kind:'label-reconcile',ids:leftovers.filter(x=>ID.test(x)),verified:leftovers.every(x=>ID.test(x))});}catch{complete=false;resources.records.push({kind:'label-reconcile',verified:false});}
   for(const id of new Set([resources.extra,resources.observer,resources.db,...leftovers])){
     if(!id)continue;try{need(ID.test(id),'cleanup-container-id');if(list(true).includes(id))docker(['rm','-f','-v',id]);need(!list(true).includes(id),'cleanup-container-unverified');resources.records.push({kind:'container',id,verified:true});}catch{complete=false;resources.records.push({kind:'container',id:ID.test(id)?id:null,verified:false});}
   }
   try{need(labelled().length===0,'labelled-resource-remains');resources.records.push({kind:'label-final',verified:true});}catch{complete=false;resources.records.push({kind:'label-final',verified:false});}
   if(resources.temp)try{fs.rmSync(resources.temp,{recursive:true,force:true});need(!fs.existsSync(resources.temp),'cleanup-temp');resources.records.push({kind:'private-temp',verified:true});}catch{complete=false;resources.records.push({kind:'private-temp',verified:false});}
   return {complete,disposableOnly:true,runLabel,records:resources.records};
 }
 };
}
function reject(fn,marker){let ok=false;try{fn();}catch(e){ok=String(e?.message)==='C0:'+marker;}need(ok,'negative-not-rejected-'+marker);}
export async function runReview(adapter,clock=Date.now){
 const evidence={state:'inconclusive',positive:null,negative:[],cleanup:{complete:false},executionAuthorized:false,lease:null,imageObservation:newImageObservation()};
 try{
  const beforePrepare=clock();need(Number.isSafeInteger(beforePrepare),'interrupted-before-prepare');const proof=await adapter.prepareImage(evidence.imageObservation);need(evidence.imageObservation.verified===true&&evidence.imageObservation.phase==='image-verified'&&proof?.backend===evidence.imageObservation.engine?.backend&&((proof.backend==='classic'&&proof.id===PIN.config)||(proof.backend==='containerd'&&proof.id===PIN.manifest)),'image-phase-unverified');need(Number.isSafeInteger(clock()),'interrupted-before-prepare');await adapter.prepare(proof);const start=clock();need(Number.isSafeInteger(start)&&start>=beforePrepare,'lease-expired');const expires=start+120000;let previous=start;const leaseCheck=()=>{const now=clock();need(Number.isSafeInteger(now)&&now>=previous&&now<expires,'lease-expired');previous=now;};evidence.lease={nonce:randomBytes(16).toString('hex'),startMs:start,expiresMs:expires,scope:'single-C0-disposable-run',activation:false};leaseCheck();const boundary=adapter.boundary();leaseCheck();const f=await adapter.provision(undefined,true);leaseCheck();
  const identity=adapter.identity(f),controlIdentity=adapter.identity(f,true),control=adapter.census(f,true),target=adapter.census(f,false);
  need(controlIdentity.cluster===identity.cluster&&controlIdentity.ownerOid===identity.ownerOid&&controlIdentity.owner===identity.owner&&controlIdentity.databaseOid!==identity.databaseOid&&controlIdentity.database===controlName(f.tag),'control-target-identity');
  const censusSha=compareCensus(control,target);
  const dumpA=normalizeFreshSchemaDump(adapter.schema(f,true)),dumpB=normalizeFreshSchemaDump(adapter.schema(f,false));need(dumpA===dumpB,'schema-pristine-mismatch');
  leaseCheck();const samples=adapter.samples(f),pair=inspectPair(...samples,identity);
  need(adapter.verifyAdminDenied(),'admin-auth-not-proven-denied');evidence.negative.push({control:'admin-credential-absent',kind:'actual-fixture',result:'rejected'});
  need(adapter.boundary().networkNamespace===boundary.networkNamespace,'namespace-race');
  const finalBoundary=adapter.boundary();need(JSON.stringify(finalBoundary)===JSON.stringify(boundary),'boundary-drift');
  evidence.positive={boundary,finalBoundary,targetIdentity:identity,controlIdentity,snapshots:samples,census:{targetSha256:validateCensus(target),controlSha256:validateCensus(control),target,control},schemaDump:{controlSha256:dumpA,targetSha256:dumpB},censusSha256:censusSha,querySha256:sha(Buffer.from(localInspectionQuery)),censusQuerySha256:sha(Buffer.from(censusQuery)),...pair};
  leaseCheck();const concurrent=await adapter.competing(f);leaseCheck();reject(()=>inspectPair(...concurrent,identity),'sql-not-pristine');evidence.negative.push({control:'extra-session',kind:'actual-fixture',result:'rejected',observedOtherSessions:concurrent.map(x=>x.otherSessions)});
  leaseCheck();adapter.extraContainer();try{reject(()=>adapter.boundary(),'unexpected-container');evidence.negative.push({control:'third-container',kind:'actual-fixture',result:'rejected'});}finally{adapter.clearExtra();}
  need(adapter.boundary().networkNamespace===boundary.networkNamespace,'namespace-race');
  need(adapter.dropFixture(),'positive-fixture-cleanup');
  leaseCheck();const n=await adapter.provision(undefined,false),nIdentity=adapter.identity(n);leaseCheck();
  await adapter.makeNonempty(n);leaseCheck();need(adapter.boundary().networkNamespace===boundary.networkNamespace,'namespace-race');const negativeSamples=adapter.samples(n);need(negativeSamples.every(x=>x.publicRelations>0),'fixture-object-not-observed');
  reject(()=>inspectPair(...negativeSamples,nIdentity),'sql-not-pristine');evidence.negative.push({control:'nonempty-catalog',kind:'actual-fixture',result:'rejected',observedRelations:negativeSamples.map(x=>x.publicRelations)});
  leaseCheck();need(adapter.dropFixture(),'negative-fixture-cleanup');leaseCheck();
  evidence.state='diagnostic-proven';
 }catch(e){const msg=typeof e?.message==='string'&&/^C0:[a-z0-9-]+$/.test(e.message)?e.message:'C0:unclassified-failure';evidence.failure=msg;}
 finally{try{evidence.cleanup=adapter.cleanup();}catch{evidence.cleanup={complete:false};}
 if(!evidence.cleanup.complete){evidence.state='inconclusive';evidence.failure='C0:cleanup-unverified';}}
 return evidence;
}
export function writeEvidence(c,e){
 const parent=path.join(c.workspace,'artifacts');if(!fs.existsSync(parent))fs.mkdirSync(parent,{mode:0o700});
 need(fs.realpathSync(parent)===parent&&fs.lstatSync(parent).isDirectory()&&!fs.lstatSync(parent).isSymbolicLink(),'artifact-parent');
 const final=path.join(parent,'issue-559-c0');need(!fs.existsSync(final),'artifact-existing');const out=fs.mkdtempSync(path.join(parent,'.i559-c0-stage-'));fs.chmodSync(out,0o700);try{
 const write=(n,b)=>fs.writeFileSync(path.join(out,n),b,{flag:'wx',mode:0o600});
 const json=x=>Buffer.from(JSON.stringify(x)+'\n');
 const inspection=json({state:e.state,positive:e.positive,failure:e.failure||null,lease:e.lease,imageObservation:e.imageObservation??null,executionAuthorized:false});
 const neg=json(e.negative),cleanup=json(e.cleanup);
 const publicContext={repository:c.repository,workflow:c.workflow,producerSha:c.producerSha,runId:c.runId,runNumber:c.runNumber,attempt:c.attempt,cut:c.cut,authorizationReceipt:e.authorizationReceipt,controllerSha256:sha(fs.readFileSync(path.join(c.workspace,'scripts/ci/issue-559-disposable-preflight.mjs'))),catalogSha256:sha(fs.readFileSync(path.join(c.workspace,'scripts/ci/issue-559-disposable-catalog.mjs'))),workflowSha256:sha(fs.readFileSync(path.join(c.workspace,WORKFLOW)))};
 const manifestBody={schemaVersion:1,kind:'issue559-c0-docker-identity-r1',...publicContext,image:PIN,state:e.state,executionAuthorized:false,members:{'inspection.json':{sha256:sha(inspection),size:inspection.length},'negative-controls.json':{sha256:sha(neg),size:neg.length},'cleanup.json':{sha256:sha(cleanup),size:cleanup.length}}};
 const {privateKey,publicKey}=generateKeyPairSync('ed25519');
 const signed=json(manifestBody),signature=sign(null,signed,privateKey),pem=publicKey.export({type:'spki',format:'pem'});
 write('inspection.json',inspection);write('negative-controls.json',neg);write('cleanup.json',cleanup);write('transcript.sig',signature);write('signing-public.pem',pem);
 // Manifest has exact canonical signed bytes; signature/public key are authenticated by origin artifact, not a human identity.
 write('manifest.json',json({signedBody:manifestBody,signedBodySha256:sha(signed),signature:{sha256:sha(signature),size:signature.length},publicKey:{sha256:sha(Buffer.from(pem)),size:Buffer.byteLength(pem)},algorithm:'Ed25519',keyTrust:'authenticated-ci-artifact-only'}));
 need(FILES.every(n=>fs.lstatSync(path.join(out,n)).isFile())&&fs.readdirSync(out).sort().join(',')===[...FILES,'manifest.json'].sort().join(',') ,'artifact-allowlist');
 fs.renameSync(out,final);
 }finally{if(fs.existsSync(out))fs.rmSync(out,{recursive:true,force:true});}
}
async function main(){
 const c=validateContext(process.env);need(process.platform==='linux'&&process.arch==='x64','platform');
 let interrupted=false;
 const stop=()=>{interrupted=true;};
 process.on('SIGTERM',stop);process.on('SIGINT',stop);
 try {
 const authorizationReceipt=await authorizeCollection(c); const e=await runReview(makeDocker(c,()=>!interrupted),()=>interrupted?NaN:Date.now());if(interrupted){e.state='inconclusive';e.failure='C0:interrupted';}
 e.authorizationReceipt=authorizationReceipt;writeEvidence(c,e);
 need(typeof process.env.GITHUB_OUTPUT==='string'&&path.isAbsolute(process.env.GITHUB_OUTPUT),'output-path');
 fs.appendFileSync(process.env.GITHUB_OUTPUT,'artifact_complete=true\n');
 console.log('issue559_c0_state='+e.state+' cleanup='+String(e.cleanup.complete));
 if(e.state!=='diagnostic-proven')process.exitCode=1;
 }finally{process.off('SIGTERM',stop);process.off('SIGINT',stop);}
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href)main().catch(()=>{console.error('issue559_c0_state=inconclusive');process.exitCode=1;});
