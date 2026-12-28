"""Prepare and verify C1 experiment material. No database access or Prisma spawn.

This module is deliberately not an operational selector. Only a future separately
verified disposable producer may consume the staged schema and migration files.
"""
from __future__ import annotations

import hashlib
import os
from pathlib import Path
import stat
import subprocess
import tempfile
from contextlib import contextmanager

FROZEN = "9f19a957da2f4be0f6e72251837c27624c669614"
CANONICAL = "apps/api/prisma/migrations"
SCHEMA = "apps/api/prisma/schema.prisma"
LOCK = f"{CANONICAL}/migration_lock.toml"
LINEAGE = "apps/api/prisma/lineages/issue-559-empty-v1"
BASELINE = "20261223010000_issue_559_empty_install_v4"
UPGRADE = "20261228083000_issue_559_c1_upgrade"
FAILED = "20261228083100_issue_559_c1_failed_upgrade"
PHASES = {"install": (BASELINE,), "upgrade": (BASELINE, UPGRADE),
          "failed-upgrade": (BASELINE, UPGRADE, FAILED)}
# Exact frozen sources, not a new interpretation of legacy migrations.
SOURCES = {
    "schema.prisma": (SCHEMA, "3d8fcafca333d739dc2e22bcc51f6d9fc4606f115403bce9344eeb314ea379f7"),
    "migrations/migration_lock.toml": (LOCK, "693566b52c49db47a2b0901d12400aa3d710d13a49f4a2a154b80c0505ed737c"),
    f"migrations/{BASELINE}/migration.sql": (
        f"scripts/fixtures/issue-559/migrations/{BASELINE}/migration.sql",
        "b6a3e1ae1d81191a58c85589bdf11f41695d42059fae707f17fba32c028c8739"),
    f"migrations/{UPGRADE}/migration.sql": (
        f"{LINEAGE}/{UPGRADE}/migration.sql",
        "074dc5cd69edec56af86522f39b035f106df569f1870c909ca322fa4942a288f"),
    f"migrations/{FAILED}/migration.sql": (
        f"{LINEAGE}/{FAILED}/migration.sql",
        "8e24d8984656acae52ed3793033bab06450779c78d29da9531ff93848e7b317a"),
}

def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)

def plain_file(root: Path, name: str) -> bytes:
    path = root
    parts = Path(name).parts
    require(bool(parts) and not Path(name).is_absolute() and ".." not in parts, "unsafe relative path")
    for part in parts:
        path = path / part
        require(not path.is_symlink(), "symbolic links prohibited")
    require(path.resolve().is_relative_to(root.resolve()) and path.is_file(), "not a contained regular file")
    require(stat.S_ISREG(path.lstat().st_mode), "not a regular file")
    return path.read_bytes()

def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *args], stderr=subprocess.DEVNULL)

def check_canonical(root: Path) -> None:
    # Verify the actual checkout, including untracked additions, not just Git status.
    require(git(root, "rev-parse", f"{FROZEN}:{CANONICAL}").strip() ==
            b"c8c31fb5baad1c89a9aeeac97118e645b4359d4b", "unexpected frozen tree")
    expected = set()
    listed = git(root, "ls-tree", "-rz", FROZEN, "--", CANONICAL, SCHEMA,
                 "apps/api/package.json", "pnpm-lock.yaml")
    for entry in listed.split(b"\0"):
        if not entry:
            continue
        meta, raw_name = entry.split(b"\t", 1)
        mode, kind, oid = meta.split()
        name = raw_name.decode()
        require(mode == b"100644" and kind == b"blob", "unexpected canonical object")
        data = plain_file(root, name)
        actual_oid = hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()
        require(actual_oid.encode() == oid, "canonical byte drift")
        if name.startswith(CANONICAL + "/"):
            expected.add(name)
    actual = set()
    for path in (root / CANONICAL).rglob("*"):
        require(not path.is_symlink(), "canonical symbolic link")
        if path.is_file():
            actual.add(path.relative_to(root).as_posix())
        else:
            require(path.is_dir(), "unexpected canonical entry")
    require(actual == expected and len({Path(name).parts[4] for name in expected if name.endswith("/migration.sql")}) == 191,
            "canonical migration inventory drift")

