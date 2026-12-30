"""Synthetic C1 checker entrypoint. The official Skill runs this only in isolation.

No real DB, Docker producer, network acquisition, GitHub API or operational C1.
A rejected case must raise the production checker's ValueError, never a fallback.
"""
from __future__ import annotations
import base64
import gzip
import hashlib
import json
import math
from pathlib import Path
import sys
import tempfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent / "product"))
from issue_559_c1_runtime import parse_engine_checksum, package_files
from issue_559_c1_observations import parse_json, census_digest, assemble
from issue_559_c1_collect import context, verify_authority, verify_merge, verify_event, one, run_subject
from issue_559_c1_docker_boundary import verify_container, verify_mountinfo, backend
from issue_559_c1_registry import verify_node_config, verify_chain
from issue_559_c1_boundary import ExpectedTarget, pre_spawn
from issue_559_c1_transition import check_install, check_noop, check_upgrade, check_failed_upgrade
from issue_559_c1_material import verify_stage


def decode(text):
    return base64.b64decode(text, validate=True)


def stage(args):
    expected, updates = args
    with tempfile.TemporaryDirectory(prefix="c1-stage-") as tmp:
        root = Path(tmp)
        for name, raw in (expected | updates).items():
            dest = root / name
            if not dest.resolve().is_relative_to(root) or not isinstance(raw, str):
                raise RuntimeError("invalid synthetic stage fixture")
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(raw.encode())
        return verify_stage(root, {name: raw.encode() for name, raw in expected.items()})


def registry(args):
    blobs = args[0]
    routes = {
        "manifests/sha256:8f693eaa7e0a8e71560c9a82b55fd54c2ae920a2ba5d2cde28bac7d1c01c9ba5":
            ("index", "application/vnd.oci.image.index.v1+json", 6410),
        "manifests/sha256:cacf10e99285cbbc891452e31249c1b5ec3ba225f40028fae946b75aeaf1b66a":
            ("manifest", "application/vnd.oci.image.manifest.v1+json", 2493),
        "blobs/sha256:33ed5ef90e835c40007b658b2d7cb1354b282bffcb53feceb305e9feff1d98e1":
            ("config", "application/octet-stream", 6749),
    }
    def read(path, accept, size):
        if path not in routes or routes[path][1:] != (accept, size):
            raise RuntimeError("checker changed exact synthetic read request")
        return decode(blobs[routes[path][0]])
    return verify_chain("node", read)


def evaluate(case):
    rule, args = case["rule"], case["args"]
    direct = {"context": context, "authority": verify_authority, "merge": verify_merge,
              "event": verify_event, "one": one, "container": verify_container,
              "mountinfo": verify_mountinfo, "nodeconfig": verify_node_config,
              "backend": backend, "census": census_digest, "assemble": assemble}
    if rule in direct:
        return direct[rule](*args)
    if rule == "checksum":
        return parse_engine_checksum(decode(args[0]), args[1])
    if rule == "json":
        return parse_json(decode(args[0]))
    if rule == "run_subject":
        return run_subject(*args[:4], current=args[4])
    if rule == "pre_spawn":
        return pre_spawn(ExpectedTarget(**args[0]), *args[1:])
    if rule == "transition":
        check = {"install": check_install, "noop": check_noop, "upgrade": check_upgrade,
                 "failed-upgrade": check_failed_upgrade}[args[0]]
        return check(*args[1:])
    if rule == "package":
        return package_files(*args[:3], decode(args[3]))
    if rule == "registry":
        return registry(args)
    if rule == "stage":
        return stage(args)
    raise RuntimeError("unknown fixture checker")


def reversed_mappings(value):
    if isinstance(value, dict):
        return {k: reversed_mappings(v) for k, v in reversed(tuple(value.items()))}
    if isinstance(value, list):
        return [reversed_mappings(v) for v in value]
    return value


