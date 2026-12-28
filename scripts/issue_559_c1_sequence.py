"""C1 sequence controller. No concrete database, Docker or subprocess adapter.

The adapter MUST be a separately reviewed trusted producer that creates a new
disposable isolated instance and independently supplies measured observations.
A synthetic adapter proves controller behavior only, not operational C1.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Protocol
from types import MappingProxyType

from issue_559_c1_boundary import pre_spawn, validate_observation, ExpectedTarget
from issue_559_c1_material import staged, verify_stage, require
from issue_559_c1_transition import check_install, check_noop, check_upgrade, check_failed_upgrade

STAGE_PHASE = {"install": "install", "noop": "install", "upgrade": "upgrade",
               "failed-upgrade": "failed-upgrade"}

@dataclass(frozen=True)
class DeployResult:
    exit_code: int
    prisma_code: str | None
    sqlstate: str | None
    intentional_failure: bool
    # Must be determined by the trusted adapter from the actual raw output.
    # No raw logs, passwords, or connection strings in this object.

class IsolatedAdapter(Protocol):
    def provision(self) -> ExpectedTarget: ...
    def verify_isolation(self, target: ExpectedTarget) -> None: ...
    def clock_ms(self) -> int: ...
    def observe(self, target: ExpectedTarget, *, control: bool = False) -> dict: ...
    def prepare_stage(self, target: ExpectedTarget, phase: str, stage, contents) -> None: ...
    def deploy(self, target: ExpectedTarget, phase: str, stage, contents, deadline_ms: int) -> DeployResult: ...
    def verify_install_reference(self, target: ExpectedTarget) -> None: ...
    def witness(self, target: ExpectedTarget) -> dict: ...
    def cleanup(self) -> None: ...
    def verify_cleanup(self) -> None: ...

def check_result(result, failed):
    require(type(result) is DeployResult and type(result.exit_code) is int
            and type(result.intentional_failure) is bool, "unexpected deploy result")
    if failed:
        require(result.exit_code != 0 and result.prisma_code == "P3018"
                and result.sqlstate == "P0001" and result.intentional_failure is True,
                "not the expected transaction failure")
    else:
        require(result.exit_code == 0 and result.prisma_code is None
                and result.sqlstate is None and result.intentional_failure is False,
                "unexpected deploy failure")

def run_sequence(root, adapter: IsolatedAdapter):
    completed = []
    target = None
    try:
        target = adapter.provision()
        require(type(target) is ExpectedTarget, "invalid provisioned target")
        target.validate()
        previous = None
        witness_before = None
        for phase, stage_phase in STAGE_PHASE.items():
            adapter.verify_isolation(target)
            with staged(root, stage_phase) as (stage, contents):
                adapter.prepare_stage(target, phase, stage, MappingProxyType(contents))
                verify_stage(stage, contents)
                control = adapter.observe(target, control=True)
                first = adapter.observe(target)
                last = adapter.observe(target)
                pre_spawn(target, phase, first, last, control,
                          previous["ledger"] if previous else None,
                          previous["catalogDigest"] if previous else None,
                          adapter.clock_ms())
                # Recheck the immutable stage immediately before the adapter.
                verify_stage(stage, contents)
                adapter.verify_isolation(target)
                pre_spawn(target, phase, first, last, control,
                          previous["ledger"] if previous else None,
                          previous["catalogDigest"] if previous else None,
                          adapter.clock_ms())
                try:
                    deadline = min(target.expires_ms, control["capturedMs"]+10001,
                                   first["capturedMs"]+10001, last["capturedMs"]+10001)
                    require(adapter.clock_ms() < deadline, "freshness expired before spawn")
                    result = adapter.deploy(target, phase, stage, MappingProxyType(contents), deadline)
                finally:
                    verify_stage(stage, contents)
                check_result(result, phase == "failed-upgrade")
                adapter.verify_isolation(target)
                after = adapter.observe(target)
                now = adapter.clock_ms()
                require(now < target.expires_ms and after["capturedMs"] > last["capturedMs"],
                        "post-deploy observation stale or lease expired")
                validate_observation(target, after, now)
                if phase == "install":
                    check_install(after["ledger"])
                    adapter.verify_install_reference(target)
                elif phase == "noop":
                    check_noop(previous["ledger"], after["ledger"])
                    require(previous["catalogDigest"] == after["catalogDigest"], "no-op changed catalog")
                    adapter.verify_install_reference(target)
                elif phase == "upgrade":
                    check_upgrade(previous["ledger"], after["ledger"])
                    require(previous["catalogDigest"] != after["catalogDigest"], "upgrade catalog unchanged")
                    witness_before = adapter.witness(target)
                    require(witness_before == {"value":"synthetic-original","rowCount":1,
                                               "rollbackTableExists":False}, "upgrade witness missing")
                else:
                    check_failed_upgrade(previous["ledger"], after["ledger"], witness_before,
                                         adapter.witness(target))
                    require(previous["catalogDigest"] == after["catalogDigest"],
                            "failed upgrade changed full catalog")
                previous = after
                completed.append(phase)
    finally:
        # Cleanup applies even if provision partially fails. Adapter must
        # remove only its own isolated instance and prove removal afterward.
        adapter.cleanup()
        adapter.verify_cleanup()
    return {"completed": tuple(completed), "cleanupChecked": True}
