#!/bin/bash
# Every apt package named by a community app or community plugin must be on
# the image package lists and in omaxian-session Depends. cargo and rustc are
# the OmaKeePick daemon's build tools; the image ships a pre-built
# omakeepickd and does not install them.
#   check-community-deps.sh <omaxian-src>
. "$(dirname "$0")/lib.sh"
need python3
SRC=${1:?omaxian source}
python3 - "$SRC" "$TOPDIR" <<'PY'
import json, os, sys
src, top = sys.argv[1], sys.argv[2]
skip = {"cargo", "rustc"}
missing = []

def listed(pkg, path):
    with open(path, encoding="utf-8") as fh:
        for raw in fh:
            line = raw.split("#", 1)[0].strip()
            if line == pkg:
                return True
    return False

apps = os.path.join(top, "config/package-lists/55-community-apps.list")
plugs = os.path.join(top, "config/package-lists/56-community-plugins.list")
control = os.path.join(top, "packages/omaxian-session/debian/control")
text = open(control, encoding="utf-8").read()
depends = text.split("Depends:", 1)[1].split("Description:", 1)[0]

def walk(root, kind, listpath):
    if not os.path.isdir(root):
        return
    for name in sorted(os.listdir(root)):
        deps = os.path.join(root, name, "omaxian.deps.json")
        if not os.path.isfile(deps):
            continue
        for pkg in json.load(open(deps)).get("apt") or []:
            if pkg in skip:
                continue
            if not listed(pkg, listpath):
                missing.append("%s %s: %s not in %s" % (kind, name, pkg, os.path.basename(listpath)))
            if pkg not in depends:
                missing.append("%s %s: %s not in omaxian-session Depends" % (kind, name, pkg))

walk(os.path.join(src, "community-apps"), "app", apps)
walk(os.path.join(src, "community-plugins"), "plugin", plugs)
if missing:
    sys.exit("community deps missing:\n  " + "\n  ".join(missing))
print("community apt deps are on the package lists and in omaxian-session Depends")
PY
