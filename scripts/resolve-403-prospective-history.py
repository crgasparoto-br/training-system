"""Training #598: scoped, fail-closed prospective historical evidence intake.

Use only inside an independent verifier, after resolving remote PR identity.
This module does not fetch reviewer credentials, close a requirement, replace
history, or authorize GitHub actions. See integration.md.
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import UTC, datetime
from enum import Enum
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from typing import Protocol

REPOSITORY = "crgasparoto-br/training-system"
PR = 598
REQUIREMENT = "REQ-007/S-007"
RULE_ID = "training-403-539-to-598-req007-s007/v1"
CONTRACT_PATH = "docs/audit/github-native-contract.json"
HISTORICAL = {
    "pr": 539,
    "base_sha": "83fb8695eed0a7e74f506da01b9dfe2560cc11dc",
    "head_sha": "00c8776a0c0a4a56f15b9700c0e47f983fe49453",
    "integrated_sha": "2e040323c576d9d066d00c83b75cf3368c8ebee5",
}
SHA = re.compile("[a-f0-9]{40}")
DIGEST = re.compile("[a-f0-9]{64}")
TIMESTAMP = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z")


class State(str, Enum):
    UNAVAILABLE = "unavailable"
    NOT_RECOVERED = "not-recovered"
    RECOVERED = "recovered"
    CONFLICT = "conflict"


class Result(str, Enum):
    BLOCKED = "blocked"
    ORDINARY_HISTORICAL_RECONCILIATION = "ordinary-historical-reconciliation"
    ELIGIBLE_FOR_INDEPENDENT_REVIEW_ONLY = "eligible-for-independent-review-only"


@dataclass(frozen=True)
class Target:
    """Exact identity observed by the independent verifier on authenticated GitHub."""
    repository: str
    pr: int
    requirement: str
    base_sha: str
    head_sha: str
    preview_sha: str


@dataclass(frozen=True)
class OriginalObservation:
    """Verified original-authority lookup result; failures are UNAVAILABLE, never absence."""
    state: State
    observation_sha256: str


@dataclass(frozen=True)
class IndependentProof:
    """Return type of the verifier's authenticated receipt adapter, not candidate input.

    Adapter owns source eligibility, separation of context, report custody, and
    evidence authentication, including exact Git and CI association.
    """
    receipt_sha256: str
    report_bytes: bytes
    accepted_at: datetime


class IndependentSources(Protocol):
    """Use established, authenticated verifier adapters; never deserialize this interface."""
    def current_target(self) -> Target: ...
    def original_status(self) -> OriginalObservation: ...
    def exact_prospective_proof(self, target: Target) -> IndependentProof | None: ...


@dataclass(frozen=True)
class Decision:
    result: Result
    reason: str
    trusted_contract_blob: str | None = None
    original_observation_sha256: str | None = None
    independent_receipt_sha256: str | None = None
    report_sha256: str | None = None
    # This type has no findings, acceptance, or authorization fields.


def _utc(value: str) -> datetime:
    if not isinstance(value, str) or not TIMESTAMP.fullmatch(value):
        raise ValueError("expected UTC timestamp")
    return datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=UTC)


def _json(raw: bytes) -> dict:
    if not isinstance(raw, bytes) or not 1 <= len(raw) <= 1_000_000:
        raise ValueError("invalid object length")
    def no_duplicate_keys(items: list[tuple[str, object]]) -> dict:
        values: dict[str, object] = {}
        for key, value in items:
            if key in values:
                raise ValueError(f"duplicate key: {key}")
            values[key] = value
        return values
    parsed = json.loads(raw, object_pairs_hook=no_duplicate_keys)
    if not isinstance(parsed, dict):
        raise ValueError("expected JSON object")
    return parsed


def _git(git_dir: Path, *args: str) -> bytes:
    # No candidate config/env override of the object identity or replacement refs.
    env = {"PATH": os.defpath, "GIT_CONFIG_NOSYSTEM": "1",
           "GIT_CONFIG_GLOBAL": os.devnull, "GIT_OPTIONAL_LOCKS": "0",
           "GIT_NO_REPLACE_OBJECTS": "1", "GIT_NO_LAZY_FETCH": "1"}
    return subprocess.run(
        ["git", "--no-replace-objects", f"--git-dir={git_dir.resolve()}", *args],
        env=env, check=True, timeout=10, capture_output=True,
    ).stdout


def _object_bytes(git_dir: Path, oid: str, kind: str) -> bytes:
    if not SHA.fullmatch(oid):
        raise ValueError("invalid Git object identity")
    if _git(git_dir, "cat-file", "-t", oid) != f"{kind}\n".encode("ascii"):
        raise ValueError("unexpected Git object type")
    if int(_git(git_dir, "cat-file", "-s", oid)) > 1_000_000:
        raise ValueError("Git object too large")
    raw = _git(git_dir, "cat-file", kind, oid)
    computed = hashlib.sha1(f"{kind} {len(raw)}\0".encode("ascii") + raw).hexdigest()
    if oid != computed:
        raise ValueError("Git object hash mismatch")
    return raw


def _tree_entry(tree: bytes, name: bytes, mode: bytes) -> str:
    matches = []
    cursor = 0
    while cursor < len(tree):
        sep = tree.index(b"\0", cursor)
        entry_mode, entry_name = tree[cursor:sep].split(b" ", 1)
        if sep + 21 > len(tree):
            raise ValueError("truncated tree entry")
        if entry_name == name:
            matches.append((entry_mode, tree[sep + 1:sep + 21].hex()))
        cursor = sep + 21
    if len(matches) != 1 or matches[0][0] != mode:
        raise ValueError("unverified contract tree path or type")
    return matches[0][1]


def _read_policy(git_dir: Path, base: str) -> tuple[dict, str]:
    # Fixed path; this never reads a working tree, an arbitrary ref, or candidate HEAD.
    # Verify every object in the path back to the authenticated commit.
    commit = _object_bytes(git_dir, base, "commit")
    first_line = commit.split(b"\n", 1)[0]
    if not first_line.startswith(b"tree "):
        raise ValueError("base is missing its tree")
    oid = first_line[5:].decode("ascii")
    dirs_and_file = CONTRACT_PATH.encode("ascii").split(b"/")
    for folder in dirs_and_file[:-1]:
        oid = _tree_entry(_object_bytes(git_dir, oid, "tree"), folder, b"40000")
    blob = _tree_entry(_object_bytes(git_dir, oid, "tree"), dirs_and_file[-1], b"100644")
    return _json(_object_bytes(git_dir, blob, "blob")), blob


def _policy_effective(policy: dict, target: Target, when: datetime) -> tuple[datetime, str] | None:
    if (policy.get("schema_version") != 1 or policy.get("canonical") is not True
            or policy.get("repository") != REPOSITORY
            or policy.get("audit_mode") != "native-github"
            or policy.get("trusted_anchor") != "pull_request.base.sha"
            or policy.get("legacy_handoff_policy") != "not-required"
            or policy.get("required_check") != "Validate repository"
            or not isinstance(policy.get("audit_contract_version"), str)
            or not policy["audit_contract_version"].strip()
            or not all(policy.get(key) is True for key in (
                "github_native_identity", "exact_sha_evidence", "independent_review",
                "remote_ci_evidence"))):
        return None
    rules = policy.get("prospective_history_rules")
    if not isinstance(rules, dict) or not isinstance(rule := rules.get(RULE_ID), dict):
        return None
    if rule.get("state") != "active":
        return None
    effective = _utc(rule.get("effective_at"))
    candidate = rule.get("candidate")
    if not isinstance(candidate, dict) or set(candidate) != {"pr", "material_delta_sha256"}:
        return None
    material = candidate["material_delta_sha256"]
    if (rule.get("schema_version") != 1
            or rule.get("purpose") != "independent-prospective-evidence-only"
            or candidate["pr"] != target.pr
            or not isinstance(material, str) or not DIGEST.fullmatch(material)
            or rule.get("requirement") != REQUIREMENT
            or rule.get("historical") != HISTORICAL
            or effective > when):
        return None
    return effective, material


def target_fields(t: Target) -> dict:
    return {"repository": t.repository, "pr": t.pr, "requirement": t.requirement,
            "base_sha": t.base_sha, "head_sha": t.head_sha, "preview_sha": t.preview_sha}


def _target_valid(t: Target) -> bool:
    return (isinstance(t, Target) and (t.repository, t.pr, t.requirement)
            == (REPOSITORY, PR, REQUIREMENT)
            and len({t.base_sha, t.head_sha, t.preview_sha}) == 3
            and all(SHA.fullmatch(value) for value in (t.base_sha, t.head_sha, t.preview_sha)))


def _verify_preview(git_dir: Path, t: Target) -> bool:
    _object_bytes(git_dir, t.head_sha, "commit")
    preview = _object_bytes(git_dir, t.preview_sha, "commit")
    header = preview.split(b"\n\n", 1)[0]
    parents = [ln[7:].decode("ascii") for ln in header.splitlines() if ln.startswith(b"parent ")]
    return parents == [t.base_sha, t.head_sha]


def material_delta_sha256(git_dir: Path, target: Target) -> str:
    """Canonical complete Git delta (before/after mode and blob IDs, by path).

    Compare the trusted base with the exact merge preview, not two branch
    tips. An unrelated base advance leaves the delta unchanged; a changed
    path, prior blob, result blob or file mode changes the digest.
    """
    if not _target_valid(target) or not _verify_preview(git_dir, target):
        raise ValueError("invalid target or preview parents")
    _object_bytes(git_dir, target.base_sha, "commit")
    raw = _git(
        git_dir, "diff-tree", "--no-commit-id", "--no-renames", "--no-abbrev",
        "--no-ext-diff", "--no-textconv", "--ignore-submodules=none",
        "-r", "--raw", "-z", target.base_sha, target.preview_sha,
    )
    fields = raw.split(b"\0")
    if not raw or fields.pop() != b"" or not fields or len(fields) % 2:
        raise ValueError("missing or malformed delta")
    entries = {}
    for header, path in zip(fields[::2], fields[1::2], strict=True):
        if (not path or path in entries or not re.fullmatch(
                rb":[0-7]{6} [0-7]{6} [a-f0-9]{40} [a-f0-9]{40} [AMDT]", header)):
            raise ValueError("invalid Git delta entry")
        entries[path] = header
    canonical = b"training-prospective-material-v1\0" + b"".join(
        path + b"\0" + entries[path] + b"\0" for path in sorted(entries)
    )
    return hashlib.sha256(canonical).hexdigest()


def _review_report(proof: IndependentProof, t: Target, material: str,
                   since: datetime, when: datetime) -> str | None:
    if (not isinstance(proof, IndependentProof) or not DIGEST.fullmatch(proof.receipt_sha256)
            or not since <= proof.accepted_at <= when):
        return None
    report = _json(proof.report_bytes)
    permitted = {
        "schema_version", "rule_id", "record_kind", "target", "historical", "original_manifest",
        "historical_findings_status", "review_scope_result", "custody_sha256",
        "historical_git_proof_sha256", "historical_ci_proof_sha256",
        "requirement_evidence_sha256", "reviewed_at", "material_delta_sha256",
    }
    if (set(report) != permitted or report["schema_version"] != 1
            or report["rule_id"] != RULE_ID or report["record_kind"] != "prospective-not-original"
            or report["target"] != target_fields(t) or report["historical"] != HISTORICAL
            or report["material_delta_sha256"] != material
            or report["original_manifest"] != "not-recovered"
            or report["historical_findings_status"] != "unknown-not-assumed-empty"
            or report["review_scope_result"] != "sufficient-for-independent-review"
            or not since <= _utc(report["reviewed_at"]) <= proof.accepted_at
            or not all(isinstance(report[key], str) and DIGEST.fullmatch(report[key]) for key in (
                "custody_sha256", "historical_git_proof_sha256", "historical_ci_proof_sha256",
                "requirement_evidence_sha256"))):
        return None
    return hashlib.sha256(proof.report_bytes).hexdigest()


def _transition(on: OriginalObservation, blob: str) -> Decision | None:
    if not isinstance(on, OriginalObservation) or not DIGEST.fullmatch(on.observation_sha256):
        return Decision(Result.BLOCKED, "original-observation-unverifiable", blob)
    if on.state in (State.RECOVERED, State.CONFLICT):
        return Decision(Result.ORDINARY_HISTORICAL_RECONCILIATION,
                        "original-present-or-conflicting", blob, on.observation_sha256)
    if on.state is not State.NOT_RECOVERED:
        return Decision(Result.BLOCKED, "original-lookup-incomplete", blob, on.observation_sha256)
    return None


def resolve(git_dir: Path, sources: IndependentSources, *,
            now: datetime | None = None) -> Decision:
    """Resolve a prospective route, with no persistent approval between invocations."""
    blob = None
    try:
        now = now if now is not None else datetime.now(UTC)
        target = sources.current_target()
        if not _target_valid(target):
            return Decision(Result.BLOCKED, "scope-or-identity-mismatch")
        policy, blob = _read_policy(git_dir, target.base_sha)
        rule = _policy_effective(policy, target, now)
        if rule is None:
            return Decision(Result.BLOCKED, "no-effective-rule-on-exact-base", blob)
        since, material = rule
        if not _verify_preview(git_dir, target):
            return Decision(Result.BLOCKED, "preview-parents-mismatch", blob)
        if material_delta_sha256(git_dir, target) != material:
            return Decision(Result.BLOCKED, "material-delta-does-not-match-rule", blob)
        initial = sources.original_status()
        if stop := _transition(initial, blob):
            return stop
        proof = sources.exact_prospective_proof(target)
        digest = None if proof is None else _review_report(proof, target, material, since, now)
        if digest is None:
            return Decision(Result.BLOCKED, "proof-missing-or-mismatched", blob,
                            initial.observation_sha256)
        if sources.current_target() != target:
            return Decision(Result.BLOCKED, "target-changed", blob)
        last = sources.original_status()
        if stop := _transition(last, blob):
            return stop
        if last != initial:
            return Decision(Result.BLOCKED, "original-observation-changed", blob,
                            last.observation_sha256)
        return Decision(Result.ELIGIBLE_FOR_INDEPENDENT_REVIEW_ONLY,
                        "prospective-evidence-recorded-original-unknown",
                        blob, last.observation_sha256, proof.receipt_sha256, digest)
    except (OSError, TypeError, ValueError, AttributeError, KeyError, OverflowError, subprocess.SubprocessError):
        return Decision(Result.BLOCKED, "source-unavailable-or-malformed", blob)




def readiness(git_dir: Path, target: Target, *, now: datetime | None = None) -> dict:
    """Read-only base probe. CLI arguments are not authenticated identities."""
    checks = {"target": target_fields(target), "scope": "diagnostic-only",
              "contract_blob": None, "rule_visible": False,
              "review_eligibility_evaluated": False, "merge_authorized": False}
    try:
        if not _target_valid(target):
            return checks | {"reason": "scope-or-identity-mismatch"}
        policy, blob = _read_policy(git_dir, target.base_sha)
        checks["contract_blob"] = blob
        rule = _policy_effective(policy, target, now or datetime.now(UTC))
        if rule is None:
            return checks | {"reason": "no-effective-rule-on-exact-base"}
        if not _verify_preview(git_dir, target):
            return checks | {"reason": "preview-parents-mismatch"}
        material = material_delta_sha256(git_dir, target)
        if material != rule[1]:
            return checks | {"reason": "material-delta-does-not-match-rule"}
        return checks | {"rule_visible": True, "reason": "still-requires-independent-verifier",
                         "observed_material_delta_sha256": material}
    except (OSError, TypeError, ValueError, AttributeError, KeyError, OverflowError, subprocess.SubprocessError):
        return checks | {"reason": "source-unavailable-or-malformed"}


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description="Check only scoped policy readiness from exact Git objects.")
    parser.add_argument("--git-dir", required=True, type=Path)
    parser.add_argument("--base", required=True)
    parser.add_argument("--head", required=True)
    parser.add_argument("--preview", required=True)
    parser.add_argument("--fingerprint-only", action="store_true",
                        help="derive exact material delta; do not evaluate policy or proof")
    args = parser.parse_args()
    target = Target(REPOSITORY, PR, REQUIREMENT, args.base, args.head, args.preview)
    if args.fingerprint_only:
        try:
            value = material_delta_sha256(args.git_dir, target)
        except (OSError, TypeError, ValueError, subprocess.SubprocessError):
            parser.exit(2, "cannot derive material delta from supplied Git objects\n")
        print(json.dumps({"target": target_fields(target), "scope": "material-delta-only",
                          "material_delta_sha256": value, "merge_authorized": False}, sort_keys=True))
        raise SystemExit(0)
    result = readiness(args.git_dir, target)
    print(json.dumps(result, sort_keys=True))
    raise SystemExit(0 if result["rule_visible"] else 2)
