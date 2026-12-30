"""Synthetic cases only. These do not prove a PostgreSQL or Prisma execution."""
import copy
import unittest
from uuid import UUID
import issue_559_c1_transition as c1

def row(name, num, fail=False):
    return {"id": str(UUID(int=num)), "name": name,
            "checksum": c1.SOURCES[f"migrations/{name}/migration.sql"][1],
            "started": f"2026-12-28T08:00:{2*num:02d}+00:00",
            "finished": None if fail else f"2026-12-28T08:00:{2*num+1:02d}+00:00",
            "rolledBack": None, "steps": 0 if fail else 1,
            "logsSha256": "a" * 64 if fail else None}

class C1TransitionTests(unittest.TestCase):
    def setUp(self):
        self.installed = [row(c1.BASELINE, 1)]
        self.upgraded = self.installed + [row(c1.UPGRADE, 2)]
        self.failed = self.upgraded + [row(c1.FAILED, 3, True)]
        self.witness = {"value": "synthetic-original", "rowCount": 1, "rollbackTableExists": False}

    def test_install_noop_upgrade_failure(self):
        c1.check_install(self.installed)
        c1.check_noop(self.installed, copy.deepcopy(self.installed))
        c1.check_upgrade(self.installed, self.upgraded)
        c1.check_failed_upgrade(self.upgraded, self.failed, self.witness, copy.deepcopy(self.witness))

    def test_noop_modified_checksum(self):
        after = copy.deepcopy(self.installed)
        after[0]["checksum"] = "b" * 64
        with self.assertRaisesRegex(ValueError, "wrong migration bytes"):
            c1.check_noop(self.installed, after)

    def test_noop_new_record(self):
        after = self.installed + [row(c1.BASELINE, 4)]
        with self.assertRaisesRegex(ValueError, "ledger row count"):
            c1.check_noop(self.installed, after)

    def test_noop_changed_id(self):
        after = copy.deepcopy(self.installed)
        after[0]["id"] = str(UUID(int=10))
        with self.assertRaisesRegex(ValueError, "no-op changed"):
            c1.check_noop(self.installed, after)

    def test_upgrade_changed_prior_record(self):
        after = copy.deepcopy(self.upgraded)
        after[0]["finished"] = "2026-12-28T08:00:03.500+00:00"
        with self.assertRaisesRegex(ValueError, "changed earlier"):
            c1.check_upgrade(self.installed, after)

    def test_failure_must_preserve_ledger_row(self):
        with self.assertRaisesRegex(ValueError, "ledger row count"):
            c1.check_failed_upgrade(self.upgraded, self.upgraded, self.witness, self.witness)

    def test_failure_cannot_mark_applied(self):
        after = copy.deepcopy(self.failed)
        after[2]["finished"] = "2026-12-28T08:00:10+00:00"
        after[2]["steps"] = 1
        with self.assertRaisesRegex(ValueError, "finalized or applied"):
            c1.check_failed_upgrade(self.upgraded, after, self.witness, self.witness)

    def test_failure_cannot_mark_rolled_back(self):
        after = copy.deepcopy(self.failed)
        after[2]["rolledBack"] = "2026-12-28T08:00:10+00:00"
        with self.assertRaisesRegex(ValueError, "ledger marked"):
            c1.check_failed_upgrade(self.upgraded, after, self.witness, self.witness)

    def test_failure_cannot_change_prior_success(self):
        after = copy.deepcopy(self.failed)
        after[1]["id"] = str(UUID(int=7))
        with self.assertRaisesRegex(ValueError, "changed earlier"):
            c1.check_failed_upgrade(self.upgraded, after, self.witness, self.witness)

    def test_failure_catalog_remains(self):
        with self.assertRaisesRegex(ValueError, "rollback did not preserve"):
            c1.check_failed_upgrade(self.upgraded, self.failed, self.witness,
                                    {**self.witness, "rollbackTableExists": True})

    def test_failure_data_mutated(self):
        with self.assertRaisesRegex(ValueError, "rollback did not preserve"):
            c1.check_failed_upgrade(self.upgraded, self.failed, self.witness,
                                    {**self.witness, "value": "synthetic-mutated"})

    def test_failure_witness_boolean_row_count(self):
        with self.assertRaisesRegex(ValueError, "rollback did not preserve"):
            c1.check_failed_upgrade(self.upgraded, self.failed, self.witness,
                                    {**self.witness, "rowCount": True})

    def test_zero_id(self):
        rows = [row(c1.BASELINE, 0)]
        with self.assertRaisesRegex(ValueError, "zero or duplicate"):
            c1.check_install(rows)

    def test_failure_duplicate_id(self):
        after = copy.deepcopy(self.failed)
        after[2]["id"] = after[1]["id"]
        with self.assertRaisesRegex(ValueError, "duplicate migration"):
            c1.check_failed_upgrade(self.upgraded, after, self.witness, self.witness)

if __name__ == "__main__":
    unittest.main()
