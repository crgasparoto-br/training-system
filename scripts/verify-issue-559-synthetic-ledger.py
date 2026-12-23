"""Strict synthetic fixture ledger proof; no database access or logging."""
import json
import datetime
import re
import uuid
import sys
from pathlib import Path

def rows(path):
    result = [json.loads(line) for line in Path(path).read_bytes().splitlines()]
    if any(not isinstance(row, dict) or set(row) != {'id','name','checksum','started','finished','rolledBack','steps','logsSha256'} for row in result):
        raise ValueError("ledger shape")
    if len({r['id'] for r in result}) != len(result):
        raise ValueError("duplicate id")
    return result

def times_valid(row, successful):
    try:
        start = datetime.datetime.fromisoformat(row['started'])
        if not start.tzinfo or not uuid.UUID(row['id']).int:
            return False
        if not successful:
            return row['finished'] is None
        finish = datetime.datetime.fromisoformat(row['finished'])
        return finish.tzinfo is not None and finish >= start
    except (ValueError, TypeError, AttributeError):
        return False

def bound(row, name, checksum, successful):
    log = row['logsSha256']
    return (row['name'] == name and row['checksum'] == checksum and
            times_valid(row, successful) and row['rolledBack'] is None and
            (log is None or isinstance(log, str) and bool(re.fullmatch(r'[a-f0-9]{64}', log))) and
            type(row['steps']) is int and row['steps'] == int(successful))

def verify_upgrade(before, after, base_name, base_sha, next_name, next_sha):
    return (len(before) == 1 and len(after) == 2 and before[0] == after[0] and
            bound(before[0], base_name, base_sha, True) and
            bound(after[1], next_name, next_sha, True))

def verify_rollback(failed, name, checksum):
    return len(failed) == 1 and bound(failed[0], name, checksum, False)

def main(args):
    try:
        if len(args) == 7 and args[0] == 'upgrade':
            ok = verify_upgrade(rows(args[1]), rows(args[2]), *args[3:])
        elif len(args) == 4 and args[0] == 'rollback':
            ok = verify_rollback(rows(args[1]), *args[2:])
        else:
            ok = False
        return 0 if ok else 72
    except (OSError, ValueError, TypeError, KeyError):
        return 72

if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
