"""Pure tests of the actual exclusive protected workflow gate; no CI or DB."""
import unittest
from unittest.mock import patch
import hashlib
from copy import deepcopy
from issue_559_c1_collect import context,verify_event,verify_merge,run_subject,one,REPO,WORKFLOW,BRANCH,BASE,UPSTREAM_ID,UPSTREAM_PATH,PATHS,verify_authority,AUTH_ID,AUTHORITY,AUTH_AUTHOR,AUTH_TIME,AUTH_BODY_SHA256

H="a"*40
P="b"*40
T="c"*40
C={"producerSha":H,"runId":100,"runNumber":1,"runAttempt":1}
ENV={"GITHUB_REPOSITORY":REPO,"GITHUB_EVENT_NAME":"workflow_run","GITHUB_REF":"refs/heads/main",
     "GITHUB_REF_PROTECTED":"true","RUNNER_ENVIRONMENT":"github-hosted","RUNNER_OS":"Linux","RUNNER_ARCH":"X64",
     "GITHUB_SHA":H,"GITHUB_WORKFLOW_SHA":H,"GITHUB_WORKFLOW_REF":REPO+"/"+WORKFLOW+"@refs/heads/main",
     "GITHUB_RUN_NUMBER":"1","GITHUB_RUN_ATTEMPT":"1","GITHUB_RUN_ID":"100","GITHUB_ACTIONS":"true","CI":"true"}
R={"id":23,"workflow_id":UPSTREAM_ID,"path":UPSTREAM_PATH,"head_branch":"main","head_sha":H,
   "event":"push","run_attempt":1,"status":"completed","conclusion":"success",
   "repository":{"full_name":REPO},"head_repository":{"full_name":REPO}}
PR={"number":999,"state":"closed","merged":True,"merge_commit_sha":H,
    "base":{"ref":"main","sha":BASE,"repo":{"full_name":REPO}},
    "head":{"ref":BRANCH,"sha":P,"repo":{"full_name":REPO}}}

class Gate(unittest.TestCase):
    def test_auth_record_binding(self):
        body="synthetic delegated record"
        record={"id":AUTH_ID,"html_url":AUTHORITY,"issue_url":"https://api.github.com/repos/"+REPO+"/issues/559",
                "user":{"login":AUTH_AUTHOR},"author_association":"COLLABORATOR","created_at":AUTH_TIME,
                "updated_at":AUTH_TIME,"body":body}
        # Only the authenticated comment's real body hash can pass production.
        with self.assertRaises(ValueError): verify_authority(record)
        with patch("issue_559_c1_collect.AUTH_BODY_SHA256",hashlib.sha256(body.encode()).hexdigest()):
            self.assertEqual(verify_authority(record)["authorityId"],AUTH_ID)
            for k,v in [("id",1),("body","altered"),("issue_url","other"),("updated_at","later"),
                        ("user",{"login":"other"}),("author_association","NONE")]:
                with self.subTest(k=k), self.assertRaises(ValueError): verify_authority(record|{k:v})
    def test_exact_context(self):
        self.assertEqual(context(ENV),C)
    def test_no_manual_retry_or_foreign_environment(self):
        for key,value in [("GITHUB_EVENT_NAME","workflow_dispatch"),("GITHUB_RUN_ATTEMPT","2"),("GITHUB_RUN_NUMBER","2"),
                          ("GITHUB_REF_PROTECTED","false"),("RUNNER_ENVIRONMENT","self-hosted"),
                          ("DATABASE_URL","foreign"),("DOCKER_CONTEXT","foreign"),("NODE_OPTIONS","foreign")]:
            with self.subTest(key=key),self.assertRaises(ValueError): context(ENV|{key:value})
    def test_event_exact_upstream(self):
        self.assertEqual(verify_event({"action":"completed","repository":{"full_name":REPO},"workflow_run":R},C),23)
        for key,value in [("head_sha",P),("conclusion","failure"),("event","pull_request"),("run_attempt",2),("workflow_id",1)]:
            with self.subTest(key=key),self.assertRaises(ValueError):
                verify_event({"action":"completed","repository":{"full_name":REPO},"workflow_run":R|{key:value}},C)
    def test_merge_exact_two_parents_and_reviewed_tree(self):
        self.assertEqual(verify_merge(PR,C,[BASE,P],T,T)["reviewedHead"],P)
        with self.assertRaises(ValueError): verify_merge(PR,C,[BASE],T,T)
        with self.assertRaises(ValueError): verify_merge(PR,C,[BASE,P],T,H)
        with self.assertRaises(ValueError): verify_merge(PR|{"merged":False},C,[BASE,P],T,T)
        with self.assertRaises(ValueError): verify_merge(PR|{"head":PR["head"]|{"ref":"foreign"}},C,[BASE,P],T,T)
    def test_one_shot_history(self):
        self.assertEqual(one({"total_count":1,"workflow_runs":[R]}),R)
        with self.assertRaises(ValueError): one({"total_count":2,"workflow_runs":[R,R]})
        with self.assertRaises(ValueError): one({"total_count":0,"workflow_runs":[]})
    def test_only_first_current_run(self):
        r=R|{"workflow_id":99,"path":WORKFLOW,"event":"workflow_run","run_number":1,"id":100,"status":"in_progress"}
        self.assertIsNone(run_subject(r,99,WORKFLOW,C,current=True))
        with self.assertRaises(ValueError): run_subject(r|{"run_number":2},99,WORKFLOW,C,current=True)
        with self.assertRaises(ValueError): run_subject(r|{"run_attempt":2},99,WORKFLOW,C,current=True)
    def test_allowlist_excludes_existing_workflows_and_operational_prisma(self):
        self.assertNotIn(".github/workflows/validate-pr.yml",PATHS)
        self.assertNotIn(".github/workflows/issue-559-disposable-preflight.yml",PATHS)
        self.assertNotIn("apps/api/prisma/schema.prisma",PATHS)
        self.assertNotIn("pnpm-lock.yaml",PATHS)
        self.assertFalse(any(p.startswith("apps/api/prisma/migrations/") for p in PATHS))

if __name__=="__main__": unittest.main()
