#!/usr/bin/env python3
"""Publish main/binary-all next to reprepro's amd64 index and list it.

reprepro 5.3.1 rejects Architectures: all ("contains an architecture called
'all'"). It still puts Architecture: all packages into binary-amd64/Packages.
Apt on the installed system is configured with Architectures: amd64 all, so
it asks for main/binary-all/Packages and prints:

  Notice: Skipping acquire of configured file 'main/binary-all/Packages' as
  repository '... InRelease' doesn't support architecture 'all'

This keeps those packages in the amd64 index (an amd64-only client still
sees them) and also writes binary-all/Packages with the Architecture: all
stanzas, then adds "all" to the Release Architectures field and its
checksums. Signing is a separate step (scripts/sign-repo.sh) and must run
after this, because the Release file changes.

  publish-binary-all.py <repo> [suite]
"""
import gzip
import hashlib
import os
import sys


def die(msg):
    print("publish-binary-all: " + msg, file=sys.stderr)
    sys.exit(1)


def split_stanzas(text):
    chunks = text.split("\n\n")
    out = []
    for chunk in chunks:
        chunk = chunk.strip("\n")
        if chunk.strip():
            out.append(chunk + "\n")
    return out


def field(stanza, name):
    for line in stanza.splitlines():
        if line.startswith(name + ":"):
            return line.split(":", 1)[1].strip()
    return ""


def hashes(data):
    return {
        "MD5Sum": hashlib.md5(data).hexdigest(),
        "SHA1": hashlib.sha1(data).hexdigest(),
        "SHA256": hashlib.sha256(data).hexdigest(),
        "SHA512": hashlib.sha512(data).hexdigest(),
    }


def rewrite_release(path, new_files):
    """new_files: relpath -> bytes. Drop old checksum lines for those paths."""
    with open(path, encoding="utf-8") as fh:
        lines = fh.read().splitlines()
    sections = ("MD5Sum", "SHA1", "SHA256", "SHA512")
    out = []
    i = 0
    seen = set()
    while i < len(lines):
        line = lines[i]
        head = line.split(":", 1)[0]
        if head == "Architectures":
            archs = line.split(":", 1)[1].split()
            if "all" not in archs:
                archs.append("all")
            out.append("Architectures: " + " ".join(archs))
            i += 1
            continue
        if head in sections:
            seen.add(head)
            out.append(line)
            i += 1
            body = []
            while i < len(lines) and lines[i].startswith(" "):
                parts = lines[i].split()
                rel = parts[-1] if parts else ""
                if rel not in new_files:
                    body.append(lines[i])
                i += 1
            for rel, data in sorted(new_files.items()):
                digest = hashes(data)[head]
                body.append(" %s %d %s" % (digest, len(data), rel))
            out.extend(body)
            continue
        out.append(line)
        i += 1
    text = "\n".join(out) + "\n"
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)
    missing = [s for s in ("MD5Sum", "SHA256") if s not in seen]
    if missing:
        die("Release has no %s section" % ",".join(missing))


def main():
    if len(sys.argv) < 2:
        die("usage: publish-binary-all.py <repo> [suite]")
    repo = sys.argv[1]
    suite = sys.argv[2] if len(sys.argv) > 2 else "excalibur"
    amd = os.path.join(repo, "dists", suite, "main", "binary-amd64", "Packages")
    if not os.path.isfile(amd):
        die("missing " + amd)
    with open(amd, encoding="utf-8") as fh:
        stanzas = split_stanzas(fh.read())
    all_stanzas = [s for s in stanzas if field(s, "Architecture") == "all"]
    if not all_stanzas:
        die("binary-amd64/Packages has no Architecture: all packages")
    dest_dir = os.path.join(repo, "dists", suite, "main", "binary-all")
    os.makedirs(dest_dir, exist_ok=True)
    body = "\n".join(s.rstrip("\n") for s in all_stanzas) + "\n"
    raw = body.encode()
    gz = gzip.compress(raw)
    with open(os.path.join(dest_dir, "Packages"), "wb") as fh:
        fh.write(raw)
    with open(os.path.join(dest_dir, "Packages.gz"), "wb") as fh:
        fh.write(gz)
    # A small Release for the component, same fields reprepro writes for amd64.
    comp = "Archive: %s\nComponent: main\nOrigin: apt.omaxian.org\nLabel: Omaxian OS\nArchitecture: all\n" % suite
    with open(os.path.join(dest_dir, "Release"), "w", encoding="utf-8") as fh:
        fh.write(comp)
    rel_files = {
        "main/binary-all/Packages": raw,
        "main/binary-all/Packages.gz": gz,
        "main/binary-all/Release": comp.encode(),
    }
    release = os.path.join(repo, "dists", suite, "Release")
    if not os.path.isfile(release):
        die("missing " + release)
    rewrite_release(release, rel_files)
    print("publish-binary-all: %d Architecture: all package(s) in main/binary-all" % len(all_stanzas))


if __name__ == "__main__":
    main()
