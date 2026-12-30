"""Synthetic boundary controls. Never connects to a DB or launches Prisma."""
import copy
import unittest
from unittest.mock import Mock

from issue_559_c1_boundary import ExpectedTarget, pre_spawn, FLAGS
from issue_559_c1_material import BASELINE, UPGRADE, SOURCES

TAG = "123456abcdef"
NOW = 100000
TARGET = ExpectedTarget(TAG, "1234567890123456789", "10001", "10002", "10003",
                        "synthetic-start", NOW + 1000)
EMPTY = "a" * 64
INSTALLED = "b" * 64

def observation(*, control=False):
    return dict(cluster=TARGET.cluster,
        database=("i559_control_" if control else "i559_empty_") + TAG,
        owner="i559_owner_" + TAG, databaseOid=TARGET.control_oid if control else TARGET.database_oid,
        ownerOid=TARGET.owner_oid, sessionOwner="i559_owner_" + TAG,
        version=160016, serverAddress="127.0.0.1", serverPort=5432,
        snapshot="repeatable read", readOnly=True, roleFlags=dict.fromkeys(FLAGS, False),
        memberships=[], otherSessions=0, catalogDigest=EMPTY, ledger=None,
        capturedMs=NOW - 100, postmasterStart=TARGET.postmaster_start)

def row(name, n=1):
    return dict(id=f"00000000-0000-0000-0000-{n:012d}", name=name,
        checksum=SOURCES[f"migrations/{name}/migration.sql"][1], started=f"2026-12-28T08:00:0{n*2}Z",
        finished=f"2026-12-28T08:00:0{n*2+1}Z", rolledBack=None, steps=1, logsSha256=None)

class BoundaryTests(unittest.TestCase):
    def setUp(self):
        self.first, self.last, self.control = observation(), observation(), observation(control=True)
        self.last["capturedMs"] += 1
        self.phase, self.prior, self.catalog, self.target, self.now = "install", None, None, TARGET, NOW
        self.spawn = Mock()

    def attempt(self):
        # Test-only callback stands in for a subprocess. No production execution path.
        pre_spawn(self.target, self.phase, self.first, self.last, self.control,
                  self.prior, self.catalog, self.now)
        self.spawn()

    def rejected(self):
        with self.assertRaises(ValueError):
            self.attempt()
        self.spawn.assert_not_called()

    def later(self, phase, rows):
        self.phase, self.prior, self.catalog = phase, rows, INSTALLED
        for obs in (self.first, self.last):
            obs.update(ledger=copy.deepcopy(rows), catalogDigest=INSTALLED)

    def test_initial(self):
        self.attempt()
        self.spawn.assert_called_once_with()

    def test_positive_later_phases(self):
        for phase, rows in [("noop", [row(BASELINE)]), ("upgrade", [row(BASELINE)]),
                            ("failed-upgrade", [row(BASELINE), row(UPGRADE, 2)])]:
            with self.subTest(phase=phase):
                self.spawn.reset_mock()
                self.later(phase, rows)
                self.attempt()
                self.spawn.assert_called_once_with()

    def test_missing_target(self):
        self.first = None
        self.rejected()

    def test_changed_database(self):
        self.last["databaseOid"] = "9999"
        self.rejected()

    def test_changed_cluster(self):
        self.last["cluster"] = "9999999999999999"
        self.rejected()

    def test_owner_createdb(self):
        self.first["roleFlags"]["createdb"] = True
        self.rejected()

    def test_unknown_role_flag(self):
        self.first["roleFlags"]["superuser"] = 0
        self.rejected()

    def test_membership(self):
        self.last["memberships"] = ["unexpected"]
        self.rejected()

    def test_concurrency(self):
        self.last["otherSessions"] = 1
        self.rejected()

    def test_stale(self):
        self.first["capturedMs"] = NOW - 10001
        self.rejected()

    def test_expired(self):
        self.now = TARGET.expires_ms
        self.rejected()

    def test_not_read_only(self):
        self.last["readOnly"] = False
        self.rejected()

    def test_catalog_not_empty(self):
        self.first["catalogDigest"] = self.last["catalogDigest"] = INSTALLED
        self.rejected()

    def test_existing_ledger_not_fresh(self):
        self.first["ledger"] = self.last["ledger"] = [row(BASELINE)]
        self.rejected()

    def test_wrong_control(self):
        self.control["databaseOid"] = TARGET.database_oid
        self.rejected()

    def test_foreign_ledger(self):
        self.later("upgrade", [row(BASELINE)])
        self.first["ledger"][0]["name"] = self.last["ledger"][0]["name"] = "foreign"
        self.rejected()

    def test_same_name_changed_checksum(self):
        self.later("upgrade", [row(BASELINE)])
        self.first["ledger"][0]["checksum"] = self.last["ledger"][0]["checksum"] = "f" * 64
        self.rejected()

    def test_catalog_changed_after_install(self):
        self.later("upgrade", [row(BASELINE)])
        self.first["catalogDigest"] = self.last["catalogDigest"] = EMPTY
        self.rejected()

    def test_changed_observations(self):
        self.last["catalogDigest"] = INSTALLED
        self.rejected()

    def test_reused_snapshot_timestamp(self):
        self.last["capturedMs"] = self.first["capturedMs"]
        self.rejected()

    def test_unknown_phase(self):
        self.phase = "deploy"
        self.rejected()

if __name__ == "__main__":
    unittest.main()
