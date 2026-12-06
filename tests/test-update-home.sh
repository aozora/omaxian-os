#!/bin/bash
# omaxian-session update-home: after a package upgrade, replace the program
# files in a user's home that are as shipped, and nothing else.
. "$(dirname "$0")/../scripts/lib.sh" >/dev/null 2>&1 || true
TOP=$(cd "$(dirname "$0")/.." && pwd); S=$TOP/packages/omaxian-session
U=$S/files/usr/libexec/omaxian/update-home
set +e; n=0; f=0
ok() { echo "ok   $*"; n=$((n+1)); }; ko() { echo "FAIL $*"; f=$((f+1)); }
check() { local m=$1; shift; if "$@"; then ok "$m"; else ko "$m"; fi; }
is() { [ "$(cat "$1" 2>/dev/null)" = "$2" ]; }
W=$(mktemp -d); trap 'chmod -R u+w "$W"; rm -rf "$W"' EXIT
SH=.local/share/omarchy
put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" > "$1"; }
release() { # DIR VERSION
	local t=$1; rm -rf "$t"
	put "$t/$SH/version" "$2"; put "$t/$SH/shell/a.qml" "a $2"; put "$t/$SH/shell/same.qml" same
	put "$t/$SH/bin/run" "run $2"; chmod 755 "$t/$SH/bin/run"
	put "$t/.local/bin/folio" "folio $2"; put "$t/.local/bin/plain" "plain $2"
	ln -s folio "$t/.local/bin/alias"
	put "$t/.local/share/folio/data" "data $2"
	put "$t/.config/omarchy/shell.json" "config $2"; put "$t/.config/i3/config" "i3 $2"
	put "$t/.xsessionrc" "rc $2"
}
release "$W/r1" 1; put "$W/r1/$SH/shell/gone.qml" "gone"
release "$W/r2" 2; put "$W/r2/$SH/shell/new.qml" "new"; put "$W/r2/.local/bin/newapp" newapp; put "$W/r2/.config/new.conf" new
release "$W/r3" 3; put "$W/r3/$SH/shell/new.qml" "new"
mf() { mkdir -p "$W/m$1"; rm -f "$W/m$1"/*; python3 -I $U --manifest "$W/r1" > "$W/m$1/1.manifest"
	[ "$1" -ge 2 ] && python3 -I $U --manifest "$W/r2" > "$W/m$1/2.manifest"
	python3 -I $U --manifest "$W/r$1" > "$W/m$1/current.manifest"; }
mf 2; mf 3
upd() { # HOME RELEASE [args]
	local h=$1 r=$2; shift 2
	HOME=$h OMAXIAN_HOME_TEMPLATE=$W/r$r OMAXIAN_HOME_MANIFESTS=$W/m$r python3 -I $U "$@"; }
home() { rm -rf "$W/$1"; cp -a "$W/r1" "$W/$1"; echo "$W/$1"; } # seeded from release 1
settings() { (cd "$1" && find .config .xsessionrc -type f | sort | xargs sha256sum); }

check "manifest: program paths only" sh -c "! grep -qE '\.config|xsessionrc' '$W/m2/current.manifest'"

h=$(home a); put "$h/.config/i3/config" "mine"; put "$h/$SH/agent-accounts/x" mine
before=$(settings "$h"); upd "$h" 2
check "untouched: shell updated" is "$h/$SH/shell/a.qml" "a 2"
check "untouched: apps updated" is "$h/.local/bin/folio" "folio 2"
check "untouched: new files added" is "$h/.local/bin/newapp" newapp
check "untouched: executable bit" test -x "$h/$SH/bin/run"
check "untouched: dropped file removed" test ! -e "$h/$SH/shell/gone.qml"
check "settings untouched, none added" test "$(settings "$h")" = "$before"
check "the user's own file stays" is "$h/$SH/agent-accounts/x" mine
check "old files backed up" is "$(echo "$h"/.local/state/omaxian/home-backup/*)/$SH/shell/a.qml" "a 1"
put "$h/.local/bin/plain" "later edit"; upd "$h" 2
check "same release: runs once" is "$h/.local/bin/plain" "later edit"
rm "$h/$SH/shell/new.qml"; upd "$h" 3
check "next release: updated from the record" is "$h/$SH/shell/a.qml" "a 3"
check "next release: edited app kept" is "$h/.local/bin/plain" "later edit"
check "next release: deleted file stays deleted" test ! -e "$h/$SH/shell/new.qml"

h=$(home b); put "$h/$SH/shell/a.qml" mine; upd "$h" 2
check "edited shell file kept" is "$h/$SH/shell/a.qml" mine
check "edited shell: whole shell left" is "$h/$SH/version" 1
check "edited shell: nothing added to it" test ! -e "$h/$SH/shell/new.qml"
check "edited shell: apps still updated" is "$h/.local/bin/folio" "folio 2"
check "edited shell: logged" grep -q "not updated: $SH" "$h/.local/state/omaxian/home-update.log"
put "$h/$SH/shell/a.qml" "a 1"; upd "$h" 3
check "edit reverted: next release updates the shell" is "$h/$SH/version" 3

h=$(home c); put "$h/$SH/shell/same.qml" mine; upd "$h" 2
check "edit in a file the release left alone: kept" is "$h/$SH/shell/same.qml" mine
check "  and the rest of the shell updated" is "$h/$SH/version" 2

h=$(home d); rm "$h/.local/bin/plain"; put "$h/.local/bin/newapp" mine; put "$h/.local/share/folio/data" mine; upd "$h" 2
check "deleted app stays deleted" test ! -e "$h/.local/bin/plain"
check "user's file where a new one goes: kept" is "$h/.local/bin/newapp" mine
check "edited app data: folder left" is "$h/.local/share/folio/data" mine

h=$(home e); mv "$h/$SH" "$W/checkout"; ln -s "$W/checkout" "$h/$SH"; upd "$h" 2
check "symlinked shell: nothing written through" is "$W/checkout/version" 1
h=$(home g); mkdir "$h/$SH/.git"; upd "$h" 2
check "git checkout: left alone" is "$h/$SH/version" 1
h=$(home i); ln -sf /bin/true "$h/.local/bin/folio"; upd "$h" 2
check "user's symlinked app: kept" test "$(readlink "$h/.local/bin/folio")" = /bin/true

h=$(home j); upd "$h" 2 --dry-run >/dev/null
check "dry run changes nothing" sh -c "diff -r --no-dereference '$h' '$W/r1' >/dev/null"
if [ "$(id -u)" -ne 0 ]; then
	h=$(home k); chmod a-w "$h/$SH/shell"; upd "$h" 2 2>/dev/null; rc=$?; chmod u+w "$h/$SH/shell"
	check "failed copy: reported" test $rc = 1
	check "failed copy: old files all still there" sh -c "diff -r --no-dereference -x state '$h' '$W/r1' >/dev/null"
	upd "$h" 2; check "failed copy: retried next time" is "$h/$SH/version" 2
fi
rm -rf "$W/l"; cp -a "$W/r1" "$W/l"; for x in version shell/a.qml shell/same.qml bin/run; do put "$W/l/$SH/$x" unknown; done; upd "$W/l" 2
check "home from an unknown release: shell left" is "$W/l/$SH/version" unknown

# the login hook
h=$(home m); printf '#!/bin/sh\necho ran >> "$HOME/hook"\n' > "$W/hook"; chmod +x "$W/hook"
put "$h/$SH/bin/omarchy-launch-shell" x; chmod +x "$h/$SH/bin/omarchy-launch-shell"
if [ "$(id -u)" -ne 0 ] && [ -d /usr/share/omaxian/home-template ]; then
	HOME=$h OMAXIAN_UPDATE_HOME=$W/hook sh $S/files/usr/bin/omaxian-user-setup
	check "login runs the update" is "$h/hook" ran
else
	check "login runs the update" grep -q '"\$UPDATE" || true' $S/files/usr/bin/omaxian-user-setup
fi

# every published release must be known, or its users' shell is never updated
for v in 1.3.1-1 1.3.2-1; do
	check "baseline for omaxian-session $v" test -s $S/files/usr/share/omaxian/home-manifests/$v.manifest
done
echo "--- $n passed, $f failed"; [ $f = 0 ]
