"""Tests of the real isolated runtime transfer/classifier, no network or DB."""
import base64
import gzip
import hashlib
import io
import json
import tarfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import tempfile
import subprocess
from pathlib import Path
from issue_559_c1_runtime import package_files, private_tar, engine_file, parse_engine_checksum, ENGINE_PINS
from issue_559_c1_adapter import classify, LAUNCH, STAGE_VERIFY, manifest

def archive(entries):
    out=io.BytesIO()
    with tarfile.open(fileobj=out,mode="w:gz") as t:
        for path, data, kind in entries:
            x=tarfile.TarInfo(path)
            x.type=kind
            x.size=len(data)
            t.addfile(x,io.BytesIO(data))
    return out.getvalue()

def integrity(raw):
    return base64.b64encode(hashlib.sha512(raw).digest()).decode()

def h(x):
    return hashlib.sha256(x).hexdigest().encode()

class RuntimeTests(unittest.TestCase):
    def test_integrity_checked_before_tar(self):
        with self.assertRaises(ValueError): package_files("@prisma/debug","5.22.0","wrong",b"not archive")
    def test_package_identity_and_lock(self):
        raw=archive([("package/package.json",b'{"name":"@prisma/debug","version":"5.22.0"}',tarfile.REGTYPE)])
        self.assertEqual(list(package_files("@prisma/debug","5.22.0",integrity(raw),raw)),["node_modules/@prisma/debug/package.json"])
        with self.assertRaises(ValueError): package_files("@prisma/debug","different",integrity(raw),raw)
    def test_symlink_or_escape_rejected(self):
        for entry in [("package/../escape",b"x",tarfile.REGTYPE),("package/source",b"",tarfile.SYMTYPE)]:
            raw=archive([entry])
            with self.assertRaises(ValueError): package_files("@prisma/debug","5.22.0",integrity(raw),raw)
    def test_private_tar_regular_only(self):
        raw=private_tar({"stage/a":b"a","engines/schema-engine":b"x"})
        with tarfile.open(fileobj=io.BytesIO(raw)) as t:
            self.assertEqual(t.getmember("engines/schema-engine").mode,0o700)
            self.assertEqual(t.getmember("stage/a").mode,0o600)
            self.assertTrue(all(x.isfile() for x in t))
        with self.assertRaises(ValueError): private_tar({"../foreign":b"x"})
    def test_engine_two_checksums(self):
        raw=b"\x7fELFsynthetic"
        compressed=gzip.compress(raw)
        def fetch(url,limit):
            return h(compressed) if url.endswith(".gz.sha256") else h(raw) if url.endswith(".sha256") else compressed
        # Production immutable engine pins reject a synthetic artifact even
        # when its supplied synthetic checksums agree. Test isolated parser/
        # decompression behavior using a test-only monkeypatch, no input bypass.
        with self.assertRaises(ValueError): engine_file("schema-engine",fetch)
        with patch.dict(ENGINE_PINS,{"schema-engine":(h(compressed).decode(),len(compressed),h(raw).decode(),len(raw))}):
            self.assertEqual(engine_file("schema-engine",fetch)[0],raw)
            with self.assertRaises(ValueError): engine_file("schema-engine",lambda u,l: b"0"*64 if u.endswith(".sha256") else compressed)
        with self.assertRaises(ValueError): engine_file("unknown",fetch)

    def test_actual_publisher_checksum_shape(self):
        h1=b"35860a5c0fb2f79e7b38c40747c4d212318d97e1910ca528b133c802716de0b8"
        filename="libquery_engine.so.node"
        for raw in (h1,h1+b"  "+filename.encode()+b"\n",h1+b"  ./debian-openssl-3.0.x/"+filename.encode()+b"\n"):
            self.assertEqual(parse_engine_checksum(raw,filename),h1.decode())
        for raw in (h1+b"  foreign",h1+b"  ../"+filename.encode(),h1+b"  ./foreign/"+filename.encode(),h1+b"\n"+h1+b"\n"):
            with self.assertRaises(ValueError): parse_engine_checksum(raw,filename)

    def test_real_gnu_tar_and_node_stage_verifier(self):
        files={"schema.prisma":b"test","migrations/lock":b"test","migrations/v1/migration.sql":b"test"}
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve()
            subprocess.run(["tar","-xf","-","-C",str(root)],input=private_tar(files),check=True,
                           stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            spec=json.dumps({"root":str(root),"manifest":manifest(files)}).encode()
            def check():
                return subprocess.run(["node","-e",STAGE_VERIFY],input=spec,stdout=subprocess.PIPE,stderr=subprocess.PIPE).returncode
            self.assertEqual(check(),0)
            (root/"extra").mkdir()
            self.assertNotEqual(check(),0)
            (root/"extra").rmdir()
            (root/"migrations/v1/migration.sql").write_bytes(b"tampered")
            self.assertNotEqual(check(),0)
            (root/"migrations/v1/migration.sql").write_bytes(files["migrations/v1/migration.sql"])
            (root/"migrations/v1/migration.sql").unlink()
            (root/"migrations/v1/migration.sql").symlink_to(root/"schema.prisma")
            self.assertNotEqual(check(),0)

    def test_classifier_does_not_accept_arbitrary_failure(self):
        db="i559_empty_123456abcdef"
        r=classify(SimpleNamespace(stdout=b"Error: P3018\nDatabase error code: P0001\n",stderr=b"unrelated",returncode=1),db)
        self.assertEqual((r.prisma_code,r.sqlstate),( "P3018","P0001"))
        self.assertFalse(r.intentional_failure)
    def test_launcher_contains_no_inherited_environment(self):
        self.assertIn("Date.now()>=spec.deadline",LAUNCH)
        self.assertIn("env,cwd:spec.root",LAUNCH)
        self.assertNotIn("process.env",LAUNCH)

if __name__=="__main__": unittest.main()
