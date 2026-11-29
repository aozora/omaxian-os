#!/bin/bash
# Optional groups shipped as Flatpaks (Telegram, config/optional-groups.list
# field 6): netinstall.conf entry, the Calamares pick record, omaxianoptional.
# Hermetic (stub libcalamares, no chroot).
set -u
cd "$(dirname "$0")/.."
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }; bad() { echo "FAIL $*"; fail=$((fail+1)); }
T=$(mktemp -d); trap 'rm -rf $T' EXIT
G=config/optional-groups.list
# 1 Telegram is no longer an apt package of any group
! grep -vE '^\s*(#|$)' $G config/optional-groups-full.list | cut -d'|' -f5 | grep -qw telegram-desktop && ok "telegram-desktop not in the apt groups" || bad "telegram-desktop still an apt package"
grep -q '^chat-telegram|Telegram|[^|]*|true||org.telegram.desktop|Internet applications$' $G && ok "Telegram group: no apt packages, Flatpak org.telegram.desktop, preselected, under Internet applications" || bad "Telegram group line"
# 2 apt optional packages: 24 (22 base groups + 2 VoxType)
n=$(grep -hvE '^\s*(#|$)' $G config/optional-groups-full.list | cut -d'|' -f5 | tr ' ' '\n' | grep . | sort -u | wc -l)
[ "$n" = 24 ] && ok "24 optional apt packages" || bad "optional apt packages: $n (want 24)"
# 3 netinstall.conf: the group's only entry is the pick marker (recorded and
# stripped by omaxianpicks; Calamares 3.3 ignores post-install on packages)
bash scripts/gen-netinstall.sh $G $T/ni.conf
python3 - $T/ni.conf <<'PY' && ok "netinstall: Telegram visible, marker hidden, under Internet applications" || bad "netinstall Telegram entry"
import sys, yaml
d=yaml.safe_load(open(sys.argv[1]))
inet=[g for g in d["groups"] if g["name"]=="Internet applications"]
assert len(inet)==1 and inet[0]["expanded"] is True
kids={s["name"]: s for s in inet[0]["subgroups"]}
assert set(kids)=={"Telegram","Discord"}
tg=kids["Telegram"]
assert tg["selected"] is True and tg.get("hidden") is False
hidden=tg["subgroups"]
assert hidden[0]["hidden"] is True
assert hidden[0]["packages"]==["omaxian-pick:flatpak:org.telegram.desktop"]
text=open(sys.argv[1]).read()
assert "post-install" not in text and "pre-install" not in text
assert "telegram-desktop" not in text
PY
n=$(grep -c '^    - name: "' $T/ni.conf); [ "$n" = 8 ] && ok "netinstall: 8 groups (base; Telegram and Discord share Internet applications)" || bad "groups: $n"
# 4 optional-flatpaks.list for omaxian-firstboot / the full build
bash scripts/gen-netinstall.sh --optional-flatpaks $G config/optional-groups-full.list $T/of.list
[ "$(grep -v '^#' $T/of.list | tr '\n' ' ')" = "chat-telegram|org.telegram.desktop chat-discord|com.discordapp.Discord share-packet|io.github.nozwock.Packet gearlever|it.mijorus.gearlever " ] && ok "optional-flatpaks.list: Telegram, Discord, Packet, Gear Lever" || { bad "optional-flatpaks.list"; cat $T/of.list; }
grep -q 'gen-netinstall.sh" --optional-flatpaks' scripts/build-packages.sh && grep -q 'gen-netinstall.sh" --optional-flatpaks' scripts/build-rootfs.sh \
	&& ok "shipped by omaxian-firstboot, preinstalled by the full build" || bad "build wiring"
# 5 the recording helper (idempotent)
H=packages/omaxian-firstboot/files/usr/sbin/omaxian-optional-flatpak
OMAXIAN_FB_ROOT=$T/r sh $H select org.telegram.desktop && OMAXIAN_FB_ROOT=$T/r sh $H select org.telegram.desktop
[ "$(cat $T/r/var/lib/omaxian/optional-flatpaks.list)" = org.telegram.desktop ] && ok "omaxian-optional-flatpak records once" || bad "helper"
! OMAXIAN_FB_ROOT=$T/r sh $H 2>/dev/null && ok "helper: usage error without args" || bad "helper usage"
# 6 the real Calamares data path: netinstall puts the plain marker name in
# packageOperations; omaxianpicks (before packages) records + strips it, then
# omaxianoptional records the optional packages
mkdir -p $T/py/libcalamares $T/root
cat > $T/py/libcalamares/__init__.py <<'PY'
import json, os
class _GS:
    def __init__(self): self.d = json.load(open(os.environ["GS"]))
    def value(self, k): return self.d.get(k)
    def contains(self, k): return k in self.d
    def insert(self, k, v): self.d[k] = v
globalstorage = _GS()
class utils:
    @staticmethod
    def warning(m): print("W:", m)
    @staticmethod
    def debug(m): print("D:", m)
PY
for picked in yes no; do
	rm -rf $T/root/var
	if [ $picked = yes ]; then OPS='[{"source":"netinstall@netinstall","try_install":["krita","omaxian-pick:flatpak:org.telegram.desktop"]}]'
	else OPS='[{"source":"netinstall@netinstall","try_install":["krita"]}]'; fi
	echo "{\"rootMountPoint\":\"$T/root\",\"packageOperations\":$OPS}" > $T/gs.json
	GS=$T/gs.json PYTHONPATH=$T/py python3 - <<'PY' >$T/py.out 2>&1
import importlib.util, json, os, subprocess, sys
import libcalamares
D = "packages/omaxian-calamares-settings/files/usr/lib/x86_64-linux-gnu/calamares/modules/"
sp = importlib.util.spec_from_file_location("p", D + "omaxianpicks/main.py")
pk = importlib.util.module_from_spec(sp); sp.loader.exec_module(pk)
if pk.run(): sys.exit(1)
ops = libcalamares.globalstorage.value("packageOperations")
print("OPS:", json.dumps(ops))
if "omaxian-pick" in json.dumps(ops): sys.exit(2)
spec = importlib.util.spec_from_file_location("m", D + "omaxianoptional/main.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
m._installed = lambda root, p: True   # no chroot in the test
real = subprocess.run
m.subprocess.run = lambda a, **k: real(["true"]) if a[0] == "rm" else real(a, **k)
sys.exit(1 if m.run() else 0)
PY
	S=$T/root/var/lib/omaxian
	if [ $picked = yes ]; then
		[ "$(cat $S/optional-packages.list)" = krita ] && [ "$(cat $S/optional-flatpaks.list)" = org.telegram.desktop ] && ok "omaxianpicks+omaxianoptional, Telegram picked: marker stripped, packages=krita, flatpaks=org.telegram.desktop" || { bad "omaxianoptional picked"; cat $T/py.out; ls -R $S; }
	else
		[ "$(cat $S/optional-packages.list)" = krita ] && [ -f $S/optional-flatpaks.list ] && [ ! -s $S/optional-flatpaks.list ] && ok "omaxianpicks+omaxianoptional, Telegram not picked: empty flatpak record exists" || { bad "omaxianoptional not picked"; cat $T/py.out; }
	fi
done
echo "$pass passed, $fail failed"; [ $fail = 0 ]
