"""Protected-main entry point for the one authorized C1 disposable collection.

No manual dispatch, PR execution, retry or second collection. The protected
workflow's integration and exact successful Validate PR push are authenticated
through the GitHub API before the adapter may touch Docker. Failure consumes
the unique attempt; a later correction requires new explicit authorization.
"""
from __future__ import annotations
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import urllib.request

from issue_559_c1_adapter import Adapter
from issue_559_c1_material import FROZEN, SOURCES, require, frozen_material, plain_file
from issue_559_c1_observations import CENSUS_SOURCE_PATH,verify_census_source,parse_json
from issue_559_c1_runtime import NoRedirect
from issue_559_c1_sequence import run_sequence

REPO="crgasparoto-br/training-system"
WORKFLOW=".github/workflows/issue-559-c1-isolated.yml"
BRANCH="ci/559-c1-isolated"
AUTH_ID=8146093162
AUTHORITY="https://github.com/crgasparoto-br/training-system/issues/559#issuecomment-8146093162"
AUTH_AUTHOR="crgSolverIt"
AUTH_TIME="2026-12-28T09:41:39Z"
AUTH_BODY_SHA256="28811ee9f9b24c9269a2ba196ebadc9da8ed3a19d4413e60fbeef022bd1b05d7"
BASE="2dfe833da88e5171308374c0f1c032faf1e2bb8d"
REFERENCE_HEAD="084290c28805756a88b021ec6de008d52e229e60"
UPSTREAM_ID=277560379
UPSTREAM_PATH=".github/workflows/validate-pr.yml"
SHA=re.compile(r"[a-f0-9]{40}")
NUM=re.compile(r"[1-9][0-9]*")
REF_FILES={
 "scripts/verify-issue-559-empty-install.py":"c4304a75fa12bc5cb05205dc2bfdbde8f5f81600f20c645843e502689edd4a9d",
 "scripts/issue_559_schema_diagnostics.py":"dcfb69459eb350e0eb555f33fb16a9ce8d415f02507a2ac836dd1a287c45d6a6",
 "scripts/collect-issue-559-reference.sql":"503389f03b193056e17ae70d14d513374860a7efa47b7668b5f32b2a25e24ec7",
 "scripts/fixtures/issue-559/schema-reference-clause-fingerprints.json":"0f634c4c91d3fe88067b3a1e170cd93445a13b44db5624ebede5b1007c3fb737",
 "scripts/fixtures/issue-559/migrations/20261223010000_issue_559_empty_install_v4/migration.sql":"b6a3e1ae1d81191a58c85589bdf11f41695d42059fae707f17fba32c028c8739",
}
C1_MODULES=("adapter","boundary","docker_boundary","material","observations","registry","runtime","sequence","transition","collect")
C1_TESTS=("boundary","docker_boundary","material","observations","runtime","sequence","transition","collect")
PATHS=sorted({WORKFLOW,"docs/execution-plans/active/issue-559-c1-isolated-lineage.md",
    ".github/workflows/issue-559-c1-semantic-replay.yml",
    "scripts/fixtures/issue-559/c1-semantic-plan.json",
    "scripts/fixtures/issue-559/c1-semantic-probe.py",
    *REF_FILES,*("scripts/issue_559_c1_"+x+".py" for x in C1_MODULES),
    *("scripts/test_issue_559_c1_"+x+".py" for x in C1_TESTS),
    *(v[0] for v in SOURCES.values() if "/lineages/" in v[0])})
NO_ENV=("DATABASE_URL","MIGRATION_DATABASE_URL","PRODUCTION_DATABASE_URL","RENDER_API_DEPLOY_HOOK_URL",
        "DOCKER_HOST","DOCKER_TLS_VERIFY","DOCKER_CERT_PATH","DOCKER_CONTEXT","DOCKER_API_VERSION","DOCKER_CONFIG",
        "DOCKER_DEFAULT_PLATFORM","NODE_OPTIONS","PRISMA_SCHEMA_ENGINE_BINARY","PRISMA_QUERY_ENGINE_LIBRARY")

