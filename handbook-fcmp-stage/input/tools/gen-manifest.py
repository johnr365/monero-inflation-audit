#!/usr/bin/env python3
# gen-manifest.py PACKET_DIR PACKET_NAME GENERATED_AT GEN_REV OUT
#
# Write MANIFEST.json for an input packet: full sha256 of every artifact (excluding
# MANIFEST.json itself), plus the fixed pins and a path-neutral reproduction command.
# Deterministic: artifacts listed in LC_ALL=C sorted relative-path order, full hashes.
import sys, os, json, hashlib

packet_dir, packet_name, generated_at, gen_rev, out = sys.argv[1:6]

PINS = {
    "target_pin": "228b9b7f51c3bb2a16c4c38dbaf847e95db01f81",
    "stage_base": "f9fe258d117c3c43f2ad6828218a3cf4e88a0edf",
    "beta_pin":   "8ed2f782517db08bd6069517b7dcc2959b816e69",
    "beta_base":  "230de379498039b5ca229ab80d4dd04812bb33cd",
    "monero_oxide": "0e438aed2cce5c0ab8a935916c1a89bb0077f97f",
    "crypto_bigint": "78352771313f1e9b8e48abe5ce30d50d6bdd291d",
}
REPRO = {
    "phase-a": "bash input/tools/gen-phase-a.sh  (see input/GENERATION.md; path-neutral)",
    "phase-b": "bash input/tools/gen-phase-b.sh  (see input/GENERATION.md; path-neutral)",
}

def sha256_file(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for chunk in iter(lambda: f.read(65536), b''):
            h.update(chunk)
    return h.hexdigest()

rels = []
for root, _dirs, fnames in os.walk(packet_dir):
    for fn in fnames:
        fp = os.path.join(root, fn)
        rel = os.path.relpath(fp, packet_dir)
        if rel == "MANIFEST.json":
            continue
        rels.append(rel)
rels.sort()  # default (C locale bytewise for ASCII paths)

artifacts = [{"path": rel,
              "sha256": sha256_file(os.path.join(packet_dir, rel)),
              "command": REPRO.get(packet_name, "see input/GENERATION.md")}
             for rel in rels]

doc = {
    "packet": packet_name,
    **PINS,
    "generated_at": generated_at,
    "generator_revision": gen_rev,
    "artifact_count": len(artifacts),
    "artifacts": artifacts,
}
with open(out, 'w', encoding='utf-8') as f:
    json.dump(doc, f, ensure_ascii=False, indent=1)
    f.write("\n")
print(f"{packet_name}: {len(artifacts)} artifacts hashed -> {out}")
