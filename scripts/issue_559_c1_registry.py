"""Read-only OCI descriptor verification for the two immutable C1 images."""
import hashlib
import json
import urllib.parse
import urllib.request
import urllib.error
from issue_559_c1_docker_boundary import PIN
from issue_559_c1_material import require
from issue_559_c1_runtime import NoRedirect

PINS={
    "pg":("postgres","sha256:e7642ac3e515e24afb33f63eb6a21f3326e4c0ae6110129f5ef206ee48502c93",10301,8871),
    "node":("node","sha256:8f693eaa7e0a8e71560c9a82b55fd54c2ae920a2ba5d2cde28bac7d1c01c9ba5",6410,6749),
}
OCI_INDEX="application/vnd.oci.image.index.v1+json"
OCI_MANIFEST="application/vnd.oci.image.manifest.v1+json"
OCI_CONFIG="application/vnd.oci.image.config.v1+json"

def check(raw,digest,size):
    require(len(raw)==size and "sha256:"+hashlib.sha256(raw).hexdigest()==digest,"registry bytes mismatch")
    return json.loads(raw)

def verify_node_config(config):
    runtime=config.get("config",{})
    require("NODE_VERSION=20.20.2" in runtime.get("Env",[]),"Node config version mismatch")
    require(runtime.get("Volumes") in (None,{}),"Node image declares automatic volumes")

def verify_chain(name,read):
    require(name in PINS,"unreviewed OCI subject")
    repo,index_hash,index_size,config_size=PINS[name]
    pin=PIN[name]
    index=check(read("manifests/"+index_hash,OCI_INDEX,index_size),index_hash,index_size)
    require(index.get("schemaVersion")==2 and index.get("mediaType")==OCI_INDEX,"invalid OCI index")
    candidates=[x for x in index["manifests"] if x.get("platform",{}).get("os")=="linux" and x.get("platform",{}).get("architecture")=="amd64"]
    require(len(candidates)==1,"ambiguous amd64 OCI descriptor")
    m=candidates[0]
    require(m.get("digest")==pin["manifest"] and m.get("mediaType")==OCI_MANIFEST and m.get("size")==pin["size"]
            and m.get("platform",{}).get("variant") in (None,""),"manifest chain mismatch")
    manifest=check(read("manifests/"+pin["manifest"],OCI_MANIFEST,pin["size"]),pin["manifest"],pin["size"])
    require(manifest.get("schemaVersion")==2 and manifest.get("mediaType")==OCI_MANIFEST
            and manifest.get("config")=={"mediaType":OCI_CONFIG,"digest":pin["config"],"size":config_size},
            "config chain mismatch")
    config=check(read("blobs/"+pin["config"],"application/octet-stream",config_size),pin["config"],config_size)
    require(config.get("os")=="linux" and config.get("architecture")=="amd64","config platform mismatch")
    if name=="node":
        verify_node_config(config)
    return {"index":index_hash,"indexBytes":index_size,"manifest":pin["manifest"],"manifestBytes":pin["size"],
            "config":pin["config"],"configBytes":config_size,"platform":"linux/amd64"}

def retrieve_chain(name):
    repo=PINS[name][0]
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    token_url="https://auth.docker.io/token?"+urllib.parse.urlencode(
        {"service":"registry.docker.io","scope":"repository:library/"+repo+":pull"})
    with opener.open(token_url,timeout=30) as r:
        require(r.status==200 and r.geturl()==token_url,"registry token unavailable")
        token=json.loads(r.read(65536)).get("token")
    require(isinstance(token,str) and 0<len(token)<64000,"invalid registry token")
    base="https://registry-1.docker.io/v2/library/"+repo+"/"
    def read(path,accept,size):
        url=base+path
        req=urllib.request.Request(url,headers={"Authorization":"Bearer "+token,"Accept":accept,"Accept-Encoding":"identity"})
        try:
            with opener.open(req,timeout=30) as r:
                require(r.status==200 and r.geturl()==url,"unexpected registry response")
                return r.read(size+1)
        except urllib.error.HTTPError as exc:
            require(path.startswith("blobs/") and exc.code in (302,307),"registry request failed")
            target=exc.headers.get("Location","")
            p=urllib.parse.urlsplit(target)
            require(p.scheme=="https" and p.hostname=="production.cloudfront.docker.com" and
                    p.port in (None,443) and not p.username and not p.password and not p.fragment,
                    "unexpected OCI CDN")
            # Bearer must never be sent to the CDN.
            with opener.open(urllib.request.Request(target,headers={"Accept-Encoding":"identity"}),timeout=30) as r:
                require(r.status==200 and r.geturl()==target,"unexpected OCI CDN response")
                return r.read(size+1)
    return verify_chain(name,read)
