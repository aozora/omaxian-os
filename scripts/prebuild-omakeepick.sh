#!/bin/bash
# Put a pre-built omakeepickd into a staged community-plugins tree and replace
# bin/install so the installed system never compiles the daemon.
#
#   prebuild-omakeepick.sh <staged-community-plugins-dir>
#
# Preference order: the plugin's .omaxian-prebuilt pin (sha256, same shape as
# community apps), an ELF bin/omakeepickd already in the tree, then a cargo
# build on this machine. The cargo build is the image build host only.
. "$(dirname "$0")/lib.sh"
need python3
STAGE=${1:?staged community-plugins dir}
[ -d "$STAGE" ] || die "no plugin stage $STAGE"

plug=""
for man in "$STAGE"/*/manifest.json; do
	[ -f "$man" ] || continue
	if python3 - "$man" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
ok = m.get("name") == "OmaKeePick" or str(m.get("id", "")).endswith("omakeepick")
sys.exit(0 if ok else 1)
PY
	then plug=$(dirname "$man"); break; fi
done
[ -n "$plug" ] || die "OmaKeePick plugin is not in $STAGE (shell v1.3.1 community-plugins)"
ver=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$plug/manifest.json")
[ "$ver" = "0.1.10" ] || die "OmaKeePick manifest is $ver; 0.4.0 requires 0.1.10"
if [ -f "$plug/.omaxian-upstream-commit" ]; then
	up=$(tr -d '[:space:]' < "$plug/.omaxian-upstream-commit")
	case $up in
		062056123f10714bd7186b775ba912bcf7e7c11d) ;;
		*) die "OmaKeePick upstream commit is $up, need 062056123f10714bd7186b775ba912bcf7e7c11d" ;;
	esac
fi
mkdir -p "$plug/bin"
bin="$plug/bin/omakeepickd"

mget() { awk -F= -v k="$2" '$1 == k { sub(/^[^=]*=/, ""); print; exit }' "$1"; }

if [ -f "$plug/.omaxian-prebuilt" ]; then
	url=$(mget "$plug/.omaxian-prebuilt" url)
	sha=$(mget "$plug/.omaxian-prebuilt" sha256)
	inner=$(mget "$plug/.omaxian-prebuilt" bin)
	case $url in https://*) ;; *) die "OmaKeePick pin: url= must be https" ;; esac
	[[ $sha =~ ^[0-9a-f]{64}$ ]] || die "OmaKeePick pin: bad sha256"
	[ -n "$inner" ] || die "OmaKeePick pin: bin= missing"
	dl="$BUILDDIR/cache/omakeepick/$(basename "$url")"
	mkdir -p "$(dirname "$dl")"
	if [ ! -f "$dl" ] || ! echo "$sha  $dl" | sha256sum -c --status; then
		msg "OmaKeePick: download pinned binary $url"
		curl -fsSL --proto '=https' --tlsv1.2 --retry 2 -o "$dl.part" "$url"
		mv "$dl.part" "$dl"
	fi
	echo "$sha  $dl" | sha256sum -c --status || die "OmaKeePick: sha256 mismatch"
	tmp=$(mktemp -d)
	tar -xzf "$dl" -C "$tmp"
	[ -f "$tmp/$inner" ] || die "OmaKeePick pin: archive has no $inner"
	install -m 0755 "$tmp/$inner" "$bin"
	rm -rf "$tmp"
	msg "OmaKeePick: installed pinned binary"
elif [ -f "$bin" ] && [ ! -L "$bin" ]; then
	msg "OmaKeePick: keeping existing bin/omakeepickd"
elif [ -f "$plug/daemon/Cargo.toml" ]; then
	need cargo rustc
	msg "OmaKeePick: building omakeepickd on the image build host (the device will not compile it)"
	td=$(mktemp -d)
	( cd "$plug/daemon" && CARGO_TARGET_DIR="$td" cargo build --release --locked )
	[ -f "$td/release/omakeepickd" ] || die "cargo did not produce omakeepickd"
	install -m 0755 "$td/release/omakeepickd" "$bin"
	rm -rf "$td"
else
	die "OmaKeePick has no .omaxian-prebuilt pin, no bin/omakeepickd, and no daemon sources"
fi
[ -f "$bin" ] || die "omakeepickd was not produced"
if "$bin" --version >/dev/null 2>&1; then
	got=$("$bin" --version | awk '{print $NF}')
	[ "$got" = "$ver" ] || die "omakeepickd reports $got, manifest is $ver"
fi
sha256sum "$bin" | awk '{print $1}' > "$plug/bin/omakeepickd.sha256"
cat > "$plug/bin/install" <<'EOF'
#!/bin/bash
# Omaxian OS ships a pre-built omakeepickd. This replaces the upstream
# installer, which always compiles daemon/ on the machine that runs it.
root=$(cd "$(dirname "$0")/.." && pwd)
bin=$root/bin/omakeepickd
[ -x "$bin" ] || { echo "omakeepick: prebuilt omakeepickd is missing" >&2; exit 1; }
if [ -f "$root/bin/omakeepickd.sha256" ]; then
	echo "$(cat "$root/bin/omakeepickd.sha256")  $bin" | sha256sum -c --status \
		|| { echo "omakeepick: prebuilt binary failed its sha256" >&2; exit 1; }
fi
"$bin" --version
exit 0
EOF
chmod 755 "$plug/bin/install" "$bin"
msg "OmaKeePick $ver pre-built at $bin (device install will not compile)"