def context(e):
    expected={"GITHUB_REPOSITORY":REPO,"GITHUB_EVENT_NAME":"workflow_run","GITHUB_REF":"refs/heads/main",
       "GITHUB_REF_PROTECTED":"true","RUNNER_ENVIRONMENT":"github-hosted","RUNNER_OS":"Linux","RUNNER_ARCH":"X64",
       "GITHUB_WORKFLOW_REF":REPO+"/"+WORKFLOW+"@refs/heads/main","GITHUB_RUN_NUMBER":"1","GITHUB_RUN_ATTEMPT":"1","GITHUB_ACTIONS":"true","CI":"true"}
    require(all(e.get(k)==v for k,v in expected.items()),"untrusted workflow context")
    head=e.get("GITHUB_SHA","")
    require(SHA.fullmatch(head) and e.get("GITHUB_WORKFLOW_SHA")==head and NUM.fullmatch(e.get("GITHUB_RUN_ID","")),
            "producer or run identity invalid")
    require(not any(e.get(k) for k in NO_ENV),"foreign runtime endpoint or override")
    return {"producerSha":head,"runId":int(e["GITHUB_RUN_ID"]),"runNumber":1,"runAttempt":1}

def run_subject(r,wid,path,c,*,current=False):
    require(r.get("workflow_id")==wid and r.get("path") in (path,path+"@main")
            and r.get("head_sha")==c["producerSha"] and r.get("head_branch")=="main"
            and r.get("event")==("workflow_run" if current else "push")
            and r.get("run_attempt")==1 and r.get("repository",{}).get("full_name")==REPO
            and r.get("head_repository",{}).get("full_name")==REPO,"run subject mismatch")
    if current:
        require(r.get("id")==c["runId"] and r.get("status")=="in_progress" and r.get("run_number")==1,
                "C1 collection already consumed or wrong run")
    else:
        require(r.get("status")=="completed" and r.get("conclusion")=="success","upstream CI not successful")

def verify_event(event,c):
    require(event.get("action")=="completed" and event.get("repository",{}).get("full_name")==REPO,
            "foreign event")
    r=event["workflow_run"]
    run_subject(r,UPSTREAM_ID,UPSTREAM_PATH,c)
    require(type(r.get("id")) is int and r["id"]>0,"invalid upstream ID")
    return r["id"]

def verify_authority(comment):
    # The delegated owner decision is separately authenticated. The fixed
    # URL alone is not proof and this disclosure is not the audit opinion.
    body=comment.get("body")
    require(comment.get("id")==AUTH_ID and comment.get("html_url")==AUTHORITY
            and comment.get("issue_url")=="https://api.github.com/repos/"+REPO+"/issues/559"
            and comment.get("user",{}).get("login")==AUTH_AUTHOR
            and comment.get("author_association")=="COLLABORATOR"
            and comment.get("created_at")==comment.get("updated_at")==AUTH_TIME
            and isinstance(body,str) and hashlib.sha256(body.encode("utf-8")).hexdigest()==AUTH_BODY_SHA256,
            "delegated authorization record missing or changed")
    return {"authority":AUTHORITY,"authorityId":AUTH_ID,"authorityAuthor":AUTH_AUTHOR,
            "authorityCreatedAt":AUTH_TIME,"authorityBodySha256":AUTH_BODY_SHA256}

def verify_merge(pr,c,parents,tree,head_tree):
    require(len(parents)==2 and parents[0]==BASE and SHA.fullmatch(parents[1])
            and SHA.fullmatch(tree) and tree==head_tree,"integrated producer differs from reviewed head")
    require(pr.get("state")=="closed" and pr.get("merged") is True and pr.get("merge_commit_sha")==c["producerSha"]
            and pr.get("base",{}).get("ref")=="main" and pr["base"]["repo"]["full_name"]==REPO
            and pr.get("head",{}).get("ref")==BRANCH and pr["head"]["repo"]["full_name"]==REPO
            and pr["head"]["sha"]==parents[1] and pr["base"]["sha"]==BASE
            and type(pr.get("number")) is int and pr["number"]>0,"producer PR identity")
    return {"pullRequest":pr["number"],"reviewedHead":parents[1],"tree":tree,"firstParent":parents[0]}

