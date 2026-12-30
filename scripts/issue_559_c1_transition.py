"""Pure comparisons for the C1 experiment (no evidence authentication).

A trusted isolated producer still has to query the actual database, verify the
target and capture provenance. This module cannot authorize an execution.
"""
from __future__ import annotations

from uuid import UUID
from datetime import datetime
import re

from issue_559_c1_material import BASELINE, UPGRADE, FAILED, SOURCES, require

NAMES = (BASELINE, UPGRADE, FAILED)
FIELDS = {"id", "name", "checksum", "started", "finished", "rolledBack", "steps", "logsSha256"}
DIGEST = re.compile(r"[0-9a-f]{64}")

def timestamp(value):
    require(isinstance(value, str), "missing migration time")
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        raise ValueError("invalid migration time") from None
    require(parsed.tzinfo is not None, "migration timestamp without offset")
    return parsed

def validate_ledger(rows, names, failed=False):
    require(type(rows) is list and len(rows) == len(names), "ledger row count")
    ids = set()
    prior_finish = None
    for i, (row, name) in enumerate(zip(rows, names)):
        require(type(row) is dict and set(row) == FIELDS, "unexpected ledger fields")
        require(row["name"] == name, "foreign, missing or mixed migration")
        require(row["checksum"] == SOURCES[f"migrations/{name}/migration.sql"][1], "wrong migration bytes")
        require(isinstance(row["id"], str), "invalid migration id")
        try:
            parsed_id = UUID(row["id"])
        except ValueError:
            raise ValueError("invalid migration id") from None
        require(parsed_id.int != 0 and parsed_id not in ids, "zero or duplicate migration id")
        ids.add(parsed_id)
        started = timestamp(row["started"])
        require(prior_finish is None or started >= prior_finish, "migration times out of order")
        require(row["rolledBack"] is None and type(row["steps"]) is int, "ledger marked or invalid steps")
        require(row["logsSha256"] is None or (isinstance(row["logsSha256"], str) and DIGEST.fullmatch(row["logsSha256"])),
                "unverified log digest format")
        if failed and i == len(names) - 1:
            require(row["finished"] is None and row["steps"] == 0, "failure ledger was finalized or applied")
        else:
            prior_finish = timestamp(row["finished"])
            require(row["steps"] == 1 and prior_finish >= started and row["logsSha256"] is None,
                    "successful migration not cleanly applied")

def check_install(after):
    validate_ledger(after, (BASELINE,))

def check_noop(before, after):
    validate_ledger(before, (BASELINE,))
    validate_ledger(after, (BASELINE,))
    require(before == after, "no-op changed the ledger")

def check_upgrade(before, after):
    validate_ledger(before, (BASELINE,))
    validate_ledger(after, (BASELINE, UPGRADE))
    require(before == after[:1], "upgrade changed earlier successful record")

def check_failed_upgrade(before, after, witness_before, witness_after):
    validate_ledger(before, NAMES[:2])
    validate_ledger(after, NAMES, failed=True)
    require(before == after[:2], "failed upgrade changed earlier successful records")
    # Negative control must verify both catalog rollback and row-content rollback.
    expected = {"value": "synthetic-original", "rowCount": 1, "rollbackTableExists": False}
    require(all(type(w) is dict and type(w.get("rowCount")) is int and
                type(w.get("rollbackTableExists")) is bool and w == expected
                for w in (witness_before, witness_after)), "rollback did not preserve data and catalog")
