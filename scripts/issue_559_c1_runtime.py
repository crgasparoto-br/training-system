"""Build a private, byte-verified Prisma 5.22 runtime without npm install or hooks.

All network reads occur BEFORE an isolated DB exists. The exact package graph
is tied to pnpm-lock.yaml at the frozen cut; the engine distribution is tied
to Prisma's engine commit and independent compressed/uncompressed checksums.
No caller-controlled dependency, registry, engine mirror or executable path.
"""
from __future__ import annotations
import base64
import gzip
import hashlib
import io
import json
from pathlib import PurePosixPath
import re
import tarfile
import urllib.request

from issue_559_c1_material import require

PRISMA = "5.22.0"
ENGINE = "605197351a3c8bdd595af2d2a9bc3025bca48ea2"
PACKAGE_PINS = {
    "prisma": (PRISMA, "vtpjW3XuYCSnMsNVBjLMNkTj6OZbudcPPTPYHqX0CJfpcdWciI1dM8uHETwmDxxiqEwCIE6WvXucWUetJgfu/A=="),
    "@prisma/engines": (PRISMA, "UNjfslWhAt06kVL3CjkuYpHAWSO6L4kDCVPegV6itt7nD1kSJavd3vhgAEhjglLJJKEdJ7oIqDJ+yHk6qO8gPA=="),
    "@prisma/debug": (PRISMA, "AUt44v3YJeggO2ZU5BkXI7M4hu9BF2zzH2iF2V5pyXT/lRTyWiElZ7It+bRH1EshoMRxHgpYg4VB6rCM+mG5jQ=="),
    "@prisma/engines-version": (f"{PRISMA}-44.{ENGINE}", "2PTmxFR2yHW/eB3uqWtcgRcgAbG1rwG9ZriSvQw+nnb7c4uCr3RAcGMb6/zfE88SKlC1Nj2ziUvc96Z379mHgQ=="),
    "@prisma/fetch-engine": (PRISMA,"bkrD/Mc2fSvkQBV5EpoFcZ87AvOgDxbG99488a5cexp5Ccny+UM6MAe/UFkUC0wLYD9+9befNOqGiIJhhq+HbA=="),
    "@prisma/get-platform": (PRISMA,"pHhpQdr1UPFpt+zFfnPazhulaZYCUqeIcPpJViYoq9R+D/yw4fjE+CtnsnKzPYm0ddUbeXUzjGVGIRVgPDCk4Q=="),
}
PG_PLATFORM = "debian-openssl-3.0.x"
ENGINE_NAMES = ("schema-engine", "libquery_engine.so.node")
# Separate official-origin byte proof (28/12/2026): range reads of
# checksums and exact immutable downloads, decompressed ELF checksums,
# readelf NEEDED libssl.so.3/libcrypto.so.3 without execution. Require
# live checksums AND these byte pins; never checksum-ignore or mirror.
ENGINE_PINS={
 "schema-engine": ("af3cf33c73a950cdc626f921534f2543bacdb2976add12b1311456f5866dbe15",7896069,
                   "cedeae04739cfa085493da2bafb5d1e4da0247fc74f2995a51ee24f20c9890be",18802864),
 "libquery_engine.so.node": ("113c0c2093233206668c7e90183ec6570618972c7d9a8db27447ae9c55620a34",7399215,
                             "35860a5c0fb2f79e7b38c40747c4d212318d97e1910ca528b133c802716de0b8",16161048),
}
CLI_HASH = "ff0102cdfadfecb884c5f0b6e43661f4ef2a31917dbfad3157236ba8e8532388"
MAX_SIZE = 96 * 1024 * 1024
HEX = re.compile(r"[a-f0-9]{64}")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        # Immutable artifacts are expected on the pinned HTTPS host.
        # Do not silently accept a mirror or redirect.
        return None


def fetch_exact(url, limit):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())
    request = urllib.request.Request(url, headers={"Accept-Encoding":"identity"})
    with opener.open(request, timeout=60) as r:
        require(r.status==200 and r.geturl()==url, "unexpected runtime distribution response")
        data=r.read(limit+1)
    require(0<len(data)<=limit, "runtime object size")
    return data


def sha(data):
    return hashlib.sha256(data).hexdigest()


