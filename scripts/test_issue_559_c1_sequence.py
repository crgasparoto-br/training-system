"""Sequence tests using synthetic state and an in-memory adapter, no actual DB."""
import copy
from contextlib import contextmanager
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from issue_559_c1_sequence import DeployResult, run_sequence
from issue_559_c1_material import BASELINE, UPGRADE, FAILED
from test_issue_559_c1_boundary import observation, TARGET, NOW, row, EMPTY, INSTALLED

UPGRADED = "c"*64

@contextmanager
def fake_stage(_root, phase):
    # Use actual temporary private files; avoid repeating the terminal 191-file
    # material scan in synthetic unit tests of sequence control.
    with tempfile.TemporaryDirectory() as directory:
        path=Path(directory)
        material={"schema.prisma":phase.encode()}
        (path/"schema.prisma").write_bytes(material["schema.prisma"])
        yield path,material

class Fake:
    def __init__(self):
        self.state=observation()
        self.now=NOW-30
        self.calls=[]
        self.cleanup_called=False
        self.cleaned=False
        self.mutate=None
        self.fail=None
        self.witness_row={"value":"synthetic-original","rowCount":1,"rollbackTableExists":False}

    def provision(self): return TARGET
    def clock_ms(self): return self.now
    def verify_isolation(self,_target): pass
    def observe(self,_target,*,control=False):
        self.now+=1
        result=observation(control=True) if control else copy.deepcopy(self.state)
        result["capturedMs"]=self.now
        if self.mutate: self.mutate(result,control,self.calls)
        return result
    def prepare_stage(self,_target,phase,_stage,_contents): pass
    def deploy(self,_target,phase,_stage,_contents,deadline_ms):
        self.calls.append(phase)
        if self.fail==phase: return DeployResult(1,"P1001",None,False)
        if phase=="install":
            self.state.update(ledger=[row(BASELINE)],catalogDigest=INSTALLED)
        elif phase=="upgrade":
            self.state.update(ledger=[row(BASELINE),row(UPGRADE,2)],catalogDigest=UPGRADED)
        elif phase=="failed-upgrade":
            failed=row(FAILED,3)
            failed.update(finished=None,steps=0,logsSha256="d"*64)
            self.state["ledger"].append(failed)
            return DeployResult(1,"P3018","P0001",True)
        return DeployResult(0,None,None,False)
    def verify_install_reference(self,_target): pass
    def witness(self,_target): return dict(self.witness_row)
    def cleanup(self): self.cleanup_called=True
    def verify_cleanup(self): self.cleaned=True

class Sequence(unittest.TestCase):
    def setUp(self):
        self.a=Fake()
        self.p=patch("issue_559_c1_sequence.staged",fake_stage)
        self.p.start()
        self.addCleanup(self.p.stop)

    def run_sequence(self): return run_sequence(Path("."),self.a)

    def reject(self,calls):
        with self.assertRaises(ValueError): self.run_sequence()
        self.assertEqual(self.a.calls,calls)
        self.assertTrue(self.a.cleanup_called and self.a.cleaned)

    def test_full_sequence(self):
        result=self.run_sequence()
        self.assertEqual(result["completed"],("install","noop","upgrade","failed-upgrade"))
        self.assertTrue(result["cleanupChecked"])

    def test_nonempty_initial_zero_calls(self):
        self.a.state["catalogDigest"]=INSTALLED
        self.reject([])

    def test_missing_target_zero_calls(self):
        self.a.provision=lambda: None
        self.reject([])

    def test_unexpected_install_failure_stops(self):
        self.a.fail="install"
        self.reject(["install"])

    def test_unexpected_failed_upgrade_error(self):
        self.a.fail="failed-upgrade"
        self.reject(["install","noop","upgrade","failed-upgrade"])

    def test_noop_catalog_change_stops(self):
        def drift(obs,control,calls):
            if not control and calls==["install","noop"]: obs["catalogDigest"]="f"*64
        self.a.mutate=drift
        self.reject(["install","noop"])

    def test_rollback_catalog_change_stops(self):
        def drift(obs,control,calls):
            if not control and len(calls)==4: obs["catalogDigest"]="f"*64
        self.a.mutate=drift
        self.reject(["install","noop","upgrade","failed-upgrade"])

    def test_upgrade_witness_missing_stops(self):
        self.a.witness_row["rowCount"]=0
        self.reject(["install","noop","upgrade"])

    def test_stage_tamper_on_failure_stops(self):
        def tamper(_target,phase,stage,_contents,deadline_ms):
            self.a.calls.append(phase)
            (stage/"schema.prisma").write_bytes(b"changed")
            raise ValueError("process failed")
        self.a.deploy=tamper
        self.reject(["install"])

    def test_expiry_after_isolation_zero_calls(self):
        calls=[]
        def isolation(_target):
            calls.append(1)
            if len(calls)==2: self.a.now=TARGET.expires_ms
        self.a.verify_isolation=isolation
        self.reject([])

    def test_cleanup_failure_no_success(self):
        def cleanup(): raise ValueError("cleanup failed")
        self.a.verify_cleanup=cleanup
        with self.assertRaises(ValueError): self.run_sequence()
        self.assertTrue(self.a.cleanup_called)

if __name__ == "__main__":
    unittest.main()
