"""Exercise the actual inspection parser with synthetic responses, no daemon."""
import json
import unittest
from unittest.mock import patch

from issue_559_c1_docker_boundary import DockerBoundary, PIN
from issue_559_c1_registry import verify_node_config

DB="a"*64
NODE="b"*64
TAG="123456abcdef"
def fixture(name):
    pin=PIN[name]
    cid=DB if name=="pg" else NODE
    user="70" if name=="pg" else "1000"
    dests=["/tmp","/run/postgresql","/var/lib/postgresql/data"] if name=="pg" else ["/tmp"]
    tmpfs={p: f"rw,nosuid,nodev,{'noexec' if name=='pg' else 'exec'},uid={user},gid={user},mode={'0770' if p=='/run/postgresql' else '0700'}" for p in dests}
    return [cid,pin["manifest"],{"digest":pin["manifest"],"size":pin["size"],
       "mediaType":"application/vnd.oci.image.manifest.v1+json","platform":{"os":"linux","architecture":"amd64"}},
       22 if name=="pg" else 23,True,pin["user"],{"org.solverit.issue559.c1":TAG},
       {"NetworkMode":"none" if name=="pg" else "container:"+DB,"Privileged":False,
        "ReadonlyRootfs":True,"PidMode":"","IpcMode":"private","UTSMode":"","PublishAllPorts":False,
        "CapDrop":["ALL"],"SecurityOpt":["no-new-privileges"],"Tmpfs":tmpfs},
       [{"Type":"tmpfs","Destination":p} for p in dests],{}]

class Tests(unittest.TestCase):
    def setUp(self):
        self.pg=fixture("pg"); self.node=fixture("node")
        self.ids=[DB,NODE]; self.ns=["net:[123]","net:[123]"]
        self.version=["29.4.2","29.4.2","1.54","1.54"]
        self.info=["overlayfs",[["driver-type","io.containerd.snapshotter.v1"]],"linux","x86_64"]
        def docker(_self,args):
            if args[0]=="ps": return "\n".join(self.ids)
            if args[0]=="version": return json.dumps(self.version)
            if args[0]=="info": return json.dumps(self.info)
            return json.dumps(self.pg if args[-1]==DB else self.node)
        self.p=patch.object(DockerBoundary,"_docker",docker)
        self.q=patch.object(DockerBoundary,"_namespace",lambda _s,p:self.ns[p-22])
        def mounts(_s,p):
            common="1 0 0:1 / / ro - overlay overlay ro\n2 1 0:2 / /tmp rw,nosuid,nodev" + (",noexec" if p==22 else "")+" - tmpfs tmpfs rw\n"
            if p==22: common+="3 1 0:3 / /run/postgresql rw,nosuid,nodev - tmpfs tmpfs rw\n4 1 0:4 / /var/lib/postgresql/data rw,nosuid,nodev,noexec - tmpfs tmpfs rw\n"
            return common
        self.m=patch.object(DockerBoundary,"_mountinfo",mounts)
        self.p.start(); self.q.start(); self.m.start(); self.addCleanup(self.p.stop); self.addCleanup(self.q.stop); self.addCleanup(self.m.stop)
    def verify(self): return DockerBoundary(DB,NODE,TAG).verify()
    def rejects(self):
        with self.assertRaises(ValueError): self.verify()
    def test_node_image_config_no_automatic_volumes(self):
        for volumes in (None,{}):
            verify_node_config({"config":{"Env":["NODE_VERSION=20.20.2"],"Volumes":volumes}})
        for volumes in ({"/cache":{}},[],False):
            with self.assertRaises(ValueError): verify_node_config({"config":{"Env":["NODE_VERSION=20.20.2"],"Volumes":volumes}})
        with self.assertRaises(ValueError): verify_node_config({"config":{"Env":["NODE_VERSION=20.20.1"]}})
    def test_good(self): self.assertEqual(self.verify()["containerCount"],2)
    def test_foreign_container(self): self.ids.append("c"*64); self.rejects()
    def test_wrong_image(self): self.node[1]=PIN["pg"]["manifest"]; self.rejects()
    def test_wrong_descriptor(self): self.node[2]["size"]=1; self.rejects()
    def test_wrong_label(self): self.node[6]={}; self.rejects()
    def test_bridge(self): self.node[7]["NetworkMode"]="bridge"; self.rejects()
    def test_namespace(self): self.ns[1]="net:[456]"; self.rejects()
    def test_mount(self): self.node[8].append({"Type":"bind","Destination":"/host"}); self.rejects()
    def test_port(self): self.pg[9]={"5432/tcp":[{"HostPort":"5432"}]}; self.rejects()
    def test_root(self): self.node[5]="0:0"; self.rejects()
    def test_privileged(self): self.node[7]["Privileged"]=True; self.rejects()
    def test_added_cap(self): self.node[7]["CapAdd"]=["NET_ADMIN"]; self.rejects()
    def test_unconfined(self): self.node[7]["SecurityOpt"].append("seccomp=unconfined"); self.rejects()
    def test_host_device(self): self.node[7]["DeviceRequests"]=[{"driver":"x"}]; self.rejects()
    def test_wrong_version(self): self.version[0]="29.4.1"; self.rejects()
    def test_noexec_node(self): self.node[7]["Tmpfs"]["/tmp"]+=",noexec"; self.rejects()
    def test_tmpfs_can_be_omitted_in_mounts_only_with_kernel_proof(self):
        self.node[8]=[]; self.assertEqual(self.verify()["containerCount"],2)
    def test_missing_kernel_mount_rejected(self):
        with patch.object(DockerBoundary,"_mountinfo",lambda _s,_p:"1 0 0:1 / / ro - overlay overlay ro"): self.rejects()
    def test_classic(self):
        self.info=["overlay2",[["Backing Filesystem","extfs"],["Supports d_type","true"]],"linux","x86_64"]
        for name,obj in [("pg",self.pg),("node",self.node)]:
            obj[1]=PIN[name]["config"];obj[2]=None
        self.assertEqual(self.verify()["backend"],"classic")

if __name__=="__main__": unittest.main()
