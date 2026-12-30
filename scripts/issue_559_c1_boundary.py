"""Fail-closed C1 pre-spawn observation comparison (no DB or process access).

A separate authenticated, isolated producer must establish the expected identity,
provision the database and take the observations. This is not that producer,
a lease issuer, or proof that the supplied observations came from PostgreSQL.
"""
from __future__ import annotations

from dataclasses import dataclass
import re

from issue_559_c1_material import BASELINE, UPGRADE, require
from issue_559_c1_transition import validate_ledger

TAG = re.compile(r"[0-9a-f]{12}")
OID = re.compile(r"[1-9][0-9]{0,9}")
CLUSTER = re.compile(r"[1-9][0-9]{10,24}")
DIGEST = re.compile(r"[0-9a-f]{64}")
STATES = {"install": (), "noop": (BASELINE,), "upgrade": (BASELINE,),
          "failed-upgrade": (BASELINE, UPGRADE)}
FIELDS = {"cluster", "database", "owner", "databaseOid", "ownerOid",
          "sessionOwner", "version", "serverAddress", "serverPort",
          "snapshot", "readOnly", "roleFlags", "memberships", "otherSessions",
          "catalogDigest", "ledger", "capturedMs", "postmasterStart"}
FLAGS = {"superuser", "createdb", "createrole", "replication", "bypassrls"}

def pattern(regex, value):
    return isinstance(value, str) and regex.fullmatch(value) is not None

def positive_int(value):
    return type(value) is int and value > 0

@dataclass(frozen=True)
class ExpectedTarget:
    """Identity captured by the future trusted producer at fresh provisioning."""
    tag: str
    cluster: str
    database_oid: str
    owner_oid: str
    control_oid: str
    postmaster_start: str
    expires_ms: int

    def validate(self):
        require(pattern(TAG, self.tag) and pattern(CLUSTER, self.cluster),
                "invalid target identity")
        require(all(pattern(OID, x) and int(x) <= 4294967295 for x in
                    (self.database_oid, self.owner_oid, self.control_oid)),
                "invalid target oid")
        require(self.database_oid != self.control_oid, "target/control alias")
        require(isinstance(self.postmaster_start, str) and self.postmaster_start,
                "missing cluster start")
        require(positive_int(self.expires_ms), "invalid expiry")

def validate_observation(target, obs, now, *, control=False):
    require(type(obs) is dict and set(obs) == FIELDS, "unknown observation")
    require(obs["cluster"] == target.cluster and
            obs["postmasterStart"] == target.postmaster_start, "cluster changed")
    require(obs["database"] == ("i559_control_" if control else "i559_empty_") + target.tag
            and obs["databaseOid"] == (target.control_oid if control else target.database_oid)
            and obs["owner"] == obs["sessionOwner"] == "i559_owner_" + target.tag
            and obs["ownerOid"] == target.owner_oid, "target identity mismatch")
    require(obs["version"] == 160016 and type(obs["version"]) is int and
            obs["serverAddress"] == "127.0.0.1" and type(obs["serverPort"]) is int and obs["serverPort"] == 5432,
            "unexpected server")
    require(obs["snapshot"] == "repeatable read" and obs["readOnly"] is True,
            "not read-only repeatable read")
    flags = obs["roleFlags"]
    require(type(flags) is dict and set(flags) == FLAGS and
            all(value is False for value in flags.values()), "elevated or unknown owner")
    require(type(obs["memberships"]) is list and not obs["memberships"],
            "owner membership")
    require(type(obs["otherSessions"]) is int and obs["otherSessions"] == 0,
            "concurrent session")
    require(pattern(DIGEST, obs["catalogDigest"]), "catalog digest missing")
    captured = obs["capturedMs"]
    require(positive_int(captured) and 0 <= now - captured <= 10000,
            "stale or future observation")

def pre_spawn(target, phase, first, last, control, prior_ledger, prior_catalog, now):
    """Reject any identity/ledger/catalog drift before a caller may spawn Prisma.

    The two target observations must independently attest the same state.
    The trusted caller must separately prove container/namespace isolation,
    quiescence, authenticated catalog construction and actual exclusive access.
    This comparison cannot create that trust or eliminate TOCTOU by itself.
    """
    target.validate()
    require(phase in STATES and positive_int(now) and now < target.expires_ms,
            "unknown phase or expired lease")
    validate_observation(target, first, now)
    validate_observation(target, last, now)
    validate_observation(target, control, now, control=True)
    require(first["capturedMs"] < last["capturedMs"] and
            all(first[key] == last[key] for key in FIELDS - {"capturedMs"}),
            "pre-spawn observation changed")
    require(control["ledger"] is None, "control ledger exists")
    if phase == "install":
        require(prior_ledger is None and prior_catalog is None and
                first["ledger"] is None, "initial target is not new")
        require(first["catalogDigest"] == control["catalogDigest"],
                "initial catalog differs from empty control")
    else:
        validate_ledger(prior_ledger, STATES[phase])
        validate_ledger(first["ledger"], STATES[phase])
        require(first["ledger"] == prior_ledger, "prior ledger changed")
        require(pattern(DIGEST, prior_catalog) and
                first["catalogDigest"] == prior_catalog, "prior catalog changed")
    # Deliberately return no execution token or connection string.
    return None
