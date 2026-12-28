"""Real read-only Docker boundary inspection for the isolated C1 producer.

This does not provision containers, grant execution authority, or run Prisma.
Use only inside the separately authorized fresh GitHub runner. No Docker
connection is opened merely by importing the module.
"""
from __future__ import annotations

from dataclasses import dataclass
import json
import os
import re
import stat
import subprocess

from issue_559_c1_material import require

SOCKET = "/run/docker.sock"
DOCKER = "/usr/bin/docker"
ID = re.compile(r"[0-9a-f]{64}")
TAG = re.compile(r"[0-9a-f]{12}")
NAMESPACE = re.compile(r"net:\[[1-9][0-9]*\]")
PIN = {
    "pg": {
        "manifest": "sha256:a21b89cba8b1d2fde2c32d6bf5b50d540ab370ac05e93dfc63ad36a8893341ae",
        "config": "sha256:f67ed0fd71923a18e1e67a6a1a3592056b3b85616fdff9c8dc17ef2ea0ebc729",
        "size": 2867, "user": "70:70",
    },
    "node": {
        "manifest": "sha256:3d0f05455dea2c82e2f76e7e2543964c30f6b7d673fc1a83286736d44fe4c41c",
        "config": "sha256:9da6b4e352d0d5c94963eba1832408f5b7b08839cd8be9b6610c05de5118c704",
        "size": 1929, "user": "1000:1000",
    },
}
FORMAT = ('[{{json .ID}},{{json .Image}},{{json .ImageManifestDescriptor}},'
          '{{json .State.Pid}},{{json .State.Running}},{{json .Config.User}},'
          '{{json .Config.Labels}},{{json .HostConfig}},{{json .Mounts}},'
          '{{json .NetworkSettings.Ports}}]')
# Docker CLI v29.4.2 uses a tabwriter; JSON arrays avoid tab delimiters.
VERSION = '[{{json .Client.Version}},{{json .Server.Version}},{{json .Client.APIVersion}},{{json .Server.APIVersion}}]'
INFO = '[{{json .Driver}},{{json .DriverStatus}},{{json .OSType}},{{json .Architecture}}]'

def match(regex, value):
    return isinstance(value, str) and regex.fullmatch(value) is not None

def backend(version, info):
    require(version == ["29.4.2", "29.4.2", "1.54", "1.54"], "unreviewed Docker version")
    require(type(info) is list and len(info) == 4 and info[2:] == ["linux","x86_64"],
            "unreviewed Docker platform")
    driver, status = info[:2]
    require(type(status) is list and len(status)>0 and
            all(type(x) is list and len(x)==2 and all(isinstance(y,str) for y in x) for x in status),
            "invalid storage status")
    d=dict(status)
    require(len(d)==len(status), "ambiguous storage status")
    classic=driver=="overlay2" and "driver-type" not in d and "Backing Filesystem" in d and d.get("Supports d_type")=="true"
    modern=driver in ("overlayfs","overlay2") and d.get("driver-type")=="io.containerd.snapshotter.v1" and "Backing Filesystem" not in d and "Supports d_type" not in d
    require(classic != modern, "unrecognized Docker storage backend")
    return "classic" if classic else "containerd"

def verify_container(raw, name, container_id, network, tag, storage):
    require(type(raw) is list and len(raw)==10, "invalid container inspection")
    cid,image,descriptor,pid,running,user,labels,host,mounts,ports=raw
    pin=PIN[name]
    require(cid==container_id and match(ID,cid) and running is True and
            type(pid) is int and pid>0 and user==pin["user"], "container identity")
    require(type(labels) is dict and labels.get("org.solverit.issue559.c1")==tag,
            "foreign container")
    expected_id=pin["manifest"] if storage=="containerd" else pin["config"]
    require(image==expected_id, "container image identity")
    def descriptor_ok(x):
        return (type(x) is dict and x.get("digest")==pin["manifest"] and x.get("size")==pin["size"]
                and x.get("mediaType")=="application/vnd.oci.image.manifest.v1+json"
                and type(x.get("platform")) is dict
                and x["platform"].get("os")=="linux" and x["platform"].get("architecture")=="amd64"
                and x["platform"].get("variant") in (None,""))
    require(descriptor_ok(descriptor) if storage=="containerd" else descriptor is None or descriptor_ok(descriptor),
            "container descriptor mismatch")
    require(type(host) is dict and host.get("NetworkMode")==network and
            host.get("Privileged") is False and host.get("ReadonlyRootfs") is True
            and host.get("PidMode")=="" and host.get("IpcMode")=="private" and host.get("UTSMode")==""
            and host.get("PublishAllPorts") is False
            and "ALL" in (host.get("CapDrop") or []) and not host.get("CapAdd")
            and host.get("SecurityOpt") in (["no-new-privileges"], ["no-new-privileges:true"]),
            "unsafe container security")
    require(not any(host.get(k) for k in ("Binds","Devices","DeviceRequests","DeviceCgroupRules","VolumesFrom","PortBindings","Mounts","Links","ExtraHosts","GroupAdd"))
            and (ports is None or type(ports) is dict and all(x is None or x==[] for x in ports.values())),
            "external mount, device or port")
    tmpfs=host.get("Tmpfs")
    expected={"/tmp"} if name=="node" else {"/tmp","/run/postgresql","/var/lib/postgresql/data"}
    require(type(tmpfs) is dict and set(tmpfs)==expected and type(mounts) is list
            and len({m.get("Destination") for m in mounts})==len(mounts)
            and {m.get("Destination") for m in mounts}<=expected
            and all(m.get("Type")=="tmpfs" for m in mounts), "unexpected mount inventory")
    for dest,text in tmpfs.items():
        require(isinstance(text,str), "invalid tmpfs")
        options=set(text.split(","))
        uid="1000" if name=="node" else "70"
        required={"rw","nosuid","nodev","uid="+uid,"gid="+uid,
                  "mode=0770" if dest=="/run/postgresql" else "mode=0700"}
        if name=="pg" and dest!="/run/postgresql": required.add("noexec")
        if name=="node": required.add("exec")  # isolated engine executable in private tmpfs only
        require(required <= options and not ({"suid","dev","ro"} & options)
                and (name!="node" or "noexec" not in options), "unsafe tmpfs")
    return pid

