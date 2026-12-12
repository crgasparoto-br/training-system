"""Fresh functional tests for the prospective resolver, no GitHub or project CI."""
from __future__ import annotations

from dataclasses import replace
from datetime import UTC, datetime
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    "resolve_training_539", Path(__file__).with_name("resolve-403-prospective-history.py")
)
module = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = module
spec.loader.exec_module(module)
(CONTRACT_PATH, HISTORICAL, PR, REPOSITORY, REQUIREMENT, RULE_ID,
 Decision, IndependentProof, OriginalObservation, Result, State, Target,
 material_delta_sha256, resolve, target_fields) = tuple(getattr(module, name) for name in (
    "CONTRACT_PATH", "HISTORICAL", "PR", "REPOSITORY", "REQUIREMENT", "RULE_ID",
    "Decision", "IndependentProof", "OriginalObservation", "Result", "State", "Target",
    "material_delta_sha256", "resolve", "target_fields",
))


EXPECTED_MATERIAL = ""
WHEN = datetime(2027, 1, 2, 12, tzinfo=UTC)
RAW = {"schema_version": 1, "repository": REPOSITORY, "canonical": True,
       "audit_mode": "native-github", "legacy_handoff_policy": "not-required",
       "github_native_identity": True, "exact_sha_evidence": True,
       "independent_review": True, "remote_ci_evidence": True,
       "required_check": "Validate repository", "trusted_anchor": "pull_request.base.sha",
       "audit_contract_version": "2026-10-08.1"}
ABSENT = OriginalObservation(State.NOT_RECOVERED, "a" * 64)
RECOVERED = OriginalObservation(State.RECOVERED, "b" * 64)


def raw_report(target: Target) -> dict:
    return {"schema_version": 1, "rule_id": RULE_ID, "record_kind": "prospective-not-original",
            "target": target_fields(target), "historical": HISTORICAL,
            "material_delta_sha256": EXPECTED_MATERIAL,
            "original_manifest": "not-recovered",
            "historical_findings_status": "unknown-not-assumed-empty",
            "review_scope_result": "sufficient-for-independent-review",
            "custody_sha256": "4" * 64, "historical_git_proof_sha256": "5" * 64,
            "historical_ci_proof_sha256": "6" * 64, "requirement_evidence_sha256": "7" * 64,
            "reviewed_at": "2027-01-02T11:58:00Z"}


def proof(subject: Target, **fields: object) -> IndependentProof:
    return IndependentProof("c" * 64, json.dumps(raw_report(subject) | fields).encode(), WHEN)


class Sources:
    def __init__(self, target: Target, *, originals=None, proof_supplier=proof,
                 end_target: Target | None = None):
        self.target = target
        self.originals = iter(originals if originals is not None else [ABSENT, ABSENT])
        self.supplier = proof_supplier
        self.end_target = end_target or target
        self.count = 0
        self.proof_calls = 0

    def current_target(self):
        self.count += 1
        return self.target if self.count == 1 else self.end_target

    def original_status(self):
        return next(self.originals)

    def exact_prospective_proof(self, target):
        self.proof_calls += 1
        return self.supplier(target)


class ResolverTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.repo = Path(cls.temp.name)
        cls.git_dir = cls.repo / ".git"
        cls.git("init", "-q", "-b", "trusted")
        cls.git("config", "user.name", "Functional test")
        cls.git("config", "user.email", "tests@example.invalid")
        # The material updates an existing blob, so both sides of the digest
        # can be tested independently.
        (cls.repo / "candidate.txt").write_text("baseline material\n")
        cls.git("add", "candidate.txt")
        cls.original_base = cls.commit_policy(RAW, "Immutable current contract")
        cls.git("switch", "-qc", "candidate")
        (cls.repo / "candidate.txt").write_text("material\n")
        cls.git("add", "candidate.txt")
        cls.git("commit", "-qm", "Target material")
        cls.head = cls.git("rev-parse", "HEAD")
        global EXPECTED_MATERIAL
        EXPECTED_MATERIAL = material_delta_sha256(cls.git_dir, cls.target_for(cls.original_base, cls.head))
        cls.git("switch", "-q", "trusted")
        active_rule = {"schema_version": 1, "state": "active",
                       "purpose": "independent-prospective-evidence-only",
                       "effective_at": "2027-01-02T11:00:00Z",
                       "candidate": {"pr": PR, "material_delta_sha256": EXPECTED_MATERIAL},
                       "requirement": REQUIREMENT, "historical": HISTORICAL}
        cls.policy = RAW | {"audit_contract_version": "TEST-2",
                            "prospective_history_rules": {RULE_ID: active_rule}}
        cls.base = cls.commit_policy(cls.policy, "Trusted adoption only")
        cls.target = cls.target_for(cls.base, cls.head)

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    @classmethod
    def git(cls, *args):
        return subprocess.run(["git", "-C", str(cls.repo), *args], capture_output=True,
                              check=True, text=True).stdout.strip()

    @classmethod
    def commit_policy(cls, policy, message):
        file = cls.repo / CONTRACT_PATH
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(json.dumps(policy))
        cls.git("add", CONTRACT_PATH)
        cls.git("commit", "-qm", message)
        return cls.git("rev-parse", "HEAD")

    @classmethod
    def preview(cls, base, head):
        tree = cls.git("merge-tree", "--write-tree", base, head)
        return cls.git("commit-tree", tree, "-p", base, "-p", head, "-m", "synthetic preview")

    @classmethod
    def target_for(cls, base, head):
        return Target(REPOSITORY, PR, REQUIREMENT, base, head, cls.preview(base, head))

    def run_case(self, source) -> Decision:
        return resolve(self.git_dir, source, now=WHEN)

    def test_real_git_objects_and_exact_verified_report_are_review_only(self):
        decision = self.run_case(Sources(self.target))
        self.assertEqual(decision.result, Result.ELIGIBLE_FOR_INDEPENDENT_REVIEW_ONLY)
        self.assertEqual(decision.trusted_contract_blob,
                         self.git("rev-parse", f"{self.base}:{CONTRACT_PATH}"))
        self.assertEqual(decision.original_observation_sha256, ABSENT.observation_sha256)
        self.assertNotIn("previous_findings", decision.__dataclass_fields__)
        self.assertNotIn("merge_authorized", decision.__dataclass_fields__)

    def test_rule_in_candidate_but_not_in_base_does_not_apply(self):
        candidate_with_policy = self.base
        target = self.target_for(self.original_base, candidate_with_policy)
        source = Sources(target)
        self.assertEqual(self.run_case(source).reason, "no-effective-rule-on-exact-base")
        self.assertEqual(source.proof_calls, 0)

    def test_rule_is_not_vigente_before_activation(self):
        before = datetime(2027, 1, 2, 10, 59, 59, tzinfo=UTC)
        self.assertEqual(resolve(self.git_dir, Sources(self.target), now=before).reason,
                         "no-effective-rule-on-exact-base")

    def test_additional_repository_issue_or_requirement_is_out_of_scope(self):
        for overrides in ({"repository": "crgasparoto-br/garmin-mcp"}, {"pr": 600},
                          {"requirement": "REQ-008/S-008"}):
            with self.subTest(overrides=overrides):
                self.assertEqual(self.run_case(Sources(replace(self.target, **overrides))).reason,
                                 "scope-or-identity-mismatch")

    def test_substantive_delta_drift_is_rejected_even_with_valid_preview(self):
        self.git("switch", "-q", "--detach", self.base)
        (self.repo / "candidate.txt").write_text("different material\n")
        self.git("add", "candidate.txt")
        self.git("commit", "-qm", "Material drift")
        target = self.target_for(self.base, self.git("rev-parse", "HEAD"))
        source = Sources(target)
        self.assertEqual(self.run_case(source).reason, "material-delta-does-not-match-rule")
        self.assertEqual(source.proof_calls, 0)

    def raw_delta(self, target: Target) -> list[str]:
        header, path = self.git(
            "diff-tree", "--no-commit-id", "--no-abbrev", "-r", "--raw",
            target.base_sha, target.preview_sha,
        ).split("\t")
        self.assertEqual(path, "candidate.txt")
        return header.removeprefix(":").split()

    def test_only_the_before_blob_drifts_and_blocks(self):
        self.git("switch", "-q", "--detach", self.base)
        (self.repo / "candidate.txt").write_text("different baseline material\n")
        self.git("add", "candidate.txt")
        self.git("commit", "-qm", "Different prior blob")
        changed_base = self.git("rev-parse", "HEAD")
        (self.repo / "candidate.txt").write_text("material\n")
        self.git("add", "candidate.txt")
        self.git("commit", "-qm", "Same final blob")
        target = self.target_for(changed_base, self.git("rev-parse", "HEAD"))
        expected, actual = self.raw_delta(self.target), self.raw_delta(target)
        self.assertNotEqual(expected[2], actual[2])
        self.assertEqual(expected[:2] + expected[3:], actual[:2] + actual[3:])
        source = Sources(target)
        self.assertEqual(self.run_case(source).reason, "material-delta-does-not-match-rule")
        self.assertEqual(source.proof_calls, 0)

    def test_only_the_after_mode_drifts_and_blocks(self):
        self.git("switch", "-q", "--detach", self.head)
        self.git("update-index", "--chmod=+x", "candidate.txt")
        self.git("commit", "-qm", "Mode change without new bytes")
        # Replace the synthetic worktree mode to match the staged index.
        self.git("reset", "--hard", "HEAD")
        target = self.target_for(self.base, self.git("rev-parse", "HEAD"))
        expected, actual = self.raw_delta(self.target), self.raw_delta(target)
        self.assertEqual((expected[1], actual[1]), ("100644", "100755"))
        self.assertEqual(expected[:1] + expected[2:], actual[:1] + actual[2:])
        source = Sources(target)
        self.assertEqual(self.run_case(source).reason, "material-delta-does-not-match-rule")
        self.assertEqual(source.proof_calls, 0)

    def test_only_the_preview_identity_drifts_and_requires_new_exact_proof(self):
        alternate = self.git(
            "commit-tree", self.git("rev-parse", f"{self.target.preview_sha}^{{tree}}"),
            "-p", self.base, "-p", self.head, "-m", "Different preview identity",
        )
        target = replace(self.target, preview_sha=alternate)
        self.assertNotEqual(target.preview_sha, self.target.preview_sha)
        self.assertEqual(material_delta_sha256(self.git_dir, target), EXPECTED_MATERIAL)
        stale_proof = Sources(target, proof_supplier=lambda _: proof(self.target))
        self.assertEqual(self.run_case(stale_proof).reason, "proof-missing-or-mismatched")
        self.assertEqual(self.run_case(Sources(target)).result,
                         Result.ELIGIBLE_FOR_INDEPENDENT_REVIEW_ONLY)

    def test_base_advance_preserves_scoped_delta_but_requires_fresh_exact_proof(self):
        self.git("switch", "-q", "--detach", self.base)
        (self.repo / "upstream.txt").write_text("unrelated base change\n")
        self.git("add", "upstream.txt")
        self.git("commit", "-qm", "Unrelated base advance")
        new_base = self.git("rev-parse", "HEAD")
        (self.repo / "candidate.txt").write_text("material\n")
        self.git("add", "candidate.txt")
        self.git("commit", "-qm", "Same candidate delta on new base")
        new_target = self.target_for(new_base, self.git("rev-parse", "HEAD"))
        self.assertEqual(material_delta_sha256(self.git_dir, new_target), EXPECTED_MATERIAL)
        stale_proof = Sources(new_target, proof_supplier=lambda _: proof(self.target))
        self.assertEqual(self.run_case(stale_proof).reason, "proof-missing-or-mismatched")
        self.assertEqual(self.run_case(Sources(new_target)).result,
                         Result.ELIGIBLE_FOR_INDEPENDENT_REVIEW_ONLY)

    def test_preview_with_reversed_parents_is_rejected(self):
        target = replace(self.target, preview_sha=self.preview(self.head, self.base))
        self.assertEqual(self.run_case(Sources(target)).reason, "preview-parents-mismatch")

    def test_ref_instead_of_exact_base_is_rejected(self):
        source = Sources(replace(self.target, base_sha="trusted"))
        self.assertEqual(self.run_case(source).reason, "scope-or-identity-mismatch")

    def test_original_exists_before_proof_no_prospective_branch(self):
        source = Sources(self.target, originals=[RECOVERED])
        self.assertEqual(self.run_case(source).result, Result.ORDINARY_HISTORICAL_RECONCILIATION)
        self.assertEqual(source.proof_calls, 0)

    def test_original_appears_after_receipt_suspends_route(self):
        source = Sources(self.target, originals=[ABSENT, RECOVERED])
        self.assertEqual(self.run_case(source).result, Result.ORDINARY_HISTORICAL_RECONCILIATION)
        self.assertEqual(source.proof_calls, 1)

    def test_original_found_on_later_invocation_supersedes_previous_eligibility(self):
        first = self.run_case(Sources(self.target))
        later = self.run_case(Sources(self.target, originals=[RECOVERED]))
        self.assertEqual(first.result, Result.ELIGIBLE_FOR_INDEPENDENT_REVIEW_ONLY)
        self.assertEqual(later.result, Result.ORDINARY_HISTORICAL_RECONCILIATION)

    def test_unavailable_is_not_absence(self):
        source = Sources(self.target, originals=[OriginalObservation(State.UNAVAILABLE, "a" * 64)])
        self.assertEqual(self.run_case(source).reason, "original-lookup-incomplete")
        self.assertEqual(source.proof_calls, 0)

    def test_changed_absence_observation_must_be_frozen_again(self):
        source = Sources(self.target, originals=[ABSENT, replace(ABSENT, observation_sha256="d" * 64)])
        self.assertEqual(self.run_case(source).reason, "original-observation-changed")

    def test_untrusted_dict_is_not_an_independent_proof(self):
        source = Sources(self.target, proof_supplier=raw_report)
        self.assertEqual(self.run_case(source).reason, "proof-missing-or-mismatched")

    def test_fabricated_original_or_findings_list_is_not_accepted(self):
        for overrides in ({"previous_findings": []}, {"original_manifest": "verified"},
                          {"historical_findings_status": "none"},
                          {"review_scope_result": "uncertain"}):
            with self.subTest(overrides=overrides):
                source = Sources(self.target, proof_supplier=lambda t: proof(t, **overrides))
                self.assertEqual(self.run_case(source).reason, "proof-missing-or-mismatched")

    def test_wrong_custody_or_target_binding_is_not_accepted(self):
        for overrides in ({"custody_sha256": ""}, {"historical_ci_proof_sha256": "0"},
                          {"historical": {"pr": 540}},
                          {"target": target_fields(replace(self.target, head_sha="0" * 40))},
                          {"reviewed_at": "2027-01-01T11:58:00Z"}):
            with self.subTest(overrides=overrides):
                source = Sources(self.target, proof_supplier=lambda t: proof(t, **overrides))
                self.assertEqual(self.run_case(source).reason, "proof-missing-or-mismatched")

    def test_target_changed_after_receipt_is_not_accepted(self):
        source = Sources(self.target, end_target=replace(self.target, base_sha="0" * 40))
        self.assertEqual(self.run_case(source).reason, "target-changed")

    def test_git_unavailable_is_not_eligibility(self):
        self.assertEqual(resolve(self.repo / "unknown", Sources(self.target), now=WHEN).reason,
                         "source-unavailable-or-malformed")


if __name__ == "__main__":
    unittest.main()