def one(response):
    require(response.get("total_count")==1 and len(response.get("workflow_runs",[]))==1,
            "ambiguous workflow history or previously consumed collection")
    return response["workflow_runs"][0]

def api_factory(token):
    require(isinstance(token,str) and token,"read-only GitHub API token unavailable")
    opener=urllib.request.build_opener(NoRedirect())
    def api(path):
        url="https://api.github.com/repos/"+REPO+path
        req=urllib.request.Request(url,headers={"Authorization":"Bearer "+token,"Accept":"application/vnd.github+json",
                                              "X-GitHub-Api-Version":"2022-11-28"})
        with opener.open(req,timeout=15) as r:
            require(r.status==200 and r.geturl()==url and not r.headers.get("Link"),"GitHub API incomplete")
            return parse_json(r.read(1_000_001))
    return api

def git(root,*args):
    return subprocess.check_output(["/usr/bin/git","-C",str(root),*args],stderr=subprocess.DEVNULL,
                                   env={"PATH":"/usr/bin:/bin","LANG":"C","HOME":"/nonexistent"},timeout=10).decode().strip()

def verify_git(root,c):
    require(git(root,"rev-parse","HEAD")==c["producerSha"] and not git(root,"status","--porcelain"),"producer checkout drift")
    parents=git(root,"rev-list","--parents","-n","1","HEAD").split()[1:]
    require(len(parents)==2 and parents[0]==BASE,"unexpected main first parent")
    changed=sorted(git(root,"diff","--no-renames","--name-status","HEAD^1","HEAD").splitlines())
    require(changed==["A\t"+p for p in PATHS],"producer diff outside authorized scope")
    require(git(root,"rev-parse","HEAD^1:"+UPSTREAM_PATH)==git(root,"rev-parse","HEAD:"+UPSTREAM_PATH),
            "existing CI modified")
    return parents,git(root,"rev-parse","HEAD^{tree}"),git(root,"rev-parse","HEAD^2^{tree}")

def authorize(root):
    c=context(os.environ)
    require(Path(os.environ["GITHUB_WORKSPACE"]).resolve()==root and Path(os.environ["RUNNER_TEMP"]).is_dir(),"untrusted checkout workspace")
    parents,tree,head_tree=verify_git(root,c)
    raw=Path(os.environ["GITHUB_EVENT_PATH"]).read_bytes()
    upstream_id=verify_event(parse_json(raw),c)
    api=api_factory(os.environ["GITHUB_TOKEN"])
    def verify():
        owner_scope=verify_authority(api("/issues/comments/"+str(AUTH_ID)))
        branch=api("/branches/main")
        require(branch.get("protected") is True and branch.get("commit",{}).get("sha")==c["producerSha"],
                "protected main changed")
        upstream=api("/actions/workflows/"+str(UPSTREAM_ID))
        require(upstream.get("id")==UPSTREAM_ID and upstream.get("path")==UPSTREAM_PATH and upstream.get("name")=="Validate PR",
                "unexpected upstream workflow")
        prs=api("/commits/"+c["producerSha"]+"/pulls?per_page=100")
        require(type(prs) is list and len(prs)==1,"ambiguous producer PR")
        merge=verify_merge(api("/pulls/"+str(prs[0]["number"])),c,parents,tree,head_tree)
        u=one(api("/actions/workflows/"+str(UPSTREAM_ID)+"/runs?head_sha="+c["producerSha"]+"&event=push&branch=main&per_page=100"))
        run_subject(u,UPSTREAM_ID,UPSTREAM_PATH,c)
        require(u["id"]==upstream_id,"event and upstream API differ")
        wf=api("/actions/workflows/issue-559-c1-isolated.yml")
        require(wf.get("path")==WORKFLOW and type(wf.get("id")) is int and wf["id"]>0,"unexpected C1 workflow")
        d=one(api("/actions/workflows/"+str(wf["id"])+"/runs?per_page=100"))
        run_subject(d,wf["id"],WORKFLOW,c,current=True)
        return c|merge|owner_scope|{"upstreamRunId":u["id"],"upstreamWorkflowId":UPSTREAM_ID,
                       "workflowId":wf["id"],"upstreamCreated":u["created_at"],"collectionCreated":d["created_at"]}
    first=verify()
    require(first==verify(),"authorization state changed")
    del os.environ["GITHUB_TOKEN"]
    def recheck():
        require(first==verify(),"authorization drift before mutation")
    return first,recheck