def verify_mountinfo(raw, name):
    require(isinstance(raw,str) and len(raw)<=1_000_000,"invalid mount table")
    mounts={}
    for line in raw.splitlines():
        left,sep,right=line.partition(" - ")
        l,r=left.split(),right.split()
        require(bool(sep) and len(l)>=6 and len(r)>=3,"malformed mount table")
        require(l[4] not in mounts,"ambiguous mount point")
        mounts[l[4]]=(r[0],set(l[5].split(",")),l[6:])
    expected={"/tmp"} if name=="node" else {"/tmp","/run/postgresql","/var/lib/postgresql/data"}
    require("/" in mounts and "ro" in mounts["/"][1],"root mount not readonly")
    for dest in expected:
        require(dest in mounts,"required kernel tmpfs missing")
        kind,opts,optional=mounts[dest]
        require(kind=="tmpfs" and {"rw","nosuid","nodev"}<=opts
                and not any(x.startswith("shared:") or x.startswith("master:") for x in optional),
                "kernel tmpfs not private")
        if name=="pg" and dest!="/run/postgresql":
            require("noexec" in opts,"postgres tmpfs executable")
        if name=="node":
            require("noexec" not in opts,"node runtime tmpfs not executable")
    # No additional mount at a product/runtime path; Docker-managed standard
    # networking and kernel pseudofilesystems are separately covered by
    # explicit HostConfig security/port/bind constraints.
    for dest in mounts:
        allowed=(dest in expected or dest in ("/","/etc/hosts","/etc/hostname","/etc/resolv.conf")
                 or any(dest==p or dest.startswith(p+"/") for p in ("/proc","/sys","/dev")))
        require(allowed,"unexpected kernel mount destination")


@dataclass(frozen=True)
class DockerBoundary:
    db: str
    node: str
    tag: str

    def _docker(self,args):
        # Fixed local socket; no inherited credentials, context, DOCKER_HOST or proxy.
        require(os.path.realpath(SOCKET)==SOCKET and stat.S_ISSOCK(os.lstat(SOCKET).st_mode),
                "not the dedicated local socket")
        try:
            r=subprocess.run([DOCKER,"--host","unix://"+SOCKET,*args],check=True,
                             stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.PIPE,
                             env={"PATH":"/usr/bin:/bin","LANG":"C","TZ":"UTC","HOME":"/nonexistent"},timeout=15)
        except (OSError,subprocess.SubprocessError):
            raise ValueError("Docker inspection unavailable") from None
        require(len(r.stdout)<=2_000_000,"inspection too large")
        return r.stdout.decode("utf-8").strip()

    def _host_read(self,pid,name):
        require(type(pid) is int and pid>0 and name in ("ns/net","mountinfo"),"unsafe proc path")
        path=f"/proc/{pid}/{name}"
        try:
            return os.readlink(path) if name=="ns/net" else open(path,encoding="utf-8").read()
        except OSError:
            # Same read-only PID namespace observation as C0 on GitHub-hosted
            # runners. Never use sudo for Docker or DB mutations.
            cmd=["/usr/bin/sudo","-n","/usr/bin/readlink" if name=="ns/net" else "/usr/bin/cat",path]
            try:
                r=subprocess.run(cmd,check=True,stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.PIPE,
                                 env={"PATH":"/usr/bin:/bin","LANG":"C","HOME":"/nonexistent"},timeout=5)
            except (OSError,subprocess.SubprocessError):
                raise ValueError("kernel container observation unavailable") from None
            require(len(r.stdout)<=1_000_000,"kernel observation exceeds bound")
            return r.stdout.decode("utf-8").strip()
    def _namespace(self,pid):
        return self._host_read(pid,"ns/net")
    def _mountinfo(self,pid):
        return self._host_read(pid,"mountinfo")

    def verify(self):
        require(match(ID,self.db) and match(ID,self.node) and self.db!=self.node and match(TAG,self.tag),
                "invalid resource identity")
        storage=backend(json.loads(self._docker(["version","--format",VERSION])),
                        json.loads(self._docker(["info","--format",INFO])))
        ids=self._docker(["ps","--all","--quiet","--no-trunc"]).splitlines()
        require(sorted(ids)==sorted([self.db,self.node]),"dedicated host not exclusive")
        pids=[]
        for name,cid,network in (("pg",self.db,"none"),("node",self.node,"container:"+self.db)):
            raw=json.loads(self._docker(["container","inspect","--format",FORMAT,cid]))
            pids.append(verify_container(raw,name,cid,network,self.tag,storage))
        for name,pid in zip(("pg","node"),pids):
            verify_mountinfo(self._mountinfo(pid),name)
        a,b=map(self._namespace,pids)
        require(match(NAMESPACE,a) and a==b,"network namespace differs")
        # Read twice to detect unexpected lifecycle changes; producer still must
        # ensure exclusive control of the fresh runner throughout execution.
        require(sorted(self._docker(["ps","--all","--quiet","--no-trunc"]).splitlines())==sorted(ids),
                "container inventory changed")
        return {"db":self.db,"node":self.node,"namespace":a,"backend":storage,"hostMounts":0,
                "publishedPorts":0,"containerCount":2}
