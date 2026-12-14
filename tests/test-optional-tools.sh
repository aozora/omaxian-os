#!/bin/bash
# omaxian-tool picks, the installer page for them, and the retired sysstats
# files in update-home.
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail=0
ok()  { echo "  ok: $1"; }
bad() { echo "  FAIL: $1"; fail=1; }
TOOL=packages/omaxian-firstboot/files/usr/sbin/omaxian-tool

mkdir -p "$T/fb"
OMAXIAN_FB_ROOT=$T/fb "$TOOL" select go bun go >/dev/null
[ "$(cat "$T/fb/var/lib/omaxian/optional-tools.list")" = "$(printf 'go\nbun')" ] \
	&& ok "select records each pick once" || bad "select"
OMAXIAN_FB_ROOT=$T/fb "$TOOL" select rust >/dev/null 2>&1 && bad "unknown id accepted" || ok "unknown id refused"
OMAXIAN_FB_ROOT=$T/fb "$TOOL" status go && bad "go reported installed" || ok "status: go not installed"
mkdir -p "$T/fb/usr/local/go/bin"; install -m 755 /dev/null "$T/fb/usr/local/go/bin/go"
OMAXIAN_FB_ROOT=$T/fb "$TOOL" status go && ok "status: go installed" || bad "status go"

bash scripts/gen-netinstall.sh config/optional-groups.list "$T/netinstall.conf" \
	--appimages config/appimages.manifest
for id in wine go nvm pnpm bun; do
	grep -q "omaxian-pick:tool:$id\"" "$T/netinstall.conf" || bad "netinstall marker for $id"
done
grep -q 'name: "Developer Tools"' "$T/netinstall.conf" && ok "installer has Developer Tools and Wine" || bad "Developer Tools section"
grep -q 'flatpak:tool:' "$T/netinstall.conf" && bad "tool marked as a Flatpak"
bash scripts/gen-netinstall.sh --optional-flatpaks config/optional-groups.list "$T/flatpaks"
grep -q 'tool:' "$T/flatpaks" && bad "tool in the Flatpak list" || ok "tools are not in the Flatpak list"

# A hidden entry is only installed if it is itself selected (and the visible
# parent is ticked): an unselected marker makes ticking the box do nothing.
mkdir -p "$T/plugins/demo"; echo '{"id":"demo.plugin","name":"Demo"}' > "$T/plugins/demo/manifest.json"
python3 -I scripts/gen-plugin-netinstall.py "$T/plugins" "$T/netinstall-plugins.conf" >/dev/null
for f in "$T/netinstall.conf" "$T/netinstall-plugins.conf"; do
	n=$(grep -c 'hidden: true' "$f")
	u=$(grep -B2 'hidden: true' "$f" | grep -c 'selected: false')
	[ "$n" -gt 0 ] && [ "$u" = 0 ] && ok "${f##*/}: all $n hidden markers are selected" \
		|| bad "${f##*/}: $u of $n hidden markers unselected"
done

python3 - <<'PY' && ok "installer records tool picks and hides them from apt" || bad "omaxianpicks"
import sys, types
sys.modules["libcalamares"] = types.ModuleType("libcalamares")
sys.path.insert(0, "packages/omaxian-calamares-settings/files/usr/lib/x86_64-linux-gnu/calamares/modules/omaxianpicks")
sys.dont_write_bytecode = True
import main
ops, picks, bad = main.split_ops([{"try_install": ["gimp", "omaxian-pick:tool:go"]}])
assert ops == [{"try_install": ["gimp"]}] and picks["tool"] == ["go"] and not bad, (ops, picks, bad)
PY

# update-home: a retired file stays, another dropped file is removed
U=packages/omaxian-session/files/usr/libexec/omaxian/update-home
W=.local/share/omarchy/shell/plugins/bar/widgets
mkdir -p "$T/old/$W" "$T/new/$W" "$T/man" "$T/home"
echo sys > "$T/old/$W/SysStats.qml"; echo gone > "$T/old/$W/Gone.qml"
echo one > "$T/old/$W/Clock.qml"; echo two > "$T/new/$W/Clock.qml"
python3 -I "$U" --manifest "$T/old" > "$T/man/1.manifest"
python3 -I "$U" --manifest "$T/new" > "$T/man/current.manifest"
cp -a "$T/old/." "$T/home/"
# -I ignores PYTHON* only; the OMAXIAN_HOME_* overrides still apply
HOME=$T/home OMAXIAN_HOME_TEMPLATE=$T/new OMAXIAN_HOME_MANIFESTS=$T/man python3 -I "$U" >/dev/null
[ -f "$T/home/$W/SysStats.qml" ] && ok "upgrade keeps the retired sysstats widget" || bad "sysstats removed"
[ ! -e "$T/home/$W/Gone.qml" ] && [ "$(cat "$T/home/$W/Clock.qml")" = two ] \
	&& ok "upgrade still updates and removes other files" || bad "upgrade"

[ $fail = 0 ] && echo PASS || echo FAIL
exit $fail
