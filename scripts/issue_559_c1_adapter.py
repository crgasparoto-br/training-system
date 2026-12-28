"""Concrete C1 disposable producer adapter; no operational app integration.

No execution on import. Construction requires the trusted protected collection
entry point and a verified exact runtime. All DB commands are confined to the
two freshly allocated Docker containers. No external URL/input is accepted.
"""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import stat
import subprocess
import time
import tempfile
import datetime
from dataclasses import asdict

from issue_559_c1_boundary import ExpectedTarget, validate_observation
from issue_559_c1_docker_boundary import DockerBoundary, DOCKER, SOCKET, ID, PIN, backend, VERSION, INFO
from issue_559_c1_material import require,verify_stage
from issue_559_c1_observations import ADMIN_QUERY, OWNER_QUERY, LEDGER_QUERY, READONLY, END, assemble, parse_json
from issue_559_c1_runtime import build_runtime,private_tar,sha,ENGINE,CLI_HASH
from issue_559_c1_sequence import DeployResult
from issue_559_c1_registry import retrieve_chain

IMAGE={"pg":"docker.io/library/postgres@"+PIN["pg"]["manifest"],
       "node":"docker.io/library/node@"+PIN["node"]["manifest"]}
LABEL="org.solverit.issue559.c1"
CHILD_ENV={"PATH":"/usr/bin:/bin","LANG":"C","TZ":"UTC","HOME":"/nonexistent"}
RUNTIME="/tmp/c1-runtime"
SECRET=re.compile(r"[0-9a-f]{48}")
PG_COMMON=["--pull","never","--platform","linux/amd64","--detach","--read-only",
           "--ipc","private","--cap-drop","ALL","--security-opt","no-new-privileges"]
# No external DB/secret ever enters these commands. Synthetic password arrives
# via stdin, not a process argument, file, artifact or inherited environment.
OWNER_SH='IFS= read -r p || exit 64; export PGPASSWORD="$p"; exec psql -X -qAt -w -v ON_ERROR_STOP=1 -h 127.0.0.1 -p 5432 "$@"'
DUMP_SH='IFS= read -r p || exit 64; export PGPASSWORD="$p"; exec pg_dump -h 127.0.0.1 -p 5432 -U "$1" -d "$2" --schema-only --no-password'
STAGE_VERIFY=r"""
const fs=require('node:fs'),crypto=require('node:crypto'),path=require('node:path');
const spec=JSON.parse(fs.readFileSync(0,'utf8'));
const check=(root,manifest)=>{
  const found={}, dirs=[];
  const visit=d=>{for(const x of fs.readdirSync(d,{withFileTypes:true})){
    const p=path.join(d,x.name),r=path.relative(root,p);
    if(x.name.startsWith('.env')||x.isSymbolicLink())throw Error('unexpected file');
    if(x.isDirectory()){dirs.push(r);visit(p);}else if(x.isFile())found[r]=crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
    else throw Error('invalid file');
  }};
  if(!fs.statSync(root).isDirectory()||fs.realpathSync(root)!==root)throw Error('stage root');
  visit(root);
  const expectedDirs=new Set();
  for(const name of Object.keys(manifest)) for(let d=path.dirname(name);d!=='.';d=path.dirname(d)) expectedDirs.add(d);
  if(JSON.stringify(dirs.sort())!==JSON.stringify([...expectedDirs].sort()))throw Error('directory inventory');
  if(JSON.stringify(Object.entries(found).sort())!==JSON.stringify(Object.entries(manifest).sort()))throw Error('inventory');
};
check(spec.root,spec.manifest);
"""
# Trusted Node launcher verifies the entire private stage and runtime, fixes
# the child cwd/env and invokes exactly the reviewed migrate deploy command.
# Secret is only in memory and child's DATABASE_URL; stderr/stdout held by
# producer, never forwarded raw. No shell interpolation/command injection.
LAUNCH=STAGE_VERIFY+r"""
const cp=require('node:child_process');
check('/tmp/c1-runtime',spec.runtime);
if(!Number.isSafeInteger(spec.deadline)||Date.now()>=spec.deadline)throw Error('expired observation');
if(process.version!=='v20.20.2'||process.arch!=='x64'||process.platform!=='linux'||
   !/^i559_owner_[a-f0-9]{12}$/.test(spec.owner)||
   spec.database!=='i559_empty_'+spec.owner.slice(-12)||!/^[a-f0-9]{48}$/.test(spec.password))
   throw Error('invalid runtime or target');
for(const x of ['/tmp/.env','/.env','/tmp/package.json','/package.json','/tmp/prisma.config.ts','/prisma.config.ts'])
  if(fs.existsSync(x))throw Error('ambient project');
const env={PATH:'/usr/local/bin:/usr/bin:/bin',HOME:'/tmp/c1-private-home',XDG_CACHE_HOME:'/tmp/c1-private-home/cache',TZ:'UTC',LANG:'C',NO_COLOR:'1',
  CHECKPOINT_DISABLE:'1',PRISMA_HIDE_UPDATE_MESSAGE:'1',PRISMA_SCHEMA_ENGINE_BINARY:'/tmp/c1-runtime/engines/schema-engine',
  PRISMA_QUERY_ENGINE_LIBRARY:'/tmp/c1-runtime/engines/libquery_engine.so.node',
  DATABASE_URL:'postgresql://'+spec.owner+':'+spec.password+'@127.0.0.1:5432/'+spec.database+'?schema=public'};
if(Date.now()>=spec.deadline)throw Error('expired immediately before Prisma');
const r=cp.spawnSync('/usr/local/bin/node',['/tmp/c1-runtime/node_modules/prisma/build/index.js','migrate','deploy','--schema',spec.root+'/schema.prisma'],
  {env,cwd:spec.root,stdio:['ignore','pipe','pipe'],timeout:120000,maxBuffer:2000000});
if(r.error||!Number.isInteger(r.status))throw Error('Prisma launch failure');
process.stdout.write(r.stdout);process.stderr.write(r.stderr);process.exitCode=r.status;
"""
WITNESS="""SELECT jsonb_build_object('value',min(value),'rowCount',count(*),
 'rollbackTableExists',to_regclass('public.issue559_c1_rollback_witness') IS NOT NULL)
 FROM public.issue559_c1_witness;"""
