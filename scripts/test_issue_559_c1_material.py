"""Focused and non-database tests for C1 material staging."""
import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import issue_559_c1_material as c1

ROOT = Path(__file__).resolve().parent.parent

class MaterialTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cm=c1.frozen_material(ROOT)
        cls.root=cm.__enter__()
        cls.addClassCleanup(cm.__exit__,None,None,None)

    def test_exact_phase_prefixes_and_bytes(self):
        previous = {}
        for phase in ("install", "upgrade", "failed-upgrade"):
            with c1.staged(self.root, phase) as (stage, files):
                self.assertTrue(set(previous) <= set(files))
                self.assertTrue(all(files[k] == v for k, v in previous.items()))
                self.assertEqual(len(files), {"install": 3, "upgrade": 4, "failed-upgrade": 5}[phase])
                for name, data in files.items():
                    self.assertEqual(hashlib.sha256(data).hexdigest(), c1.SOURCES[name][1])
                c1.verify_stage(stage, files)
                previous = files
            self.assertFalse(stage.exists())

    def test_unknown_phase_fails_before_git_or_stage(self):
        with patch.object(c1, "check_canonical") as check:
            with self.assertRaises(ValueError):
                c1.material(self.root, "production")
            check.assert_not_called()

    def test_source_digest_mismatch(self):
        original = c1.plain_file
        def changed(root, name):
            data = original(root, name)
            if name == c1.SOURCES[f"migrations/{c1.UPGRADE}/migration.sql"][0]:
                return data + b"\n-- modified"
            return data
        with patch.object(c1, "plain_file", side_effect=changed):
            with self.assertRaisesRegex(ValueError, "source digest mismatch"):
                c1.material(self.root, "upgrade")

    def test_reject_same_name_changed_bytes(self):
        with self.assertRaisesRegex(ValueError, "stage byte mismatch"):
            with c1.staged(self.root, "install") as (stage, _):
                target = stage / f"migrations/{c1.BASELINE}/migration.sql"
                target.write_bytes(target.read_bytes() + b"\n-- changed")

    def test_reject_dotenv(self):
        with self.assertRaisesRegex(ValueError, "unexpected dotenv"):
            with c1.staged(self.root, "install") as (stage, _):
                (stage / ".env").write_text("synthetic")

    def test_reject_symlink(self):
        with self.assertRaisesRegex(ValueError, "symbolic link"):
            with c1.staged(self.root, "install") as (stage, _):
                target = stage / "schema.prisma"
                target.unlink()
                target.symlink_to(self.root / c1.SCHEMA)

    def test_reject_unexpected_migration(self):
        with self.assertRaisesRegex(ValueError, "inventory mismatch"):
            with c1.staged(self.root, "install") as (stage, _):
                extra = stage / "migrations/foreign"
                extra.mkdir()
                (extra / "migration.sql").write_text("-- unrelated")

    def test_reject_empty_extra_directory(self):
        with self.assertRaisesRegex(ValueError, "inventory mismatch"):
            with c1.staged(self.root, "install") as (stage, _):
                (stage / "unexpected").mkdir()

    def test_reject_missing_file(self):
        with self.assertRaisesRegex(ValueError, "inventory mismatch"):
            with c1.staged(self.root, "install") as (stage, _):
                (stage / "schema.prisma").unlink()

    def test_reject_nonprivate_stage(self):
        with self.assertRaisesRegex(ValueError, "not private"):
            with c1.staged(self.root, "install") as (stage, _):
                stage.chmod(0o755)

    def test_path_containment(self):
        with tempfile.TemporaryDirectory() as d:
            with self.assertRaisesRegex(ValueError, "unsafe relative path"):
                c1.plain_file(Path(d), "../out")

if __name__ == "__main__":
    unittest.main()
