#!/bin/bash
# Fail the package build unless the vendored shell is v1.3.1, OmaKeePick is
# 0.1.10, and omarchy-local-ai has a sha256-pinned pre-built binary. The
# local-ai version recorded for the image checks is the packaging version in
# its README ("vX.Y.Z packaging") or, if that line is absent, 0.16.1 when
# the tree names that release.
#   check-shell-pins.sh <omaxian-src> <version-file-out>
. "$(dirname "$0")/lib.sh"
SRC=${1:?omaxian source}
OUT=${2:?version file}
[ -f "$SRC/version" ] || die "no $SRC/version (fetch the shell first)"
got=$(tr -d '[:space:]' < "$SRC/version")
[ "$got" = "v1.3.1" ] || die "vendored shell version is $got, need v1.3.1"
[ -f "$SRC/community-apps/omarchy-local-ai/.omaxian-prebuilt" ] \
	|| die "omarchy-local-ai has no .omaxian-prebuilt pin (the image does not compile it)"
lai=$(python3 - "$SRC/community-apps/omarchy-local-ai" <<'PY'
import os, re, sys
root = sys.argv[1]
text = []
for name in ("README.md", "README.upstream.md", "version"):
    path = os.path.join(root, name)
    if os.path.isfile(path):
        text.append(open(path, encoding="utf-8", errors="replace").read())
blob = "\n".join(text)
m = re.search(r"v(\d+\.\d+\.\d+) packaging", blob)
if not m:
    m = re.search(r"\b(0\.16\.1)\b", blob)
if not m:
    sys.exit("omarchy-local-ai README has neither a 'vX.Y.Z packaging' line nor 0.16.1")
print(m.group(1))
PY
) || die "omarchy-local-ai version: $lai"
man=$(find "$SRC/community-plugins" -name manifest.json -print0 | xargs -0 grep -l '"OmaKeePick"' | head -1)
[ -n "$man" ] || die "OmaKeePick manifest not in community-plugins"
python3 - "$man" <<'PY' || die "OmaKeePick is not 0.1.10"
import json, sys
m = json.load(open(sys.argv[1]))
if m.get("version") != "0.1.10":
    sys.exit("manifest version %s" % m.get("version"))
PY
mkdir -p "$(dirname "$OUT")"
cat > "$OUT" <<EOF
# Versions pre-built into this image. Checked by scripts/check-present.sh.
omakeepick 0.1.10
omarchy-local-ai $lai
shell v1.3.1
EOF
msg "shell pins ok: v1.3.1, OmaKeePick 0.1.10, omarchy-local-ai $lai (pre-built pin present)"
