#!/bin/bash
# Fail the package build unless the vendored shell is the pinned v1.3.5
# commit's tree and the community app releases match that tag:
#   folio, omarchy-local-ai 0.25.0 -> apps-7e6fa9d
#   checkmate, fantasi, flowtunes, omawrite 0.7.9 -> apps-edd1897
#   omareel -> apps-aa86863; omarchy-meeting-recorder -> apps-71581d4
#   aether, cards, hype, monologue, omacut, omaview, plain -> apps-8dd1b71
#   omacalc, signed -> apps-93d0514
#   omamail 0.15.2: upstream's release, pinned in its install.sh
#   disktree 1.6.0 has no upstream binary (host-built)
#   OmaKeePick 0.1.10, upstream 0620561
#   check-shell-pins.sh <omaxian-src> <version-file-out>
. "$(dirname "$0")/lib.sh"
SRC=${1:?omaxian source}
OUT=${2:?version file}
[ -f "$SRC/version" ] || die "no $SRC/version (fetch the shell first)"
got=$(tr -d '[:space:]' < "$SRC/version")
[ "$got" = "v1.3.5" ] || die "vendored shell version is $got, need v1.3.5"
head=$(git -C "$SRC" rev-parse HEAD 2>/dev/null || true)
if [ -n "$head" ] && [ -n "${OMAXIAN_SHELL_COMMIT:-}" ] && [ "$head" != "$OMAXIAN_SHELL_COMMIT" ]; then
	die "vendored shell is $head, pin is $OMAXIAN_SHELL_COMMIT"
fi

python3 - "$SRC" <<'PY' || die "community app pins do not match v1.3.5"
import os, re, sys
src = sys.argv[1]
apps = os.path.join(src, "community-apps")
expect = {
    "omarchy-local-ai": "apps-7e6fa9d",
    "omarchy-meeting-recorder": "apps-71581d4",
    "omareel": "apps-aa86863",
    "omawrite": "apps-edd1897",
    "folio": "apps-7e6fa9d",
    "fantasi": "apps-edd1897",
    "flowtunes": "apps-edd1897",
    "aether": "apps-8dd1b71",
    "cards": "apps-8dd1b71",
    "checkmate": "apps-edd1897",
    "hype": "apps-8dd1b71",
    "monologue": "apps-8dd1b71",
    "omacut": "apps-8dd1b71",
    "omaview": "apps-8dd1b71",
    "plain": "apps-8dd1b71",
    "omacalc": "apps-93d0514",
    "signed": "apps-93d0514",
}
bad = []
for app, tag in sorted(expect.items()):
    pin = os.path.join(apps, app, ".omaxian-prebuilt")
    if not os.path.isfile(pin):
        bad.append("%s: missing .omaxian-prebuilt (want %s)" % (app, tag))
        continue
    url = ""
    for line in open(pin, encoding="utf-8"):
        if line.startswith("url="):
            url = line.split("=", 1)[1].strip()
    if "/releases/download/%s/" % tag not in url:
        bad.append("%s: pin is not %s (%s)" % (app, tag, url or "no url"))
readme = os.path.join(apps, "omarchy-local-ai", "README.md")
text = open(readme, encoding="utf-8").read() if os.path.isfile(readme) else ""
if not re.search(r"v0\.25\.0, pinned", text):
    bad.append("omarchy-local-ai README does not say v0.25.0, pinned")
ow = os.path.join(apps, "omawrite", "README.md")
if os.path.isfile(ow) and "0.7.9" not in open(ow, encoding="utf-8").read():
    bad.append("omawrite README does not mention 0.7.9")
dt = os.path.join(apps, "disktree")
if os.path.isfile(os.path.join(dt, ".omaxian-prebuilt")):
    bad.append("disktree has an upstream pin; 1.6.0 is host-built")
cargo = os.path.join(dt, "Cargo.toml")
ver = ""
if os.path.isfile(cargo):
    for line in open(cargo, encoding="utf-8"):
        if line.startswith('version = "'):
            ver = line.split('"', 2)[1]
            break
if ver != "1.6.0":
    bad.append("disktree version is %s, need 1.6.0" % (ver or "missing"))
up = os.path.join(dt, ".omaxian-upstream-commit")
commit = open(up, encoding="utf-8").read().strip() if os.path.isfile(up) else ""
if commit != "a1d24b2bf3b225e26903838e8ca898f7885b5b83":
    bad.append("disktree upstream commit is %s" % (commit or "missing"))
om = os.path.join(apps, "omamail", ".omaxian-upstream-version")
ver = open(om, encoding="utf-8").read().strip() if os.path.isfile(om) else ""
if ver != "0.15.2":
    bad.append("omamail version is %s, need 0.15.2" % (ver or "missing"))
if bad:
    sys.exit("\n".join(bad))
print("app pins ok")
PY

man=$(find "$SRC/community-plugins" -name manifest.json -print0 | xargs -0 grep -l '"OmaKeePick"' | head -1)
[ -n "$man" ] || die "OmaKeePick manifest not in community-plugins"
python3 - "$man" <<'PY' || die "OmaKeePick is not 0.1.10 at upstream 0620561"
import json, os, sys
man = sys.argv[1]
m = json.load(open(man))
if m.get("version") != "0.1.10":
    sys.exit("manifest version %s" % m.get("version"))
up = os.path.join(os.path.dirname(man), ".omaxian-upstream-commit")
if not os.path.isfile(up):
    sys.exit("missing .omaxian-upstream-commit")
commit = open(up, encoding="utf-8").read().strip()
if commit != "062056123f10714bd7186b775ba912bcf7e7c11d":
    sys.exit("upstream commit %s" % commit)
PY
mkdir -p "$(dirname "$OUT")"
cat > "$OUT" <<EOF
# Versions pre-built into this image. Checked by scripts/check-present.sh.
omakeepick 0.1.10
omarchy-local-ai 0.25.0
omawrite 0.7.9
omamail 0.15.2
disktree 1.6.0
apps-7e6fa9d folio omarchy-local-ai
apps-edd1897 checkmate fantasi flowtunes omawrite
apps-aa86863 omareel
apps-71581d4 omarchy-meeting-recorder
apps-8dd1b71 aether cards hype monologue omacut omaview plain
apps-93d0514 omacalc signed
shell v1.3.5
shell-commit ${OMAXIAN_SHELL_COMMIT}
EOF
msg "shell pins ok: v1.3.5 @ ${OMAXIAN_SHELL_COMMIT:-detached}, local-ai 0.25.0, disktree 1.6.0 host-built, OmaKeePick 0.1.10"