def material(root: Path, phase: str) -> dict[str, bytes]:
    require(phase in PHASES, "unknown phase")
    check_canonical(root)
    files = ["schema.prisma", "migrations/migration_lock.toml"]
    files += [f"migrations/{name}/migration.sql" for name in PHASES[phase]]
    result = {}
    for name in files:
        source, digest = SOURCES[name]
        data = plain_file(root, source)
        require(hashlib.sha256(data).hexdigest() == digest, "source digest mismatch")
        result[name] = data
    return result

def verify_stage(stage: Path, expected: dict[str, bytes]) -> None:
    require(stage.is_dir() and not stage.is_symlink(), "unsafe stage root")
    require(stage.stat().st_uid == os.getuid() and stage.stat().st_mode & 0o077 == 0, "stage is not private")
    actual = set()
    directories = set()
    for path in stage.rglob("*"):
        require(not path.is_symlink(), "stage symbolic link")
        name = path.relative_to(stage).as_posix()
        require(not path.name.startswith(".env"), "unexpected dotenv")
        if path.is_dir():
            directories.add(name)
        else:
            require(path.is_file(), "unexpected stage entry")
            actual.add(name)
    expected_dirs = {parent.as_posix() for name in expected for parent in Path(name).parents if parent != Path(".")}
    require(actual == set(expected) and directories == expected_dirs, "stage inventory mismatch")
    for name, data in expected.items():
        require(plain_file(stage, name) == data, "stage byte mismatch")

@contextmanager
def frozen_material(producer: Path):
    """Data-only checkout at the exact frozen cut. Never execute its code.

    Protected main deliberately does not contain the develop cut's schema.
    The sole experimental baseline/upgrades are copied by exact bytes from
    the reviewed producer, outside the canonical historical migration tree.
    """
    producer=producer.resolve()
    with tempfile.TemporaryDirectory(prefix="issue559-c1-cut-") as tmp:
        root=Path(tmp)/"cut"
        require(git(producer,"rev-parse",FROZEN+"^{commit}").strip().decode()==FROZEN,
                "frozen cut unavailable")
        command=["git","-C",str(producer),"-c","core.hooksPath=/dev/null","worktree"]
        subprocess.run([*command,"add","--detach",str(root),FROZEN],
                       check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        try:
            require(git(root,"rev-parse","HEAD").strip().decode()==FROZEN,"frozen cut identity")
            check_canonical(root)
            for name,(source,digest) in SOURCES.items():
                if source in (SCHEMA,LOCK):
                    continue
                data=plain_file(producer,source)
                require(hashlib.sha256(data).hexdigest()==digest,"producer migration drift")
                dest=root/source
                current=root
                for part in Path(source).parts[:-1]:
                    current=current/part
                    require(not current.is_symlink() and (not current.exists() or current.is_dir()),"unsafe fixture parent")
                    current.mkdir(exist_ok=True)
                require(dest.resolve().is_relative_to(root.resolve()) and not dest.exists()
                        and not dest.is_symlink(),"fixture path already exists or escapes")
                dest.write_bytes(data)
            yield root
            check_canonical(root)
        finally:
            subprocess.run([*command,"remove","--force",str(root)],check=True,
                           stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)

@contextmanager
def staged(root: Path, phase: str):
    contents = material(root, phase)
    with tempfile.TemporaryDirectory(prefix="issue559-c1-") as directory:
        stage = Path(directory)
        for name, data in contents.items():
            dest = stage / name
            dest.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
            dest.write_bytes(data)
            dest.chmod(0o600)
        verify_stage(stage, contents)
        yield stage, contents
        verify_stage(stage, contents)

if __name__ == "__main__":
    root = Path(__file__).resolve().parent.parent
    with frozen_material(root) as source:
        for phase in PHASES:
            with staged(source, phase) as (path, contents):
                print(f"C1 material-only phase={phase} files={len(contents)} verified")
    print("No database or Prisma subprocess executed; C1 operational evidence pending.")