def manifest(files):
    return {k:sha(v) for k,v in files.items()}

def classify(result, database):
    raw=result.stdout+b"\n"+result.stderr
    def one(regex):
        matches=set(re.findall(regex,raw,re.M))
        return next(iter(matches)).decode("ascii") if len(matches)==1 else None
    code=one(rb"^Error: (P[0-9]{4})\s*$")
    state=one(rb"^Database error code: ([0-9A-Z]{5})\s*$")
    intended=bool(re.search(rb"(?m)^(?:ERROR:\s*)?Issue 559 C1: intentional upgrade failure \["+re.escape(database.encode())+rb"\]\s*$",raw))
    return DeployResult(result.returncode,code,state,intended)

class Adapter:
    def __init__(self,root,census_query,reference_verify,reference_sql,authorization_recheck):
        self.root=root
        self.census_query=census_query
        self.reference_verify=reference_verify
        self.reference_sql=reference_sql
        self.authorization_recheck=authorization_recheck
        self.tag=secrets.token_hex(6)
        self.secret=secrets.token_hex(24)
        self.owner="i559_owner_"+self.tag
        self.dbname="i559_empty_"+self.tag
        self.control="i559_control_"+self.tag
        self.ids={}
        self.target=None
        self.started=False
        self.records=[]
        self.runtime={}
        self.storage=None
        self.prepared={}
    @staticmethod
    def clock_ms():
        return time.time_ns()//1_000_000
    def _docker(self,args,input=None,timeout=30,check=True):
        require(os.path.realpath(SOCKET)==SOCKET and stat.S_ISSOCK(os.lstat(SOCKET).st_mode),"dedicated local Docker socket absent")
        try:
            r=subprocess.run([DOCKER,"--host","unix://"+SOCKET,*args],
              input=input,stdin=subprocess.DEVNULL if input is None else None,
              stdout=subprocess.PIPE,stderr=subprocess.PIPE,env=CHILD_ENV,timeout=timeout)
        except (OSError,subprocess.SubprocessError):
            raise ValueError("Docker command unavailable or timed out") from None
        require(len(r.stdout)<=3_000_000 and len(r.stderr)<=3_000_000,"command output exceeds bound")
        if check:
            require(r.returncode==0,"isolated Docker command failed")
        return r
    def _list(self,only_ours=False):
        a=["ps","--all","--quiet","--no-trunc"]
        if only_ours:
            a+=["--filter","label="+LABEL+"="+self.tag]
        raw=self._docker(a).stdout.decode("ascii").splitlines()
        require(all(ID.fullmatch(x) for x in raw),"invalid container inventory")
        return raw
    def _start(self,name,args):
        cid=self._docker(["run",*PG_COMMON,"--label",LABEL+"="+self.tag,*args]).stdout.decode("ascii").strip()
        require(ID.fullmatch(cid) and cid not in self.ids.values(),"invalid provisioned container")
        self.ids[name]=cid
    def _node(self,args,input=None,check=True,timeout=30):
        return self._docker(["exec","-i","--user","1000:1000",self.ids["node"],*args],input,timeout,check)
    def _pg(self,args,input=None,check=True):
        return self._docker(["exec","-i","--user","70:70",self.ids["pg"],*args],input,check=check)
    def _admin(self,db,sql):
        require(db in ("postgres",self.dbname,self.control),"invalid admin target")
        return self._pg(["psql","-X","-qAt","-w","-v","ON_ERROR_STOP=1","-U","postgres","-d",db],sql.encode()+b"\n").stdout
    def _owner(self,db,sql):
        require(db in (self.dbname,self.control) and SECRET.fullmatch(self.secret),"invalid owner target")
        return self._pg(["sh","-c",OWNER_SH,"sh","-U",self.owner,"-d",db],
                        self.secret.encode()+b"\n"+sql.encode()+b"\n").stdout
    def _jsonlines(self,raw,count=None):
        rows=[parse_json(x) for x in raw.splitlines() if x.strip()]
        require(count is None or len(rows)==count,"unexpected SQL result count")
        return rows
    def _inspect(self):
        require(len(self.ids)==2,"isolated pair absent")
        obs=DockerBoundary(self.ids["pg"],self.ids["node"],self.tag).verify()
        require(obs["backend"]==self.storage,"Docker backend changed")
        return obs
    def _transfer(self,root,files):
        require(root==RUNTIME or root in {"/tmp/c1-"+p for p in ("install","noop","upgrade","failed-upgrade")},"unexpected stage root")
        self._node(["mkdir","-m","0700",root])
        self._node(["tar","-xf","-","-C",root],private_tar(files),timeout=60)
        self._node(["/usr/local/bin/node","-e",STAGE_VERIFY],json.dumps({"root":root,"manifest":manifest(files)}).encode())
    def provision(self):
        require(not self.started,"C1 adapter already consumed")
        # No container/write until exact runtime and full image references ready.
        require(self._list()==[],"runner is not exclusive")
        self.storage=backend(json.loads(self._docker(["version","--format",VERSION]).stdout),
                             json.loads(self._docker(["info","--format",INFO]).stdout))
        image_proof={n:retrieve_chain(n) for n in IMAGE}
        self.runtime,origins=build_runtime()
        for image in IMAGE.values():
            self._docker(["pull","--platform","linux/amd64",image],timeout=180)
        require(self._list()==[],"runner changed during preparation")
        self.authorization_recheck()
        self.started=True
        # PostgreSQL initdb flags and password passed via fresh tmpfs-only
        # container env; no credentials from runner, no exposed ports.
        with tempfile.TemporaryDirectory(prefix="c1-pg-env-") as tmp:
            pf=Path(tmp)/"pg.env"
            fd=os.open(pf,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
            with os.fdopen(fd,"w") as f:
                f.write("POSTGRES_PASSWORD="+secrets.token_hex(24)+"\nPOSTGRES_HOST_AUTH_METHOD=scram-sha-256\nPOSTGRES_INITDB_ARGS=--auth-host=scram-sha-256 --auth-local=peer\n")
            self._start("pg",["--network","none","--user","70:70",
               "--tmpfs","/var/lib/postgresql/data:rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70",
               "--tmpfs","/run/postgresql:rw,nosuid,nodev,mode=0770,uid=70,gid=70",
               "--tmpfs","/tmp:rw,nosuid,nodev,noexec,mode=0700,uid=70,gid=70",
               "--env-file",str(pf),IMAGE["pg"],"postgres","-c","listen_addresses=127.0.0.1","-c","log_timezone=UTC"])
        self._start("node",["--network","container:"+self.ids["pg"],"--user","1000:1000",
           "--tmpfs","/tmp:rw,nosuid,nodev,exec,mode=0700,uid=1000,gid=1000",
           "--entrypoint","sleep",IMAGE["node"],"1800"])
        isolation=self._inspect()
        for _ in range(30):
            ready=self._pg(["pg_isready","-h","127.0.0.1","-p","5432","-U","postgres","-d","postgres"],check=False)
            if ready.returncode==0: break
            time.sleep(1)
        else: raise ValueError("isolated PostgreSQL not ready")
        self._transfer(RUNTIME,self.runtime)
        self._node(["mkdir","-m","0700","/tmp/c1-private-home"])
        # Exact actual engine commit and Node ABI; never execute a fallback
        # runtime, install package scripts, or fetch within network isolation.
        v=self._node(["/usr/local/bin/node","--version"]).stdout.strip()
        e=self._node([RUNTIME+"/engines/schema-engine","--version"]).stdout.decode("ascii")
        require(v==b"v20.20.2" and re.search(r"\b"+ENGINE+r"\b",e),"runtime version identity")
        deps=self._node(["/usr/bin/ldd",RUNTIME+"/engines/libquery_engine.so.node"]).stdout
        require(b"not found" not in deps and b"libssl.so.3" in deps,"query engine ABI unavailable")
        # Check admin's final postmaster and identity before CREATE. This
        # uses socket peer auth on the freshly created sealed container.
        initial=self._jsonlines(self._admin("postgres",READONLY+ADMIN_QUERY+END),1)[0]
        require(initial["database"]=="postgres" and initial["owner"]=="postgres" and initial["version"]==160016 and
                initial["localAdmin"] is True and initial["readOnly"] is True,"unproven isolated admin")
        sql=(f"SELECT count(*) FROM pg_roles WHERE rolname='{self.owner}';"
             f"SELECT count(*) FROM pg_database WHERE datname IN ('{self.dbname}','{self.control}');")
        require(self._admin("postgres",READONLY+sql+END).strip()==b"0\n0","fixture names already exist")
        self._inspect()
        # Independently prove that TCP cannot authenticate the privileged
        # PostgreSQL role without its discarded synthetic initialization password.
        deny=self._pg(["sh","-c","export PGPASSFILE=/dev/null; unset PGPASSWORD; exec psql -X -w -h 127.0.0.1 -p 5432 -U postgres -d postgres -c 'SELECT 1'"],check=False)
        require(deny.returncode!=0 and b"no password supplied" in deny.stderr,"admin TCP access not demonstrably denied")
        self.records.append({"kind":"negative","test":"no-privileged-TCP-without-password","rejected":True})
        self.authorization_recheck()
        self._inspect()
        self._admin("postgres",f"CREATE ROLE {self.owner} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS PASSWORD '{self.secret}';\n"
                    f"CREATE DATABASE {self.dbname} OWNER {self.owner} TEMPLATE template0;\n"
                    f"CREATE DATABASE {self.control} OWNER {self.owner} TEMPLATE template0;")
        a,b=(self._jsonlines(self._admin(d,READONLY+ADMIN_QUERY+END),1)[0] for d in (self.dbname,self.control))
        for row in (a,b):
            require(row["cluster"]==initial["cluster"] and row["postmasterStart"]==initial["postmasterStart"] and
                    row["owner"]==self.owner and row["localAdmin"] is True and row["readOnly"] is True,"fixture provenance mismatch")
        require(a["ownerOid"]==b["ownerOid"],"fixture owners differ")
        self.target=ExpectedTarget(self.tag,a["cluster"],a["databaseOid"],a["ownerOid"],b["databaseOid"],
                                   a["postmasterStart"],self.clock_ms()+600000)
        self.target.validate()
        self.records.append({"kind":"provision","isolation":isolation,"runtime":origins,"imageRegistryProof":image_proof,
                             "target":asdict(self.target)})
        return self.target
    def verify_isolation(self,target):
        require(target==self.target and self.clock_ms()<target.expires_ms,"target or lease expired")
        self._inspect()
    def observe(self,target,*,control=False):
        self.verify_isolation(target)
        db=self.control if control else self.dbname
        admin,census=self._jsonlines(self._admin(db,READONLY+ADMIN_QUERY+self.census_query+END),2)
        # Ledger presence and ledger rows captured inside SAME read-only owner
        # session/snapshot. psql condition is server-derived, not caller input.
        sql=READONLY+OWNER_QUERY+"\nSELECT to_regclass('public._prisma_migrations') IS NOT NULL AS c1_has_ledger \\gset\n\\if :c1_has_ledger\n"+LEDGER_QUERY+"\n\\endif\n"+END
        rows=self._jsonlines(self._owner(db,sql))
        require(len(rows) in (1,2),"owner snapshot shape")
        obs=assemble(admin,rows[0],census,rows[1] if len(rows)==2 else None,self.clock_ms())
        validate_observation(target,obs,self.clock_ms(),control=control)
        self.records.append({"kind":"observation","control":control,"observation":obs,"census":census})
        return obs
    def prepare_stage(self,target,phase,stage,contents):
        self.authorization_recheck()
        self.verify_isolation(target)
        verify_stage(stage,contents)
        require(phase in ("install","noop","upgrade","failed-upgrade") and phase not in self.prepared,"unexpected phase")
        root="/tmp/c1-"+phase
        self._transfer(root,dict(contents))
        self.prepared[phase]=manifest(contents)
    def deploy(self,target,phase,stage,contents,deadline_ms):
        self.verify_isolation(target)
        verify_stage(stage,contents)
        require(phase in self.prepared and self.prepared.pop(phase)==manifest(contents),"stage not prepared")
        require(type(deadline_ms) is int and self.clock_ms()<deadline_ms<=target.expires_ms,"expired spawn boundary")
        root="/tmp/c1-"+phase
        spec={"owner":self.owner,"database":self.dbname,"password":self.secret,"root":root,
              "manifest":manifest(contents),"runtime":manifest(self.runtime),"deadline":deadline_ms}
        start=datetime.datetime.now(datetime.timezone.utc).isoformat()
        r=self._node(["/usr/local/bin/node","-e",LAUNCH],json.dumps(spec).encode(),check=False,timeout=150)
        result=classify(r,self.dbname)
        end=datetime.datetime.now(datetime.timezone.utc).isoformat()
        attributed=False
        server_lines=[]
        if phase=="failed-upgrade":
            # Independently attribute the one expected tagged server error.
            # Raw server logs remain in memory and are never included in output.
            lr=self._docker(["logs","--since",start,"--until",end,self.ids["pg"]])
            expected=re.compile(rb"^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3} UTC \[[0-9]+\] ERROR:  Issue 559 C1: intentional upgrade failure \["+re.escape(self.dbname.encode())+rb"\]$")
            server_lines=[x.decode("ascii") for x in (lr.stdout+b"\n"+lr.stderr).splitlines() if expected.fullmatch(x)]
            attributed=len(server_lines)==1
            result=DeployResult(result.exit_code,result.prisma_code,result.sqlstate,attributed)
        self._node(["/usr/local/bin/node","-e",STAGE_VERIFY],json.dumps({"root":root,"manifest":manifest(contents)}).encode())
        self._node(["/usr/local/bin/node","-e",STAGE_VERIFY],json.dumps({"root":RUNTIME,"manifest":manifest(self.runtime)}).encode())
        self.records.append({"kind":"deploy","phase":phase,**asdict(result),"serverErrorUnique":attributed,"serverErrorLines":server_lines,
                             "stdoutSha256":sha(r.stdout),"stderrSha256":sha(r.stderr)})
        self._node(["rm","-rf",root])
        return result
    def verify_install_reference(self,target):
        self.verify_isolation(target)
        ledger=self._jsonlines(self._owner(self.dbname,READONLY+LEDGER_QUERY+END),1)[0]
        require(len(ledger)==1,"reference ledger")
        catalog=self._jsonlines(self._owner(self.dbname,self.reference_sql),1)[0]
        dump=self._pg(["sh","-c",DUMP_SH,"sh",self.owner,self.dbname],self.secret.encode()+b"\n").stdout.decode("utf-8")
        result=self.reference_verify([json.dumps(ledger[0])],catalog,dump,self.owner,self.dbname)
        require(result.get("result")=="ordinary-owner-fresh-and-noop-semantic-subset-match","reference comparison failed")
        self.records.append({"kind":"reference","proof":result})
    def witness(self,target):
        self.verify_isolation(target)
        value=self._jsonlines(self._owner(self.dbname,READONLY+WITNESS+END),1)[0]
        self.records.append({"kind":"synthetic-witness","observation":value})
        return value
    def cleanup(self):
        if not self.started:
            self.records.append({"kind":"cleanup","resourcesCreated":False})
            return
        # Only the unique label on producer-created instances. Capture
        # ambiguous partial CREATE/run failures, never prune foreign resources.
        listed=self._list(only_ours=True)
        require(len(listed)<=2,"cleanup unexpected labelled resources")
        for cid in listed:
            raw=self._docker(["container","inspect","--format",
                              "[{{json .ID}},{{json .Config.Labels}},{{json .Config.Image}}]",cid]).stdout
            ident,labels,image=parse_json(raw)
            require(ident==cid and labels.get(LABEL)==self.tag and image in IMAGE.values(),
                    "cleanup resource identity mismatch")
            self._docker(["rm","-f",cid],timeout=30)
        self.records.append({"kind":"cleanup","removed":listed})
    def verify_cleanup(self):
        if self.started:
            require(self._list(only_ours=True)==[] and self._list()==[],"C1 cleanup unverified")
        self.records.append({"kind":"cleanup-verification","verified":True,"remainingContainerIds":[]})