def package_files(package, version, integrity, raw):
    require(base64.b64encode(hashlib.sha512(raw).digest()).decode()==integrity,
            "package lock integrity mismatch")
    files={}
    with tarfile.open(fileobj=io.BytesIO(raw), mode="r:gz") as t:
        total=0
        for item in t:
            p=PurePosixPath(item.name)
            require(not p.is_absolute() and p.parts and p.parts[0]=="package"
                    and ".." not in p.parts and "\\" not in item.name,
                    "escaped npm tar member")
            if item.isdir():
                continue
            require(item.isfile() and len(p.parts)>1 and item.size<=MAX_SIZE,
                    "unexpected package archive member")
            rel="/".join(p.parts[1:])
            require(not any(c.startswith(".env") for c in p.parts[1:]) and rel not in files,
                    "unexpected runtime env or duplicate file")
            total+=item.size
            require(total<=MAX_SIZE and len(files)<5000,"runtime package too large")
            data=t.extractfile(item).read()
            require(len(data)==item.size,"truncated npm member")
            files[rel]=data
    metadata=json.loads(files["package.json"])
    require(metadata["name"]==package and metadata["version"]==version,
            "unexpected package identity")
    for dep,v in metadata.get("dependencies",{}).items():
        require(dep in PACKAGE_PINS and PACKAGE_PINS[dep][0]==v,
                "unreviewed runtime dependency")
    if package=="prisma":
        require(metadata["bin"]["prisma"]=="build/index.js" and sha(files["build/index.js"])==CLI_HASH,
                "CLI entrypoint mismatch")
    return {"node_modules/"+package+"/"+k:v for k,v in files.items()}


def parse_engine_checksum(raw,filename):
    """Accept the official checksum alone or exact published filename.

    Prisma 5.22.0 downloadZip.ts explicitly describes filename-bearing
    sha256sum responses. The observed publisher emits
    ./debian-openssl-3.0.x/<basename>; no other path or duplicate line.
    """
    require(type(raw) is bytes and 0<len(raw)<=512 and filename in
            {n+z for n in ENGINE_NAMES for z in ("",".gz")},"invalid checksum subject")
    suffix=re.escape(filename.encode())
    match=re.fullmatch(rb"([a-f0-9]{64})(?:[ \t]+(?:"+suffix+rb"|\./"+
                       re.escape(PG_PLATFORM.encode())+rb"/"+suffix+rb"))?\r?\n?",raw)
    require(match is not None,"unexpected engine checksum")
    return match.group(1).decode("ascii")


def engine_file(name, fetch=fetch_exact):
    require(name in ENGINE_PINS, "unreviewed engine")
    prefix=f"https://binaries.prisma.sh/all_commits/{ENGINE}/{PG_PLATFORM}/{name}"
    expected_gz=parse_engine_checksum(fetch(prefix+".gz.sha256",512),name+".gz")
    expected_raw=parse_engine_checksum(fetch(prefix+".sha256",512),name)
    pinned_gz,gz_bytes,pinned_raw,raw_bytes=ENGINE_PINS[name]
    require(expected_gz==pinned_gz and expected_raw==pinned_raw,"official engine checksum changed")
    compressed=fetch(prefix+".gz",gz_bytes)
    require(len(compressed)==gz_bytes and sha(compressed)==expected_gz,"compressed engine checksum mismatch")
    with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as f:
        raw=f.read(raw_bytes+1)
    require(len(raw)==raw_bytes and sha(raw)==expected_raw and raw[:4]==b"\x7fELF",
            "engine binary checksum or format mismatch")
    return raw, {"commit":ENGINE,"compressedSha256":expected_gz,"compressedBytes":gz_bytes,
                 "sha256":expected_raw,"uncompressedBytes":raw_bytes}


def build_runtime(fetch=fetch_exact):
    all_files={}
    origin={}
    for package,(version,integrity) in PACKAGE_PINS.items():
        short=package.split("/")[-1]
        url=f"https://registry.npmjs.org/{package}/-/{short}-{version}.tgz"
        raw=fetch(url,MAX_SIZE)
        group=package_files(package,version,integrity,raw)
        require(not set(group)&set(all_files),"runtime path alias")
        all_files.update(group)
        origin[package]={"version":version,"sha512":integrity,"sha256":sha(raw)}
    for name in ENGINE_NAMES:
        raw, proof=engine_file(name,fetch)
        all_files["engines/"+name]=raw
        origin[name]=proof
    return all_files,origin


def private_tar(files):
    """Deterministic transfer, never extract an untrusted tar in the sidecar."""
    out=io.BytesIO()
    with tarfile.open(fileobj=out,mode="w") as t:
        for path,data in sorted(files.items()):
            p=PurePosixPath(path)
            require(not p.is_absolute() and p.parts and ".." not in p.parts
                    and "\\" not in path and type(data) is bytes,"unsafe transfer")
            item=tarfile.TarInfo(path)
            item.size=len(data)
            item.mode=0o700 if path=="engines/schema-engine" else 0o600
            t.addfile(item,io.BytesIO(data))
    return out.getvalue()