def transform(case):
    """Vary consumed representation, retaining each rule's semantic subject."""
    rule, args = case["rule"], case["args"]
    if rule in ("checksum", "json"):
        raw = decode(args[0])
        if rule == "checksum":
            raw = raw[:-2] + b"\n" if raw.endswith(b"\r\n") else (
                raw[:-1] + b"\r\n" if raw.endswith(b"\n") else raw + b"\n")
        else:
            raw += b" "
        args[0] = base64.b64encode(raw).decode("ascii")
    elif rule == "mountinfo":
        args[0] = "\n".join(reversed(args[0].splitlines())) + "\n"
    elif rule == "backend":
        args[1][1].reverse()
    elif rule == "package":
        before = decode(args[3])
        after = gzip.compress(gzip.decompress(before), mtime=1)
        digest = lambda b: base64.b64encode(hashlib.sha512(b).digest()).decode("ascii")
        if args[2] == digest(before):
            args[2] = digest(after)
        args[3] = base64.b64encode(after).decode("ascii")
    else:
        args = reversed_mappings(args)
    return json.dumps({"rule": rule, "args": args, "expected_result": case["expected_result"]},
                      ensure_ascii=False, separators=(",", ":")).encode("utf-8") + b"\n"


def require_exact_json_types(actual, expected):
    """Reject JSON serialization aliases before canonical byte comparison."""
    kind = type(expected)
    if type(actual) is not kind:
        raise RuntimeError("material return JSON type differs")
    if kind is dict:
        if (any(type(k) is not str for k in actual)
                or any(type(k) is not str for k in expected)
                or actual.keys() != expected.keys()):
            raise RuntimeError("material return JSON object keys differ")
        for key in expected:
            require_exact_json_types(actual[key], expected[key])
    elif kind is list:
        if len(actual) != len(expected):
            raise RuntimeError("material return JSON list length differs")
        for item, reviewed in zip(actual, expected):
            require_exact_json_types(item, reviewed)
    elif kind is float:
        if not math.isfinite(actual) or not math.isfinite(expected):
            raise RuntimeError("non-finite material return")
    elif kind not in (str, int, bool, type(None)):
        raise RuntimeError("non-JSON material return type")


def result_bytes(result, expected):
    """Normalize actual typed return, independently compare to reviewed expectation.

    Do not treat bool as int, None as empty, or a lossy string representation as
    the consumed result. A mismatch is an execution error, never a rejection.
    """
    if expected["kind"] == "bytes-map":
        if type(result) is not dict or any(type(k) is not str or type(v) is not bytes for k,v in result.items()):
            raise RuntimeError("unexpected binary return type")
        normalized = {"kind": "bytes-map", "value": {
            k: base64.b64encode(v).decode("ascii") for k,v in result.items()}}
    elif expected["kind"] == "json":
        normalized = {"kind": "json", "value": result}
    else:
        raise RuntimeError("unknown independent return oracle")
    require_exact_json_types(normalized, expected)
    canonical = lambda x: json.dumps(x, ensure_ascii=False, sort_keys=True,
                                    separators=(",", ":"), allow_nan=False).encode() + b"\n"
    actual = canonical(normalized)
    if actual != canonical(expected):
        raise RuntimeError("material return does not match reviewed expectation")
    return actual


def main():
    if len(sys.argv) != 3 or sys.argv[2] not in ("evaluate", "transform"):
        raise RuntimeError("invalid synthetic replay invocation")
    data = json.loads(Path(sys.argv[1]).read_bytes())
    if set(data) != {"rule", "args", "expected_result"}:
        raise RuntimeError("invalid fixture envelope")
    if sys.argv[2] == "transform":
        sys.stdout.buffer.write(transform(data))
        return 0
    try:
        result = evaluate(data)
    except (ValueError, UnicodeDecodeError):
        print("REJECT")
        return 1
    expected = data["expected_result"]
    if expected is None:
        # A negative seed which reached here is a surviving attack. The host
        # requires exit 1 and the exact REJECT output, so this cannot pass.
        print("ACCEPT")
    else:
        # Use the actual return, not the fixture's expected digest as output.
        print("ACCEPT " + hashlib.sha256(result_bytes(result, expected)).hexdigest())
    return 0


if __name__ == "__main__":
    sys.exit(main())
