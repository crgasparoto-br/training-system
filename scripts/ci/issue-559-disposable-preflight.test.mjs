import test from 'node:test';
import assert from 'node:assert/strict';
import {EventEmitter} from 'node:events';
import {createHash} from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {validateContext,checkImage,checkIsolation,PIN,runReview,verifyUpstream,verifyCorrection,uniqueCorrectionPull,verifyRuns,verifyMergedPull,waitForProbeExit,writeEvidence,newImageObservation,verifyEngine,checkRegistryBytes,checkContainerIdentity,permittedBlobRedirect,readRegistry,DOCKER_FORMATS,parseEngineOutput,parseImageOutput,parseContainerOutput,observeDockerFormat} from './issue-559-disposable-preflight.mjs';
import {inspectPair,inspectObservationShape,compareCensus,validateCensus,normalizeFreshSchemaDump,parseJsonLines,CATALOGS,zeroTables,COUNT_KEYS,TRUE_KEYS,censusQuery,localInspectionQuery,checkAdminReady,ADMIN_READY_SQL} from './issue-559-disposable-catalog.mjs';
const c={GITHUB_REPOSITORY:'crgasparoto-br/training-system',GITHUB_EVENT_NAME:'workflow_run',GITHUB_REF:'refs/heads/main',GITHUB_REF_PROTECTED:'true',RUNNER_ENVIRONMENT:'github-hosted',RUNNER_OS:'Linux',RUNNER_ARCH:'X64',GITHUB_SHA:'a'.repeat(40),GITHUB_WORKFLOW_SHA:'a'.repeat(40),GITHUB_WORKFLOW_REF:'crgasparoto-br/training-system/.github/workflows/issue-559-disposable-preflight.yml@refs/heads/main',GITHUB_RUN_ID:'1234',GITHUB_RUN_ATTEMPT:'1',GITHUB_RUN_NUMBER:'2',GITHUB_WORKSPACE:'/work',RUNNER_TEMP:'/temp'};
const clone=x=>JSON.parse(JSON.stringify(x));
test('exact trusted context and one attempt',()=>assert.equal(validateContext(c).attempt,1));
for(const [key,value] of [['GITHUB_REF','refs/heads/develop'],['GITHUB_REF_PROTECTED','false'],['GITHUB_EVENT_NAME','pull_request'],['GITHUB_WORKFLOW_SHA','b'.repeat(40)],['GITHUB_RUN_ATTEMPT','2'],['RUNNER_ENVIRONMENT','self-hosted'],['RUNNER_ARCH','ARM64'],['DATABASE_URL','secret'],['PRODUCTION_DATABASE_URL','secret'],['DOCKER_HOST','tcp://other'],['DOCKER_CONTEXT','remote']])test('reject context '+key,()=>assert.throws(()=>validateContext({...c,[key]:value}),/C0:/));
const digest=b=>'sha256:'+createHash('sha256').update(b).digest('hex');
const OCI={index:'application/vnd.oci.image.index.v1+json',manifest:'application/vnd.oci.image.manifest.v1+json',config:'application/vnd.oci.image.config.v1+json'};
const platform={os:'linux',architecture:'amd64'};
const desc={digest:PIN.manifest,size:2867,mediaType:OCI.manifest,platform};
const classicEngine={client:'29.4.2',server:'29.4.2',clientAPI:'1.54',serverAPI:'1.54',driver:'overlay2',driverStatus:[['Backing Filesystem','extfs'],['Supports d_type','true']],os:'linux',arch:'x86_64'};
const modernEngine={...classicEngine,driver:'overlayfs',driverStatus:[['driver-type','io.containerd.snapshotter.v1']]};
const image={id:PIN.config,os:'linux',arch:'amd64',repoDigests:['postgres@'+PIN.manifest],descriptor:null};
const modernImage={...image,id:PIN.manifest,descriptor:desc};
const classicProof=checkImage(image,'classic',newImageObservation());
const modernProof=checkImage(modernImage,'containerd',newImageObservation());
test('Docker CLI templates are explicit JSON arrays, no tabwriter separators or full object output',()=>{
 for(const [name,fmt] of Object.entries(DOCKER_FORMATS)){
  assert.ok(fmt.startsWith('[')&&fmt.endsWith(']'));assert.ok(!fmt.includes('\t'),name);assert.ok(!fmt.includes('{{json .}}'),name);assert.ok(!fmt.includes('Config.Env'),name);
 }
 assert.ok(DOCKER_FORMATS.version.includes('{{json .Client.APIVersion}}')&&DOCKER_FORMATS.version.includes('{{json .Server.APIVersion}}'));
});
// Static selector regression independent of the implementation's field list;
// source docker/cli v29.4.2 vendored typed InspectResponse definitions use ID.
test('typed Docker image/container selector contract, no raw JSON key fallback',()=>{
 const fields={
  version:['Client.Version','Server.Version','Client.APIVersion','Server.APIVersion'],
  info:['Driver','DriverStatus','OSType','Architecture'],
  image:['ID','Os','Architecture','RepoDigests','Descriptor'],
  container:['ID','Image','ImageManifestDescriptor','State.Pid','State.Running','HostConfig','Mounts','Config.User','NetworkSettings.Ports']
 };
 for(const [name,expected] of Object.entries(fields)){
  const selectors=[...DOCKER_FORMATS[name].matchAll(/{{json \.([A-Za-z.]+)}}/g)].map(m=>m[1]);
  assert.deepEqual(selectors,expected,name);
  assert.equal(DOCKER_FORMATS[name], '['+expected.map(x=>'{{json .'+x+'}}').join(',')+']');
 }
});
for(const kind of ['version','info','image','container'])test('sanitized formatted CLI invocation failure '+kind,()=>{
 const o=newImageObservation();o.phase='image-inspect';const source='secret-output-NEVER-LOG';
 assert.throws(()=>observeDockerFormat(o,kind,fmt=>{assert.equal(fmt,DOCKER_FORMATS[kind]);throw Error(source);}),new RegExp('C0:docker-'+kind+'-invocation'));
 assert.equal(o.cliInvocations['image-inspect:'+kind],'failed');assert.ok(!JSON.stringify(o).includes(source));
});
test('distinguish successful formatted CLI invocation from invalid output and identity divergence',()=>{
 const o=newImageObservation();o.phase='image-inspect';
 const invalid=observeDockerFormat(o,'image',()=>'{malformed');
 assert.equal(o.cliInvocations['image-inspect:image'],'ok');assert.throws(()=>parseImageOutput(invalid),/C0:image-format/);
 const raw=observeDockerFormat(o,'image',()=>JSON.stringify([PIN.index,'linux','amd64',['postgres@'+PIN.manifest],null]));
 assert.throws(()=>checkImage(parseImageOutput(raw),'classic',o),/C0:image-pin/);
 assert.equal(o.cliInvocations['image-inspect:image'],'ok');
});
test('parse exact Docker version/info JSON and verify both backend forms',()=>{
 for(const e of [classicEngine,modernEngine]){
  const v=JSON.stringify([e.client,e.server,e.clientAPI,e.serverAPI]),d=JSON.stringify([e.driver,e.driverStatus,e.os,e.arch]);
  assert.deepEqual(parseEngineOutput(v,d),e);assert.ok(verifyEngine(parseEngineOutput(v,d),newImageObservation()));
 }
});
for(const malformed of ['29.4.2\t29.4.2\t1.54\t1.54','29.4.2  29.4.2   1.54  1.54','[1,2,3]','[1,2,3,4,5]','{}','null','[1,2,3,4]\n[1,2,3,4]'])test('reject non-exact engine format '+malformed,()=>assert.throws(()=>parseEngineOutput(malformed,'["overlayfs",[["driver-type","io.containerd.snapshotter.v1"]],"linux","x86_64"]'),/C0:engine-format/));
test('reject malformed Docker info',()=>assert.throws(()=>parseEngineOutput('["29.4.2","29.4.2","1.54","1.54"]','{"Driver":"overlayfs"}'),/C0:engine-format/));
test('parse exact image JSON without dropping nullable descriptor',()=>{for(const x of [image,modernImage])assert.deepEqual(parseImageOutput(JSON.stringify([x.id,x.os,x.arch,x.repoDigests,x.descriptor])),x);});
for(const raw of ['id\tlinux\tamd64','["id","linux","amd64",[]]','[]','null'])test('reject invalid image format '+raw,()=>assert.throws(()=>parseImageOutput(raw),/C0:image-format/));
test('reviewed classic and containerd backends separately identified',()=>{
 assert.equal(verifyEngine(classicEngine,newImageObservation()),'classic');assert.equal(verifyEngine(modernEngine,newImageObservation()),'containerd');
 assert.equal(verifyEngine({...modernEngine,driver:'overlay2'},newImageObservation()),'containerd');
});
for(const [name,engine] of [
 ['unreviewed server',{...classicEngine,server:'29.4.3'}],['wrong client',{...classicEngine,client:'29.4.1'}],['downgraded API',{...modernEngine,clientAPI:'1.53'}],['unknown API',{...modernEngine,serverAPI:null}],
 ['missing status',{...modernEngine,driverStatus:undefined}],['empty status',{...classicEngine,driverStatus:[]}],['duplicate marker',{...modernEngine,driverStatus:[...modernEngine.driverStatus,...modernEngine.driverStatus]}],
 ['contradictory marker',{...classicEngine,driverStatus:[...classicEngine.driverStatus,...modernEngine.driverStatus]}],['unknown marker',{...modernEngine,driverStatus:[['driver-type','unknown']]}],
 ['classic missing backing',{...classicEngine,driverStatus:[['Supports d_type','true']]}],['classic unsupported fs',{...classicEngine,driverStatus:[['Backing Filesystem','extfs'],['Supports d_type','false']]}],
 ['foreign driver',{...modernEngine,driver:'btrfs'}],['foreign engine os',{...modernEngine,os:'windows'}],['foreign engine arch',{...modernEngine,arch:'aarch64'}]
])test('reject engine '+name,()=>{const o=newImageObservation();assert.throws(()=>verifyEngine(engine,o),/C0:engine-identity/);assert.ok(o.engine);assert.ok(Object.values(o.predicates).includes(false));});
test('preserve manifest, config and platform exact per backend',()=>{
 assert.equal(classicProof.id,PIN.config);assert.equal(modernProof.id,PIN.manifest);
 assert.doesNotThrow(()=>checkImage({...modernImage,descriptor:{...desc,platform:null}},'containerd',newImageObservation()));
});
for(const [name,x,backend] of [
 ['classic index',{...image,id:PIN.index},'classic'],['classic manifest',modernImage,'classic'],['containerd config',{...modernImage,id:PIN.config},'containerd'],['containerd index',{...modernImage,id:PIN.index},'containerd'],
 ['containerd missing descriptor',{...modernImage,descriptor:null},'containerd'],['containerd wrong descriptor digest',{...modernImage,descriptor:{...desc,digest:PIN.index}},'containerd'],['containerd wrong size',{...modernImage,descriptor:{...desc,size:2868}},'containerd'],['containerd wrong type',{...modernImage,descriptor:{...desc,mediaType:OCI.index}},'containerd'],['containerd wrong descriptor platform',{...modernImage,descriptor:{...desc,platform:{...platform,architecture:'arm64'}}},'containerd'],
 ['classic wrong present descriptor',{...image,descriptor:{...desc,digest:PIN.index}},'classic'],['arch',{...image,arch:'arm64'},'classic'],['os',{...image,os:'windows'},'classic'],['missing repodigests',{...modernImage,repoDigests:null},'containerd'],['index repodigest',{...image,repoDigests:['postgres@'+PIN.index]},'classic'],['foreign repo',{...image,repoDigests:['other@'+PIN.manifest]},'classic'],['suffix collision',{...image,repoDigests:['postgres@unexpected'+PIN.manifest]},'classic'],['unknown backend',image,'unknown']
])test('reject image '+name,()=>{const o=newImageObservation();assert.throws(()=>checkImage(x,backend,o),/C0:image-pin/);assert.ok(o.image);assert.ok(Object.values(o.predicates).includes(false));});
test('sanitizes unexpected identity fields before fail-closed',()=>{const o=newImageObservation();assert.throws(()=>checkImage({id:'secret-DO-NOT-LOG',os:'secret-DO-NOT-LOG',arch:'secret-DO-NOT-LOG',repoDigests:['secret-DO-NOT-LOG'],descriptor:{digest:'secret-DO-NOT-LOG',mediaType:'secret-DO-NOT-LOG'}},'containerd',o),/C0:image-pin/);assert.ok(!JSON.stringify(o).includes('secret-DO-NOT-LOG'));});
function registryFixture(mutate={}){
 const raw={config:Buffer.from(JSON.stringify({os:'linux',architecture:'amd64',...mutate.config}))};
 raw.manifest=Buffer.from(JSON.stringify({schemaVersion:2,mediaType:OCI.manifest,config:{digest:digest(raw.config),size:raw.config.length,mediaType:OCI.config,...mutate.configDescriptor},layers:[],...mutate.manifest}));
 raw.index=Buffer.from(JSON.stringify({schemaVersion:2,mediaType:OCI.index,manifests:[{digest:digest(raw.manifest),size:raw.manifest.length,mediaType:OCI.manifest,platform,...mutate.manifestDescriptor},...(mutate.duplicates?[{digest:digest(raw.manifest),size:raw.manifest.length,mediaType:OCI.manifest,platform}]:[])],...mutate.index}));
 return {raw,pin:Object.fromEntries(Object.entries(raw).map(([k,v])=>[k,digest(v)])),sizes:Object.fromEntries(Object.entries(raw).map(([k,v])=>[k,v.length]))};
}
test('raw byte hashes and exact OCI index-child-config linkage (synthetic fixture)',()=>{const {raw,pin,sizes}=registryFixture(),o=newImageObservation();assert.equal(checkRegistryBytes(raw,o,pin,sizes),true);assert.ok(Object.values(o.predicates).every(Boolean));});
for(const name of ['index','manifest','config'])test('reject changed raw bytes '+name,()=>{const {raw,pin,sizes}=registryFixture();raw[name]=Buffer.concat([raw[name],Buffer.from(' ')]);assert.throws(()=>checkRegistryBytes(raw,newImageObservation(),pin,sizes),/C0:registry-bytes/);});
for(const [name,mutate] of [['wrong config platform',{config:{architecture:'arm64'}}],['unknown variant',{config:{variant:'v8'}}],['wrong index media',{index:{mediaType:OCI.manifest}}],['wrong manifest media',{manifest:{mediaType:OCI.index}}],['missing child',{index:{manifests:[]}}],['duplicate child',{duplicates:true}],['wrong child size',{manifestDescriptor:{size:1}}],['wrong config size',{configDescriptor:{size:1}}],['wrong child digest',{manifestDescriptor:{digest:'sha256:'+'0'.repeat(64)}}],['wrong config digest',{configDescriptor:{digest:'sha256:'+'0'.repeat(64)}}],['wrong child platform',{manifestDescriptor:{platform:{os:'linux',architecture:'arm64'}}}]])test('reject rehashed but invalid registry chain '+name,()=>{const {raw,pin,sizes}=registryFixture(mutate);assert.throws(()=>checkRegistryBytes(raw,newImageObservation(),pin,sizes),/C0:registry-chain/);});
test('pins cannot be silently relaxed to synthetic fixtures',()=>assert.throws(()=>checkRegistryBytes(registryFixture().raw,newImageObservation()),/C0:registry-bytes/));
test('only approved exact HTTPS public blob redirect host',()=>{assert.ok(permittedBlobRedirect('https://production.cloudfront.docker.com/path?redacted'));for(const s of ['https://evil.example/a','http://production.cloudfront.docker.com/a','https://production.cloudfront.docker.com.evil.example/a','https://x:secret@production.cloudfront.docker.com/a','https://production.cloudfront.docker.com:444/a','file:///etc/passwd'])assert.equal(permittedBlobRedirect(s),false);});
test('public registry fetch binds fixed paths, never forwards anonymous token to CDN',async()=>{
 const o=newImageObservation(),calls=[],secret='SYNTHETIC-TOKEN-DO-NOT-LOG';const fetcher=async(url,opts)=>{calls.push({url,opts});if(calls.length===1)return new Response(JSON.stringify({token:secret}));if(calls.length===4)return new Response(null,{status:307,headers:{location:'https://production.cloudfront.docker.com/blob?private-signed-data'}});return new Response('synthetic');};
 const x=await readRegistry(o,()=>{},fetcher);assert.deepEqual(Object.keys(x),['index','manifest','config']);assert.equal(calls.length,5);
 assert.match(calls[0].url,/scope=repository%3Alibrary%2Fpostgres%3Apull$/);assert.ok(calls[1].url.endsWith('/manifests/'+PIN.index));assert.ok(calls[2].url.endsWith('/manifests/'+PIN.manifest));assert.ok(calls[3].url.endsWith('/blobs/'+PIN.config));assert.equal(calls[3].opts.headers.Authorization,'Bearer '+secret);assert.ok(!('Authorization' in calls[4].opts.headers));assert.equal(calls[4].opts.redirect,'error');assert.ok(!JSON.stringify(o).includes(secret));assert.ok(!JSON.stringify(o).includes('private-signed-data'));
});
test('foreign blob redirect stops without following',async()=>{const o=newImageObservation(),calls=[];const fetcher=async(url)=>{calls.push(url);if(calls.length===1)return new Response('{"token":"TEST"}');if(calls.length===4)return new Response(null,{status:307,headers:{location:'https://evil.example/blob'}});return new Response('synthetic');};await assert.rejects(()=>readRegistry(o,()=>{},fetcher),/C0:registry-redirect/);assert.equal(calls.length,4);assert.equal(o.registry.configTransport.approvedHost,false);});
const db={id:'1'.repeat(64),image:PIN.config,pid:123,running:true,user:'70:70',host:{Privileged:false,ReadonlyRootfs:true,PidMode:'',IpcMode:'private',UTSMode:'',PublishAllPorts:false,CapDrop:['ALL'],SecurityOpt:['no-new-privileges'],Binds:[],Devices:[],VolumesFrom:[],PortBindings:{},NetworkMode:'none',Tmpfs:{'/tmp':'rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70','/var/lib/postgresql/data':'rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70','/run/postgresql':'rw,nosuid,nodev,mode=0770,uid=70,gid=70'}},mounts:[],ports:{'5432/tcp':null}};
const side={...clone(db),id:'2'.repeat(64),pid:124,host:{...clone(db.host),NetworkMode:'container:'+db.id}};
const all=[db.id,side.id],ns=['net:[12345]','net:[12345]'];
const isolate=(a,b,ids,namespaces,proof=classicProof)=>checkIsolation(a,b,ids,namespaces,proof,newImageObservation());
const modernDB={...db,image:PIN.manifest,imageManifestDescriptor:desc},modernSide={...side,image:PIN.manifest,imageManifestDescriptor:desc};
const containerJSON=x=>JSON.stringify([x.id,x.image,x.imageManifestDescriptor??null,x.pid,x.running,x.host,x.mounts,x.user,x.ports]);
test('parse exact classic and containerd inspect JSON without numeric/string coercions',()=>{
 assert.deepEqual(parseContainerOutput(containerJSON(db),db.id),{...db,imageManifestDescriptor:null});assert.deepEqual(parseContainerOutput(containerJSON(modernDB),modernDB.id),modernDB);
});
for(const [name,raw,id] of [['short','[]',db.id],['multi',containerJSON(db)+'\n'+containerJSON(db),db.id],['object','{}',db.id],['wrong id',containerJSON(db),side.id],['string pid',containerJSON({...db,pid:'123'}),db.id],['string running',containerJSON({...db,running:'true'}),db.id],['bad host',containerJSON({...db,host:[]}),db.id],['bad mounts',containerJSON({...db,mounts:null}),db.id]])test('reject invalid container output '+name,()=>assert.throws(()=>parseContainerOutput(raw,id),/C0:inspect-format/));
test('containerd isolation binds both actual platform manifests',()=>assert.equal(isolate(modernDB,modernSide,all,ns,modernProof).backend,'containerd'));
for(const [name,x,proof] of [
 ['containerd config ID',{...modernDB,image:PIN.config},modernProof],['containerd missing manifest',{...modernDB,imageManifestDescriptor:null},modernProof],['containerd wrong manifest digest',{...modernDB,imageManifestDescriptor:{...desc,digest:PIN.index}},modernProof],
 ['containerd wrong manifest platform',{...modernDB,imageManifestDescriptor:{...desc,platform:{...platform,architecture:'arm64'}}},modernProof],['containerd missing descriptor platform',{...modernDB,imageManifestDescriptor:{...desc,platform:null}},modernProof],
 ['classic manifest ID',{...db,image:PIN.manifest},classicProof],['classic wrong available descriptor',{...db,imageManifestDescriptor:{...desc,digest:PIN.index}},classicProof]
])test('reject container identity '+name,()=>{const o=newImageObservation();assert.throws(()=>checkContainerIdentity(x,proof,o,'db'),/C0:container-image-pin/);assert.equal(o.containers.db.idMatch&&o.containers.db.descriptorMatch,false);});
test('exact two containers in same isolated namespace',()=>assert.equal(isolate(db,side,all,ns).containerCount,2));
for(const [key,value] of [['Privileged',true],['ReadonlyRootfs',false],['PidMode','host'],['IpcMode','host'],['UTSMode','host'],['PublishAllPorts',true],['CapDrop',[]],['SecurityOpt',[]],['Binds',['/host:/host']],['Devices',[{}]],['PortBindings',{'5432/tcp':[{}]}],['NetworkMode','bridge'],['Tmpfs',{}]])test('reject isolation '+key,()=>assert.throws(()=>isolate({...db,host:{...db.host,[key]:value}},side,all,ns),/C0:/));
test('reject third container',()=>assert.throws(()=>isolate(db,side,[...all,'3'.repeat(64)],ns),/C0:unexpected-container/));
test('reject other namespace',()=>assert.throws(()=>isolate(db,side,all,[ns[0],'net:[12346]']),/C0:network-namespace/));
test('reject published port',()=>assert.throws(()=>isolate({...db,ports:{'5432/tcp':[{}]}},side,all,ns),/C0:mount-or-published-port/));
test('reject bind mount',()=>assert.throws(()=>isolate({...db,mounts:[{Type:'bind',Destination:'/tmp'}]},side,all,ns),/C0:mount-or-published-port/));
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
 const a={calls,async prepareImage(o){calls.push('image-only');o.phase='image-only';if(fault==='image')throw Error('C0:image-pin');const backend=verifyEngine(classicEngine,o);const p=checkImage(image,backend,o);if(fault!=='image-unverified'){o.verified=true;o.phase='image-verified';}return p;},async prepare(){calls.push('prepare');if(fault==='prepare')throw Error('secret-DO-NOT-LOG');},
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
for(const f of ['image','image-unverified','prepare','census','admin','concurrent','extra-not-rejected','nonempty','cleanup'])test('fail closed orchestration '+f,async()=>{const a=fake(f),e=await runReview(a);assert.equal(e.state,'inconclusive');assert.equal(e.executionAuthorized,false);assert.equal(a.calls.at(-1),'cleanup');assert.ok(!JSON.stringify(e).includes('secret-DO-NOT-LOG'));});

test('expired diagnostic lease stops before provision',async()=>{const a=fake();let n=0;const e=await runReview(a,()=>n++<3?1700000000000:1700000120000);assert.equal(e.state,'inconclusive');assert.equal(e.failure,'C0:lease-expired');assert.ok(!a.calls.some(x=>x.startsWith('provision:')));});

for(const f of ['image','image-unverified'])test('no containers or provision before verified image '+f,async()=>{const a=fake(f),e=await runReview(a);assert.equal(e.state,'inconclusive');assert.equal(e.lease,null);assert.equal(e.positive,null);assert.ok(!a.calls.includes('prepare'));assert.ok(!a.calls.some(k=>k.startsWith('provision')));assert.equal(e.imageObservation.verified,false);});
test('interruption during image phase never creates containers',async()=>{const a=fake();let n=0;const e=await runReview(a,()=>n++===0?1700000000000:NaN);assert.equal(e.failure,'C0:interrupted-before-prepare');assert.ok(!a.calls.includes('prepare'));});
test('host function, no CIDR mask in loopback proof' ,()=>{assert.match(localInspectionQuery,/pg_catalog\.host\(pg_catalog\.inet_server_addr\(\)\)/);assert.throws(()=>inspectObservationShape({...obs,serverAddress:'127.0.0.1/32'},target),/C0:/);});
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
const dw={id:466081949,path:producer.workflow};
const downRun={id:Number(producer.runId),workflow_id:dw.id,path:dw.path,head_sha:producer.producerSha,head_branch:'main',event:'workflow_run',status:'in_progress',run_attempt:1,run_number:2,repository:repo,head_repository:repo};
const oldRun={...downRun,id:51454954667,head_sha:'dbd6ba3fe62cd55101ba15822e4b056c09389006',run_number:1,status:'completed',conclusion:'failure'};
const listing=r=>({total_count:1,workflow_runs:[r]}),history=(d=downRun,o=oldRun)=>({total_count:2,workflow_runs:[d,o]});
test('exact upstream and second independently authorized downstream with historical failure',()=>{assert.equal(verifyUpstream(evt,producer),998);const r=verifyRuns(listing(upRun),history(),producer,998,dw);assert.equal(r.downstreamRunNumber,2);assert.equal(r.previousRun,51454954667);});
for(const [k,v] of [['event','pull_request'],['head_sha','b'.repeat(40)],['conclusion','failure'],['head_branch','develop'],['run_attempt',2],['workflow_id',9],['head_repository',{full_name:'fork/repo'}]])test('reject upstream '+k,()=>assert.throws(()=>verifyUpstream({...evt,workflow_run:{...upRun,[k]:v}},producer),/C0:upstream-identity/));
for(const [k,v] of [['run_number',1],['run_number',3],['run_attempt',2],['id',567],['path','foreign.yml'],['status','queued']])test('reject downstream '+k+' '+v,()=>assert.throws(()=>verifyRuns(listing(upRun),history({...downRun,[k]:v}),producer,998,dw),/C0:downstream-api-mismatch/));
for(const [k,v] of [['id',123],['run_number',2],['run_attempt',2],['head_sha','a'.repeat(40)],['conclusion','success'],['status','in_progress'],['workflow_id',777],['repository',{full_name:'other/repo'}]])test('reject missing or altered original consumption '+k,()=>assert.throws(()=>verifyRuns(listing(upRun),history(downRun,{...oldRun,[k]:v}),producer,998,dw),/C0:original-consumption-unverified/));
test('workflow identity recreation prohibited',()=>assert.throws(()=>verifyRuns(listing(upRun),history(),producer,998,{...dw,id:999}),/C0:downstream-workflow/));
test('duplicate visible run or deleted original consumes authorization',()=>{for(const down of [listing(downRun),{total_count:3,workflow_runs:[downRun,oldRun,{...downRun,id:567}]},{total_count:2,workflow_runs:[downRun]}])assert.throws(()=>verifyRuns(listing(upRun),down,producer,998,dw),/C0:ambiguous-run-history/);});
test('manual and rerun context rejected',()=>{for(const x of [{GITHUB_EVENT_NAME:'workflow_dispatch'},{GITHUB_RUN_NUMBER:'1'},{GITHUB_RUN_NUMBER:'3'},{GITHUB_RUN_ATTEMPT:'2'},{DOCKER_API_VERSION:'1.40'},{DOCKER_CONFIG:'/other'}])assert.throws(()=>validateContext({...c,...x}),/C0:/);});
const original='dbd6ba3fe62cd55101ba15822e4b056c09389006',oldWorkflow='0cb1419a076c70f824a3fc50ff884d24b37c5e1c',upBlob='241e59f62a4e9e8029e78bda7f8231c7e42037da',catalog='23171f7ae3eeab0d03998393322a2414f5c625b3';
const correctionPaths=['.github/workflows/issue-559-disposable-preflight.yml','docs/execution-plans/active/2026-12-issue-559-disposable-preflight.md','scripts/ci/issue-559-disposable-preflight.mjs','scripts/ci/issue-559-disposable-preflight.test.mjs'].map(x=>'M\t'+x).join('\n');
const correction=[original,correctionPaths,oldWorkflow,upBlob,upBlob,catalog,catalog];
test('exact correction and unchanged upstream/catalog',()=>assert.doesNotThrow(()=>verifyCorrection(...correction)));
for(let i=0;i<correction.length;i++)test('reject changed correction binding '+i,()=>{const a=[...correction];a[i]='foreign';assert.throws(()=>verifyCorrection(...a),/C0:correction-identity/);});
test('unique PR associated with protected merge',()=>{assert.equal(uniqueCorrectionPull([{number:606}]),606);for(const x of [null,[],[{number:605}],[{number:607}],[{number:606},{number:607}],[{number:'606'}]])assert.throws(()=>uniqueCorrectionPull(x),/C0:ambiguous-correction-pr/);});

test('interruption prevents prepare and provision',async()=>{const a=fake(),e=await runReview(a,()=>NaN);assert.equal(e.failure,'C0:interrupted-before-prepare');assert.equal(e.state,'inconclusive');assert.ok(!a.calls.some(x=>x==='prepare'||x.startsWith('provision:')));});
test('lease expiry during final drop cannot report success',async()=>{const a=fake(),original=a.dropFixture;let now=1700000000000;let drops=0;a.dropFixture=()=>{const result=original();if(++drops===2)now+=120000;return result;};const e=await runReview(a,()=>now);assert.equal(e.state,'inconclusive');assert.equal(e.failure,'C0:lease-expired');assert.equal(a.calls.at(-1),'cleanup');});
test('probe timeout cannot be mistaken for exit',async()=>{const p=new EventEmitter();p.exitCode=null;p.signalCode=null;assert.equal(await waitForProbeExit(p,1),false);assert.equal(p.listenerCount('exit'),0);});
test('confirmed probe exit permits verified cleanup',async()=>{const p=new EventEmitter();p.exitCode=null;p.signalCode=null;setTimeout(()=>{p.signalCode='SIGTERM';p.emit('exit',null,'SIGTERM');},1);assert.equal(await waitForProbeExit(p,50),true);});
const parents=[original,'b'.repeat(40)],mergeTree='c'.repeat(40);
const merged={number:606,state:'closed',merged:true,merge_commit_sha:producer.producerSha,base:{ref:'main',repo},head:{ref:'ci/559-c0-docker-identity-r1',sha:parents[1],repo}};
test('proof of regular two-parent merge and material tree',()=>assert.equal(verifyMergedPull(merged,producer,parents,mergeTree,mergeTree,606).materialHead,parents[1]));
test('reject squash/rebase or different material tree',()=>{assert.throws(()=>verifyMergedPull(merged,producer,[parents[0]],mergeTree,mergeTree,606),/integrated-material-tree/);assert.throws(()=>verifyMergedPull(merged,producer,parents,mergeTree,'d'.repeat(40),606),/integrated-material-tree/);});
test('reject different later PR even with matching association number',()=>assert.throws(()=>verifyMergedPull({...merged,number:607},producer,parents,mergeTree,mergeTree,607),/C0:integrated-pr-identity/));
for (const mutant of [{...merged,merged:false},{...merged,number:605},{...merged,head:{...merged.head,ref:'ci/559-disposable-preflight'}},{...merged,merge_commit_sha:'d'.repeat(40)},{...merged,head:{...merged.head,sha:'e'.repeat(40)}},{...merged,head:{...merged.head,repo:{full_name:'fork/repo'}}}])test('reject mismatched merged PR identity '+JSON.stringify(mutant).slice(0,55),()=>assert.throws(()=>verifyMergedPull(mutant,producer,parents,mergeTree,mergeTree,606),/integrated-pr-identity/));
function evidenceFixture(){const workspace=fs.mkdtempSync(path.join(os.tmpdir(),'c0-mock-'));const p=path.join(workspace,'scripts/ci');fs.mkdirSync(p,{recursive:true});fs.writeFileSync(path.join(p,'issue-559-disposable-preflight.mjs'),'fake controller');fs.mkdirSync(path.join(workspace,'.github/workflows'),{recursive:true});fs.writeFileSync(path.join(workspace,'.github/workflows/issue-559-disposable-preflight.yml'),'fake workflow');return workspace;}
const mockEvidence={state:'inconclusive',positive:null,negative:[],cleanup:{complete:false},lease:null,authorizationReceipt:{mock:true}};
test('failed staging leaves no final output or staging residue',()=>{const workspace=evidenceFixture();try{assert.throws(()=>writeEvidence({...producer,workspace},mockEvidence));assert.deepEqual(fs.readdirSync(path.join(workspace,'artifacts')),[]);}finally{fs.rmSync(workspace,{recursive:true,force:true});}});
test('preexisting destination rejected without replacing bytes',()=>{const workspace=evidenceFixture();try{const out=path.join(workspace,'artifacts/issue-559-c0');fs.mkdirSync(out,{recursive:true});fs.writeFileSync(path.join(out,'original'),'keep');assert.throws(()=>writeEvidence({...producer,workspace},mockEvidence),/artifact-existing/);assert.equal(fs.readFileSync(path.join(out,'original'),'utf8'),'keep');}finally{fs.rmSync(workspace,{recursive:true,force:true});}});
test('final allowlisted artifact and workflow guards upload marker',()=>{const workspace=evidenceFixture();try{fs.writeFileSync(path.join(workspace,'scripts/ci/issue-559-disposable-catalog.mjs'),'fake catalog');writeEvidence({...producer,workspace},mockEvidence);assert.deepEqual(fs.readdirSync(path.join(workspace,'artifacts/issue-559-c0')).sort(),['cleanup.json','inspection.json','manifest.json','negative-controls.json','signing-public.pem','transcript.sig']);const workflow=fs.readFileSync(new URL('../../.github/workflows/issue-559-disposable-preflight.yml',import.meta.url),'utf8');assert.match(workflow,/if: always\(\) && steps\.preflight\.outputs\.artifact_complete == 'true'/);}finally{fs.rmSync(workspace,{recursive:true,force:true});}});