def reference(root):
    for p,h in REF_FILES.items():
        require(hashlib.sha256(plain_file(root,p)).hexdigest()==h,"pinned reference file drift")
    # Independently reviewed, integrated byte-identical verifier; never import
    # code from checkout of the historical PR or frozen cut.
    p=root/"scripts/verify-issue-559-empty-install.py"
    spec=importlib.util.spec_from_file_location("c1_reviewed_reference",p)
    module=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.verify,plain_file(root,"scripts/collect-issue-559-reference.sql").decode("utf-8")

def census(root):
    verify_census_source(plain_file(root,CENSUS_SOURCE_PATH))
    src=(root/CENSUS_SOURCE_PATH).as_uri()
    code="import {censusQuery} from "+json.dumps(src)+"; process.stdout.write(censusQuery)"
    # This imports only the already-integrated, hash-verified C0 *query*;
    # no C0 collection, lease, controller, workflow or execution invoked.
    raw=subprocess.check_output(["node","--input-type=module","-e",code],
                                stderr=subprocess.DEVNULL,env={"PATH":"/usr/bin:/bin:/usr/local/bin","LANG":"C","HOME":"/nonexistent"},timeout=10)
    require(0<len(raw)<100000 and raw.startswith(b"SELECT "),"census export invalid")
    return raw.decode("utf-8")

def write_evidence(root,authorization,adapter,result,error):
    out=root/"artifacts/issue-559-c1"
    out.mkdir(parents=True,exist_ok=False)
    transcript={"authorization":authorization,"frozenCut":FROZEN,"referenceHead":REFERENCE_HEAD,
        "sourceMaterials":{p:h for p,(_,h) in SOURCES.items()},"recorded":adapter.records if adapter else [],
        "result":result,"failure":error,"scope":"synthetic-disposable-not-production-not-H406"}
    raw=json.dumps(transcript,sort_keys=True,separators=(",",":")).encode()
    (out/"transcript.json").write_bytes(raw)
    manifest={"format":"issue559-c1-v1","authorization":authorization,"transcriptBytes":len(raw),
               "transcriptSha256":hashlib.sha256(raw).hexdigest(),
               "success":result is not None and error is None}
    (out/"manifest.json").write_text(json.dumps(manifest,sort_keys=True,separators=(",",":"))+"\n")
    with open(os.environ["GITHUB_OUTPUT"],"a",encoding="utf-8") as f:
        f.write("artifact_complete=true\n")

def main():
    root=Path(__file__).resolve().parent.parent
    authorization,recheck=authorize(root)
    adapter=result=error=None
    try:
        ref,refsql=reference(root)
        q=census(root)
        with frozen_material(root) as material:
            adapter=Adapter(material,q,ref,refsql,recheck)
            result=run_sequence(material,adapter)
    except Exception as exc:
        # No tracebacks/raw URLs/passwords/SQL output. Adapter records only
        # synthetic metadata, server-derived digests and bounded classifications.
        msg=str(exc)
        safe=msg if type(exc) is ValueError and re.fullmatch(r"[a-zA-Z -]{1,90}",msg) else None
        error={"class":type(exc).__name__,"classification":safe,"messageSha256":hashlib.sha256(msg.encode()).hexdigest()}
        result=None
    write_evidence(root,authorization,adapter,result,error)
    print("C1 proof complete" if result is not None else "C1 collection failed; authorized attempt consumed")
    return 0 if result is not None else 1

if __name__=="__main__":
    try:
        sys.exit(main())
    except Exception:
        # Pre-authorization failure: no Docker collection, no raw details.
        print("C1 producer authorization or evidence finalization failed")
        sys.exit(1)
